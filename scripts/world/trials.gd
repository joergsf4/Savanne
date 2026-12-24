class_name Trials
extends Node3D
## Schlüsselstellen: Morast, Tiefsand und Steilhänge, an denen Technik zählt (Werte in truck.gd).
## find() sucht sie am Ende der Kartenerzeugung mit eigenem Zufall; Höhen und Orte bleiben gleich.
## Rot-weiße Pfosten kennzeichnen sie und dienen der Winde als Anker, damit niemand gefangen ist.
##
## Eintrag: {id, kind, pos, r, depth, level (1 leicht, 2 schwer), foot, top, deg (nur Hang), posts}

const NAMES := {"mud": "Morast", "sand": "Tiefsand", "hill": "Steilhang"}
const SAND := 10
const HILLS := 9


static func find(w: WorldGen) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed_value, "schluesselstellen"])
	w.trials.clear()
	var open := _flood(w)
	for m in w.muds:
		# Löcher auf den Fahrspuren bleiben harmlos, dort kommt jeder Auftrag vorbei
		var r: float = m.r
		if w.road_dist(m.pos.x, m.pos.z) < r + 6.0 or not _open(open, m.pos):
			continue
		var deep := r > 11.0
		_add(w, {"kind": "mud", "pos": m.pos, "r": r, "depth": 0.9 if deep else 0.8, "level": 2 if deep else 1})
	var n := 0
	for t in 6000:
		if n >= SAND:
			break
		var p := _random(w, rng)
		var r := rng.randf_range(10.0, 13.5)
		if w.surface_at(p.x, p.z) != WorldGen.Surf.SAND or w.slope_at(p.x, p.z) > 0.09 or w.river_dist(p.x, p.z) < 55.0:
			continue
		if not _open(open, p) or not _spot(w, p, r):
			continue
		w._each(Vector2(p.x, p.z), r, func(k: int, d: float) -> void:
			if w.surf[k] in [WorldGen.Surf.EARTH, WorldGen.Surf.GRASS, WorldGen.Surf.SAND]:
				w._paint(k, WorldGen.Surf.SAND, Color(0.94, 0.80, 0.56).lerp(Color(0.86, 0.70, 0.46), smoothstep(r * 0.6, r, d))))
		_add(w, {"kind": "sand", "pos": p, "r": r, "depth": 1.0, "level": 1})
		n += 1
	n = 0
	for t in 40000:
		if n >= HILLS:
			break
		var foot := _random(w, rng)
		if not _open(open, foot):
			continue
		var h := _climb(w, foot)
		if h.is_empty() or not _spot(w, h.pos, float(h.r)):
			continue
		_add(w, h)
		n += 1


## Alle Rasterzellen, die vom ersten Ort aus erreichbar sind (einmal füllen statt vieler Wegsuchen)
static func _flood(w: WorldGen) -> PackedByteArray:
	var g := RoadNetwork.G
	var seen := PackedByteArray()
	seen.resize(g * g)
	var c := RoadNetwork.to_cell(w.places[0].pos.x, w.places[0].pos.z)
	var todo: Array[int] = [c.y * g + c.x]
	seen[todo[0]] = 1
	while not todo.is_empty():
		var k: int = todo.pop_back()
		for o: int in [1, -1, g, -g]:
			var q := k + o
			if q < 0 or q >= g * g or seen[q] != 0 or w._grid.is_point_solid(Vector2i(q % g, q / g)):
				continue
			seen[q] = 1
			todo.append(q)
	return seen


static func _open(seen: PackedByteArray, p: Vector3) -> bool:
	var c := RoadNetwork.to_cell(p.x, p.z)
	return seen[c.y * RoadNetwork.G + c.x] != 0


static func _random(w: WorldGen, rng: RandomNumberGenerator) -> Vector3:
	return w.ground(rng.randf_range(-1, 1) * (WorldGen.HALF - 380.0), rng.randf_range(-1, 1) * (WorldGen.HALF - 380.0))


## Frei von Pisten, Orten, Wasser, Hindernissen und anderen Schlüsselstellen
static func _spot(w: WorldGen, p: Vector3, r: float) -> bool:
	if w.road_dist(p.x, p.z) < minf(r + 8.0, 23.0) or w._blocked(p.x, p.z, r + 25.0) or w.river_dist(p.x, p.z) < r + 30.0:
		return false
	for t in w.trials:
		if WorldGen.flat_dist(t.pos, p) < 170.0:
			return false
	return _empty(w, p, r)


static func _empty(w: WorldGen, p: Vector3, r: float) -> bool:
	var c := Vector2i(floori(p.x / WorldGen.COL_TILE), floori(p.z / WorldGen.COL_TILE))
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o: Dictionary in w.colliders.get(c + Vector2i(x, y), []):
				if WorldGen.flat_dist(o.pos, p) < r + float(o.r):
					return false
	return true


## Vom Fuß in Falllinie hinauf: 16 bis 25 Grad, oben wieder flach genug zum Anhalten
static func _climb(w: WorldGen, foot: Vector3) -> Dictionary:
	if w.slope_at(foot.x, foot.z) < 0.16 or w.slope_at(foot.x, foot.z) > 0.32:
		return {}
	var n := w.normal_at(foot.x, foot.z)
	var up := -Vector3(n.x, 0, n.z).normalized()
	var p := foot
	var steep := 0.0
	var l := 0.0
	while l < 56.0:
		var q := w.ground(p.x + up.x * 4.0, p.z + up.z * 4.0)
		var a := rad_to_deg(atan((q.y - p.y) / 4.0))
		if a > 25.5:
			return {}
		# Seitliches Gefälle kippt den Wagen
		var s := up.cross(Vector3.UP) * 1.5
		if absf(w.height_at(q.x + s.x, q.z + s.z) - w.height_at(q.x - s.x, q.z - s.z)) / 3.0 > 0.2:
			return {}
		l += 4.0
		steep = maxf(steep, a)
		p = q
		if l >= 20.0 and a < 11.0:
			break
	var deg := rad_to_deg(atan((p.y - foot.y) / maxf(l, 1.0)))
	var on := w.ground(p.x + up.x * 7.0, p.z + up.z * 7.0)
	if l >= 56.0 or l < 20.0 or deg < 14.0 or steep < 18.5 or w.slope_at(p.x, p.z) > 0.24 or w.slope_at(on.x, on.z) > 0.24:
		return {}
	return {"kind": "hill", "pos": w.ground((foot.x + p.x) * 0.5, (foot.z + p.z) * 0.5), "r": l * 0.5 + 7.0, "depth": 1.0, "level": 2 if steep > 22.0 else 1, "foot": foot, "top": on, "deg": steep}


static func _add(w: WorldGen, t: Dictionary) -> void:
	t["id"] = w.trials.size()
	var r: float = t.r
	var at: Array[Vector3] = []
	if t.kind == "hill":
		var up := ((t.top as Vector3) - (t.foot as Vector3))
		up.y = 0.0
		up = up.normalized()
		var side := up.cross(Vector3.UP)
		at = [t.top + up * 5.0 + side * 3.0, t.pos + side * 5.5, t.foot - side * 4.5]
	else:
		# Drei Seiten: Egal, wohin der Wagen zeigt, ein Pfosten steht schräg vor ihm
		# So weit draußen, dass der Wagen am eingeholten Seil auf festem Boden steht; keiner auf der Piste
		var free := -1.0
		for j in 12:
			var a0 := TAU * j / 36.0
			var set: Array[Vector3] = []
			var gap := INF
			for i in 3:
				var q: Vector3 = t.pos + Vector3(cos(a0 + TAU * i / 3.0), 0, sin(a0 + TAU * i / 3.0)) * (r + 4.5)
				set.append(q)
				gap = minf(gap, w.road_dist(q.x, q.z))
			if gap > free:
				free = gap
				at = set
	var posts: Array[Vector3] = []
	for p in at:
		var g := w.ground(p.x, p.z)
		posts.append(g)
		var ct := Vector2i(floori(g.x / WorldGen.COL_TILE), floori(g.z / WorldGen.COL_TILE))
		if not w.colliders.has(ct):
			w.colliders[ct] = []
		(w.colliders[ct] as Array).append({"pos": g, "r": 0.16, "h": 1.5, "kind": "post"})
	t["posts"] = posts
	w.trials.append(t)
	var lo := Vector2i(floori((t.pos.x - r) / WorldGen.COL_TILE), floori((t.pos.z - r) / WorldGen.COL_TILE))
	var hi := Vector2i(floori((t.pos.x + r) / WorldGen.COL_TILE), floori((t.pos.z + r) / WorldGen.COL_TILE))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			(w._trial_tiles.get_or_add(Vector2i(x, y), []) as Array).append(t)


## Nächste Schlüsselstelle, {} wenn keine im Umkreis liegt
static func nearest(w: WorldGen, p: Vector3, reach := INF, kinds: Array = []) -> Dictionary:
	var best := {}
	for t in w.trials:
		var d := WorldGen.flat_dist(t.pos, p)
		if d < reach and (kinds.is_empty() or t.kind in kinds):
			reach = d
			best = t
	return best


func setup(w: WorldGen) -> void:
	var red := Color(0.78, 0.16, 0.10)
	var white := Color(0.93, 0.90, 0.82)
	var k := MeshKit.new()
	for i in 5:
		k.cyl(Vector3(0, i * 0.32 - 0.1, 0), Vector3(0, i * 0.32 + 0.22, 0), 0.13, 0.13, red if i % 2 == 0 else white, 8, red if i == 4 else Color.TRANSPARENT)
	# Dreieckstafel mit Ausrufezeichen
	var s := MeshKit.new()
	s.cyl(Vector3(0, -0.2, 0), Vector3(0, 1.5, 0), 0.06, 0.05, Buildings.LOG, 6)
	for z: float in [-1.0, 1.0]:
		var n := Vector3(0, 0, z)
		s.tri_n(Vector3(-0.62, 1.25, 0.07 * z), Vector3(0.62, 1.25, 0.07 * z), Vector3(0, 2.3, 0.07 * z), red, n)
		s.tri_n(Vector3(-0.42, 1.36, 0.085 * z), Vector3(0.42, 1.36, 0.085 * z), Vector3(0, 2.07, 0.085 * z), white, n)
		s.quad_n(Vector3(-0.045, 1.58, 0.1 * z), Vector3(0.045, 1.58, 0.1 * z), Vector3(0.045, 1.86, 0.1 * z), Vector3(-0.045, 1.86, 0.1 * z), Color(0.12, 0.09, 0.07), n)
		s.quad_n(Vector3(-0.045, 1.44, 0.1 * z), Vector3(0.045, 1.44, 0.1 * z), Vector3(0.045, 1.53, 0.1 * z), Vector3(-0.045, 1.53, 0.1 * z), Color(0.12, 0.09, 0.07), n)
	var post := k.commit()
	var sign := s.commit()
	for t in w.trials:
		for p: Vector3 in t.posts:
			_mesh(post, p, 0.0)
		# Tafel zu der Seite, von der man kommt
		var road := w.nearest_place(t.pos).pos as Vector3
		var from: Vector3 = t.foot if t.kind == "hill" else road
		var d := from - (t.pos as Vector3)
		d.y = 0.0
		d = d.normalized()
		var q := (t.pos as Vector3) + d * (float(t.r) + 4.0) + d.cross(Vector3.UP) * 3.2
		_mesh(sign, w.ground(q.x, q.z), atan2(d.x, d.z))


func _mesh(m: Mesh, p: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	mi.visibility_range_end = 170.0 if Game.small else 280.0
	if Game.small:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
