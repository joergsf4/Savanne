extends Node
## Bildschirmfotos fester Ansichten (nicht headless starten).
## -- shot <Zielordner> <Seed> [Name,Name...] [handy]

var runner: Node
var main: Main
var out := "res://out/shots"
var only := PackedStringArray()
var view := Camera3D.new()


func grab(n: String) -> void:
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("   Bild ", n)


func want(n: String) -> bool:
	return only.is_empty() or n in only


func at(p: Vector3, yaw := 0.0) -> void:
	main.truck.reset_to(p, yaw)
	Game.terrain.update_colliders(p)
	main.cam.snap()
	main.truck.in_gas = 0.0
	for i in 60:
		await get_tree().physics_frame


func free_cam(p: Vector3, look: Vector3) -> void:
	view.far = 4200
	view.fov = 60
	view.global_position = p
	view.look_at(look)
	view.make_current()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		out = a[1]
	var sd := a[2].to_int() if a.size() > 2 else 3
	if a.size() > 3:
		only = a[3].split(",")
	DirAccess.make_dir_recursive_absolute(out)
	if a.size() > 4 and a[4] == "handy":
		Game.auto_test = false
		Game.touch = true
		Game.small = true
		get_window().size_changed.disconnect(Game.fit)
		Game.fit(Vector2(get_window().size), 2.0)
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	if want("titel"):
		await grab("titel")
	Game.new_game(sd)
	main.begin({})
	await main.world_ready
	add_child(view)
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var w := main.world
	var hud_l: Hud = main.hud
	if want("start"):
		await get_tree().create_timer(2.0).timeout
		await grab("start")
	hud_l._banner = {}
	if want("mittag"):
		Game.clock = 12.0
	if want("nachmittag"):
		Game.clock = 16.5
	if want("auto"):
		var t := main.truck.global_transform
		free_cam(t * Vector3(-4.2, 1.5, -4.2), t * Vector3(0, 0.6, 0))
		await grab("auto")
		free_cam(t * Vector3(4.2, 2.0, 4.6), t * Vector3(0, 0.6, 0))
		await grab("auto_hinten")
	if want("rack"):
		var t := main.truck.global_transform
		var rack := VehicleModel.rack()
		main.truck.add_child(rack)
		free_cam(t * Vector3(-3.8, 2.4, 4.4), t * Vector3(0, 0.8, 0))
		await grab("rack")
		rack.queue_free()
	if want("details"):
		var t := main.truck.global_transform
		for v: Array in [["front", Vector3(-1.5, 0.9, -4.1), Vector3(0, 0.55, -1.5)], ["seite", Vector3(-4.6, 0.9, 0.0), Vector3(0, 0.55, 0)], ["heck", Vector3(-1.9, 1.3, 4.6), Vector3(0, 0.6, 1.5)], ["rad", Vector3(1.9, 0.35, -2.3), Vector3(0.8, 0.1, -1.3)]]:
			free_cam(t * (v[1] as Vector3), t * (v[2] as Vector3))
			view.fov = 45
			await grab("d_" + str(v[0]))
	if want("cockpit"):
		main.cam.make_current()
		main.cam.mode = 2
		main.truck.driver.visible = false
		await grab("cockpit")
		for v: Array in [["links", 1.25, 0.25], ["rechts", -1.0, 0.25], ["unten", -0.25, 0.75], ["hinten", 2.75, 0.2]]:
			main.cam._yaw = v[1]
			main.cam._pitch = v[2]
			await grab("ck_" + str(v[0]))
		main.cam._yaw = 0.0
		main.cam._pitch = 0.0
		Game.clock = 20.8
		main.truck.lights = true
		await grab("ck_nacht")
		main.truck.lights = false
		Game.clock = 9.0
		main.truck.in_gas = 1.0
		main.truck.in_steer = 0.5
		for j in 260:
			await get_tree().physics_frame
		await grab("ck_fahrt")
		main.truck.in_gas = 0.0
		main.truck.in_steer = 0.0
		main.cam.mode = 1
		var tt := main.truck.global_transform
		free_cam(tt * Vector3(3.0, 0.3, 2.6), tt * Vector3(0.8, 0.3, 1.3))
		await grab("ck_radhaus")
		main.cam.make_current()
		main.cam.mode = 0
	for k: String in ["village", "clinic", "garage", "ranger"]:
		if want(k):
			var p := w.place_of_kind(k)
			await at(w.ground(p.pos.x, p.pos.z), 0.6)
			free_cam(p.pos + Vector3(34, 20, 40), p.pos)
			await grab(k)
	if want("piste"):
		main.cam.make_current()
		var r: Dictionary = w.roads[0]
		var i: int = r.pts.size() / 2
		var q: Vector2 = r.pts[i]
		var d: Vector2 = r.pts[i + 1] - r.pts[i - 1]
		await at(w.ground(q.x, q.y), atan2(-d.x, -d.y))
		main.truck.in_gas = 0.7
		for j in 700:
			await get_tree().physics_frame
		await grab("piste")
		main.truck.in_gas = 0.0
	if want("weit"):
		var p := w.places[0].pos as Vector3
		free_cam(p + Vector3(120, 90, 160), p + Vector3(-300, 0, -500))
		await grab("weit")
	if want("fluss"):
		var z := 100.0
		var x := w._river_x[w.idx(0, z) / WorldGen.N]
		free_cam(Vector3(x, w.height_at(x, z) + 7, z + 40), Vector3(x, w.height_at(x, z), z - 40))
		await grab("fluss")
	if want("see"):
		var l: Dictionary = w.waters[0]
		var p: Vector3 = l.pos
		var r := float(l.r)
		for h: float in [8.5, 17.6]:
			Game.clock = h
			var e := p + Vector3(r * 0.75, 0, r * 0.75)
			e.y = maxf(w.height_at(e.x, e.z), l.level) + 2.6
			free_cam(e, p + Vector3(-r * 0.6, 3, 0))
			await grab("see_%d" % int(h))
		Game.clock = 9.0
	if want("furt"):
		for r in w.roads:
			var done := false
			for i in range(3, r.pts.size() - 3):
				var q: Vector2 = r.pts[i]
				if w.river_dist(q.x, q.y) < 3.0:
					var d: Vector2 = (r.pts[i + 2] - r.pts[i - 2]).normalized()
					var s := q - d * 13.0
					main.cam.make_current()
					main.cam.mode = 0
					await at(w.ground(s.x, s.y), atan2(-d.x, -d.y))
					main.truck.in_gas = 0.8
					for j in 230:
						await get_tree().physics_frame
					var t := main.truck.global_transform
					free_cam(t * Vector3(-5.0, 1.6, -5.5), t * Vector3(0, 0.4, 0))
					await grab("furt")
					main.truck.in_gas = 0.0
					done = true
					break
			if done:
				break
	if want("wasser"):
		var p: Vector3 = w.waters[1].pos
		free_cam(p + Vector3(38, 7, 30), p)
		await grab("wasser")
	var seen_w: Array[String] = []
	if want("tiere"):
		var seen: Array[String] = []
		for h in Game.quests.herds:
			if not h.kind in seen:
				seen.append(h.kind)
				var c := h.center()
				await at(w.ground(c.x + 90, c.z + 60))
				c = h.center()
				var e := c + Vector3(16, 0, 14)
				if h.kind == "rhino" and not h.animals.is_empty():
					c = (h.animals[0].node as Node3D).global_position
					e = c + Vector3(6, 0, 5)
				e.y = w.height_at(e.x, e.z) + 4.0
				free_cam(e, c + Vector3(0, 1, 0))
				await grab("tier_" + h.kind)
	if want("wild"):
		for n in main.root.get_children():
			if n is Wildlife and not (n as Wildlife).kind in seen_w and not (n as Wildlife).animals.is_empty():
				var wl := n as Wildlife
				seen_w.append(wl.kind)
				var c: Vector3 = wl.animals[0].rest
				var gap := 3.0 if wl.kind == "meerkat" else 8.0
				await at(w.ground(c.x + 50, c.z + 50))
				var e := c + Vector3(gap, 0, gap * 0.8)
				e.y = maxf(w.height_at(e.x, e.z), w.water_level(e.x, e.z)) + (0.9 if wl.kind == "meerkat" else 2.2)
				free_cam(e, c + Vector3(0, 0.4, 0))
				await grab("wild_" + wl.kind)
	if want("voegel"):
		for n in main.root.get_children():
			if n is Birds and not (n as Birds).kind in seen_w and not (n as Birds).flock.is_empty():
				var bs := n as Birds
				seen_w.append(bs.kind)
				if bs.flying:
					bs._left = 0.0
				var c := bs._site
				await at(w.ground(c.x + 70, c.z + 70))
				for i in (1500 if bs.kind == "vulture" else 60):
					await get_tree().physics_frame
				c = bs._site
				var gap: float = {"flamingo": 11.0, "roller": 2.6, "guinea": 4.5, "egret": 5.0}.get(bs.kind, 7.0)
				var e := c + Vector3(gap, 0, gap * 0.7)
				e.y = maxf(w.height_at(e.x, e.z), w.water_level(e.x, e.z)) + gap * 0.22 + 0.3
				free_cam(e, c + Vector3(0, 0.4, 0))
				await grab("v_%s_sitz" % bs.kind)
				bs.scare(c + Vector3(gap, 0, gap))
				for i in 130:
					await get_tree().physics_frame
				var mid := Vector3.ZERO
				for b in bs.flock:
					mid += (b.pos as Vector3) / bs.flock.size()
				free_cam(e + Vector3(0, 1.0, 0), mid)
				view.fov = clampf(1500.0 / e.distance_to(mid), 25.0, 60.0)
				await grab("v_%s_flug" % bs.kind)
	if want("flucht"):
		for h in Game.quests.herds:
			if h.kind in ["zebra", "elephant", "antelope", "ostrich", "wildebeest"] and not h.kind in seen_w:
				seen_w.append(h.kind)
				var c := h.center()
				await at(w.ground(c.x + 45, c.z + 30), atan2(45.0, 30.0))
				c = h.center()
				var tr := main.truck
				tr.linear_velocity = (c - tr.global_position).normalized() * 13.0
				for i in 190:
					tr.in_gas = 0.8
					await get_tree().physics_frame
				c = h.center()
				var o := (c - tr.global_position).normalized()
				var e := c + Vector3(-o.z, 0, o.x) * 17.0 + o * 7.0
				e.y = w.height_at(e.x, e.z) + 2.6
				free_cam(e, c + Vector3(0, 0.8, 0))
				await grab("f_" + h.kind)
	if want("tempo"):
		for k: String in ["flamingo", "wildebeest"]:
			var c := Vector3.INF
			for n in main.root.get_children():
				if n is Birds and (n as Birds).kind == k:
					c = (n as Birds)._site
				elif n is Herd and (n as Herd).kind == k:
					c = (n as Herd).center()
			await at(w.ground(c.x + 38, c.z + 5), PI * 0.5)
			main.cam.make_current()
			Engine.max_fps = 0
			var t0 := Time.get_ticks_usec()
			for i in 300:
				await get_tree().process_frame
			print("   Bild Tempo bei %s: %.0f Bilder/s" % [k, 3e8 / (Time.get_ticks_usec() - t0)])
			await grab("t_" + k)
	if want("dorftempo"):
		for st in main._settlements:
			if st.info.kind != "village":
				continue
			var c: Vector3 = st.info.pos
			Game.clock = 10.0
			var stand := main.free_place(w.ground(c.x + 4, c.z + 34), 0.0)
			await at(stand)
			free_cam(stand + Vector3(0, 4, 8), c + Vector3(0, 1, 0))
			Engine.max_fps = 0
			for r in 3:
				var mode: String = ["mit Leben", "ohne Leben", "Abend"][r]
				st.life.visible = r != 1
				st.life.set_process(r != 1)
				if r == 2:
					Game.clock = 19.2
				for i in 60:
					await get_tree().process_frame
				var t0 := Time.get_ticks_usec()
				for i in 240:
					await get_tree().process_frame
				print("   Bild Tempo %s %s: %.0f Bilder/s" % [st.info.name, mode, 2.4e8 / (Time.get_ticks_usec() - t0)])
				await grab("t_dorf%d" % r)
			break
	if want("dorf") or want("abendfeuer"):
		var night := want("abendfeuer")
		Game.clock = 19.2 if night else 10.0
		var done := {}
		for st in main._settlements:
			var kd: String = st.info.kind
			if done.get(kd, 0) >= (1 if kd != "village" or night else 2) or night and kd != "village":
				continue
			done[kd] = int(done.get(kd, 0)) + 1
			var n: String = "%s%d" % [kd, done[kd]]
			var c: Vector3 = st.info.pos
			await at(w.ground(c.x + 2, c.z + 62))
			var l := st.life
			for i in 700:
				await get_tree().physics_frame
			print("      %s: %d Leute, Tore %d" % [n, l.folk.size(), l.goals])
			free_cam(c + Vector3(24, 15, 30), c)
			await grab("o_%s_ueber" % n)
			var spots := {"fussball": l._pitch, "seil": l._rope_at, "fangen": l._tag, "brunnen": st.well, "bus": l._tour}
			if night:
				spots = {"feuer": l._fire}
			for p in l.folk:
				var act: String = (p.f as Figure).act
				if p.job == "tour" and (p.f as Figure).sp.role == "tourist":
					spots["touristen"] = p.pos
				elif act in ["pound", "hoe", "stir", "hang", "weave", "talk", "feed", "hammer", "sit"] and not night:
					spots[act] = p.pos
				elif (p.f as Figure).on_head != "":
					spots["last"] = p.pos
			for k: String in spots:
				var q: Vector3 = spots[k]
				if q == Vector3.INF:
					continue
				var gap := 9.0 if k in ["fussball", "fangen", "bus", "touristen", "feuer"] else 4.6
				var best := Vector3.ZERO
				for i in 12:
					var e := q + Vector3(cos(i * 0.52), 0, sin(i * 0.52)) * gap
					if st.clearance(e) > 1.5:
						best = e
						if i > 3:
							break
				best.y = w.height_at(best.x, best.z) + gap * 0.24 + 0.7
				free_cam(best, q + Vector3(0, 0.7, 0))
				await grab("o_%s_%s" % [n, k])
	if want("haenger"):
		var hp: Vector3 = w.place_of_kind("village").pos
		for g: String in ["hay", "planks", "tank", "bricks", "goats"]:
			await at(w.ground(hp.x + 14, hp.z + 22), 0.6)
			main.truck.attach_trailer(g, 400.0)
			var tl := main.truck.trailer
			for i in 120:
				await get_tree().physics_frame
			var t := tl.global_transform
			free_cam(t * Vector3(-4.6, 2.2, 3.4), t * Vector3(0, 0.6, -0.8))
			await grab("h_" + g)
			if g == "hay":
				main.cam.make_current()
				main.cam.snap()
				await grab("h_spiel")
				free_cam(t * Vector3(-2.6, 0.9, -2.4), t * Vector3(0, 0.3, -1.9))
				await grab("h_kupplung")
			main.truck.detach_trailer()
			tl.queue_free()
	if want("jaeger"):
		Game.clock = 10.0
		var lp: Vector3 = w.random_spot(RandomNumberGenerator.new(), w.places[0].pos, 150.0, 400.0, 0.08).pos
		var camp := Camp.new()
		main.root.add_child(camp)
		camp.setup(w, 5)
		camp.place(lp)
		await at(w.ground(lp.x + 11, lp.z + 9), 0.9)
		main.truck.show_crew(2)
		for i in 200:
			await get_tree().physics_frame
		free_cam(w.ground(lp.x + 7, lp.z + 8) + Vector3(0, 3.0, 0), lp + Vector3(0, 0.8, 0))
		await grab("j_lager")
		camp.surrender()
		var ar := Arrest.new()
		main.root.add_child(ar)
		ar.global_position = lp
		var tt := main.truck.global_transform
		ar.setup(camp.people, camp.obstacles(), 2, [tt * Vector3(1.5, 0, 0.1), tt * Vector3(1.5, 0, 1.0)] as Array[Vector3])
		camp.people.clear()
		for i in 1200:
			await get_tree().physics_frame
			if ar._busy > 1.0:
				break
		await grab("j_haende")
		for i in 2400:
			await get_tree().physics_frame
			if ar.secured:
				break
		for i in 260:
			await get_tree().physics_frame
			ar.board(1.0 / 120.0, true)
		await grab("j_abfuehren")
		for i in 4000:
			await get_tree().physics_frame
			ar.board(1.0 / 120.0, true)
			if ar.done:
				break
		main.truck.show_crew(2)
		var tq := main.truck.global_transform
		free_cam(tq * Vector3(1.9, 1.7, 3.6), tq * Vector3(0, 1.0, 1.2))
		await grab("j_ladeflaeche")
		free_cam(w.ground(lp.x + 170, lp.z + 60) + Vector3(0, 3.0, 0), lp + Vector3(0, 14, 0))
		await grab("j_rauch")
		var t := main.truck.global_transform
		free_cam(t * Vector3(3.6, 1.6, -2.6), t * Vector3(0, 0.8, 0.2))
		await grab("j_auto")
		var r: PackedVector2Array = w.roads[0].pts
		var mid := r.size() / 2
		var car := PoacherCar.new()
		main.root.add_child(car)
		car.setup(w, r, w.ground(r[mid].x, r[mid].y), 5)
		await at(car.global_transform * Vector3(0, 0, 13), car._yaw)
		car.run = true
		car.limit = 15.5
		for i in 200:
			await get_tree().physics_frame
		car.drop_crate()
		for i in 40:
			await get_tree().physics_frame
		t = car.global_transform
		free_cam(t * Vector3(-4.0, 2.0, -4.5), t * Vector3(0, 0.8, 0))
		await grab("j_wagen")
		free_cam(t * Vector3(-3.5, 3.0, 24.0), t * Vector3(0, 0.8, 0))
		await grab("j_jagd")
		car.surrender()
		for i in 560:
			await get_tree().physics_frame
		t = car.global_transform
		free_cam(t * Vector3(-4.0, 2.0, -4.5), t * Vector3(0, 0.8, 0))
		await grab("j_halt")
	if want("abend"):
		main.cam.make_current()
		Game.clock = 17.7
		await at(w.ground(w.places[0].pos.x, w.places[0].pos.z), 1.6)
		await grab("abend")
	if want("nacht"):
		main.cam.make_current()
		Game.clock = 21.5
		main.truck.lights = true
		var p := w.place_of_kind("village")
		await at(w.ground(p.pos.x, p.pos.z), 0.6)
		await grab("nacht")
		main.truck.lights = false
		Game.clock = 9.0
	if want("karte"):
		main.cam.make_current()
		main.toggle_map()
		await grab("karte")
		main.toggle_map()
	if want("tanke"):
		var p := w.nearest_fuel(w.places[1].pos)
		for pl in w.places:
			if pl.kind == "fuel":
				p = pl
		Game.clock = 9.0
		var st := main._start_pose(p)
		await at(st.origin, st.basis.get_euler().y)
		main.truck.fuel = 8.0
		main.truck.condition = 62.0
		main.cam.make_current()
		await grab("tanke_hud")
		var c: Vector3 = p.pos
		var best := c + Vector3(26, 7, 26)
		free_cam(best, c)
		await grab("tanke")
	if want("brunnen"):
		Game.done_count = 3
		Game.clock = 10.0
		var pr := Game.quests.project()
		var st: Settlement
		for x in main._settlements:
			if int(x.info.id) == int(pr.id):
				st = x
		var o := st.pump_pos
		var side := (o - (st.info.pos as Vector3)).normalized()
		await at(main.free_place(w.ground(o.x - side.x * 11.0, o.z - side.z * 11.0), 0.5), 0.5)
		for i in 5:
			Game.quests.salts["wells"] = {int(pr.id): i}
			Game.quests.show_wells()
			free_cam(o - side * 9.0 + Vector3(0, 4.5 if i > 2 else 2.6, 0), o + Vector3(0, 3.2 if i > 2 else 0.5, 0))
			await grab("brunnen%d" % i)
		Game.quests.salts["wells"] = {int(pr.id): 3}
		Game.money = 400
		main.cam.make_current()
		hud_l._banner = {}
		main.open_place(st.info)
		await grab("brunnen_menue")
		main._close_overlay()
		Game.quests.donate()
		for i in 900:
			await get_tree().physics_frame
		free_cam(st.life._fire + Vector3(8, 4.5, 8), st.life._fire + Vector3(0, 0.8, 0))
		await grab("brunnen_fest")
	if want("hirte"):
		Game.clock = 20.5
		main.cam.make_current()
		var q := Game.quests.factory.make("search", w.place_of_kind("village"))
		Game.quests.start(q)
		hud_l._banner = {}
		var p: Vector3 = q.entities[0].pos
		await at(w.ground(p.x, p.z + 230.0))
		main.truck.lights = true
		await grab("hirte_fern")
		await at(w.ground(p.x + 3, p.z + 12))
		free_cam(p + Vector3(4, 2.2, 6), p + Vector3(0, 0.7, 0))
		await grab("hirte_nah")
		Game.quests.abandon()
	if want("tagebuch"):
		main.cam.make_current()
		Game.visited.assign([0, 1])
		var qa := Game.quests.offers_for(w.places[1])[0]
		Game.quests.start(qa)
		Game.quests._finish()
		Game.quests.start(Game.quests.offers_for(w.places[0])[0])
		Game.quests.abandon()
		Game.quests.start(Game.quests.offers_for(w.places[0])[0])
		Game.quests._advance()
		main.hud._banner = {}
		main.open_journal()
		await grab("tagebuch")
		var js := main._overlay as JournalView
		js.rows[1].pressed.emit()
		await grab("tagebuch_neu")
		js.rows[-1].grab_focus()
		await grab("tagebuch_alt")
		main._close_overlay()
		await grab("hud_auftrag")
	if want("brett"):
		main.open_place(w.places[0])
		await grab("brett")
		main._close_overlay()
	if want("aufbau"):
		# Hauptgeschichte: Brett, Tagebuch, Karte und Einblendungen
		var qm := Game.quests
		var c := qm.campaign
		main.cam.make_current()
		if Game.touch:
			await get_tree().create_timer(8.0).timeout
		await at(main._start_pose(w.places[0]).origin, main._start_pose(w.places[0]).basis.get_euler().y)
		qm._next_radio = 1e9
		qm.salts["intro"] = 3
		c.data["call"] = true
		c.data["chap"] = 2
		for x: Array in [[0, 4], [1, 4], [2, 4], [3, 3], [4, 2]]:
			c.advance(c.projects[x[0]].id, x[1])
		c.data[c.projects[4].id] = [2, 1]
		c.data[c.projects[3].id] = [3, 0]
		qm.show_sites()
		Game.visited.assign([0, 1, 2, 3])
		main.open_place(w.places[0])
		await grab("aufbau_ort")
		main._close_overlay()
		main.open_journal()
		var jv := main._overlay as JournalView
		for r in jv.rows:
			if r.get_meta("entry").title == "Aufbau":
				r.pressed.emit()
		await grab("aufbau_buch")
		main._close_overlay()
		main.toggle_map()
		await grab("aufbau_karte")
		main.toggle_map()
		c.data["chap"] = 1
		hud_l._banner = {}
		qm._chapter_step()
		await grab("aufbau_kapitel")
		hud_l._banner = {}
		hud_l._next.clear()
		main._on_finale("Korongo")
		await grab("aufbau_ende")
		hud_l._banner = {}
		qm.salts["build"] = {}
		qm.show_sites()
		qm._call_main()
		hud_l._banner = {}
		await grab("aufbau_funk")
		qm.radio = null
	if want("hilfe"):
		main.open_pause()
		(main._overlay as GameMenu)._help()
		await grab("hilfe")
		main._close_overlay()
	if want("pause"):
		main.open_pause()
		await grab("pause")
		main._close_overlay()
	if want("winde"):
		main.cam.make_current()
		var q := Game.quests.factory.make("winch", w.places[0], 0)
		Game.quests.start(q)
		var p: Vector3 = q.entities[0].pos
		var y: float = q.entities[0].yaw
		var f := Vector3(-sin(y), 0, -cos(y))
		var s := p - f * 14.0
		await at(w.ground(s.x, s.z), y)
		main.truck.winch.candidate = main.truck.winch.find_candidate()
		main.truck.winch.toggle()
		main.truck.winch.in_reel = 1.0
		for j in 300:
			await get_tree().physics_frame
		await grab("winde")
	if want("kombi"):
		main.cam.make_current()
		main._close_overlay()
		var qm := Game.quests
		qm.salts = {"intro": 3}
		Game.done_count = 5
		Game.clock = 10.0
		var here: Dictionary = w.places[1]
		qm.factory.rng.seed = 4
		qm.factory.dest = w.places[2]
		var trio := [qm.factory.make("passenger", here, 0), qm.factory.make("delivery", here, 0), qm.factory.make("trailer", here, 0)]
		qm.factory.dest = {}
		var st := main._start_pose(here)
		await at(st.origin, st.basis.get_euler().y)
		qm.start(trio[0])
		main.hud._banner = {}
		main.open_place(here)
		await grab("kombi_brett")
		main._close_overlay()
		qm.start(trio[1])
		qm.start(trio[2])
		main.hud._banner = {}
		await grab("kombi_hud")
		main.open_journal()
		await grab("kombi_tagebuch")
		main._close_overlay()
		main.open_pause()
		await grab("kombi_pause")
		main._close_overlay()
		main.toggle_map()
		await grab("kombi_karte")
		main.toggle_map()
		while qm.active != null:
			qm.abandon()
	if want("safari"):
		main.cam.make_current()
		var qm := Game.quests
		Game.clock = 16.0
		var q := qm.factory.make("safari", w.places[0], 0)
		qm.start(q)
		qm._advance(q)
		var h := qm._herd(q.step().herd)
		for r: float in [80.0, 36.0]:
			var c := h.center()
			var o := c
			for i in 12:
				o = c + Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0)) * r
				if w.reachable(o) and w.slope_at(o.x, o.z) < 0.12:
					break
			await at(w.ground(o.x, o.z), atan2(o.x - c.x, o.z - c.z))
			main.hud._banner = {}
			await grab("safari_%d" % int(r))
		var tr := main.truck.global_transform
		free_cam(tr * Vector3(-4.5, 1.6, -3.5), tr * Vector3(0, 0.8, 0))
		await grab("safari_gaeste")
		qm.abandon()
	if want("gebiet"):
		main.cam.make_current()
		var qm := Game.quests
		Game.clock = 10.0
		for k: String in ["breakdown", "safari"]:
			var q := qm.factory.make(k, w.places[0], 0)
			qm.start(q)
			qm._advance(q)
		main.hud._banner = {}
		main.hud._toasts.clear()
		main.toggle_map()
		await grab("gebiet_karte")
		main.toggle_map()
		await grab("gebiet_fern")
		qm.pin(qm.running[0])
		var s: Dictionary = qm.active.step()
		var off := (s.pos as Vector3) - (s.real as Vector3)
		await at(w.ground(s.pos.x + off.x * 0.3, s.pos.z + off.z * 0.3))
		main.hud._toasts.clear()
		await grab("gebiet_drin")
		main.open_journal()
		await grab("gebiet_buch")
		main._close_overlay()
	if want("duo"):
		await _duo(w)
	if want("flotte") or want("fahrzeuge"):
		await _flotte(w)
	if want("technik"):
		await _technik(w)
	Game.playing = false


## Schlüsselstellen, Geländeaufträge, Fahrschule, Sterne und Wendungen
func _technik(w: WorldGen) -> void:
	var qm := Game.quests
	var hud: Hud = main.hud
	Game.clock = 10.0
	Game.done_count = 20
	qm.salts = {"intro": 3, "stars": 30}
	for k: String in ["mud", "sand", "hill"]:
		var t: Dictionary = w.trials.filter(func(x: Dictionary) -> bool: return x.kind == k)[0]
		var road: Vector3 = w.nearest_place(t.pos).pos
		var f: Vector3 = (t.foot if k == "hill" else road) - (t.pos as Vector3)
		f.y = 0.0
		f = f.normalized()
		var p := w.ground(t.pos.x + f.x * (float(t.r) + 7.0), t.pos.z + f.z * (float(t.r) + 7.0))
		await at(p, atan2(f.x, f.z))
		main.cam.make_current()
		hud._banner = {}
		hud._toasts.clear()
		await grab("technik_" + k)
		if k == "mud":
			await at(t.pos, atan2(f.x, f.z))
			main.truck.in_gas = 0.9
			for i in 420:
				await get_tree().physics_frame
			await grab("technik_steckt")
			main.truck.in_gas = 0.0
	for v: Array in [[0, "mast"], [1, "ballon"], [5, "bus"]]:
		var q := qm.factory.make("offroad", w.places[0], v[0])
		qm.start(q)
		var e: Dictionary = q.entities[0]
		var o: Vector3 = e.pos
		await at(w.ground(o.x + 16.0, o.z + 16.0), PI * 0.25)
		hud._banner = {}
		hud._toasts.clear()
		main.cam.make_current()
		await grab("technik_hud_" + str(v[1]))
		free_cam(w.ground(o.x + 7.0, o.z + 6.0) + Vector3(0, 3.0, 0), o + Vector3(0, 1.6, 0))
		await grab("technik_" + str(v[1]))
		qm.abandon(q)
	main.cam.make_current()
	var g := w.place_of_kind("garage")
	var st := main._start_pose(g)
	await at(st.origin, st.basis.get_euler().y)
	main.open_place(g)
	await grab("technik_ort")
	(main._overlay as PlaceMenu)._school()
	await grab("technik_schule")
	main._close_overlay()
	main.open_pause()
	(main._overlay as GameMenu)._technique()
	await grab("technik_seite")
	main._close_overlay()
	main.toggle_map()
	await grab("technik_karte")
	main.toggle_map()
	var d := qm.factory.make("delivery", w.places[1], 0)
	qm.start(d)
	qm._advance(d)
	hud._banner = {}
	hud._toasts.clear()
	Twists._offer(qm, d)
	await grab("technik_funk")
	qm.radio = null
	d.idx = d.steps.size() - 1
	qm._finish(d)
	await get_tree().create_timer(1.0).timeout
	await grab("technik_fertig")
	hud._banner = {}
	hud._toasts.clear()
	var les := qm.factory.make("school", g, 1)
	qm.start(les)
	qm._advance(les)
	await grab("technik_uebung")
	qm.abandon(les)


func _duo(w: WorldGen) -> void:
	Game.clock = 9.0
	main.hud._banner = {}
	main.intro()
	for i in 6:
		await get_tree().create_timer(0.75).timeout
		await grab("duo_intro_%d" % i)
	var d: Duo = main.root.find_children("*", "Duo", true, false)[0]
	var p := d.at[1]
	var b := Vector3(-sin(d._yaw[1]), 0, -cos(d._yaw[1]))
	await at(w.ground(p.x - b.x * 20.0, p.z - b.z * 20.0), d._yaw[1])
	main.cam.make_current()
	main.hud._banner = {}
	await grab("duo_fahrt")
	for i in 5:
		p = (d.at[0] + d.at[1]) * 0.5
		b = Vector3(-sin(d._yaw[0]), 0, -cos(d._yaw[0]))
		var side := b.cross(Vector3.UP)
		var o := p + side * 2.6 + b * 1.6
		free_cam(w.ground(o.x, o.z) + Vector3(0, 0.75, 0), p + Vector3(0, 0.35, 0))
		await grab("duo_%d" % i)
		await get_tree().create_timer(0.25).timeout


## Kaufseite und jedes Fahrzeug: außen, unterwegs, Haube, Fahrersicht, beladen, bei Nacht
func _flotte(w: WorldGen) -> void:
	var hud: Hud = main.hud
	var t := main.truck
	Game.money = 2100
	Game.rep = 28
	Game.cars["motorrad"] = {}
	hud._banner = {}
	hud._toasts.clear()
	var garage := w.place_of_kind("garage")
	if want("fahrzeuge"):
		main.open_place(garage)
		var pm := main._overlay as PlaceMenu
		await grab("fz_ort")
		pm._parts()
		await grab("fz_umbauten")
		pm._cars()
		var page: CarPage = pm.find_children("*", "CarPage", true, false)[0]
		for k in Garage.ORDER:
			page.show_car(k)
			await grab("fz_%s" % k)
		main._close_overlay()
		main.open_pause()
		(main._overlay as GameMenu)._cars()
		await grab("fz_nachschlagen")
		main._close_overlay()
	if not want("flotte"):
		return
	var st := main._start_pose(w.places[0])
	for k in Garage.ORDER.slice(1):
		Game.clock = 9.0
		t.become(k)
		t.fuel = t.tank_size()
		Game.car_changed.emit()
		await at(st.origin, st.basis.get_euler().y)
		t.show_load([["water", "medbox", "medbox", "crate", "crate"][Garage.ORDER.find(k) - 1]] + (["crate"] if k == "pickup" else []) if k != "motorrad" else [], [[7, ""], [12, ""], [31, "doctor"], [44, ""], [52, ""], [63, ""]].slice(0, (t.spec.seats as Array).size()))
		hud._banner = {}
		hud._toasts.clear()
		main.cam.mode = 0
		main.cam.make_current()
		main.cam.snap()
		await grab("fl_%s_1" % k)
		var g := t.global_transform
		free_cam(g * Vector3(-3.6, 1.6, -5.0), g * Vector3(0, 0.6, 0))
		await grab("fl_%s_2" % k)
		free_cam(g * Vector3(3.8, 2.4, 4.8), g * Vector3(0, 0.6, 0))
		await grab("fl_%s_3" % k)
		free_cam(g * Vector3(-3.4, 0.25, -1.0), g * Vector3(0, 0.1, 0))
		await grab("fl_%s_7" % k)
		main.cam.make_current()
		main.cam.mode = 1
		await grab("fl_%s_4" % k)
		main.cam.mode = 2
		await grab("fl_%s_5" % k)
		main.cam.mode = 0
		Game.clock = 20.8
		t.lights = true
		free_cam(g * Vector3(-3.6, 1.6, -5.0), g * Vector3(0, 0.6, 0))
		await grab("fl_%s_6" % k)
		t.lights = false
