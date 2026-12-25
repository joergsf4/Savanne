class_name Landmarks
extends Node3D
## Sparsam verteilte Wegmarken abseits der Orte: Wegweiser, Steinmännchen, alte Zäune, Wracks,
## Viehtränken, Knochen und Furtpfosten. Alles steht im Streifen neben der Piste, in dem weder
## Aufträge (ab 14 m) noch die Fahrspur liegen. Eigener Zufall, die Karte bleibt unverändert.

const NEAR := 7.6             ## kleinster Abstand zur Pistenmitte, plus halbe Breite des Teils

var world: WorldGen
var spots: Array[Dictionary] = []       ## {kind, p}, auch für Tests
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()
var _net := AStar2D.new()


func setup(w: WorldGen) -> void:
	world = w
	_rng.seed = hash([w.seed_value, "wegmarken"])
	add_to_group("landmarks")
	add_child(_body)
	_signposts()
	_fords()
	# Art, Anzahl, Halbmesser, Körper, Sichtweite
	for q: Array in [["cairn", 16, 0.7, Vector3(0.8, 0.9, 0.8), 260.0], ["oldfence", 9, 1.2, Vector3.ZERO, 260.0], ["bones", 8, 1.0, Vector3.ZERO, 160.0], ["wreck", 3, 1.6, Vector3(1.6, 1.3, 3.8), 480.0], ["trailer", 3, 1.6, Vector3(1.8, 1.0, 3.0), 420.0], ["trough", 3, 1.5, Vector3(1.4, 0.7, 3.6), 360.0]]:
		for i in int(q[1]):
			_scatter(q[0], q[2], q[3], q[4])


func _put(kind: String, p: Vector3, yaw: float, size: Vector3, far: float) -> Node3D:
	var up := world.normal_at(p.x, p.z).lerp(Vector3.UP, 0.4).normalized()
	var x := Basis(Vector3.UP, yaw).x
	x = (x - up * up.dot(x)).normalized()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(kind)
	mi.transform = Transform3D(Basis(x, up, x.cross(up)), p)
	mi.visibility_range_end = far * (0.7 if Game.small else 1.0)
	if Game.small:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	spots.append({"kind": kind, "p": p})
	if size != Vector3.ZERO:
		var b := BoxShape3D.new()
		b.size = size
		var cs := CollisionShape3D.new()
		cs.shape = b
		cs.transform = mi.transform * Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5, 0))
		_body.add_child(cs)
	return mi


static var _meshes := {}


static func _mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		_meshes[kind] = Buildings.part(kind).commit()
	return _meshes[kind]


## Nichts im Weg: Piste, Orte, Wasser, Bäume, Felsen, Schlammlöcher
func _free(p: Vector3, r: float) -> bool:
	if world.road_dist(p.x, p.z) < NEAR + r or world._blocked(p.x, p.z, 25.0) or world.slope_at(p.x, p.z) > 0.20 or world.river_dist(p.x, p.z) < 45.0:
		return false
	for m in world.muds:
		if WorldGen.flat_dist(m.pos, p) < float(m.r) + 16.0:
			return false
	for h in world.wild_spots:
		if h.kind == "meerkat" and WorldGen.flat_dist(h.pos, p) < 14.0:
			return false
	for s in spots:
		if WorldGen.flat_dist(s.p, p) < 90.0:
			return false
	return _clear(p, r)


## Weder Baum noch Fels in der Nähe
func _clear(p: Vector3, r: float) -> bool:
	var c := Vector2i(floori(p.x / WorldGen.COL_TILE), floori(p.z / WorldGen.COL_TILE))
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o: Dictionary in world.colliders.get(c + Vector2i(x, y), []):
				if WorldGen.flat_dist(o.pos, p) < r + float(o.r) + 1.0:
					return false
	return true


func _scatter(kind: String, r: float, size: Vector3, far: float) -> void:
	for t in 50:
		var road: Dictionary = world.roads[_rng.randi() % world.roads.size()]
		var pts: PackedVector2Array = road.pts
		var i := _rng.randi_range(4, maxi(pts.size() - 5, 4))
		var side := _rng.randf() < 0.5
		var off := _rng.randf_range(NEAR + r + 0.4, 12.4 - r * 0.4)
		var turn := _rng.randf()
		if i >= pts.size() - 2:
			continue
		var d := (pts[i + 1] - pts[i - 1]).normalized()
		var q := pts[i] + d.orthogonal() * (off if side else -off)
		var p := world.ground(q.x, q.y)
		if not _free(p, r):
			continue
		# Zäune und Tränken längs zur Piste, der Rest wie es fiel
		var yaw := atan2(-d.y, d.x)
		if kind == "trough":
			yaw += PI * 0.5
		elif kind != "oldfence":
			yaw = turn * TAU
		_put(kind, p, yaw, size, far)
		return


## Pfostenpaare beiderseits jeder Furt
func _fords() -> void:
	for r in world.roads:
		var pts: PackedVector2Array = r.pts
		var wet := false
		for i in range(1, pts.size() - 1):
			var j := clampi(roundi((pts[i].y + WorldGen.HALF) / WorldGen.CELL), 0, WorldGen.N - 1)
			var now := world.river_dist(pts[i].x, pts[i].y) < world._river_w[j] + 5.5
			if now != wet:
				wet = now
				var d := (pts[i + 1] - pts[i - 1]).normalized()
				for s: float in [-1.0, 1.0]:
					var q := pts[i] + d.orthogonal() * s * 6.6
					if world.road_dist(q.x, q.y) > 5.6:
						_put("ford", world.ground(q.x, q.y), 0.0, Vector3.ZERO, 300.0)


# --- Wegweiser ------------------------------------------------------------------

func _id(p: Vector2) -> int:
	return _net.get_closest_point(p)


func _signposts() -> void:
	var first: Array[int] = []
	for r in world.roads:
		var pts: PackedVector2Array = r.pts
		var base := _net.get_point_count()
		first.append(base)
		for i in pts.size():
			_net.add_point(base + i, pts[i])
			if i > 0:
				_net.connect_points(base + i - 1, base + i)
	# Enden an die Pisten knüpfen, auf die sie treffen
	var joints: Array[Vector2] = []
	for a in world.roads.size():
		var pts: PackedVector2Array = world.roads[a].pts
		for e: int in [0, pts.size() - 1]:
			for b in world.roads.size():
				if a == b:
					continue
				var best := -1
				var bd := 9.0
				var o: PackedVector2Array = world.roads[b].pts
				for i in o.size():
					var d := o[i].distance_to(pts[e])
					if d < bd:
						bd = d
						best = i
				if best >= 0:
					_net.connect_points(first[a] + e, first[b] + best)
					if not world._blocked(pts[e].x, pts[e].y, 12.0) and joints.all(func(j: Vector2) -> bool: return j.distance_to(pts[e]) > 60.0):
						joints.append(pts[e])
	# Die meisten Pisten treffen sich mitten im Ort: dort steht der Wegweiser an jeder Ausfahrt
	for pl in world.places:
		var c := Vector2(pl.pos.x, pl.pos.z)
		for r in world.roads:
			var pts: PackedVector2Array = r.pts
			for i in range(1, pts.size()):
				var far := float(pl.r) + 12.0
				if (pts[i].distance_to(c) > far) != (pts[i - 1].distance_to(c) > far) and joints.all(func(j: Vector2) -> bool: return j.distance_to(pts[i]) > 60.0):
					joints.append(pts[i])
	for j in joints:
		_signpost(j)


func _signpost(j: Vector2) -> void:
	# Je Richtung die nächsten Orte
	var arms: Array[Dictionary] = []
	for pl in world.places:
		var c := Vector2(pl.pos.x, pl.pos.z)
		var path := _net.get_point_path(_id(j), _id(c))
		if path.size() < 4:
			continue
		var l := path[-1].distance_to(c)
		var to := Vector2.ZERO
		for i in path.size() - 1:
			l += path[i].distance_to(path[i + 1])
			if to == Vector2.ZERO and path[i + 1].distance_to(j) > 26.0:
				to = (path[i + 1] - j).normalized()
		if to != Vector2.ZERO:
			arms.append({"to": to, "l": l, "n": pl.name})
	arms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.l < b.l)
	var used: Array[Dictionary] = []
	for a in arms:
		var same := used.filter(func(u: Dictionary) -> bool: return (u.to as Vector2).dot(a.to) > 0.9).size()
		if same < 2 and used.size() < 5:
			used.append(a)
	if used.is_empty():
		return
	# Platz neben der Kreuzung, im größten Winkel zwischen den Pisten
	var at := Vector3.INF
	var best := -INF
	for i in 48:
		for r: float in [8.5, 10.5, 13.0]:
			var q := j + Vector2.from_angle(TAU * i / 48.0) * r
			var d := world.road_dist(q.x, q.y)
			var s := -absf(d - 7.4) - r * 0.12
			if d < 6.8 or world.slope_at(q.x, q.y) > 0.3 or s <= best:
				continue
			var g := world.ground(q.x, q.y)
			if not _clear(g, 0.6):
				continue
			best = s
			at = g
	if at == Vector3.INF:
		return
	var k := MeshKit.new()
	var wood := Buildings.LOG
	k.cyl(Vector3(0, -0.4, 0), Vector3(0, 3.0, 0), 0.10, 0.075, wood.lightened(0.05), 7, wood.lightened(0.35))
	for i in 6:
		Stones.chunk(k, Vector3(cos(i * 1.05) * 0.34, 0.06, sin(i * 1.05) * 0.34), Vector3(0.20, 0.17, 0.19), Stones.STONE, 500 + i, 5, 3, 4)
	var root := Node3D.new()
	root.position = at
	add_child(root)
	for i in used.size():
		var a: Dictionary = used[i]
		var y := 2.72 - i * 0.36
		# Die Tafel zeigt mit der Spitze in Fahrtrichtung
		var yaw := atan2(-(a.to as Vector2).y, (a.to as Vector2).x)
		var b := Basis(Vector3.UP, yaw)
		var c := Color(0.86, 0.76, 0.55).darkened(0.05 * (i % 3))
		k.xf = Transform3D(b, Vector3(0, y, 0))
		for s: float in [-1.0, 1.0]:
			var z := s * 0.115
			k.quad_n(Vector3(-0.34, -0.15, z), Vector3(1.50, -0.15, z), Vector3(1.50, 0.15, z), Vector3(-0.34, 0.15, z), c, Vector3(0, 0, s))
			k.tri_n(Vector3(1.50, -0.15, z), Vector3(1.50, 0.15, z), Vector3(1.72, 0.0, z), c, Vector3(0, 0, s))
			k.quad_n(Vector3(-0.34, -0.15, z), Vector3(1.50, -0.15, z), Vector3(1.50, -0.15, 0.085 * s), Vector3(-0.34, -0.15, 0.085 * s), c.darkened(0.3), Vector3.DOWN)
			k.quad_n(Vector3(-0.34, 0.15, z), Vector3(1.50, 0.15, z), Vector3(1.50, 0.15, 0.085 * s), Vector3(-0.34, 0.15, 0.085 * s), c.lightened(0.1), Vector3.UP)
			k.quad_n(Vector3(1.50, 0.15, z), Vector3(1.72, 0, z), Vector3(1.72, 0, 0.085 * s), Vector3(1.50, 0.15, 0.085 * s), c.darkened(0.1), Vector3(1, 1, 0))
			k.quad_n(Vector3(1.50, -0.15, z), Vector3(1.72, 0, z), Vector3(1.72, 0, 0.085 * s), Vector3(1.50, -0.15, 0.085 * s), c.darkened(0.3), Vector3(1, -1, 0))
			var t := Label3D.new()
			# Direkt vor dem Ort steht nur der Name
			t.text = "%s  %s km" % [a.n, ("%.1f" % (float(a.l) / 1000.0)).replace(".", ",")] if float(a.l) >= 100.0 else str(a.n)
			t.font_size = 48
			t.pixel_size = minf(0.19 / 48.0, 1.70 / (t.text.length() * 25.0))
			t.outline_size = 0
			t.modulate = Color(0.22, 0.13, 0.08)
			t.shaded = true
			t.double_sided = false
			t.transform = Transform3D(b * Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0, y, 0) + b * Vector3(0.60, 0, s * 0.122))
			t.visibility_range_end = 60.0
			root.add_child(t)
	k.xf = Transform3D.IDENTITY
	var mi := k.instance()
	mi.visibility_range_end = 380.0
	root.add_child(mi)
	var cy := CylinderShape3D.new()
	cy.radius = 0.12
	cy.height = 3.0
	var cs := CollisionShape3D.new()
	cs.shape = cy
	cs.position = at + Vector3(0, 1.5, 0)
	_body.add_child(cs)
	spots.append({"kind": "signpost", "p": at})
