class_name AudioKit
extends Node
## Sämtliche Geräusche werden beim Start berechnet, es gibt keine Audiodateien.

const RATE := 22050

var truck: Truck
var _p: Dictionary = {}
var _one: Dictionary = {}
var _rattle_t := 0.0
var level := 1.0             ## leiser in der Vorführung


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_loop("engine", _engine(0.35))
	_loop("load", _engine(1.0))
	_loop("ground", _noise(1.6, 0.10, 0.9))
	_loop("wind", _noise(2.5, 0.015, 3.0))
	_loop("skid", _noise(1.0, 0.45, 0.35))
	_loop("night", _crickets())
	_loop("winch", _whir())
	_one["clank"] = _shot([[900.0, 0.5], [1370.0, 0.4], [2210.0, 0.25]], 0.35, 14.0)
	_one["accept"] = _tune([523.0, 659.0], 0.10)
	_one["step"] = _tune([587.0, 784.0], 0.08)
	_one["success"] = _tune([523.0, 659.0, 784.0, 1046.0], 0.12)
	_one["radio"] = _tune([1200.0, 900.0, 1200.0, 900.0], 0.07)
	_one["click"] = _shot([[700.0, 0.35]], 0.06, 60.0)
	_one["thud"] = _shot([[70.0, 0.65], [113.0, 0.3]], 0.25, 18.0)
	Game.sound.connect(play)


func play(n: String, vol := -8.0) -> void:
	if not _one.has(n):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _one[n]
	p.volume_db = vol
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func bind(t: Truck) -> void:
	truck = t
	t.bumped.connect(func(s: float) -> void:
		if _rattle_t <= 0.0:
			_rattle_t = 0.25
			play("thud", lerpf(-18.0, -4.0, s) + linear_to_db(maxf(level, 0.001))))


func _loop(n: String, d: PackedFloat32Array) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _wav(d, true)
	p.volume_db = -80.0
	add_child(p)
	_p[n] = p


func _mix(n: String, vol: float, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = _p[n]
	vol *= level
	p.volume_db = linear_to_db(maxf(vol, 0.0001))
	p.pitch_scale = maxf(pitch, 0.05)
	if vol > 0.002 and not p.playing:
		p.play()
	elif vol <= 0.002 and p.playing:
		p.stop()


func _process(dt: float) -> void:
	_rattle_t -= dt
	if truck == null or not is_instance_valid(truck) or not (Game.playing or Game.demo) or get_tree().paused:
		for n: String in _p:
			_mix(n, 0.0)
		return
	var d := truck.dt_train
	var v := truck.speed_kmh()
	var r := d.rpm() / 1500.0
	var on := 1.0 if d.we > 25.0 else 0.0
	_mix("engine", (0.16 + 0.05 * r) * on, r)
	_mix("load", 0.26 * clampf(d.throttle, 0.0, 1.0) * on, r)
	_mix("ground", clampf(v / 90.0, 0.0, 0.5) * (0.6 if truck.wet > 0.0 else 1.0), 0.6 + v / 90.0)
	_mix("wind", 0.05 + clampf((v - 30.0) / 260.0, 0.0, 0.25), 0.8 + v / 200.0)
	_mix("skid", clampf((truck.avg_slip - 1.0) / 14.0, 0.0, 0.28), 0.7)
	_mix("night", 0.09 if DayCycle.is_dark() else 0.0)
	var w := truck.winch
	_mix("winch", 0.16 if w.attached and absf(w.in_reel) > 0.1 else 0.0, 1.0 - 0.35 * w.tension / w.max_force())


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
func _engine(bright: float) -> PackedFloat32Array:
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
			lp += (rng.randf_range(-1, 1) - lp) * (0.12 + 0.25 * bright)
			var s := sin(TAU * 62.0 * t) * exp(-t * 60.0) * 0.8 + sin(TAU * 135.0 * t) * exp(-t * 95.0) * 0.45
			s += lp * exp(-t * 170.0) * (0.35 + 0.5 * bright)
			o[(k * pulse + i) % n] += s * a * 0.62
	return o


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
		o[i] = raw[i] * t + raw[n + i] * (1.0 - t)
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
