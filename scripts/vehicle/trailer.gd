class_name Trailer
extends RigidBody3D
## Einachsanhänger: eigene Federung und Reifen, hängt an einem Kugelgelenk am Truck.
## Der Nullpunkt liegt auf Höhe der Radnaben, vorne ist -Z.

const TONGUE := Vector3(0, 0.20, -2.05)    ## Kupplung am Anhänger
const EMPTY := 340.0
const DROOP := 0.14
const BUMP := 0.13
const MAX_LOAD := 1.7                      ## je Rad, in Gewichten des Anhängers (Ruhe: 0,5)
const SWAY := 0.45
const MAX_YAW := 1.02                      ## ab hier drückt die Deichsel dagegen

var truck: Truck
var kind := ""
var shake := 0.0
var wheels: Array[TruckWheel] = []
var joint := PinJoint3D.new()
var _spring := 20000.0
var _damp := 2000.0
var _vis: Array[Node3D] = []
var _query := PhysicsRayQueryParameters3D.new()
var _prev_v := Vector3.ZERO
var _accel := Vector3.ZERO
var _warm := 0
var _box := CollisionShape3D.new()


func setup(t: Truck, k: String, load_mass: float) -> void:
	truck = t
	kind = k
	mass = EMPTY + load_mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, lerpf(0.12, 0.42, clampf(load_mass / mass, 0.0, 1.0)), -0.12)
	inertia = Vector3(0.75, 0.90, 0.42) * mass
	_spring = mass * 9.81 * 0.5 / 0.10
	_damp = 2.0 * sqrt(_spring * mass * 0.5) * 0.32
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.25
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	physics_material_override = pm
	var b := BoxShape3D.new()
	b.size = Vector3(1.50, 0.62, 2.50)
	_box.shape = b
	_box.position = Vector3(0, 0.58, 0.05)
	add_child(_box)
	for sx: float in [-1.0, 1.0]:
		var w := TruckWheel.new()
		w.side = sx
		w.pos = Vector3(sx * 0.90, 0, 0)
		w.inertia = 1.3
		wheels.append(w)
		var piv := Node3D.new()
		piv.add_child(TruckModel.wheel(TruckWheel.R))
		piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(piv)
		_vis.append(piv)
	_build()
	_query.exclude = [get_rid(), truck.get_rid()]
	_query.collision_mask = 1
	add_collision_exception_with(truck)


## Anhänger hinter das Auto stellen und einhängen.
func hook_up() -> void:
	# Immer ein frisches Gelenk: ein altes behielte seinen früheren Ankerpunkt
	if joint.is_inside_tree():
		joint.get_parent().remove_child(joint)
	joint.free()
	joint = PinJoint3D.new()
	var fit := pose_behind(truck, [get_rid(), truck.get_rid()])
	var t: Transform3D = fit.pose
	# Steht doch etwas im Weg, bleibt der Kasten durchlässig, bis er frei ist. Sonst schleudert ihn die Physik weg.
	_box.disabled = not fit.free
	var space := get_world_3d().direct_space_state
	var hitch := truck.global_transform * (truck.spec.hitch as Vector3)
	for k in 3:
		# Feder gleich ins Gleichgewicht: messen, dann um die Kupplung nachstellen
		global_transform = t
		for w in wheels:
			w.hub = -0.08
			w.contact = true
			_suspension(w, space, t.basis.y, 1.0)
		if k < 2:
			var d0 := wheels[0].hub + 0.007
			var d1 := wheels[1].hub + 0.007
			var bs := t.basis.rotated(t.basis.x, -(d0 + d1) * 0.5 / 2.06)
			bs = bs.rotated(t.basis.z, (d1 - d0) / 1.8).orthonormalized()
			t = Transform3D(bs, hitch - bs * TONGUE)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	linear_velocity = truck.linear_velocity
	angular_velocity = Vector3.ZERO
	_prev_v = linear_velocity
	_accel = Vector3.ZERO
	shake = 0.0
	_warm = 0
	for w in wheels:
		w.omega = 0.0
		w.zx = 0.0
		w.zy = 0.0
	get_parent().add_child(joint)
	joint.global_position = hitch
	joint.node_a = joint.get_path_to(truck)
	joint.node_b = joint.get_path_to(self)
	reset_physics_interpolation()


## Lage hinter dem Auto: Kupplung auf Kupplung, beide Räder auf dem Boden. Gerade oder,
## falls dort etwas steht, schräg daran vorbei. {"pose": Transform3D, "free": bool}
static func pose_behind(tr: Truck, exclude: Array[RID]) -> Dictionary:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.9, 0.5, 2.7)
	q.shape = b
	q.exclude = exclude
	var space := tr.get_world_3d().direct_space_state
	var first := {}
	for a: float in [0.0, 0.2, -0.2, 0.4, -0.4, 0.6, -0.6, 0.9, -0.9]:
		var t := _on_ground(tr, a, space, exclude)
		q.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, 0.68, 0.05))
		if space.intersect_shape(q, 1).is_empty():
			return {"pose": t, "free": true}
		if first.is_empty():
			first = {"pose": t, "free": false}
	return first


static func _on_ground(tr: Truck, yaw: float, space: PhysicsDirectSpaceState3D, exclude: Array[RID]) -> Transform3D:
	var tt := tr.global_transform
	var hitch := tt * (tr.spec.hitch as Vector3)
	var back := tt.basis.z.rotated(Vector3.UP, yaw)
	back.y = 0.0
	back = back.normalized()
	var side := Vector3.UP.cross(back).normalized()
	var ray := PhysicsRayQueryParameters3D.new()
	ray.exclude = exclude
	var bs := Basis(side, Vector3.UP, back)
	for k in 3:
		var axle := hitch - bs * TONGUE
		var h := [0.0, 0.0]
		for i in 2:
			var p := axle + bs.x * (0.9 if i == 1 else -0.9)
			ray.from = Vector3(p.x, hitch.y + 1.2, p.z)
			ray.to = ray.from + Vector3.DOWN * 5.0
			var hit := space.intersect_ray(ray)
			h[i] = (hit.position as Vector3).y if not hit.is_empty() else hitch.y - 0.6
		var roll := clampf(atan2(float(h[1]) - float(h[0]), 1.8), -0.45, 0.45)
		var x := (side * cos(roll) + Vector3.UP * sin(roll)).normalized()
		# Höhe der Achse über dem Boden, daraus die Neigung um die Kupplung
		var rise := (float(h[0]) + float(h[1])) * 0.5 + TruckWheel.R / cos(roll) - hitch.y
		var l := Vector2(TONGUE.y, TONGUE.z).length()
		var pitch := asin(clampf(rise / l, -0.6, 0.6)) + atan2(TONGUE.y, -TONGUE.z)
		var z := (back * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		x = (x - z * x.dot(z)).normalized()
		bs = Basis(x, z.cross(x), z)
	return Transform3D(bs, hitch - bs * TONGUE)


func _clear_box() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box.shape
	q.transform = global_transform * _box.transform
	q.exclude = [get_rid(), truck.get_rid()]
	_box.disabled = not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func unhook() -> void:
	joint.queue_free()
	freeze = true
	if truck != null:
		remove_collision_exception_with(truck)
	truck = null
	add_to_group("leftover")


func tipped() -> bool:
	return global_basis.y.y < 0.35


## Kurz nach dem Ankuppeln zählt kein Rütteln
func settled() -> bool:
	return _warm > 240


## Abstand der beiden Kupplungshälften, für Tests
func gap() -> float:
	return (truck.global_transform * (truck.spec.hitch as Vector3)).distance_to(global_transform * TONGUE)


func _physics_process(dt: float) -> void:
	if truck == null or not is_instance_valid(truck):
		return
	var up := global_basis.y
	var space := get_world_3d().direct_space_state
	var com := global_transform * center_of_mass
	for w in wheels:
		_suspension(w, space, up, dt)
		w.fx = 0.0
		w.fy = 0.0
		# Auflaufbremse: bremst mit dem Zugwagen mit
		w.brake = truck.brake_cmd * 0.45
		if w.contact:
			var sp: Array = Truck.SURF[w.surface]
			w.right = (-global_basis.z).cross(w.normal).normalized()
			w.fwd = w.normal.cross(w.right).normalized()
			var v := linear_velocity + angular_velocity.cross(w.point - com)
			w.vx = v.dot(w.fwd)
			w.vy = v.dot(w.right)
			w.mu = sp[0]
			w.roll_res = w.load_n * (float(sp[1]) * 0.8) * TruckWheel.R
	var h := dt / Truck.SUBSTEPS
	for s in Truck.SUBSTEPS:
		for w in wheels:
			var f := w.tyre(h)
			w.fx += f.x / Truck.SUBSTEPS
			w.fy += f.y / Truck.SUBSTEPS
			w.omega -= f.x * TruckWheel.R * h / w.inertia
			w.omega = move_toward(w.omega, 0.0, (w.brake + w.roll_res) * h / w.inertia)
	for w in wheels:
		if w.contact:
			apply_force(w.normal * w.load_n + w.fwd * w.fx + w.right * w.fy, w.point - global_position)
		w.angle = fmod(w.angle + w.omega * dt, TAU)
	_limit_yaw()
	_warm += 1
	if _box.disabled and _warm % 12 == 0:
		_clear_box()
	var a := (linear_velocity - _prev_v) / dt
	_prev_v = linear_velocity
	_accel = _accel.lerp(a, 1.0 - exp(-dt / 0.05))
	shake = lerpf(shake, Truck.rattle_of(_accel, global_basis.y), 1.0 - exp(-dt / 0.6)) if settled() else 0.0


## Verhindert, dass sich der Anhänger beim Rangieren ins Auto dreht.
func _limit_yaw() -> void:
	var up := truck.global_basis.y
	var yaw := (-truck.global_basis.z).signed_angle_to(-global_basis.z, up)
	var rate := (angular_velocity - truck.angular_velocity).dot(up)
	if not tipped():
		# Reibung in der Kupplung bremst das Schlingern; schwere oder lange Zugwagen beruhigen noch mehr
		var c := clampf(-rate * (float(truck.spec.tame) - 1.0 + SWAY) * mass * 1.2, -4000.0, 4000.0)
		apply_torque(up * c)
		truck.apply_torque(-up * c)
	if absf(yaw) > MAX_YAW and not tipped():
		# Blech auf Blech: hält auf, federt aber nicht zurück
		var m := clampf(-(yaw - signf(yaw) * MAX_YAW) * 60000.0 - rate * 8000.0, -28000.0, 28000.0)
		if rate * yaw < 0.0:
			m *= 0.15
		apply_torque(up * m)
		truck.apply_torque(-up * m)


func _suspension(w: TruckWheel, space: PhysicsDirectSpaceState3D, up: Vector3, dt: float) -> void:
	var hubw := global_transform * w.pos
	var best := -INF
	var was := w.contact
	w.contact = false
	for o: float in [0.0, 0.26, -0.26]:
		var drop := sqrt(TruckWheel.R * TruckWheel.R - o * o)
		var top := hubw - global_basis.z * o + up * 0.45
		_query.from = top
		_query.to = top - up * (0.45 + DROOP + drop)
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			continue
		var c := drop + 0.45 - (hit.position as Vector3).distance_to(top)
		if c > best:
			best = c
			w.contact = true
			w.point = hit.position
			w.normal = hit.normal
	if up.y < 0.35:
		w.contact = false            # auf der Seite tragen die Räder nicht mehr
	if not w.contact:
		w.hub = move_toward(w.hub, -DROOP, dt * 2.5)
		w.comp = w.hub
		w.load_n = 0.0
		return
	if w.normal.dot(up) < 0.35:
		w.normal = (w.normal + up).normalized()
	w.surface = truck._surface(w.point)
	var sp: Array = Truck.SURF[w.surface]
	var target := best + truck._rough.get_noise_2d(w.point.x, w.point.z) * float(sp[2]) - float(sp[3]) * 0.4
	if not was:
		w.hub = maxf(w.hub, minf(target, 0.0) - 0.04)
	var prev := w.hub
	w.hub = maxf(lerpf(w.hub, target, 1.0 - exp(-dt / 0.016)), -DROOP)
	w.comp = w.hub
	var vel := (w.hub - prev) / dt
	# Die Feder darf nie mehr zurückgeben, als sie aufgenommen hat: beim Ausfedern nimmt der
	# Dämpfer den größten Teil weg, und der Gummianschlag schluckt, statt zu schleudern.
	var f := _spring * maxf(w.comp + 0.10, 0.0)
	if vel > 0.0:
		f += minf(vel * _damp, mass * 5.0)
	else:
		f = maxf(f + vel * _damp * 1.6, f * 0.35)
	if w.comp > BUMP:
		f += (w.comp - BUMP) * _spring * (4.0 if vel > 0.0 else 0.6)
	w.load_n = clampf(f, 0.0, mass * 9.81 * MAX_LOAD)


func _process(dt: float) -> void:
	for i in _vis.size():
		var w := wheels[i]
		_vis[i].position = _vis[i].position.lerp(w.pos + Vector3(0, clampf(w.comp, -DROOP, BUMP + 0.03), 0), 1.0 - exp(-dt * 40.0))
		(_vis[i].get_child(0) as Node3D).rotation.x = -w.angle


# --- Aussehen -----------------------------------------------------------------

func _build() -> void:
	var p := TruckModel._kit()
	var t := TruckModel._kit()
	var m := TruckModel._kit()
	var c := TruckModel._kit()
	var wood := TruckModel.WOOD.lightened(0.12)
	# Rahmen, Deichsel, Kupplung, Stützrad
	t.box(Vector3(0, 0.27, 0.05), Vector3(1.10, 0.07, 2.46), TruckModel.BLACK)
	t.cyl(Vector3(-0.90, 0, 0), Vector3(0.90, 0, 0), 0.035, 0.035, TruckModel.BLACK, 8)
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.55, 0.27, -1.15), Vector3(0, 0.22, -1.90)] as Array[Vector3], 0.035, TruckModel.BLACK, 6)
		t.box(Vector3(sx * 0.62, 0.14, 0), Vector3(0.06, 0.22, 0.75), TruckModel.TRIM)
		# Kotflügel
		var pr: Array[Vector3] = []
		for i in 9:
			var a := PI * i / 8.0
			pr.append(Vector3(0, sin(a) * 0.52, -cos(a) * 0.52))
		for i in 8:
			for s: float in [1.0, -1.0]:
				var o := (pr[i] + pr[i + 1]).normalized() * s
				p.quad_n(pr[i] * (1.0 + 0.01 * s) + Vector3(sx * 0.765, 0, 0), pr[i + 1] * (1.0 + 0.01 * s) + Vector3(sx * 0.765, 0, 0), pr[i + 1] * (1.0 + 0.01 * s) + Vector3(sx * 1.05, 0, 0), pr[i] * (1.0 + 0.01 * s) + Vector3(sx * 1.05, 0, 0), TruckModel.PAINT if s > 0.0 else TruckModel.BLACK, o)
		# Bordwände mit Holzlatten und Pfosten
		for i in 3:
			c.box(Vector3(sx * 0.73, 0.42 + i * 0.145, 0.05), Vector3(0.028, 0.125, 2.46), wood.darkened(0.06 * (i % 2)))
		for z: float in [-1.12, -0.35, 0.45, 1.22]:
			p.box(Vector3(sx * 0.755, 0.56, z), Vector3(0.035, 0.50, 0.06), TruckModel.PAINT)
		m.box(Vector3(sx * 0.60, 0.32, 1.30), Vector3(0.12, 0.05, 0.02), TruckModel.CHROME)
		t.bevel(Vector3(sx * 0.60, 0.40, 1.305), Vector3(0.17, 0.09, 0.03), 0.008, TruckModel.BLACK)
		c.box(Vector3(sx * 0.63, 0.40, 1.322), Vector3(0.09, 0.065, 0.006), Color(0.80, 0.08, 0.05))
		c.box(Vector3(sx * 0.56, 0.40, 1.322), Vector3(0.04, 0.065, 0.006), Color(0.95, 0.52, 0.10))
	for z: float in [-1.17, 1.27]:
		for i in 3:
			c.box(Vector3(0, 0.42 + i * 0.145, z), Vector3(1.46, 0.125, 0.028), wood.darkened(0.06 * ((i + 1) % 2)))
	c.box(Vector3(0, 0.325, 0.05), Vector3(1.44, 0.035, 2.42), wood.darkened(0.2))
	m.cyl(TONGUE + Vector3(0, 0.02, 0.16), TONGUE + Vector3(0, 0.02, -0.03), 0.045, 0.055, TruckModel.STEEL, 10)
	m.cyl(Vector3(0.12, 0.50, -1.55), Vector3(0.12, 0.10, -1.55), 0.025, 0.025, TruckModel.STEEL, 8)
	t.cyl(Vector3(0.09, 0.08, -1.55), Vector3(0.15, 0.08, -1.55), 0.075, 0.075, TruckModel.BLACK, 12)
	p.box(Vector3(0, 0.52, 1.292), Vector3(0.40, 0.09, 0.012), TruckModel.CREAM)
	TruckModel._text(t, TruckModel.PLATE, Vector3(0, 0.52, 1.300), 0.0115, TruckModel.BLACK, false)
	_cargo(c, t, m)
	add_child(TruckModel._mesh(p, TruckModel.mat("paint")))
	add_child(TruckModel._mesh(t, TruckModel.mat("trim")))
	add_child(TruckModel._mesh(m, TruckModel.mat("metal")))
	add_child(TruckModel._mesh(c, TruckModel.mat("cloth")))


func _cargo(c: MeshKit, t: MeshKit, m: MeshKit) -> void:
	match kind:
		"hay":
			var hay := Color(0.86, 0.70, 0.32)
			for i in 9:
				var y := 0.52 + 0.36 * (i / 4) if i < 8 else 1.22
				var q := Vector3(-0.34 + 0.68 * (i % 2), y, -0.52 + 1.16 * ((i / 2) % 2)) if i < 8 else Vector3(0, y, 0.05)
				c.bevel(q, Vector3(0.64, 0.34, 1.08), 0.03, hay.lightened(0.05 * (i % 3)))
				for z: float in [-0.28, 0.28]:
					c.box(q + Vector3(0, 0, z), Vector3(0.65, 0.35, 0.018), Color(0.62, 0.36, 0.18))
		"planks":
			for i in 15:
				c.box(Vector3(-0.50 + 0.25 * (i % 5), 0.40 + 0.085 * (i / 5), 0.10 + 0.05 * (i % 3)), Vector3(0.22, 0.07, 2.7), TruckModel.WOOD.lightened(0.18 + 0.05 * (i % 4)))
			for z: float in [-0.7, 0.8]:
				t.box(Vector3(0, 0.625, z), Vector3(1.36, 0.02, 0.07), TruckModel.ORANGE)
		"tank":
			m.cyl(Vector3(0, 0.86, -1.02), Vector3(0, 0.86, 1.10), 0.50, 0.50, Color(0.62, 0.70, 0.74), 18)
			for z: float in [-0.7, 0.05, 0.8]:
				t.ring(Vector3(0, 0.86, z), Vector3.BACK, 0.505, 0.018, TruckModel.TRIM, 20, 5)
			m.cyl(Vector3(0, 1.34, 0.05), Vector3(0, 1.44, 0.05), 0.17, 0.17, TruckModel.STEEL, 14)
			c.box(Vector3(0, 0.90, 1.106), Vector3(0.34, 0.34, 0.01), Color(0.20, 0.46, 0.66))
			for sx: float in [-0.42, 0.42]:
				c.box(Vector3(sx, 0.42, 0.05), Vector3(0.14, 0.16, 2.1), TruckModel.WOOD)
		"bricks":
			for i in 24:
				var q := Vector3(-0.45 + 0.30 * (i % 4), 0.45 + 0.20 * (i / 12), -0.65 + 0.62 * ((i / 4) % 3))
				c.box(q, Vector3(0.28, 0.18, 0.58), Color(0.72, 0.36, 0.24).lightened(0.04 * ((i * 5) % 4)))
		"camp":
			# Zusammengerollte Zelte, Kisten, Werkzeug, Kessel
			for i in 3:
				c.cyl(Vector3(-0.62, 0.50 + 0.26 * (i / 2), -0.90 + 0.34 * (i % 2) + 0.17 * (i / 2)), Vector3(0.62, 0.50 + 0.26 * (i / 2), -0.90 + 0.34 * (i % 2) + 0.17 * (i / 2)), 0.16, 0.16, [Color(0.86, 0.80, 0.64), Color(0.62, 0.66, 0.46), Color(0.80, 0.72, 0.56)][i], 10)
			for q: Array in [[Vector3(-0.36, 0.34, 0.05), Vector3(0.6, 0.45, 0.6)], [Vector3(0.34, 0.34, 0.10), Vector3(0.62, 0.36, 0.7)], [Vector3(-0.2, 0.80, 0.08), Vector3(0.5, 0.30, 0.5)]]:
				Buildings.crate(c, q[1], TruckModel.WOOD.lightened(0.2), q[0])
			m.cyl(Vector3(0.38, 0.72, 0.08), Vector3(0.38, 0.95, 0.08), 0.20, 0.23, TruckModel.STEEL, 12)
			for i in 4:
				c.cyl(Vector3(-0.45 + 0.13 * i, 0.42, 0.55), Vector3(-0.50 + 0.15 * i, 1.25 + 0.05 * i, 1.15), 0.02, 0.02, TruckModel.WOOD.lightened(0.1), 5)
				m.box(Vector3(-0.50 + 0.15 * i, 1.28 + 0.05 * i, 1.17), Vector3(0.12, 0.18, 0.02), TruckModel.STEEL)
			t.cyl(Vector3(0.40, 0.36, 0.85), Vector3(0.40, 0.86, 0.85), 0.22, 0.22, Color(0.20, 0.36, 0.52), 12)
		"mixer":
			var y := Color(0.92, 0.62, 0.14)
			for sx: float in [-0.45, 0.45]:
				t.cyl(Vector3(sx, 0.36, -0.45), Vector3(sx * 0.7, 1.10, 0.05), 0.05, 0.05, TruckModel.BLACK, 6)
				t.cyl(Vector3(sx, 0.36, 0.55), Vector3(sx * 0.7, 1.10, 0.05), 0.05, 0.05, TruckModel.BLACK, 6)
			p_drum(c, y)
			c.bevel(Vector3(0, 0.62, -0.72), Vector3(0.62, 0.52, 0.46), 0.05, y.darkened(0.12))
			t.box(Vector3(0, 0.62, -0.96), Vector3(0.40, 0.30, 0.03), TruckModel.BLACK)
			for i in 3:
				c.blob(Vector3(-0.45 + 0.42 * i, 0.44, 0.98), Vector3(0.22, 0.12, 0.26), Color(0.78, 0.74, 0.66).darkened(0.05 * i), 8, 4, 0.05, i)
		"digger":
			var y := Color(0.95, 0.70, 0.12)
			for sx: float in [-0.42, 0.42]:
				t.bevel(Vector3(sx, 0.48, 0.15), Vector3(0.24, 0.28, 1.35), 0.09, TruckModel.BLACK)
				for i in 7:
					t.box(Vector3(sx, 0.625, -0.42 + i * 0.19), Vector3(0.26, 0.03, 0.08), TruckModel.TRIM)
				m.cyl(Vector3(sx - 0.13, 0.48, -0.36), Vector3(sx + 0.13, 0.48, -0.36), 0.10, 0.10, TruckModel.STEEL, 10)
				m.cyl(Vector3(sx - 0.13, 0.48, 0.66), Vector3(sx + 0.13, 0.48, 0.66), 0.10, 0.10, TruckModel.STEEL, 10)
			c.bevel(Vector3(0, 0.88, 0.42), Vector3(0.92, 0.42, 0.86), 0.06, y)
			t.box(Vector3(0, 0.88, 0.86), Vector3(0.6, 0.22, 0.02), TruckModel.BLACK)
			for sx: float in [-0.40, 0.40]:
				for z: float in [-0.02, 0.62]:
					t.cyl(Vector3(sx, 1.05, z), Vector3(sx, 1.88, z), 0.03, 0.03, TruckModel.BLACK, 6)
			c.bevel(Vector3(0, 1.92, 0.30), Vector3(0.98, 0.07, 0.86), 0.02, y)
			t.bevel(Vector3(0, 1.22, 0.42), Vector3(0.42, 0.30, 0.16), 0.03, TruckModel.TRIM)
			# Arm: hoch, geknickt, Schaufel vor der Deichsel abgelegt
			c.cyl(Vector3(0, 0.95, -0.05), Vector3(0, 1.72, -0.62), 0.09, 0.08, y, 6)
			c.cyl(Vector3(0, 1.72, -0.62), Vector3(0, 0.92, -1.02), 0.075, 0.06, y.darkened(0.06), 6)
			m.cyl(Vector3(0, 1.10, -0.02), Vector3(0, 1.55, -0.42), 0.03, 0.03, TruckModel.CHROME, 6)
			c.box(Vector3(0, 0.76, -0.98), Vector3(0.42, 0.32, 0.30), y.darkened(0.25), Vector3(0.3, 0, 0))
			for i in 4:
				m.box(Vector3(-0.15 + 0.10 * i, 0.60, -1.06), Vector3(0.05, 0.10, 0.05), TruckModel.STEEL)
		"steel":
			var red := Color(0.62, 0.24, 0.16)
			for z: float in [-0.75, 0.85]:
				c.box(Vector3(0, 0.40, z), Vector3(1.3, 0.12, 0.14), TruckModel.WOOD)
			for i in 5:
				var x := -0.48 + 0.32 * (i % 4) if i < 4 else 0.0
				var y := 0.62 if i < 4 else 0.94
				c.box(Vector3(x, y, 0.35), Vector3(0.03, 0.26, 3.6), red.lightened(0.03 * i))
				for e: float in [-0.13, 0.13]:
					c.box(Vector3(x, y + e, 0.35), Vector3(0.20, 0.03, 3.6), red.lightened(0.05 + 0.03 * i))
			for z: float in [-0.7, 0.8]:
				t.box(Vector3(0, 0.80, z), Vector3(1.34, 0.02, 0.07), TruckModel.ORANGE)
			c.box(Vector3(0, 0.92, 2.17), Vector3(0.36, 0.30, 0.02), Color(0.92, 0.16, 0.10))
		"panels":
			for i in 7:
				var x := -0.52 + 0.17 * i
				m.box(Vector3(x, 0.98, 0.05), Vector3(0.045, 1.10, 2.0), Color(0.76, 0.78, 0.80), Vector3(0, 0, 0.10))
				c.box(Vector3(x - 0.028, 0.98, 0.05), Vector3(0.02, 1.02, 1.92), Color(0.10, 0.17, 0.36), Vector3(0, 0, 0.10))
				for z: float in [-0.6, 0.05, 0.7]:
					c.box(Vector3(x - 0.042, 0.98, z), Vector3(0.006, 1.0, 0.02), Color(0.62, 0.68, 0.76), Vector3(0, 0, 0.10))
			for z: float in [-0.85, 0.95]:
				c.box(Vector3(0, 0.48, z), Vector3(1.34, 0.26, 0.08), TruckModel.WOOD.lightened(0.15))
				t.box(Vector3(-0.05, 1.56, z), Vector3(1.24, 0.02, 0.07), TruckModel.ORANGE)
		"millstone":
			for q: Array in [[Vector3(0, 0.50, -0.42), 0.0], [Vector3(0, 0.50, 0.62), 0.0]]:
				var o: Vector3 = q[0]
				c.cyl(o - Vector3(0, 0.13, 0), o + Vector3(0, 0.17, 0), 0.51, 0.51, Color(0.66, 0.60, 0.52), 20, Color(0.74, 0.68, 0.60))
				c.cyl(o + Vector3(0, 0.165, 0), o + Vector3(0, 0.18, 0), 0.12, 0.12, Color(0.20, 0.17, 0.15), 10)
				for i in 10:
					var a := TAU * i / 10.0
					c.box(o + Vector3(cos(a) * 0.31, 0.172, sin(a) * 0.31), Vector3(0.32, 0.01, 0.03), Color(0.52, 0.46, 0.40), Vector3(0, -a, 0))
			t.box(Vector3(0, 0.70, 0.10), Vector3(1.36, 0.02, 0.07), TruckModel.ORANGE)
		"goats":
			for sx: float in [-0.73, 0.73]:
				for y: float in [0.90, 1.08]:
					c.box(Vector3(sx, y, 0.05), Vector3(0.03, 0.05, 2.46), TruckModel.WOOD)
				for z: float in [-1.12, 0.05, 1.22]:
					c.box(Vector3(sx, 0.95, z), Vector3(0.05, 0.36, 0.05), TruckModel.WOOD)
			for z: float in [-1.15, 1.25]:
				for y: float in [0.90, 1.08]:
					c.box(Vector3(0, y, z), Vector3(1.46, 0.05, 0.03), TruckModel.WOOD)
			for i in 4:
				var g := Models.animal("goat")
				g.position = Vector3(-0.33 + 0.66 * (i % 2), 0.34, -0.60 + 1.15 * (i / 2))
				g.rotation.y = [0.3, 2.8, -0.4, 3.4][i]
				g.run_alone(i * 5 + 1)
				add_child(g)


## Trommel des Betonmischers, schräg nach hinten geöffnet
func p_drum(c: MeshKit, col: Color) -> void:
	var a := Vector3(0, 0.98, -0.30)
	var b := Vector3(0, 1.42, 0.62)
	var d := (b - a).normalized()
	c.cyl(a - d * 0.14, a + d * 0.12, 0.26, 0.48, col.lightened(0.05), 14)
	c.cyl(a + d * 0.12, a + d * 0.55, 0.48, 0.48, col, 14)
	c.cyl(a + d * 0.55, b, 0.48, 0.28, col.lightened(0.08), 14, Color(0.24, 0.22, 0.20))
	for i in 12:
		var an := TAU * i / 12.0
		var x := Vector3.RIGHT
		var y := d.cross(x)
		c.box(a + d * 0.33 + (x * cos(an) + y * sin(an)) * 0.50, Vector3(0.06, 0.06, 0.06), TruckModel.STEEL)
