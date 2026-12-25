class_name Traffic
extends Node
## Seltener Gegenverkehr: höchstens ein Fahrzeug zugleich, etwa eins je Auftrag. Es erscheint weit
## vorn auf der Piste, möglichst hinter einer Kuppe, und verschwindet, wenn es weit weg ist.

## Bei diesen Schritten stört ein fremder Wagen
const NO := ["chase", "skill", "herd", "shoot", "calm", "wait"]
const NEAR := 240.0            ## so weit voraus mindestens, wenn eine Kuppe ihn verdeckt
const OPEN := 330.0            ## und so weit, wenn man die Strecke einsehen kann
const FAR := 430.0
const GONE := 260.0

var world: WorldGen
var truck: Truck
var quests: QuestManager
var on := not Game.auto_test
var due := false               ## für den laufenden Auftrag kommt noch einer
var car: Oncoming
var seen := 0                  ## wie viele es schon waren
var _from := 0.0               ## frühestens bei diesem Kilometerstand
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(w: WorldGen, t: Truck, q: QuestManager) -> void:
	world = w
	truck = t
	quests = q
	_rng.randomize()
	q.started.connect(func(_q: Quest) -> void: order())
	t.bumped.connect(func(_s: float) -> void:
		if is_instance_valid(car) and WorldGen.flat_dist(car.global_position, truck.global_position) < car._half + 3.6:
			car.bumped())


func order() -> void:
	if not due:
		due = true
		_from = truck.odometer + _rng.randf_range(150.0, 700.0)


func busy() -> bool:
	if quests.boarding() or quests.wayside != null and quests.wayside.open != null:
		return true
	for q in quests.running:
		if str(q.step().get("t", "")) in NO:
			return true
	return false


func _physics_process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or not on or not is_instance_valid(truck):
		return
	_t = 0.4
	if is_instance_valid(car):
		_tidy()
	elif due and truck.odometer > _from and truck.speed_kmh() > 18.0 and not busy():
		_send()


func _tidy() -> void:
	var d := WorldGen.flat_dist(car.global_position, truck.global_position)
	var cam := get_viewport().get_camera_3d()
	var hidden := cam == null or not cam.is_position_in_frustum(car.global_position)
	if d > FAR + 80.0 or d > GONE and (car.met or hidden) or car.at_end() and d > 90.0 and hidden:
		car.queue_free()
		car = null
		return
	car.aside = quests.running.any(func(q: Quest) -> bool: return str(q.step().get("t", "")) == "chase")


func _send() -> void:
	var path := route()
	if path.is_empty():
		return
	due = false
	seen += 1
	car = Oncoming.new()
	get_parent().add_child(car)
	car.setup(world, path, TrafficModel.KINDS[_rng.randi() % 3], _rng.randi())


## Strecke vom Startpunkt weit vorn über den Spieler hinweg bis zum Ende der Piste
func route() -> PackedVector2Array:
	var none := PackedVector2Array()
	var here := Vector2(truck.global_position.x, truck.global_position.z)
	var fw := Vector2(-truck.global_basis.z.x, -truck.global_basis.z.z).normalized()
	var road := PackedVector2Array()
	var n := 0
	var bd := 7.0
	for r in world.roads:
		var l: PackedVector2Array = r.pts
		for i in l.size() - 1:
			var d := here.distance_to(Geometry2D.get_closest_point_to_segment(here, l[i], l[i + 1]))
			if d < bd:
				bd = d
				road = l
				n = i
	if road.is_empty():
		return none
	var along := (road[n + 1] - road[n]).normalized().dot(fw)
	if absf(along) < 0.75:
		return none
	if along < 0.0:
		road = road.duplicate()
		road.reverse()
		n = road.size() - 2 - n
	# Voraus einen Platz suchen; Orte bleiben frei
	var way := 0.0
	var start := -1
	var eye := truck.global_position + Vector3(0, 2.5, 0)
	for i in range(n + 1, road.size()):
		way += road[i].distance_to(road[i - 1])
		if way > FAR or _bad(road[i]):
			break
		if way > NEAR and here.distance_to(road[i]) > 205.0 and _covered(eye, road[i]) or way > OPEN and here.distance_to(road[i]) > NEAR:
			start = i
			if way < OPEN:
				break
	if start < 0:
		return none
	var out := PackedVector2Array()
	for i in range(start, -1, -1):
		if _bad(road[i]):
			break
		out.append(road[i])
	# An der nächsten Kreuzung weiter
	for k in 2:
		var more := _onward(out)
		if more.is_empty():
			break
		out.append_array(more)
	return out if out.size() > 12 else none


## Orte und Morast
func _bad(p: Vector2) -> bool:
	for pl in world.places:
		if Vector2(pl.pos.x, pl.pos.z).distance_to(p) < float(pl.r) + 16.0:
			return true
	return world.surface_at(p.x, p.y) == WorldGen.Surf.MUD or world.water_depth(p.x, p.y) > 0.7


## Liegt Gelände zwischen Auge und Wagendach?
func _covered(eye: Vector3, p: Vector2) -> bool:
	var to := world.ground(p.x, p.y) + Vector3(0, 2.4, 0)
	for i in range(1, 24):
		var q := eye.lerp(to, i / 24.0)
		if world.height_at(q.x, q.z) > q.y + 0.4:
			return true
	return false


func _onward(path: PackedVector2Array) -> PackedVector2Array:
	var none := PackedVector2Array()
	if path.size() < 3 or _bad(path[-1] + (path[-1] - path[-2]).normalized() * 6.0):
		return none
	var end := path[-1]
	var dir := (end - path[-3]).normalized()
	var best := none
	var score := 0.2
	for r in world.roads:
		var l: PackedVector2Array = r.pts
		for i in l.size():
			if l[i].distance_to(end) > 12.0:
				continue
			for s: int in [1, -1]:
				var j := i + s * 4
				if j < 0 or j >= l.size():
					continue
				var fit := (l[j] - end).normalized().dot(dir)
				if fit <= score:
					continue
				var seg := PackedVector2Array()
				var k := i + s * 2
				while k >= 0 and k < l.size() and not _bad(l[k]):
					seg.append(l[k])
					k += s
				if seg.size() > 6:
					score = fit
					best = seg
			break
	return best
