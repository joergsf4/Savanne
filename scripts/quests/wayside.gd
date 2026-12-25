class_name Wayside
extends Node
## Begegnungen am Wegesrand: Selten steht jemand an der Piste, dem man helfen kann oder auch nicht.
## Höchstens eine zugleich. Bis der Spieler zusagt, ist sie nur ein offenes Angebot (open) und gehört
## noch nicht zu den laufenden Aufträgen. Sie bringt einen kleinen Dank, aber keine Sterne.

const KINDS: Array[String] = ["hitch", "jug", "breakdown", "ditch", "goat"]
const NIGHT: Array[String] = ["breakdown", "ditch"]
const RIDERS: Array[String] = ["hitch", "jug"]
const WAY := Vector2(5000.0, 8000.0)   ## gefahrene Meter bis zur nächsten
const SIDE := {"hitch": 5.2, "jug": 5.4, "breakdown": 6.0, "ditch": 8.6, "goat": 5.6}  ## Meter neben der Pistenmitte
const ROOM := {"hitch": 0.8, "jug": 0.8, "breakdown": 2.3, "ditch": 2.6, "goat": 0.8}
const GONE := 260.0
const LOST := 520.0
const REACH := 13.0
const HELP := 3.5                      ## Sekunden für die Pannenhilfe

var qm: QuestManager
var traffic: Traffic
var on := not Game.auto_test
var open: Quest                        ## wartet am Rand auf eine Entscheidung
var kind := ""
var hold := 0.0
var _met := false
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(q: QuestManager, t: Traffic) -> void:
	qm = q
	traffic = t
	_rng.randomize()
	q.wayside = self


## Stand über alle Fahrzeuge hinweg: m = Meter bis zur nächsten Begegnung, last = letzte Art
func _state() -> Dictionary:
	var d: Dictionary = qm.salts.get_or_add("way", {})
	if not d.has("m"):
		d["m"] = _rng.randf_range(WAY.x, WAY.y)
	return d


## Passt gerade keine Begegnung dazu?
func busy() -> bool:
	if qm.intro() < 3 or qm.radio != null or qm.arrest != null or qm.running.size() >= QuestManager.MAX_RUN or traffic.busy():
		return true
	for q in qm.running:
		if q.extra == "way" or q.time_left > 0.0 or Twists._timed(q) or q.slots().size() == 4 or not q.twist.is_empty() and int(q.twist.state) < 2:
			return true
	return false


## Der QuestManager ruft das nach den Aufträgen auf. free = niemand sonst hört gerade auf die Taste.
func step(dt: float, free: bool) -> void:
	hold = 0.0 if open == null or not free else hold
	var t := Game.truck
	if on and open == null:
		var d := _state()
		if qm.intro() >= 3:
			d["m"] = maxf(float(d.m) - t.linear_velocity.length() * dt, 0.0)
		_t -= dt
		if float(d.m) <= 0.0 and _t <= 0.0:
			_t = 1.0
			if t.speed_kmh() > 18.0 and not busy() and not is_instance_valid(traffic.car):
				_send()
	if open != null:
		_offer(dt, free)


# --- Aufstellen -------------------------------------------------------------------

func _send() -> void:
	var path := traffic.route()
	if path.size() < 12:
		return
	var night := Game.clock > 21.0 or Game.clock < 5.5
	var can := (NIGHT if night else KINDS).duplicate()
	can.erase(_state().get("last", ""))
	while not can.is_empty():
		var k: String = can.pop_at(_rng.randi() % can.size())
		var q := make(k, path)
		if q != null and qm.why_not(q) == "":
			put(q, k)
			return


## Begegnung einer Art nahe dem Anfang der Strecke (weit vor dem Spieler), null wenn dort kein Platz ist
func make(k: String, path: PackedVector2Array) -> Quest:
	var s := spot(k, path)
	if s.is_empty():
		return null
	var to := goal(k, s) if k in RIDERS else {}
	if k in RIDERS and to.is_empty():
		return null
	qm.factory.rng.seed = _rng.randi()
	return qm.factory.wayside(k, s, to)


## path läuft auf den Spieler zu. Platz rechts der Piste, aus seiner Sicht: {pos, yaw, dir}
func spot(k: String, path: PackedVector2Array) -> Dictionary:
	for i in range(1, mini(path.size() - 1, 16)):
		var dir := (path[i - 1] - path[i + 1]).normalized()
		var side := Vector2(-dir.y, dir.x)
		var p := path[i] + side * float(SIDE[k])
		if WorldGen.flat_dist(Vector3(p.x, 0, p.y), Game.truck.global_position) < 190.0:
			break
		if _clear(p, float(ROOM[k]), float(SIDE[k])):
			return {"pos": qm.world.ground(p.x, p.y), "yaw": atan2(-dir.x, -dir.y), "dir": Vector3(dir.x, 0, dir.y), "side": Vector3(side.x, 0, side.y)}
	return {}


func _clear(p: Vector2, r: float, off: float) -> bool:
	var w := qm.world
	var at := Vector3(p.x, 0, p.y)
	# In Kurven und an Kreuzungen darf die Stelle nicht auf einer anderen Fahrspur liegen
	if w.road_dist(p.x, p.y) < off - 0.7 or w._blocked(p.x, p.y, 25.0) or w.slope_at(p.x, p.y) > 0.14 or w.river_dist(p.x, p.y) < 45.0:
		return false
	if w.surface_at(p.x, p.y) in [WorldGen.Surf.MUD, WorldGen.Surf.WATER, WorldGen.Surf.ROCK]:
		return false
	for m: Dictionary in w.muds + w.trials:
		if WorldGen.flat_dist(m.pos, at) < float(m.r) + 10.0:
			return false
	for l: Landmarks in get_tree().get_nodes_in_group("landmarks"):
		for s in l.spots:
			if WorldGen.flat_dist(s.p, at) < r + 3.0:
				return false
	for h in qm.herds:
		if h.nearest(at) < (90.0 if h.kind == "lion" else 35.0):
			return false
	return free_of(w, at, r + 0.8)


## Weder Baum noch Fels im Umkreis
static func free_of(w: WorldGen, p: Vector3, r: float) -> bool:
	var c := Vector2i(floori(p.x / WorldGen.COL_TILE), floori(p.z / WorldGen.COL_TILE))
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o: Dictionary in w.colliders.get(c + Vector2i(x, y), []):
				if WorldGen.flat_dist(o.pos, p) < r + float(o.r):
					return false
	return true


## Wohin jemand mitwill: am liebsten dorthin, wo der Spieler ohnehin hinfährt, sonst voraus
func goal(k: String, s: Dictionary) -> Dictionary:
	var village := k == "jug"
	for q in qm.running:
		var g := qm.goal_of(q)
		if not g.is_empty() and (not village or g.kind == "village") and WorldGen.flat_dist(g.pos, s.pos) > 250.0:
			return g
	var best := {}
	var bd := 2600.0
	for p in qm.world.places:
		var to := ((p.pos as Vector3) - (s.pos as Vector3)) * Vector3(1, 0, 1)
		if village and p.kind != "village" or to.length() < 300.0 or to.normalized().dot(s.dir) < 0.25:
			continue
		if to.length() < bd:
			bd = to.length()
			best = p
	return best


## Hinstellen und warten, was der Spieler tut
func put(q: Quest, k: String) -> void:
	open = q
	kind = k
	hold = 0.0
	_met = false
	var d := _state()
	d["m"] = _rng.randf_range(WAY.x, WAY.y)
	d["last"] = k
	for e: Dictionary in q.entities:
		qm._spawn(q, e)
	var p := who()
	match k:
		"jug":
			p.figure.hold("", "jug")
			p.pace = 1.1
		"goat":
			p.figure.hold("stick")


func who() -> Person:
	return open.nodes.get("who") if open != null else null


## Niemand hat gehalten: Wer weit weg ist, verschwindet
func drop() -> void:
	for n: Node in open.nodes.values():
		if is_instance_valid(n):
			n.queue_free()
	open.nodes.clear()
	_shut()


func _shut() -> void:
	open = null
	kind = ""
	hold = 0.0


# --- Warten und Helfen --------------------------------------------------------------

func _offer(dt: float, free: bool) -> void:
	var t := Game.truck
	var p := who()
	var d := WorldGen.flat_dist(p.global_position, t.global_position)
	_met = _met or d < 60.0
	var cam := get_viewport().get_camera_3d()
	if d > LOST or d > GONE and _met or d > GONE + 100.0 and (cam == null or not cam.is_position_in_frustum(p.global_position)) and (p.global_position - t.global_position).dot(t.global_basis.z) > 0.0:
		drop()
		return
	_live(p, d)
	# Wer gleich die Winde anhängt, hat sich schon entschieden
	if kind == "ditch" and t.winch.attached and t.winch.target_body == open.nodes["obj"]:
		if qm.why_not(open) == "":
			_accept()
		return
	var near := d
	for id: String in ["car", "obj"]:
		if open.nodes.has(id):
			near = minf(near, WorldGen.flat_dist((open.nodes[id] as Node3D).global_position, t.global_position))
	if not free or near > REACH or t.flipped_t > 1.5:
		hold = 0.0
		return
	var say: String = open.steps[0].get("offer", open.steps[0].get("prompt", ""))
	if t.speed_kmh() > 3.0:
		hold = 0.0
		if t.speed_kmh() < 35.0:
			qm.prompt = "Anhalten: %s" % open.title
		return
	var no := qm.why_not(open)
	if no != "":
		qm.prompt = no
		return
	qm.prompt = ("%s %s" % [Game.glyph("interact"), say]).strip_edges()
	qm.prompt_action = "interact"
	if kind != "breakdown":
		if Input.is_action_just_pressed("interact"):
			_accept()
		return
	qm.prompt += " (halten)"
	hold = hold + dt / HELP if Input.is_action_pressed("interact") else maxf(hold - dt, 0.0)
	if hold >= 1.0:
		var q := open
		_shut()
		qm.thank(q)


## Was die Leute tun, solange sie warten
func _live(p: Person, d: float) -> void:
	var t := Game.truck
	qm.dodge(p)
	if kind == "hitch":
		p.watch = t.global_position if d < 170.0 else Vector3.INF
		p.pose = "hitch" if d > 7.0 and d < 170.0 and not p.walking() else ""
	elif kind == "jug":
		# Geht ihres Weges und bleibt stehen, wenn der Wagen heran ist
		var from: Vector3 = open.entities[0].pos
		var stop: Vector3 = open.run.get("stroll", from)
		if d < 35.0:
			if p.walking() and p._goal == stop:
				p.halt()
			p.watch = t.global_position
		elif d < 200.0 and not p.walking() and WorldGen.flat_dist(p.global_position, stop) > 1.0:
			p.walk_to(stop)
	elif d < 60.0:
		p.watch = t.global_position


func _accept() -> void:
	var q := open
	var p := who()
	var ride := kind in RIDERS
	p.pose = ""
	p.halt()
	if kind == "jug":
		p.figure.hold()
	_shut()
	qm.start(q)
	if ride:
		qm._act_done(q)
