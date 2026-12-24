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
	# Zelt: durchhängende Bahnen, Stangen, Leinen, vorn offen
	for sx: float in [-1.0, 1.0]:
		for i in 4:
			var z0 := -1.4 + i * 0.7
			var z1 := z0 + 0.7
			var h0 := 1.75 - 0.10 * sin(PI * i / 4.0)
			var h1 := 1.75 - 0.10 * sin(PI * (i + 1) / 4.0)
			var c := canvas.darkened(0.06 * (i % 2))
			for s: float in [1.0, -1.0]:
				k.quad_n(Vector3(sx * 1.25, 0, z0), Vector3(sx * 1.25, 0, z1), Vector3(sx * 0.58, 0.86, z1), Vector3(sx * 0.58, 0.86, z0), c if s > 0.0 else canvas.darkened(0.45), Vector3(sx, 0.7, 0) * s)
				k.quad_n(Vector3(sx * 0.58, 0.86, z0), Vector3(sx * 0.58, 0.86, z1), Vector3(0, h1, z1), Vector3(0, h0, z0), c.lightened(0.05) if s > 0.0 else canvas.darkened(0.45), Vector3(sx, 0.6, 0) * s)
		for s: float in [1.0, -1.0]:
			k.tri_n(Vector3(sx * 1.24, 0, -1.41), Vector3(0, 1.74, -1.41), Vector3(sx * 0.78, 0, -1.62), canvas.darkened(0.12), Vector3(0, 0, s))
		k.cyl(Vector3(0, 0, sx * 1.43), Vector3(0, 1.86, sx * 1.43), 0.03, 0.025, Models.WOOD, 5)
		for z: float in [-1.35, 1.35]:
			k.cyl(Vector3(sx * 0.60, 0.88, z), Vector3(sx * 1.85, 0.02, z * 1.25), 0.010, 0.010, Color(0.70, 0.64, 0.50), 3)
			k.cyl(Vector3(sx * 1.82, -0.1, z * 1.25), Vector3(sx * 1.90, 0.14, z * 1.25), 0.020, 0.016, Models.WOOD, 4)
	k.box(Vector3(0.62, 0.66, 0.3), Vector3(0.36, 0.02, 0.34), canvas.lightened(0.14), Vector3(0, 0, -0.91))
	for s: float in [1.0, -1.0]:
		k.tri_n(Vector3(-1.25, 0, 1.4), Vector3(1.25, 0, 1.4), Vector3(0, 1.75, 1.4), canvas.darkened(0.15), Vector3(0, 0, s))
	k.box(Vector3(0.3, 0.06, 0.1), Vector3(0.7, 0.10, 1.9), Color(0.44, 0.34, 0.24))
	k.cyl(Vector3(-0.05, 0.17, 0.85), Vector3(0.65, 0.17, 0.85), 0.11, 0.11, Color(0.52, 0.30, 0.20), 7)
	_part(k.instance(), Vector3(-3.6, 0, 1.5), 0.5)
	# Feuerstelle
	var f := MeshKit.new()
	for i in 8:
		f.blob(Vector3(cos(TAU * i / 8.0) * 0.5, 0.06, sin(TAU * i / 8.0) * 0.5), Vector3(0.16, 0.13, 0.16), Color(0.45, 0.42, 0.40), 6, 4, 0.1, i)
	Campfire.sticks(f)
	f.blob(Vector3(0, 0.22, 0), Vector3(0.16, 0.24, 0.16), Color(1.0, 0.55, 0.12), 6, 4, 0.15, 3)
	Campfire.tripod(f)
	_part(f.instance(), Vector3.ZERO, 0.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.22)
	glow.light_energy = 1.4
	glow.omni_range = 9.0
	_part(glow, Vector3(0, 0.9, 0), 0.0)
	_part(_smoke(), Vector3(0, 0.6, 0), 0.0)
	# Käfig und Kisten
	var c := MeshKit.new()
	var wood := Models.WOOD
	for i in 5:
		c.box(Vector3(0, 0.05, -0.44 + i * 0.22), Vector3(1.5, 0.08, 0.20), wood.lightened(0.05 * (i % 3)))
		c.box(Vector3(0, 1.02, -0.44 + i * 0.22), Vector3(1.5, 0.05, 0.19), wood.lightened(0.05 * ((i + 1) % 3)))
	for sx: float in [-1.0, 1.0]:
		for z: float in [-0.52, 0.52]:
			c.box(Vector3(sx * 0.72, 0.53, z), Vector3(0.08, 1.0, 0.08), wood.darkened(0.1))
		c.box(Vector3(sx * 0.72, 0.53, 0), Vector3(0.03, 0.05, 1.0), Models.STEEL.darkened(0.2))
	for i in 11:
		for z: float in [-0.52, 0.52]:
			c.cyl(Vector3(-0.60 + i * 0.12, 0.1, z), Vector3(-0.60 + i * 0.12, 0.98, z), 0.014, 0.014, Models.STEEL, 4)
	for i in 7:
		for sx: float in [-0.72, 0.72]:
			c.cyl(Vector3(sx, 0.1, -0.40 + i * 0.133), Vector3(sx, 0.98, -0.40 + i * 0.133), 0.014, 0.014, Models.STEEL, 4)
	c.box(Vector3(0.52, 0.55, -0.57), Vector3(0.12, 0.14, 0.05), Color(0.72, 0.56, 0.22))
	c.blob(Vector3(-0.1, 0.13, 0.05), Vector3(0.45, 0.06, 0.32), Color(0.76, 0.62, 0.32), 7, 3, 0.2, 6)
	Buildings.crate(c, Vector3(0.8, 0.5, 0.6), wood.lightened(0.12), Vector3(1.5, 0, 0.2))
	Buildings.crate(c, Vector3(0.5, 0.26, 0.5), wood.darkened(0.05), Vector3(1.6, 0.5, 0.2))
	Buildings.stamp(c, "barrel1", Buildings.at(1.45, 0, -0.55, 0.4, 0.9))
	c.bevel(Vector3(0.96, 0.22, -0.15), Vector3(0.18, 0.42, 0.32), 0.03, Color(0.34, 0.38, 0.24))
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


## Hindernisse für Leute zu Fuß: Feuer, Zelt, Käfig, Auto
func obstacles() -> Array:
	var o: Array = []
	for q: Array in [[Vector2.ZERO, Vector2.ZERO, 0.75], [Vector2(-4.1, 0.7), Vector2(-3.1, 2.3), 1.3], [Vector2(3.0, 1.5), Vector2(4.6, 2.3), 0.9], [Vector2(-0.1, 4.9), Vector2(2.5, 5.5), 1.2]]:
		var c := Vector2(global_position.x, global_position.z)
		o.append([c + q[0], c + q[1], q[2]])
	return o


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
