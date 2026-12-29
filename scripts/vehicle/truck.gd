class_name Truck
extends RigidBody3D
## Geländewagen mit eigener Feder-, Reifen- und Antriebsphysik.

# --- Abstimmung: hier drehen, wenn sich das Fahren anders anfühlen soll -------
# Die Zahlen je Fahrzeug stehen in garage.gd, hier nur, was für alle gilt.
const DAMP_BUMP := 2500.0        ## Dämpfung beim Einfedern
const DAMP_REBOUND := 4300.0     ## Dämpfung beim Ausfedern
const DAMP_MAX := 5500.0
const BUMP_STOP := 260000.0
const BRAKE_FRONT := 3000.0      ## Nm je Rad
const BRAKE_REAR := 1700.0
const LOAD_SENS := 0.15          ## Reifen verlieren unter Last etwas Reibwert
const HANDBRAKE := 4200.0
const SUBSTEPS := 8
const FUEL_SCALE := 11.0         ## Verbrauch gestreckt auf die Kartengröße
const FALL := 4.5                ## Stoß in m/s, der das Motorrad umwirft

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
signal crashed(loss: float)          ## ein ganzer Aufprall ist vorbei: Verlust am Zustand
signal shed(part: String)            ## ein Anbauteil ist abgefallen
signal smashed(at: Vector3)          ## Glas bricht

var kind := "gelaende"
var spec: Dictionary = Garage.spec("gelaende")
var mk := 1.0                    ## Masse im Verhältnis zum Geländewagen
var base_mass := 2100.0
var droop := 0.16                ## Ausfederweg
var bump := 0.15                 ## Einfederweg bis Anschlag
var bike := false
var fallen := false              ## Motorrad liegt auf der Seite
var _lat := 0.0                ## Seitenbeschleunigung, zu der sich das Motorrad neigt
var can_push := false          ## Hinweis zum Schieben zeigen
var _stuck := 0.0
var _offer := 0.0
var pushing := 0.0               ## Schieben von Hand, wo es keine Winde gibt: 1 vor, -1 zurück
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
var model: VehicleModel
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
var held := false                ## Leute steigen gerade ein oder aus: der Wagen bleibt stehen
var vacant: Dictionary = {}      ## Plätze, deren Fahrgast gerade draußen ist

var fuel := 60.0
var damage := Damage.new()       ## was wo kaputt ist
var condition := 100.0:          ## Gesamtzustand; ganz heil heißt auch: keine Beule mehr
	set(v):
		condition = v
		if v >= 100.0:
			damage.clear()
var heat := 0.0                  ## Motor überhitzt, weil der Kühler leckt (0 bis 1)
var _shown := 0                  ## Stand der Schäden, den das Modell zeigt
var _blow: Dictionary = {}       ## laufender Aufprall
var _blows: Array[Dictionary] = []
var extra_mass := 0.0
var steer := 0.0
var lights := false
var high := false             ## Fernlicht
var _was_dark := false
var horn := false              ## Hupe gedrückt
var _horn_t := 0.0             ## kurzes Antippen klingt trotzdem
var _call_t := 0.0             ## bis zum nächsten Ruf an die Umgebung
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
var _rise: Array[float] = [0.0, 0.0, 0.0, 0.0]   ## gezeigte Einfederung
var _parts: Array[Node3D] = []
var _shapes: Array[CollisionShape3D] = []
var fx_node: TruckEffects
var _spots: Array[SpotLight3D] = []
var _spill := SpotLight3D.new()     ## breiter Schein vor und neben dem Wagen
var _back := SpotLight3D.new()      ## Rücklicht, beim Zurücksetzen weiß
var _query := PhysicsRayQueryParameters3D.new()
var _reversing := false
var _brake_free := true
var brake_cmd := 0.0             ## Bremsmoment hinten ohne Blockierschutz, für den Anhänger
var _bottom_t := 0.0
var _warm := 0


func _init() -> void:
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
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
		wheels.append(w)
	_apply_spec("gelaende")


## Fahrwerte und Kollisionsform aus der Tabelle übernehmen
func _apply_spec(k: String) -> void:
	kind = k
	spec = Garage.spec(k)
	base_mass = spec.mass
	mk = base_mass / Garage.REF_MASS
	droop = spec.droop
	bump = spec.bump
	bike = spec.bike
	damage.setup(bike)
	_blow = {}
	_blows.clear()
	heat = 0.0
	l_per_km = spec.use
	_use_l = 0.0
	_use_m = 0.0
	fallen = false
	for w in wheels:
		w.r = spec.r
		w.inertia = spec.wheel_i
		w.pos = Vector3(w.side * float(spec.track), 0, spec.axles[0 if w.front else 1])
	for c in _shapes:
		remove_child(c)
		c.queue_free()
	_shapes.clear()
	for s: Array in spec.boxes:
		var b := BoxShape3D.new()
		b.size = s[0]
		var cs := CollisionShape3D.new()
		cs.shape = b
		cs.position = s[1]
		add_child(cs)
		_shapes.append(cs)
	dt_train.setup(spec)
	set_extra_mass(0.0)


func _ready() -> void:
	add_child(load_node)
	add_child(seat_node)
	fx_node = TruckEffects.new()
	add_child(fx_node)
	for sx: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.92, 0.74)
		l.shadow_enabled = sx > 0.0
		l.visible = false
		add_child(l)
		_spots.append(l)
	_spill.spot_range = 30.0
	_spill.spot_angle = 74.0
	_spill.spot_attenuation = 1.2
	_spill.light_energy = 7.0
	_spill.light_color = Color(1.0, 0.90, 0.72)
	_spill.rotation.x = -0.35
	_back.spot_angle = 62.0
	_back.rotation = Vector3(-0.30, PI, 0)
	for l: SpotLight3D in [_spill, _back]:
		l.visible = false
		add_child(l)
	winch = Winch.new()
	winch.truck = self
	add_child(winch)
	_query.exclude = [get_rid()]
	_query.collision_mask = 1   # abgeworfene Kisten heben den Wagen nicht an
	_dress()


## Alles Sichtbare des Fahrzeugs neu aufbauen
func _dress() -> void:
	for n in _parts:
		remove_child(n)
		n.queue_free()
	_parts.clear()
	_vis.clear()
	model = Garage.model(kind)
	_part(model)
	glass = model.glass
	_shown = -1
	model.steering.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fit_rack()
	if bike:
		driver = model.rider()
	else:
		var rim: Array[Vector3] = []
		for h in model.rim():
			rim.append(h - (spec.driver as Vector3))
		driver = Models.bust(4, "", _footwell(), rim)
		driver.position = spec.driver
	_part(driver)
	for i in 4:
		var piv := Node3D.new()
		piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		piv.add_child(VehicleModel.wheel(spec.r, spec.wheel) if not bike or i % 2 == 0 else Node3D.new())
		_part(piv)
		_vis.append(piv)
	for i in 2:
		_spots[i].position = (spec.lamps as Vector3) * Vector3(-1.0 if i == 0 else 1.0, 1, 1)
	_spill.position = (spec.lamps as Vector3) * Vector3(0, 1, 1) + Vector3(0, 0.25, -0.1)
	var z := 0.0
	for b: Array in spec.boxes:
		z = maxf(z, (b[1] as Vector3).z + (b[0] as Vector3).z * 0.5)
	_back.position = Vector3(0, 0.75, z + 0.25)
	seat_node.position = spec.seats[0]
	load_node.position = spec.beds[0]
	fx_node.fit()


func _part(n: Node3D) -> void:
	add_child(n)
	_parts.append(n)


## Dachträger, wo er passt
func fit_rack() -> void:
	if Game.has_upgrade("rack") and bool(spec.roof):
		var r := VehicleModel.rack()
		r.position = spec.rack
		r.scale = spec.rack_scale
		_part(r)


## Ein anderes Fahrzeug an derselben Stelle. Alle Verweise auf diesen Knoten bleiben gültig.
func become(k: String) -> void:
	if winch != null:
		winch.detach()
	detach_trailer()
	lights = false
	high = false
	_was_dark = false
	pushing = 0.0
	held = false
	vacant.clear()
	damage.clear()
	_apply_spec(k)
	if is_node_ready():
		_dress()
		show_load([], [])
		var f := -global_basis.z
		var p := global_position
		if world != null:
			p.y = _floor(p)
		reset_to(p, atan2(-f.x, -f.z))


func has_winch() -> bool:
	return float(spec.winch[0]) > 0.0


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func forward_speed() -> float:
	return linear_velocity.dot(-global_basis.z)


func set_extra_mass(m: float) -> void:
	extra_mass = m
	mass = base_mass + m
	center_of_mass = (spec.com as Vector3).lerp(spec.load_com, m / mass)
	inertia = (spec.inertia as Vector3) * Vector3(1.0 + m / base_mass * 1.1, 1.0 + m / base_mass * 1.1, 1.0 + m / base_mass * 0.8)


## Reichweite in km beim zuletzt gefahrenen Verbrauch
func fuel_range() -> float:
	return fuel / l_per_km


func tank_size() -> float:
	return float(spec.tank) + (float(spec.tank_up) if Game.has_upgrade("tank") else 0.0)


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
		if int(spec.locks) == 0:
			Game.toast("%s hat keine Sperren" % spec.name)
			return
		dt_train.lock = (dt_train.lock + 1) % 3
		Game.sfx("switch")
		Game.toast(["Sperren offen", "Mittendifferenzial gesperrt", "Mitte und Hinterachse gesperrt"][dt_train.lock])
	elif e.is_action_pressed("lights"):
		# aus, Abblendlicht, Fernlicht
		high = lights and not high
		lights = high or not lights
		Game.sfx("switch")
		Game.toast("Fernlicht" if high else "Abblendlicht" if lights else "Licht aus")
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
	if (spec.modes as Array).size() < 2:
		Game.toast("%s fährt immer mit Heckantrieb" % spec.name)
		return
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
		honk(controls_enabled and (Input.is_action_pressed("horn") or Input.is_action_pressed("horn_pad") and dt_train.auto and not winch.attached), dt)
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
		var arb := float(spec.arb[a]) * (l.comp - r.comp)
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
			w.omega += (w.drive - f.x * w.r) * h / w.inertia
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
	apply_central_force(-linear_velocity * linear_velocity.length() * float(spec.drag))
	wade = world.water_depth(global_position.x, global_position.z) if world != null and not on_deck(global_position) else 0.0
	if wade > 0.05:
		# Wasserwiderstand wächst mit Tiefe und Tempo
		var fl := Vector3(linear_velocity.x, 0, linear_velocity.z)
		apply_central_force(-fl * wade * (700.0 + 420.0 * fl.length()) * mk * float(spec.wade))
	if bike:
		_balance()
	if pushing != 0.0 and not fallen:
		_push()
	_feedback(dt)


## Motorrad: Der Fahrer legt sich passend zu Tempo und Bogen in die Kurve und stützt sich im Stand ab.
func _balance() -> void:
	if fallen:
		return
	var f := -global_basis.z
	var v := forward_speed()
	var up_hold := clampf((absf(v) - 1.0) / 4.0, 0.0, 1.0)
	var bend := v * v * tan(steer) / (float(spec.axles[1]) - float(spec.axles[0]))
	# Die Neigung folgt weich, sonst schleudert ein Lenkruck die Maschine in die Luft
	_lat = move_toward(_lat, clampf(lerpf(-v * angular_velocity.y, bend, 0.85), -6.5, 6.5) * up_hold, 16.0 * get_physics_process_delta_time())
	var lat := _lat
	var lean := -asin(clampf(global_basis.x.y, -1.0, 1.0))
	if global_basis.y.y < 0.35:
		fallen = true
		return
	var w := 14.0
	var i := inertia.z
	apply_torque(f * i * (w * w * (atan(lat / 9.81) - lean) - 1.7 * w * angular_velocity.dot(f)))
	# Gewicht verlagern: vor und zurück dämpfen, im Flug die Nase dem Weg nach ausrichten
	var air := not wheels[0].contact and not wheels[2].contact
	var nose := asin(clampf(f.y, -1.0, 1.0))
	apply_torque(global_basis.x * inertia.x * ((-6.0 * (nose + 0.05) if air else 0.0) - (4.0 if air else 2.5) * angular_velocity.dot(global_basis.x)))
	# Er führt auch das ausbrechende Heck: gewünschte gegen wirkliche Drehung
	if absf(v) > 1.5 and (wheels[0].contact or wheels[2].contact):
		var turn := -bend / v
		var most := 6.5 / absf(v)
		var side := atan2(linear_velocity.dot(global_basis.x), absf(v)) * signf(v)
		apply_torque(global_basis.y * inertia.y * 20.0 * (clampf(turn, -most, most) - angular_velocity.dot(global_basis.y) - 1.5 * side))


## Ohne Winde bleibt nur die Muskelkraft: anbieten, sobald der Wagen feststeckt oder der Tank leer ist
func _push_offer(dt: float) -> void:
	var trying := maxf(in_gas, in_brake if dt_train.gear < 0 else 0.0) > 0.3 and in_hand < 0.5
	_stuck = _stuck + dt if trying and speed_kmh() < 2.5 else maxf(_stuck - dt, 0.0)
	if _stuck > 1.2 or fuel <= 0.0 and speed_kmh() < 3.0 or pushing != 0.0:
		_offer = 5.0
	_offer = maxf(_offer - dt, 0.0)
	can_push = _offer > 0.0 and not has_winch() and not fallen and flipped_t < 0.5


## Von Hand schieben: kräftig, aber nur im Schritttempo
func _push() -> void:
	var f := -global_basis.z * signf(pushing)
	var need := 1.3 - linear_velocity.dot(f)
	apply_central_force(f * mass * clampf(need * 14.0, 0.0, 9.0))
	for w in wheels:
		w.dug = move_toward(w.dug, 0.0, 0.01)


## Hupe: ertönt, solange gedrückt wird. Wer in der Nähe ist, hört es sofort und dann immer wieder.
func honk(on: bool, dt: float) -> void:
	_horn_t = 0.16 if on else maxf(_horn_t - dt, 0.0)
	horn = _horn_t > 0.0
	_call_t = maxf(_call_t - dt, 0.0) if horn else 0.0
	if on and _call_t <= 0.0:
		_call_t = 0.6
		Game.honked.emit(global_position)


func _drive_logic(dt: float) -> void:
	var v := forward_speed()
	var gas := in_gas
	var brk := in_brake
	if dt_train.auto and not held:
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
	if held:
		gas = 0.0
		brk = 0.6
		hold = 1.0
	if gas < 0.03 and absf(v) < 0.5:
		hold = maxf(hold, 0.6)
	# Berganfahrhilfe: bremst sanft, solange das Auto gegen den Gang rollt
	var against := -v if dt_train.gear > 0 else v
	var assist := clampf((against - 0.03) * 1.5, 0.0, 1.0) if gas > 0.03 and dt_train.gear != 0 and against < 2.0 else 0.0
	dt_train.running = fuel > 0.0
	var leak := float(damage.part.cooler)
	var boil := leak > 0.25 and gas > 0.75 and dt_train.running
	heat = move_toward(heat, 1.0 if boil else 0.0, dt * (0.05 * leak if boil else 0.10))
	dt_train.throttle = gas * damage.power(heat)
	if bike:
		# Feine Gashand: ein durchdrehendes Hinterrad verliert den Halt zur Seite
		var spin := maxf(absf(wheels[2].omega), absf(wheels[3].omega)) * wheels[2].r - absf(v)
		dt_train.throttle *= clampf(1.0 - (spin - 0.7) / 2.0, 0.12, 1.0)
	dt_train.auto_shift(v, dt, brk, spec.r)
	var used := (0.00035 * minf(mk, 1.5) + maxf(dt_train.torque_out, 0.0) * dt_train.we * 7.2e-8) * dt * FUEL_SCALE
	fuel = maxf(fuel - used, 0.0)
	_use_l += used
	var top: float = spec.steer
	var lim := top / (1.0 + pow(absf(v) / float(spec.steer_fade), 2.0))
	if bike:
		lim = minf(lim, atan((float(spec.axles[1]) - float(spec.axles[0])) * 6.5 / maxf(v * v, 1.0)))
	if v > 3.0 and not bike:
		# Gegenlenken: Rutscht das Heck, darf weiter eingeschlagen werden
		var side := atan2(linear_velocity.dot(global_basis.x), v)
		if in_steer * side > 0.0:
			lim = minf(maxf(lim, absf(side) + 0.05), top)
	# Eine verzogene Lenkung läuft zur Seite, gegenlenken hilft
	var veer := damage.pull() * smoothstep(0.5, 4.0, absf(v))
	steer = move_toward(steer, clampf(clampf(in_steer, -1, 1) * lim + veer, -top, top), dt * (1.3 if not bike else maxf(lim * 2.2, 0.03)) * damage.turn_rate())
	brake_cmd = brk * BRAKE_REAR + hold * HANDBRAKE + assist * 2200.0     # für den Anhänger
	var bk := mk * float(spec.r) / 0.40
	for w in wheels:
		var pedal := brk * (BRAKE_FRONT if w.front else BRAKE_REAR) * bk
		if absf(w.vx) > 1.5 and w.contact:
			# Blockierschutz: Räder drehen weiter, der Wagen bleibt lenkbar
			pedal *= clampf(1.0 - (1.0 - w.omega * w.r / w.vx - 0.08) / 0.10, 0.0, 1.0)
		if bike and w.front:
			# Vorn nur so fest, dass das Hinterrad am Boden bleibt
			pedal *= clampf((wheels[2].load_n + wheels[3].load_n) / (mass * 9.81 * 0.12), 0.25, 1.0)
		w.brake = pedal + (0.0 if w.front else hold * HANDBRAKE * bk) + assist * 2200.0 * bk
		if hold > 0.3 and absf(v) < 0.5 and w.front:
			w.brake += 2500.0 * bk
		if w.front:
			# Ackermann: kurveninneres Rad schlägt stärker ein
			w.steer = steer * (1.0 + 0.16 * w.side * steer / top)


## Oben auf einer Brücke? Wer darunter durch den Fluss fährt, zählt nicht dazu.
func on_deck(p: Vector3) -> bool:
	return world != null and not world.decks.is_empty() and p.y > world.deck_at(p.x, p.z) - 0.6 and world.deck_at(p.x, p.z) > -INF


## Standhöhe: Fahrbahn der Brücke oder Boden
func _floor(p: Vector3) -> float:
	return world.deck_at(p.x, p.z) if on_deck(p) else world.height_at(p.x, p.z)


func _surface(p: Vector3) -> int:
	if surface_override >= 0:
		return surface_override
	if on_deck(p):
		return WorldGen.Surf.TRACK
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
	var reach := 0.65 * w.r
	for o: float in [0.0, reach, -reach]:
		var drop := sqrt(w.r * w.r - o * o)
		var top := hubw + fwd * o + up * 0.45
		_query.from = top
		_query.to = top - up * (0.45 + droop + drop)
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
		w.hub = move_toward(w.hub, -droop, dt * 2.5)
		w.comp = w.hub
		w.load_n = 0.0
		return
	if w.normal.dot(up) < 0.35:
		w.normal = (w.normal + up).normalized()
	w.surface = _surface(w.point)
	var sp: Array = SURF[w.surface]
	var rise := 0.0
	if w.body == null:
		rise = _rough.get_noise_2d(w.point.x, w.point.z) * float(sp[2])
		# Schlaglöcher auf der Piste
		if w.surface <= WorldGen.Surf.EARTH:
			var ph := _rough.get_noise_2d(w.point.x * 0.8 + 300.0, w.point.z * 0.8)
			rise -= smoothstep(0.52, 0.72, ph) * 0.08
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
			dig += w.bog * float(spec.bog) * (float(k[2]) + float(k[3]) * w.dug)
		else:
			w.dug = 0.0
		w.sink = move_toward(w.sink, dig, dt * (0.05 + 0.06 * w.bog if dig > w.sink else 0.09))
	else:
		w.sink = move_toward(w.sink, 0.0, dt * 0.4)
	var no := wheels.find(w)
	var target := best + rise - w.sink - (0.05 if damage.flat(no) else 0.0)
	if not was:
		w.hub = maxf(w.hub, minf(target, 0.0) - 0.04)
	var prev := w.hub
	# Der Reifen schluckt sehr kurze Stöße.
	w.hub = lerpf(w.hub, target, 1.0 - exp(-dt / 0.016))
	w.hub = maxf(w.hub, -droop)
	w.comp = w.hub
	var vel := (w.hub - prev) / dt
	var spring: float = spec.spring[0 if w.front else 1]
	# Ruhelage waagerecht: jede Achse trägt ihren Anteil nach dem Schwerpunkt
	var share := 0.25
	if spec.level:
		var f_ := clampf((float(spec.axles[1]) - (spec.com as Vector3).z) / (float(spec.axles[1]) - float(spec.axles[0])), 0.2, 0.8)
		share = 0.5 * (f_ if w.front else 1.0 - f_)
	var pre := base_mass * 9.81 * share / spring
	var f := spring * maxf(w.comp + pre - damage.sag(no), 0.0)
	f += clampf(vel * (DAMP_BUMP if vel > 0.0 else DAMP_REBOUND), -DAMP_MAX, DAMP_MAX) * mk * float(spec.damp) * damage.damping(no)
	if w.comp > bump:
		# Der Gummianschlag schluckt Energie, sonst wirft er den Wagen in die Luft
		f += (w.comp - bump) * BUMP_STOP * mk * (1.0 if vel > 0.0 else 0.25)
		if vel > 0.5 and _bottom_t <= 0.0 and _warm > 120:
			_bottom_t = 0.15
			bottomed.emit(clampf(vel / 3.0, 0.1, 1.0))
		if vel > 1.2 and not rush:
			damage.jolt(no, _hurt((vel - 1.2) * 0.35))
	w.load_n = clampf(f, 0.0, 38000.0 * mk)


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
	w.mu = float(sp[0]) * grip * float(spec.grip) * clampf(1.0 - LOAD_SENS * (w.load_n / (base_mass * 9.81 * 0.25) - 1.0), 0.75, 1.12)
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
		drag = w.bog * float(spec.bog) * (float(TRIAL[w.trial][5]) + float(TRIAL[w.trial][6]) * w.dug)
	w.plow = w.load_n * drag
	w.roll_res = w.load_n * (float(sp[1]) + w.sink * 0.9) * w.r
	if damage.flat(wheels.find(w)):
		w.mu *= 0.78
		w.roll_res += w.load_n * 0.05 * w.r


## Zustand senken; gibt den Verlust zurück, auch wenn schon alles auf null ist
func _hurt(amount: float) -> float:
	if _warm < 240 or amount <= 0.0:
		return 0.0
	var loss := amount * float(spec.frail) * (0.55 if Game.has_upgrade("suspension") else 1.0)
	condition = maxf(condition - loss, 0.0)
	return loss


## Ein Aufprall verteilt sich auf viele Rechenschritte: sammeln, bis er vorbei ist
func _gather(state: PhysicsDirectBodyState3D, loss: float) -> void:
	var p := Vector3.ZERO
	var d := Vector3.ZERO
	var n := 0.0
	for i in state.get_contact_count():
		var j := state.get_contact_impulse(i)
		var at := state.transform.affine_inverse() * state.get_contact_local_position(i)
		p += at * j.length()
		n += j.length()
		var push := state.transform.basis.inverse() * j
		# Immer nach innen, egal auf wen der Stoß gerechnet ist
		d += push if push.dot(Vector3(0, 0.6, 0) - at) > 0.0 else -push
	if n <= 0.0:
		return
	if _blow.is_empty():
		_blow = {"p": Vector3.ZERO, "d": Vector3.ZERO, "n": 0.0, "loss": 0.0, "t": 0.15}
	_blow.p += p
	_blow.d += d
	_blow.n += n
	_blow.loss += loss


## Der Aufprall ist vorbei: was hat er angerichtet?
func strike(p: Vector3, d: Vector3, loss: float) -> void:
	if loss < 0.4:
		return
	d = d.normalized()
	damage.hit(p, d, loss, spec)
	var s := clampf(loss / 30.0, 0.0, 1.0)
	var front := model.windscreen()
	var panes := model.panes_strained(damage)
	if loss > 5.0:
		for i in model.panes_near(p, 0.30 + 0.45 * s):
			if not i in panes and (loss > 8.0 or model.laminated(i)):
				panes.append(i)
		if d.z > 0.5 and loss > 16.0 and front >= 0 and not front in panes and not damage.glass.has(front):
			panes.append(front)      # die Wucht geht durch den ganzen Rahmen
	for i in panes:
		# Verbundglas springt nur und fällt erst bei einem zweiten schweren Schlag heraus
		var tough := model.laminated(i)
		if tough and damage.glass.has(i) and loss < 20.0:
			continue
		if damage.crack(i, not tough):
			smashed.emit(p)
	if loss > 9.0:
		var near := model.loose_near(p, 0.12 + 0.25 * s)
		near.erase("hood")
		if model._tags.has("hood") and d.z > 0.5 and loss > 18.0 and absf(p.x) < 0.7:
			near.append("hood")      # das Schloss springt auf
		if bike and loss > 14.0:
			near.append("mirror_l" if p.x + d.x * -0.5 < 0.0 else "mirror_r")
		for n in near:
			if damage.loosen(n) == 2:
				model.wear(damage)
				shed.emit(n)
				if is_inside_tree() and get_parent() != null:
					Scrap.drop(self, n)
	crashed.emit(loss)


## Flicken am Wegesrand
func patch() -> void:
	damage.patch()
	heat = 0.0


## Werkstatt: Zustand um a Punkte heben und den entsprechenden Teil der Schäden beheben
func mend(a: float) -> void:
	damage.mend(a / maxf(100.0 - condition, 1.0))
	condition = minf(condition + a, 100.0)


func _feedback(dt: float) -> void:
	_warm += 1
	var a := (linear_velocity - _prev_v) / dt
	_prev_v = linear_velocity
	accel = accel.lerp(a, 1.0 - exp(-dt / 0.05))
	_bottom_t -= dt
	if not _blow.is_empty():
		_blow.t -= dt
		if _blow.t <= 0.0:
			_blows.append(_blow)
			_blow = {}
	_push_offer(dt)
	jolt = lerpf(jolt, absf(accel.dot(global_basis.y)), 1.0 - exp(-dt / 0.3)) if _warm > 120 else 0.0
	shake = lerpf(shake, rattle_of(accel, global_basis.y), 1.0 - exp(-dt / 0.6)) if _warm > 120 else 0.0
	odometer += linear_velocity.length() * dt
	_use_m += linear_velocity.length() * dt
	if _use_m > 150.0:
		l_per_km = lerpf(l_per_km, clampf(_use_l / _use_m * 1000.0, float(spec.use) * 0.5, float(spec.use) * 3.125), 0.3)
		_use_l = 0.0
		_use_m = 0.0
	var over := fallen or global_basis.y.y < 0.35 or trailer != null and trailer.tipped()
	flipped_t = flipped_t + dt if over and speed_kmh() < 4.0 else 0.0


## Stöße vom Boden zählen voll, Bremsen und Kurven erst, wenn es ruppig wird
static func rattle_of(a: Vector3, up: Vector3) -> float:
	var v := a.dot(up)
	return Vector2(v, maxf((a - up * v).length() - 3.5, 0.0)).length()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var imp := 0.0
	for i in state.get_contact_count():
		imp += state.get_contact_impulse(i).length()
	if imp > 1500.0 * mk and _warm > 240:
		# Nach Tempoänderung statt Wucht: Rempler beim Rangieren sind billig
		var dv := maxf(imp / mass - 1.0, 0.0)
		_gather(state, _hurt(1.5 * pow(dv, 1.5) * (0.4 if rush else 1.0)))
		bumped.emit(clampf(imp / (6000.0 * mk), 0.1, 1.0))
		if bike and imp / mass > FALL and not fallen:
			fallen = true


func _process(dt: float) -> void:
	for b in _blows:
		strike(b.p / b.n, b.d, b.loss)
	_blows.clear()
	if _shown != damage.rev:
		_shown = damage.rev
		model.wear(damage)
	model.wear_step(dt, jolt, linear_velocity.length())
	for i in 4:
		var w := wheels[i]
		var y := clampf(w.comp, -droop, bump + 0.04)
		if bike:
			y = clampf((wheels[i - i % 2].comp + wheels[i - i % 2 + 1].comp) * 0.5, -droop, bump + 0.04)
		_rise[i] = lerpf(_rise[i], y, 1.0 - exp(-dt * 40.0))
		_vis[i].transform = model.wheel_pose(w.pos if not bike else Vector3(0, 0, w.pos.z), _rise[i], w.steer, w.front)
		(_vis[i].get_child(0) as Node3D).rotation.x = -w.angle
	model.turn(steer)
	model.animate(_rise[0], _rise[1], _rise[2], _rise[3], global_basis.inverse() * accel, odometer)
	model.set_dials(speed_kmh() / float(spec.dial), dt_train.rpm() / float(spec.rev_top) if dt_train.running else 0.0, fuel / tank_size(), condition / 100.0, Game.clock)
	var night := DayCycle.is_dark()
	if night != _was_dark:
		# In der Dämmerung schaltet sich das Licht von selbst ein und am Morgen aus
		_was_dark = night
		lights = night
		high = false
	model.high = high
	model.set_lamps(lights, maxf(wheels[0].brake / (BRAKE_FRONT * mk), 0.0) if in_brake > 0.03 and not _reversing or in_gas > 0.03 and _reversing else 0.0, _reversing and in_brake > 0.03, night)
	var v := speed_kmh()
	if wade > 0.15:
		washed = move_toward(washed, 1.0, dt * 0.6)
		dirt = move_toward(dirt, 0.0, dt * (0.04 + v * 0.012))
	else:
		washed = move_toward(washed, 0.0, dt * 0.04)
		dirt = move_toward(dirt, 1.0, dt * v * 0.00010 * (1.0 if wheels[0].surface != WorldGen.Surf.MUD else 5.0))
	model.tint(dirt, washed)
	for i in 2:
		var l := _spots[i]
		l.visible = lights and (bike or not damage.lamp[i])
		l.rotation.x = -0.035 if high else -0.075
		l.spot_range = 170.0 if high else 85.0
		l.spot_angle = 27.0 if high else 34.0
		l.spot_attenuation = 0.55 if high else 0.75
		l.light_energy = (26.0 if high else 14.0) * (0.5 if bike and (damage.lamp[0] or damage.lamp[1]) else 1.0)
	_spill.visible = lights
	var rev := _reversing and in_brake > 0.03
	_back.visible = (lights or rev) and night
	_back.light_color = Color(1.0, 0.96, 0.88) if rev else Color(1.0, 0.10, 0.05)
	_back.light_energy = 5.0 if rev else (0.6 if in_brake > 0.03 else 0.12)
	_back.spot_range = 20.0 if rev else 5.0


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
	fallen = false
	_lat = 0.0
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
		p.y = _floor(p)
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


## Alles an Bord: Ladung je Platz auf der Ladefläche, Leute als [Seed, Rolle] der Reihe nach oder mit Platz
func show_load(goods: Array, people: Array) -> void:
	for c in load_node.get_children() + seat_node.get_children():
		c.queue_free()
	for i in mini(goods.size(), (spec.beds as Array).size()):
		var n: Node3D
		if goods[i] == "antelope":
			var a := Models.animal("antelope")
			# Quer auf dem Boden, den Kopf zur Heckklappe: längs passten Hals und Hörner nicht hinein
			a.scale = Vector3.ONE * 0.65
			a.rotation.y = PI / 2.0
			a.snug = true
			a.snug_turn = spec.pet_turn
			a.run_alone(7, true)
			n = a
		else:
			n = Models.cargo(goods[i])
			if bike:
				n.scale = Vector3.ONE * 0.52
		n.position = (spec.beds[i] as Vector3) - (spec.beds[0] as Vector3)
		if n is Critter:
			n.position += spec.pet
		load_node.add_child(n)
	for i in people.size():
		show_seat(int(people[i][2]) if (people[i] as Array).size() > 2 else i, int(people[i][0]), str(people[i][1]))


## Boden unter der Sitzfläche, wie in Boarding.track
func _footwell() -> float:
	return -0.30 if kind == "bus" else -0.42


func show_seat(i: int, sd: int, role := "") -> void:
	if i >= (spec.seats as Array).size():
		return
	var p: Node3D
	if bike:
		p = (model as BikeModel).passenger(sd, role)
		p.position -= spec.seats[0]
	else:
		p = Models.bust(sd, role, _footwell())
		p.position = (spec.seats[i] as Vector3) - (spec.seats[0] as Vector3)
	p.set_meta("seat", i)
	p.visible = not vacant.has(i)
	seat_node.add_child(p)


## Fahrgast auf Platz i ist draußen oder wieder da; negative Plätze liegen auf der Ladefläche
func vacate(i: int, away: bool) -> void:
	if away:
		vacant[i] = true
	else:
		vacant.erase(i)
	for n in seat_node.get_children() + load_node.get_children():
		if n.has_meta("seat") and int(n.get_meta("seat")) == i:
			(n as Node3D).visible = not away


## Wildhüter auf den ersten Plätzen
func show_crew(n: int) -> void:
	for i in n:
		show_seat(i, 3 + i * 4, "ranger")


func caught_seat(i: int) -> int:
	return 2 + i if (spec.seats as Array).size() > 3 else -1 - i


## Festgenommene sitzen hinten im Auto, im Bus und Safariwagen auf den hinteren Bänken.
func show_caught(i: int, sd: int) -> void:
	if caught_seat(i) >= 0:
		show_seat(caught_seat(i), sd, "poacher")
		return
	var p := Person.new()
	p.setup(sd, "poacher")
	p.pose = "captive"
	p.scale = Vector3.ONE * 0.68
	p.position = [Vector3(-0.36, -0.09, -0.28), Vector3(0.36, -0.09, -0.28), Vector3(0.0, -0.09, 0.42)][i % 3]
	p.rotation.y = [-0.12, 0.12, 0.0][i % 3]
	p.set_meta("seat", -1 - i)
	p.visible = not vacant.has(-1 - i)
	load_node.add_child(p)
