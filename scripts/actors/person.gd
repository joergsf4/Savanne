class_name Person
extends Node3D
## Einzelne Figur mit einfachem Verhalten: steht, winkt dem Geländewagen, geht zu einem Punkt.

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
			_v = move_toward(_v, minf(pace, maxf(d.length() * 3.0, 0.6)), dt * 7.0)
			v = _v
			var w := _way(d)
			var q := global_position + w * minf(v * dt, d.length())
			if _place != null:
				q += _place.push(q, 0.3)
			var deck := Game.world.deck_at(q.x, q.z)
			global_position = Vector3(q.x, deck, q.z) if deck > -INF and global_position.y > deck - 1.0 else Game.world.ground(q.x, q.z)
			rotation.y = lerp_angle(rotation.y, atan2(-w.x, -w.z), minf(dt * 8.0, 1.0))
	elif watch != Vector3.INF:
		var d := watch - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(dt * 6.0, 1.0))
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
	figure.act = pose if pose != "" else "surrender" if hands_up else ("wave" if near and not grim and v == 0.0 else "idle")
	figure.tick(minf(dt, 0.1), v, focus)
