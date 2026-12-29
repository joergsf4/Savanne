class_name PoacherCar
extends AnimatableBody3D
## Pritschenwagen der Wilderer. Folgt einer Pistenlinie, wartet versteckt, flieht oder hält an.

const HUB := Vector3(-0.36, 1.16, -0.56)   ## Nabe des Lenkrads

var world: WorldGen
var path := PackedVector2Array()
var run := false
var given_up := false
var v := 0.0
var limit := 10.5             ## m/s auf freier Strecke
var people: Array[Person] = []   ## ausgestiegene Jäger
var stop_for_truck := false   ## hält vor einer Sperre
var _i := 0
var _yaw := 0.0
var _busts: Array[Node3D] = []
var _seed := 1
var _hull := Node3D.new()
var _dust: GPUParticles3D
var _steam: GPUParticles3D
var _top := PackedFloat32Array()   ## Kurventempo je Wegpunkt
var _t := 0.0
var boxed := 0.0              ## so lange steht er schon eingekeilt
var _motor: AudioStreamPlayer3D
var _hiss: AudioStreamPlayer3D


func setup(w: WorldGen, pts: PackedVector2Array, pos: Vector3, sd: int) -> void:
	world = w
	_seed = sd
	sync_to_physics = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var b := BoxShape3D.new()
	b.size = Vector3(1.7, 1.0, 4.0)
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position.y = 0.95
	add_child(cs)
	add_child(_hull)
	_hull.add_child(model())
	_dust = cloud(self, Color(0.88, 0.74, 0.56, 0.42), Vector3(0, 0.3, 2.0), 45 if Game.small else 90, 3.4, 4.0)
	_steam = cloud(self, Color(0.95, 0.95, 0.94, 0.26), Vector3(0, 1.0, -1.6), 12 if Game.small else 22, 2.8, 2.6)
	for x: float in [-0.36, 0.36]:
		var at := Vector3(x, 0.92, -0.15)
		var rim: Array[Vector3] = []
		if x < 0.0:
			for h in Folk.grips(HUB, -0.45, 0.15):
				rim.append(h - at)
		var p := Models.bust(sd + int(x > 0.0) * 4, "poacher", 0.785 - at.y, rim)
		p.position = at
		_hull.add_child(p)
		_busts.append(p)
	_take(pts, Vector2(pos.x, pos.z))
	_motor = AudioKit.attach("raider", self, -3.0, 150.0)
	_hiss = AudioKit.attach("steam", self, -8.0, 60.0)
	reset_physics_interpolation()


## Strecke übernehmen und am nächsten Punkt beginnen. Vor Kurven und in Orten wird gebremst.
func _take(pts: PackedVector2Array, q: Vector2) -> void:
	path = pts
	_i = 0
	_top.resize(path.size())
	for i in range(path.size() - 1, -1, -1):
		var a := path[maxi(i - 2, 0)]
		var c := path[mini(i + 2, path.size() - 1)]
		var bend := absf((path[i] - a).angle_to(c - path[i])) / maxf(a.distance_to(c) * 0.5, 1.0)
		_top[i] = clampf(sqrt(4.5 / maxf(bend, 0.0001)), 4.5, 40.0)
		for pl in world.places:
			if Vector2(pl.pos.x, pl.pos.z).distance_to(path[i]) < float(pl.r) + 10.0:
				_top[i] = minf(_top[i], 8.0)
		if i < path.size() - 1:
			_top[i] = minf(_top[i], sqrt(_top[i + 1] * _top[i + 1] + 8.0 * path[i].distance_to(path[i + 1])))
	for i in path.size() - 1:
		if path[i].distance_to(q) < path[_i].distance_to(q):
			_i = i
	var d := path[mini(_i + 1, path.size() - 1)] - path[maxi(_i - 1, 0)]
	_yaw = atan2(-d.x, -d.y)
	_set_at(q)


## Gibt Gas, wenn möglich vom Verfolger weg. true, wenn dafür die andere Strecke genommen wird.
func flee(from: Vector3, back: PackedVector2Array) -> bool:
	run = true
	var here := Vector2(global_position.x, global_position.z)
	var to := Vector2(from.x, from.z) - here
	var ahead := path[mini(_i + 6, path.size() - 1)] - here
	if back.size() < 20 or ahead.dot(to) <= 0.0:
		return false
	_take(back, here)
	reset_physics_interpolation()
	return true


## Kiste von der Ladefläche werfen, zum Ausweichen
func drop_crate() -> void:
	var b := Crate.new()
	get_parent().add_child(b)
	b.add_to_group("leftover")
	b.add_collision_exception_with(self)
	b.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(randf_range(-0.5, 0.5), 1.35, 2.3))
	b.linear_velocity = -global_basis.z * v * 0.45 + Vector3(0, 2.2, 0) + global_basis.x * randf_range(-1.2, 1.2)
	b.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
	b.reset_physics_interpolation()


## Staubfahne oder Dampf hinter einem Wagen
static func cloud(host: Node3D, col: Color, at: Vector3, n: int, life: float, grow: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.position = at
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-45, -5, -45), Vector3(90, 25, 90))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.7, 0.1, 0.2)
	m.direction = Vector3(0, 1, 0.6)
	m.spread = 30.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 1.8
	m.gravity = Vector3(0.4, 0.5, 0)
	m.scale_min = 0.7
	m.scale_max = 1.3
	var cv := Curve.new()
	cv.max_value = grow
	cv.add_point(Vector2(0, 0.35))
	cv.add_point(Vector2(1, grow * 0.55))
	var ct := CurveTexture.new()
	ct.curve = cv
	m.scale_curve = ct
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	q.material = TruckEffects._soft_material()
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(p)
	return p


## Hindernisse für Leute zu Fuß
func obstacles() -> Array:
	var c := global_position
	var f := global_basis.z * 1.0
	return [[Vector2(c.x - f.x, c.z - f.z), Vector2(c.x + f.x, c.z + f.z), 1.25]]


static func model() -> MeshInstance3D:
	var k := MeshKit.new()
	k.jitter = 0.03
	var col := Color(0.36, 0.34, 0.27)
	var dark := Models.DARK
	var mud := Color(0.50, 0.38, 0.26)
	# Haube, Kotflügel, Kühlergrill
	k.bevel(Vector3(0, 0.76, -1.42), Vector3(1.10, 0.34, 1.16), 0.05, col)
	k.box(Vector3(0, 0.945, -1.42), Vector3(0.05, 0.02, 1.0), col.darkened(0.25))
	for x: float in [-0.3, 0.3]:
		for i in 4:
			k.box(Vector3(x, 0.94, -1.25 + i * 0.07), Vector3(0.22, 0.015, 0.025), dark)
	k.box(Vector3(0, 0.62, 0.35), Vector3(1.60, 0.30, 2.75), col.darkened(0.08))
	k.box(Vector3(0, 0.76, 0.25), Vector3(1.44, 0.03, 0.95), dark)
	k.box(Vector3(0, 0.46, 0.0), Vector3(1.30, 0.12, 3.5), dark)
	k.box(Vector3(0, 0.74, -2.01), Vector3(0.70, 0.28, 0.03), dark)
	for i in 7:
		k.box(Vector3(-0.27 + i * 0.09, 0.74, -2.03), Vector3(0.03, 0.26, 0.02), col.lightened(0.10))
	# Armaturenbrett, umgelegte Scheibe, Sitze
	k.box(Vector3(0, 0.98, -0.84), Vector3(1.46, 0.16, 0.12), col.darkened(0.2))
	k.box(Vector3(0, 1.28, -0.72), Vector3(1.24, 0.40, 0.02), Color(0.36, 0.44, 0.45), Vector3(0.42, 0, 0))
	for x: float in [-0.36, 0.36]:
		k.box(Vector3(x, 1.02, 0.10), Vector3(0.46, 0.50, 0.10), Color(0.24, 0.19, 0.15), Vector3(0.12, 0, 0))
		k.bevel(Vector3(x, 0.83, -0.14), Vector3(0.46, 0.11, 0.48), 0.025, Color(0.28, 0.22, 0.17))
	k.ring(HUB, Basis(Vector3.RIGHT, -0.45) * Vector3.BACK, 0.15, 0.014, dark, 14, 5)
	k.box(HUB, Vector3(0.28, 0.03, 0.02), dark, Vector3(-0.45, 0, 0))
	k.cyl(HUB, Vector3(HUB.x, 1.02, -0.80), 0.025, 0.025, dark, 6)
	for sx: float in [-1.0, 1.0]:
		k.frustum(Vector3(sx * 0.68, 0.60, -1.36), Vector2(0.30, 1.16), Vector2(0.28, 0.80), 0.27, col.darkened(0.05))
		k.frustum(Vector3(sx * 0.74, 0.76, 1.10), Vector2(0.20, 1.10), Vector2(0.18, 0.86), 0.10, col.darkened(0.05))
		k.box(Vector3(sx * 0.805, 0.56, -0.15), Vector3(0.02, 0.18, 1.2), mud)
		k.box(Vector3(sx * 0.86, 0.42, -0.12), Vector3(0.14, 0.05, 1.2), dark)
		k.cyl(Vector3(sx * 0.70, 0.9, -0.85), Vector3(sx * 0.62, 1.55, -0.55), 0.035, 0.035, dark, 6)
		k.cyl(Vector3(sx * 0.62, 1.55, -0.55), Vector3(sx * 0.62, 1.55, 0.45), 0.035, 0.035, dark, 6)
		k.cyl(Vector3(sx * 0.62, 1.55, 0.45), Vector3(sx * 0.70, 0.8, 0.50), 0.035, 0.035, dark, 6)
		k.cyl(Vector3(sx * 0.62, 1.52, 0.45), Vector3(sx * 0.72, 0.95, 1.35), 0.03, 0.03, dark, 5)
		# Ladefläche mit Rippen
		k.box(Vector3(sx * 0.80, 0.95, 1.15), Vector3(0.05, 0.35, 1.25), col)
		for i in 4:
			k.box(Vector3(sx * 0.83, 0.95, 0.62 + i * 0.35), Vector3(0.03, 0.35, 0.05), col.darkened(0.15))
		k.box(Vector3(sx * 0.80, 1.14, 1.15), Vector3(0.09, 0.04, 1.30), dark)
		k.cyl(Vector3(sx * 0.62, 0.78, -1.94), Vector3(sx * 0.62, 0.78, -2.02), 0.12, 0.11, dark, 9)
		k.cyl(Vector3(sx * 0.62, 0.78, -2.01), Vector3(sx * 0.62, 0.78, -2.045), 0.095, 0.085, Color(1, 0.94, 0.75), 9)
		k.box(Vector3(sx * 0.65, 0.66, 1.75), Vector3(0.18, 0.10, 0.04), Color(0.75, 0.1, 0.06))
		k.box(Vector3(sx * 0.42, 1.60, -0.58), Vector3(0.16, 0.13, 0.08), dark)
		k.box(Vector3(sx * 0.42, 1.60, -0.625), Vector3(0.12, 0.09, 0.02), Color(0.98, 0.92, 0.72))
		for z: float in [-1.35, 1.10]:
			k.cyl(Vector3(sx * 0.62, 0.40, z), Vector3(sx * 0.66, 0.40, z), 0.34, 0.40, dark.lightened(0.05), 12)
			k.cyl(Vector3(sx * 0.66, 0.40, z), Vector3(sx * 0.82, 0.40, z), 0.40, 0.40, dark.lightened(0.02), 12)
			k.cyl(Vector3(sx * 0.82, 0.40, z), Vector3(sx * 0.86, 0.40, z), 0.40, 0.34, dark.lightened(0.05), 12)
			k.cyl(Vector3(sx * 0.80, 0.40, z), Vector3(sx * 0.875, 0.40, z), 0.21, 0.19, mud.darkened(0.25), 10)
			k.cyl(Vector3(sx * 0.87, 0.40, z), Vector3(sx * 0.895, 0.40, z), 0.07, 0.06, Models.STEEL, 7)
			for i in 12:
				var a := TAU * (i + 0.5) / 12.0
				k.box(Vector3(sx * 0.74, 0.40 + sin(a) * 0.395, z + cos(a) * 0.395), Vector3(0.20, 0.05, 0.05), dark.darkened(0.2), Vector3(-a, 0, 0))
	k.cyl(Vector3(-0.62, 1.55, 0.45), Vector3(0.62, 1.55, 0.45), 0.035, 0.035, dark, 6)
	k.cyl(Vector3(-0.62, 1.55, -0.55), Vector3(0.62, 1.55, -0.55), 0.035, 0.035, dark, 6)
	k.box(Vector3(0, 0.95, 1.75), Vector3(1.6, 0.35, 0.05), col)
	k.box(Vector3(0, 0.95, 1.79), Vector3(1.2, 0.06, 0.03), col.darkened(0.2))
	k.box(Vector3(0, 0.78, 1.13), Vector3(1.55, 0.03, 1.25), Color(0.28, 0.25, 0.21))
	# Rammbügel mit Seilwinde
	k.box(Vector3(0, 0.48, -2.10), Vector3(1.55, 0.16, 0.12), dark)
	for x: float in [-0.38, 0.38]:
		k.cyl(Vector3(x, 0.50, -2.14), Vector3(x, 1.0, -2.10), 0.035, 0.035, dark, 5)
	k.cyl(Vector3(-0.42, 1.0, -2.10), Vector3(0.42, 1.0, -2.10), 0.035, 0.035, dark, 5)
	k.cyl(Vector3(-0.16, 0.60, -2.12), Vector3(0.16, 0.60, -2.12), 0.06, 0.06, Models.STEEL, 7)
	# Ladung: Kiste, Fell unter der Plane, Kanister, Ersatzrad
	Buildings.crate(k, Vector3(0.66, 0.42, 0.72), Models.WOOD.lightened(0.12), Vector3(-0.36, 0.79, 1.18))
	k.blob(Vector3(0.40, 0.95, 1.15), Vector3(0.28, 0.24, 0.5), Color(0.52, 0.47, 0.36), 8, 5, 0.08, 3)
	k.box(Vector3(0.40, 1.03, 1.30), Vector3(0.58, 0.31, 0.03), Color(0.74, 0.64, 0.44))
	k.bevel(Vector3(0.62, 0.98, 0.66), Vector3(0.16, 0.40, 0.28), 0.03, Color(0.34, 0.38, 0.24))
	Buildings.tyre(k, Vector3(0, 0.98, 1.90), Vector3.BACK, 0.34, 0.18, mud.darkened(0.25))
	return k.instance()


func hide_away(h: bool) -> void:
	visible = not h
	(get_child(0) as CollisionShape3D).disabled = h


func at_end() -> bool:
	return _i >= path.size() - 2


## Aufgeben: Der Wagen rollt aus, dann steigen die Jäger mit erhobenen Händen aus.
func surrender() -> void:
	if given_up:
		return
	given_up = true
	run = false
	_t = 0.0
	if v < 0.1:
		_get_out()


func _get_out() -> void:
	for i in 2:
		_busts[i].visible = false
		var p := Person.new()
		add_child(p)
		p.top_level = true
		p.setup(_seed + i * 4, "poacher")
		p.hands_up = true
		var g := global_position + global_basis.x * (1.8 if i == 1 else -1.8) + global_basis.z * 0.3
		p.global_position = world.ground(g.x, g.z)
		p.rotation.y = _yaw + PI
		people.append(p)


## Freier Weg bis zum Wagen des Spielers, wenn der in der Fahrspur steht
func _gap(t: Truck) -> float:
	var l := global_transform.affine_inverse() * t.global_position
	if l.z > 0.0 or absf(l.x) > 1.9:
		return INF
	return maxf(-l.z - 4.4, 0.0)


func _sound() -> void:
	if _motor == null:
		return
	var on := visible and (run or v > 0.3)
	if _motor.playing != on:
		_motor.playing = on
	_motor.pitch_scale = 0.62 + fmod(v, 6.5) * 0.055 + v * 0.028
	var hiss := visible and given_up and v < 3.0 and _t < 60.0
	if _hiss.playing != hiss:
		_hiss.playing = hiss


func _set_at(q: Vector2) -> void:
	var g := world.ground(q.x, q.y)
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var r := Vector3(cos(_yaw), 0, -sin(_yaw))
	var a := world.height_at(q.x + f.x * 1.3, q.y + f.z * 1.3) - world.height_at(q.x - f.x * 1.3, q.y - f.z * 1.3)
	var b := world.height_at(q.x + r.x * 0.8, q.y + r.z * 0.8) - world.height_at(q.x - r.x * 0.8, q.y - r.z * 0.8)
	var z := -(f * 2.6 + Vector3(0, a, 0)).normalized()
	var x := (r * 1.6 + Vector3(0, b, 0)).normalized()
	var y := z.cross(x).normalized()
	global_transform = Transform3D(Basis(y.cross(z).normalized(), y, z), g)


func _physics_process(dt: float) -> void:
	var t := Game.truck
	if t == null or not is_instance_valid(t):
		return
	if given_up and people.is_empty() and v < 0.1:
		_get_out()
	_t += dt
	var want := 0.0
	var pos := Vector2(global_position.x, global_position.z)
	if run and not at_end():
		var d := WorldGen.flat_dist(t.global_position, global_position)
		if stop_for_truck:
			want = clampf((d - 15.0) * 0.55, 0.0, limit)
		else:
			# Wer dicht auffährt, treibt sie an; wer abreißen lässt, holt sie wieder ein
			want = limit * remap(clampf(d, 12.0, 22.0), 12.0, 22.0, 1.18, 1.0)
			if d > 40.0:
				want = lerpf(limit, 6.0, clampf((d - 40.0) / 60.0, 0.0, 1.0))
			# Wer ihnen den Weg versperrt, bringt sie zum Stehen
			var free := _gap(t)
			if free < v * v / 10.0 + 6.0:
				want = minf(want, maxf(t.linear_velocity.dot(-global_basis.z), 0.0) + maxf(free - 3.0, 0.0) * 0.8)
			boxed = boxed + dt if v < 1.0 and free < 9.0 else maxf(boxed - dt, 0.0)
		want = minf(want, _top[_i])
	v = move_toward(v, want, dt * (4.0 if want > v else 8.0 if run else 5.0))
	_sound()
	_dust.emitting = visible and v > 3.0
	_dust.amount_ratio = clampf(v / 15.0, 0.15, 1.0)
	_steam.emitting = given_up and visible
	if v < 0.02:
		return
	while _i < path.size() - 2 and path[_i + 1].distance_to(pos) < 3.0:
		_i += 1
	var to := path[_i + 1] - pos
	var was := _yaw
	_yaw = rotate_toward(_yaw, atan2(-to.x, -to.y), dt * 1.8)
	# Aufbau legt sich in die Kurve und wippt
	var lean := clampf(wrapf(_yaw - was, -PI, PI) / dt * v * 0.012, -0.10, 0.10)
	_hull.rotation.z = lerpf(_hull.rotation.z, -lean + sin(_t * 9.0) * 0.0010 * v, 1.0 - exp(-dt * 6.0))
	_hull.rotation.x = lerpf(_hull.rotation.x, clampf(want - v, -4.0, 4.0) * 0.012 + sin(_t * 13.0) * 0.0007 * v, 1.0 - exp(-dt * 6.0))
	_set_at(pos + Vector2(-sin(_yaw), -cos(_yaw)) * v * dt)
