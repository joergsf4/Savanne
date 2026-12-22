class_name CarRadio
extends Node
## Autoradio mit Livesendern aus dem Internet. Bleibt aus, bis es jemand einschaltet.
## Sender stehen in radio.txt.

enum { OFF, TUNING, WAITING, PLAYING, LOST }

const LIST := "res://radio.txt"
const TUNE_S := 0.8
const PREBUFFER := 1.8        ## Sekunden Vorrat, bevor der Ton beginnt
const HOLD_S := 0.55          ## so lange halten schaltet aus

var stations: Array[Dictionary] = []
var idx := 0
var state := OFF
var shown := 0.0              ## Restzeit der Einblendung im HUD
var dial := 88.0              ## angezeigte Frequenz, läuft beim Suchen durch
var signal_q := 1.0           ## Empfang 0 bis 1
var underruns := 0
var _truck: Truck
var _cam: ChaseCamera
var _st: RadioStream
var _old: Array[RadioStream] = []
var _play := AudioStreamPlayer.new()
var _hiss := AudioStreamPlayer.new()
var _pb: AudioStreamGeneratorPlayback
var _low: AudioEffectLowPassFilter
var _bus := 0
var _t := 0.0
var _retry := 3.0
var _press := -1.0
var _title := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		WebRadioStream.prepare()
	stations = read_list(FileAccess.get_file_as_string(LIST))
	for i in stations.size():
		if stations[i].name == Game.settings.get("radio_station", ""):
			idx = i
	if not stations.is_empty():
		dial = stations[idx].mhz
	_bus = AudioServer.get_bus_index("Radio")
	if _bus < 0:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, "Radio")
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 170.0
		AudioServer.add_bus_effect(_bus, hp)
		AudioServer.add_bus_effect(_bus, AudioEffectLowPassFilter.new())
		# Gleicht leise und laute Sender an und verhindert Übersteuern
		var lim := AudioEffectHardLimiter.new()
		lim.pre_gain_db = 6.0
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(_bus, lim)
	_low = AudioServer.get_bus_effect(_bus, 1) as AudioEffectLowPassFilter
	_play.bus = "Radio"
	_hiss.bus = "Radio"
	_hiss.stream = _noise()
	_hiss.volume_db = -80.0
	add_child(_play)
	add_child(_hiss)


static func read_list(text: String) -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	for l in text.split("\n"):
		var p := l.strip_edges().split("|")
		if l.strip_edges().begins_with("#") or p.size() < 3:
			continue
		var u := p[2].strip_edges()
		if u.begins_with("http://") or u.begins_with("https://"):
			o.append({"name": p[0].strip_edges(), "mhz": clampf(p[1].strip_edges().to_float(), 87.5, 108.0), "url": u})
	return o


func bind(t: Truck, c: ChaseCamera) -> void:
	_truck = t
	_cam = c


func station() -> String:
	return stations[idx].name if not stations.is_empty() else ""


## Zweite Zeile der Anzeige
func info() -> String:
	match state:
		TUNING, WAITING:
			return "Suche Sender ..."
		LOST:
			return "Kein Empfang: " + (_st.error if _st != null and _st.error != "" else "keine Verbindung")
	return _title if _title != "" else "Live"


func turn_on() -> void:
	if stations.is_empty():
		Game.toast("In radio.txt steht kein Sender")
		return
	_tune()


func turn_off() -> void:
	_drop()
	state = OFF
	shown = 2.5
	_hiss.stop()
	_play.stop()
	_pb = null


func next() -> void:
	idx = (idx + 1) % stations.size()
	Game.settings["radio_station"] = station()
	if not Game.test_save:
		Game.save_settings()
	_tune()


func _tune() -> void:
	_drop()
	_play.stop()
	_pb = null
	_title = ""
	_retry = 3.0
	_t = 0.0
	state = TUNING
	shown = 7.0
	Game.sfx("click")


func _drop() -> void:
	if _st != null:
		_st.stop()
		_old.append(_st)
		_st = null


func _connect() -> void:
	_drop()
	_st = WebRadioStream.new() if OS.has_feature("web") else RadioStream.new()
	_st.start(stations[idx].url)
	_t = 0.0
	state = WAITING


func _process(dt: float) -> void:
	# Alte Verbindungen beenden sich selbst, hier wird nur aufgeräumt
	for i in range(_old.size() - 1, -1, -1):
		if not _old[i].busy():
			_old[i].join()
			_old.remove_at(i)
	if _truck == null or not is_instance_valid(_truck) or not Game.playing:
		if state != OFF:
			turn_off()
		return
	if not get_tree().paused:
		_buttons(dt)
	shown = maxf(shown - dt, 0.0)
	_t += dt
	match state:
		TUNING:
			dial = lerpf(dial, stations[idx].mhz, 1.0 - exp(-dt * 6.0))
			if _t > TUNE_S:
				dial = stations[idx].mhz
				_connect()
		WAITING:
			var web := _st as WebRadioStream
			if web.on_air() if web != null else _st.seconds() > PREBUFFER:
				_begin()
			elif not _st.busy():
				state = LOST
				_t = 0.0
				shown = 5.0
		PLAYING:
			_feed()
		LOST:
			if _t > _retry:
				_retry = minf(_retry * 2.0, 40.0)
				_connect()
	_sound(dt)
	_truck.model.set_radio(state != OFF, "%5.1f" % dial, station() if state != TUNING else "", info(), signal_q)


## Kurz: ein oder nächster Sender. Halten: aus.
func _buttons(dt: float) -> void:
	if Input.is_action_just_pressed("radio"):
		_press = 0.0
	if _press < 0.0:
		return
	if Input.is_action_pressed("radio"):
		_press += dt
		if _press > HOLD_S:
			_press = -1.0
			if state != OFF:
				turn_off()
	else:
		_press = -1.0
		if state == OFF:
			turn_on()
		else:
			next()


func _begin() -> void:
	if _st is WebRadioStream:
		state = PLAYING
		_retry = 3.0
		shown = maxf(shown, 5.0)
		return
	var g := AudioStreamGenerator.new()
	g.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	g.mix_rate = _st.rate
	g.buffer_length = 0.5
	_play.stream = g
	_play.play()
	_pb = _play.get_stream_playback() as AudioStreamGeneratorPlayback
	state = PLAYING
	_retry = 3.0
	shown = maxf(shown, 5.0)
	_feed()


func _feed() -> void:
	var web := _st as WebRadioStream
	if web != null:
		if not web.on_air():
			underruns += 1
			_t = 0.0
			state = WAITING if web.busy() else LOST
		return
	var n := _pb.get_frames_available()
	if n > 0:
		var d := _st.take(n)
		if not d.is_empty():
			_pb.push_buffer(d)
	var t := _st.title()
	if t != _title:
		_title = t
		shown = maxf(shown, 6.0)
	if _st.seconds() <= 0.0 and n > _st.rate * 0.4:
		# Vorrat leer: neu sammeln oder neu verbinden
		underruns += 1
		_play.stop()
		_pb = null
		_t = 0.0
		state = WAITING if _st.busy() else LOST


## Lautsprecherklang je nach Kamera, Rauschen je nach Abstand zum nächsten Ort
func _sound(dt: float) -> void:
	if state == OFF:
		return
	var p := _truck.global_position
	var far := WorldGen.flat_dist(Game.world.nearest_place(p).pos, p)
	signal_q = lerpf(signal_q, 1.0 - smoothstep(450.0, 1300.0, far) * 0.75, 1.0 - exp(-dt * 0.8))
	var inside: bool = _cam != null and is_instance_valid(_cam) and _cam.mode == 2
	var k := 1.0 - exp(-dt * 7.0)
	_low.cutoff_hz = lerpf(_low.cutoff_hz, 8000.0 if inside else 4200.0, k)
	var db := -3.0 if inside else -5.5
	db += linear_to_db(maxf(float(Game.settings.get("radio_volume", 0.8)), 0.0001))
	if Game.quests != null and Game.quests.radio != null:
		db -= 14.0      # der Funk geht vor
	if get_tree().paused:
		db -= 5.0
	AudioServer.set_bus_volume_db(_bus, lerpf(maxf(AudioServer.get_bus_volume_db(_bus), -60.0), maxf(db, -60.0), k))
	var wob := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0013) * sin(Time.get_ticks_msec() * 0.00047)
	var hiss := 0.07
	if state == PLAYING:
		hiss = (1.0 - signal_q) * (0.03 + 0.05 * wob)
	elif state == WAITING:
		hiss = 0.035
	_play.volume_db = linear_to_db(1.0 - (1.0 - signal_q) * 0.45 * wob)
	if _st is WebRadioStream:
		# Der Ton läuft am Mischer von Godot vorbei, also dessen Pegel mitnehmen
		# und den Regler doppelt zählen, damit jede Stufe deutlich zu hören ist.
		var knob := linear_to_db(maxf(float(Game.settings.get("radio_volume", 0.8)), 0.0001))
		(_st as WebRadioStream).sound(db_to_linear(AudioServer.get_bus_volume_db(_bus) + knob + _play.volume_db + AudioServer.get_bus_volume_db(0)), _low.cutoff_hz)
	_hiss.volume_db = lerpf(_hiss.volume_db, linear_to_db(maxf(hiss, 0.0001)), k)
	_hiss.pitch_scale = 1.0 + (absf(dial - float(stations[idx].mhz)) * 0.05 if state == TUNING else 0.0)
	if not _hiss.playing:
		_hiss.play()


func _noise() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := AudioKit.RATE * 3
	var b := PackedByteArray()
	b.resize(n * 2)
	var crack := 0.0
	# Im Browser wirken die Filter des Mischers nicht, dort ist das Rauschen gleich gedämpft
	var soft := 0.4 if OS.has_feature("web") else 1.0
	var v := 0.0
	for i in n:
		if rng.randf() < 0.0006:
			crack = rng.randf_range(-1.0, 1.0)
		crack *= 0.90
		v = lerpf(v, clampf(rng.randf_range(-0.45, 0.45) + crack * 0.8, -1.0, 1.0), soft)
		b.encode_s16(i * 2, int(v * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = AudioKit.RATE
	s.data = b
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = n
	return s


func _exit_tree() -> void:
	_drop()
	for s in _old:
		s.join()
	_old.clear()
