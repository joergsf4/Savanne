class_name Person
extends Node3D
## Einzelne Figur mit einfachem Verhalten: steht, winkt dem Geländewagen, geht zu einem Punkt.

## Haltungen mit Blickziel: erst umdrehen, dann einnehmen
const AIMED := ["photo", "kneel_photo", "spy", "survey", "point", "selfie", "look_out"]

var always_wave := false
var hands_up := false
var grim := false             ## winkt niemandem
var pose := ""                ## feste Haltung statt Stehen und Winken
var pace := 1.9               ## Tempo zu Fuß in m/s
var watch := Vector3.INF      ## schaut im Stehen dorthin
var avoid: Array = []         ## Hindernisse als [Anfang, Ende, Radius], in der Ebene
var figure := Figure.new()
var seed_ := 1
var _goal := Vector3.INF
var _turn := 0.0
var _place: Settlement        ## geht dort ins Haus und verschwindet
var _gone := 0.0
var _v := 0.0                 ## Tempo gerade, läuft an und bremst vor dem Ziel


func setup(sd: int, role := "") -> void:
	seed_ = sd
	grim = role == "poacher"
	figure.setup(sd, role)
	add_child(figure)


## Geht zu Fuß dorthin.
func walk_to(p: Vector3) -> void:
	_goal = p


## Geht zur Tür und verschwindet im Haus.
func go_inside(p: Vector3, place: Settlement) -> void:
	_place = place
	_gone = 45.0
	walk_to(p)


func halt() -> void:
	_goal = Vector3.INF


func walking() -> bool:
	return _goal != Vector3.INF


## Schaut schon ungefähr dorthin, wo es etwas zu sehen gibt
func facing() -> bool:
	return watch == Vector3.INF or absf(angle_difference(rotation.y, _yaw(watch - global_position))) < 0.6


func _yaw(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


## Weich drehen; wer kniet oder sitzt, dreht sich nicht
func _face(to: float, top: float, dt: float) -> void:
	if not figure.low():
		rotation.y = rotate_toward(rotation.y, to, minf(absf(angle_difference(rotation.y, to)) * 7.0, top) * dt)


## Richtung zum Ziel, um Autos und Feuer herum statt hindurch
func _way(d: Vector3) -> Vector3:
	var p := Vector2(global_position.x, global_position.z)
	var g := Vector2(_goal.x, _goal.z)
	var dir := Vector2(d.x, d.z).normalized()
	for o: Array in avoid:
		var a: Vector2 = o[0]
		var b: Vector2 = o[1]
		var r: float = o[2]
		var n := p - Geometry2D.get_closest_point_to_segment(p, a, b)
		var l := maxf(n.length(), 0.01)
		n /= l
		if l > r + 0.35 or dir.dot(n) >= 0.0:
			continue
		# Freie Sicht aufs Ziel: weitergehen
		var c := Geometry2D.get_closest_points_between_segments(p, g, a, b)
		if c[0].distance_to(c[1]) >= r and l >= r:
			continue
		var tn := n.orthogonal()
		if _turn == 0.0:
			# Um das Ende herum, über das es kürzer ist
			var e := a if p.distance_to(a) + a.distance_to(g) < p.distance_to(b) + b.distance_to(g) else b
			_turn = 1.0 if tn.dot(e - p) + tn.dot(g - p) * 0.2 >= 0.0 else -1.0
		dir = (tn * _turn + n * clampf((r + 0.15 - l) * 2.0, -0.3, 1.0)).normalized()
		return Vector3(dir.x, 0, dir.y)
	_turn = 0.0
	return Vector3(dir.x, 0, dir.y)


func _process(dt: float) -> void:
	var v := 0.0
	var rise := false
	if _place != null:
		_gone -= dt
		if _gone <= 0.0 or not walking() or WorldGen.flat_dist(global_position, _goal) < 0.6:
			queue_free()
			return
	if _goal != Vector3.INF:
		var d := _goal - global_position
		d.y = 0.0
		if d.length() < 0.3:
			_goal = Vector3.INF
		else:
			var w := _way(d)
			var off := absf(angle_difference(rotation.y, _yaw(w)))
			if _v == 0.0 and (figure.low() or off > 0.6):
				# Erst aufstehen und umdrehen, dann losgehen
				rise = figure.low()
				_face(_yaw(w), 5.0, dt)
				w = Vector3.ZERO
			else:
				_v = move_toward(_v, minf(pace * clampf(0.65 + 0.55 * cos(off), 0.25, 1.0), maxf(d.length() * 3.0, 0.6)), dt * 7.0)
				_face(_yaw(w), 8.0, dt)
			v = _v
			var q := global_position + w * minf(v * dt, d.length())
			if _place != null:
				q += _place.push(q, 0.3)
			var deck := Game.world.deck_at(q.x, q.z)
			global_position = Vector3(q.x, deck, q.z) if deck > -INF and global_position.y > deck - 1.0 else Game.world.ground(q.x, q.z)
	elif watch != Vector3.INF:
		_face(_yaw(watch - global_position), 4.5, dt)
	if v == 0.0:
		_v = 0.0
	var tr := Game.truck
	var near := false
	var focus := Vector3.INF
	if tr != null and is_instance_valid(tr):
		var d := tr.global_position.distance_to(global_position)
		near = always_wave and d < 140.0 or d < 20.0 and tr.speed_kmh() < 30.0
		if d < 26.0:
			focus = tr.global_position + Vector3(0, 0.7, 0)
	if pose != "":
		focus = Vector3.INF
	figure.act = "jubel" if pose == "cheer" and not figure.sp.kid else pose if pose != "" else "surrender" if hands_up else ("wave" if near and not grim and v == 0.0 else "idle")
	if rise and pose != "cuffed" or pose in AIMED and v == 0.0 and not facing():
		figure.act = "idle"
	figure.tick(minf(dt, 0.1), v, focus)
