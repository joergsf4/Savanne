class_name AudioKit
extends Node
## Sämtliche Geräusche werden berechnet, es gibt keine Audiodateien. Das meiste entsteht nach
## und nach im Titelbild, damit der Start nicht hängt; was vorher gebraucht wird, sofort.

const RATE := 22050
const VOICES := 9            ## gleichzeitige Klänge im Raum

static var it: AudioKit

var truck: Truck
var _p: Dictionary = {}
var _one: Dictionary = {}
var _todo: Dictionary = {}   ## Name -> Callable, die den Klang berechnet
var _space: Array[AudioStreamPlayer3D] = []
var _horn_raw := PackedFloat32Array()
var _rattle_t := 0.0
var _tick_t := 0.0
var _bird_t := 4.0
var _lion_t := 50.0
var _gear := 1
var _wade := 0.0
var _splash_t := 0.0
var _surf := Vector3.ZERO    ## Anteile Schotter, weich, nass
var level := 1.0             ## leiser in der Vorführung


func _ready() -> void:
	it = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for q: Array in [["engine", _engine], ["engine_bike", _single], ["load", _load_layer], ["gravel", _gravel], ["soft", _noise.bind(1.4, 0.07, 1.3)], ["wet", _wet], ["wind", _noise.bind(2.5, 0.03, 2.2)],
			["skid", _noise.bind(1.0, 0.45, 0.35)], ["night", _crickets], ["cicada", _cicadas], ["winch", _whir], ["horn", _horn], ["hiss", _noise.bind(1.2, 0.75, 0.32)]]:
		_loop(q[0], q[1])
	# Klänge im Raum, als Schleife an einem Objekt
	_todo["raider"] = func() -> AudioStreamWAV: return _wav(_raider(), true)
	_todo["fire"] = func() -> AudioStreamWAV: return _wav(_fire(), true)
	_todo["steam"] = func() -> AudioStreamWAV: return _wav(_noise(1.2, 0.75, 0.32), true)
	_todo["clank"] = _shot.bind([[900.0, 0.5], [1370.0, 0.4], [2210.0, 0.25]], 0.35, 14.0)
	_todo["accept"] = _tune.bind([523.0, 659.0], 0.10)
	_todo["step"] = _tune.bind([587.0, 784.0], 0.08)
	_todo["success"] = _tune.bind([523.0, 659.0, 784.0, 1046.0], 0.12)
	_todo["radio"] = _tune.bind([1200.0, 900.0, 1200.0, 900.0], 0.07)
	_todo["honk"] = _toot.bind(1.12)
	_todo["honk_low"] = _toot.bind(0.62)
	_todo["click"] = _shot.bind([[700.0, 0.35]], 0.06, 60.0)
	# Schichten: Beginn, Dauer, Frequenz von, bis, Pegel, Abklingen, Rauschen (0 Ton, 1 Rauschband)
	var kits := {
		"thud": [[0.0, 0.25, 95.0, 58.0, 0.60, 16.0, 0], [0.0, 0.14, 520.0, 330.0, 0.55, 30.0, 1], [0.0, 0.05, 1500.0, 900.0, 0.25, 70.0, 1]],
		"bottom": [[0.0, 0.18, 92.0, 54.0, 0.55, 20.0, 0], [0.0, 0.12, 640.0, 380.0, 0.60, 34.0, 1]],
		"rattle0": [[0.0, 0.05, 1350.0, 1300.0, 0.35, 90.0, 0], [0.018, 0.04, 2300.0, 2200.0, 0.30, 110.0, 1]],
		"rattle1": [[0.0, 0.04, 1900.0, 1850.0, 0.30, 100.0, 0], [0.026, 0.05, 1500.0, 1450.0, 0.22, 90.0, 0]],
		"rattle2": [[0.0, 0.05, 820.0, 760.0, 0.35, 80.0, 1], [0.012, 0.05, 2700.0, 2600.0, 0.20, 100.0, 0]],
		"clunk": [[0.0, 0.09, 190.0, 165.0, 0.45, 42.0, 0], [0.004, 0.06, 420.0, 400.0, 0.32, 60.0, 0], [0.0, 0.03, 1400.0, 1000.0, 0.15, 110.0, 1]],
		"shutter": [[0.0, 0.025, 3100.0, 2700.0, 0.35, 170.0, 1], [0.055, 0.03, 2300.0, 1900.0, 0.32, 150.0, 1]],
		"switch": [[0.0, 0.02, 2400.0, 2300.0, 0.35, 180.0, 1], [0.028, 0.03, 1500.0, 1400.0, 0.30, 140.0, 0]],
		"latch": [[0.0, 0.05, 900.0, 520.0, 0.35, 60.0, 1], [0.05, 0.10, 260.0, 190.0, 0.30, 38.0, 0]],
		"door": [[0.0, 0.20, 135.0, 95.0, 0.60, 24.0, 0], [0.0, 0.10, 480.0, 300.0, 0.45, 40.0, 1], [0.02, 0.03, 2100.0, 1900.0, 0.22, 120.0, 0]],
		"cuffs": [[0.00, 0.02, 3100.0, 3000.0, 0.4, 170.0, 1], [0.035, 0.02, 3300.0, 3200.0, 0.4, 170.0, 1], [0.07, 0.02, 3500.0, 3400.0, 0.4, 170.0, 1], [0.105, 0.07, 2600.0, 2550.0, 0.35, 60.0, 0],
			[0.34, 0.02, 3100.0, 3000.0, 0.4, 170.0, 1], [0.375, 0.02, 3300.0, 3200.0, 0.4, 170.0, 1], [0.41, 0.07, 2700.0, 2650.0, 0.35, 60.0, 0]],
		"splinter": [[0.0, 0.10, 900.0, 500.0, 0.9, 32.0, 1], [0.03, 0.05, 2200.0, 1700.0, 0.6, 70.0, 1], [0.07, 0.06, 1300.0, 1000.0, 0.6, 60.0, 1], [0.12, 0.04, 2900.0, 2400.0, 0.45, 80.0, 1], [0.17, 0.07, 1000.0, 700.0, 0.4, 50.0, 1], [0.0, 0.12, 170.0, 110.0, 0.4, 28.0, 0]],
		"crunch": [[0.0, 0.30, 120.0, 62.0, 0.70, 12.0, 0], [0.0, 0.22, 780.0, 360.0, 0.80, 16.0, 1], [0.05, 0.20, 1650.0, 900.0, 0.50, 20.0, 1], [0.12, 0.16, 520.0, 300.0, 0.45, 22.0, 1], [0.02, 0.30, 640.0, 610.0, 0.16, 14.0, 0]],
		"glass": [[0.0, 0.05, 4200.0, 3000.0, 0.7, 60.0, 1], [0.02, 0.22, 3150.0, 3120.0, 0.20, 22.0, 0], [0.05, 0.20, 4350.0, 4300.0, 0.16, 26.0, 0], [0.10, 0.16, 3700.0, 3660.0, 0.14, 30.0, 0], [0.16, 0.14, 5100.0, 5050.0, 0.12, 34.0, 0], [0.24, 0.10, 4600.0, 4560.0, 0.08, 40.0, 0]],
		"puff": [[0.0, 0.9, 3400.0, 1500.0, 0.55, 4.0, 1], [0.0, 0.08, 300.0, 160.0, 0.5, 40.0, 0]],
		"splash": [[0.0, 0.60, 900.0, 420.0, 0.75, 7.0, 1], [0.03, 0.45, 2600.0, 1600.0, 0.40, 9.0, 1], [0.10, 0.14, 380.0, 620.0, 0.12, 20.0, 0]],
		"drum": [[0.0, 0.32, 128.0, 78.0, 0.75, 11.0, 0], [0.0, 0.05, 700.0, 420.0, 0.45, 60.0, 1]],
		"drum_hi": [[0.0, 0.16, 265.0, 215.0, 0.50, 24.0, 0], [0.0, 0.04, 1300.0, 900.0, 0.45, 80.0, 1]],
		"pound": [[0.0, 0.14, 160.0, 105.0, 0.65, 28.0, 0], [0.0, 0.07, 620.0, 420.0, 0.50, 48.0, 1]],
		"goat": _bleat(),
		"hooves": _gallop(),
		"wings": _flap(),
		"lion": [[0.0, 1.5, 92.0, 128.0, 0.55, 1.2, 0], [0.0, 1.5, 230.0, 330.0, 0.80, 1.3, 1], [1.7, 0.8, 100.0, 82.0, 0.45, 3.0, 0], [1.7, 0.8, 260.0, 210.0, 0.65, 3.0, 1], [2.6, 0.6, 96.0, 78.0, 0.30, 4.0, 0], [2.6, 0.6, 250.0, 200.0, 0.45, 4.0, 1]],
		"bird0": [[0.0, 0.14, 2500.0, 3300.0, 0.4, 7.0, 0], [0.20, 0.14, 2500.0, 3300.0, 0.4, 7.0, 0], [0.42, 0.30, 3500.0, 2300.0, 0.4, 5.0, 0]],
		"bird1": [[0.0, 0.32, 1900.0, 1750.0, 0.4, 4.0, 0], [0.42, 0.32, 1500.0, 1420.0, 0.4, 4.0, 0], [0.84, 0.40, 1500.0, 1400.0, 0.35, 4.0, 0]],
		"bird2": [[0.0, 0.05, 3800.0, 3000.0, 0.4, 20.0, 0], [0.09, 0.05, 3800.0, 3000.0, 0.4, 20.0, 0], [0.18, 0.05, 3900.0, 3000.0, 0.4, 20.0, 0], [0.27, 0.05, 3900.0, 3100.0, 0.4, 20.0, 0], [0.36, 0.05, 4000.0, 3100.0, 0.35, 20.0, 0]],
		"bird3": [[0.0, 0.22, 820.0, 760.0, 0.45, 6.0, 0], [0.30, 0.16, 860.0, 800.0, 0.40, 8.0, 0], [0.50, 0.34, 790.0, 700.0, 0.45, 5.0, 0]],
	}
	for n: String in kits:
		_todo[n] = _layers.bind(kits[n])
	if not OS.has_feature("web") and AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
	Game.sound.connect(play)
	Game.sound_at.connect(play_at)


func _exit_tree() -> void:
	if it == self:
		it = null


## Fertiger Klang, notfalls sofort berechnet
func stream(n: String) -> AudioStreamWAV:
	if not _one.has(n):
		if not _todo.has(n):
			return null
		_one[n] = (_todo[n] as Callable).call()
		_todo.erase(n)
	return _one[n]


## Alles auf einmal berechnen, für Tests
func finish() -> void:
	for n: String in _todo.keys():
		stream(n)


func play(n: String, vol := -8.0) -> void:
	var s := stream(n)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = vol
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## Klang an einer Stelle der Welt. reach = Entfernung, in der er verklingt
func play_at(n: String, pos: Vector3, vol := 0.0, reach := 60.0) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(pos) > reach or level <= 0.01:
		return
	if _space.size() >= VOICES:
		return
	var s := stream(n)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol + linear_to_db(maxf(level, 0.001))
	p.max_distance = reach
	p.unit_size = reach * 0.16
	p.pitch_scale = randf_range(0.94, 1.06)
	add_child(p)
	p.global_position = pos
	p.play()
	_space.append(p)
	p.finished.connect(func() -> void:
		_space.erase(p)
		p.queue_free())


## Dauerklang an einem Objekt; null ohne Tonausgabe
static func attach(n: String, to: Node3D, vol: float, reach: float) -> AudioStreamPlayer3D:
	if it == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = it.stream(n)
	p.volume_db = vol
	p.max_distance = reach
	p.unit_size = reach * 0.14
	to.add_child(p)
	return p


func bind(t: Truck) -> void:
	truck = t
	_gear = t.dt_train.gear
	var trim := func() -> float: return linear_to_db(maxf(level, 0.001))
	t.bumped.connect(func(s: float) -> void:
		if _rattle_t <= 0.0:
			_rattle_t = 0.25
			play("thud", lerpf(-16.0, -3.0, s) + float(trim.call())))
	t.crashed.connect(func(loss: float) -> void:
		if loss > 3.0:
			play("crunch", lerpf(-18.0, -4.0, clampf(loss / 30.0, 0.0, 1.0)) + float(trim.call())))
	t.smashed.connect(func(_p: Vector3) -> void: play("glass", -12.0 + float(trim.call())))
	t.shed.connect(func(_n: String) -> void: play("clank", -10.0 + float(trim.call())))
	t.damage.broke.connect(func(what: String, _text: String) -> void:
		if what == "lamp":
			play("glass", -15.0 + float(trim.call()))
		elif what == "tyre":
			play("puff", -9.0 + float(trim.call())))
	t.bottomed.connect(func(s: float) -> void: play("bottom", lerpf(-22.0, -8.0, s) + float(trim.call())))


func _loop(n: String, f: Callable) -> void:
	var p := AudioStreamPlayer.new()
	p.volume_db = -80.0
	add_child(p)
	_p[n] = p
	_todo[n] = func() -> AudioStreamWAV: return _wav(f.call(), true)


func _mix(n: String, vol: float, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _p[n]
	vol *= level
	p.volume_db = linear_to_db(maxf(vol, 0.0001))
	p.pitch_scale = maxf(pitch, 0.05)
	if vol > 0.002 and not p.playing:
		if p.stream == null:
			p.stream = stream(n)
		p.play()
	elif vol <= 0.002 and p.playing:
		p.stop()


func _process(dt: float) -> void:
	_rattle_t -= dt
	if not _todo.is_empty():
		stream(_todo.keys()[0])
	if truck == null or not is_instance_valid(truck) or not (Game.playing or Game.demo) or get_tree().paused:
		for n: String in _p:
			_mix(n, 0.0)
		return
	var d := truck.dt_train
	var v := truck.speed_kmh()
	var r := d.rpm() / 1500.0
	var on := 1.0 if d.we > 25.0 else 0.0
	var tone: Array = truck.spec.sound
	var single: bool = tone[2] == "engine_bike"
	if single:
		r *= 0.5                 # ein Zylinder, aufgenommen bei 3000/min
	r *= float(tone[0])
	on *= float(tone[1])
	_mix("engine", 0.0 if single else (0.16 + 0.05 * r) * on, r)
	_mix("engine_bike", (0.15 + 0.05 * r) * on if single else 0.0, r)
	# Beim Schalten nimmt der Fahrer das Gas weg. Die Schicht läuft immer mit und wird nur lauter.
	var gas := clampf(d.throttle, 0.0, 1.0) * (0.15 if d.shift_t > 0.0 else 1.0)
	_mix("load", (0.03 + 0.27 * gas) * on * (0.45 if single else 1.0), r)
	if d.gear != _gear:
		_gear = d.gear
		play("clunk", -19.0 + linear_to_db(maxf(level, 0.001)))
	_ground(v, dt)
	_mix("wind", 0.05 + clampf((v - 30.0) / 230.0, 0.0, 0.28), 0.8 + v / 200.0)
	_mix("skid", clampf((truck.avg_slip - 1.0) / 14.0, 0.0, 0.28), 0.7)
	_mix("hiss", clampf((float(truck.damage.part.cooler) - Damage.NOTICE) * 0.16 + truck.heat * 0.10, 0.0, 0.14))
	_mix("horn", 0.30 if truck.horn else 0.0, float(truck.spec.horn))
	var w := truck.winch
	_mix("winch", 0.16 if w.attached and absf(w.in_reel) > 0.1 else 0.0, 1.0 - 0.35 * w.tension / w.max_force())
	_body(v, dt)
	_nature(v, dt)


## Schotter knirscht, Gras und Sand rauschen, Schlamm und Wasser gurgeln.
func _ground(v: float, dt: float) -> void:
	var want := Vector3.ZERO
	for q in truck.wheels:
		if not q.contact:
			continue
		match q.surface:
			WorldGen.Surf.WATER, WorldGen.Surf.MUD:
				want.z += 0.25
			WorldGen.Surf.GRASS, WorldGen.Surf.SAND:
				want.y += 0.25
			_:
				want.x += 0.25
	_surf = _surf.lerp(want, 1.0 - exp(-dt * 6.0))
	var a := clampf(v / 95.0, 0.0, 1.0)
	var pitch := 0.65 + v / 110.0
	_mix("gravel", _surf.x * a * 0.55, pitch)
	_mix("soft", _surf.y * a * 0.60, pitch)
	_mix("wet", _surf.z * clampf(v / 35.0, 0.0, 1.0) * 0.34, 0.75 + v / 120.0)


## Klappern, Platschen
func _body(v: float, dt: float) -> void:
	_tick_t -= dt
	var load_ := truck.trailer != null or truck.extra_mass > 100.0
	if truck.damage.loose.values().has(1):
		load_ = true
	if _tick_t <= 0.0 and truck.jolt > 0.9 and v > 6.0:
		_tick_t = randf_range(0.05, 0.5) * (0.6 if load_ else 1.0) / clampf(truck.jolt * 0.5, 0.5, 2.0)
		play("rattle%d" % (randi() % 3), clampf(-36.0 + truck.jolt * 2.6, -36.0, -22.0) + linear_to_db(maxf(level, 0.001)))
	_splash_t -= dt
	if truck.wade - _wade > 0.10 and v > 7.0 and _splash_t <= 0.0:
		_splash_t = 0.9
		play("splash", clampf(-20.0 + v * 0.3, -20.0, -5.0) + linear_to_db(maxf(level, 0.001)))
		_wade = truck.wade
	_wade = lerpf(_wade, truck.wade, 1.0 - exp(-dt * 3.0))


## Tagsüber Vögel und Zikaden, abends Grillen, nachts manchmal ein Löwe in der Ferne
func _nature(v: float, dt: float) -> void:
	var h := Game.clock
	var calm := clampf(1.0 - v / 70.0, 0.25, 1.0)
	var eve := smoothstep(17.8, 19.0, h) if h > 12.0 else 1.0 - smoothstep(5.2, 6.2, h)
	_mix("night", 0.09 * eve * calm)
	_mix("cicada", 0.045 * smoothstep(9.5, 11.5, h) * (1.0 - smoothstep(16.0, 17.5, h)) * calm)
	var t := truck.global_position
	_bird_t -= dt
	if _bird_t <= 0.0:
		var dawn := 1.0 - clampf(absf(h - 7.0) / 2.5, 0.0, 1.0)
		_bird_t = randf_range(5.0, 15.0) * lerpf(1.0, 0.4, dawn)
		if h > 5.6 and h < 18.2 and v < 55.0:
			var a := randf() * TAU
			play_at("bird%d" % (randi() % 4), t + Vector3(cos(a) * 24.0, 5.0, sin(a) * 24.0), -13.0 + dawn * 3.0, 90.0)
	_lion_t -= dt
	if _lion_t <= 0.0:
		_lion_t = randf_range(70.0, 160.0)
		if eve > 0.9:
			var a := randf() * TAU
			play_at("lion", t + Vector3(cos(a) * 140.0, 2.0, sin(a) * 140.0), -6.0, 300.0)


# --- Synthese -------------------------------------------------------------

func _wav(d: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(d.size() * 2)
	for i in d.size():
		b.encode_s16(i * 2, int(clampf(d[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = b
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = d.size()
	return s


## Vierzylinder-Diesel bei 1500/min: 50 Zündungen je Sekunde, jeder Zylinder klingt etwas anders.
func _engine() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pulse := RATE / 50
	var n := pulse * 32
	var o := PackedFloat32Array()
	o.resize(n)
	var amp: Array[float] = [1.0, 0.86, 0.95, 0.80]
	for k in 32:
		var a := amp[k % 4] * rng.randf_range(0.93, 1.05)
		var lp := 0.0
		for i in pulse * 2:
			var t := float(i) / RATE
			lp += (rng.randf_range(-1, 1) - lp) * 0.21
			var e := exp(-t * 95.0)
			# Tiefton für Kopfhörer, Obertöne für kleine Lautsprecher
			var s := sin(TAU * 62.0 * t) * exp(-t * 60.0) * 0.74 + sin(TAU * 135.0 * t) * e * 0.45
			s += (sin(TAU * 285.0 * t) * 0.24 + sin(TAU * 520.0 * t) * 0.13) * e
			s += lp * exp(-t * 170.0) * 0.52
			o[(k * pulse + i) % n] += s * a * 0.62
	return o


## Einzylinder der Enduro bei 3000/min: 25 trockene Schläge je Sekunde mit hellem Auspuff
func _single() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var pulse := RATE / 25
	var n := pulse * 24
	var o := PackedFloat32Array()
	o.resize(n)
	for k in 24:
		var a := rng.randf_range(0.88, 1.06)
		var lp := 0.0
		for i in int(pulse * 1.6):
			var t := float(i) / RATE
			lp += (rng.randf_range(-1, 1) - lp) * 0.34
			var s := sin(TAU * 88.0 * t) * exp(-t * 52.0) * 0.62 + sin(TAU * 196.0 * t) * exp(-t * 78.0) * 0.40
			s += sin(TAU * 430.0 * t) * exp(-t * 110.0) * 0.22 + lp * exp(-t * 120.0) * 0.50
			# Ansaugen auf halbem Weg zum nächsten Schlag
			var u := t - 0.02
			if u > 0.0:
				s += lp * 0.16 * exp(-u * 90.0)
			o[(k * pulse + i) % n] += s * a * 0.60
	return o


## Unter Last: Nageln und Ansaugen, ohne den Tiefton der Grundschicht. So stört es nicht, wenn
## beide Schichten versetzt laufen.
func _load_layer() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pulse := RATE / 50
	var n := pulse * 32
	var o := PackedFloat32Array()
	o.resize(n)
	var amp: Array[float] = [1.0, 0.82, 0.94, 0.76]
	for k in 32:
		var a := amp[k % 4] * rng.randf_range(0.9, 1.08)
		var lo := 0.0
		var band := 0.0
		for i in int(pulse * 1.5):
			var t := float(i) / RATE
			var x := rng.randf_range(-1, 1)
			lo += 0.34 * band
			band += 0.34 * (x - lo - 0.75 * band)
			o[(k * pulse + i) % n] += (band * (exp(-t * 130.0) * 1.15 + 0.10) + sin(TAU * 880.0 * t) * exp(-t * 210.0) * 0.20) * a * 0.55
	return o


## Zweiklanghupe: zwei Membranen, etwas rau und leicht gegeneinander verstimmt. Eine Sekunde
## enthält ganze Schwingungen, deshalb läuft sie ohne Knacken im Kreis.
## Meckern: ein Ton in schnellen, kurzen Stößen, der am Ende absinkt
static func _bleat() -> Array:
	var o: Array = []
	for i in 8:
		var f := 470.0 - i * 9.0
		var a := 0.34 if i > 0 and i < 6 else 0.22
		o.append([i * 0.085, 0.10, f, f * 0.97, a, 18.0, 0])
		o.append([i * 0.085, 0.10, f * 2.0, f * 1.95, a * 0.7, 20.0, 0])
		o.append([i * 0.085, 0.10, f * 3.0, f * 2.9, a * 0.4, 22.0, 0])
	return o


func _horn() -> PackedFloat32Array:
	if not _horn_raw.is_empty():
		return _horn_raw
	var o := PackedFloat32Array()
	o.resize(RATE)
	for i in RATE:
		var t := float(i) / RATE
		var s := 0.0
		for f: float in [392.0, 494.0]:
			for h in 7:
				s += sin(TAU * f * (h + 1) * t + h * 0.7) * [0.55, 0.62, 0.50, 0.30, 0.22, 0.12, 0.08][h]
		o[i] = tanh(s * 0.9) * (0.60 + 0.05 * sin(TAU * 49.0 * t))
	_horn_raw = o
	return o


## Dieselbe Hupe, kurz angetippt, für den Gegenverkehr
func _toot(pitch: float) -> AudioStreamWAV:
	var src := _horn()
	var o := PackedFloat32Array()
	o.resize(int(0.42 * RATE))
	for i in o.size():
		o[i] = src[int(i * pitch)] * minf(1.0, i / 200.0) * minf(1.0, (o.size() - i) / 900.0)
	return _wav(o, false)


## Einzylindrig rauer Motor des Fluchtwagens: drei Zündungen, ungleich
func _raider() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var pulse := RATE / 60
	var n := pulse * 24
	var o := PackedFloat32Array()
	o.resize(n)
	var amp: Array[float] = [1.0, 0.62, 0.85]
	for k in 24:
		var a := amp[k % 3] * rng.randf_range(0.8, 1.1)
		var lp := 0.0
		for i in pulse * 2:
			var t := float(i) / RATE
			lp += (rng.randf_range(-1, 1) - lp) * 0.38
			var e := exp(-t * 85.0)
			o[(k * pulse + i) % n] += (sin(TAU * 105.0 * t) * 0.6 + sin(TAU * 340.0 * t) * 0.38 + sin(TAU * 710.0 * t) * 0.18 + lp * 0.9) * e * a * 0.55
	return o


## Rollender Schotter: Grundrauschen mit einzelnen Steinchen
func _gravel() -> PackedFloat32Array:
	var o := _noise(1.6, 0.13, 0.75)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for g in 150:
		var at := rng.randi() % o.size()
		var f := rng.randf_range(900.0, 3200.0)
		var a := rng.randf_range(0.04, 0.20)
		for i in 130:
			var t := float(i) / RATE
			o[(at + i) % o.size()] += sin(TAU * f * t) * exp(-t * 620.0) * a
	return o


func _wet() -> PackedFloat32Array:
	var o := _noise(1.8, 0.20, 0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	for i in o.size():
		var t := float(i) / o.size()
		o[i] *= 0.65 + 0.35 * sin(TAU * 7.0 * t) * sin(TAU * 11.0 * t + 1.0)
	for g in 26:
		var at := rng.randi() % o.size()
		var f := rng.randf_range(260.0, 620.0)
		for i in 900:
			var t := float(i) / RATE
			o[(at + i) % o.size()] += sin(TAU * f * (t + t * t * 9.0)) * sin(PI * i / 900.0) * 0.10
	return o


func _fire() -> PackedFloat32Array:
	var o := _noise(2.0, 0.06, 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for g in 34:
		var at := rng.randi() % o.size()
		var a := rng.randf_range(0.1, 0.6)
		for i in 90:
			o[(at + i) % o.size()] += rng.randf_range(-1, 1) * exp(-i * 0.06) * a
	return o


func _cicadas() -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(RATE * 2)
	for i in o.size():
		var t := float(i) / RATE
		var m := 0.5 + 0.5 * sin(TAU * 62.0 * t)
		o[i] = (sin(TAU * 4700.0 * t) * 0.5 + sin(TAU * 5230.0 * t) * 0.35) * m * m * (0.65 + 0.35 * sin(TAU * 0.5 * t)) * 0.6
	return o


func _gallop() -> Array:
	var o: Array = []
	for i in 9:
		var t := (i / 3) * 0.36 + (i % 3) * 0.085
		o.append([t, 0.08, 135.0, 85.0, 0.42 - 0.06 * (i % 3), 40.0, 0])
		o.append([t, 0.05, 480.0 + 60.0 * (i % 2), 330.0, 0.42, 60.0, 1])
	return o


func _flap() -> Array:
	var o: Array = []
	for i in 9:
		o.append([i * 0.085 + 0.01 * (i % 2), 0.075, 1250.0 - i * 40.0, 700.0, 0.75 - i * 0.055, 26.0, 1])
	return o


## Kurze Klänge aus Tönen und Rauschbändern
func _layers(list: Array) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var end := 0.0
	for l: Array in list:
		end = maxf(end, float(l[0]) + float(l[1]))
	var o := PackedFloat32Array()
	o.resize(int(end * RATE) + 60)
	for l: Array in list:
		var st := int(float(l[0]) * RATE)
		var n := int(float(l[1]) * RATE)
		var f0: float = l[2]
		var df := (float(l[3]) - f0) / n
		var amp: float = l[4]
		var dec := exp(-float(l[5]) / RATE)
		var ph := 0.0
		var lo := 0.0
		var band := 0.0
		var tail := maxi(n / 6, 20)
		for i in n:
			var f := f0 + df * i
			var x := 0.0
			if int(l[6]) == 0:
				ph += TAU * f / RATE
				x = sin(ph)
			else:
				var c := TAU * f / RATE
				lo += c * band
				band += c * (rng.randf_range(-1, 1) - lo - 0.55 * band)
				x = band * 0.9
			o[st + i] += x * amp * minf(1.0, i / 24.0) * minf(1.0, float(n - i) / tail)
			amp *= dec
	return _wav(o, false)


func _noise(sec: float, k: float, gain: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := int(sec * RATE)
	var fade := RATE / 5
	var raw := PackedFloat32Array()
	var a := 0.0
	var b := 0.0
	for i in n + fade:
		a += (rng.randf_range(-1, 1) - a) * k
		b += (a - b) * k
		raw.append((a * 0.5 + b) * gain)
	var o := raw.slice(0, n)
	for i in fade:
		var t := float(i) / fade
		o[i] = raw[i] * sqrt(t) + raw[n + i] * sqrt(1.0 - t)
	return o


func _crickets() -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(RATE * 2)
	for c: Array in [[3900.0, 0.0, 0.5], [4350.0, 0.31, 0.4], [3500.0, 0.72, 0.667]]:
		for i in o.size():
			var t := float(i) / RATE
			var ph := fmod(t + float(c[1]), float(c[2]))
			if ph < 0.16:
				o[i] += sin(TAU * float(c[0]) * t) * maxf(sin(ph * TAU * 25.0), 0.0) * sin(PI * ph / 0.16) * 0.3
	return o


func _whir() -> PackedFloat32Array:
	var o := PackedFloat32Array()
	o.resize(RATE)
	for i in RATE:
		var t := float(i) / RATE
		o[i] = (sin(TAU * 220.0 * t) * 0.4 + sin(TAU * 441.0 * t) * 0.25 + sin(TAU * 1130.0 * t) * 0.10) * (0.8 + 0.2 * sin(TAU * 17.0 * t))
	return o


func _shot(parts: Array, sec: float, decay: float) -> AudioStreamWAV:
	var o := PackedFloat32Array()
	for i in int(sec * RATE):
		var t := float(i) / RATE
		var s := 0.0
		for p: Array in parts:
			s += sin(TAU * float(p[0]) * t) * float(p[1])
		o.append(s * exp(-t * decay) * minf(1.0, i / 40.0))
	return _wav(o, false)


func _tune(notes: Array, each: float) -> AudioStreamWAV:
	var o := PackedFloat32Array()
	o.resize(int((notes.size() * each + 0.5) * RATE))
	for k in notes.size():
		var st := int(k * each * RATE)
		for i in range(st, o.size()):
			var t := float(i - st) / RATE
			o[i] += (sin(TAU * float(notes[k]) * t) + 0.3 * sin(TAU * 2.0 * float(notes[k]) * t)) * exp(-t * 7.0) * 0.28 * minf(1.0, t * 200.0)
	return _wav(o, false)
