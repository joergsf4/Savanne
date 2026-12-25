extends "res://tests/test_quests.gd"
## Begegnungen am Wegesrand. -- wegesrand <plaetze|ablauf|motorrad|regeln> [Seed]
## Mit Fenster: -- wegesrand bilder <Ordner>

var ws: Wayside
var qm: QuestManager


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var part := a[1] if a.size() > 1 else "ablauf"
	await boot(int(a[2]) if a.size() > 2 and a[2].is_valid_int() else 3)
	main.set_process(false)
	qm = Game.quests
	ws = main.wayside
	qm.salts["intro"] = 3
	qm.campaign.data["call"] = true
	qm._next_radio = 1e9
	Game.done_count = 6
	Game.clock = 10.0
	ws._rng.seed = 5
	runner.check(not ws.on and ws.open == null, "In Tests ist der Wegesrand aus")
	await call("_" + part)
	Game.playing = false


## Den Wagen auf Pistenstücke stellen, von denen aus Platz für eine Begegnung ist; f bekommt die Strecke
func _roads(f: Callable, most: int) -> int:
	var n := 0
	for r in main.world.roads:
		var l: PackedVector2Array = r.pts
		for i in range(8, l.size() - 8, 25):
			var d := l[i + 1] - l[i - 1]
			main.truck.reset_to(main.world.ground(l[i].x, l[i].y), atan2(-d.x, -d.y))
			var path := main.traffic.route()
			if path.size() >= 12 and f.call(path):
				n += 1
				if n >= most:
					return n
	return n


func _find(k: String) -> Quest:
	var got: Array = [null]
	_roads(func(path: PackedVector2Array) -> bool:
		got[0] = ws.make(k, path)
		return got[0] != null, 1)
	return got[0]


func _plaetze() -> void:
	var w := main.world
	for k in Wayside.KINDS:
		var worst := [INF, 0.0, INF, 0]
		var n := _roads(func(path: PackedVector2Array) -> bool:
			var q := ws.make(k, path)
			if q == null:
				return false
			for e: Dictionary in q.entities:
				var p: Vector3 = e.pos
				if e.id == "goat":
					continue
				worst[0] = minf(worst[0], w.road_dist(p.x, p.z))
				worst[1] = maxf(worst[1], w.road_dist(p.x, p.z))
				if w._blocked(p.x, p.z, 15.0) or not Wayside.free_of(w, p, 0.5):
					worst[3] += 1
			worst[2] = minf(worst[2], WorldGen.flat_dist(q.entities[0].pos, main.truck.global_position))
			return true, 25)
		runner.check(n >= 5 and worst[0] > 4.0 and worst[1] < 11.0 and worst[2] > 180.0 and worst[3] == 0, "%s: %d Plätze, %.1f bis %.1f m neben der Mitte, mindestens %.0f m voraus, %d verstellt" % [k, n, worst[0], worst[1], worst[2], worst[3]])


func _fresh() -> void:
	for q: Quest in qm.running.duplicate():
		qm.abandon(q)
	if ws.open != null:
		ws.drop()
	for x in get_tree().get_nodes_in_group("leftover"):
		x.queue_free()
	await tick(3)


## Eine Begegnung vom Anhalten bis zum Dank
func _play(k: String, reload := false) -> void:
	var q := _find(k)
	runner.check(q != null, "%s: %s" % [k, q.title if q != null else "kein Platz"])
	if q == null:
		return
	ws.put(q, k)
	await tick(30)
	var was := [Stars.total(), Game.done_count, str(qm.salts.get("build", {})), Game.rep, Game.money, Game.journal.size()]
	var others := qm.running.size()
	var p := ws.who().global_position
	var dir := Vector3(-sin(q.entities[0].yaw), 0, -cos(q.entities[0].yaw))
	await put(p + dir.cross(Vector3.UP) * 3.6 + dir * 1.0, float(q.entities[0].yaw))
	runner.check(qm.prompt_action == "interact" and ws.open == q and not q in qm.running, "Hinweis: %s" % qm.prompt)
	press("interact")
	await tick(int(120 * Wayside.HELP) + 40 if k == "breakdown" else 6)
	press("interact", false)
	await tick(4)
	if k != "breakdown":
		runner.check(q in qm.running and ws.open == null and qm.running.size() == others + 1, "Angenommen")
		if k in Wayside.RIDERS:
			await _settle(q)
			runner.check(q.idx == 1 and not q.cargo.is_empty(), "%s sitzt im Wagen" % q.cargo.get("name", "?"))
		if reload:
			await _reload()
			q = qm.running.filter(func(x: Quest) -> bool: return x.extra == "way")[0]
			runner.check(q.idx == 1 and not q.cargo.is_empty(), "Übersteht Speichern und Laden")
			was[5] = Game.journal.size()
			was[3] = Game.rep
		for i in 5:
			if not q in qm.running:
				break
			qm.pin(q)
			if q.step().t == "pull":
				await _tow_out(q)
			else:
				await _solve(q)
	runner.check(not q in qm.running and Game.journal.size() == was[5] + 1 and Game.journal[-1].kind == "way" and Game.journal[-1].state == "done", "Dank: %s" % q.thanks)
	runner.check(Game.rep > was[3] and Game.rep <= was[3] + 3 and Game.money - was[4] <= 25, "Ansehen +%d, Münzen +%d" % [Game.rep - was[3], Game.money - was[4]])
	runner.check([Stars.total(), Game.done_count, str(qm.salts.get("build", {}))] == was.slice(0, 3), "Sterne, Zähler und Baustellen unverändert")
	runner.check(qm.running.all(func(o: Quest) -> bool: return not o.combo), "Kein Kombi-Zuschlag durch die Begegnung")


## Von der Piste aus ziehen, wie es ein Spieler tut
func _tow_out(q: Quest) -> void:
	var t := main.truck
	var o := qm.ent_pos("obj", q)
	var yaw: float = q.entities[0].yaw
	var fw := Vector3(-sin(yaw), 0, -cos(yaw))
	# Schräg gegenüber auf der Piste, Nase zum Auto
	var from := o - fw.cross(Vector3.UP) * -7.0 + fw * 13.0
	if main.world.road_dist(from.x, from.z) > 5.0:
		from = o + fw.cross(Vector3.UP) * -7.0 + fw * 13.0
	var to := o - from
	await put(from, atan2(-to.x, -to.z))
	from = t.global_position
	t.winch.attach({"body": q.nodes["obj"], "pos": o + Vector3(0, 0.2, 0), "name": ""})
	t.winch.in_reel = 1.0
	var n := 0
	while q.step().get("t", "") == "pull" and n < 120 * 40:
		await tick()
		n += 1
	t.winch.in_reel = 0.0
	t.winch.detach()
	print("      Zug von der Piste (%.1f m neben der Mitte): %.1f m in %d s, Wagen rutscht %.1f m" % [main.world.road_dist(from.x, from.z), WorldGen.flat_dist(o, qm.ent_pos("obj", q)), n / 120, WorldGen.flat_dist(from, t.global_position)])


func _ablauf() -> void:
	for k in Wayside.KINDS:
		await _play(k, k == "hitch")
		if k == "goat":
			var g: Stray
			for n in get_tree().get_nodes_in_group("leftover"):
				if n is Stray:
					g = n
			runner.check(g != null and g.walking(), "Die Ziege läuft heim")
			var home := g.home
			var d0 := WorldGen.flat_dist(g.global_position, home)
			await tick(120 * 6)
			runner.check(WorldGen.flat_dist(g.global_position, home) < d0 - 8.0, "%.0f m, dann noch %.0f m" % [d0, WorldGen.flat_dist(g.global_position, home)])
		await _fresh()
	print("  -- neben einem laufenden Auftrag")
	for k: String in ["hitch", "breakdown"]:
		var q := qm.factory.make("delivery", main.world.places[0], 1)
		qm.start(q)
		qm.pin(q)
		await _solve(q)
		runner.check(q.idx == 1, "Lieferung an Bord")
		await _play(k)
		runner.check(q in qm.running and qm.active == q, "Die Lieferung läuft weiter und ist wieder das Ziel")
		await _fresh()


func _motorrad() -> void:
	Game.cars["motorrad"] = {}
	Game.switch_car("motorrad")
	await tick(30)
	for k: String in ["hitch", "jug", "breakdown", "goat"]:
		await _play(k)
		await _fresh()
	var q := _find("ditch")
	runner.check(q != null and qm.why_not(q) != "", "Ohne Winde kein Auto im Graben: %s" % qm.why_not(q))


func _regeln() -> void:
	var base: Dictionary = main.world.places[0]
	runner.check(not ws.busy(), "Ohne Auftrag darf etwas kommen")
	qm.salts["intro"] = 1
	runner.check(ws.busy(), "Nicht während der Übungsaufträge")
	qm.salts["intro"] = 3
	for x: Array in [["medicine", 0, true], ["patrol", 0, true], ["delivery", 0, false], ["passenger", 0, false]]:
		var q := qm.factory.make(x[0], main.world.place_of_kind("clinic") if x[0] == "medicine" else base, x[1])
		qm.start(q)
		runner.check(ws.busy() == x[2], "%s: %s" % [q.title, "Wegesrand bleibt leer" if x[2] else "Begegnung möglich"])
		if x[0] == "passenger":
			runner.check(qm.why_not(_find("hitch")) != "", "Kein Anhalter, wenn schon Fahrgäste mitfahren: %s" % qm.why_not(_find("hitch")))
		await _fresh()
	# Abstand und Abwechslung
	var last := ""
	var twice := false
	var kinds := {}
	for i in 14:
		var got := _roads(func(_p: PackedVector2Array) -> bool:
			ws._send()
			return ws.open != null, 1)
		if got == 0:
			break
		twice = twice or ws.kind == last
		last = ws.kind
		kinds[last] = true
		var m := float(ws._state().m)
		if m < Wayside.WAY.x or m > Wayside.WAY.y:
			runner.check(false, "Nächste Begegnung nach %.0f m" % m)
		ws.drop()
		await tick(2)
	runner.check(not twice and kinds.size() >= 4, "Nie zweimal dasselbe hintereinander, gesehen: %s" % ", ".join(kinds.keys()))
	Game.clock = 23.0
	var ok := true
	for i in 6:
		_roads(func(_p: PackedVector2Array) -> bool:
			ws._send()
			return ws.open != null, 1)
		ok = ok and ws.open != null and ws.kind in Wayside.NIGHT
		if ws.open != null:
			ws.drop()
		await tick(2)
	runner.check(ok, "Nachts nur Pannen und Autos im Graben")
	Game.clock = 10.0
	# Kommt beim Fahren von selbst, sobald die Strecke um ist
	ws.on = true
	ws._state()["m"] = 30.0
	_roads(func(_p: PackedVector2Array) -> bool: return true, 1)
	var t := main.truck
	t.in_hand = 0.0
	for i in 120 * 14:
		t.in_gas = 0.6 if t.speed_kmh() < 40.0 else 0.0
		await tick()
		if ws.open != null:
			break
	t.in_gas = 0.0
	runner.check(ws.open != null, "Nach der Strecke steht jemand da: %s" % (ws.open.title if ws.open != null else "niemand"))
	ws.on = false
	if ws.open == null:
		return
	# Vorbeifahren
	var p := ws.who().global_position
	var nodes := ws.open.nodes.values()
	var rep := Game.rep
	await put(p + Vector3(30, 0, 0))
	runner.check(ws.open != null, "In der Nähe bleibt die Begegnung bestehen")
	var far: Dictionary = main.world.places[0]
	for x in main.world.places:
		if WorldGen.flat_dist(x.pos, p) > WorldGen.flat_dist(far.pos, p):
			far = x
	await put(far.pos)
	runner.check(ws.open == null and nodes.all(func(n: Variant) -> bool: return not is_instance_valid(n)) and Game.rep == rep, "Vorbeifahren räumt auf und kostet nichts")
	# Abbruch kostet kein Ansehen
	Game.rep = 10
	var q := _find("goat")
	ws.put(q, "goat")
	await tick(3)
	ws._accept()
	await tick(3)
	qm.abandon(q)
	runner.check(Game.rep == 10 and qm.running.is_empty(), "Abbrechen kostet kein Ansehen")


func _bilder() -> void:
	var dir := OS.get_cmdline_user_args()[2]
	DirAccess.make_dir_recursive_absolute(dir)
	main.hud.visible = false
	var cam := Camera3D.new()
	main.root.add_child(cam)
	for x: Array in [["hitch", 10.0], ["jug", 10.0], ["breakdown", 10.0], ["ditch", 10.0], ["goat", 10.0], ["breakdown", 22.0]]:
		Game.clock = x[1]
		var q := _find(x[0])
		if q == null:
			continue
		ws.put(q, x[0])
		await tick(30)
		var at := ws.who().global_position
		var fw := Vector3(-sin(q.entities[0].yaw), 0, -cos(q.entities[0].yaw))
		# Die Person sieht zum Wagen: fw zeigt auf ihn zu
		await put(at + fw * 16.0 - fw.cross(Vector3.UP) * -5.0, float(q.entities[0].yaw) + PI)
		var views := {"nah": [at + fw * 3.4 + fw.cross(Vector3.UP) * 1.4 + Vector3(0, 1.6, 0), at + Vector3(0, 1.0, 0)], "fahrer": [main.truck.global_position + Vector3(0, 2.6, 0) + fw * 5.0, at + Vector3(0, 1.0, 0)]}
		if x[0] == "goat":
			var g := (q.nodes["goat"] as Node3D).global_position
			views["ziege"] = [g + Vector3(2.5, 1.4, 2.5), g + Vector3(0, 0.4, 0)]
		for v: String in views:
			cam.fov = 50.0
			cam.make_current()
			for i in 12:
				await get_tree().process_frame
				cam.look_at_from_position(views[v][0], views[v][1])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d_%s.jpg" % [dir, x[0], int(x[1]), v])
		if x[0] == "jug":
			# Krug auf der Ladefläche
			main.truck.show_load(["jug"], [])
			for i in 12:
				await get_tree().process_frame
				cam.look_at_from_position(main.truck.global_transform * Vector3(2.0, 2.6, 5.0), main.truck.global_transform * Vector3(0, 0.6, 1.4))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/krug_laden.jpg" % dir)
			main.truck.show_load([], [])
		ws.drop()
