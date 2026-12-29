extends "res://tests/test_quests.gd"
## Alle Leute im echten Dorfalltag beobachten: rutschen Füße, ruckt etwas, schwebt oder versinkt jemand,
## stecken Hände im Körper? Je Tätigkeit. Aufruf: ... -- gangart [seed]  oder  ... -- gangart kurven

const DT := 1.0 / 60.0
const TOP := 0.012                            ## so nah am Boden gilt eine Sohle als aufgesetzt

var _sum := {}
var _pops := {}


func run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1 and a[1] == "kurven":
		_curves()
		_styles()
		_skirts()
		return
	if a.size() > 1 and a[1] == "einsatz":
		await _mission()
		return
	if a.size() > 1 and a[1] == "arbeit":
		await _sites()
		return
	if a.size() > 1 and a[1] == "seil":
		await _ropes()
		return
	await boot(int(a[1]) if a.size() > 1 else 3)
	main.set_process(false)
	Game.quests._next_radio = 1e9
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	for st in main._settlements:
		st.life.set_process(false)
	for st in main._settlements:
		var l := st.life
		var c: Vector3 = st.info.pos
		cam.global_position = c + Vector3(0, 6, 0)
		main.truck.global_position = c + Vector3(90, 1, 0)
		main.truck.linear_velocity = Vector3.ZERO
		for f: Dictionary in l.folk:
			(f.f as Figure)._near = 1e4
		Game.clock = 10.0
		_watch(l, 40.0)
		if st.info.kind == "village":
			Game.clock = 19.5
			for i in 400:
				l._process(1.0 / 20.0)            # bis alle am Feuer sind
			_watch(l, 40.0)
	_report()
	Game.playing = false


func _watch(l: VillageLife, secs: float) -> void:
	var last := {}
	for i in int(secs / DT):
		l._process(DT)
		for p: Dictionary in l.folk:
			var f: Figure = p.f
			if not f.visible or not f.detail or f._palm.size() < 2 or f._foot.size() < 2:
				last.erase(f)
				continue
			var now := _look(f)
			if last.has(f):
				_note(f, last[f], now, i * DT, float(p.v))
			last[f] = now


func _look(f: Figure) -> Dictionary:
	var pts := PackedVector3Array()
	for s in 2:
		for z: float in [0.044, -0.03, -0.108]:
			pts.append(f._foot[s].global_transform * Vector3(0, -0.04, z))
	var hands := [f._palm[0].global_position, f._palm[1].global_position]
	return {"pts": pts, "hands": hands, "head": f._head.global_position, "act": f.act, "go": f._moving, "k": f._k, "base": f.global_position,
		"yaw": f.global_rotation.y}


func _note(f: Figure, a: Dictionary, b: Dictionary, _t: float, _v: float) -> void:
	var what: String = ("gehen " if b.go else "") + (String(b.act) if not b.go or b.act != "idle" else "")
	if b.k < 1.0:
		what = "~ " + what                      # Übergang
	if not _sum.has(what):
		_sum[what] = {"n": 0, "slip": 0.0, "peak": 0.0, "hand": 0.0, "head": 0.0, "acc": 0.0, "deep": 0.0, "high": 0, "in": 0, "turn": 0.0, "elbow": 0.0, "bent": 0}
	var r: Dictionary = _sum[what]
	r.n += 1
	var e := _elbow(f)
	r.elbow = maxf(r.elbow, e)
	r.bent += int(e > 15.0)
	var y := f.global_position.y
	var low := INF
	var worst := 0.0
	var any := INF
	for s in 2:
		# je Fuß der tiefste Punkt; der trägt, wenn er in beiden Bildern unten ist
		for j in range(s * 3, s * 3 + 3):
			var h: float = b.pts[j].y - y
			low = minf(low, h)
			if h < TOP and a.pts[j].y - a.base.y < TOP:
				var m: Vector3 = b.pts[j] - a.pts[j]
				any = minf(any, Vector2(m.x, m.z).length())
				worst = maxf(worst, Vector2(m.x, m.z).length())
	if any < INF:
		r.slip += any                            # auch der ruhigste aufgesetzte Punkt bewegt sich
		r.peak = maxf(r.peak, any / DT)
	r.deep = maxf(r.deep, -low)
	if low > 0.03 and f.jump <= 0.0:
		r.high += 1
	for s in 2:
		var v: float = ((b.hands[s] - a.hands[s]) as Vector3).length() / DT
		r.hand = maxf(r.hand, v)
		var q: Vector3 = f._body.global_transform.affine_inverse() * (b.hands[s] as Vector3)
		if absf(q.x) < 0.11 and absf(q.z) < 0.07 and q.y > -0.02 and q.y < 0.46:
			r["in"] += 1
	_pop(f, what, a, b, 0.0 if any == INF else any / DT, maxf((b.hands[0] - a.hands[0]).length(), (b.hands[1] - a.hands[1]).length()) / DT)
	r.head = maxf(r.head, (b.head - a.head).length() / DT)
	r.turn = maxf(r.turn, absf(wrapf(b.yaw - a.yaw, -PI, PI)) / DT)


## Ruckler einzeln, die schlimmsten je Tätigkeit
func _pop(f: Figure, what: String, a: Dictionary, b: Dictionary, slip: float, hand: float) -> void:
	var head := ((b.head - a.head) as Vector3).length() / DT
	var bad := maxf(maxf(slip / 0.9, hand / 8.0), head / 4.0)
	if bad < 1.0:
		return
	if not _pops.has(what):
		_pops[what] = []
	(_pops[what] as Array).append([bad, "%s von %s, k %.2f->%.2f, Ort +%.2f m, Dreh %.2f, Fuß %.1f Hand %.1f Kopf %.1f m/s, hand '%s' last '%s' gest %d" % [f.sp.role, a.act + (" gehen" if a.go else ""), a.k, b.k,
		(b.base - a.base).length(), wrapf(b.yaw - a.yaw, -PI, PI), slip, hand, head, f.hand, f.on_head, f._gest], hand])


func _report() -> void:
	var keys := _sum.keys()
	keys.sort()
	print("%-18s %7s %9s %8s %7s %7s %6s %6s %6s" % ["Tätigkeit", "Sek.", "rutscht", "max", "Hand", "Kopf", "tief", "schw.", "Hand im"])
	print("%-18s %7s %9s %8s %7s %7s %6s %6s %6s" % ["", "", "cm/s", "m/s", "m/s", "m/s", "cm", "%", "Körper %"])
	for k: String in keys:
		var r: Dictionary = _sum[k]
		print("%-18s %7.0f %9.1f %8.2f %7.1f %7.1f %6.1f %6.1f %6.1f" % [k, r.n * DT, r.slip / (r.n * DT) * 100.0, r.peak, r.hand, r.head, r.deep * 100.0, 100.0 * r.high / r.n, 50.0 * r["in"] / r.n])
	_check(keys)
	print("Ruckler:")
	for k: String in _pops:
		var l: Array = _pops[k]
		l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		print("  %s: %d" % [k, l.size()])
		for e: Array in l.slice(0, 3):
			print("      ", e[1])
		l.sort_custom(func(x: Array, y: Array) -> bool: return x[2] > y[2])
		print("      schnellste Hand: ", l[0][1])


## Grenzen mit etwas Luft über dem heutigen Stand; "~" sind die kurzen Übergänge, in denen Füße umsetzen
func _check(keys: Array) -> void:
	for k: String in keys:
		var r: Dictionary = _sum[k]
		var secs: float = r.n * DT
		if secs < 5.0:
			continue
		var slip: float = r.slip / secs * 100.0
		var most := 25.0 if k.begins_with("~") else 6.0
		var inside: float = 50.0 * r["in"] / r.n
		runner.check(slip < most and r.deep < 0.02 and r.hand < 15.0 and r.head < 6.5 and inside < 4.0 and (r.elbow == 0.0 or k.begins_with("~") and r.bent < r.n * 0.01), "%s: Füße rutschen %.1f cm/s, %.1f cm im Boden, Hand bis %.1f m/s, Kopf bis %.1f m/s, Hand im Körper %.1f %%, Ellbogen %.0f Grad zu weit (%.1f %% der Bilder)" % [k, slip, r.deep * 100.0, r.hand, r.head, inside, r.elbow, 100.0 * r.bent / r.n])


## Einzelne Laufwege im Studio: geradeaus, im Kreis, seitlich, anlaufen, anhalten, umdrehen
func _curves() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	for v: float in [1.3, 3.4]:
		for way: String in ["gerade", "kreis", "seitlich", "schraeg", "anlaufen", "anhalten", "kehre", "drehen"]:
			_sum.clear()
			_pops.clear()
			for sd in 4:
				var f := Figure.new()
				add_child(f)
				f.setup(sd, "man")
				var vel := 0.0
				var yaw := 0.0
				var last := {}
				for i in 240:
					var t := i * DT
					var dir := Vector3(-sin(yaw), 0, -cos(yaw))
					match way:
						"gerade":
							vel = v
						"kreis":
							vel = v
							yaw += DT * 1.5
						"seitlich":
							vel = v
							dir = Vector3.RIGHT
						"schraeg":
							vel = v
							dir = Vector3(sin(t * 2.0), 0, -1).normalized()
						"anlaufen":
							vel = move_toward(vel, v if fmod(t, 2.0) > 1.0 else 0.0, DT * (6.0 if fmod(t, 2.0) > 1.0 else 60.0))
						"anhalten":
							vel = move_toward(vel, v if fmod(t, 2.0) < 1.0 else 0.0, DT * 6.0)
						"kehre":
							vel = v
							yaw = move_toward(yaw, PI * floorf(t), DT * 6.5)
						"drehen":
							yaw += DT * 3.6
					f.position += dir * vel * DT
					f.rotation.y = yaw
					cam.position = f.position + Vector3(0, 2, 5)
					f.tick(DT, vel)
					var now := _look(f)
					if i > 40:
						_note(f, last, now, t, vel)
					last = now
				f.free()
			var o := "%.1f m/s %-9s" % [v, way]
			var worst := 0.0
			for k: String in _sum:
				var r: Dictionary = _sum[k]
				worst = maxf(worst, r.slip / (r.n * DT) * 100.0)
				o += "  [%s: %.1f cm/s, max %.2f, schwebt %.0f %%]" % [k.strip_edges(), r.slip / (r.n * DT) * 100.0, r.peak, 100.0 * r.high / r.n]
			# Auf dem Absatz kehrt im Dorf niemand im Gehen um, deshalb dort mehr Spielraum
			runner.check(worst < (25.0 if way in ["kehre", "anhalten"] else 12.0), o)


## Gangarten aus Aufnahmen: Arme schwingen gegen die Beine, nichts ruckt, Hände bleiben aus dem Körper
func _styles() -> void:
	for d: Array in [["man", &"geh_a"], ["elder", &"geh_alt"], ["man", &"geh_jung"], ["boy", &"geh_jung"], ["woman", &"geh_frau"], ["woman", &"geh_a"]]:
		for v: float in [0.3, 1.25, 2.0]:
			var f := Figure.new()
			add_child(f)
			f.setup(3, d[0])
			f._gait = d[1]
			var with := 0.0
			var hand := 0.0
			var inside := 0
			var reach := 0.0
			var last := [Vector3.ZERO, Vector3.ZERO]
			var cam := get_viewport().get_camera_3d()
			for i in 300:
				f.position.z -= v * DT
				cam.position = f.position + Vector3(0, 2, 5)
				f.tick(DT, v)
				for s in 2:
					var h: Vector3 = f._palm[s].global_position - f.position
					if i > 60:
						with += h.z * (f._foot[s].global_position.z - f.position.z)
						hand = maxf(hand, (h - last[s]).length() / DT)
						var q: Vector3 = f._body.global_transform.affine_inverse() * f._palm[s].global_position
						reach = maxf(reach, absf(q.z))
						if absf(q.x) < 0.13 and absf(q.z) < 0.09 and q.y > -0.10 and q.y < 0.46:
							inside += 1
					last[s] = h
			runner.check(with < 0.0 and hand < 5.0 and inside == 0 and reach > 0.05 * minf(v, 1.0), "%-6s %-8s %.2f m/s: Arme %s die Beine, Hand bis %.1f m/s und %.0f cm weit, %d-mal im Körper" % [d[0], d[1], v, "gegen" if with < 0.0 else "mit", hand, reach * 100.0, inside])
			f.free()


## Rock: das Knie stößt vorn nicht durch den Stoff
func _skirts() -> void:
	var cam := get_viewport().get_camera_3d()
	for role: String in ["woman", "girl"]:
		for v: float in [0.6, 1.25, 2.6, 4.6]:
			var worst := -1.0
			for sd in 4:
				var f := Figure.new()
				add_child(f)
				f.setup(sd, role)
				if f._skirt != null:
					for i in 160:
						f.position.z -= v * DT
						cam.position = f.position + Vector3(0, 2, 5)
						f.tick(DT, v)
						for s in 2:
							var p: Vector3 = f._skirt.global_transform.affine_inverse() * (f._shin[s].global_transform * Vector3(0, 0, -0.055))
							if i > 60 and p.y > -f._hem.x and p.z < 0.0:
								worst = maxf(worst, (-p.z - lerpf(0.116, f._hem.y, pow(-p.y / f._hem.x, 0.8))) * f._skirt.scale.z)
				f.free()
			runner.check(worst < 0.012, "%-6s %.2f m/s: Knie %.1f cm vor dem Rock" % [role, v, worst * 100.0])


## Festnahme im echten Ablauf: hinlaufen, knien, Handschellen, abführen, einsteigen; danach Gäste auf Fotopirsch
func _mission() -> void:
	await boot(3)
	main.set_process(false)
	Game.quests._next_radio = 1e9
	var t := main.truck
	var c := t.global_position
	for st in main._settlements:
		st.life.set_process(false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.global_position = c + Vector3(0, 6, 8)
	var who: Array[Person] = []
	for i in 3:
		var p := Person.new()
		add_child(p)
		p.setup(i, "poacher")
		p.hands_up = true
		var g: Vector3 = c + Vector3(14.0 + i * 1.6, 0, 6.0 * (i - 1))
		p.global_position = Game.world.ground(g.x, g.z)
		p.rotation.y = i * 2.0
		who.append(p)
	var at: Array[Vector3] = []
	for i in 2:
		at.append(Game.world.ground(c.x + 4.0 + i, c.z + 3.0 * i))
	var ar := Arrest.new()
	add_child(ar)
	ar.setup(who, [], 2, at)
	ar.board_by = Game.quests.board
	var all: Array[Person] = []
	all.append_array(who)
	all.append_array(ar.rangers)
	var last := {}
	var tm := 0.0
	var sec := 0.0
	while tm < 70.0 and not ar.done:
		await get_tree().process_frame
		tm += DT
		if ar.secured:
			sec = tm if sec == 0.0 else sec
			ar.board(DT, true)
		_see(all, last)
	print("gesichert nach %.1f s, alle im Auto nach %.1f s" % [sec, tm])
	_report()
	_sum.clear()
	_pops.clear()
	last.clear()
	all.clear()
	# Gäste: hingehen, jede Haltung einmal
	for i in 4:
		var p := Person.new()
		add_child(p)
		p.setup(i, "tourist")
		p.global_position = Game.world.ground(c.x + 5.0, c.z + 2.0 * i)
		p.rotation.y = i * 1.5
		all.append(p)
	var ways := [["photo", "camera"], ["kneel_photo", "camera"], ["spy", "binocular"], ["point", ""], ["selfie", "phone"], ["look_out", ""], ["cheer", ""], ["scroll", "phone"]]
	var herd := c + Vector3(40, 0, 0)
	for r in 8:
		for i in 4:
			var w: Array = ways[(r + i * 2) % 8]
			if r == 0:
				all[i].walk_to(Game.world.ground(c.x + 12.0, c.z + 2.0 * i - 3.0))
				all[i].watch = herd
				continue
			all[i].pose = w[0]
			all[i].figure.hold(w[1])
			all[i].watch = herd if w[0] != "selfie" else all[i].global_position * 2.0 - herd
		for k in 60 * (8 if r == 0 else 4):
			await get_tree().process_frame
			_see(all, last)
	print("Gäste")
	_report()
	Game.playing = false


func _see(all: Array[Person], last: Dictionary) -> void:
	for p in all:
		if not is_instance_valid(p) or not p.visible or p.has_meta("climb"):
			last.erase(p)
			continue
		var f := p.figure
		f._near = 1e4
		if not f.detail or f._palm.size() < 2 or f._foot.size() < 2:
			continue
		var now := _look(f)
		if last.has(p) and f._t - fposmod(p.seed_ * 0.7310, 50.0) > 0.5:
			_note(f, last[p], now, 0.0, 0.0)
		last[p] = now


## Seilspringen: Seil gegen Hände der Schwinger und Füße des Springers
func _ropes() -> void:
	await boot(3)
	main.set_process(false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	for st in main._settlements:
		st.life.set_process(false)
	for st in main._settlements:
		var l := st.life
		if l._rope_at == Vector3.INF:
			continue
		cam.global_position = l._rope_at + Vector3(0, 4, 6)
		main.truck.global_position = l._rope_at + Vector3(60, 1, 0)
		main.truck.linear_velocity = Vector3.ZERO
		for f: Dictionary in l.folk:
			(f.f as Figure)._near = 1e4
		Game.clock = 10.0
		var grip := 0.0
		var sum := 0.0
		var n := 0
		var clear := INF
		var head := INF
		var off := 0.0
		for i in 60 * 40:
			l._process(DT)
			if not l._rope.visible:
				continue
			for p: Dictionary in l.folk:
				var f: Figure = p.f
				if p.job != "rope":
					continue
				if f.act == "turn_rope" and f._k >= 1.0:
					var best := INF
					for e: float in [-1.0, 1.0]:
						best = minf(best, f._palm[1].global_position.distance_to(l._rope.global_transform * Vector3(e, 0, 0)))
					grip = maxf(grip, best)
					sum += best
					n += 1
				elif f.act == "skip" and f._k >= 1.0:
					var mid := l._rope.global_transform * Vector3(0, -1, 0)
					off = maxf(off, absf(f.global_position.x - l._rope_at.x))
					var y := INF
					for s in 2:
						y = minf(y, f._foot[s].global_position.y - 0.05)
					var d := Vector2(mid.x - f.global_position.x, mid.z - f.global_position.z).length()
					if d < 0.16 and mid.y < f.global_position.y + 0.7:
						clear = minf(clear, y - mid.y)
					if d < 0.2 and mid.y > f.global_position.y + 0.7:
						head = minf(head, mid.y - f._head.global_position.y)
		print("%s: Hand am Seilende im Mittel %.0f cm, höchstens %.0f cm; Seil unter den Sohlen %.1f cm Luft; über dem Kopfgelenk %.0f cm; neben der Mitte %.2f m" % [st.info.kind, sum / maxf(n, 1) * 100, grip * 100, clear * 100, head * 100, off])
		runner.check(sum / maxf(n, 1) < 0.05 and grip < 0.25 and clear > 0.01 and head > 0.18, "Hände am Seil, Seil frei über Kopf und unter den Füßen")
	Game.playing = false


## Wie weit der Ellbogen über das hinaus geht, was eine Schulter kann, in Grad (0 = gut)
func _elbow(f: Figure) -> float:
	var out := 0.0
	for s in 2:
		var side := -1.0 if s == 0 else 1.0
		var b := f._arm[s].basis.orthonormalized()
		var u := -b.y
		var w := (b * f._fore[s].basis.orthonormalized()) * Vector3(0, -1, 0)
		if rad_to_deg(u.angle_to(w)) < 14.0:
			continue
		var bend := (w - u * w.dot(u)).normalized()
		var ref := Quaternion(Vector3.DOWN, u) * Vector3(0, 0, -1) if u.y > -0.999 and u.y < 0.999 else Vector3(0, 0, -1)
		var tw := rad_to_deg(ref.signed_angle_to(bend, u)) * side
		out = maxf(out, maxf(-95.0 - tw, tw - 112.0))
		if rad_to_deg(u.angle_to(Vector3.DOWN)) > 100.0:
			out = maxf(out, maxf(-0.25 - bend.y, bend.x * side - 0.35) * 57.0)
	return out


## Baustelle, Wilderer-Lager, Anhalter, Wasserträgerin und Impfung im echten Ablauf
func _sites() -> void:
	await boot(3)
	main.set_process(false)
	Game.quests._next_radio = 1e9
	var c := main.truck.global_position
	for st in main._settlements:
		st.life.set_process(false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.global_position = c + Vector3(12, 6, 0)
	var on := func(x: float, z: float) -> Vector3: return Game.world.ground(c.x + x, c.z + z)
	var last := {}
	var crew := SiteCrew.new()
	add_child(crew)
	var job := func(role: String, sd: int, at: Vector3, face: Vector3, act: String, hand := "") -> Dictionary: return {"role": role, "seed": sd, "at": at, "face": face, "act": act, "hand": hand if hand != "" else ("plan" if act == "plan" else "")}
	for round in 3:
		var z := 5.0 * (round % 2)
		var jobs: Array[Dictionary] = [
			job.call("engineer", 0, on.call(10, z), on.call(20, z), "survey" if round < 2 else "plan"),
			job.call("builder", 0, on.call(13, 3 - z), on.call(16, 3), "hammer", "hammer"),
			job.call("builder", 1, on.call(9, 8 - z), on.call(9, 14), "hoe", "hoe"),
			job.call("builder", 2, on.call(16, -4 + z), on.call(10, 0), "stoop" if round == 1 else "talk")]
		crew.assign(jobs)
		for i in 60 * 14:
			await get_tree().process_frame
			_see(crew.folk, last)
	print("Baustelle")
	_report()
	crew.queue_free()
	_sum.clear()
	_pops.clear()
	last.clear()
	# Anhalter, Wasserträgerin, Ärztin mit Kind, Wilderer
	var all: Array[Person] = []
	for d: Array in [["man", 2], ["woman", 2], ["doctor", 0], ["girl", 1], ["poacher", 1]]:
		var p := Person.new()
		add_child(p)
		p.setup(d[1], d[0])
		p.global_position = on.call(10.0, -6.0 + 3.0 * all.size())
		all.append(p)
	all[1].figure.hold("", "jug")
	for turn in 4:
		for i in 60 * 7:
			if i == 0:
				all[0].pose = "hitch" if turn % 2 == 0 else ""
				if turn % 2 == 0:
					all[0].watch = c
				else:
					all[0].walk_to(on.call(6.0 + turn, -7.0))
				if turn % 2 == 0:
					all[1].walk_to(on.call(16.0 - 3.0 * turn, -3.0 + turn))
				else:
					all[1].halt()
					all[1].watch = c
				all[2].pose = ""
				all[2].walk_to(all[3].global_position + Vector3(0.75, 0, 0).rotated(Vector3.UP, turn * 1.7))
				all[3].watch = all[2].global_position
				all[4].hands_up = turn % 2 == 1
				all[4].watch = c
			if i > 60 * 3:
				all[2].watch = all[3].global_position
				all[2].pose = "cuff" if i < 60 * 5 else "talk"
				all[3].pose = "cheer" if i > 60 * 5 else ""
			await get_tree().process_frame
			_see(all, last)
	print("Wegesrand, Impfung, Lager")
	_report()
	Game.playing = false
