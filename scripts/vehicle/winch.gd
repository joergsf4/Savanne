class_name Winch
extends Node3D
## Seilwinde vorne am Auto. Das Seil zieht nur, nie drückt es.

const MAX_LEN := 30.0
const K := 65000.0
const C := 3500.0
const REEL := 0.55

signal attached_to(body: RigidBody3D)

var truck: Truck
var attached := false
var length := 0.0
var tension := 0.0
var shown := 0.0                 ## geglätteter Zug für die Anzeige
var target_body: RigidBody3D
var local_point := Vector3.ZERO
var candidate := {}
var in_reel := 0.0
var _mesh := MeshInstance3D.new()
var _hook := MeshInstance3D.new()
var _seg: Array[MeshInstance3D] = []
var _t := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.022
	cm.height = 1.0
	cm.radial_segments = 5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.35, 0.15)
	cm.material = m
	for i in 10:
		var s := MeshInstance3D.new()
		s.mesh = cm
		s.visible = false
		add_child(s)
		_seg.append(s)
	var marker := SphereMesh.new()
	marker.radius = 0.22
	marker.height = 0.44
	marker.radial_segments = 8
	marker.rings = 4
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(1.0, 0.72, 0.2, 0.75)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.no_depth_test = true
	marker.material = mm
	_hook.mesh = marker
	_hook.visible = false
	add_child(_hook)


func max_force() -> float:
	return float(truck.spec.winch[1 if Game.has_upgrade("winch") else 0])


func origin() -> Vector3:
	return truck.global_transform * (truck.spec.winch_at as Vector3)


func anchor() -> Vector3:
	if target_body != null and is_instance_valid(target_body):
		return target_body.global_transform * local_point
	return local_point


## Bester Ankerpunkt: nah und möglichst vor dem Auto.
func find_candidate() -> Dictionary:
	var o := origin()
	var f := -truck.global_basis.z
	var best := {}
	var bs := INF
	for n in get_tree().get_nodes_in_group("winchable"):
		var b := n as RigidBody3D
		var p := b.global_position + Vector3(0, 0.2, 0)
		var d := p.distance_to(o)
		if d < MAX_LEN and f.dot((p - o).normalized()) > -0.2:
			var s := d - 40.0
			if s < bs:
				bs = s
				best = {"body": b, "pos": p, "name": b.get_meta("label", "Hindernis")}
	if Game.terrain != null:
		for p in Game.terrain.anchors_near(o, MAX_LEN):
			var dir := (p - o).normalized()
			var fd := f.dot(dir)
			if fd < 0.35:
				continue
			var s := p.distance_to(o) * (2.2 - fd)
			if s < bs:
				bs = s
				best = {"body": null, "pos": p, "name": "Ankerpunkt"}
	return best


func attach(c: Dictionary) -> void:
	if c.is_empty():
		return
	target_body = c.body
	local_point = c.pos if target_body == null else target_body.to_local(c.pos)
	attached = true
	length = origin().distance_to(anchor()) + 0.3
	attached_to.emit(target_body)
	Game.sfx("clank")


func detach() -> void:
	attached = false
	target_body = null
	tension = 0.0


func toggle() -> void:
	if not truck.has_winch():
		Game.toast("%s hat keine Winde" % truck.spec.name)
	elif attached:
		detach()
		Game.toast("Seil eingeholt")
	elif candidate.is_empty():
		Game.toast("Kein Ankerpunkt in Reichweite (30 m, vor dem Auto)")
	else:
		attach(candidate)
		Game.toast("Haken sitzt. %s zieht ein, %s gibt Seil" % [Game.glyph("reel_in"), Game.glyph("reel_out")])


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("winch") and truck.controls_enabled:
		toggle()


func _physics_process(dt: float) -> void:
	if not attached:
		_t -= dt
		if _t <= 0.0:
			_t = 0.2
			candidate = find_candidate() if truck.has_winch() and truck.speed_kmh() < 8.0 else {}
		return
	if target_body != null and not is_instance_valid(target_body):
		detach()
		return
	if not Game.auto_test:
		in_reel = Input.get_action_strength("reel_in") - Input.get_action_strength("reel_out")
	var a := origin()
	var b := anchor()
	var d := a.distance_to(b)
	if d > MAX_LEN + 8.0:
		detach()
		Game.toast("Das Seil ist abgerissen")
		return
	if in_reel > 0.1 and tension < max_force() * 0.95:
		length = maxf(minf(length, d + 0.2) - REEL * in_reel * dt * lerpf(1.6, 0.35, clampf(tension / max_force(), 0, 1)), 1.6)
	elif in_reel < -0.1:
		length = minf(length + REEL * 1.8 * dt, MAX_LEN + 5.0)
	# Rutschkupplung: über dem Zuglimit gibt die Trommel nach
	if K * (d - length) > max_force():
		length = d - max_force() / K
	tension = 0.0
	if d > length and d > 0.5:
		var dir := (b - a) / d
		var va := truck.linear_velocity + truck.angular_velocity.cross(a - truck.global_transform * truck.center_of_mass)
		var vb := Vector3.ZERO
		if target_body != null:
			vb = target_body.linear_velocity + target_body.angular_velocity.cross(b - target_body.global_position)
		tension = clampf(K * (d - length) + C * (vb - va).dot(dir), 0.0, max_force())
		truck.apply_force(dir * tension, a - truck.global_position)
		if target_body != null:
			target_body.apply_force(-dir * tension, b - target_body.global_position)


func _process(dt: float) -> void:
	shown = lerpf(shown, tension, 1.0 - exp(-dt * 3.0))
	_hook.visible = not attached and not candidate.is_empty() and truck.controls_enabled and Game.playing
	if _hook.visible:
		_hook.global_position = candidate.pos
	if not attached:
		for s in _seg:
			s.visible = false
		return
	var a: Vector3 = truck.get_global_transform_interpolated() * (truck.spec.winch_at as Vector3)
	var b := local_point
	if target_body != null and is_instance_valid(target_body):
		b = target_body.get_global_transform_interpolated() * local_point
	var slack := maxf(length - a.distance_to(b), 0.0)
	var sag := minf(sqrt(slack) * 0.7, 0.9)
	var prev := a
	for i in _seg.size():
		var t := float(i + 1) / _seg.size()
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var s := _seg[i]
		s.visible = true
		var dir := p - prev
		var l := maxf(dir.length(), 0.001)
		var y := dir / l
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		s.global_transform = Transform3D(Basis(x, y * l, x.cross(y)), (p + prev) * 0.5)
		prev = p
