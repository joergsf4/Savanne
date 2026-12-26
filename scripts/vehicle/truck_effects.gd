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
## Reifenspur je Untergrund: Ton (linear), Deckkraft; dazu, wie weit der Boden aufwirft
const PRINT := {
	WorldGen.Surf.ROAD: Color(0.15, 0.055, 0.022, 0.42), WorldGen.Surf.TRACK: Color(0.15, 0.058, 0.024, 0.45),
	WorldGen.Surf.EARTH: Color(0.13, 0.058, 0.026, 0.42), WorldGen.Surf.GRASS: Color(0.12, 0.085, 0.030, 0.34),
	WorldGen.Surf.SAND: Color(0.25, 0.155, 0.075, 0.62), WorldGen.Surf.MUD: Color(0.012, 0.007, 0.004, 0.80),
	WorldGen.Surf.ROCK: Color(0.05, 0.03, 0.02, 0.10),
}
const YIELD := {WorldGen.Surf.SAND: 1.0, WorldGen.Surf.MUD: 0.8, WorldGen.Surf.EARTH: 0.15, WorldGen.Surf.ROAD: 0.2, WorldGen.Surf.TRACK: 0.25}

var truck: Truck
var _dust: Array[GPUParticles3D] = []
var _mm := MultiMesh.new()
var _splash: Array[GPUParticles3D] = []
var _next := 0
var _print := ShaderMaterial.new()
var _run: Array[float] = [0.0, 0.0, 0.0, 0.0]        ## Weg je Rad, damit das Profil durchläuft
var _last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


var _steam: GPUParticles3D        ## Kühler leckt
var _smoke: GPUParticles3D        ## Motor angeschlagen
var _glass: GPUParticles3D


func _ready() -> void:
	truck = get_parent() as Truck
	_steam = PoacherCar.cloud(self, Color(0.95, 0.95, 0.94, 0.24), Vector3.ZERO, 10 if Game.small else 20, 2.2, 1.7)
	_smoke = PoacherCar.cloud(self, Color(0.17, 0.16, 0.15, 0.26), Vector3.ZERO, 10 if Game.small else 20, 2.6, 1.9)
	_glass = _chips()
	truck.smashed.connect(func(p: Vector3) -> void:
		_glass.position = p
		_glass.restart())
	truck.damage.broke.connect(func(what: String, _t: String) -> void:
		if what == "lamp":
			_glass.position = (truck.spec.lamps as Vector3) * Vector3(1.0 if truck.damage.lamp[1] else -1.0, 1, 1)
			_glass.restart())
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
	q.size = Vector2(0.30, 0.42)
	_print.shader = load("res://shaders/tracks.gdshader")
	_print.set_shader_parameter("count", MARKS)
	q.material = _print
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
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


## Glassplitter, einmalig
func _chips() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 24 if Game.small else 50
	p.lifetime = 1.1
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.18
	m.direction = Vector3.UP
	m.spread = 80.0
	m.initial_velocity_min = 1.0
	m.initial_velocity_max = 3.6
	m.angle_max = 360.0
	m.gravity = Vector3(0, -9.8, 0)
	m.scale_min = 0.5
	m.scale_max = 1.5
	p.process_material = m
	var b := BoxMesh.new()
	b.size = Vector3(0.022, 0.003, 0.016)
	var x := StandardMaterial3D.new()
	x.albedo_color = Color(0.80, 0.92, 0.93, 0.8)
	x.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	x.roughness = 0.05
	b.material = x
	p.draw_pass_1 = b
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Nach einem Fahrzeugwechsel: Staub, Spritzer und Spuren an die neuen Räder
func fit() -> void:
	for i in 4:
		var w := truck.wheels[i]
		_dust[i].position = w.pos + Vector3(0, -0.3, 0.25)
		_splash[i].position = w.pos + Vector3(signf(w.pos.x) * 0.10, -0.08, 0.15)
		_last[i] = Vector3.ZERO
	var nose := Vector3(0, 0.45, 0.1) if truck.bike else Vector3(0, 0.80, float(truck.spec.lamps.z) + 0.45)
	_steam.position = nose
	_smoke.position = nose + Vector3(0.1, 0, 0.25)


func _physics_process(_dt: float) -> void:
	var hurt := truck.damage.part
	_steam.emitting = truck.fuel > 0.0 and (float(hurt.cooler) > Damage.NOTICE or truck.heat > 0.25)
	_smoke.emitting = truck.fuel > 0.0 and float(hurt.engine) > 0.6
	var v := truck.speed_kmh()
	var tread: float = truck.spec.tread
	for i in 4:
		var w := truck.wheels[i]
		var amt := 0.0
		if w.contact and not (truck.bike and i % 2 == 1):
			amt = clampf((v - 9.0) / 55.0, 0.0, 0.8) + clampf((w.slip - 0.8) / 5.0, 0.0, 0.7)
			if w.surface == WorldGen.Surf.ROCK:
				amt *= 0.3
			if truck.wade > 0.08 or w.surface == WorldGen.Surf.WATER:
				amt = 0.0
			var d := _dust[i]
			(d.process_material as ParticleProcessMaterial).color = (DUST[w.surface] as Color).lerp(Color(0.95, 0.88, 0.76), 0.0 if w.surface == WorldGen.Surf.MUD else 0.62)
			if w.body == null and w.surface != WorldGen.Surf.WATER and w.point.distance_to(_last[i]) > 0.38:
				# Jeder Stempel reicht genau vom letzten Punkt bis hierher: eine durchgehende Spur
				var step := w.point - _last[i]
				var b := Basis(w.right, w.normal, w.right.cross(w.normal)).orthonormalized().scaled_local(Vector3(tread, 1, 1))
				var at := w.point
				var l := 0.42
				if step.length() < 1.5:
					var z := (step - w.normal * step.dot(w.normal)).normalized()
					l = step.length()
					b = Basis(w.normal.cross(z), w.normal, z).orthonormalized().scaled_local(Vector3(tread, 1, step.length() / 0.42))
					at -= step * 0.5
				_last[i] = w.point
				_mm.set_instance_transform(_next, Transform3D(b, at + w.normal * 0.025))
				_run[i] = fmod(_run[i] + l, 100.0)
				# Durchdrehende Räder graben tiefer
				var tone: Color = PRINT[w.surface]
				tone.a = minf(tone.a * (1.0 + clampf((w.slip - 0.8) / 4.0, 0.0, 0.8)), 1.0)
				_mm.set_instance_color(_next, tone)
				_mm.set_instance_custom_data(_next, Color(_run[i] - l * 0.5, l, float(YIELD.get(w.surface, 0.0))))
				_print.set_shader_parameter("newest", _next)
				_next = (_next + 1) % MARKS
		_dust[i].amount_ratio = clampf(amt, 0.0, 1.0)
		_dust[i].emitting = amt > 0.02
		var wet := clampf(truck.wade * 4.0, 0.0, 1.0) * clampf((absf(w.omega) * w.r - 0.8) / 6.0, 0.0, 1.0)
		_splash[i].amount_ratio = wet
		_splash[i].emitting = wet > 0.03
	if Engine.get_physics_frames() % 12 == 0 and Game.settings.vibration and Game.playing and not get_tree().paused:
		var weak := clampf(truck.jolt / 7.0 - 0.12, 0.0, 0.5)
		var strong := clampf((truck.avg_slip - 1.2) / 9.0, 0.0, 0.45)
		if weak + strong > 0.04:
			for j in Input.get_connected_joypads():
				Input.start_joy_vibration(j, weak, strong, 0.15)
