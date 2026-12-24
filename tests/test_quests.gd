extends "res://tests/test_game.gd"
## Spielt jeden Auftragstyp in allen Varianten durch. Lange Wege werden übersprungen,
## Winde, Annäherung und Treiben laufen über die echte Physik.
## Lange Arten lassen sich teilen: "safari/0,safari/1" spielt nur diese Varianten.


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
	# Viertes Argument: ein anderes Fahrzeug, dann werden Unmögliche nur gezählt
	var barred: Array[String] = []
	if a.size() > 3:
		Game.cars[a[3]] = {}
		main.truck.become(a[3])
		main.truck.fuel = main.truck.tank_size()
	for k in QuestFactory.KINDS:
		var only := Array(a[1].split(",")).filter(func(x: String) -> bool: return x.begins_with(k + "/")) if a.size() > 1 else []
		if a.size() > 1 and not k in a[1].split(",") and only.is_empty() and a[1] != "alle":
			continue
		for v in ({"delivery": 5, "trailer": 5, "medicine": 4, "search": 1, "passenger": 2, "offroad": 8} as Dictionary).get(k, 3):
			var q := qm.factory.make(k, base, v)
			if q == null:
				runner.check(false, "%s/%d lässt sich nicht erzeugen" % [k, v])
				continue
			if not only.is_empty() and not "%s/%d" % [k, v] in only:
				continue
			var no := qm.why_not(q)
			if no != "":
				barred.append("%s/%d" % [k, v])
				runner.check(a.size() > 3 and a[3] != "gelaende" and no.begins_with("Geht mit dem"), "%s/%d gesperrt: %s" % [k, v, no])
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
					print("      hängt: %.1f m vom Ziel, %.1f km/h, Hinweis %s" % [WorldGen.flat_dist(main.truck.global_position, qm.target_pos(q)), main.truck.speed_kmh(), q.prompt])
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
	if a.size() > 3:
		print("   gesperrt: ", barred)
		Game.playing = false
		return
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
	if (a.size() < 2 or "festnahme" in a[1]):
		for v in 3:
			if a.size() > 1 and "festnahme/" in a[1] and not "festnahme/%d" % v in a[1]:
				continue
			await _patrol_edge(qm.factory.make("patrol", base, v))
	if (a.size() < 2 or "jagd" in a[1]):
		await _chase_edge(base, true)
		await _chase_edge(base, false)
	if (a.size() < 2 or "project" in a[1]):
		await _village_well()
		_boards(base)
	if (a.size() < 2 or "kombi" in a[1]):
		await _combo(base)
	if (a.size() < 2 or "garage" in a[1]):
		await _garage(base)
	if (a.size() < 2 or "scheu" in a[1]):
		await _shy(base)
	if (a.size() < 2 or "schule" in a[1]):
		await _lessons()
	if (a.size() < 2 or "stellen" in a[1]):
		await _spots(a[1])
	if (a.size() < 2 or "wendung" in a[1]):
		await _twists(base)
	if (a.size() < 2 or "sterne" in a[1]):
		await _stars(base)
	if (a.size() < 2 or "gebiet" in a[1]):
		await _areas(base)
	Game.playing = false


## Fährt wirklich hin: Tempo und Gas begrenzt. Liefert, ob das Ziel erreicht wurde.
func drive_to(p: Vector3, near: float, kmh: float, gas: float, secs: float, brake := true) -> bool:
	var t := main.truck
	t.in_hand = 0.0
	for i in int(120 * secs):
		t.in_steer = steer_to(Vector2(p.x, p.z))
		var v := t.forward_speed() * 3.6
		t.in_gas = clampf((kmh - v) * 0.15, 0.0, gas) if kmh > 0.0 else 0.0
		t.in_brake = 0.4 if brake and v > kmh + 3.0 else 0.0
		await tick()
		if WorldGen.flat_dist(t.global_position, p) < near:
			t.in_gas = 0.0
			return true
	t.in_gas = 0.0
	return false


func gear_up(mode: int, lock: int) -> void:
	main.truck.dt_train.mode = mode as Drivetrain.Mode
	main.truck.dt_train.lock = lock


## Alle vier Übungen mit echter Fahrt, nur die Anreise wird übersprungen
func _lessons() -> void:
	var qm := Game.quests
	var t := main.truck
	var garage := main.world.place_of_kind("garage")
	for n in 4:
		gear_up(1, 0)
		var q := qm.factory.make("school", garage, n)
		runner.check(q != null and qm.why_not(q) == "" and q.bonus.is_empty(), "Übung %d: %s" % [n + 1, q.title])
		var m0 := Game.money
		qm.start(q)
		var log := PackedStringArray()
		while q in qm.running and log.size() < 8:
			var s := q.step()
			var i := q.idx
			var p: Vector3 = s.get("pos", Vector3.ZERO)
			if s.t == "pull":
				await tick(30)
				t.in_hand = 1.0
				t.winch.in_reel = 1.0
				for k in 120 * 60:
					await tick()
					if q.step() != s:
						break
				t.winch.in_reel = 0.0
				t.winch.detach()
			elif s.get("tow", false):
				var o := qm.ent_pos("obj", q)
				var d := o - t.global_position
				await put(t.global_position, atan2(-d.x, -d.z))
				var c := t.winch.find_candidate()
				runner.check(not c.is_empty() and c.body != null, "Haken findet das Auto (%s)" % c.get("name", "nichts"))
				t.winch.attach(c)
				await tick(10)
			elif s.has("hook") and s.hook:
				t.winch.attach(t.winch.find_candidate())
				await tick(10)
			elif s.has("hook"):
				t.winch.detach()
				await tick(10)
			elif s.has("far"):
				t.in_hand = 0.0
				t.winch.in_reel = 1.0
				for k in 120 * 60:
					t.in_gas = 0.25
					await tick()
					if q.step() != s:
						break
				t.winch.in_reel = 0.0
				t.in_gas = 0.0
			elif i == 0:
				var up := (q.steps[2].pos as Vector3) - p if n < 2 else -Vector3(p.x - garage.pos.x, 0, p.z - garage.pos.z)
				if n == 2:
					up = Vector3(0, 0, -1)
				if n == 3:
					up = qm.ent_pos("obj", q) - p
				await put(p, atan2(-up.x, -up.z))
			elif s.has("lock") and (s.has("mode") or int(s.lock) == 0):
				runner.check(qm.prompt != "", "Hinweis: %s" % qm.prompt)
				gear_up(2 if s.has("mode") else t.dt_train.mode, int(s.lock))
				await tick(10)
			elif n == 0 and i == 3:
				var d := p - t.global_position
				await put(t.global_position, atan2(-d.x, -d.z))
				await drive_to(p, 4.0, 5.0, 0.2, 40.0, false)
			else:
				await drive_to(p, 4.0, 9.0, 0.5, 40.0)
			log.append("%s%s" % [s.t, "" if q.idx > i or not q in qm.running else " HÄNGT (%s)" % s.text])
			if q in qm.running and q.idx == i:
				break
		runner.check(not q in qm.running and Game.money == m0 + 40, "Übung %d geschafft: %s" % [n + 1, ", ".join(log)])
		if q in qm.running:
			qm.abandon(q)
		for x in get_tree().get_nodes_in_group("leftover"):
			x.queue_free()
		await tick(3)
	var again := qm.factory.make("school", garage, 0)
	var m1 := Game.money
	qm.start(again)
	qm._finish(again)
	runner.check(Game.money == m1 and Stars.total() == 0, "Wiederholen geht, bringt aber kein Geld")
	gear_up(1, 0)


## Echte Schlüsselstellen: falsche Technik bleibt hängen, richtige kommt durch, die Winde hilft immer
func _spots(part: String) -> void:
	var t := main.truck
	var coach: Coach = main.hud.find_children("*", "Coach", true, false)[0]
	for kind: String in ["mud", "sand", "hill"]:
		if "_" in part and not kind in part:
			continue
		var bad := 0
		var good := 0
		var out := 0
		var n := 0
		var tips := {}
		for tr in main.world.trials.filter(func(x: Dictionary) -> bool: return x.kind == kind).slice(0, 5):
			n += 1
			var r: float = tr.r
			var dir: Vector3
			var from: Vector3
			var to: Vector3
			if kind == "hill":
				from = tr.foot
				to = tr.top
			else:
				# Die flachste Durchfahrt nehmen
				var best := INF
				for i in 6:
					var d := Vector3(cos(PI * i / 6.0), 0, sin(PI * i / 6.0))
					var h := absf(main.world.height_at(tr.pos.x + d.x * r, tr.pos.z + d.z * r) - main.world.height_at(tr.pos.x - d.x * r, tr.pos.z - d.z * r))
					if h < best:
						best = h
						from = tr.pos - d * (r + 2.0)
						to = tr.pos + d * (r + 2.0)
			dir = to - from
			var yaw := atan2(-dir.x, -dir.z)
			for good_way: bool in [false, true]:
				gear_up(2 if good_way else 1, 2 if good_way else 0)
				await put(from, yaw)
				coach.last = ""
				var ok := false
				t.in_hand = 0.0
				for i in 120 * 34:
					t.in_steer = steer_to(Vector2(to.x, to.z))
					t.in_gas = (clampf((9.0 - t.forward_speed() * 3.6) * 0.15, 0.0, 0.5) if good_way else 0.9)
					coach.watch(1.0 / 120.0)
					coach._quiet -= 1.0 / 120.0
					await tick()
					if WorldGen.flat_dist(t.global_position, to) < 4.5:
						ok = true
						break
					if not good_way and i > 120 * 9 and t.speed_kmh() < 1.0 and coach.last != "":
						break
				print("      %s %d r %.0f %s: %s, noch %.0f m, Tiefe %.1f, Neigung %.0f/%.0f Grad, eingegraben %.1f, %s" % [kind, tr.id, r, "richtig" if good_way else "falsch", "durch" if ok else "hängt", WorldGen.flat_dist(t.global_position, to), tr.depth, rad_to_deg(asin(-t.global_basis.z.y)), rad_to_deg(asin(t.global_basis.x.y)), t.wheels[2].dug, coach.last])
				if good_way:
					good += 1 if ok else 0
				else:
					bad += 1 if ok else 0
					tips[coach.last] = true
			if kind != "hill":
				# Mitten hinein, Heckantrieb, irgendeine Richtung: Mit Seil und etwas Gas wieder heraus
				gear_up(1, 0)
				await put(tr.pos, float(n) * 1.7)
				t.in_hand = 0.0
				var c := t.winch.find_candidate()
				if not c.is_empty():
					t.winch.attach(c)
					t.winch.in_reel = 1.0
					for i in 120 * 45:
						t.in_gas = 0.3
						await tick()
						if WorldGen.flat_dist(t.global_position, tr.pos) > r * 0.85:
							out += 1
							break
					print("      Winde %d: %.0f von %.0f m, Zug %.0f, Seil %.1f" % [tr.id, WorldGen.flat_dist(t.global_position, tr.pos), r * 0.85, t.winch.tension, t.winch.length])
					t.winch.in_reel = 0.0
					t.winch.detach()
		print("      ", tips.keys())
		runner.check(good >= n - 1, "%s: mit 4L, Sperren und wenig Gas %d von %d" % [Trials.NAMES[kind], good, n])
		runner.check(bad <= n / 2, "%s: mit offenen Sperren und Vollgas nur %d von %d" % [Trials.NAMES[kind], bad, n])
		if kind != "hill":
			runner.check(out == n, "%s: Winde befreit %d von %d" % [Trials.NAMES[kind], out, n])
	gear_up(1, 0)


func _twists(base: Dictionary) -> void:
	var qm := Game.quests
	Game.done_count = 6
	qm.salts["intro"] = 3
	for k: String in ["log", "help", "cattle", "change"]:
		var q: Quest
		for v in 5:
			# ein Ziel, das weit genug weg ist
			qm.factory.dest = main.world.places[-1 - v]
			q = qm.factory.make("delivery", base, 0)
			if WorldGen.flat_dist(main.world.places[-1 - v].pos, base.pos) > 900.0 and main.world.places[-1 - v].id != base.id:
				break
		qm.factory.dest = {}
		qm.start(q)
		q.twist = {}
		Twists.plan(q, k)
		await _solve(q)
		q.twist["t"] = 100.0
		await tick(10)
		var m0 := Game.money
		if k == "change":
			var was := q.title
			var goal := qm.target_pos(q)
			runner.check(qm.radio != null, "Funk: %s" % (qm.radio.text if qm.radio != null else "nichts"))
			press("interact")
			await tick(4)
			press("interact", false)
			await tick(4)
			runner.check(qm.target_pos(q) != goal and q.title != was, "Neues Ziel: %s -> %s, %d Münzen" % [was, q.title, q.reward])
			var d := Quest.from_dict(q.to_dict())
			runner.check(d.title == q.title and d.reward == q.reward, "Planänderung bleibt gespeichert")
		else:
			runner.check(int(q.twist.state) == 1 and q.nodes.has("tw"), "Wendung %s steht an der Piste" % k)
			var p := qm.ent_pos("tw", q)
			runner.check(main.world.road_dist(p.x, p.z) < 14.0 and WorldGen.flat_dist(p, main.truck.global_position) > 120.0, "%.0f m voraus" % WorldGen.flat_dist(p, main.truck.global_position))
			await _reload()
			q = qm.active
			runner.check(int(q.twist.state) == 1 and q.nodes.has("tw"), "Übersteht Speichern und Laden")
			if k == "help":
				await put(p + Vector3(6, 0, 4))
				press("interact")
				await tick(120 * 4)
				press("interact", false)
				runner.check(Game.money == m0 + Twists.HELP_PAY and int(q.twist.state) == 2 and q.idx == 1, "Starthilfe bezahlt, der Auftrag läuft weiter")
			elif k == "log":
				var o := q.nodes["tw"] as RigidBody3D
				var side := o.global_basis.x * 9.0
				o.global_position += side
				await tick(10)
				runner.check(Game.money == m0 + Twists.LOG_PAY, "Piste geräumt und bezahlt")
			else:
				await put(p + Vector3(20, 0, 0))
				await put(p + Vector3(150, 0, 0))
				await tick(10)
				runner.check(int(q.twist.state) == 2, "Rinder hinter uns")
		m0 = Game.money
		await _solve(q)
		runner.check(not q in qm.running and Game.money > m0, "Auftrag danach abgeschlossen")
		if q in qm.running:
			qm.abandon(q)
		for x in get_tree().get_nodes_in_group("leftover"):
			x.queue_free()
		await tick(3)


func _stars(base: Dictionary) -> void:
	var qm := Game.quests
	Game.journal.clear()
	qm.salts.erase("stars")
	Game.journal.append({"state": "done"})
	Game.journal.append({"state": "aborted"})
	runner.check(Stars.total() == 1, "Alte Spielstände: ein Stern je erledigtem Auftrag")
	Game.journal.clear()
	var none := PackedStringArray()
	for k in QuestFactory.KINDS:
		for v in 3:
			var q := qm.factory.make(k, base, v)
			if q != null and (Stars.text(q) == "" or q.level < 1):
				none.append(k)
	runner.check(none.is_empty(), "Jeder Auftrag hat ein Bonusziel %s" % none)
	# Drei Sterne, dann mit verpasster Zeit und Schaden nur einer
	for good: bool in [true, false]:
		qm.salts["stars"] = 0
		var q := qm.factory.make("breakdown", base, 0)
		Stars.grade(q, "time")
		q.reward = 100
		var m0 := Game.money
		qm.start(q)
		var limit := float(q.bonus.v)
		if not good:
			q.run["t"] = limit + 1.0
			q.run["hurt"] = 30.0
		q.set_meta("q", 1.0)
		qm._finish(q)
		runner.check(Stars.total() == (3 if good else 1) and Game.money - m0 == (120 if good else 100), "%d Sterne, Lohn %d (Zielzeit %s)" % [Stars.total(), Game.money - m0, Stars.clock(limit)])
	var tiers := {}
	for n: int in [0, 5, 12, 25]:
		qm.salts["stars"] = n
		qm.factory.tier = Stars.tier()
		var top := 0
		for i in 60:
			var q := qm.factory.make("offroad", base)
			top = maxi(top, q.level if q != null else 0)
			tiers[n] = top
	runner.check(tiers[0] <= 2 and tiers[12] == 3, "Schwere Aufträge erst mit Sternen: %s" % tiers)
	# Vermessung: Punkte in freier Reihenfolge, zuerst der letzte
	var q := qm.factory.make("offroad", base, 3)
	qm.start(q)
	await put(q.step().pts[2])
	await tick(420)
	runner.check(q.step().done == [2], "Dritter Punkt zuerst vermessen %s" % [q.step().get("done")])
	await _reload()
	runner.check(qm.active.step().done == [2] and qm.active.bonus == q.bonus, "Fortschritt bleibt gespeichert")
	qm.abandon()


## Was gesucht werden muss, liegt im Gebiet, aber nie dort, wo Karte und Kompass hinzeigen
func _areas(base: Dictionary) -> void:
	var qm := Game.quests
	var seen := {}
	var bad := PackedStringArray()
	for k: String in ["winch", "breakdown", "animal", "patrol", "search", "safari"]:
		for i in 24:
			var q := qm.factory.make(k, base, i % 3)
			if q == null:
				continue
			for s: Dictionary in q.steps:
				if float(s.get("area", 0.0)) <= 0.0:
					continue
				var real: Vector3 = s.real if s.has("real") else main.world.herd_spots[s.herd].pos
				var off := WorldGen.flat_dist(real, s.pos)
				seen[k] = int(seen.get(k, 0)) + 1
				if off > float(s.area) * 0.75 or off < float(s.area) * 0.25:
					bad.append("%s %.0f/%.0f" % [k, off, s.area])
	runner.check(bad.is_empty() and seen.size() == 6, "Suchgebiete stimmen: %s %s" % [seen, bad])
	var w := qm.factory.make("winch", base, 0)
	qm.start(w)
	runner.check(qm.area_of(w) == 0.0, "Die blockierte Piste ist genau bekannt")
	qm.abandon()
	# Panne: Anzeige verrät nichts, bis das Auto gefunden ist
	var q := qm.factory.make("breakdown", base, 0)
	qm.start(q)
	await _solve(q)
	var s := q.step()
	var real: Vector3 = s.real
	runner.check(s.t == "search" and qm.goal_pos(q) == s.pos and WorldGen.flat_dist(qm.goal_pos(q), real) > 40.0, "Kompass zeigt auf das Gebiet, nicht auf das Auto")
	var away := (s.pos as Vector3) - real
	away.y = 0.0
	await put((s.pos as Vector3) + away.normalized() * float(s.area) * 0.5)
	runner.check(qm.inside(q) and q.idx == 1, "Im Gebiet, aber noch nicht gefunden")
	s["seek"] = 89.9
	await tick(60)
	runner.check(is_equal_approx(float(s.area), 80.0) and WorldGen.flat_dist(s.pos, real) < float(s.area), "Nach langer Suche wird das Gebiet kleiner und stimmt noch")
	await _solve(q)
	runner.check(q.idx == 2 and qm.area_of(q) == 0.0 and WorldGen.flat_dist(qm.goal_pos(q), real) < 5.0, "Gefunden: jetzt ist die Stelle markiert")
	qm.abandon()
	# Safari: erst suchen, dann heranschleichen; übersteht Speichern und Laden
	q = qm.factory.make("safari", base, 0)
	qm.start(q)
	await _solve(q)
	s = q.step()
	var h := qm._herd(s.herd)
	runner.check(qm.area_of(q) > 0.0 and qm.step_text(q) == s.look, "Safari beginnt mit Suchen: %s" % qm.step_text(q))
	await put(h.center() + Vector3(140, 0, 0))
	runner.check(h.nearest(main.truck.global_position) < 110.0 or qm.area_of(q) > 0.0 and qm.prompt == "", "Kein Meterhinweis, solange nichts zu sehen ist")
	await put(h.center() + Vector3(85, 0, 0))
	runner.check(qm.area_of(q) == 0.0 and qm.step_text(q) == s.text and qm.prompt != "", "Herde entdeckt: %s" % qm.prompt)
	runner.check(qm.area_of(Quest.from_dict(q.to_dict())) == 0.0, "Der Fund bleibt gespeichert")
	qm.abandon()
	# Zu laut am Lager: Es zieht um und muss neu gesucht werden
	q = qm.factory.make("patrol", base, 0)
	qm.start(q)
	while q.step().t != "calm":
		qm._advance(q)
	await tick(5)
	s = q.step()
	var camp := q.nodes[s.ent] as Node3D
	var was := camp.global_position
	q.stress = 2.0
	qm._step(q, 0.01)
	var moved := WorldGen.flat_dist(camp.global_position, was)
	runner.check(moved > 1.0 and qm.area_of(q) == 160.0 and WorldGen.flat_dist(qm.goal_pos(q), camp.global_position) < 111.0 and WorldGen.flat_dist(qm.goal_pos(q), camp.global_position) > 49.0, "Verlegtes Lager wird wieder zum Suchgebiet (%.0f m weiter)" % moved)
	await put(camp.global_position + Vector3(60, 0, 0))
	runner.check(qm.area_of(q) == 0.0, "Lager wiedergefunden")
	qm.abandon()


## Fahrgast, Ladung und Anhänger zusammen, aber nichts davon doppelt
func _combo(base: Dictionary) -> void:
	var qm := Game.quests
	var t := main.truck
	qm.salts = {"intro": 3}
	Game.done_count = 5
	Game.journal.clear()
	qm.factory.rng.seed = 4
	var goal := main.world.places[1] if int(base.id) != 1 else main.world.places[2]
	qm.factory.dest = goal
	var a := qm.factory.make("passenger", base, 0)
	var b := qm.factory.make("delivery", base, 0)
	var c := qm.factory.make("trailer", base, 0)
	qm.factory.dest = {}
	runner.check(a.slots() == ["seat"] and b.slots() == ["bed"] and c.slots() == ["hitch"], "Plätze: %s %s %s" % [a.slots(), b.slots(), c.slots()])
	qm.start(a)
	runner.check(qm.why_not(qm.factory.make("passenger", base, 1)) != "" and qm.why_not(qm.factory.make("safari", base, 0)) != "", "Zweimal Fahrgäste geht nicht: %s" % qm.why_not(qm.factory.make("passenger", base, 1)))
	runner.check(qm.why_not(b) == "" and qm.why_not(c) == "", "Ladung und Anhänger passen dazu")
	runner.check(qm.why_not(qm.factory.make("patrol", base, 0)) != "", "Der Wildhüter-Einsatz braucht das leere Auto")
	var offers := qm.offers_for(base)
	runner.check(offers[0].extra == "mate" and qm.goal_of(offers[0]).id == qm.goal_of(a).id and qm.why_not(offers[0]) == "", "Am Brett hängt Passendes zum selben Ziel: %s" % offers[0].title)
	qm.start(b)
	runner.check(qm.why_not(qm.factory.make("delivery", base, 1)) != "", "Zweite Ladung geht nicht")
	var third := c if c.steps[1].pos != Vector3.ZERO else null
	qm.start(third)
	runner.check(qm.running.size() == 3 and a.combo and b.combo and c.combo, "Drei Aufträge laufen")
	# Alle drei im selben Hof einladen, nacheinander mit der Taste
	for i in 6:
		if c.idx == 1 and a.idx == 1 and b.idx == 1:
			break
		var open := [c, a, b].filter(func(q: Quest) -> bool: return q.idx == 0)
		qm.pin(open[0])
		await _solve(open[0])
	runner.check(a.idx == 1 and b.idx == 1 and c.idx == 1 and t.trailer != null, "Alles an Bord (%d %d %d)" % [a.idx, b.idx, c.idx])
	runner.check(is_equal_approx(t.extra_mass, float(a.cargo.mass) + float(b.cargo.mass)), "Gewicht zählt zusammen: %.0f kg" % t.extra_mass)
	runner.check(qm.why_not(qm.factory.make("winch", base, 0)) != "", "Mehr als drei nicht: %s" % qm.why_not(qm.factory.make("winch", base, 0)))
	var f := "user://test_%d.dat" % OS.get_process_id()
	Game.save_game(f)
	var d := Game.read_save(f)
	DirAccess.remove_absolute(f)
	while qm.active != null:
		qm.abandon()
	runner.check(t.trailer == null and t.extra_mass == 0.0, "Abbrechen räumt das Auto")
	await tick(3)
	qm.restore(d.quest)
	await tick(30)
	runner.check(qm.running.size() == 3 and t.trailer != null and t.extra_mass > 300.0, "Laden stellt alle drei wieder her")
	Game.journal.clear()
	var was := qm.active
	qm.next_goal()
	runner.check(qm.active != was, "Zielwechsel")
	var money := Game.money
	for i in 12:
		if qm.active == null:
			break
		await _solve(qm.active)
	runner.check(qm.running.is_empty() and Game.journal.size() == 3 and Game.money > money and t.trailer == null and t.extra_mass == 0.0, "Alle drei abgeliefert, %d Münzen" % (Game.money - money))
	var total := 0
	for e in Game.journal:
		total += int(e.pay)
	runner.check(Game.money - money == total and Game.journal.any(func(e: Dictionary) -> bool: return int(e.pay) > int(e.reward)), "Zuschlag ausgezahlt")
	# Das Brett behält die übrigen Aufträge, bis die genommenen erledigt sind
	Game.clock = 10.0
	var board := qm.offers_for(base)
	var keep := board.filter(func(q: Quest) -> bool: return q.extra == "board")
	var first: Quest = keep[0]
	qm.start(first)
	var now := qm.offers_for(base)
	runner.check(keep.slice(1).all(func(q: Quest) -> bool: return now.any(func(x: Quest) -> bool: return x.title == q.title)) and not now.any(func(x: Quest) -> bool: return x.title == first.title), "Die anderen Aufträge bleiben hängen")
	qm.abandon()


## Mit Schwung an die Tiere: Sie laufen weg, die Laune sinkt, es geht aber weiter
func _shy(base: Dictionary) -> void:
	var qm := Game.quests
	var q := qm.factory.make("safari", base, 0)
	qm.start(q)
	await _solve(q)
	var h := qm._herd(q.step().herd)
	# Steht etwas im Weg, aus einer anderen Richtung noch einmal
	for k in 4:
		if float(q.cargo.q) < 0.9:
			break
		var out := Vector3(sin(TAU * k / 4.0), 0, cos(TAU * k / 4.0))
		await put(h.center() + out * 90.0, atan2(out.x, out.z))
		main.truck.in_hand = 0.0
		for i in 120 * 6:
			main.truck.in_gas = 0.8
			var c := h.center()
			main.truck.in_steer = steer_to(Vector2(c.x, c.z))
			await tick()
			if i % 120 == 0:
				print("      %d s: %.0f m, %.0f km/h, Steigung %.2f, Zustand %.1f, %.0f kg, %s" % [i / 120, h.nearest(main.truck.global_position), main.truck.speed_kmh(), -main.truck.global_basis.z.y, main.truck.condition, main.truck.mass, qm.prompt])
			if float(q.cargo.q) < 0.9:
				break
	main.truck.in_gas = 0.0
	runner.check(float(q.cargo.q) < 0.9 and float(q.cargo.q) > 0.6 and q.idx == 1, "Aufgescheucht: Stimmung %.2f, der Fotostopp bleibt offen" % float(q.cargo.q))
	await put(main.world.places[0].pos)
	await tick(900)
	await _solve(q)
	runner.check(q.idx == 2, "Danach klappt es noch")
	qm.abandon()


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


## Den Jägern den Weg versperren oder sie ziehen lassen
func _chase_edge(base: Dictionary, block: bool) -> void:
	var qm := Game.quests
	var t := main.truck
	var q := qm.factory.make("patrol", base, 1)
	qm.start(q)
	await _solve(q)
	var car := qm.nodes["car"] as PoacherCar
	await put(car.global_position + car.global_basis.z * 60.0, car._yaw)
	var full := q.reward
	if block:
		qm.hold = 0.35
		for i in 600:
			await tick()
			if car.v > 9.0:
				break
		var p := car.global_position - car.global_basis.z * 26.0
		t.reset_to(main.world.ground(p.x, p.z), car._yaw + PI * 0.5)
		t.in_hand = 1.0
	var near := INF
	for i in 120 * 90:
		await tick()
		near = minf(near, WorldGen.flat_dist(t.global_position, car.global_position))
		if q.step().t != "chase":
			break
	if block:
		runner.check(car.given_up and q.reward == full and near > 3.0, "Weg versperrt: Sie halten %.1f m vor dem Wagen und geben auf" % near)
	else:
		runner.check(car.given_up and q.reward < full and q.step().t == "act", "Abgehängt: weiter mit weniger Lohn (%d statt %d), %.0f m, Stand %.2f, %.0f km/h, am Ende %s" % [q.reward, full, WorldGen.flat_dist(t.global_position, car.global_position), qm.hold, car.v * 3.6, car.at_end()])
	qm.abandon()
	for n in get_tree().get_nodes_in_group("leftover"):
		n.queue_free()
	await tick(3)


## Letzte Baustufe des Brunnens, Fest und Speichern
func _village_well() -> void:
	var qm := Game.quests
	var pr := qm.project()
	runner.check(pr.get("stage", -1) == 3, "Nach drei Lieferungen fehlt nur noch die Spende (%s)" % pr)
	var st: Settlement
	for s in main._settlements:
		if int(s.info.id) == int(pr.id):
			st = s
	runner.check(st.pump != null and st.pump.stage == 3 and st.clearance(st.pump_pos + Vector3(0, 0, 3.4)) >= 0.0, "Der Turm steht im Dorf")
	Game.money = 100
	qm.donate()
	runner.check(Game.money == 100 and not qm.has_well(pr.id), "Ohne Geld keine Spende")
	Game.money = 400
	Game.clock = 11.0
	await put(st.pump_pos + Vector3(9, 0, 9))
	qm.donate()
	await tick(60)
	runner.check(Game.money == 400 - WindPump.COST and qm.has_well(pr.id) and st.pump.stage == 4, "Brunnen fertig")
	runner.check(st.life._fire == Vector3.INF or st.life._part == VillageLife.EVENING, "Das Dorf feiert am Tag")
	runner.check(qm.project().get("id", -1) != pr.id, "Danach ist das nächste Dorf dran: %s" % qm.project())
	var f := "user://test_%d.dat" % OS.get_process_id()
	Game.save_game(f)
	var d := Game.read_save(f)
	DirAccess.remove_absolute(f)
	qm.salts = {}
	qm.restore(d.quest)
	runner.check(qm.has_well(pr.id), "Brunnen bleibt im Spielstand")
	qm.restore({})
	runner.check(qm.project().stage == 0, "Alter Spielstand ohne Brunnen lädt")


## Das Brett ohne die Aufträge der Hauptgeschichte
func side(p: Dictionary) -> Array[Quest]:
	return Game.quests.offers_for(p).filter(func(q: Quest) -> bool: return q.kind != "main")


func _boards(base: Dictionary) -> void:
	var qm := Game.quests
	Game.done_count = 0
	Game.clock = 10.0
	qm.salts = {}
	for n in 3:
		var q := qm.offers_for(base)[0]
		runner.check(q.kind == ["delivery", "winch", "trailer"][n] and qm.intro() == n, "Einstieg %d: %s" % [n + 1, q.title])
		qm.start(q)
		qm.abandon()
		runner.check(qm.intro() == n, "abgebrochen: bleibt am Brett")
		qm.start(qm.offers_for(base)[0])
		qm._finish()
	var day := qm.offers_for(base)
	runner.check(qm.intro() == 3 and not day.any(func(q: Quest) -> bool: return q.kind == "search"), "Nach dem Einstieg: %s" % [day.map(func(q: Quest) -> String: return q.title)])
	Game.day += 1
	runner.check(qm.offers_for(base) != day, "Am nächsten Tag hängt anderes am Brett")
	Game.clock = 19.0
	var night := side(base)
	runner.check(night[0].kind == "search", "Abends wird jemand vermisst: %s" % night[0].text)
	qm.start(night[0])
	qm.abandon()
	runner.check(side(base)[0].kind != "search", "Je Abend nur einmal")
	var board := qm.offers_for(base)
	var r := qm.factory.make("breakdown", base)
	qm.start(r)
	qm.abandon()
	runner.check(qm.offers_for(base) == board, "Ein Funkauftrag lässt das Brett in Ruhe")
	var q := qm.factory.make("delivery", base, 0)
	var was := qm.pay_of(q)
	Game.upgrades = ["rack"]
	runner.check(qm.pay_of(q) == int(was * 1.25), "Dachträger zählt sofort")
	Game.upgrades = []
	# Rinder bleiben stehen, solange man daneben ist
	qm.start(qm.factory.make("animal", base, 2))
	var h: Herd = qm.nodes["herd"]
	main.truck.reset_to(h.center() + Vector3(30, 1, 0), 0.0)
	qm._finish()
	qm._process(0.01)
	runner.check(not h.is_queued_for_deletion(), "Rinder verschwinden nicht vor den Augen")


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
	runner.check(qm.ent_pos(s.ent).distance_to(p) < 3.0 and qm.arrest != null and qm.arrest.rangers.size() == 2, "Laden nach Festnahme: Ziel %.1f m versetzt, %d Wildhüter draußen" % [qm.ent_pos(s.ent).distance_to(p), qm.arrest.rangers.size() if qm.arrest != null else 0])
	for i in 2:
		if qm.active != null:
			await _solve(qm.active)
			await tick(3)
	runner.check(qm.active == null, "danach abgeschlossen")


## Warten, bis alle ein- oder ausgestiegen sind
func _settle(q: Quest) -> void:
	var qm := Game.quests
	if not qm.boarding():
		return
	var i := 0
	while qm.boarding() and i < 120 * 25:
		await tick()
		i += 1
	print("      ein- oder ausgestiegen nach %.1f s" % (i / 120.0))
	runner.check(i < 120 * 19, "Niemand bleibt vor der Tür hängen")
	await tick(60)
	runner.check(not main.truck.held, "Der Wagen ist danach wieder frei")


func _solve(q: Quest) -> void:
	var qm := Game.quests
	var s := q.step()
	var t := main.truck
	match s.t:
		"search":
			await put(s.get("real", s.pos) as Vector3 + Vector3(0, 0, 25))
			await tick(20)
		"act" when s.get("crew", false) or qm.arrest != null:
			if WorldGen.flat_dist(t.global_position, qm.target_pos()) > 20.0 or qm.arrest == null:
				await put(qm.target_pos() + Vector3(9, 0, 6), 0.5)
			press("interact")
			await tick(10)
			press("interact", false)
			for i in 120 * 50:
				await tick()
				if q.step() != s:
					print("      %s: nach %d s" % ["festgenommen" if s.get("crew", false) else "alle eingestiegen", i / 120])
					break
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
				await put(p + Vector3(4 if s.t == "act" else 48, 0, 2.5))
			press("interact")
			await tick(int(120 * (float(s.get("dur", 0.0)) + 0.4)))
			press("interact", false)
			await tick(5)
			await _settle(q)
		"skill":
			await put(s.pos)
			await tick(10)
		"tour":
			await put(qm.target_pos(q))
			await tick(400)
		"shoot":
			# Wie ein Spieler: Tempo nach Anzeige, bis der Wagen nah genug steht
			var h := qm._herd(s.herd)
			var from := h.center() + Vector3(0, 0, 120)
			for i in 12:
				var o := h.center() + Vector3(sin(TAU * i / 12.0), 0, cos(TAU * i / 12.0)) * 95.0
				if main.world.reachable(o) and main.world.slope_at(o.x, o.z) < 0.12 and main.world.surface_at(o.x, o.z) != WorldGen.Surf.WATER:
					from = o
					break
			var to := h.center() - from
			await put(from, atan2(-to.x, -to.z))
			await tick(240)
			t.in_hand = 0.0
			var q0 := float(q.cargo.q)
			for i in 120 * 55:
				var d := h.nearest(t.global_position)
				var c := h.center()
				t.in_steer = steer_to(Vector2(c.x, c.z))
				var want := minf(h.top_speed(d) * 0.7, 16.0) if d > float(s.r) - 6.0 else 0.0
				t.in_gas = clampf((want - t.speed_kmh()) * 0.12, 0.0, 0.5) if want > 1.0 else 0.0
				t.in_brake = 0.5 if t.speed_kmh() > want + 2.0 and t.forward_speed() > 0.3 else 0.0
				await tick()
				if q.step() != s:
					print("      Fotos nach %d s aus %.0f m, Stimmung %.2f -> %.2f, Lohn %d" % [i / 120, d, q0, float(q.cargo.q), q.reward])
					break
			t.in_gas = 0.0
			t.in_brake = 0.0
			t.in_hand = 1.0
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
			await put(car.global_position + car.global_basis.z * 60.0, car._yaw)
			t.in_hand = 0.0
			var q0: float = q.cargo.q
			var c0 := t.condition
			var top := 0.0
			var far := 0.0
			var trail: Array[Vector2] = []
			var bump := func(k: float) -> void:
				print("      Stoß %.1f bei %.0f km/h, Fluchtwagen %.1f m mit %.0f km/h, aufrecht %.2f, Lenkung %.2f, %.0f m neben der Piste, %s" % [k, t.speed_kmh(), WorldGen.flat_dist(t.global_position, car.global_position), car.v * 3.6, t.global_basis.y.y, t.in_steer, main.world.road_dist(t.global_position.x, t.global_position.z), t.global_position.round()])
			t.bumped.connect(bump)
			for i in 120 * 200:
				var c := car.global_position
				var here := Vector2(t.global_position.x, t.global_position.z)
				if car.run and (trail.is_empty() or trail[-1].distance_to(Vector2(c.x, c.z)) > 3.0):
					trail.append(Vector2(c.x, c.z))
				var look := 7.0 + t.linear_velocity.length() * 0.45
				while trail.size() > 1 and trail[0].distance_to(here) < look:
					trail.pop_front()
				var aim := trail[0] if not trail.is_empty() else Vector2(c.x, c.z)
				t.in_steer = steer_to(aim)
				var gap := WorldGen.flat_dist(t.global_position, c)
				var bend := absf(t.in_steer)
				var want := minf(car.v + (gap - 17.0) * 0.35, lerpf(20.0, 6.0, clampf(bend * 1.6, 0.0, 1.0)))
				var e := want - t.forward_speed()
				t.in_gas = clampf(e * 0.4, 0.0, 1.0)
				t.in_brake = clampf(-e * 0.25 - 0.1, 0.0, 1.0) if t.forward_speed() > 1.0 else 0.0
				top = maxf(top, t.speed_kmh())
				far = maxf(far, gap)
				await tick()
				if q.step() != s:
					print("      Jagd: %d s, Spitze %.0f km/h, größter Abstand %.0f m, zuletzt %.0f m, Kisten %d, Zustand %.0f -> %.0f" % [i / 120, top, far, gap, qm._crates, c0, t.condition])
					break
			t.bumped.disconnect(bump)
			t.in_gas = 0.0
			t.in_steer = 0.0
			t.in_brake = 1.0
			await tick(480)
			runner.check(float(q.cargo.q) == q0, "Jagd kostet kein Wohlbefinden")
			runner.check(car.people.size() == 2, "Jäger sind ausgestiegen")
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
	print("      Zug: Ziel %.1f m bewegt, Wagen %.1f m gerutscht" % [WorldGen.flat_dist(o, qm.ent_pos(s.ent)) if qm.nodes.has(s.ent) else -1.0, WorldGen.flat_dist(from, t.global_position)])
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


## Kaufen, wechseln, zwei gleiche Aufträge, Zuschlag, alte und neue Spielstände
func _garage(base: Dictionary) -> void:
	var qm := Game.quests
	var t := main.truck
	qm.salts = {"intro": 3}
	Game.done_count = 5
	Game.upgrades = []
	Game.money = 0
	Game.rep = 0
	var f := "user://test_%d.dat" % OS.get_process_id()
	runner.check(Game.cars.keys() == ["gelaende"] and not Game.buy_car("pickup") and not Game.switch_car("pickup"), "Ohne Münzen kein Kauf, ohne Kauf kein Wechsel")
	Game.money = 20000
	runner.check(not Game.buy_car("berge"), "Zu wenig Ansehen, kein Bergetruck")
	Game.rep = 60
	var cost := 0
	for k in Garage.ORDER.slice(1):
		cost += int(Garage.spec(k).cost)
		runner.check(Game.buy_car(k), "%s gekauft" % Garage.spec(k).name)
	runner.check(Game.money == 20000 - cost and not Game.buy_car("bus"), "Preise stimmen, nichts wird doppelt gekauft")
	t.fuel = 11.0
	t.condition = 44.0
	t.odometer = 5000.0
	await put(main.world.place_of_kind("village").pos)
	for k in Garage.ORDER.slice(1) + ["gelaende"]:
		var p := t.global_position
		runner.check(Game.switch_car(k) and t.kind == k, "Umsteigen: %s" % k)
		if k != "gelaende":
			runner.check(is_equal_approx(t.fuel, t.tank_size()) and t.condition == 100.0, "   vollgetankt und heil")
		await tick(200)
		runner.check(t.global_position.distance_to(p) < 2.0 and t.global_basis.y.y > 0.95 and not t.fallen, "   steht nach dem Wechsel ruhig (%.2f m)" % t.global_position.distance_to(p))
	runner.check(absf(t.fuel - 11.0) < 0.1 and absf(t.condition - 44.0) < 2.0, "Der Geländewagen hat noch Tank %.1f und Zustand %.0f" % [t.fuel, t.condition])

	# Zwei gleiche Aufträge
	for c: Array in [["pickup", "delivery", 2], ["bus", "passenger", 2], ["motorrad", "passenger", 1], ["gelaende", "delivery", 1], ["safari", "passenger", 1]]:
		Game.switch_car(c[0])
		for i in 3:
			var q := qm.factory.make(c[1], base, i % 2)
			q.title += str(i)
			var no := qm.why_not(q)
			runner.check((no == "") == (i < int(c[2])), "%s, %s Nr. %d: %s" % [c[0], c[1], i + 1, no if no != "" else "passt"])
			if no == "":
				qm.start(q)
				q.idx = 0
				qm._advance(q)
		runner.check(t.load_node.get_child_count() + t.seat_node.get_child_count() >= int(c[2]), "   an Bord zu sehen: %d Ladung, %d Leute" % [t.load_node.get_child_count(), t.seat_node.get_child_count()])
		runner.check(qm.why_stay("berge") != "" and not Game.switch_car("berge"), "   beladen kein Wechsel: %s" % qm.why_stay("berge"))
		if c[0] == "pickup":
			Game.save_game(f)
		while qm.active != null:
			qm.abandon()
	Game.switch_car("motorrad")
	qm.start(qm.factory.make("passenger", base, 1))
	runner.check(qm.why_not(qm.factory.make("breakdown", base, 0)) != "", "Motorrad: Mitfahrer oder Gepäck, nicht beides")
	qm.abandon()

	# Zuschlag und Zielzeit wandern mit, unmögliche Wechsel sind gesperrt
	var d := qm.factory.make("delivery", base, 0)
	var plain := d.reward
	Game.switch_car("gelaende")
	qm.start(d)
	runner.check(d.reward == plain, "Geländewagen ohne Zuschlag: %d" % d.reward)
	Game.switch_car("pickup")
	runner.check(absi(d.reward - int(plain * 1.25)) <= 1, "Pickup 25 %% mehr: %d" % d.reward)
	runner.check(qm.why_stay("motorrad") != "" and qm.why_stay("safari") != "", "Laufender Auftrag sperrt den Wechsel: %s" % qm.why_stay("motorrad"))
	Game.upgrades = ["rack"]
	runner.check(is_equal_approx(qm.pay_factor(d, "pickup"), 1.25) and is_equal_approx(qm.pay_factor(d, "gelaende"), 1.25) and is_equal_approx(qm.pay_factor(d, "safari"), 1.0), "Dachträger zählt nicht zusätzlich")
	qm.abandon()
	var one := Garage.ORDER.all(func(k: String) -> bool: return k == "gelaende" or not (Garage.spec(k).best as Array).is_empty())
	runner.check(one, "Jedes gekaufte Fahrzeug hat seine Aufgabe")
	for i in 40:
		qm.factory.rng.seed = i
		for k in QuestFactory.KINDS:
			var q := qm.factory.make(k, base)
			if q != null and Garage.cant("gelaende", q) != "":
				runner.check(false, "Geländewagen kann %s nicht: %s" % [q.title, Garage.cant("gelaende", q)])
	Game.switch_car("bus")
	var heard := 0
	for i in 60:
		qm._next_radio = 0.0
		qm.radio = null
		qm._radio(0.01)
		if qm.radio != null:
			heard += 1
			if Garage.cant("bus", qm.radio) != "":
				runner.check(false, "Notruf, den der Bus nicht kann: %s" % qm.radio.title)
	qm.radio = null
	qm._next_radio = 1e9
	runner.check(heard > 30, "Notrufe nur für Mögliches (%d von 60)" % heard)

	# Laden mitten im Auftrag mit zwei Lieferungen, dann ein Spielstand von früher
	var s := Game.read_save(f)
	runner.check(s.car == "pickup" and Game.cars.size() == 6, "Spielstand kennt Fahrzeug und Fuhrpark")
	t.become(s.car)
	qm.restore(s.quest)
	await tick(10)
	runner.check(qm.running.size() == 2 and t.load_node.get_child_count() == 2 and t.extra_mass > 300.0, "Zwei Lieferungen wieder auf der Pritsche (%.0f kg)" % t.extra_mass)
	while qm.active != null:
		qm.abandon()
	s.erase("car")
	s.erase("cars")
	var file := FileAccess.open(f, FileAccess.WRITE)
	file.store_var(s)
	file.close()
	s = Game.read_save(f)
	runner.check(Game.cars.keys() == ["gelaende"] and not s.is_empty() and s.get("car", "gelaende") == "gelaende", "Spielstand von früher: nur der Geländewagen")
	DirAccess.remove_absolute(f)
	Game.upgrades = []

	# Ohne Winde: Hinweis und Schieben über die Taste
	for k: String in ["bus", "motorrad"]:
		t.become(k)
		t.fuel = 0.0
		await put(base.pos + Vector3(0, 0, 5))
		t.in_hand = 0.0
		await tick(30)
		main.hud.place_prompt = ""
		runner.check(t.can_push, "%s: Schieben wird angeboten" % k)
		var from := t.global_position
		press("interact")
		for i in 360:
			main._push()
			await tick()
		press("interact", false)
		main._push()
		runner.check(t.pushing == 0.0 and WorldGen.flat_dist(from, t.global_position) > 1.0, "   geschoben: %.1f m in 3 s" % WorldGen.flat_dist(from, t.global_position))
