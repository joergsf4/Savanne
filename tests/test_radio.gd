extends "res://tests/test_pad.gd"
## Autoradio gegen einen kleinen Sender auf dem eigenen Rechner, bedient per Gamepad.
## "-- radio live [Bildordner]" hört stattdessen kurz in alle Sender aus radio.txt hinein.

var _srv := TCPServer.new()
var _con: Array[Dictionary] = []
var _data: PackedByteArray
var _hits: Array[String] = []
var _mute := false


func _process(_dt: float) -> void:
	while _srv.is_connection_available():
		_con.append({"c": _srv.take_connection(), "req": "", "on": false, "i": 0, "n": 0, "t0": 0})
	for q in _con:
		var c: StreamPeerTCP = q.c
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			continue
		if not q.on:
			if c.get_available_bytes() > 0:
				q.req += c.get_utf8_string(c.get_available_bytes())
			if not "\r\n\r\n" in q.req:
				continue
			var path: String = (q.req as String).get_slice(" ", 1)
			_hits.append(path)
			if path == "/weiter":
				c.put_data("HTTP/1.1 302 Found\r\nLocation: /b\r\nContent-Length: 0\r\n\r\n".to_utf8_buffer())
			elif path == "/weg":
				c.put_data("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n".to_utf8_buffer())
			else:
				c.put_data("HTTP/1.0 200 OK\r\nContent-Type: audio/mpeg\r\nicy-metaint: 4000\r\n\r\n".to_utf8_buffer())
				q.on = true
				q.t0 = Time.get_ticks_msec()
		elif not _mute:
			# Echtzeit mit vier Sekunden Vorsprung, alle 4000 Byte eine Titelangabe
			var due := int((Time.get_ticks_msec() - int(q.t0) + 4000) * 5.0)
			while int(q.n) < due:
				var b := PackedByteArray()
				for i in 4000:
					b.append(_data[(int(q.i) + i) % _data.size()])
				q.i = (int(q.i) + 4000) % _data.size()
				q.n = int(q.n) + 4000
				var m := "StreamTitle='Probe - Lied';".to_utf8_buffer()
				m.resize(32)
				b.append(2)
				b.append_array(m)
				c.put_data(b)


func hold(sec: float) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_LEFT_STICK
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(sec).timeout
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await wait(4)


func until(r: CarRadio, st: int, sec: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while r.state != st and Time.get_ticks_msec() - t0 < sec * 1000.0:
		await get_tree().process_frame
	return r.state == st


func run() -> void:
	main = Main.new()
	main.skip_title = true
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	Game.new_game(3)
	main.begin({})
	await main.world_ready
	await wait(20)
	var r := main.radio
	var a := OS.get_cmdline_user_args()
	runner.check(r.stations.size() >= 6, "radio.txt: %d Sender" % r.stations.size())
	if a.size() > 2 and a[1] == "dauer":
		r.idx = a[2].to_int()
		r.turn_on()
		await until(r, CarRadio.PLAYING, 9.0)
		var low := INF
		for i in 45:
			await get_tree().create_timer(1.0).timeout
			low = minf(low, r._st.seconds() if r._st != null else 0.0)
		runner.check(r.state == CarRadio.PLAYING and r.underruns == 0, "%s 45 s: %d Aussetzer, kleinster Vorrat %.1f s" % [r.station(), r.underruns, low])
		r.turn_off()
		await wait(20)
		return
	if a.size() > 1 and a[1] == "pegel":
		# Spitzen je Kamera: Radio gegen alles andere bei Vollgas im Stand
		for i in r.stations.size():
			r.idx = i
			r.turn_on()
			await until(r, CarRadio.PLAYING, 9.0)
			for m: int in [2, 0]:
				main.cam.mode = m
				await get_tree().create_timer(1.0).timeout
				var s := 0.0
				var top := -99.0
				for k in 120:
					await get_tree().process_frame
					var v := AudioServer.get_bus_peak_volume_left_db(r._bus, 0)
					s += db_to_linear(v)
					top = maxf(top, AudioServer.get_bus_peak_volume_left_db(0, 0))
				print("   %s %s: Radio im Mittel %.1f dB, Gesamtspitze %.1f dB" % [r.station(), "innen" if m == 2 else "außen", linear_to_db(s / 120.0), top])
		r.turn_off()
		var e := 0.0
		await wait(60)
		for k in 120:
			await get_tree().process_frame
			e += db_to_linear(AudioServer.get_bus_peak_volume_left_db(0, 0))
		print("   Motor im Leerlauf: %.1f dB" % linear_to_db(e / 120.0))
		return
	if a.size() > 1:
		await _live(r, a[2] if a.size() > 2 else "")
		return
	var bad := CarRadio.read_list("# x | 1 | http://a\nNur Name\nA | abc | ftp://x\nB | 300 | https://b/c")
	runner.check(bad.size() == 1 and bad[0].mhz == 108.0, "fehlerhafte Zeilen werden übersprungen")
	_data = FileAccess.get_file_as_bytes("res://tests/radio_ton.bin")
	_srv.listen(0, "127.0.0.1")
	var h := "http://127.0.0.1:%d" % _srv.get_local_port()
	r.stations = [{"name": "Eins", "mhz": 90.0, "url": h + "/a"}, {"name": "Zwei", "mhz": 99.0, "url": h + "/weiter"}, {"name": "Drei", "mhz": 104.0, "url": h + "/weg"}]
	r.idx = 0
	await wait(60)
	runner.check(r.state == CarRadio.OFF and _hits.is_empty(), "ohne Einschalten keine Verbindung")
	await btn(JOY_BUTTON_LEFT_STICK)
	runner.check(await until(r, CarRadio.PLAYING, 6.0), "L3 schaltet ein, Eins spielt")
	await get_tree().create_timer(6.0).timeout
	runner.check(r.state == CarRadio.PLAYING and r.underruns == 0 and r._title == "Probe - Lied", "läuft ohne Aussetzer (%d), Titel \"%s\", Vorrat %.1f s" % [r.underruns, r._title, r._st.seconds()])
	var d := r._st.take(4000)
	var peak := 0.0
	for v in d:
		peak = maxf(peak, absf(v.x))
	runner.check(r._st.rate == 22050 and peak > 0.2 and peak < 0.9, "Ton kommt an (%d Hz, Spitze %.2f)" % [r._st.rate, peak])
	var v0 := AudioServer.get_bus_volume_db(r._bus)
	Game.quests.radio = Quest.new()
	Game.quests.radio_t = 50.0
	await wait(40)
	runner.check(AudioServer.get_bus_volume_db(r._bus) < v0 - 8.0, "beim Funkspruch leiser: %.0f statt %.0f dB" % [AudioServer.get_bus_volume_db(r._bus), v0])
	Game.quests.radio = null
	await btn(JOY_BUTTON_START)
	await btn(JOY_BUTTON_LEFT_STICK)
	runner.check(r.state == CarRadio.PLAYING and r.idx == 0, "in der Pause schaltet L3 nicht um")
	await btn(JOY_BUTTON_START)
	await btn(JOY_BUTTON_LEFT_STICK)
	runner.check(await until(r, CarRadio.PLAYING, 6.0) and r.idx == 1 and "/b" in _hits, "nächster Sender, Umleitung wird befolgt")
	_mute = true
	for q in _con:
		(q.c as StreamPeerTCP).disconnect_from_host()
	runner.check(await until(r, CarRadio.LOST, 12.0), "Abbruch erkannt: %s" % r.info())
	_mute = false
	runner.check(await until(r, CarRadio.PLAYING, 12.0), "verbindet sich selbst neu")
	await btn(JOY_BUTTON_LEFT_STICK)
	runner.check(await until(r, CarRadio.LOST, 6.0) and "404" in r.info(), "toter Sender rauscht nur: %s" % r.info())
	await hold(0.8)
	runner.check(r.state == CarRadio.OFF and not r._play.playing and not r._hiss.playing, "L3 halten schaltet aus")
	var n := _hits.size()
	await wait(200)
	runner.check(_hits.size() == n and r._old.is_empty(), "danach keine Verbindung mehr, Threads beendet")
	r.idx = 0
	r.turn_on()
	await until(r, CarRadio.PLAYING, 6.0)
	main.leave()
	await wait(5)
	runner.check(r.state == CarRadio.OFF, "Hauptmenü schaltet das Radio aus")
	main.queue_free()
	await wait(5)


func _live(r: CarRadio, dir: String) -> void:
	main.cam.mode = 2
	for i in r.stations.size():
		r.idx = i
		var t0 := Time.get_ticks_msec()
		r.turn_on()
		var ok := await until(r, CarRadio.PLAYING, 9.0)
		var need := (Time.get_ticks_msec() - t0) / 1000.0
		var u := r.underruns
		await get_tree().create_timer(3.0).timeout
		print("   %s: %s nach %.1f s, %d Hz, Aussetzer %d, Vorrat %.1f s, %s" % [r.station(), "spielt" if ok else "FEHLT", need, r._st.rate if r._st else 0, r.underruns - u, r._st.seconds() if r._st else 0.0, r.info()])
		if dir != "" and i == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir + "radio_cockpit.png")
	r.turn_off()
	await wait(30)
