class_name Crate
extends RigidBody3D
## Abgeworfene Holzkiste. Zerplatzt, wenn der Wagen sie erwischt, statt ihn umzuwerfen.

const SIZE := Vector3(0.75, 0.5, 0.55)

static var _box: ArrayMesh
static var _slat: ArrayMesh
var _boards: Array[Node3D] = []
var _vel: Array[Vector3] = []
var _t := 0.0


func _init() -> void:
	mass = 16.0
	# Eigene Ebene: Räder und Karosserie sehen nur Ebene 1
	collision_layer = 8
	collision_mask = 1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var x := BoxShape3D.new()
	x.size = SIZE
	var cs := CollisionShape3D.new()
	cs.shape = x
	add_child(cs)
	if _box == null:
		var k := MeshKit.new()
		Buildings.crate(k, SIZE, Models.WOOD.lightened(0.16), Vector3(0, -SIZE.y * 0.5, 0))
		for sx: float in [-0.3, 0.3]:
			k.box(Vector3(sx, 0, 0), Vector3(0.05, 0.53, 0.59), Models.WOOD.darkened(0.20))
		k.box(Vector3(0, 0.02, -0.29), Vector3(0.24, 0.13, 0.01), Color(0.20, 0.17, 0.14))
		_box = k.instance().mesh
		var s := MeshKit.new()
		s.box(Vector3(-0.05, 0, 0), Vector3(0.52, 0.03, 0.13), Models.WOOD.lightened(0.14))
		s.frustum(Vector3(0.21, 0, 0), Vector2(0.03, 0.13), Vector2(0.02, 0.03), 0.14, Models.WOOD.lightened(0.28), Vector2(0, 0.03), Vector3(0, 0, -PI * 0.5))
		_slat = s.instance().mesh
	var m := k_mesh(_box)
	add_child(m)


static func k_mesh(a: ArrayMesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = a
	return m


func _physics_process(dt: float) -> void:
	if not _boards.is_empty():
		_fly(dt)
		return
	var t := Game.truck
	if t == null or not is_instance_valid(t):
		return
	var l := t.to_local(global_position)
	if absf(l.x) < 1.25 and absf(l.z) < 2.6 and absf(l.y) < 1.6:
		_burst(t.linear_velocity)


func _burst(v: Vector3) -> void:
	freeze = true
	collision_mask = 0
	(get_child(1) as Node3D).visible = false
	for i in 9:
		var b := k_mesh(_slat)
		add_child(b)
		b.top_level = true
		b.global_position = global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.4), randf_range(-0.3, 0.3))
		b.rotation = Vector3(randf(), randf(), randf()) * TAU
		_boards.append(b)
		_vel.append(v * randf_range(0.5, 1.05) + Vector3(randf_range(-3.5, 3.5), randf_range(1.5, 5.0), randf_range(-3.5, 3.5)))
	Game.sfx_at("splinter", global_position, 2.0, 80.0)


func _fly(dt: float) -> void:
	_t += dt
	for i in _boards.size():
		var b := _boards[i]
		_vel[i].y -= 9.8 * dt
		b.global_position += _vel[i] * dt
		var g := Game.world.height_at(b.global_position.x, b.global_position.z) + 0.03
		if b.global_position.y < g:
			b.global_position.y = g
			b.rotation = Vector3(0, b.rotation.y, 0)
			_vel[i] = Vector3.ZERO
		elif _vel[i].length() > 0.5:
			b.rotate_x(dt * 7.0)
	if _t > 6.0:
		queue_free()
