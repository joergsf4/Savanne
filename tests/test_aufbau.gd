extends "res://tests/test_quests.gd"
## Hauptgeschichte „Aufbau“. Aufruf: aufbau <platz|logik|bau|bilder> ...
##   platz [von] [bis]      Bauplatz in jedem Ort, viele Karten
##   logik                  Zähler, Kapitel, Speichern, Vorteile, Fest
##   bau <Projektnummer>    alle Schritte dieses Projekts wirklich spielen
##   bilder <Ordner> [Uhrzeit] [Stufen] [Art,Art] [handy]


func run() -> void:
	var a := OS.get_cmdline_user_args()
	match a[1] if a.size() > 1 else "logik":
		"platz":
			await _places(a[2].to_int() if a.size() > 2 else 0, a[3].to_int() if a.size() > 3 else 6)
		"bilder":
			await _pics(a)
		"ladung":
			await _loads(a)
		"bau":
			await _build(a[2].to_int(), a[3].to_int() if a.size() > 3 else 3, a[4] if a.size() > 4 else "gelaende")
		_:
			await _logic()
	Game.playing = false


func _places(from: int, to: int) -> void:
	for s in range(from, to):
		var w := WorldGen.new(s)
		await w.generate()
		Game.world = w
		var bad: Array[String] = []
		var n := 0
		var far := 0.0
		for p in w.places:
			var st := Settlement.new()
			add_child(st)
			st.setup(w, p)
			if st.site == null:
				bad.append(str(p.name))
			else:
				n += 1
				far = maxf(far, WorldGen.flat_dist(st.site_pos, p.pos))
				for d: Vector3 in st.doors:
					if WorldGen.flat_dist(d, st.site_pos) < BuildingSite.R - 0.5:
						bad.append("Tür verbaut in %s" % p.name)
				var had := st.life.folk.size()
				st.site.build(4)
				for i in range(had, st.life.folk.size()):
					var at: Vector3 = (st.life.folk[i].plan as Array)[0].at
					if st.push(at, 0.3) != Vector3.ZERO:
						bad.append("%s: Besucher %d steht im Gebäude" % [st.site.kind, i - had])
				if st.clearance(st.site.drop()) < 2.0:
					bad.append("%s: Haltepunkt zu eng" % st.site.kind)
			st.queue_free()
		runner.check(bad.is_empty() and w.bridges.size() == 2, "Karte %d: %d Bauplätze in %d Orten, höchstens %.0f m von der Mitte, %d Brücken %s" % [s, n, w.places.size(), far, w.bridges.size(), ", ".join(bad)])


func _go(a := 3, car := "gelaende") -> QuestManager:
	await boot(a)
	main.set_process(false)
	var qm := Game.quests
	qm._next_radio = 1e9
	Game.done_count = 3
	Game.clock = 10.0
	qm.salts["intro"] = 3
	if car != "gelaende":
		Game.cars[car] = {}
		main.truck.become(car)
	main.truck.fuel = main.truck.tank_size()
	qm.show_sites()
	return qm


## Jeden Schritt eines Projekts wirklich fahren
func _build(i: int, sd: int, car: String) -> void:
	var qm := await _go(sd, car)
	var c := qm.campaign
	if i >= c.projects.size():
		runner.check(true, "kein Projekt %d" % i)
		return
	var p := c.projects[i]
	for st in range(c.stage(p), int(p.steps)):
		var q := qm.factory.build_step(p, st, qm.site_pos(p))
		var no := qm.why_not(q)
		if no != "":
			runner.check(car != "gelaende" and no.begins_with("Geht mit dem"), "%s gesperrt: %s" % [q.title, no])
			c.advance(p.id, st + 1)
			qm.show_sites()
			continue
		qm.start(q)
		await tick(30)
		var m0 := Game.money
		var stuck := 0
		while q in qm.running and stuck < 8:
			var k := q.idx
			main.truck.condition = 100.0
			await _solve(q)
			if q in qm.running and q.idx == k:
				stuck += 1
				print("      hängt bei %s: %.1f m, %s" % [q.step().text, WorldGen.flat_dist(main.truck.global_position, qm.target_pos(q)), q.prompt])
		var crew := (qm.work_of(p).get("crew") as SiteCrew).folk.size()
		runner.check(not q in qm.running and c.stage(p) == st + 1 and Game.money > m0, "%s: Stufe %d von %d, %d Leute dort, Lohn %d%s" % [q.title, c.stage(p), p.steps, crew, Game.money - m0, "" if not q in qm.running else " HÄNGT"])
		if q in qm.running:
			qm.abandon(q)
			return
		runner.check(c.done(p) or c.wait(p) == c.rest(), "Danach ruht der Bau: %s" % c.state(p))
		for n in get_tree().get_nodes_in_group("leftover"):
			n.queue_free()
		await tick(5)
	runner.check(c.done(p), "%s fertig" % p.name)


func _logic() -> void:
	var qm := await _go()
	var c := qm.campaign
	runner.check(c.projects.size() >= 11 and c.projects.filter(func(p: Dictionary) -> bool: return p.kind == "bridge").size() == 2, "Projekte: %s" % [c.projects.map(func(p: Dictionary) -> String: return "%d %s" % [p.chapter, p.name])])
	# Vor dem Einstieg keine Hauptaufträge
	qm.salts["intro"] = 1
	runner.check(qm.main_offers().is_empty(), "Im Einstieg noch keine Hauptaufträge")
	qm.salts["intro"] = 3
	# Funkruf
	qm._call_main()
	runner.check(qm.radio != null and qm.radio.kind == "main" and c.data.chap == 1, "Ingenieurin meldet sich per Funk")
	qm.radio = null
	# Annehmen, abbrechen: nichts geht verloren
	var q := qm.main_offers()[0]
	qm.start(q)
	runner.check(not qm.main_offers().any(func(x: Quest) -> bool: return x.title == q.title), "Laufendes hängt nicht noch einmal am Brett")
	qm.abandon(q)
	runner.check(qm.main_offers()[0].title == q.title, "Nach dem Abbruch wieder da: %s" % q.title)
	# Speichern mitten im Schritt
	qm.start(qm.main_offers()[0])
	c.advance(c.projects[1].id, 2)
	var path := "user://test_%d.dat" % OS.get_process_id()
	Game.save_game(path)
	var d := Game.read_save(path)
	qm.abandon()
	c.data.clear()
	qm.restore(d.quest)
	runner.check(qm.active != null and qm.active.kind == "main" and c.stage(c.projects[1]) == 2 and c.wait(c.projects[1]) == 2, "Laden stellt Auftrag und Baustand wieder her")
	runner.check((qm.work_of(c.projects[1]) as BuildingSite).stage == 2, "Baustelle steht nach dem Laden richtig da")
	qm.abandon()
	DirAccess.remove_absolute(path)
	# Alter Spielstand ohne das Feld
	qm.restore({"salts": {"intro": 3}})
	runner.check(c.chapter() == 1 and c.built().is_empty() and qm.main_offers().size() == 3, "Alter Spielstand beginnt bei Kapitel 1")
	# Zählen: Fahrschule und Hauptaufträge zählen nicht
	c.advance(c.projects[0].id, 1)
	c.advance(c.projects[1].id, 1)
	var base := main.world.place_of_kind("village")
	qm.start(qm.factory.make("school", main.world.places[0], 0))
	qm._finish()
	runner.check(c.wait(c.projects[0]) == 2, "Fahrschule zählt nicht")
	for i in 2:
		qm.start(qm.factory.make("delivery", base, i))
		qm._finish()
		runner.check(c.wait(c.projects[0]) == 1 - i and c.wait(c.projects[1]) == 1 - i, "Auftrag %d zählt für beide Baustellen" % (i + 1))
	# Schnelldurchlauf bis zum Fest
	c.data.clear()
	qm.show_sites()
	var seen: Array = []
	var ends: Array = []
	qm.chapter.connect(func(n: int) -> void: seen.append(n))
	qm.built.connect(func(p: Dictionary) -> void: ends.append(p.name))
	qm.finale.connect(func(v: String) -> void: ends.append("Fest " + v))
	c.data["call"] = true
	c.data["chap"] = 1
	var main_n := 0
	var other := 0
	for i in 200:
		var l := qm.main_offers()
		if l.is_empty():
			if c.data.get("end", false):
				break
			qm.start(qm.factory.make("delivery", base, i % 5))
			qm._finish()
			other += 1
			continue
		runner.check(l.size() <= 3 or i > 0, "höchstens drei offen") if i == 0 else null
		if l.size() > 3:
			runner.check(false, "%d Projekte zugleich offen" % l.size())
		var m := l[0]
		var was := c.data.hash()
		qm.start(m)
		while m in qm.running:
			qm._advance(m)
		if was == c.data.hash():
			runner.check(false, "kein Fortschritt durch %s" % m.title)
			break
		main_n += 1
	runner.check(c.finished() and c.data.get("end", false) and seen == [2, 3, 4], "Bis zum Fest: %d Hauptaufträge, %d andere dazwischen, Kapitel %s" % [main_n, other, seen])
	runner.check(ends.size() == c.projects.size() + 1, "Fertig gemeldet: %s" % [ends])
	runner.check(qm.main_offers().is_empty(), "Nach dem Fest geht es normal weiter")
	_perks(qm, base)


## Jeder Vorteil wirkt, und nur seiner
func _perks(qm: QuestManager, base: Dictionary) -> void:
	var c := qm.campaign
	var pay := func(kind: String) -> float:
		var q := qm.factory.make(kind, base, 0)
		return qm.pay_factor(q, "gelaende")
	for x: Array in [["school", "passenger"], ["market", "delivery"], ["mill", "trailer"], ["orphan", "animal"], ["orphan", "patrol"], ["solar", "search"]]:
		c.data.clear()
		if not c.projects.any(func(p: Dictionary) -> bool: return p.kind == x[0]):
			print("   auf dieser Karte ohne: ", x[0])
			continue
		var before: float = pay.call(x[1])
		_done(c, x[0])
		runner.check(absf(float(pay.call(x[1])) - before - 0.15) < 0.001, "%s: %s zahlt 15 %% mehr" % [x[0], x[1]])
	c.data.clear()
	_done(c, "hall")
	runner.check(not c.perk("hall") or is_equal_approx(qm.combo(), 1.25), "Gemeindehaus: Kombi-Zuschlag %.2f" % qm.combo())
	c.data.clear()
	_done(c, "brick")
	runner.check(not c.perk("brick") or c.rest() == 1, "Ziegelei: noch %d Auftrag dazwischen" % c.rest())
	c.data.clear()
	var q := qm.factory.make("search", base, 0)
	qm.start(q)
	var wide := qm.area_of(q)
	qm.abandon()
	_done(c, "radio")
	if c.perk("radio"):
		q = qm.factory.make("search", base, 0)
		qm.start(q)
		runner.check(qm.area_of(q) < wide * 0.75 and WorldGen.flat_dist(qm.goal_pos(q), q.step().get("real", q.step().pos)) < qm.area_of(q), "Funkhaus: Suchgebiet %.0f statt %.0f m" % [qm.area_of(q), wide])
		qm.abandon()
	c.data.clear()
	for on in 2:
		if on:
			_done(c, "op")
		for v in 4:
			q = qm.factory.make("medicine", base, v)
			var limit := 0.0
			for s: Dictionary in q.steps:
				for x: Array in s.get("do", []):
					if x[0] == "timer":
						limit = x[1]
			if limit <= 0.0:
				continue
			qm.start(q)
			while q.time_left < 0.0 and q in qm.running:
				qm._advance(q)
			runner.check(absf(q.time_left - limit * (1.25 if on else 1.0)) < 1.0, "OP-Trakt %s: %.0f s von %.0f" % ["steht" if on else "fehlt", q.time_left, limit])
			qm.abandon()
			break
	c.data.clear()


func _done(c: Campaign, kind: String) -> void:
	for p in c.projects:
		if p.kind == kind:
			c.advance(p.id, int(p.steps))


## Bilder der Gebäude in allen Baustufen
func _pics(a: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(a[2])
	if a.size() > 6:
		Game.touch = true
		Game.small = true
	var qm := await _go()
	Game.clock = a[3].to_float() if a.size() > 3 else 10.0
	main.hud.visible = false
	var stages := a[4].split(",") if a.size() > 4 else PackedStringArray(["4"])
	var kinds := Array(a[5].split(",")) if a.size() > 5 and a[5] != "alle" else LandmarkBuildings.SIZE.keys()
	var v := Camera3D.new()
	v.far = 4000.0
	v.fov = 55.0
	main.root.add_child(v)
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var used := {}
	var nah := OS.get_environment("NAH") != ""
	for kind: String in kinds:
		var site: BuildingSite
		for s in qm.settlements:
			if s.site != null and s.site.kind == kind:
				site = s.site
		if site == null:
			# Auf dieser Karte fehlt die Art: in einem Dorf zeigen
			for s in qm.settlements:
				if s.site != null and s.info.kind == "village":
					site = s.site
					site.kind = kind
		used[site.place] = true
		var x := site.global_transform
		await put(x * Vector3(7.5, 0, -13.0), x.basis.get_euler().y + 0.9)
		for st in stages:
			site.stage = -2
			site.build(st.to_int())
			v.look_at_from_position(x * Vector3(-7.5, 3.6, -14.5), x * Vector3(0, 1.9, 0))
			if v.global_position.y < main.world.height_at(v.global_position.x, v.global_position.z) + 1.0:
				v.global_position.y = main.world.height_at(v.global_position.x, v.global_position.z) + 1.5
			if nah:
				v.look_at_from_position(x * Vector3(-3.4, 2.0, -9.2), x * Vector3(0, 1.3, 0))
			v.make_current()
			await tick(50)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [a[2], kind, st])


## Bilder der neuen Anhängerladungen
func _loads(a: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(a[2])
	await _go()
	main.hud.visible = false
	var v := Camera3D.new()
	v.fov = 40.0
	v.far = 4000.0
	main.root.add_child(v)
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var g := main._start_pose(main.world.places[0])
	await put(g.origin, g.basis.get_euler().y)
	for l: String in ["camp", "mixer", "digger", "steel", "panels", "millstone"]:
		main.truck.detach_trailer()
		for n in get_tree().get_nodes_in_group("leftover"):
			n.queue_free()
		await tick(3)
		main.truck.attach_trailer(l, 600.0)
		await tick(60)
		var x := main.truck.trailer.global_transform
		v.look_at_from_position(x * Vector3(-3.6, 2.6, 4.2), x * Vector3(0, 0.8, 0.2))
		v.make_current()
		await tick(20)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a[2], l])
