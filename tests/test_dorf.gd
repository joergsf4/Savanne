extends "res://tests/test_quests.gd"
## Dorfleben: Wege, Arbeit, Spiel, Tagesablauf und Verhalten vor dem Wagen.
## Aufruf: ... -- dorf [seed]. Das Leben wird im Zeitraffer von Hand weitergerechnet.

const DT := 1.0 / 20.0


func run() -> void:
	var a := OS.get_cmdline_user_args()
	await boot(int(a[1]) if a.size() > 1 else 3)
	main.set_process(false)
	Game.quests._next_radio = 1e9
	Game.clock = 10.0
	var kinds := {}
	var tours := 0
	for st in main._settlements:
		var l := st.life
		l.set_process(false)
		var kd: String = st.info.kind
		kinds[kd] = int(kinds.get(kd, 0)) + 1
		if l._tour != Vector3.INF:
			tours += 1
		_day(st)
		if kd == "village":
			_night(st)
			_kids(st)
		_dodge(st)
	# Spielstand mitten in einem Gebäude: der Wagen wird daneben abgesetzt
	var far := 0.0
	var tight := INF
	for st in main._settlements:
		for b in st._blocks:
			var q := main.free_place(b.p, 0.7)
			far = maxf(far, WorldGen.flat_dist(q, b.p))
			tight = minf(tight, st.clearance(q))
	runner.check(tight > 1.15 and far < 24.0, "Spielstand in einem Gebäude: freier Platz höchstens %.0f m weiter" % far)
	runner.check(tours > 0, "%d Reisegruppen unterwegs, Orte: %s" % [tours, kinds])
	_wink()
	_moves()
	Game.playing = false


## Winken: Ellbogen seitlich unter der Schulter, Unterarm pendelt um die Senkrechte und kippt nie weg
func _wink() -> void:
	var cam := get_viewport().get_camera_3d()
	var tilt := 0.0
	var off := 0.0
	var sweep := 0.0
	for who: Array in [["man", "", 1], ["elder", "stick", 0], ["boy", "", 1]]:
		var f := Figure.new()
		add_child(f)
		f.setup(2, who[0])
		f.global_position = cam.global_position + Vector3(0, 0, -3)
		f.act = "wave"
		f.hold(who[1], "")
		var i: int = who[2]
		var out := 1.0 if i == 1 else -1.0
		var lo := INF
		var hi := -INF
		for n in 200:
			f.tick(1.0 / 60.0, 0.0)
			if n < 80:
				continue
			var u := -f._arm[i].basis.y
			var d := -(f._arm[i].basis * f._fore[i].basis).y
			off = maxf(off, u.angle_to(Vector3(0.72 * out, -0.56, -0.42)))
			tilt = maxf(tilt, d.angle_to(Vector3.UP))
			lo = minf(lo, d.x)
			hi = maxf(hi, d.x)
		sweep = maxf(sweep, hi - lo)
		f.free()
	runner.check(off < 0.05 and tilt < 0.5 and sweep > 0.4, "Winken: Unterarm höchstens %.0f Grad schräg, Oberarm ruhig" % rad_to_deg(tilt))


## Aufgenommene Bewegungen: keine Sprünge (auch nicht an der Naht), Füße rutschen nicht und versinken nicht
func _moves() -> void:
	var cam := get_viewport().get_camera_3d()
	var f := Figure.new()
	add_child(f)
	f.setup(2, "man")
	f.global_position = cam.global_position + Vector3(0, 0, -3)
	f.act = "take"
	var base := f.global_position.y
	for clip: StringName in Figure.MOVES.clips:
		if Figure.MOVES.clips[clip].has("m"):
			continue                              # Gangarten prüft gangart, sie gehen auf der Stelle
		var jerk := 0.0
		var at := 0.0
		var slip := 0.0
		var deep := 0.0
		var hands: Array[Vector3] = [Vector3.INF, Vector3.INF]
		var feet: Array[Vector3] = [Vector3.INF, Vector3.INF]
		var n := int(Figure.MOVES.length(clip) * 30.0) + 30
		for i in n:
			f.rig = {"moves": Figure.MOVES, "clip": clip, "t": i / 30.0}
			f.tick(1.0 / 30.0, 0.0)
			for s in 2:
				var h := f._palm[s].global_position
				var o := f._foot[s].global_position
				if i > 20:
					var w := (h - hands[s]) * 30.0
					if i > 21 and w.length() > jerk:
						jerk = w.length()
						at = i / 30.0
					if o.y - base < Figure.ANKLE + 0.004 and feet[s].y - base < Figure.ANKLE + 0.004:
						slip += Vector2(o.x - feet[s].x, o.z - feet[s].z).length()
					deep = maxf(deep, base + Figure.ANKLE - o.y)
				hands[s] = h
				feet[s] = o
		slip *= 60.0 / n
		runner.check(jerk < 9.0 and slip < 1.2 and deep < 0.02, "%-7s Hand bis %.1f m/s (%.1f s), Füße rutschen %.0f cm/min, %.1f cm im Boden" % [clip, jerk, at, slip * 50.0, deep * 100.0])
	f.free()


func _sim(l: VillageLife, secs: float, each := Callable()) -> void:
	for i in int(secs / DT):
		l._process(DT)
		if each.is_valid():
			each.call()


func _park(st: Settlement, p: Vector3) -> void:
	main.truck.global_position = p
	main.truck.linear_velocity = Vector3.ZERO


func _day(st: Settlement) -> void:
	var l := st.life
	var c: Vector3 = st.info.pos
	Game.clock = 10.0
	_park(st, c + Vector3(90, 1, 0))
	var bad := 0
	for p in l.folk:
		for s: Dictionary in p.plan:
			if st.push(s.at, 0.15).length() > 0.02:
				bad += 1
	var been := {}
	var last := {}
	var o := {"inside": 0.0, "jump": 0.0, "rope": 0, "far": 0.0}
	_sim(l, 1.0)
	for p in l.folk:
		last[p.n] = p.pos
		been[p.n] = {}
	_sim(l, 300.0, func() -> void:
		for p in l.folk:
			var pos: Vector3 = p.pos
			o.inside = maxf(o.inside, st.push(pos, 0.12).length())
			o.jump = maxf(o.jump, WorldGen.flat_dist(pos, last[p.n]) / DT)
			o.far = maxf(o.far, WorldGen.flat_dist(pos, c))
			last[p.n] = pos
			for i in (p.plan as Array).size():
				if p.i == i and p.v == 0.0 and WorldGen.flat_dist(pos, p.plan[i].at) < 0.5:
					been[p.n][i] = true
		if l._rope_at != Vector3.INF and l._rope.visible:
			o.rope += 1)
	var idle := 0
	for p in l.folk:
		var want := 0
		for s: Dictionary in p.plan:
			if float(s.d0) < 60.0:
				want += 1
		if want > 1 and (been[p.n] as Dictionary).size() < 2:
			idle += 1
			print("      hängt: ", (p.f as Figure).sp.role, " ", p.i, " ", p.pos, " -> ", p.plan[p.i].at)
	var n: String = st.info.name
	runner.check(bad == 0 and o.inside < 0.05, "%s: %d Leute, niemand steckt in Gebäuden (%.2f m)" % [n, l.folk.size(), o.inside])
	runner.check(idle == 0 and o.jump < 6.0 and o.far < 75.0, "%s: alle wechseln die Arbeit, höchstens %.1f m/s, höchstens %.0f m weit weg" % [n, o.jump, o.far])
	if l._pitch != Vector3.INF:
		runner.check(l.goals > 0 and l.goals < 90, "%s: %d Tore in fünf Minuten" % [n, l.goals])
	if l._rope_at != Vector3.INF:
		runner.check(o.rope * DT > 180.0, "%s: %.0f s Seilspringen in fünf Minuten" % [n, o.rope * DT])


func _night(st: Settlement) -> void:
	var l := st.life
	Game.clock = 19.0
	_sim(l, 75.0)
	var at_fire := 0
	var seats := 0
	var close := INF
	for p in l.folk:
		if p.seat >= 0:
			seats += 1
			if WorldGen.flat_dist(p.pos, l._fire) < 4.2:
				at_fire += 1
			else:
				print("      fehlt: %s %s, %.0f m vom Feuer, unterwegs seit %.0f s, v %.1f, wartet %.1f, nächste Wand %s, Seite %s" % [p.job, p.pos, WorldGen.flat_dist(p.pos, l._fire), p.stuck, p.v, p.t, st.nearest(p.pos, 3.0), p.side])
				var was: Vector3 = p.pos
				_sim(l, 30.0)
				print("      30 s später: %.0f m vom Feuer, %.1f m gelaufen, Wagen %.0f m" % [WorldGen.flat_dist(p.pos, l._fire), WorldGen.flat_dist(p.pos, was), WorldGen.flat_dist(p.pos, main.truck.global_position)])
		for q in l.folk:
			if p.n < q.n and p.seat >= 0 and q.seat >= 0:
				close = minf(close, WorldGen.flat_dist(p.pos, q.pos))
	runner.check(l._fire == Vector3.INF or seats > 9 and at_fire == seats and close > 0.45, "%s: %d von %d sitzen abends am Feuer, Abstand %.2f m" % [st.info.name, at_fire, seats, close])
	Game.clock = 23.0
	_sim(l, 90.0)
	var out := l.folk.filter(func(p: Dictionary) -> bool: return (p.f as Figure).visible).size()
	Game.clock = 7.0
	_sim(l, 90.0)
	var up := l.folk.filter(func(p: Dictionary) -> bool: return (p.f as Figure).visible).size()
	runner.check(out == 0 and up == l.folk.size(), "%s: nachts draußen %d, morgens wieder %d" % [st.info.name, out, up])


func _kids(st: Settlement) -> void:
	var l := st.life
	Game.clock = 10.0
	for p in l.folk:
		p.cool = 0.0
	var at := l._rope_at if l._rope_at != Vector3.INF else l._pitch
	if at == Vector3.INF:
		return
	for i in 24:
		var e := l._beside(at, i * 0.26, 14.0)
		if st.clearance(e) > 3.0:
			at = e
			break
	_park(st, at + Vector3(0, 0.8, 0))
	var o := {"n": 0}
	_sim(l, 9.0, func() -> void:
		var n := 0
		for p in l.folk:
			if p.greet > 0.0 and p.v == 0.0 and (p.f as Figure).act in ["wave", "cheer"]:
				n += 1
		o.n = maxi(o.n, n))
	runner.check(o.n >= 2, "%s: %d Kinder kommen zum Wagen und winken" % [st.info.name, o.n])


## Quer durch den Ort, genau auf mehrere Leute zu
func _dodge(st: Settlement) -> void:
	var l := st.life
	var t := main.truck
	Game.clock = 10.0
	_park(st, (st.info.pos as Vector3) + Vector3(90, 1, 0))
	_sim(l, 30.0)
	var worst := INF
	for k in 5:
		var p := l.folk[(k * 5) % l.folk.size()]
		var a := k * 1.3
		var dir := Vector3(cos(a), 0, sin(a))
		var pos: Vector3 = (p.pos as Vector3) - dir * 40.0
		t.linear_velocity = dir * 9.0
		t.global_transform = Transform3D(Basis.looking_at(dir), pos)
		for i in int(8.0 / DT):
			pos += dir * 9.0 * DT
			t.global_position = pos
			l._process(DT)
			for q in l.folk:
				if q["in"]:
					continue
				var r: Vector3 = t.global_basis.inverse() * ((q.pos as Vector3) - pos)
				# Abstand zum Umriss 1,9 x 4,4 m
				worst = minf(worst, Vector2(maxf(absf(r.x) - 0.95, 0.0), maxf(absf(r.z) - 2.2, 0.0)).length())
	runner.check(worst > 0.05, "%s: bei 32 km/h springen alle zur Seite, kleinster Abstand %.2f m" % [st.info.name, worst])
