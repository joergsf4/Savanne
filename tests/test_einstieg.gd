extends "res://tests/test_game.gd"
## Ein- und Aussteigen: alle Plätze aller Fahrzeuge, Türen, Abbruch, Speichern, Fotostopp.
## Aufruf: einstieg plaetze | einstieg ablauf


func tick(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


func press(a: String) -> void:
	Input.action_press(a)
	await tick(6)
	Input.action_release(a)
	await tick(4)


func put(p: Vector3, yaw := 0.0) -> void:
	main.truck.reset_to(main.world.ground(p.x, p.z), yaw)
	Game.terrain.update_colliders(p)
	main.truck.in_gas = 0.0
	main.truck.in_hand = 1.0
	await tick(90)


func run() -> void:
	var a := OS.get_cmdline_user_args()
	await boot(3)
	main.set_process(false)
	if a.size() < 2 or a[1] == "plaetze":
		await _seats()
	if a.size() < 2 or a[1] == "ablauf":
		await _flow()
	Game.playing = false


func _seats() -> void:
	var t := main.truck
	var b := Game.quests.board
	var st := main._start_pose(main.world.places[0])
	for k in Garage.ORDER:
		t.become(k)
		await put(st.origin + st.basis * Vector3(0, 0, -60), 0.4)
		_doors(k)
		var list: Array = range((t.spec.seats as Array).size())
		if k == "gelaende":
			list.append_array([-1, -2, -3])
		var slow := 0.0
		var off := 0.0
		var jump := 0.0
		var stuck := 0
		for n: int in list:
			for dir: int in [1, -1]:
				var p := Person.new()
				b.add_child(p)
				p.setup(20 + n, "" if n >= 0 else "poacher")
				if n < 0:
					p.pose = "cuffed"
				var over := [false]
				var done := func() -> void: over[0] = true
				if dir > 0:
					var o := b.stand(n) + (b.stand(n) - t.global_position) * Vector3(1, 0, 1) * 0.6
					p.global_position = main.world.ground(o.x, o.z)
					b.enter(p, n, done)
				else:
					b.leave(p, n, done)
				var i := 0
				var last := p.global_position
				while not over[0] and i < 120 * 12:
					var climb: bool = not b.jobs.is_empty() and b.jobs[0].st == "climb"
					await tick()
					i += 1
					if climb and not over[0]:
						jump = maxf(jump, p.global_position.distance_to(last))
					last = p.global_position
				stuck += int(not over[0])
				slow = maxf(slow, i / 120.0)
				if dir > 0:
					var seat: Vector3 = t.spec.seats[n] if n >= 0 else t.spec.beds[0]
					var hip := t.to_local(p.global_transform * Vector3(0, (Folk.HIP - 0.45) * p.figure.scale.y, 0))
					off = maxf(off, hip.distance_to(seat) if n >= 0 else maxf(hip.distance_to(seat) - 0.7, 0.0))
				p.queue_free()
			await tick(50)
		runner.check(stuck == 0, "%s: %d Plätze, jeder kommt hinein und heraus, längstens %.1f s" % [k, list.size(), slow])
		runner.check(off < 0.12, "   sitzt am Ende auf dem Platz (%.2f m daneben)" % off)
		runner.check(jump < 0.14, "   Bewegung ohne Sprünge (%.2f m je Bild)" % jump)
		runner.check(not t.held and not t.model._is_open, "   Türen zu, Wagen frei")


## Beim Herausschneiden darf keine Fläche verloren gehen
func _doors(k: String) -> void:
	var m := main.truck.model
	if m.door_count() == 0:
		return
	m.swing(0, 0.5)
	var whole := 0.0
	var cut := 0.0
	for kind: String in m._shut:
		if kind == "paint":
			continue             # dort kommen Falze dazu
		whole += _area(m._shut[kind])
		cut += _area(m._ajar[kind])
	for l in m._leaves:
		for c in l.get_children():
			if (c as MeshInstance3D).material_override != VehicleModel.mat("paint"):
				cut += _area((c as MeshInstance3D).mesh)
	# Hinter jeder Tür darf kein Blech stehen bleiben
	var ds := m._doors()
	for n in ds.size():
		var d := ds[n]
		var hit := 0
		var all := 0
		for u in range(1, 8):
			for w in range(1, 8):
				var lo := Vector2(INF, INF)
				var hi := -lo
				for q: Vector2 in d.low:
					lo = lo.min(q)
					hi = hi.max(q)
				var c := lo + (hi - lo) * Vector2(u, w) / 8.0
				if not Geometry2D.is_point_in_polygon(c, d.low):
					continue
				all += 1
				var a := Vector3(c.x, c.y, d.deep.x) if d.tail else Vector3(d.side * d.deep.x, c.y, c.x)
				var b := Vector3(c.x, c.y, d.deep.y) if d.tail else Vector3(d.side * d.deep.y, c.y, c.x)
				hit += int(_blocked(m._ajar["paint"], a, b))
		runner.check(hit == 0, "   Tür %d ist ganz offen (%d von %d Punkten verdeckt)" % [n, hit, all])
	m.swing(0, 0.0)
	runner.check(cut >= whole * 0.999 and cut < whole * 1.03, "%s: Türen vollständig herausgeschnitten (%.2f von %.2f m²)" % [k, cut, whole])


func _blocked(m: Mesh, a: Vector3, b: Vector3) -> bool:
	var v := m.get_faces()
	for j in range(0, v.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, v[j], v[j + 1], v[j + 2]) != null:
			return true
	return false


func _area(m: Mesh) -> float:
	var s := 0.0
	for i in m.get_surface_count():
		var v: PackedVector3Array = m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for j in range(0, v.size(), 3):
			s += (v[j + 1] - v[j]).cross(v[j + 2] - v[j]).length() * 0.5
	return s


func _wait(ok: Callable, secs: float) -> bool:
	for i in int(secs * 120):
		if ok.call():
			return true
		await tick()
	return ok.call()


func _flow() -> void:
	var qm := Game.quests
	var t := main.truck
	var g := main.world.places[0]
	t.become("gelaende")
	var q := qm.factory.make("safari", g, 0)
	qm.start(q)
	var at: Vector3 = q.step().pos
	await put(at + Vector3(0, 0, 90))
	runner.check((q.get_meta("waiting", []) as Array).size() == (q.steps[0]["do"][0][1].guests as Array).size(), "Die Gäste warten schon am Treffpunkt")
	await put(at)
	await press("interact")
	runner.check(qm.boarding() and q.idx == 0 and t.held, "Einsteigen läuft, der Wagen steht fest")
	var d := qm.to_dict()
	runner.check(int(d.active.idx) == 0, "Speichern mittendrin: der Schritt ist noch offen")
	t.in_gas = 1.0
	t.in_hand = 0.0
	await tick(120)
	runner.check(t.speed_kmh() < 2.0, "Gas geben hilft nicht, solange jemand einsteigt")
	t.in_gas = 0.0
	await press("interact")
	await tick(120)
	runner.check(q.idx == 1 and not qm.boarding() and not t.held, "Noch einmal drücken: alle sitzen sofort")
	runner.check(get_tree().get_nodes_in_group("leftover").is_empty() and t.seat_node.get_children().filter(func(n: Node) -> bool: return (n as Node3D).visible).size() == qm.riders(q.cargo).size(), "Alle Plätze besetzt, niemand steht doppelt herum")
	# Fotostopp
	var s := q.step()
	var h := qm._herd(s.herd)
	s["found"] = true
	h.kind = "zebra"
	var side := Vector3(26, 0, 14)
	await put(h.center() + side, atan2(side.x, side.z))
	runner.check(await _wait(func() -> bool: return qm._tour.get("st", "") == "photo", 12.0), "Die Gäste steigen aus und fotografieren")
	runner.check(t.vacant.size() == qm.riders(q.cargo).size(), "Ihre Plätze sind so lange leer")
	t.in_gas = 1.0
	await tick(12)
	t.in_gas = 0.0
	runner.check(qm._tour.get("st", "") == "in", "Gas ruft sie zurück")
	runner.check(await _wait(func() -> bool: return qm._tour.is_empty(), 17.0) and q.idx == 1 and t.vacant.is_empty(), "Alle wieder an Bord, der Fotostopp ist noch offen")
	runner.check(await _wait(func() -> bool: return qm._tour.get("st", "") == "photo", 14.0), "Beim nächsten Halt steigen sie wieder aus")
	var mood: float = q.cargo.q
	for x: Dictionary in h.animals:
		x["flee"] = 6.0
	h.calm = 1.0
	if not h.fleeing():
		qm._tour_in(q)
	runner.check(await _wait(func() -> bool: return qm._tour.is_empty(), 20.0), "Aufgescheucht: alle zurück in den Wagen (Stimmung %.2f -> %.2f)" % [mood, q.cargo.q])
	h.kind = "lion"
	await tick(240)
	runner.check(qm._tour.is_empty(), "Bei Löwen steigt niemand aus")
	# Abbruch mitten im Aussteigen
	while q.idx < q.steps.size() - 1:
		qm._advance(q)
	await put(q.step().pos)
	await press("interact")
	await tick(60)
	qm.abandon(q)
	await tick(120)
	runner.check(not qm.boarding() and not t.held and t.seat_node.get_children().is_empty() and qm.board.jobs.is_empty(), "Abbruch beim Aussteigen: Wagen frei und leer")
	# Von hinten füllen: niemand steigt durch jemanden hindurch, der schon sitzt
	for k: String in ["bus", "safari"]:
		t.become(k)
		await put(at)
		for dir: int in [1, -1]:
			var got: Array = []
			var want := Boarding.order().duplicate()
			for n: int in range(want.size()):
				var p := Person.new()
				qm.board.add_child(p)
				p.setup(20 + n, "tourist")
				var over := func() -> void: got.append(n)
				if dir > 0:
					p.global_position = qm.board.stand(n)
					qm.board.enter(p, n, over)
				else:
					qm.board.leave(p, n, over)
			await _wait(func() -> bool: return got.size() == want.size(), 30.0)
			if dir < 0:
				want.reverse()
			if k == "safari":
				got.erase(0)          # vorn ist eine eigene Tür
				want.erase(0)
			runner.check(got == want, "%s %s in der Reihenfolge %s" % [k, "füllt sich" if dir > 0 else "leert sich", got])
			if dir < 0:
				var gap := INF
				for x in qm.board.get_children():
					for y in qm.board.get_children():
						if x != y:
							gap = minf(gap, (x as Person).global_position.distance_to((y as Person).global_position))
				runner.check(gap > 0.5, "   draußen steht niemand im anderen (%.2f m)" % gap)
			for n in qm.board.get_children():
				n.queue_free()
			await tick(60)
	t.become("gelaende")
	# Alter Spielstand ohne Plätze
	q = qm.factory.make("passenger", g, 0)
	qm.start(q)
	qm._advance(q)
	q.cargo.erase("seats")
	qm._apply_cargo()
	await tick(4)
	runner.check(t.seat_node.get_child_count() == 1, "Älterer Spielstand: Fahrgast sitzt vorn")
	await put(q.step().pos)
	await press("interact")
	runner.check(await _wait(func() -> bool: return qm.running.is_empty(), 15.0), "Am Ziel ausgestiegen, Auftrag erledigt")
