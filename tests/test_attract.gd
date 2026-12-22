extends Node
## Vorführung im Titel. Prüfung: -- attract   Bilder (nicht headless): -- attract <Ordner> [Szene,Szene] [Startzahl]

var runner: Node
var main: Main


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)


func run() -> void:
	var a := OS.get_cmdline_user_args()
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	if a.size() > 1:
		await pictures(a)
		return
	await frames(3)
	runner.check(main._attract == null, "Ruhe allein startet im Test nichts")
	# Abbruch mitten im Weltaufbau
	main._menu.watch.emit()
	await frames(8)
	runner.check(main._attract != null and not main._attract.live and main._watching, "Weltaufbau läuft")
	main._stop_attract()
	await press(KEY_ENTER)
	runner.check(main._overlay is TitleArt and not main._watching and main._menu.visible, "Taste während des Aufbaus: Menü ist da")
	# Von selbst nach Ruhe
	main.attract_on = true
	main._idle = Main.ATTRACT_LOAD - 0.1
	while main._attract == null or not main._attract.live:
		main._idle = minf(main._idle, Main.ATTRACT_LOAD + 0.1)      # die Testzeit läuft schneller als der Aufbau
		await get_tree().process_frame
	var at := main._attract
	runner.check(true, "Vorführung entsteht von selbst")
	runner.check(main._menu.visible and not main._watching, "Menü bleibt zuerst stehen")
	main._idle = Main.ATTRACT_HIDE
	await frames(90)
	runner.check(main._watching and not main._menu.visible, "Menü blendet nach Ruhe aus")
	runner.check(not Game.save_game() and not Game.playing, "Vorführung speichert nicht")
	var before := at.played.size()
	await press(KEY_ENTER)
	runner.check(main._menu.visible and not main._watching and main._overlay is TitleArt, "erste Taste holt nur das Menü zurück")
	main._watch(true)
	# Alle Szenen einmal durchspielen
	var far := 0.0
	var low := INF
	var log_ := ""
	var top := 0.0
	var tilt := 1.0
	var v0 := 0
	while at.played.size() < Attract.SCENES.size() + 1:
		await get_tree().process_frame
		if v0 != at.played.size():
			if v0 > 0:
				print("   %s: bis %.0f km/h, Neigung %.2f, Dauer %.1f s" % [log_, top, tilt, far])
				runner.check(top > 8.0 and tilt > 0.75, "Szene %s fährt sauber" % log_)
				runner.check(far > 7.0, "Szene %s läuft lang genug" % log_)
			v0 = at.played.size()
			log_ = at.scene
			top = 0.0
			tilt = 1.0
		far = at.scene_t
		top = maxf(top, at.truck.speed_kmh())
		tilt = minf(tilt, at.truck.global_basis.y.y)
		var c := at.cam.global_position
		low = minf(low, c.y - at.world.height_at(c.x, c.z))
	runner.check(low > 0.4, "Kamera bleibt über dem Boden (%.2f m)" % low)
	var seen := {}
	for s in at.played:
		seen[s] = true
	runner.check(seen.size() == Attract.SCENES.size(), "alle %d Szenen gezeigt: %s" % [Attract.SCENES.size(), ", ".join(PackedStringArray(at.played))])
	runner.check(before >= 1, "Szenenfolge läuft weiter")
	# Spielstart aus der Vorführung
	main._watch(false)
	main._menu.start_new.emit(5)
	await main.world_ready
	runner.check(Game.playing and not Game.demo and main._attract == null, "Spiel startet aus der Vorführung")
	runner.check(Game.seed_value == 5 and absf(Game.clock - 7.2) < 0.1 and Game.day == 1, "Uhr und Karte unverändert (%.2f Uhr, Tag %d)" % [Game.clock, Game.day])
	runner.check(not main.truck.autopilot and main.truck.controls_enabled and main.cam.is_current(), "Wagen und Kamera gehören dem Spieler")
	runner.check(main.audio.level == 1.0, "Lautstärke wie immer")
	runner.check(Game.save_game(), "Speichern geht wieder")
	main.leave()
	await frames(3)
	runner.check(main._overlay is TitleArt, "zurück im Titel")


func pictures(a: PackedStringArray) -> void:
	var out := a[1]
	DirAccess.make_dir_recursive_absolute(out)
	main._menu.watch.emit()
	await frames(2)
	var at := main._attract
	if a.size() > 2 and a[2] != "":
		var l := []
		for s: Array in Attract.SCENES:
			if str(s[0]).substr(1) in a[2].split(","):
				l.append(s)
		at.order = l
	var t0 := Time.get_ticks_msec()
	var worst := 0.0
	var last := Time.get_ticks_usec()
	while not at.live:
		await get_tree().process_frame
		var n := Time.get_ticks_usec()
		worst = maxf(worst, (n - last) / 1000.0)
		last = n
	print("   Welt nach %d ms, längstes Bild %.0f ms" % [Time.get_ticks_msec() - t0, worst])
	var got := 0
	while got < at.order.size():
		var n := at.scene
		for k in 4:
			if got == 0 and k == 1:
				main._watch(false)
				await get_tree().create_timer(1.2).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/90_menue_0.png" % out)
				main._watch(true)
			while at.scene == n and at.scene_t < Attract.WARM + at._len * [0.12, 0.38, 0.64, 0.9][k]:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%02d_%s_%d.png" % [out, got, n, k])
		print("   ", n, " ", Engine.get_frames_per_second(), " Bilder/s")
		got += 1
		var c := at.played.size()
		while at.played.size() == c and got < at.order.size():
			await get_tree().process_frame
