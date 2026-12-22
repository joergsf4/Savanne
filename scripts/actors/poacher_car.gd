class_name PoacherCar
extends AnimatableBody3D
## Pritschenwagen der Wilderer. Folgt einer Pistenlinie, wartet versteckt, flieht oder hält an.

var world: WorldGen
var path := PackedVector2Array()
var run := false
var given_up := false
var v := 0.0
var limit := 10.5             ## m/s auf freier Strecke
var stop_for_truck := false   ## hält vor einer Sperre
var _i := 0
var _yaw := 0.0
var _busts: Array[Node3D] = []
var _seed := 1


func setup(w: WorldGen, pts: PackedVector2Array, pos: Vector3, sd: int) -> void:
	world = w
	path = pts
	_seed = sd
	sync_to_physics = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var b := BoxShape3D.new()
	b.size = Vector3(1.7, 1.0, 4.0)
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position.y = 0.95
	add_child(cs)
	add_child(model())
	for x: float in [-0.36, 0.36]:
		var p := Models.bust(sd + int(x > 0.0) * 4, "poacher")
		p.position = Vector3(x, 0.92, -0.15)
		add_child(p)
		_busts.append(p)
	var q := Vector2(pos.x, pos.z)
	for i in path.size() - 1:
		if path[i].distance_to(q) < path[_i].distance_to(q):
			_i = i
	var d := path[mini(_i + 1, path.size() - 1)] - path[maxi(_i - 1, 0)]
	_yaw = atan2(-d.x, -d.y)
	_set_at(q)
	reset_physics_interpolation()


static func model() -> MeshInstance3D:
	var k := MeshKit.new()
	k.jitter = 0.02
	var col := Color(0.36, 0.34, 0.27)
	k.box(Vector3(0, 0.70, -1.45), Vector3(1.60, 0.42, 1.15), col)
	k.box(Vector3(0, 0.62, 0.35), Vector3(1.64, 0.34, 2.75), col.darkened(0.08))
	k.box(Vector3(0, 0.98, -0.88), Vector3(1.5, 0.10, 0.10), Models.DARK)
	for sx: float in [-1.0, 1.0]:
		k.cyl(Vector3(sx * 0.70, 0.9, -0.85), Vector3(sx * 0.62, 1.55, -0.55), 0.035, 0.035, Models.DARK, 5)
		k.cyl(Vector3(sx * 0.62, 1.55, -0.55), Vector3(sx * 0.62, 1.55, 0.45), 0.035, 0.035, Models.DARK, 5)
		k.cyl(Vector3(sx * 0.62, 1.55, 0.45), Vector3(sx * 0.70, 0.8, 0.50), 0.035, 0.035, Models.DARK, 5)
		k.box(Vector3(sx * 0.80, 0.95, 1.15), Vector3(0.05, 0.35, 1.25), col)
		k.box(Vector3(sx * 0.55, 0.74, -2.04), Vector3(0.22, 0.16, 0.04), Color(1, 0.94, 0.75))
		k.box(Vector3(sx * 0.65, 0.66, 1.75), Vector3(0.18, 0.10, 0.04), Color(0.75, 0.1, 0.06))
		for z: float in [-1.35, 1.10]:
			k.cyl(Vector3(sx * 0.62, 0.40, z), Vector3(sx * 0.86, 0.40, z), 0.40, 0.40, Models.DARK, 12)
			k.cyl(Vector3(sx * 0.80, 0.40, z), Vector3(sx * 0.875, 0.40, z), 0.21, 0.19, Models.STEEL.darkened(0.15), 10)
	k.cyl(Vector3(-0.62, 1.55, 0.45), Vector3(0.62, 1.55, 0.45), 0.035, 0.035, Models.DARK, 5)
	k.cyl(Vector3(-0.62, 1.55, -0.55), Vector3(0.62, 1.55, -0.55), 0.035, 0.035, Models.DARK, 5)
	k.box(Vector3(0, 0.95, 1.75), Vector3(1.6, 0.35, 0.05), col)
	k.box(Vector3(0, 0.48, -2.10), Vector3(1.55, 0.16, 0.12), Models.DARK)
	k.box(Vector3(-0.3, 1.0, 1.1), Vector3(0.7, 0.4, 0.9), Models.WOOD)
	k.blob(Vector3(0.40, 0.95, 1.1), Vector3(0.28, 0.24, 0.5), Color(0.52, 0.47, 0.36), 7, 4, 0.08, 3)
	return k.instance()


func hide_away(h: bool) -> void:
	visible = not h
	(get_child(0) as CollisionShape3D).disabled = h


func at_end() -> bool:
	return _i >= path.size() - 2


func surrender() -> void:
	if given_up:
		return
	given_up = true
	run = false
	for i in 2:
		_busts[i].visible = false
		var p := Person.new()
		p.setup(_seed + i * 4, "poacher")
		p.hands_up = true
		get_parent().add_child(p)
		p.add_to_group("leftover")
		var side := global_basis.x * (1.7 if i == 1 else -1.7)
		var g := global_position + side
		p.global_position = world.ground(g.x, g.z)
		p.rotation.y = _yaw + PI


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
	var want := 0.0
	var pos := Vector2(global_position.x, global_position.z)
	if run and not at_end():
		var d := WorldGen.flat_dist(t.global_position, global_position)
		if stop_for_truck:
			want = clampf((d - 15.0) * 0.55, 0.0, limit)
		else:
			# Wartet nicht, lässt sich aber einholen
			want = 5.0 if d > 90.0 else (limit * 1.12 if d < 13.0 else limit)
	v = move_toward(v, want, dt * (3.0 if want > v else 6.0))
	if v < 0.02:
		return
	while _i < path.size() - 2 and path[_i + 1].distance_to(pos) < 3.0:
		_i += 1
	var to := path[_i + 1] - pos
	_yaw = rotate_toward(_yaw, atan2(-to.x, -to.y), dt * 1.8)
	_set_at(pos + Vector2(-sin(_yaw), -cos(_yaw)) * v * dt)
