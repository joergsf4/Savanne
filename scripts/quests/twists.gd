class_name Twists
extends RefCounted
## Wendungen: Bei etwa jedem dritten Auftrag passiert unterwegs etwas. Alles ist freiwillig.
## quest.twist = {k, state (0 geplant, 1 da, 2 vorbei), pos, h}
##   log     Baumstamm liegt auf der Piste        cattle  Rinder stehen auf der Piste
##   help    jemand braucht Starthilfe            change  neues Ziel per Funk

const LOG_PAY := 30
const HELP_PAY := 45


## Beim Annehmen auslosen
static func plan(q: Quest, force := "") -> void:
	if force == "" and (Game.auto_test or Game.done_count < 3 or q.extra in ["intro", "mate", "project", "main"] or q.time_left >= 0.0 or not q.twist.is_empty()):
		return
	if not q.kind in ["delivery", "passenger", "trailer", "safari", "breakdown"] or _timed(q):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Game.seed_value, Game.day, Game.done_count, q.title])
	if force == "" and rng.randf() > 0.36:
		return
	var can: Array[String] = ["log", "help", "cattle"]
	if not Game.truck.has_winch():
		can.erase("log")
	if q.kind in ["delivery", "passenger"]:
		can.append("change")
	q.twist = {"k": force if force != "" else can[rng.randi() % can.size()], "state": 0, "t": 0.0}


static func _timed(q: Quest) -> bool:
	return q.steps.any(func(s: Dictionary) -> bool: return (s.get("do", []) as Array).any(func(a: Array) -> bool: return a[0] == "timer"))


static func step(qm: QuestManager, q: Quest, dt: float) -> void:
	var w := q.twist
	if w.is_empty() or int(w.state) == 2 or q.idx < 1:
		return
	if int(w.state) == 0:
		w["t"] = float(w.t) + dt
		if float(w.t) > (25.0 if w.k == "change" else 6.0):
			_begin(qm, q)
		return
	var t := Game.truck
	match w.k:
		"log":
			var p := qm.ent_pos("tw", q)
			if qm.world.road_dist(p.x, p.z) > 5.5:
				_reward(q, LOG_PAY, 2, "Piste frei, %d Münzen vom Straßendienst" % LOG_PAY)
		"cattle":
			if WorldGen.flat_dist(w.pos, t.global_position) > 60.0 and w.get("met", false):
				w["state"] = 2
			elif WorldGen.flat_dist(w.pos, t.global_position) < 35.0:
				w["met"] = true
		"help":
			var d := WorldGen.flat_dist(qm.ent_pos("tw", q), t.global_position)
			if q.prompt != "" or d > 12.0:
				w["h"] = 0.0
				return
			if t.speed_kmh() > 3.0:
				q.prompt = "Anhalten und helfen (freiwillig)"
				return
			q.prompt = ("%s Starthilfe geben (halten)" % Game.glyph("interact")).strip_edges()
			q.action = "interact"
			w["h"] = float(w.get("h", 0.0)) + dt / 3.0 if Input.is_action_pressed("interact") else 0.0
			q.hold = w.h
			if float(w.h) >= 1.0:
				q.hold = 0.0
				_reward(q, HELP_PAY, 4, "Der Motor läuft wieder! %d Münzen und ein dickes Dankeschön" % HELP_PAY)


static func _reward(q: Quest, pay: int, rep: int, text: String) -> void:
	q.twist["state"] = 2
	Game.money += pay
	Game.rep += rep
	Game.toast(text)
	Game.sfx("success")


static func _begin(qm: QuestManager, q: Quest) -> void:
	var w := q.twist
	w["state"] = 2                    # klappt es nicht, bleibt es ein ruhiger Auftrag
	if w.k == "change":
		_offer(qm, q)
		return
	var goal := qm.goal_pos(q)
	var s := _between(qm.world, Game.truck.global_position, goal)
	if goal == Vector3.INF or s.is_empty():
		return
	w["pos"] = s.pos
	var side := Basis(Vector3.UP, s.yaw).x * 6.5
	var off := qm.world.ground(s.pos.x + side.x, s.pos.z + side.z)
	var l: Array = []
	match w.k:
		"log":
			l = [{"id": "tw", "kind": "log", "pos": s.pos, "yaw": s.yaw, "label": "Baumstamm"}]
			Game.toast("Funk: Ein Baumstamm liegt auf der Piste. Wegziehen oder umfahren?")
		"cattle":
			l = [{"id": "tw", "kind": "cattle", "pos": s.pos, "yaw": 0.0, "label": "Rinder"}]
			Game.toast("Funk: Rinder stehen auf der Piste. Fahr langsam!")
		"help":
			l = [{"id": "tw", "kind": "car", "pos": off, "yaw": s.yaw, "label": "Pannenauto"},
				{"id": "tw2", "kind": "person", "pos": qm.world.ground(off.x + side.x * 0.35, off.z + side.z * 0.35), "yaw": float(s.yaw) - PI * 0.5, "seed": hash(q.title) % 900, "label": "Pechvogel"}]
			Game.toast("Funk: Jemand braucht Starthilfe an der Piste. Hilfst du?")
	for e: Dictionary in l:
		q.entities.append(e)
		qm._spawn(q, e)
	Game.sfx("radio")
	w["state"] = 1


## Pistenpunkt, der ungefähr zwischen Wagen und Ziel liegt
static func _between(w: WorldGen, a: Vector3, b: Vector3) -> Dictionary:
	var best := {}
	var bs := INF
	for r in w.roads:
		var pts: PackedVector2Array = r.pts
		for i in range(4, pts.size() - 4, 3):
			var p := Vector3(pts[i].x, 0, pts[i].y)
			var da := WorldGen.flat_dist(p, a)
			var db := WorldGen.flat_dist(p, b)
			if da < 170.0 or db < 130.0 or da + db >= bs:
				continue
			if w._blocked(p.x, p.z, 45.0) or w.slope_at(p.x, p.z) > 0.13 or w.river_dist(p.x, p.z) < 50.0 or w.surface_at(p.x, p.z) == WorldGen.Surf.MUD:
				continue
			bs = da + db
			var d := pts[i + 1] - pts[i - 1]
			best = {"pos": w.ground(p.x, p.z), "yaw": atan2(-d.x, -d.y)}
	return best if bs < WorldGen.flat_dist(a, b) * 1.6 else {}


static func _offer(qm: QuestManager, q: Quest) -> void:
	var from := qm.goal_of(q)
	if qm.radio != null or qm.running.size() > 1 or from.is_empty() or q.idx != q.steps.size() - 1:
		return
	var here := Game.truck.global_position
	var to := {}
	var bd := INF
	for p in qm.world.places:
		var d := absf(WorldGen.flat_dist(p.pos, from.pos) - 900.0)
		if p.id != from.id and p.id != q.place and WorldGen.flat_dist(p.pos, here) > 350.0 and d < bd:
			bd = d
			to = p
	if to.is_empty():
		return
	var r := Quest.new()
	r.extra = "change"
	r.title = "Planänderung"
	r.reward = 40 + int(WorldGen.flat_dist(to.pos, from.pos) * 0.05 / 5.0) * 5
	r.text = "%s: Neues Ziel ist jetzt %s statt %s. Für den Umweg gibt es einen Aufschlag." % [q.title, to.name, from.name]
	r.set_meta("quest", q)
	r.set_meta("to", to)
	r.set_meta("from", from)
	qm.radio = r
	qm.radio_t = 18.0
	qm.radio_call.emit(r)
	Game.sfx("radio")


## Planänderung angenommen
static func change(qm: QuestManager, r: Quest) -> void:
	var q: Quest = r.get_meta("quest")
	var to: Dictionary = r.get_meta("to")
	var from: Dictionary = r.get_meta("from")
	if not q in qm.running or q.idx != q.steps.size() - 1:
		return
	var s := q.step()
	s["pos"] = qm.factory.yards[to.id]
	for a: Array in [[WorldGen.to(from), WorldGen.to(to)], [WorldGen.at(from), WorldGen.at(to)], [str(from.name), str(to.name)]]:
		s["text"] = str(s.text).replace(a[0], a[1])
		q.title = q.title.replace(a[0], a[1])
		q.thanks = q.thanks.replace(a[0], a[1])
	q.reward += r.reward
	if q.bonus.get("k", "") == "time":
		q.bonus["v"] = float(q.bonus.v) + ceilf(WorldGen.flat_dist(to.pos, from.pos) / Stars.PACE / 10.0) * 10.0
	q.mark_key = ""
	if q.mark != null:
		q.mark.queue_free()
		q.mark = null
	Game.toast("Neues Ziel: %s" % to.name)
	Game.sfx("accept")
