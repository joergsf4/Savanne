class_name RoadNetwork
extends RefCounted
## Verbindet die Orte über A* und gräbt die Pisten ins Höhenraster.

const G := 257
const GC := 16.0

var w: WorldGen
var rng: RandomNumberGenerator
var grid := AStarGrid2D.new()
var on_road: Dictionary = {}


func _init(world: WorldGen, r: RandomNumberGenerator) -> void:
	w = world
	rng = r


static func to_cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(roundi((x + WorldGen.HALF) / GC), 0, G - 1), clampi(roundi((z + WorldGen.HALF) / GC), 0, G - 1))


static func to_world(c: Vector2i) -> Vector2:
	return Vector2(c.x * GC - WorldGen.HALF, c.y * GC - WorldGen.HALF)


func build() -> void:
	_setup_grid()
	w._grid = grid
	_repair_places()
	for e: Array in _edges():
		_connect(w.places[e[0]].pos, w.places[e[1]].pos, e[2])
	_smooth()


func _setup_grid() -> void:
	grid.region = Rect2i(0, 0, G, G)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for j in G:
		for i in G:
			var c := Vector2i(i, j)
			var p := to_world(c)
			var k := (j * 4) * WorldGen.N + i * 4
			var h := w.heights[k]
			var s := 0.0
			if i > 0 and i < G - 1 and j > 0 and j < G - 1:
				for o: int in [4, -4, 4 * WorldGen.N, -4 * WorldGen.N]:
					s = maxf(s, absf(w.heights[k + o] - h) / GC)
			if s > 0.36 or WorldGen.HALF - maxf(absf(p.x), absf(p.y)) < 235.0:
				grid.set_point_solid(c)
				continue
			var cost := 2.0 + s * 26.0
			if w.river_dist(p.x, p.y) < 40.0:
				cost += 7.0
			for wa in w.waters:
				if WorldGen.flat_dist(wa.pos, Vector3(p.x, 0, p.y)) < float(wa.r) + 16.0:
					grid.set_point_solid(c)
			grid.set_point_weight_scale(c, cost)


## Orte dürfen nie auf gesperrten Zellen liegen.
func _repair_places() -> void:
	for p in w.places:
		var c := to_cell(p.pos.x, p.pos.z)
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				grid.set_point_solid(c + Vector2i(dx, dy), false)


func _edges() -> Array:
	var n := w.places.size()
	var in_tree: Array[int] = [0]
	var out: Array = []
	while in_tree.size() < n:
		var best := INF
		var ba := 0
		var bb := 0
		for a in in_tree:
			for b in n:
				if b in in_tree:
					continue
				var d := WorldGen.flat_dist(w.places[a].pos, w.places[b].pos)
				if d < best:
					best = d
					ba = a
					bb = b
		in_tree.append(bb)
		out.append([ba, bb, 0, best])
	# Die längsten Verbindungen zu Dörfern sind nur schwache Fahrspuren.
	var order := out.duplicate()
	order.sort_custom(func(x: Array, y: Array) -> bool: return x[3] > y[3])
	var made := 0
	for e: Array in order:
		if made < 3 and w.places[e[1]].kind == "village":
			e[2] = 1
			made += 1
	# Eine Querverbindung als Abkürzung
	var cand: Array = []
	for a in n:
		for b in range(a + 1, n):
			var used := false
			for e: Array in out:
				if (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a):
					used = true
			if not used:
				cand.append([a, b, 1, WorldGen.flat_dist(w.places[a].pos, w.places[b].pos)])
	cand.sort_custom(func(x: Array, y: Array) -> bool: return x[3] < y[3])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
	if cand.size() > 2:
		out.append(cand[rng.randi_range(0, 2)])
	return out


func _connect(a: Vector3, b: Vector3, kind: int) -> void:
	var path := grid.get_id_path(to_cell(a.x, a.z), to_cell(b.x, b.z))
	if path.size() < 2:
		return
	# Nur Abschnitte bauen, die noch keine Straße sind
	var run: Array[Vector2i] = []
	for c in path:
		if on_road.has(c):
			if run.size() > 0:
				run.append(c)
				_lay(run, kind)
			run = [c]
		else:
			run.append(c)
	if run.size() > 1:
		_lay(run, kind)
	for c in path:
		on_road[c] = true
		grid.set_point_weight_scale(c, 1.0)


func _snap(p: Vector2, was_road: bool) -> Vector2:
	if not was_road:
		return p
	var best := p
	var bd := 40.0
	for r in w.roads:
		for q: Vector2 in r.pts:
			var d := q.distance_to(p)
			if d < bd:
				bd = d
				best = q
	return best


func _lay(cells: Array[Vector2i], kind: int) -> void:
	if cells.size() < 2 or (cells.size() == 2 and on_road.has(cells[0]) and on_road.has(cells[1])):
		return
	var pts := PackedVector2Array()
	for c in cells:
		pts.append(to_world(c))
	pts[0] = _snap(pts[0], on_road.has(cells[0]))
	pts[-1] = _snap(pts[-1], on_road.has(cells[-1]))
	for p in w.places:
		var pp := Vector2(p.pos.x, p.pos.z)
		if pts[0].distance_to(pp) < 14.0:
			pts[0] = pp
		if pts[-1].distance_to(pp) < 14.0:
			pts[-1] = pp
	for t in 5:
		var q := pts.duplicate()
		for i in range(1, pts.size() - 1):
			q[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) * 0.25
		pts = q
	for t in 2:
		var q := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			q.append(pts[i].lerp(pts[i + 1], 0.25))
			q.append(pts[i].lerp(pts[i + 1], 0.75))
		q.append(pts[-1])
		pts = q
	var hs := PackedFloat32Array()
	for p in pts:
		hs.append(w.height_at(p.x, p.y))
	# Furten: im Fluss liegt die Fahrbahn knapp unter dem Wasserspiegel
	var ford := {}
	for i in pts.size():
		var j := clampi(roundi((pts[i].y + WorldGen.HALF) / 4.0), 0, WorldGen.N - 1)
		var rd := w.river_dist(pts[i].x, pts[i].y)
		if rd < w._river_w[j] + 7.0:
			hs[i] = w._river_h[j] + lerpf(-0.34, 0.45, smoothstep(w._river_w[j] - 2.0, w._river_w[j] + 7.0, rd))
			ford[i] = true
	for t in (40 if kind == 0 else 16):
		var q := hs.duplicate()
		for i in range(1, hs.size() - 1):
			if ford.has(i):
				continue
			q[i] = (hs[i - 1] + hs[i] + hs[i + 1]) / 3.0
		hs = q
	_carve(pts, hs, kind)
	w.roads.append({"pts": pts, "kind": kind})


## Gibt die berührten Rasterpunkte zurück
func _carve(pts: PackedVector2Array, hs: PackedFloat32Array, kind: int, width := 0.0, blend := 0.0) -> Dictionary:
	var near: Dictionary = {}
	for s in pts.size() - 1:
		var a := pts[s]
		var b := pts[s + 1]
		var ab := b - a
		var l2 := maxf(ab.length_squared(), 0.001)
		var r := WorldGen.ROAD_MAX
		var i0 := maxi(int((minf(a.x, b.x) - r + WorldGen.HALF) / 4.0), 0)
		var i1 := mini(int((maxf(a.x, b.x) + r + WorldGen.HALF) / 4.0) + 1, WorldGen.N - 1)
		var j0 := maxi(int((minf(a.y, b.y) - r + WorldGen.HALF) / 4.0), 0)
		var j1 := mini(int((maxf(a.y, b.y) + r + WorldGen.HALF) / 4.0) + 1, WorldGen.N - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(i * 4.0 - WorldGen.HALF, j * 4.0 - WorldGen.HALF)
				var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				if d >= r:
					continue
				var k := j * WorldGen.N + i
				if not near.has(k) or d < (near[k] as Vector2).x:
					near[k] = Vector2(d, lerpf(hs[s], hs[s + 1], t))
	if width == 0.0:
		width = 5.5 if kind == 0 else 3.5
		blend = 14.0 if kind == 0 else 8.0
	for k: int in near:
		var v: Vector2 = near[k]
		w.heights[k] = lerpf(v.y, w.heights[k], smoothstep(width, width + blend, v.x))
		if v.x < w.road_d[k]:
			w.road_d[k] = v.x
			w.road_k[k] = kind
	return near


func _smooth() -> void:
	for t in 2:
		var src := w.heights.duplicate()
		for j in range(1, WorldGen.N - 1):
			for i in range(1, WorldGen.N - 1):
				var k := j * WorldGen.N + i
				if w.road_d[k] < 12.0:
					w.heights[k] = src[k] * 0.5 + (src[k - 1] + src[k + 1] + src[k - WorldGen.N] + src[k + WorldGen.N]) * 0.125
