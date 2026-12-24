class_name Bridges
extends RefCounted
## Sucht zwei Stellen für neue Brücken und legt Stichpisten von beiden Ufern zum Straßennetz.
## Läuft ganz am Ende der Kartenerzeugung mit eigenen Listen: Orte, Herden und Schlüsselstellen bleiben gleich.
##
## Eintrag in w.bridges: {id, a, b (Enden der Fahrbahn), dir (a nach b), len, level, mid, save (mittlere Ersparnis in m), top (größte), sides}
## sides[i]: {pos (Haltepunkt am Ufer), pts (Stichpiste vom Netz zum Ufer)}

const COUNT := 2
const RISE := 2.5              ## Fahrbahn über dem Wasserspiegel
const BANK := 10.0             ## Abstand der Brückenköpfe vom Uferrand
const RAMP := 16.0             ## gerade, ebene Anfahrt vor der Brücke
const HALF_W := 2.35           ## halbe Breite zwischen den Geländern


static func plan(w: WorldGen) -> void:
	w.bridges.clear()
	w.spurs.clear()
	var links: Array = []             ## je Punkt [[Nachbar, Meter], ...]
	var pts := PackedVector2Array()
	_network(w, links, pts)
	var fords := PackedVector2Array()
	for r in w.roads:
		for p: Vector2 in r.pts:
			if w.river_dist(p.x, p.y) < 14.0:
				fords.append(p)
	# Erst wählerisch, dann großzügiger, damit jede Karte ihre Brücken bekommt
	for lax in 3:
		var cand: Array[Dictionary] = []
		for j in range(110, WorldGen.N - 110, 9):
			var c := _look(w, j, fords, pts, lax)
			if not c.is_empty():
				cand.append(c)
		var far: Array[PackedFloat32Array] = []
		var tries := 0
		while w.bridges.size() < COUNT and not cand.is_empty() and tries < 40:
			tries += 1
			if far.is_empty():
				far = _distances(w, links, pts)
				_rate(w, cand, pts, far)
				cand.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.score > y.score)
			var c: Dictionary = cand.pop_front()
			if float(c.top) < [500.0, 300.0, 1.0][lax] or w.bridges.any(func(o: Dictionary) -> bool: return WorldGen.flat_dist(o.mid, c.mid) < 500.0):
				continue
			if _lay(w, c, pts):
				var d := float(c.way) + float(c.len)
				(links[c.near[0]] as Array).append([c.near[1], d])
				(links[c.near[1]] as Array).append([c.near[0], d])
				far = []


## Pisten als Netz, auf dem sich Fahrstrecken messen lassen
static func _network(w: WorldGen, links: Array, pts: PackedVector2Array) -> void:
	var ends: Array[int] = []
	var join := func(a: int, b: int) -> void:
		var d := pts[a].distance_to(pts[b])
		(links[a] as Array).append([b, d])
		(links[b] as Array).append([a, d])
	for r in w.roads:
		var l: PackedVector2Array = r.pts
		var last := -1
		for i in l.size():
			if i % 10 != 0 and i != l.size() - 1:
				continue
			pts.append(l[i])
			links.append([])
			if last >= 0:
				join.call(last, pts.size() - 1)
			else:
				ends.append(pts.size() - 1)
			last = pts.size() - 1
		ends.append(last)
	for e in ends:
		for i in pts.size():
			if i != e and pts[i].distance_to(pts[e]) < 24.0:
				join.call(e, i)


## Fahrstrecke von jedem Ort zu jedem Punkt des Netzes
static func _distances(w: WorldGen, links: Array, pts: PackedVector2Array) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for p in w.places:
		var at := Vector2(p.pos.x, p.pos.z)
		var from := 0
		for i in pts.size():
			if pts[i].distance_squared_to(at) < pts[from].distance_squared_to(at):
				from = i
		var d := PackedFloat32Array()
		d.resize(pts.size())
		d.fill(1e9)
		d[from] = 0.0
		var todo: Array[int] = [from]
		var n := 0
		while n < todo.size():
			var a := todo[n]
			n += 1
			for l: Array in links[a]:
				var x := d[a] + float(l[1])
				if x < d[l[0]] - 0.5:
					d[l[0]] = x
					todo.append(l[0])
		out.append(d)
	return out


## Je Stelle die Verbindung suchen, die am meisten Umweg spart, und messen, was sie allen Fahrten
## zwischen Orten beider Seiten im Mittel bringt
static func _rate(w: WorldGen, cand: Array[Dictionary], pts: PackedVector2Array, far: Array[PackedFloat32Array]) -> void:
	var hub := far.map(func(d: PackedFloat32Array) -> int: return d.find(0.0))
	var lots: Array = [[], []]             ## Orte je Seite
	for a in far.size():
		(lots[0 if w.places[a].pos.x < _river(w, w.places[a].pos.z) else 1] as Array).append(a)
	var use: Array = [[], []]              ## Netzpunkte je Seite
	for i in pts.size():
		var o := pts[i].x - _river(w, pts[i].y)
		if absf(o) > 30.0:
			(use[0 if o < 0.0 else 1] as Array).append(i)
	for c in cand:
		var best: Array = [{}, {}]         ## Ort -> [Weg bis zur Brücke, Netzpunkt]
		for s in 2:
			var e := Vector2(c.mid.x, c.mid.z) + Vector2(c.dir.x, c.dir.z) * (float(c.len) * 0.5) * (-1.0 if s == 0 else 1.0)
			var close := PackedInt32Array()
			var extra := PackedFloat64Array()
			for i: int in use[s]:
				var d := pts[i].distance_to(e)
				if d < 1200.0:
					close.append(i)
					extra.append(d * 1.3)
			for a: int in lots[s]:
				var f := far[a]
				var least := 1e9
				var at := -1
				for u in close.size():
					var v := f[close[u]] + extra[u]
					if v < least:
						least = v
						at = close[u]
				best[s][a] = [least, at]
		c["near"] = [-1, -1]
		c["save"] = 0.0
		c["top"] = 0.0
		c["score"] = -1e9
		var top := 0.0
		for a: int in best[0]:
			for b: int in best[1]:
				var g: float = far[a][hub[b]] - float(best[0][a][0]) - float(best[1][b][0]) - float(c.len)
				if g > top:
					top = g
					c.near = [best[0][a][1], best[1][b][1]]
		if top <= 0.0 or c.near[0] < 0 or c.near[1] < 0:
			continue
		var way := 0.0
		for s in 2:
			way += pts[c.near[s]].distance_to(Vector2(c.mid.x, c.mid.z)) * 1.2
		c["way"] = way
		var sum := 0.0
		for a: int in lots[0]:
			for b: int in lots[1]:
				sum += maxf(far[a][hub[b]] - (far[a][c.near[0]] + way + far[b][c.near[1]]), 0.0)
		c.top = top
		c.save = sum / maxf((lots[0] as Array).size() * (lots[1] as Array).size(), 1.0)
		c.score = float(c.save) + top * 0.25 - way * 0.12 - float(c.rough) * 40.0


static func _river(w: WorldGen, z: float) -> float:
	return w._river_x[clampi(roundi((z + WorldGen.HALF) / WorldGen.CELL), 0, WorldGen.N - 1)]


static func _look(w: WorldGen, j: int, fords: PackedVector2Array, pts: PackedVector2Array, lax: int) -> Dictionary:
	var rw := w._river_w[j]
	if rw > 12.0 + lax:
		return {}
	var c := Vector2(w._river_x[j], WorldGen.z_of(j))
	var s := (w._river_x[j + 5] - w._river_x[j - 5]) / (10.0 * WorldGen.CELL)
	var n := Vector2(1.0, -s).normalized()
	for f in fords:
		if f.distance_to(c) < 300.0 - 90.0 * lax:
			return {}
	var level := w._river_h[j] + RISE
	var o := {"level": level, "dir": Vector3(n.x, 0, n.y), "mid": Vector3(c.x, level, c.y), "len": (rw + BANK) * 2.0, "rough": 0.0}
	for side: float in [-1.0, 1.0]:
		var e := c + n * side * (rw + BANK)
		for d: float in [0.0, 12.0, 24.0]:
			var p := e + n * side * d
			var h := w.height_at(p.x, p.y)
			if absf(h - level) > 3.4 + lax or w._blocked(p.x, p.y, 40.0) or w.road_dist(p.x, p.y) < 18.0:
				return {}
			o.rough = maxf(o.rough, absf(h - level))
		for t in w.trials:
			if WorldGen.flat_dist(t.pos, Vector3(e.x, 0, e.y)) < float(t.r) + 45.0:
				return {}
	return o


static func _lay(w: WorldGen, c: Dictionary, pts: PackedVector2Array) -> bool:
	var dir: Vector3 = c.dir
	var half: Vector3 = dir * float(c.len) * 0.5
	var sides: Array = []
	for i in 2:
		var out := dir * (-1.0 if i == 0 else 1.0)
		var e: Vector3 = (c.mid as Vector3) + (-half if i == 0 else half)
		var p := _path(w, e + out * RAMP, pts[c.near[i]])
		if p.is_empty():
			return false
		for k in range(3, -1, -1):
			var q := e + out * (RAMP * k / 4.0)
			p.append(Vector2(q.x, q.z))
		sides.append({"pts": p, "pos": e + out * 13.0, "end": e})
	var id := w.bridges.size()
	var rn := RoadNetwork.new(w, null)
	var hit := {}
	for i in 2:
		var p: PackedVector2Array = sides[i].pts
		var hs := PackedFloat32Array()
		var fix := {0: true}
		for q in p:
			hs.append(w.height_at(q.x, q.y))
		for k in range(p.size() - 4, p.size()):
			hs[k] = c.level
			fix[k] = true
		for t in 60:
			var q := hs.duplicate()
			for k in range(1, hs.size() - 1):
				if not fix.has(k):
					q[k] = (hs[k - 1] + hs[k] + hs[k + 1]) / 3.0
			hs = q
		hit.merge(rn._carve(p, hs, 1, 4.4, 9.0))
		w.spurs.append({"pts": p, "kind": 1, "bridge": id, "side": i})
		sides[i].pos = w.ground(sides[i].pos.x, sides[i].pos.z)
	_repaint(w, hit)
	w.bridges.append({"id": id, "name": ["Regenbogenbrücke", "Marulabrücke"][id % 2], "a": (c.mid as Vector3) - half, "b": (c.mid as Vector3) + half, "dir": dir, "len": c.len, "level": c.level, "mid": c.mid, "save": c.save, "top": c.top, "sides": sides})
	return true


## Weg über das Raster der Pisten bis zur ersten vorhandenen Piste, geglättet, vom Netz zum Ufer
static func _path(w: WorldGen, from: Vector3, to: Vector2) -> PackedVector2Array:
	var g := w._grid
	var a := RoadNetwork.to_cell(from.x, from.z)
	var b := RoadNetwork.to_cell(to.x, to.y)
	var box := Rect2i(a, Vector2i.ONE).expand(b).grow(14).intersection(Rect2i(0, 0, RoadNetwork.G, RoadNetwork.G))
	var shut: Array[Vector2i] = []
	var holes: Array[Vector3] = []
	for m in w.muds + w.trials:
		holes.append(Vector3(m.pos.x, pow(float(m.r) + 26.0, 2.0), m.pos.z))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var k := Vector2i(x, y)
			if g.is_point_solid(k):
				continue
			var p := RoadNetwork.to_world(k)
			var bad := w.river_dist(p.x, p.y) < 30.0 and k != a or w._blocked(p.x, p.y, 24.0)
			if w.road_dist(p.x, p.y) < 14.0:
				continue
			if not bad:
				for m in holes:
					if (m.x - p.x) * (m.x - p.x) + (m.z - p.y) * (m.z - p.y) < m.y:
						bad = true
						break
			if bad and k != b:
				shut.append(k)
	for k in shut:
		g.set_point_solid(k, true)
	var cells := g.get_id_path(a, b) if not g.is_point_solid(a) else ([] as Array[Vector2i])
	for k in shut:
		g.set_point_solid(k, false)
	var out := PackedVector2Array()
	if cells.size() < 2:
		return out
	out.append(Vector2(from.x, from.z))
	for i in range(1, cells.size()):
		var p := RoadNetwork.to_world(cells[i])
		if p.distance_to(out[0]) < 14.0:
			continue
		out.append(p)
		if w.road_dist(p.x, p.y) < 9.0:
			break
	# Genau auf die Piste führen
	var end := out[-1]
	var bd := INF
	for r in w.roads + w.spurs:
		for q: Vector2 in r.pts:
			if q.distance_to(out[-1]) < bd:
				bd = q.distance_to(out[-1])
				end = q
	if bd > 40.0 or out.size() < 2:
		return PackedVector2Array()
	out[-1] = end
	for t in 4:
		var q := out.duplicate()
		for i in range(1, out.size() - 1):
			q[i] = (out[i - 1] + out[i] * 2.0 + out[i + 1]) * 0.25
		out = q
	for t in 2:
		var q := PackedVector2Array([out[0]])
		for i in out.size() - 1:
			q.append(out[i].lerp(out[i + 1], 0.25))
			q.append(out[i].lerp(out[i + 1], 0.75))
		q.append(out[-1])
		out = q
	out.reverse()
	return out


## Boden, Pflanzen und Hindernisse entlang der neuen Pisten anpassen
static func _repaint(w: WorldGen, hit: Dictionary) -> void:
	var rows := {}
	for k: int in hit:
		var j := k / WorldGen.N
		var i := k % WorldGen.N
		var r: Vector2i = rows.get(j, Vector2i(i, i))
		rows[j] = Vector2i(mini(r.x, i), maxi(r.y, i))
	w._rows.resize(WorldGen.N)
	for j: int in rows:
		w._surface_row(j, (rows[j] as Vector2i).x, (rows[j] as Vector2i).y + 1)
	for k: int in hit:
		var j := k / WorldGen.N
		var i := k % WorldGen.N
		if w.surf[k] == WorldGen.Surf.MUD or w.tread[k] > 0:
			continue
		var r: Array = w._rows[j]
		w.surf[k] = r[0][i]
		for q in 3:
			w.colors[k * 3 + q] = r[1][i * 3 + q]
	w._rows.clear()
	var tiles := {}
	var cols := {}
	for k: int in hit:
		var x := (k % WorldGen.N) * WorldGen.CELL - WorldGen.HALF
		var z := (k / WorldGen.N) * WorldGen.CELL - WorldGen.HALF
		tiles[Vector2i(floori(x / WorldGen.TILE), floori(z / WorldGen.TILE))] = true
		cols[Vector2i(floori(x / WorldGen.COL_TILE), floori(z / WorldGen.COL_TILE))] = true
	for t: Vector2i in tiles:
		var d: Dictionary = w.scatter.get(t, {})
		for kind: String in d.keys():
			var keep: Array = []
			for xf: Transform3D in d[kind]:
				if not hit.has(w.idx(xf.origin.x, xf.origin.z)):
					keep.append(xf)
				elif w.road_dist(xf.origin.x, xf.origin.z) > 7.5:
					xf.origin.y = w.height_at(xf.origin.x, xf.origin.z) - 0.1
					keep.append(xf)
			if keep.is_empty():
				d.erase(kind)
			else:
				d[kind] = keep
	for t: Vector2i in cols:
		if not w.colliders.has(t):
			continue
		var keep: Array = []
		for o: Dictionary in w.colliders[t]:
			if hit.has(w.idx(o.pos.x, o.pos.z)):
				if w.road_dist(o.pos.x, o.pos.z) <= 7.5:
					continue
				o.pos.y = w.height_at(o.pos.x, o.pos.z) - 0.1
			keep.append(o)
		w.colliders[t] = keep
