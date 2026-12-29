class_name Arrest
extends Node3D
## Festnahme: Die Wildhüter laufen zu den Jägern, legen ihnen Handschellen an und führen sie
## zum Auto. Die Jäger kommen hinten ins Auto, die Wildhüter steigen vorne ein.

const CUFF := 1.7             ## Sekunden je Festnahme
const PATIENCE := 45.0        ## danach sitzen alle, auch wenn jemand hängen bleibt

var rangers: Array[Person] = []
var caught: Array[Person] = []
var seeds: Array[int] = []    ## wer festgenommen wurde, für Spielstand und Anzeige im Auto
var secured := false          ## alle tragen Handschellen
var aboard := 0               ## Jäger hinten im Auto
var done := false             ## alle sitzen
var waiting := false          ## das Auto ist zu weit weg oder fährt
var board_by: Boarding        ## regelt Türen, Tritte und Plätze
var _work := {}               ## Wildhüter -> Jäger, um den er sich kümmert
var _cuffed: Array[Person] = []
var _busy := 0.0
var _obst: Array = []
var _t := 0.0


## obst = Hindernisse am Ort, siehe Person.avoid
func setup(who: Array[Person], obst: Array, crew: int, at: Array[Vector3]) -> void:
	caught = who.duplicate()
	_obst = obst
	for p in caught:
		seeds.append(p.seed_)
	for i in crew:
		var p := Person.new()
		add_child(p)
		p.setup(3 + i * 4, "ranger")
		p.pace = 3.1
		p.global_position = at[i]
		rangers.append(p)


## Nach dem Laden: Handschellen sind schon dran.
func skip_to_secured() -> void:
	for i in caught.size():
		_cuff(caught[i])
	for i in rangers.size():
		var c := caught[i % caught.size()]
		var o := c.global_position + Vector3(cos(i * 2.6), 0, sin(i * 2.6)) * 1.0
		rangers[i].global_position = Game.world.ground(o.x, o.z)
	secured = true


func progress() -> float:
	var n := float(caught.size())
	return clampf((_cuffed.size() + _busy / CUFF) / n, 0.0, 1.0) if n > 0.0 and not secured else 1.0


func _cuff(p: Person) -> void:
	p.hands_up = false
	p.pose = "cuffed"
	p.watch = Vector3.INF
	p.pace = 1.5
	if not p in _cuffed:
		_cuffed.append(p)


func _process(dt: float) -> void:
	var tr := Game.truck
	if tr == null or not is_instance_valid(tr) or done:
		return
	caught = caught.filter(func(p: Person) -> bool: return is_instance_valid(p))
	var f := tr.global_basis.z
	var c := tr.global_position
	var a := c - f * 1.25
	var b := c + f * 1.15
	var all := _obst + [[Vector2(a.x, a.z), Vector2(b.x, b.z), 1.35]]
	for p in rangers + caught:
		p.avoid = all
	if not secured:
		_arrest(dt)


func _arrest(dt: float) -> void:
	_busy = 0.0
	for i in rangers.size():
		var r := rangers[i]
		if r.has_meta("climb"):
			continue               # steigt noch aus
		var c: Person = _work.get(r)
		if c == null or c in _cuffed:
			c = _next(r)
			_work[r] = c
		if c == null:
			# Nichts mehr zu tun: aufpassen
			r.pose = ""
			r.watch = caught[i % caught.size()].global_position
			continue
		c.watch = c.global_position + (c.global_position - r.global_position)
		var away := r.global_position - c.global_position
		away.y = 0.0
		var d := away.length()
		if d < 6.0 and c.pose == "" and c.facing():
			c.pose = "kneel_up"
		if d > 0.85:
			r.pose = ""
			r.set_meta("t", 0.0)
			if not r.walking() or d > 2.0:
				r.walk_to(c.global_position + away.normalized() * 0.55)
			continue
		r.halt()
		r.watch = c.global_position
		r.pose = "cuff_low"
		c.pose = "kneel_down"
		var t := float(r.get_meta("t", 0.0)) + dt
		r.set_meta("t", t)
		_busy += minf(t, CUFF)
		if t >= CUFF:
			r.set_meta("t", 0.0)
			r.pose = ""
			_cuff(c)
			Game.sfx_at("cuffs", c.global_position + Vector3(0, 1, 0), 0.0, 45.0)
	secured = _cuffed.size() >= caught.size()


func _next(r: Person) -> Person:
	var best: Person = null
	for c in caught:
		if c in _cuffed or c in _work.values():
			continue
		if best == null or r.global_position.distance_to(c.global_position) < r.global_position.distance_to(best.global_position):
			best = c
	return best


## Alle zum Auto führen. Läuft nur, solange es in der Nähe steht.
func board(dt: float, ready: bool) -> void:
	waiting = not ready
	if done:
		return
	if waiting:
		for p in rangers + caught:
			if p.walking() and p.is_processing():
				p.halt()
		return
	_t += dt
	if _t > PATIENCE:
		for p in caught.duplicate():
			_climb(p)
		board_by.hurry()
		done = true
		return
	var tail := board_by.stand(Game.truck.caught_seat(aboard))
	# Einer nach dem anderen: der Nächste folgt, wenn der Platz vor der Tür frei ist
	var busy := caught.any(func(p: Person) -> bool: return p.has_meta("climb"))
	for i in range(caught.size() - 1, -1, -1):
		var p := caught[i]
		if p.has_meta("climb"):
			continue
		if WorldGen.flat_dist(p.global_position, tail) < 1.3 and not busy:
			busy = true
			_climb(p)
			continue
		# Nacheinander, damit niemand in den Vordermann läuft
		var free := not busy or WorldGen.flat_dist(p.global_position, tail) > 2.0
		for q in caught:
			if q != p and WorldGen.flat_dist(q.global_position, tail) < WorldGen.flat_dist(p.global_position, tail) and WorldGen.flat_dist(q.global_position, p.global_position) < 0.8:
				free = false
		if free:
			p.walk_to(tail)
		else:
			p.halt()
	var left := 0
	for i in rangers.size():
		var r := rangers[i]
		if r == null or not r.visible:
			continue
		left += 1
		if r.has_meta("climb"):
			continue
		if i < caught.size() and not caught[i].has_meta("climb"):
			var c := caught[i]
			var back := r.global_position - c.global_position
			back.y = 0.0
			r.pose = "lead"
			r.pace = 1.5 if back.length() < 1.2 else 2.4
			if back.length() > 0.75:
				r.walk_to(c.global_position + back.normalized() * 0.6)
			else:
				r.halt()
				r.watch = c.global_position
		elif not caught.is_empty():
			r.pose = ""
			r.pace = 1.8
			if WorldGen.flat_dist(r.global_position, tail) > 2.2:
				r.walk_to(tail)
			else:
				r.halt()
				r.watch = tail
		else:
			r.pose = ""
			r.pace = 2.2
			board_by.enter(r, i)
	done = left == 0 and caught.is_empty()


func _climb(p: Person) -> void:
	var n := aboard
	aboard += 1
	board_by.enter(p, Game.truck.caught_seat(n), func() -> void:
		caught.erase(p)
		p.queue_free()
		Game.truck.show_caught(n, p.seed_))
