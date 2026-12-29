class_name Boarding
extends Node3D
## Ein- und Aussteigen: Die Leute gehen um den Wagen zur richtigen Tür, die Tür geht auf, sie steigen über
## Tritt und Schwelle hinein und setzen sich. Aussteigen läuft denselben Weg rückwärts.
## Alle Punkte in Fahrzeugkoordinaten: x rechts, z nach hinten, y = 0 auf Höhe der Radmitten.

const PACE := 2.3
const RATE := 0.88            ## Tempo beim Übersteigen
const G := -9.0               ## Platzhalter für „auf dem Boden“
## Je Einstieg: Tür (-1 keine), Seite, Standplatz davor, Tritte, Griff und Dachhöhe
const PORTS := {
	"gelaende": [
		{"door": 0, "side": 1.0, "stand": Vector3(1.42, 0, 0.42), "steps": [Vector3(0.91, 0.125, 0.0)], "grip": Vector3(0.80, 1.28, -0.42), "roof": 1.45},
		{"door": 1, "side": 1.0, "stand": Vector3(1.42, 0, 1.22), "steps": [Vector3(0.91, 0.125, 0.56)], "grip": Vector3(0.80, 1.28, 0.36), "roof": 1.45},
		{"door": 2, "side": -1.0, "stand": Vector3(-1.42, 0, 1.22), "steps": [Vector3(-0.91, 0.125, 0.56)], "grip": Vector3(-0.80, 1.28, 0.36), "roof": 1.45},
		{"door": 3, "side": 0.0, "stand": Vector3(-0.10, 0, 3.25), "steps": [Vector3(-0.12, G, 2.65), Vector3(-0.02, 0.27, 2.18)], "grip": Vector3.ZERO, "roof": 1.42}],
	"safari": [
		{"door": 0, "side": 1.0, "stand": Vector3(1.42, 0, 0.34), "steps": [Vector3(0.93, 0.112, -0.25)], "grip": Vector3(0.80, 1.40, -0.66), "roof": 2.10},
		{"door": 1, "side": 1.0, "stand": Vector3(1.40, 0, 1.05), "steps": [Vector3(0.93, 0.112, 0.55), Vector3(0.90, 0.43, 0.66)], "grip": Vector3(0.78, 1.55, 0.44), "roof": 2.05}],
	"pickup": [{"door": 0, "side": 1.0, "stand": Vector3(1.45, 0, 0.30), "steps": [Vector3(0.90, 0.12, -0.18)], "grip": Vector3(0.80, 1.28, -0.56), "roof": 1.45}],
	"bus": [{"door": 0, "side": 1.0, "stand": Vector3(1.35, 0, -0.21), "steps": [Vector3(0.88, -0.01, -0.22)], "grip": Vector3(0.80, 1.15, -0.76), "roof": 1.57}],
	"berge": [{"door": 0, "side": 1.0, "stand": Vector3(1.75, 0, -1.25), "steps": [Vector3(1.50, G, -1.75), Vector3(1.22, G, -2.05), Vector3(0.95, 0.06, -2.30), Vector3(0.95, 0.35, -2.28)], "grip": Vector3(0.88, 1.70, -2.30), "roof": 2.02}],
	"motorrad": [{"door": -1, "side": -1.0, "stand": Vector3(-0.62, 0, 0.62), "steps": [], "grip": Vector3.ZERO, "roof": 9.0}],
}

## Wer durch dieselbe Tür muss, geht der Reihe nach: hinein zuerst auf die Plätze weit weg von der Tür,
## heraus umgekehrt. So steigt niemand durch jemanden hindurch, der schon sitzt.
const ORDER := {"bus": [3, 4, 2, 1, 0, 5], "safari": [0, 4, 5, 3, 2, 1]}

var jobs: Array[Dictionary] = []
var latch := false            ## der Auftrag hält den Wagen fest
var _byes: Array[Dictionary] = []
var _k: Dictionary = {}       ## Tür -> wie weit offen


# --- Auftrag an diese Klasse -----------------------------------------------

## p geht zum Wagen und setzt sich auf den Platz, danach done
func enter(p: Person, seat: int, done := Callable()) -> void:
	for j in jobs:
		if j.p != p:
			continue
		# War gerade beim Aussteigen: umkehren
		j.done = done
		if j.st == "climb":
			j.dir = 1
		elif j.dir < 0:
			_end(j)
		return
	if not _cuffed(p):
		# Wer weit weg steht, joggt heran, damit niemand lange wartet
		p.pace = maxf(p.pace, clampf(WorldGen.flat_dist(p.global_position, stand(seat)) / 5.0, PACE, 3.8))
	p.set_meta("climb", true)
	_queue({"p": p, "seat": seat, "port": port_of(seat), "dir": 1, "st": "walk", "t": 0.0, "done": done})


## p sitzt schon und steigt aus, danach done. Der Platz im Wagen muss vorher leer gemeldet sein.
func leave(p: Person, seat: int, done := Callable()) -> void:
	p.set_meta("climb", true)
	p.set_process(false)
	var j := {"p": p, "seat": seat, "port": port_of(seat), "dir": -1, "st": "wait", "t": 0.0, "done": done}
	_plan(j)
	j.t = j.tr.end
	_queue(j)
	_pose(j, 0.0)


## Vor alle einreihen, die an derselben Tür noch warten und später dran sein sollen
func _queue(j: Dictionary) -> void:
	var at := jobs.size()
	for i in range(jobs.size() - 1, -1, -1):
		var o := jobs[i]
		if o.port == j.port and o.dir == j.dir and o.st in ["walk", "wait"] and (_rank(o.seat) - _rank(j.seat)) * int(j.dir) > 0:
			at = i
	jobs.insert(at, j)


static func _rank(seat: int) -> int:
	return maxi((order() as Array).find(seat), 0)


## Reihenfolge, in der sich die Plätze füllen
static func order() -> Array:
	return ORDER.get(Game.truck.kind, range((Game.truck.spec.seats as Array).size()))


## Ohne Umschweife: alle sind sofort am Ziel
func hurry() -> void:
	for j: Dictionary in jobs.duplicate():
		_end(j)


## p verlässt den Ablauf und steht neben dem Wagen
func release(p: Person) -> void:
	for j: Dictionary in jobs.duplicate():
		if j.p == p:
			j.done = Callable()
			j.dir = -1
			_end(j)


func engaged() -> bool:
	for d: int in _k:
		if _k[d] > 0.0:
			return true
	return jobs.any(func(j: Dictionary) -> bool: return j.st != "walk")


## Winkt dem Wagen nach und geht dann ins Haus oder seiner Wege
func farewell(p: Person, home: Settlement, door: Vector3) -> void:
	p.always_wave = true
	p.hands_up = false
	_byes.append({"p": p, "t": 2.6 + randf() * 0.9, "home": home, "door": door})


static func port_of(seat: int) -> int:
	match Game.truck.kind:
		"gelaende":
			return seat if seat >= 0 and seat < 3 else 3
		"safari":
			return 0 if seat == 0 else 1
	return 0


## Standplatz vor dem Einstieg, in der Welt
func stand(seat: int) -> Vector3:
	var p := Game.truck.global_transform * (_port(port_of(seat)).stand as Vector3)
	return Game.world.floor_at(p.x, p.z)


static func _port(i: int) -> Dictionary:
	return PORTS[Game.truck.kind][i]


func _cuffed(p: Person) -> bool:
	return p.pose == "cuffed"


## Umriss des Wagens als Hindernis für Person.avoid
static func hull() -> Array:
	var t := Game.truck
	var lo := INF
	var hi := -INF
	for b: Array in t.spec.boxes:
		lo = minf(lo, (b[1] as Vector3).z - (b[0] as Vector3).z * 0.5)
		hi = maxf(hi, (b[1] as Vector3).z + (b[0] as Vector3).z * 0.5)
	var r := 0.55 if t.bike else 1.15
	var a := t.global_transform * Vector3(0, 0, lo + r * 0.8)
	var b := t.global_transform * Vector3(0, 0, hi - r * 0.8)
	return [Vector2(a.x, a.z), Vector2(b.x, b.z), r]


# --- Ablauf ----------------------------------------------------------------

func _process(dt: float) -> void:
	var t := Game.truck
	if t == null or not is_instance_valid(t):
		return
	dt = minf(dt, 0.1)
	jobs = jobs.filter(func(j: Dictionary) -> bool: return is_instance_valid(j.p))
	if t.global_basis.y.y < 0.6:
		hurry()                 # umgekippt
	var want := {}
	var used := {}
	for j in jobs:
		if j.st in ["open", "climb"]:
			used[j.port] = true
	for j: Dictionary in jobs.duplicate():
		if not j in jobs:
			continue
		var po := _port(j.port)
		match j.st:
			"walk":
				_walk(j, used, want)
			"wait":
				_pose(j, dt)
				if not used.has(j.port):
					used[j.port] = true
					j.st = "open"
			"open":
				if po.door >= 0:
					want[po.door] = true
				var ready: bool = po.door < 0 or float(_k.get(po.door, 0.0)) > 0.72
				if j.dir > 0:
					ready = _line_up(j, dt) and ready
				else:
					_pose(j, dt)
				if ready:
					j.st = "climb"
			"climb":
				if po.door >= 0:
					want[po.door] = true
				j.t += dt * j.dir * RATE
				_pose(j, dt)
				if j.dir > 0 and j.t >= j.tr.end or j.dir < 0 and j.t <= 0.0:
					if t.bike and j.dir < 0:
						j.st = "helmet"
						j.h = 1.0
					else:
						_end(j)
			"helmet":
				# Nach der Fahrt den Helm absetzen
				j.h -= dt
				_helmet(j, dt)
				if j.h <= 0.0:
					_end(j)
	_doors(dt, want)
	_goodbyes(dt)
	t.held = latch or engaged()


func _walk(j: Dictionary, used: Dictionary, want: Dictionary) -> void:
	var t := Game.truck
	var p: Person = j.p
	if t.speed_kmh() > 4.0:
		p.halt()
		return
	var po := _port(j.port)
	var ahead := 0
	for o in jobs:
		if o == j:
			break
		if o.port == j.port:
			ahead += 1
	if used.has(j.port):
		ahead = maxi(ahead, 1)
	var s: Vector3 = po.stand
	# Wer noch nicht dran ist, wartet mit etwas Abstand
	var q := t.global_transform * (s + Vector3(0.45 * signf(s.x), 0, 0.75) * ahead)
	var goal := Game.world.floor_at(q.x, q.z)
	var d := WorldGen.flat_dist(p.global_position, goal)
	p.avoid = [hull()]
	if ahead == 0 and d < 2.5 and po.door >= 0:
		want[po.door] = true
	if ahead == 0 and d < 0.5:
		used[j.port] = true
		p.halt()
		p.set_process(false)
		p.figure.hold()
		_plan(j)
		j.st = "open"
		j.h = 0.0
	elif d > 0.45:
		p.walk_to(goal)
	else:
		p.watch = t.global_position


## Genau vor die Tür treten und sich ihr zuwenden
func _line_up(j: Dictionary, dt: float) -> bool:
	var p: Person = j.p
	var goal := _root(j, 0.0)
	var d := goal.origin - p.global_position
	var to := goal.basis.get_euler().y
	var off := absf(angle_difference(p.rotation.y, to))
	p.rotation.y = rotate_toward(p.rotation.y, to, minf(off * 7.0 + 0.2, 4.5) * dt)
	if d.length() > 0.02 or off > 0.04:
		# Mit dem Schwung vom Herlaufen weitergehen und vor der Tür auslaufen
		var v := 0.0
		if d.length() > 0.02:
			j.v = move_toward(float(j.get("v", p._v)), clampf(d.length() * 4.0, 0.25, 1.4), dt * 7.0)
			v = j.v
			p.global_position += d.limit_length(v * dt)
		p.figure.act = "cuffed" if _cuffed(p) else "idle"
		p.figure.tick(dt, v, Game.truck.global_position)
		return false
	if Game.truck.bike and j.h < 1.0:
		j.h = minf(j.h + dt, 1.0)
		_helmet(j, dt)
		return false
	_pose(j, dt)
	return true


func _helmet(j: Dictionary, dt: float) -> void:
	var f: Figure = j.p.figure
	var h := clampf(j.h, 0.0, 1.0)
	# Beim Absetzen greifen die Hände erst zu
	f.rig = {"k": smoothstep(0.25, 0.92, h) if j.dir > 0 else smoothstep(0.12, 0.66, h)}
	f.act = "helmet"
	# Erst sichtbar, wenn die Hände davor sind
	f.helmet(f.rig.k if h > (0.16 if j.dir > 0 else 0.03) else -1.0)
	f.tick(dt, 0.0)


func _end(j: Dictionary) -> void:
	jobs.erase(j)
	var p: Person = j.p
	p.remove_meta("climb")
	if j.dir > 0:
		p.visible = false
	else:
		var f := p.figure
		f.scale = Vector3.ONE * float(f.sp.scale)
		f.helmet(-1.0)
		var at := stand(j.seat)
		p.global_transform = Transform3D(Basis(Vector3.UP, p.global_basis.get_euler().y), at)
		# Platz machen für den Nächsten
		var s: Vector3 = _port(j.port).stand
		var r := _rank(j.seat)
		var n := (r % 3 - 1) * 0.9 + randf_range(-0.12, 0.12)
		var away := 1.5 + 0.9 * floorf(r / 3.0)
		var q := Game.truck.global_transform * (s + (Vector3(signf(s.x) * away, 0, n) if s.x * s.x > 0.1 else Vector3(n, 0, away)))
		p.avoid = [hull()]
		p.watch = Game.truck.global_position
		p.walk_to(Game.world.floor_at(q.x, q.z))
		p.set_process(true)
	if (j.done as Callable).is_valid():
		(j.done as Callable).call()


func _doors(dt: float, want: Dictionary) -> void:
	var t := Game.truck
	for d: int in want:
		if not _k.has(d):
			_k[d] = 0.0
			Game.sfx("latch")
	for d: int in _k.keys():
		_k[d] = move_toward(_k[d], 1.0 if want.has(d) else 0.0, dt * 2.6)
		t.model.swing(d, _k[d])
		if _k[d] == 0.0:
			_k.erase(d)
			Game.sfx("door")


func _goodbyes(dt: float) -> void:
	for b: Dictionary in _byes.duplicate():
		if not is_instance_valid(b.p):
			_byes.erase(b)
			continue
		var p: Person = b.p
		if p.walking():
			continue
		b.t -= dt
		if b.t > 0.0:
			continue
		_byes.erase(b)
		p.always_wave = false
		p.pace = 1.6
		if b.home != null and is_instance_valid(b.home):
			p.go_inside(b.door, b.home)
		else:
			var a := p.global_position - Game.truck.global_position
			a.y = 0.0
			var q := p.global_position + a.normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6)) * 9.0
			p.walk_to(Game.world.floor_at(q.x, q.z))
			p.add_to_group("leftover")


# --- Bewegung --------------------------------------------------------------

func _plan(j: Dictionary) -> void:
	var t := Game.truck
	var w := stand(j.seat)
	var g := (t.global_transform.affine_inverse() * w).y
	var f: Figure = j.p.figure
	j["tr"] = track(t.kind, t.spec, j.seat, float(f.sp.scale), f.sp.kid, g)


## Spur für Hüfte, Füße, Drehung und Größe. Mitfahrer sind im Wagen etwas kleiner als zu Fuß.
static func track(kind: String, spec: Dictionary, seat: int, size: float, kid: bool, ground: float) -> Dictionary:
	var pi: int = [seat, 3][int(seat < 0 or seat > 2)] if kind == "gelaende" else (int(seat > 0) if kind == "safari" else 0)
	var po: Dictionary = PORTS[kind][pi]
	var s: float = po.side
	var at: Vector3 = po.stand
	at.y = ground
	var o := {"port": po, "hip": [], "feet": [[], []], "yaw": [], "sc": [], "sit": [], "grip": [], "in": [], "end": 0.0}
	var face := s * PI * 0.5 if kind != "motorrad" else 0.0
	var fw := Vector3(-sin(face), 0, -cos(face))
	var rt := Vector3(cos(face), 0, -sin(face))
	var cur: Array[Vector3] = [at - rt * 0.10 * size, at + rt * 0.10 * size]
	var small := 0.72 if not kid else 0.60
	var t := 0.0
	o.hip.append([0.0, at + Vector3(0, Folk.HIP * size * 0.985, 0)])
	for f in 2:
		o.feet[f].append([0.0, cur[f], 0.0])
	o.yaw.append([0.0, face])
	o.sc.append([0.0, size])
	if kind == "motorrad":
		return _saddle(o, spec, cur, size, 0.84 if not kid else 0.70)
	var lead := 0 if s >= 0.0 else 1
	var steps: Array = po.steps
	var f := lead if steps.size() % 2 == 0 else 1 - lead
	for q: Vector3 in steps:
		if q.y <= G:
			q.y = ground
		t = _plant(o, cur, t, f, q, 0.40 if q.y > ground + 0.1 else 0.34, size, 0.93)
		f = 1 - f
	o.grip.append([0.0, 0.0])
	o.grip.append([minf(t * 0.6, 0.35), 1.0])
	o["in"].append([maxf(t - 0.30, 0.0), 0.0])
	o.sc.append([t, size])
	o.yaw.append([t, face])
	var let_go := t + 0.30
	var sit: Vector3
	var floor_y: float
	var mid := lerpf(size, small, 0.55)
	if seat < 0:
		# Festgenommene rutschen hinten auf die Ladefläche
		var i := -1 - seat
		var b: Vector3 = (spec.beds[0] as Vector3) + ([Vector3(-0.36, -0.09, -0.28), Vector3(0.36, -0.09, -0.28), Vector3(0.0, -0.09, 0.42)][i % 3] as Vector3)
		floor_y = b.y
		small = 0.68
		sit = b + Vector3(0, 0.11 * small, 0)
		o["in"].append([t + 0.15, 1.0])
		var z := maxf(b.z + 0.35, 1.55)
		t = _plant(o, cur, t, f, Vector3(0.02, floor_y, 1.92), 0.42, mid, 0.62)
		t = _plant(o, cur, t, 1 - f, Vector3(b.x * 0.4 - 0.08, floor_y, (z + 1.9) * 0.5), 0.34, mid, 0.60)
		t = _plant(o, cur, t, f, Vector3(b.x * 0.8 + 0.08, floor_y, z), 0.32, mid, 0.55)
	else:
		var seat_p: Vector3 = spec.seats[seat]
		floor_y = seat_p.y - (0.42 if kind != "bus" else 0.30)
		sit = seat_p + Vector3(0, 0.02, 0)
		o["in"].append([t + 0.25, 1.0])
		var via: Array[Vector3] = []
		match kind:
			"bus":
				if seat == 5:
					via = [Vector3(0.30, floor_y, -0.66), Vector3(0.06, floor_y, -0.90)]
				elif seat > 0:
					via = [Vector3(0.34, floor_y, -0.60), Vector3(0.02, floor_y, -0.52)]
				if seat > 1 and seat < 5:
					via.append_array([Vector3(-0.02, floor_y, -0.18), Vector3(0.02, floor_y, 0.10)])
			"safari":
				if seat > 1:
					via = [Vector3(0.40, 0.54, 0.56), Vector3(0.05, 0.54, 0.52)]
				if seat > 2:
					via.append_array([Vector3(-0.02, 0.72, 1.12), Vector3(0.02, 0.72, 1.24)])
			"berge":
				via = []
		for q in via:
			t = _plant(o, cur, t, f, q, 0.32, mid, 0.90)
			f = 1 - f
	# Hinsetzen: ein Fuß ist drin, die Hüfte dreht auf den Platz, der andere Fuß kommt nach
	var rest: Array[Vector3] = [Vector3(sit.x - 0.10, floor_y, sit.z) + Folk.KNEE, Vector3(sit.x + 0.10, floor_y, sit.z) + Folk.KNEE]
	if seat < 0:
		rest = [Vector3(sit.x - 0.08, floor_y, sit.z - 0.47), Vector3(sit.x + 0.08, floor_y, sit.z - 0.45)]
	var t0 := t
	t = _plant(o, cur, t, f, rest[f], 0.38, mid, 0.86 if seat >= 0 else 0.45)
	o.feet[1 - f].append([t + 0.06, cur[1 - f], 0.0])
	# Auf der Ladefläche erst den Fuß vorholen, dann hinsetzen, sonst faltet sich das Bein unter die Hüfte
	var down := 0.44 if seat >= 0 else 0.62
	o.feet[1 - f].append([t + (0.50 if seat >= 0 else 0.42), rest[1 - f], 0.10])
	o.hip.append([t + down, sit])
	o.sit.append([t + (-0.05 if seat >= 0 else 0.15), 0.0])
	o.sit.append([t + down, 1.0])
	o.yaw.append([t0 + 0.15, face])
	o.yaw.append([t + 0.36, 0.0])
	o.sc.append([t + 0.30, small])
	o.grip.append([let_go, 1.0])
	o.grip.append([let_go + 0.35, 0.0])
	o.end = t + down + 0.14
	return o


## Einen Fuß setzen; die Hüfte wandert über ihn. Gibt die neue Zeit zurück.
static func _plant(o: Dictionary, cur: Array[Vector3], t: float, f: int, to: Vector3, dur: float, sc: float, tall: float) -> float:
	o.feet[f].append([t, cur[f], 0.0])
	o.feet[f].append([t + dur, to, 0.08 + absf(to.y - cur[f].y) * 0.18])
	cur[f] = to
	var q := cur[1 - f]
	var h := q.lerp(to, 0.62)
	h.y = minf(minf(q.y, to.y) + Folk.HIP * sc * 0.99, lerpf(minf(q.y, to.y), maxf(q.y, to.y), 0.55) + Folk.HIP * sc * tall)
	h.y = maxf(h.y, maxf(q.y, to.y) + Folk.HIP * sc * 0.42)
	o.hip.append([t + dur, h])
	return t + dur


## Aufs Motorrad: linker Fuß auf die Raste, hochdrücken, das rechte Bein hinten über den Sattel schwingen
static func _saddle(o: Dictionary, spec: Dictionary, cur: Array[Vector3], size: float, small: float) -> Dictionary:
	var sit := (spec.seats[0] as Vector3) + Vector3(0, 0.05, 0.01)
	var peg := Vector3(-0.23, 0.17, 0.44)
	var near: Vector3 = cur[0] + Vector3(0.16, 0, -0.06)
	o.feet[1].append([0.30, near, 0.06])
	o.hip.append([0.30, Vector3(-0.42, cur[0].y + Folk.HIP * size * 0.96, 0.58)])
	o.feet[0].append([0.25, cur[0], 0.0])
	o.feet[0].append([0.65, peg, 0.06])
	o.hip.append([0.65, Vector3(-0.40, cur[0].y + Folk.HIP * size * 0.99, 0.58)])
	o.feet[1].append([0.70, near, 0.0])
	o.hip.append([1.05, Vector3(-0.24, peg.y + Folk.HIP * small * 0.97, 0.52)])
	o.feet[1].append([1.12, Vector3(-0.22, 0.88, 1.05), 0.0])
	o.feet[1].append([1.36, Vector3(0.24, 0.86, 0.98), 0.08])
	o.hip.append([1.40, Vector3(-0.06, peg.y + Folk.HIP * small * 0.98, 0.52)])
	o.feet[1].append([1.70, Vector3(0.23, 0.17, 0.44), 0.0])
	o.hip.append([1.85, sit])
	o.sit.append([1.45, 0.0])
	o.sit.append([1.85, 1.0])
	o.sc.append([0.40, size])
	o.sc.append([1.20, small])
	o.grip.append([0.05, 0.0])
	o.grip.append([0.45, 1.0])
	o.end = 2.0
	return o


static func _at(keys: Array, t: float, def: Variant) -> Variant:
	if keys.is_empty():
		return def
	if t <= float(keys[0][0]):
		return keys[0][1]
	for i in range(1, keys.size()):
		var a: Array = keys[i - 1]
		var b: Array = keys[i]
		if t < float(b[0]):
			var k := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			k = k * k * (3.0 - 2.0 * k)
			var v: Variant = lerp(a[1], b[1], k)
			if b.size() > 2:
				v.y += sin(k * PI) * float(b[2])
			return v
	return keys[-1][1]


## Lage der Figur (Fußpunkt) in der Welt zum Zeitpunkt t
func _root(j: Dictionary, t: float) -> Transform3D:
	var tr: Dictionary = j.tr
	var sc: float = _at(tr.sc, t, 1.0)
	var drop := 0.45 * float(_at(tr.sit, t, 0.0))
	var hip: Vector3 = _at(tr.hip, t, Vector3.ZERO)
	var l := Transform3D(Basis(Vector3.UP, float(_at(tr.yaw, t, 0.0))), hip - Vector3(0, (Folk.HIP - drop) * sc, 0))
	return Game.truck.get_global_transform_interpolated() * l


func _pose(j: Dictionary, dt: float) -> void:
	var p: Person = j.p
	var f := p.figure
	var tr: Dictionary = j.tr
	var t := clampf(j.t, 0.0, tr.end)
	var sc: float = _at(tr.sc, t, 1.0)
	var sit: float = _at(tr.sit, t, 0.0)
	var hip: Vector3 = _at(tr.hip, t, Vector3.ZERO)
	var car := Game.truck.get_global_transform_interpolated()
	var root := _root(j, t)
	p.global_transform = root
	f.scale = Vector3.ONE * sc
	if Game.truck.bike:
		f.helmet(1.0)
	var inv := root.affine_inverse() * car
	# So weit vorbeugen, dass der Kopf unter dem Dach bleibt
	var room := (float(tr.port.roof) - 0.09 - hip.y) / (0.84 * sc)
	var need := acos(clampf(room, 0.05, 1.0))
	var inside: float = _at(tr["in"], t, 0.0)
	var feet: Array[Vector3] = []
	var tip: Array[float] = []
	for i in 2:
		var w: Vector3 = _at(tr.feet[i], t, Vector3.ZERO)
		var l := inv * w / sc
		feet.append(l)
		# Hängende Füße zeigen etwas nach unten
		tip.append(-0.35 * clampf(sin(PI * _swing(tr.feet[i], t)), 0.0, 1.0))
	var s: float = tr.port.side
	var grip: float = _at(tr.grip, t, 0.0)
	var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hold: Array[float] = [0.0, 0.0]
	var lean := lerpf(0.05 + 0.13 * sin(PI * clampf(t / float(tr.end), 0.0, 1.0)), 0.0, sit)
	if Game.truck.bike:
		lean = 0.10
		for i in 2:
			var h := Vector3(-0.15 if i == 0 else 0.15, lerpf(1.12, 0.80, sit), lerpf(0.20, 0.24, sit))
			hands[i] = inv * h / sc
			hold[i] = grip
	elif s != 0.0:
		var g := 1 if s > 0.0 else 0
		hands[g] = inv * (tr.port.grip as Vector3) / sc
		hold[g] = grip
	lean = maxf(lean, need * inside)
	# Nicht schneller bücken und aufrichten, als ein Rücken kann
	j["lean"] = lean if dt <= 0.0 or not j.has("lean") else move_toward(j.lean, lean, dt * 3.0)
	lean = j.lean
	f.rig = {"drop": 0.45 * sit, "sit": sit, "lean": lean, "feet": feet, "tip": tip, "hands": hands, "grip": hold, "cuffed": _cuffed(p)}
	f.act = "climb"
	if dt > 0.0:
		f.tick(dt, 0.0)


## Wie weit der laufende Schritt ist, 0 oder 1 = Fuß steht
static func _swing(keys: Array, t: float) -> float:
	for i in range(1, keys.size()):
		if t < float(keys[i][0]) and t > float(keys[i - 1][0]):
			if (keys[i][1] as Vector3).is_equal_approx(keys[i - 1][1]):
				return 0.0
			return (t - float(keys[i - 1][0])) / maxf(float(keys[i][0]) - float(keys[i - 1][0]), 0.001)
	return 0.0
