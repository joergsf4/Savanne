class_name Truck
extends RigidBody3D
## Geländewagen mit eigener Feder-, Reifen- und Antriebsphysik.

# --- Abstimmung: hier drehen, wenn sich das Fahren anders anfühlen soll -------
const BASE_MASS := 2100.0
const SPRING := 41000.0          ## N/m je Rad
const DAMP_BUMP := 2500.0        ## Dämpfung beim Einfedern
const DAMP_REBOUND := 4300.0     ## Dämpfung beim Ausfedern
const DAMP_MAX := 5500.0
const DROOP := 0.16              ## Ausfederweg
const BUMP := 0.15               ## Einfederweg bis Anschlag
const BUMP_STOP := 260000.0
const ARB_FRONT := 10500.0       ## Stabilisatoren
const ARB_REAR := 6000.0
const INERTIA := Vector3(3300, 3700, 1150)
const COM := Vector3(0, 0.27, -0.05)
const BRAKE_FRONT := 3000.0      ## Nm je Rad
const BRAKE_REAR := 1700.0
const LOAD_SENS := 0.15          ## Reifen verlieren unter Last etwas Reibwert
const WHEEL_LOAD := BASE_MASS * 9.81 * 0.25
const HANDBRAKE := 4200.0
const STEER_MAX := 0.60          ## rad im Stand
const STEER_FADE := 11.0         ## m/s, ab hier deutlich weniger Einschlag
const DRAG := 1.0
const SUBSTEPS := 8
const FUEL_SCALE := 11.0         ## Verbrauch gestreckt auf die Kartengröße

# Untergrund: Reibung, Rollwiderstand, Rauheit (m), Einsinken (m)
const SURF := {
	WorldGen.Surf.ROAD: [0.74, 0.020, 0.055, 0.0],
	WorldGen.Surf.TRACK: [0.68, 0.032, 0.110, 0.0],
	WorldGen.Surf.EARTH: [0.66, 0.040, 0.125, 0.0],
	WorldGen.Surf.GRASS: [0.60, 0.050, 0.150, 0.01],
	WorldGen.Surf.SAND: [0.52, 0.090, 0.090, 0.05],
	WorldGen.Surf.MUD: [0.34, 0.130, 0.130, 0.11],
	WorldGen.Surf.ROCK: [0.82, 0.024, 0.170, 0.0],
	WorldGen.Surf.WATER: [0.46, 0.110, 0.110, 0.03],
}

# Schlüsselstellen: Halt an schlechten und guten Flecken, Einsinken rollend und eingegraben (m),
# Verlust an Halt durch Schlupf, Widerstand am Wagen rollend und eingegraben
const TRIAL := {
	"mud": [0.05, 0.68, 0.05, 0.13, 0.35, 0.12, 0.22],
	"sand": [0.24, 0.52, 0.04, 0.12, 0.40, 0.20, 0.32],
	"hill": [0.44, 0.92, 0.00, 0.05, 0.34, 0.0, 0.0],
}

signal bumped(strength: float)
signal bottomed(strength: float)     ## Feder schlägt durch

var world: WorldGen
var surface_override := -1
var trial_override := Callable() ## Tests: Punkt -> [Art, Tiefe]
var trial := ""                  ## Art der Schlüsselstelle unter den Rädern
var bog := 0.0                   ## wie tief der Wagen darin steht (0 bis 1)
var _patch := FastNoiseLite.new()
var wheels: Array[TruckWheel] = []
var dt_train := Drivetrain.new()
var winch: Winch
var rush := false            ## Verfolgungsjagd: harte Schläge schaden dem Fahrwerk nicht
var load_node := Node3D.new()
var seat_node := Node3D.new()
var driver: Node3D
var glass: Node3D
var model: TruckModel
var dirt := 0.0                  ## Staub auf dem Lack, Wasser wäscht ihn ab
var washed := 0.0
var trailer: Trailer
var controls_enabled := true
var autopilot := false           ## Eingaben kommen von außen (Vorführung)
# Eingaben (auch von Tests gesetzt)
var in_gas := 0.0
var in_brake := 0.0
var in_steer := 0.0
var in_hand := 0.0

var fuel := 60.0
var condition := 100.0
var extra_mass := 0.0
var steer := 0.0
var lights := false
var jolt := 0.0                  ## nur Stöße vom Boden, fürs Rütteln im Gamepad
var shake := 0.0                 ## geglättete Erschütterung (m/s²)
var accel := Vector3.ZERO
var wet := 0.0
var wade := 0.0                  ## Wassertiefe unter dem Auto (m)
var flipped_t := 0.0
var odometer := 0.0
var l_per_km := 1.6              ## gemittelter Verbrauch
var _use_l := 0.0
var _use_m := 0.0
var avg_slip := 0.0

var _rough := FastNoiseLite.new()
var _prev_v := Vector3.ZERO
var _vis: Array[Node3D] = []
var _wheel_ring: Node3D
var _spots: Array[SpotLight3D] = []
var _query := PhysicsRayQueryParameters3D.new()
var _reversing := false
var _brake_free := true
var brake_cmd := 0.0             ## Bremsmoment hinten ohne Blockierschutz, für den Anhänger
var _bottom_t := 0.0
var _warm := 0


func _init() -> void:
	mass = BASE_MASS
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = COM
	inertia = INERTIA
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.05
	contact_monitor = true
	max_contacts_reported = 6
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	physics_material_override = pm
	_rough.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_rough.frequency = 0.15
	_rough.fractal_octaves = 3
	_patch.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_patch.frequency = 0.42
	_patch.fractal_type = FastNoiseLite.FRACTAL_NONE
	for i in 4:
		var w := TruckWheel.new()
		w.front = i < 2
		w.side = -1.0 if i % 2 == 0 else 1.0
		w.pos = Vector3(w.side * 0.78, 0, -1.375 if w.front else 1.375)
		wheels.append(w)
	for s: Array in [[Vector3(1.68, 0.62, 4.3), Vector3(0, 0.42, 0)], [Vector3(1.5, 0.72, 2.6), Vector3(0, 1.13, 0.74)]]:
		var b := BoxShape3D.new()
		b.size = s[0]
		var cs := CollisionShape3D.new()
		cs.shape = b
		cs.position = s[1]
		add_child(cs)


func _ready() -> void:
	model = TruckModel.new()
	add_child(model)
	glass = model.glass
	_wheel_ring = model.steering
	if Game.has_upgrade("rack"):
		add_child(TruckModel.rack())
	_wheel_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	driver = Models.bust(4)
	driver.position = Vector3(-0.4, 0.74, 0.1)
	add_child(driver)
	seat_node.position = Vector3(0.4, 0.74, 0.1)
	add_child(seat_node)
	add_child(TruckEffects.new())
	for w in wheels:
		var n := TruckModel.wheel(TruckWheel.R)
		var piv := Node3D.new()
		piv.add_child(n)
		piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(piv)
		_vis.append(piv)
	for sx: float in [-0.6, 0.6]:
		var l := SpotLight3D.new()
		l.position = Vector3(sx, 0.6, -2.2)
		l.rotation.x = -0.07
		l.spot_range = 75.0
		l.spot_angle = 32.0
		l.spot_attenuation = 0.8
		l.light_energy = 9.0
		l.light_color = Color(1.0, 0.92, 0.74)
		l.shadow_enabled = sx > 0.0
		l.visible = false
		add_child(l)
		_spots.append(l)
	load_node.position = Vector3(0, 0.78, 1.38)
	add_child(load_node)
	winch = Winch.new()
	winch.truck = self
	add_child(winch)
	_query.exclude = [get_rid()]
	_query.collision_mask = 1   # abgeworfene Kisten heben den Wagen nicht an


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func forward_speed() -> float:
	return linear_velocity.dot(-global_basis.z)


func set_extra_mass(m: float) -> void:
	extra_mass = m
	mass = BASE_MASS + m
	center_of_mass = COM.lerp(Vector3(0, 0.85, 1.2), m / mass)
	inertia = INERTIA * Vector3(1.0 + m / BASE_MASS * 1.1, 1.0 + m / BASE_MASS * 1.1, 1.0 + m / BASE_MASS * 0.8)


## Reichweite in km beim zuletzt gefahrenen Verbrauch
func fuel_range() -> float:
	return fuel / l_per_km


func tank_size() -> float:
	return 95.0 if Game.has_upgrade("tank") else 60.0


func _read_input(dt: float) -> void:
	if not controls_enabled:
		in_gas = 0.0
		in_brake = 1.0 if forward_speed() > 1.0 else 0.0
		in_steer = 0.0
		in_hand = 1.0
		return
	var g := Input.get_action_strength("throttle")
	var b := Input.get_action_strength("brake")
	if not Game.using_pad and not Game.touch:
		# Tasten kennen nur ganz oder gar nicht: Pedale weich durchtreten
		g = move_toward(in_gas, g, dt * (4.0 if g > in_gas else 10.0))
		b = move_toward(in_brake, b, dt * (10.0 if b < in_brake else (4.0 if in_brake < 0.6 else 1.2)))
	in_gas = g
	in_brake = b
	in_hand = Input.get_action_strength("handbrake")
	var s := Input.get_axis("steer_left", "steer_right")
	# Kurve für feines Lenken mit dem Stick; Tasten werden weich nachgeführt
	s = signf(s) * pow(absf(s), 1.5)
	in_steer = move_toward(in_steer, s, dt * 6.0)


func _unhandled_input(e: InputEvent) -> void:
	if not controls_enabled or get_tree().paused:
		return
	if e.is_action_pressed("drive_mode"):
		cycle_mode()
	elif e.is_action_pressed("locks"):
		dt_train.lock = (dt_train.lock + 1) % 3
		Game.sfx("switch")
		Game.toast(["Sperren offen", "Mittendifferenzial gesperrt", "Mitte und Hinterachse gesperrt"][dt_train.lock])
	elif e.is_action_pressed("lights"):
		lights = not lights
		Game.sfx("switch")
	elif e.is_action_pressed("auto_manual"):
		dt_train.auto = not dt_train.auto
		_reversing = false
		if dt_train.gear < 1:
			dt_train.set_gear(1)
		Game.toast("Automatik" if dt_train.auto else "Manuelle Schaltung (LB/RB)")
	elif not dt_train.auto and not winch.attached:
		if e.is_action_pressed("shift_up"):
			dt_train.set_gear(dt_train.gear + 1)
		elif e.is_action_pressed("shift_down"):
			dt_train.set_gear(dt_train.gear - 1)


func cycle_mode() -> void:
	var next := (dt_train.mode + 1) % 3
	if (next == Drivetrain.Mode.L4 or dt_train.mode == Drivetrain.Mode.L4) and speed_kmh() > 12.0:
		Game.toast("Untersetzung nur unter 12 km/h schaltbar")
		return
	dt_train.mode = next as Drivetrain.Mode
	Game.sfx("switch")
	Game.toast(["Heckantrieb (2H)", "Allrad (4H)", "Allrad mit Untersetzung (4L)"][next])


func _physics_process(dt: float) -> void:
	if not Game.auto_test and not autopilot:
		_read_input(dt)
	_drive_logic(dt)
	var up := global_basis.y
	var space := get_world_3d().direct_space_state
	var com := global_transform * center_of_mass
	var k_up := 1.18 if Game.has_upgrade("suspension") else 1.0
	for w in wheels:
		_suspension(w, space, up, dt)
	for a in 2:
		var l := wheels[a * 2]
		var r := wheels[a * 2 + 1]
		var arb := (ARB_FRONT if a == 0 else ARB_REAR) * (l.comp - r.comp)
		l.load_n = maxf(l.load_n * k_up + arb, 0.0) if l.contact else 0.0
		r.load_n = maxf(r.load_n * k_up - arb, 0.0) if r.contact else 0.0
	var grip := 1.12 if Game.has_upgrade("tires") else 1.0
	avg_slip = 0.0
	wet = 0.0
	bog = 0.0
	trial = ""
	for w in wheels:
		w.fx = 0.0
		w.fy = 0.0
		if w.contact:
			_contact_frame(w, com, grip, dt)
			if w.bog > 0.0:
				bog = maxf(bog, w.bog)
				trial = w.trial
	var h := dt / SUBSTEPS
	for s in SUBSTEPS:
		dt_train.step(wheels, h)
		for w in wheels:
			var f := w.tyre(h)
			w.fx += f.x / SUBSTEPS
			w.fy += f.y / SUBSTEPS
			w.omega += (w.drive - f.x * TruckWheel.R) * h / w.inertia
			w.omega = move_toward(w.omega, 0.0, (w.brake + w.roll_res) * h / w.inertia)
	for w in wheels:
		if w.contact:
			var force := w.normal * w.load_n + w.fwd * w.fx + w.right * w.fy
			var off := w.point - global_position
			if w.plow > 0.0:
				# Der Wall vor dem Rad hält den Wagen selbst fest, nicht nur das Rad
				force -= w.fwd * w.plow * clampf(w.vx / 0.05, -1.0, 1.0)
			apply_force(force, off)
			if w.body != null and is_instance_valid(w.body):
				w.body.apply_force(-force, w.point - w.body.global_position)
			avg_slip = maxf(avg_slip, w.slip)
		w.angle = fmod(w.angle + w.omega * dt, TAU)
	apply_central_force(-linear_velocity * linear_velocity.length() * DRAG)
	wade = world.water_depth(global_position.x, global_position.z) if world != null else 0.0
	if wade > 0.05:
		# Wasserwiderstand wächst mit Tiefe und Tempo
		var fl := Vector3(linear_velocity.x, 0, linear_velocity.z)
		apply_central_force(-fl * wade * (700.0 + 420.0 * fl.length()))
	_feedback(dt)


func _drive_logic(dt: float) -> void:
	var v := forward_speed()
	var gas := in_gas
	var brk := in_brake
	if dt_train.auto:
		# Bremse im Stand legt den Rückwärtsgang ein, Gas wieder den ersten.
		# Dazu muss die Bremse im Stand einmal losgelassen werden.
		if in_brake < 0.08 and absf(v) < 0.8:
			_brake_free = true
		elif v > 1.5:
			_brake_free = false
		if not _reversing and _brake_free and v < 0.6 and in_brake > 0.15 and in_gas < 0.1:
			_reversing = true
			dt_train.set_gear(-1)
		elif _reversing and in_gas > 0.15 and v > -0.6:
			_reversing = false
			dt_train.set_gear(1)
		if _reversing:
			gas = in_brake
			brk = in_gas
	else:
		_reversing = dt_train.gear < 0
	var hold := in_hand
	if gas < 0.03 and absf(v) < 0.5:
		hold = maxf(hold, 0.6)
	# Berganfahrhilfe: bremst sanft, solange das Auto gegen den Gang rollt
	var against := -v if dt_train.gear > 0 else v
	var assist := clampf((against - 0.03) * 1.5, 0.0, 1.0) if gas > 0.03 and dt_train.gear != 0 and against < 2.0 else 0.0
	dt_train.running = fuel > 0.0
	var health := clampf(condition / 40.0, 0.45, 1.0)
	dt_train.throttle = gas * health
	dt_train.auto_shift(v, dt, brk)
	var used := (0.00035 + maxf(dt_train.torque_out, 0.0) * dt_train.we * 7.2e-8) * dt * FUEL_SCALE
	fuel = maxf(fuel - used, 0.0)
	_use_l += used
	var lim := STEER_MAX / (1.0 + pow(absf(v) / STEER_FADE, 2.0))
	if v > 3.0:
		# Gegenlenken: Rutscht das Heck, darf weiter eingeschlagen werden
		var side := atan2(linear_velocity.dot(global_basis.x), v)
		if in_steer * side > 0.0:
			lim = minf(maxf(lim, absf(side) + 0.05), STEER_MAX)
	steer = move_toward(steer, clampf(in_steer, -1, 1) * lim, dt * 1.3)
	brake_cmd = brk * BRAKE_REAR + hold * HANDBRAKE + assist * 2200.0
	for w in wheels:
		var pedal := brk * (BRAKE_FRONT if w.front else BRAKE_REAR)
		if absf(w.vx) > 1.5 and w.contact:
			# Blockierschutz: Räder drehen weiter, der Wagen bleibt lenkbar
			pedal *= clampf(1.0 - (1.0 - w.omega * TruckWheel.R / w.vx - 0.08) / 0.10, 0.0, 1.0)
		w.brake = pedal + (0.0 if w.front else hold * HANDBRAKE) + assist * 2200.0
		if hold > 0.3 and absf(v) < 0.5 and w.front:
			w.brake += 2500.0
		if w.front:
			# Ackermann: kurveninneres Rad schlägt stärker ein
			w.steer = steer * (1.0 + 0.16 * w.side * steer / STEER_MAX)


func _surface(p: Vector3) -> int:
	if surface_override >= 0:
		return surface_override
	return world.surface_at(p.x, p.z) if world != null else WorldGen.Surf.ROAD


## Schlüsselstelle an diesem Punkt: [Art, Tiefe], leer wenn keine
func _trial(p: Vector3) -> Array:
	if trial_override.is_valid():
		return trial_override.call(p)
	return world.trial_at(p.x, p.z) if world != null else []


func _suspension(w: TruckWheel, space: PhysicsDirectSpaceState3D, up: Vector3, dt: float) -> void:
	var fwd := (-global_basis.z).rotated(up, -w.steer)
	var hubw := global_transform * w.pos
	var best := -INF
	var was := w.contact
	w.contact = false
	w.body = null
	# Drei Strahlen entlang des Radumfangs nähern den runden Reifen an.
	for o: float in [0.0, 0.26, -0.26]:
		var drop := sqrt(TruckWheel.R * TruckWheel.R - o * o)
		var top := hubw + fwd * o + up * 0.45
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
			w.body = hit.collider as RigidBody3D
	if not w.contact:
		w.hub = move_toward(w.hub, -DROOP, dt * 2.5)
		w.comp = w.hub
		w.load_n = 0.0
		return
	if w.normal.dot(up) < 0.35:
		w.normal = (w.normal + up).normalized()
	w.surface = _surface(w.point)
	var sp: Array = SURF[w.surface]
	var bump := 0.0
	if w.body == null:
		bump = _rough.get_noise_2d(w.point.x, w.point.z) * float(sp[2])
		# Schlaglöcher auf der Piste
		if w.surface <= WorldGen.Surf.EARTH:
			var ph := _rough.get_noise_2d(w.point.x * 0.8 + 300.0, w.point.z * 0.8)
			bump -= smoothstep(0.52, 0.72, ph) * 0.08
	# Weicher Boden: durchdrehende Räder graben sich ein, Rollen befreit.
	var soft: float = sp[3]
	var tr: Array = _trial(w.point) if w.body == null else []
	w.bog = float(tr[1]) if not tr.is_empty() else 0.0
	w.trial = str(tr[0]) if not tr.is_empty() else ""
	if (soft > 0.0 or w.bog > 0.0) and w.body == null:
		var dig := soft * (0.45 + clampf(w.slip / 4.0, 0.0, 1.0) * 1.1)
		if w.bog > 0.0:
			var k: Array = TRIAL[w.trial]
			# Wer durchdreht, gräbt sich ein; wer rollt, kommt langsam wieder hoch
			var spin := clampf((w.slip - 1.0) / 3.5, 0.0, 1.0)
			w.dug = move_toward(w.dug, spin, dt * (0.9 if spin > w.dug else 0.25))
			dig += w.bog * (float(k[2]) + float(k[3]) * w.dug)
		else:
			w.dug = 0.0
		w.sink = move_toward(w.sink, dig, dt * (0.05 + 0.06 * w.bog if dig > w.sink else 0.09))
	else:
		w.sink = move_toward(w.sink, 0.0, dt * 0.4)
	var target := best + bump - w.sink
	if not was:
		w.hub = maxf(w.hub, minf(target, 0.0) - 0.04)
	var prev := w.hub
	# Der Reifen schluckt sehr kurze Stöße.
	w.hub = lerpf(w.hub, target, 1.0 - exp(-dt / 0.016))
	w.hub = maxf(w.hub, -DROOP)
	w.comp = w.hub
	var vel := (w.hub - prev) / dt
	var pre := BASE_MASS * 9.81 * 0.25 / SPRING
	var f := SPRING * maxf(w.comp + pre, 0.0)
	f += clampf(vel * (DAMP_BUMP if vel > 0.0 else DAMP_REBOUND), -DAMP_MAX, DAMP_MAX)
	if w.comp > BUMP:
		# Der Gummianschlag schluckt Energie, sonst wirft er den Wagen in die Luft
		f += (w.comp - BUMP) * BUMP_STOP * (1.0 if vel > 0.0 else 0.25)
		if vel > 0.5 and _bottom_t <= 0.0 and _warm > 120:
			_bottom_t = 0.15
			bottomed.emit(clampf(vel / 3.0, 0.1, 1.0))
		if vel > 1.2 and not rush:
			_hurt((vel - 1.2) * 0.35)
	w.load_n = clampf(f, 0.0, 38000.0)


func _contact_frame(w: TruckWheel, com: Vector3, grip: float, dt: float) -> void:
	var sp: Array = SURF[w.surface]
	var f := (-global_basis.z).rotated(global_basis.y, -w.steer)
	w.right = f.cross(w.normal).normalized()
	w.fwd = w.normal.cross(w.right).normalized()
	var v := linear_velocity + angular_velocity.cross(w.point - com)
	if w.body != null:
		v -= w.body.linear_velocity
	w.vx = v.dot(w.fwd)
	w.vy = v.dot(w.right)
	w.mu = float(sp[0]) * grip * clampf(1.0 - LOAD_SENS * (w.load_n / WHEEL_LOAD - 1.0), 0.75, 1.12)
	if w.bog > 0.0:
		# Fleckiger Boden: Selten stehen alle Räder zugleich gut, dafür sind die Sperren da
		var k: Array = TRIAL[w.trial]
		var spot := lerpf(k[0], k[1], smoothstep(-0.35, 0.35, _patch.get_noise_2d(w.point.x, w.point.z)))
		spot *= 1.0 - float(k[4]) * clampf((w.slip - 0.5) / 4.0, 0.0, 1.0)
		w.mu = lerpf(w.mu, spot * grip, w.bog)
	if w.surface == WorldGen.Surf.WATER:
		wet = maxf(wet, 1.0)
	var drag := 0.0
	if w.bog > 0.0:
		drag = w.bog * (float(TRIAL[w.trial][5]) + float(TRIAL[w.trial][6]) * w.dug)
	w.plow = w.load_n * drag
	w.roll_res = w.load_n * (float(sp[1]) + w.sink * 0.9) * TruckWheel.R


func _hurt(amount: float) -> void:
	if _warm < 240 or amount <= 0.0:
		return
	condition = maxf(condition - amount * (0.55 if Game.has_upgrade("suspension") else 1.0), 0.0)


func _feedback(dt: float) -> void:
	_warm += 1
	var a := (linear_velocity - _prev_v) / dt
	_prev_v = linear_velocity
	accel = accel.lerp(a, 1.0 - exp(-dt / 0.05))
	_bottom_t -= dt
	jolt = lerpf(jolt, absf(accel.dot(global_basis.y)), 1.0 - exp(-dt / 0.3)) if _warm > 120 else 0.0
	shake = lerpf(shake, rattle_of(accel, global_basis.y), 1.0 - exp(-dt / 0.6)) if _warm > 120 else 0.0
	odometer += linear_velocity.length() * dt
	_use_m += linear_velocity.length() * dt
	if _use_m > 150.0:
		l_per_km = lerpf(l_per_km, clampf(_use_l / _use_m * 1000.0, 0.8, 5.0), 0.3)
		_use_l = 0.0
		_use_m = 0.0
	var over := global_basis.y.y < 0.35 or trailer != null and trailer.tipped()
	flipped_t = flipped_t + dt if over and speed_kmh() < 4.0 else 0.0


## Stöße vom Boden zählen voll, Bremsen und Kurven erst, wenn es ruppig wird
static func rattle_of(a: Vector3, up: Vector3) -> float:
	var v := a.dot(up)
	return Vector2(v, maxf((a - up * v).length() - 3.5, 0.0)).length()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var imp := 0.0
	for i in state.get_contact_count():
		imp += state.get_contact_impulse(i).length()
	if imp > 1500.0 and _warm > 240:
		# Nach Tempoänderung statt Wucht: Rempler beim Rangieren sind billig
		var dv := maxf(imp / mass - 1.0, 0.0)
		_hurt(1.5 * pow(dv, 1.5) * (0.4 if rush else 1.0))
		bumped.emit(clampf(imp / 6000.0, 0.1, 1.0))


func _process(dt: float) -> void:
	for i in 4:
		var w := wheels[i]
		var p := w.pos + Vector3(0, clampf(w.comp, -DROOP, BUMP + 0.04), 0)
		_vis[i].position = _vis[i].position.lerp(p, 1.0 - exp(-dt * 40.0))
		_vis[i].rotation = Vector3(0, -w.steer, 0)
		(_vis[i].get_child(0) as Node3D).rotation.x = -w.angle
	_wheel_ring.rotation = Vector3(-0.45, 0, -steer * 7.0)
	model.animate(_vis[0].position.y, _vis[1].position.y, _vis[2].position.y, _vis[3].position.y, global_basis.inverse() * accel, odometer)
	model.set_dials(speed_kmh() / 140.0, dt_train.rpm() / 5000.0 if dt_train.running else 0.0, fuel / tank_size(), condition / 100.0, Game.clock)
	model.set_lamps(lights, maxf(wheels[0].brake / BRAKE_FRONT, 0.0) if in_brake > 0.03 and not _reversing or in_gas > 0.03 and _reversing else 0.0, _reversing and in_brake > 0.03, DayCycle.is_dark())
	var v := speed_kmh()
	if wade > 0.15:
		washed = move_toward(washed, 1.0, dt * 0.6)
		dirt = move_toward(dirt, 0.0, dt * (0.04 + v * 0.012))
	else:
		washed = move_toward(washed, 0.0, dt * 0.04)
		dirt = move_toward(dirt, 1.0, dt * v * 0.00010 * (1.0 if wheels[0].surface != WorldGen.Surf.MUD else 5.0))
	TruckModel.set_dirt(dirt, washed)
	for l in _spots:
		l.visible = lights


func reset_to(p: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.75, 0))
	global_transform = t
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_v = Vector3.ZERO
	accel = Vector3.ZERO
	_warm = 0
	flipped_t = 0.0
	dt_train.set_gear(1)
	_reversing = false
	for w in wheels:
		w.omega = 0.0
		w.zx = 0.0
		w.zy = 0.0
		w.hub = -0.1
	if winch != null:
		winch.detach()
	reset_physics_interpolation()
	if trailer != null:
		trailer.hook_up()


## Umgekipptes Auto an Ort und Stelle wieder aufstellen.
func set_upright() -> void:
	var f := -global_basis.z
	var p := global_position
	if world != null:
		p.y = world.height_at(p.x, p.z)
	reset_to(p + Vector3(0, 0.2, 0), atan2(-f.x, -f.z))


func attach_trailer(kind: String, load_mass: float) -> void:
	detach_trailer()
	trailer = Trailer.new()
	trailer.setup(self, kind, load_mass)
	get_parent().add_child(trailer)
	trailer.hook_up()
	Game.sfx("clank")


func detach_trailer() -> void:
	if trailer != null:
		trailer.unhook()
		trailer = null


## Ist hinter dem Auto Platz für den Anhänger?
func trailer_fits() -> bool:
	return Trailer.pose_behind(self, [get_rid()]).free


## Wildhüter auf Beifahrersitz und Rückbank
func show_crew(n: int) -> void:
	for i in n:
		var p := Models.bust(3 + i * 4, "ranger")
		p.position = Vector3(0, 0, 0) if i == 0 else Vector3(-0.05 - 0.75 * (i - 1), -0.03, 0.74)
		seat_node.add_child(p)


## Reisegruppe: eine Person vorn, die anderen auf der Rückbank
func show_guests(seeds: Array) -> void:
	for i in seeds.size():
		var p := Models.bust(int(seeds[i]))
		p.position = Vector3.ZERO if i == 0 else Vector3(-0.05 - 0.75 * (i - 1), -0.03, 0.74)
		seat_node.add_child(p)


## Festgenommene sitzen hinten im Auto.
func show_caught(i: int, sd: int) -> void:
	var p := Person.new()
	p.setup(sd, "poacher")
	p.pose = "captive"
	p.scale = Vector3.ONE * 0.68
	p.position = [Vector3(-0.36, -0.09, -0.28), Vector3(0.36, -0.09, -0.28), Vector3(0.0, -0.09, 0.42)][i % 3]
	p.rotation.y = [-0.12, 0.12, 0.0][i % 3]
	load_node.add_child(p)


func show_cargo(kind: String, person_seed := -1, role := "") -> void:
	for c in load_node.get_children() + seat_node.get_children():
		c.queue_free()
	if person_seed >= 0:
		seat_node.add_child(Models.bust(person_seed, role))
	if kind == "antelope":
		var a := Models.animal("antelope")
		a.scale = Vector3.ONE * 0.75
		a.run_alone(7, true)
		load_node.add_child(a)
	elif kind != "":
		load_node.add_child(Models.cargo(kind))
