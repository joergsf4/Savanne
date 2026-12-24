extends "res://tests/test_quests.gd"
## Einladen und Abgeben im Ort, bedient wie am Gamepad: am Hof und aus dem Ortsmenü.
## Mit Fenster und Bildordner als zweitem Wert entstehen Bilder.


func pad(n: JoyButton) -> void:
	for on: bool in [true, false]:
		var b := InputEventJoypadButton.new()
		b.button_index = n
		b.pressed = on
		Input.parse_input_event(b)
		for i in 5:
			await get_tree().process_frame


func pic(n: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[1] + "hof_%s.png" % n)


func run() -> void:
	await boot(24592)
	var qm := Game.quests
	qm._next_radio = 1e9
	var g := main.world.places[0]
	for far: bool in [false, true]:
		for k: String in ["breakdown", "delivery", "passenger", "medicine"]:
			var q := qm.factory.make(k, g, 0)
			if q == null or not qm._in_yard(q.step()):
				continue
			qm.start(q)
			var y: Vector3 = q.step().pos
			var dir := (y - (g.pos as Vector3)).normalized()
			var p := y + (dir * 27.0 if far else dir.rotated(Vector3.UP, 1.0) * 14.0)
			await put(main.free_place(main.world.ground(p.x, p.z), 0.0))
			await tick(60)
			var d := WorldGen.flat_dist(main.truck.global_position, y)
			if k == "breakdown":
				await pic("fern" if far else "nah")
			var hint := main.hud.place_prompt if far else qm.prompt
			var want: String = q.step().prompt
			await pad(JOY_BUTTON_A)
			if far:
				if k == "breakdown":
					await pic("menue")
				await pad(JOY_BUTTON_A)
			await tick(10)
			if k == "breakdown":
				await pic("danach" + ("2" if far else ""))
			await _settle(q)         # Fahrgäste brauchen einen Moment
			runner.check(want in hint and q.idx == 1 and not q.cargo.is_empty() and main._overlay == null, "%s aus %.0f m %s: \"%s\", Schritt %d" % [k, d, "über das Ortsmenü" if far else "direkt", hint, q.idx])
			qm.abandon()
			for n in get_tree().get_nodes_in_group("leftover"):
				n.queue_free()
			await tick(3)
	var a := OS.get_cmdline_user_args()
	if a.size() > 2:
		# Kopie eines echten Spielstands laden und den Hof ansehen
		var d := Game.read_save(a[2])
		await put(d.pos, d.yaw)
		qm.restore(d.quest)
		await tick(60)
		var v := Camera3D.new()
		main.root.add_child(v)
		var y := qm.target_pos()
		v.look_at_from_position(y + Vector3(9, 4, 9), y + Vector3(0, 1.6, 0))
		v.make_current()
		await pic("spielstand")
		await pad(JOY_BUTTON_A)
		runner.check(qm.active.idx == 1, "Spielstand: %s" % qm.active.cargo)
		qm.abandon()
		main.cam.make_current()
	# Abgeben über das Menü schließt den Auftrag ab
	var q := qm.factory.make("delivery", g, 0)
	qm.start(q)
	qm._advance()
	var b := main.world.nearest_place(q.step().pos)
	runner.check(qm.task_at(g) == "" and qm.task_at(b) != "", "Abgeben nur am Zielort angeboten")
	runner.check(qm.do_task() and qm.active == null, "Abgeben über das Ortsmenü schließt ab")
	Game.playing = false
