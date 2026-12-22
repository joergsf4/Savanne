extends "res://tests/test_game.gd"
## Spielt jeden Auftragstyp in allen Varianten durch. Lange Wege werden übersprungen,
## Winde, Annäherung und Treiben laufen über die echte Physik.


func tick(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


func press(a: String, on := true) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


func put(p: Vector3, yaw := 0.0) -> void:
	main.truck.reset_to(main.world.ground(p.x, p.z), yaw)
	Game.terrain.update_colliders(p)
	main.truck.in_gas = 0.0
	main.truck.in_steer = 0.0
	main.truck.in_hand = 1.0
	await tick(90)


func run() -> void:
	await boot(3)
	main.set_process(false)
	var qm := Game.quests
	qm._next_radio = 1e9
	var base := main.world.place_of_kind("village")
	var a := OS.get_cmdline_user_args()
	qm.factory.rng.seed = a[2].to_int() if a.size() > 2 else 11
	for k in QuestFactory.KINDS:
		if a.size() > 1 and not k in a[1].split(","):
			continue
		for v in (5 if k in ["delivery", "trailer"] else 3):
			var q := qm.factory.make(k, base, v)
			if q == null:
				runner.check(false, "%s/%d lässt sich nicht erzeugen" % [k, v])
				continue
			var m0 := Game.money
			qm.start(q)
			await tick(30)
			var saved := false
			var stuck := 0
			while qm.active == q and stuck < (2 if q.step().t == "herd" else 14):
				var i := q.idx
				await _solve(q)
				if q.idx == i:
					stuck += 1
				elif not saved and q.idx > 0 and q.idx < q.steps.size():
					saved = true
					Game.save_game("user://test_%d.dat" % OS.get_process_id())
					var f: Dictionary = FileAccess.open("user://test_%d.dat" % OS.get_process_id(), FileAccess.READ).get_var()
					var q2 := Quest.from_dict((f.quest as Dictionary).active)
					if q2.idx != q.idx or q2.cargo != q.cargo or q2.entities.size() != q.entities.size():
						runner.check(false, "Speichern/Laden verändert den Auftrag")
			runner.check(not Game.journal.is_empty() and Game.journal[-1].title == q.title and Game.journal[-1].state in ["done", "late"], "Tagebuch vermerkt: %s" % q.title)
			runner.check(qm.active != q and Game.money > m0, "%s/%d %s: Lohn %d%s" % [k, v, q.title, Game.money - m0, "" if qm.active != q else " HÄNGT bei " + str(q.step().get("text"))])
			if qm.active == q:
				qm.abandon()
			for n in get_tree().get_nodes_in_group("leftover"):
				n.queue_free()
			await tick(3)
	# Laden mitten im Auftrag über den vollständigen Weg
	qm.start(qm.factory.make("winch", base, 0))
	var title := qm.active.title
	Game.save_game("user://test_%d.dat" % OS.get_process_id())
	var d := Game.read_save("user://test_%d.dat" % OS.get_process_id())
	qm.abandon()
	qm.restore(d.quest)
	runner.check(qm.active != null and qm.active.title == title and qm.nodes.size() == 1, "Spielstand stellt Auftrag samt Objekt wieder her")
	DirAccess.remove_absolute("user://test_%d.dat" % OS.get_process_id())
	qm.abandon()
	if (a.size() < 2 or "trailer" in a[1]):
		await _trailer_edge(qm.factory.make("trailer", base, 3))
	if (a.size() < 2 or "patrol" in a[1]):
		for v in 3:
			await _patrol_edge(qm.factory.make("patrol", base, v))
	Game.playing = false


## Speichern, laden: der Auftrag kommt aus der Datei zurück.
func _reload() -> void:
	var qm := Game.quests
	var f := "user://test_%d.dat" % OS.get_process_id()
	Game.save_game(f)
	var d := Game.read_save(f)
	DirAccess.remove_absolute(f)
	qm.abandon()
	for n in get_tree().get_nodes_in_group("leftover"):
		n.queue_free()   # nach echtem Laden ist die Welt frisch
	await tick(3)
	qm.restore(d.quest)
	await tick(30)


func _trailer_edge(q: Quest) -> void:
	var qm := Game.quests
	var t := main.truck
	qm.start(q)
	await _solve(q)
	runner.check(t.trailer != null and qm.active.idx == 1, "Anhänger angekuppelt")
	await _reload()
	runner.check(t.trailer != null and t.trailer.gap() < 0.02, "Laden: Anhänger hängt wieder dran (Spiel %.3f m)" % t.trailer.gap())
	# Anhänger umwerfen, aufrichten
	var tl := t.trailer
	var over := false
	for i in 360:
		over = over or tl.tipped()
		if not tl.tipped():
			tl.apply_torque(tl.global_basis.z * 22000.0)
		await tick()
	t.set_upright()
	await tick(240)
	runner.check(not tl.tipped() and tl.gap() < 0.02, "Aufrichten stellt das Gespann hin (vorher umgekippt: %s, jetzt Neigung %.2f, Spiel %.3f)" % [over, tl.global_basis.y.y, tl.gap()])
	runner.check(over, "Anhänger ließ sich umwerfen")
	qm.abandon()
	await tick(3)
	runner.check(t.trailer == null, "Abbrechen kuppelt ab")


func _patrol_edge(q: Quest) -> void:
	var qm := Game.quests
	qm.start(q)
	for i in 6:
		if qm.active == null or not qm.active.step().get("crew", false):
			await _solve(qm.active)
			await tick(3)
	await _solve(qm.active)
	await tick(3)
	var s := qm.active.step()
	runner.check(s.do[0][0] == "crew_in", "Festnahme erledigt: %s" % q.title)
	var p := qm.ent_pos(s.ent)
	await _reload()
	runner.check(qm.ent_pos(s.ent).distance_to(p) < 3.0 and qm._crew.size() == 2, "Laden nach Festnahme: Ziel %.1f m versetzt, %d Wildhüter draußen" % [qm.ent_pos(s.ent).distance_to(p), qm._crew.size()])
	for i in 2:
		if qm.active != null:
			await _solve(qm.active)
			await tick(3)
	runner.check(qm.active == null, "danach abgeschlossen")


func _solve(q: Quest) -> void:
	var qm := Game.quests
	var s := q.step()
	var t := main.truck
	match s.t:
		"search":
			await put(s.get("real", s.pos) as Vector3 + Vector3(0, 0, 25))
			await tick(20)
		"act", "photo":
			var p := qm.target_pos()
			if s.get("hitch", false):
				# Wie ein Spieler: umstellen, bis hinter dem Auto Platz ist
				for i in 16:
					var a := TAU * i / 8.0
					await put(p + Vector3(cos(a), 0, sin(a)) * 5.0, a * 2.0 + (0.8 if i > 7 else 0.0))
					if t.trailer_fits():
						break
			else:
				await put(p + Vector3(5 if s.t == "act" else 48, 0, 3))
			press("interact")
			await tick(int(120 * (float(s.get("dur", 0.0)) + 0.4)))
			press("interact", false)
			await tick(5)
		"calm":
			var p := qm.target_pos()
			await put(p + Vector3(0, 0, 22), 0.0)
			t.in_hand = 0.0
			for i in 2400:
				t.in_gas = clampf((6.0 - t.speed_kmh()) * 0.12, 0.0, 0.5) if WorldGen.flat_dist(t.global_position, p) > 9.5 else 0.0
				t.in_brake = 0.0 if t.in_gas > 0.0 or t.forward_speed() < 0.3 else 0.4
				await tick()
				if q.step() != s:
					break
		"chase":
			var car := qm.nodes[s.ent] as PoacherCar
			var o := car.global_position + car.global_basis.z * 22.0
			await put(o, car._yaw)
			t.in_hand = 0.0
			for i in 120 * 90:
				var c := car.global_position
				t.in_steer = steer_to(Vector2(c.x, c.z))
				var gap := WorldGen.flat_dist(t.global_position, c)
				t.in_gas = clampf((gap - 11.0) * 0.12, 0.0, 1.0)
				t.in_brake = clampf((9.0 - gap) * 0.2, 0.0, 1.0) if t.forward_speed() > 1.0 else 0.0
				await tick()
				if q.step() != s:
					print("      Jäger geben nach %d s auf, Abstand %.0f m" % [i / 120, gap])
					break
		"wait":
			await put(s.pos)
			for i in 120 * 60:
				await tick()
				if q.step() != s:
					print("      Wagen hält nach %d s, %.0f m vor der Sperre" % [i / 120, WorldGen.flat_dist(qm.ent_pos(s.ent), t.global_position)])
					break
		"pull":
			await _pull(q, s)
		"herd":
			await _herd(q, s)


func _pull(q: Quest, s: Dictionary) -> void:
	var qm := Game.quests
	var t := main.truck
	var o := qm.ent_pos(s.ent)
	# Seitlich der Piste bzw. am Rand des Schlammlochs aufstellen
	var dir := Vector3(1, 0, 0)
	if s.has("road"):
		var y: float = q.entities[0].yaw
		dir = Vector3(cos(y), 0, -sin(y))
	var from := o + dir * 20.0
	await put(from, atan2(dir.x, dir.z))
	t.winch.attach({"body": qm.nodes[s.ent], "pos": o + Vector3(0, 0.2, 0), "name": ""})
	t.winch.in_reel = 1.0
	for i in 3600:
		await tick()
		if q.step() != s:
			break
	t.winch.in_reel = 0.0
	t.winch.detach()


func _herd(q: Quest, s: Dictionary) -> void:
	var t := main.truck
	var c := Game.quests.ent_pos(s.ent)
	var away := (c - (s.pos as Vector3)).normalized()
	await put(c + away * 24.0, atan2(away.x, away.z))
	t.in_hand = 0.0
	for i in 120 * 200:
		c = Game.quests.ent_pos(s.ent)
		away = c - (s.pos as Vector3)
		away.y = 0
		var g := c + away.normalized() * 9.0
		t.in_steer = steer_to(Vector2(g.x, g.z))
		t.in_gas = clampf((9.0 - t.speed_kmh()) * 0.15, 0.0, 0.6)
		await tick()
		if i % 3600 == 3599:
			print("      Herde: noch %.0f m, Auto %.0f m entfernt, %.0f km/h, Neigung %.2f, bei %s" % [WorldGen.flat_dist(c, s.pos), WorldGen.flat_dist(c, t.global_position), t.speed_kmh(), t.global_basis.y.y, c])
		if q.step() != s:
			print("      Herde nach %d s am Ziel" % (i / 120))
			break
