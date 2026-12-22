class_name Camp
extends Node3D
## Lager der Wilderer: Zelt, Feuer mit Rauch, Käfig, Geländewagen und die Leute.

var world: WorldGen
var people: Array[Person] = []
var given_up := false
var _parts: Array = []        ## [Node3D, Versatz]


func setup(w: WorldGen, sd: int) -> void:
	world = w
	add_to_group("smoke")
	var k := MeshKit.new()
	var canvas := Color(0.42, 0.43, 0.28)
	# Zelt
	for sx: float in [-1.0, 1.0]:
		for s: float in [1.0, -1.0]:
			k.quad_n(Vector3(sx * 1.25, 0, -1.4), Vector3(sx * 1.25, 0, 1.4), Vector3(0, 1.75, 1.4), Vector3(0, 1.75, -1.4), canvas if s > 0.0 else canvas.darkened(0.35), Vector3(sx, 0.7, 0) * s)
	for s: float in [1.0, -1.0]:
		k.tri_n(Vector3(-1.25, 0, 1.4), Vector3(1.25, 0, 1.4), Vector3(0, 1.75, 1.4), canvas.darkened(0.15), Vector3(0, 0, s))
	_part(k.instance(), Vector3(-3.6, 0, 1.5), 0.5)
	# Feuerstelle
	var f := MeshKit.new()
	for i in 8:
		f.blob(Vector3(cos(TAU * i / 8.0) * 0.5, 0.06, sin(TAU * i / 8.0) * 0.5), Vector3(0.16, 0.13, 0.16), Color(0.45, 0.42, 0.40), 6, 4, 0.1, i)
	for i in 3:
		f.cyl(Vector3(cos(i * 2.1) * 0.4, 0.05, sin(i * 2.1) * 0.4), Vector3(-cos(i * 2.1) * 0.1, 0.35, -sin(i * 2.1) * 0.1), 0.06, 0.05, Models.WOOD.darkened(0.3), 5)
	f.blob(Vector3(0, 0.22, 0), Vector3(0.16, 0.24, 0.16), Color(1.0, 0.55, 0.12), 6, 4, 0.15, 3)
	_part(f.instance(), Vector3.ZERO, 0.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.22)
	glow.light_energy = 1.4
	glow.omni_range = 9.0
	_part(glow, Vector3(0, 0.9, 0), 0.0)
	_part(_smoke(), Vector3(0, 0.6, 0), 0.0)
	# Käfig und Kisten
	var c := MeshKit.new()
	c.box(Vector3(0, 0.05, 0), Vector3(1.5, 0.1, 1.1), Models.WOOD)
	c.box(Vector3(0, 1.0, 0), Vector3(1.5, 0.08, 1.1), Models.WOOD)
	for i in 7:
		for z: float in [-0.52, 0.52]:
			c.cyl(Vector3(-0.7 + i * 0.233, 0.1, z), Vector3(-0.7 + i * 0.233, 0.98, z), 0.02, 0.02, Models.STEEL, 5)
	c.box(Vector3(1.5, 0.25, 0.2), Vector3(0.8, 0.5, 0.6), Models.WOOD.lightened(0.1))
	c.box(Vector3(1.6, 0.62, 0.2), Vector3(0.5, 0.24, 0.5), Models.WOOD.darkened(0.1))
	_part(c.instance(), Vector3(3.2, 0, 1.6), -0.4)
	_part(PoacherCar.model(), Vector3(1.2, 0, 5.2), 1.3)
	for i in 3:
		var p := Person.new()
		p.setup(sd + i * 4, "poacher")
		var a := 0.6 + i * 2.1
		_part(p, Vector3(cos(a) * 1.7, 0, sin(a) * 1.7), atan2(cos(a), sin(a)))
		people.append(p)


func _part(n: Node3D, off: Vector3, yaw: float) -> void:
	add_child(n)
	n.rotation.y = yaw
	_parts.append([n, off])


## Jedes Teil steht für sich auf dem Boden.
func place(p: Vector3) -> void:
	global_position = p
	for q: Array in _parts:
		var o: Vector3 = q[1]
		var g := world.ground(p.x + o.x, p.z + o.z)
		(q[0] as Node3D).global_position = Vector3(g.x, g.y + o.y, g.z)


func surrender() -> void:
	given_up = true
	for p in people:
		p.hands_up = true


## Rauchsäule, von weitem zu sehen
static func _smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 90
	p.lifetime = 16.0
	p.preprocess = 16.0
	p.visibility_aabb = AABB(Vector3(-40, -2, -40), Vector3(90, 80, 90))
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 3.5
	m.initial_velocity_min = 2.6
	m.initial_velocity_max = 3.3
	m.gravity = Vector3(0.09, 0.02, 0.03)
	m.scale_min = 0.8
	m.scale_max = 1.5
	var cv := Curve.new()
	cv.max_value = 7.0
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(1, 7.0))
	var ct := CurveTexture.new()
	ct.curve = cv
	m.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, Color(0.30, 0.28, 0.27, 0.75))
	g.set_color(1, Color(0.50, 0.48, 0.47, 0.0))
	g.add_point(0.65, Color(0.40, 0.38, 0.37, 0.5))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	var sm := TruckEffects._soft_material()
	sm.billboard_keep_scale = true
	q.material = sm
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
