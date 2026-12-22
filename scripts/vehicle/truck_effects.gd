class_name TruckEffects
extends Node3D
## Staub, Spritzer, Reifenspuren und Vibration.

const DUST := {
	WorldGen.Surf.ROAD: Color(0.72, 0.48, 0.30), WorldGen.Surf.TRACK: Color(0.72, 0.50, 0.32),
	WorldGen.Surf.EARTH: Color(0.72, 0.52, 0.34), WorldGen.Surf.GRASS: Color(0.76, 0.62, 0.40),
	WorldGen.Surf.SAND: Color(0.88, 0.76, 0.55), WorldGen.Surf.MUD: Color(0.30, 0.21, 0.13),
	WorldGen.Surf.ROCK: Color(0.65, 0.52, 0.42), WorldGen.Surf.WATER: Color(0.75, 0.85, 0.88),
}
const MARKS := 1600

var truck: Truck
var _dust: Array[GPUParticles3D] = []
var _mm := MultiMesh.new()
var _splash: Array[GPUParticles3D] = []
var _next := 0
var _last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	truck = get_parent() as Truck
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 4:
		var p := GPUParticles3D.new()
		p.amount = 90
		p.lifetime = 2.2
		p.position = truck.wheels[i].pos + Vector3(0, -0.3, 0.25)
		p.local_coords = false
		p.amount_ratio = 0.0
		p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 20, 60))
		var m := ParticleProcessMaterial.new()
		m.direction = Vector3(0, 0.7, 1)
		m.spread = 35.0
		m.initial_velocity_min = 0.6
		m.initial_velocity_max = 2.0
		m.gravity = Vector3(0.5, 0.55, 0)
		m.damping_min = 0.6
		m.damping_max = 1.2
		m.scale_min = 0.7
		m.scale_max = 1.9
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.25))
		cv.add_point(Vector2(1, 1.0))
		var ct := CurveTexture.new()
		ct.curve = cv
		m.scale_curve = ct
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.50))
		g.set_color(1, Color(1, 1, 1, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		m.color_ramp = gt
		p.process_material = m
		var s := QuadMesh.new()
		s.size = Vector2(1.5, 1.5)
		s.material = _soft_material()
		p.draw_pass_1 = s
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_dust.append(p)
	for i in 4:
		_splash.append(_splash_emitter(truck.wheels[i].pos))
	var q := PlaneMesh.new()
	q.size = Vector2(0.24, 0.42)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color(0.16, 0.09, 0.05, 0.30)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.roughness = 1.0
	q.material = qm
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = q
	_mm.instance_count = MARKS
	for i in MARKS:
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2100, -100, -2100), Vector3(4200, 500, 4200))
	add_child(mi)


## Weiche, der Kamera zugewandte Wölkchen
static func _soft_material() -> StandardMaterial3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.98, 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.roughness = 1.0
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.5
	return m


func _splash_emitter(at: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 220
	p.lifetime = 0.8
	p.local_coords = false
	p.emitting = false
	p.position = at + Vector3(signf(at.x) * 0.10, -0.08, 0.15)
	p.visibility_aabb = AABB(Vector3(-15, -5, -15), Vector3(30, 12, 30))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(signf(at.x) * 0.8, 1.0, 0.7)
	m.spread = 28.0
	m.initial_velocity_min = 1.4
	m.initial_velocity_max = 3.8
	m.gravity = Vector3(0, -9.8, 0)
	m.scale_min = 0.4
	m.scale_max = 1.3
	m.color = Color(0.86, 0.94, 0.95, 0.62)
	p.process_material = m
	var s := SphereMesh.new()
	s.radius = 0.016
	s.height = 0.05
	s.radial_segments = 5
	s.rings = 2
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.1
	s.material = sm
	p.draw_pass_1 = s
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _physics_process(_dt: float) -> void:
	var v := truck.speed_kmh()
	for i in 4:
		var w := truck.wheels[i]
		var amt := 0.0
		if w.contact:
			amt = clampf((v - 9.0) / 55.0, 0.0, 0.8) + clampf((w.slip - 0.8) / 5.0, 0.0, 0.7)
			if w.surface == WorldGen.Surf.ROCK:
				amt *= 0.3
			if truck.wade > 0.08 or w.surface == WorldGen.Surf.WATER:
				amt = 0.0
			var d := _dust[i]
			(d.process_material as ParticleProcessMaterial).color = (DUST[w.surface] as Color).lerp(Color(0.95, 0.88, 0.76), 0.0 if w.surface == WorldGen.Surf.MUD else 0.62)
			if w.body == null and w.surface != WorldGen.Surf.ROCK and w.surface != WorldGen.Surf.WATER and w.point.distance_to(_last[i]) > 0.38:
				_last[i] = w.point
				var x := w.right
				var b := Basis(x, w.normal, x.cross(w.normal)).orthonormalized()
				_mm.set_instance_transform(_next, Transform3D(b, w.point + w.normal * 0.025))
				_next = (_next + 1) % MARKS
		_dust[i].amount_ratio = clampf(amt, 0.0, 1.0)
		_dust[i].emitting = amt > 0.02
		var wet := clampf(truck.wade * 4.0, 0.0, 1.0) * clampf((absf(w.omega) * TruckWheel.R - 0.8) / 6.0, 0.0, 1.0)
		_splash[i].amount_ratio = wet
		_splash[i].emitting = wet > 0.03
	if Engine.get_physics_frames() % 12 == 0 and Game.settings.vibration and Game.playing and not get_tree().paused:
		var weak := clampf(truck.shake / 8.0 - 0.10, 0.0, 0.5)
		var strong := clampf((truck.avg_slip - 1.2) / 9.0, 0.0, 0.45)
		if weak + strong > 0.04:
			for j in Input.get_connected_joypads():
				Input.start_joy_vibration(j, weak, strong, 0.15)
