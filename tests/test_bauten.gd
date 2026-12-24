extends "res://tests/test_shot.gd"
## Bilder von Gebäuden und Wegmarken aus Fahrerhöhe.
## -- bauten <Ordner> <Seed> [village,garage,fuel,clinic,ranger,marken,steine,teile,lager,nacht]


## Verdeckte Fenster zeichnet macOS nur selten neu, deshalb wenige Bilder abwarten
func grab(n: String) -> void:
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("   Bild ", n)


func _look(st: Settlement, p: Vector3, d: float, h: float, turn := 0.0) -> void:
	var o := ((st.info.pos as Vector3) - p)
	o.y = 0.0
	o = o.normalized().rotated(Vector3.UP, turn)
	var e := p + o * d
	e.y = main.world.height_at(e.x, e.z) + h
	free_cam(e, p + Vector3(0, minf(h, 1.6), 0))


func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1]
	if a.size() > 3:
		only = a[3].split(",")
	DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.new_game(a[2].to_int())
	main.begin({})
	await main.world_ready
	add_child(view)
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.hud.visible = false
	Game.clock = 9.5
	if "nacht" in only:
		Game.clock = 20.2
	if "abend" in only:
		Game.clock = 17.9
	var w := main.world
	var done := {}
	for st in main._settlements:
		var kd: String = st.info.kind
		if done.has(kd) or not want(kd):
			continue
		done[kd] = true
		await at(w.ground(st.info.pos.x + 5.0, st.info.pos.z + 5.0), 0.6)
		for i in 4:
			await get_tree().process_frame
		if kd == "village":
			for i in mini(st._huts.size(), 4):
				_look(st, st._huts[i].p, 7.5, 2.2, 0.5)
				await grab("huette%d" % i)
			_look(st, st._huts[1].p, 6.5, 1.8, 2.6)
			await grab("huette_hinten")
			_look(st, st.well, 4.6, 1.9)
			await grab("brunnen")
			_look(st, st.board_pos, 5.0, 2.2, 0.3)
			await grab("brett")
			free_cam(w.ground(st.info.pos.x, st.info.pos.z) + Vector3(0, 3.0, 0), st._huts[0].p + Vector3(0, 1, 0))
			await grab("fahrer")
			free_cam(st.info.pos + Vector3(34, 20, 40), st.info.pos)
			await grab("ueber")
		else:
			_look(st, st._home.origin, 13.0, 3.0, 0.45)
			await grab(kd)
			_look(st, st._home.origin, 8.0, 2.0, -0.35)
			await grab(kd + "_nah")
			_look(st, st._home.origin, 14.0, 4.0, 2.4)
			await grab(kd + "_hinten")
			free_cam(st.info.pos + Vector3(24, 13, 28), st.info.pos)
			await grab(kd + "_ueber")
	if want("marken"):
		var seen := {}
		for n in main.root.get_children():
			if n is Landmarks:
				var c := {}
				for s in (n as Landmarks).spots:
					c[s.kind] = int(c.get(s.kind, 0)) + 1
				print("   Wegmarken: ", c)
				for s in (n as Landmarks).spots:
					if seen.has(s.kind):
						continue
					seen[s.kind] = true
					var p: Vector3 = s.p
					var gap := 5.0
					var e := p
					for i in 24:
						e = p + Vector3(cos(i * 0.26), 0, sin(i * 0.26)) * gap
						if w.road_dist(e.x, e.z) < w.road_dist(p.x, p.z) - 3.5:
							break
					await at(w.ground(e.x + (e.x - p.x) * 1.5, e.z + (e.z - p.z) * 1.5))
					e.y = w.height_at(e.x, e.z) + 2.2
					free_cam(e, p + Vector3(0, 0.9 if s.kind != "signpost" else 2.0, 0))
					await grab("m_" + str(s.kind))
	if want("teile") or want("steine"):
		var p0 := w.ground(w.places[0].pos.x + 60.0, w.places[0].pos.z)
		var stage := Node3D.new()
		main.root.add_child(stage)
		var row := func(list: Array, gap: float, n: String) -> void:
			for c in stage.get_children():
				c.queue_free()
			var x := -gap * (list.size() - 1) * 0.5
			for m: Node3D in list:
				stage.add_child(m)
				m.position = Vector3(x, 0, 0)
				x += gap
			stage.global_position = p0 + Vector3(0, 40, 0)
			free_cam(stage.global_position + Vector3(0, 2.4, -gap * list.size() * 0.62 - 2.0), stage.global_position + Vector3(0, 0.6, 0))
			await grab(n)
		if want("steine"):
			var l: Array = []
			for n: String in ["rock", "rock1", "rock2", "rock3", "termite", "termite1", "termite2", "termite3"]:
				var m := MeshInstance3D.new()
				m.mesh = Models.plant(n)
				m.material_override = Game.terrain._leaf
				l.append(m)
			await row.call(l, 2.6, "s_formen")
		else:
			var l: Array = []
			for n: String in ["water", "seed", "medbox", "tire", "canister", ""]:
				l.append(Models.cargo(n))
			await row.call(l, 1.3, "t_fracht")
			var car := Models.small_car(Color(0.75, 0.62, 0.30))
			car.rotation.y = 0.6
			var pc := PoacherCar.model()
			pc.rotation.y = 0.6
			var bo := Models.boulder()
			await row.call([car, pc, bo, Crate.new()], 3.4, "t_autos")
			await row.call([Models.log_trunk()], 7.0, "t_stamm")
			var wp := WindPump.new()
			wp.build(4)
			await row.call([wp], 9.0, "t_windrad")
		stage.queue_free()
	if want("lager"):
		var lp: Vector3 = w.random_spot(RandomNumberGenerator.new(), w.places[0].pos, 150.0, 400.0, 0.08).pos
		var camp := Camp.new()
		main.root.add_child(camp)
		camp.setup(w, 5)
		camp.place(lp)
		await at(w.ground(lp.x + 14, lp.z - 9), 0.9)
		free_cam(w.ground(lp.x - 2, lp.z - 7) + Vector3(0, 2.6, 0), lp + Vector3(0, 0.8, 1.5))
		await grab("lager")
	Game.playing = false
