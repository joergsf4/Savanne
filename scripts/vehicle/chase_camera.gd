class_name ChaseCamera
extends Camera3D
## Verfolgerkamera mit freiem Umsehen, dazu Motorhauben- und Cockpitansicht.

var truck: Truck
var mode := 0
var _yaw := 0.0
var _pitch := 0.0
var _idle := 0.0
var _heading := 0.0
var _pos := Vector3.ZERO
var _init_done := false
var _dist := 7.4
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	near = 0.12
	far = 4200.0
	fov = 62.0
	process_priority = 10
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("camera") and truck.controls_enabled:
		mode = (mode + 1) % 3
		_yaw = 0.0
		_pitch = 0.0
	elif e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= (e as InputEventMouseMotion).relative.x * 0.005
		_pitch = clampf(_pitch - (e as InputEventMouseMotion).relative.y * 0.004, -0.5, 0.9)
		_idle = 0.0


## Umsehen durch Wischen
func look(d: Vector2) -> void:
	_yaw -= d.x
	_pitch = clampf(_pitch - d.y * 0.8, -0.5, 0.9)
	_idle = 0.0


func snap() -> void:
	_init_done = false


func _process(dt: float) -> void:
	if truck == null or not is_instance_valid(truck):
		return
	var look := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	if look.length() > 0.05:
		_yaw -= look.x * dt * 2.6
		_pitch = clampf(_pitch + look.y * dt * 1.6, -0.5, 0.9)
		_idle = 0.0
	else:
		_idle += dt
		if _idle > 1.6 and truck.speed_kmh() > 6.0:
			var q := 1.0 - exp(-dt * 1.8)
			_yaw = lerp_angle(_yaw, 0.0, q)
			_pitch = lerpf(_pitch, 0.0, q)
	var t := truck.get_global_transform_interpolated()
	truck.driver.visible = mode != 2
	truck.glass.visible = mode != 2
	if mode > 0:
		var eye: Vector3 = truck.spec.eye_hood if mode == 1 else truck.spec.eye
		if truck.bike:
			# Der Kopf bleibt in der Kurve gerader als das Motorrad
			t.basis = t.basis.slerp(Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)), 0.45)
		near = 0.05 if mode == 2 else 0.12
		fov = 68.0 if mode == 1 else 75.0
		global_transform = t * Transform3D(Basis.from_euler(Vector3(-_pitch + (float(truck.spec.look) if mode == 2 else -0.05), _yaw, 0)), eye)
		return
	near = 0.12
	fov = 58.0 + clampf(truck.speed_kmh() * 0.09, 0.0, 9.0)
	var f := -t.basis.z
	var h := atan2(-f.x, -f.z)
	if not _init_done:
		_heading = h
	var flat := Vector2(truck.linear_velocity.x, truck.linear_velocity.z)
	if truck.forward_speed() > 4.0:
		# Ein Stück in Fahrtrichtung statt nur über die Haube schauen
		h = lerp_angle(h, atan2(-flat.x, -flat.y), 0.35) - truck.steer * clampf(truck.forward_speed() / 14.0, 0.0, 1.0) * 0.22
	_heading = lerp_angle(_heading, h, 1.0 - exp(-dt * 3.2))
	var dist: float = truck.spec.cam[2 if truck.trailer != null else (1 if truck.winch.attached else 0)]
	_dist = lerpf(_dist, dist, 1.0 - exp(-dt * 2.0)) if _init_done else dist
	var b := Basis.from_euler(Vector3(-0.24 - _pitch, _heading + _yaw, 0))
	var focus := t.origin + Vector3(0, 1.35 if truck.kind != "berge" else 1.7, 0)
	var want := focus + b * Vector3(0, 0, _dist)
	if truck.world != null:
		want.y = maxf(want.y, truck.world.height_at(want.x, want.z) + 0.7)
	want = _clear(focus, want)
	if not _init_done:
		_pos = want - t.origin
		_init_done = true
	_pos = _pos.lerp(want - t.origin, 1.0 - exp(-dt * 9.0))
	global_position = t.origin + _pos
	look_at(focus + Vector3(0, 0.15, 0))


## Vor Hütten und Häusern näher heran, statt durchs Dach zu schauen
func _clear(focus: Vector3, want: Vector3) -> Vector3:
	_ray.from = focus
	_ray.to = want
	_ray.collision_mask = 1
	_ray.exclude = [truck.get_rid()] if truck.trailer == null else [truck.get_rid(), truck.trailer.get_rid()]
	var hit := truck.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or not (hit.collider as Node).get_parent() is Settlement:
		return want
	return focus + (want - focus) * maxf((focus.distance_to(hit.position) - 0.5) / focus.distance_to(want), 0.35)
