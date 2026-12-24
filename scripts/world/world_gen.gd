class_name WorldGen
extends RefCounted
## Erzeugt aus einem Seed die komplette Karte als reine Daten (threadsicher, ohne Nodes).

const N := 1025
const CELL := 4.0
const HALF := 2048.0
const SIZE_M := 4096.0
const TILE := 256.0
const COL_TILE := 64.0
const ROAD_MAX := 24.0

enum Surf { ROAD, TRACK, EARTH, GRASS, SAND, MUD, ROCK, WATER }

const STAGES: Array[String] = ["Flussbett wird gegraben", "Savanne wird ausgerollt", "Dörfer werden gebaut", "Pisten werden geschoben", "Gras wächst", "Akazien werden gepflanzt", "Fertig"]

const VILLAGE_NAMES: Array[String] = ["Kijani", "Mbali", "Jua Kali", "Tamaro", "Nyasi", "Upepo", "Mawe Matatu", "Asali", "Pembe", "Tulivu", "Korongo", "Mbuyuni"]

var seed_value := 0
var progress := 0.0
var cancelled := false        ## Ergebnis wird nicht mehr gebraucht, so früh wie möglich aufhören
var _stage := 0


## Text zum Ladefortschritt. Der Generator schreibt nur Zahlen, weil Zeichenketten
## beim gleichzeitigen Lesen aus dem Hauptthread zum Absturz führen.
func get_status() -> String:
	return STAGES[_stage]


var heights := PackedFloat32Array()
var surf := PackedByteArray()
var road_d := PackedFloat32Array()
var road_k := PackedByteArray()
var colors := PackedByteArray()
var tread := PackedByteArray()        ## Wie festgetreten der Boden ist (0 bis 15), nur für die Grafik

## Orte: {id, kind, name, pos, r, yaw}
var places: Array[Dictionary] = []
## Wasserstellen: {pos, r, level}
var waters: Array[Dictionary] = []
var muds: Array[Dictionary] = []
var trials: Array[Dictionary] = []       ## Schlüsselstellen, siehe trials.gd
var _trial_tiles: Dictionary = {}
var peaks: Array[Dictionary] = []
var roads: Array[Dictionary] = []
var bridges: Array[Dictionary] = []      ## Stellen für neue Brücken, siehe bridges.gd
var spurs: Array[Dictionary] = []        ## Stichpisten dorthin: {pts, kind, bridge, side}
var decks: Array[Dictionary] = []        ## befahrbare Brücken, erst nach dem Bau
var herd_spots: Array[Dictionary] = []
var wild_spots: Array[Dictionary] = []   ## Tiere mit eigenem Verhalten (Wasser, Luft, Bau)
## Vector2i(Kachel) -> {Art: Array[Transform3D]}
var scatter: Dictionary = {}
## Vector2i(64-m-Kachel) -> Array[{pos, r, h, kind}]
var colliders: Dictionary = {}

var _rows: Array = []
var _low := FastNoiseLite.new()
var _mid := FastNoiseLite.new()
var _fine := FastNoiseLite.new()
var _veg := FastNoiseLite.new()
var _river_x := PackedFloat32Array()
var _river_c := PackedFloat32Array()
var _river_h := PackedFloat32Array()      ## Wasserspiegel
var _river_w := PackedFloat32Array()      ## halbe Breite
var river_flow := 1.0
var _grid: AStarGrid2D


func _init(s: int) -> void:
	seed_value = s


## Im Browser gibt es keine Threads: dann zwischendurch Bilder zeichnen lassen.
var tree: SceneTree


func _pause() -> void:
	if tree != null:
		await tree.process_frame


func _all_rows(f: Callable) -> void:
	_rows.clear()
	_rows.resize(N)
	if tree == null:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(f, N, -1, true))
		return
	var from := progress
	var t := Time.get_ticks_msec()
	for j in N:
		if cancelled:
			return
		f.call(j)
		if Time.get_ticks_msec() - t > 60:
			progress = from + 0.18 * j / N
			await tree.process_frame
			t = Time.get_ticks_msec()


func generate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_value)
	_setup_noise(rng)
	_step(0.02, 0)
	_make_river(rng)
	_step(0.05, 1)
	await _pause()
	heights = await _float_rows(_height_row)
	if cancelled:
		return
	road_d.resize(N * N)
	road_d.fill(ROAD_MAX)
	road_k.resize(N * N)
	_step(0.3, 2)
	await _pause()
	_make_places(rng)
	_make_waters(rng)
	_make_peaks(rng)
	_step(0.4, 3)
	await _pause()
	if cancelled:
		return
	RoadNetwork.new(self, rng).build()
	_make_stations()
	_make_mud(rng)
	_step(0.6, 4)
	await _pause()
	if cancelled:
		return
	await _make_surface()
	_step(0.8, 5)
	await _pause()
	if cancelled:
		return
	_make_scatter(rng)
	await _pause()
	_make_shore(rng)
	_make_herds(rng)
	_make_wildlife()
	Trials.find(self)
	Bridges.plan(self)
	_step(1.0, 6)


func _step(p: float, stage: int) -> void:
	progress = p
	_stage = stage


func _setup_noise(rng: RandomNumberGenerator) -> void:
	for n: FastNoiseLite in [_low, _mid, _fine, _veg]:
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = rng.randi() & 0x7fffffff
	_low.frequency = 1.0 / 1300.0
	_low.fractal_octaves = 3
	_mid.frequency = 1.0 / 260.0
	_mid.fractal_octaves = 2
	_fine.frequency = 1.0 / 45.0
	_fine.fractal_octaves = 2
	_veg.frequency = 1.0 / 170.0
	_veg.fractal_octaves = 3


func _float_rows(f: Callable) -> PackedFloat32Array:
	await _all_rows(f)
	var out := PackedFloat32Array()
	if cancelled:
		_rows.clear()
		return out
	for r: PackedFloat32Array in _rows:
		out.append_array(r)
	_rows.clear()
	return out


func _make_river(rng: RandomNumberGenerator) -> void:
	var x0 := rng.randf_range(-450.0, 450.0)
	var raw := PackedFloat32Array()
	for j in N:
		var z := j * CELL - HALF
		var x := x0 + _low.get_noise_2d(z * 1.4, 9000.0) * 700.0 + _mid.get_noise_2d(z, 5000.0) * 70.0
		_river_x.append(x)
		raw.append(_low.get_noise_2d(x, z) * 34.0 - 5.5)
	for j in N:
		var a := maxi(j - 1, 0)
		var b := mini(j + 1, N - 1)
		var s := (_river_x[b] - _river_x[a]) / ((b - a) * CELL)
		_river_c.append(1.0 / sqrt(1.0 + s * s))
		_river_w.append(10.5 + 4.5 * _mid.get_noise_2d(z_of(j) * 0.9, 777.0))
	# Wasser fließt nur bergab: Richtung mit dem kleineren Geländeeinschnitt wählen
	var down := _descend(raw, false)
	var up := _descend(raw, true)
	var cd := 0.0
	var cu := 0.0
	for j in N:
		cd += raw[j] - down[j]
		cu += raw[j] - up[j]
	river_flow = 1.0 if cd <= cu else -1.0
	var lv := down if cd <= cu else up
	for t in 3:
		var q := PackedFloat32Array()
		for j in N:
			var sum := 0.0
			var cnt := 0
			for k in range(maxi(j - 24, 0), mini(j + 25, N), 4):
				sum += lv[k]
				cnt += 1
			q.append(sum / cnt)
		lv = q
	_river_h = lv


static func z_of(j: int) -> float:
	return j * CELL - HALF


func _descend(raw: PackedFloat32Array, backwards: bool) -> PackedFloat32Array:
	var o := raw.duplicate()
	for n in range(1, N):
		var j := N - 1 - n if backwards else n
		var p := j + 1 if backwards else j - 1
		o[j] = minf(raw[j], o[p] - 0.0025)
	return o


## Wasserspiegel an dieser Stelle, -INF ohne Gewässer.
func water_level(x: float, z: float) -> float:
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var j := int(fz)
	var lv := -INF
	if river_dist(x, z) < _river_w[j] + 8.0:
		lv = lerpf(_river_h[j], _river_h[j + 1], fz - j)
	for w in waters:
		if Vector2(w.pos.x - x, w.pos.z - z).length_squared() < pow(float(w.r) + 8.0, 2.0):
			lv = maxf(lv, w.level)
	return lv


func water_depth(x: float, z: float) -> float:
	return maxf(water_level(x, z) - height_at(x, z), 0.0)


func river_dist(x: float, z: float) -> float:
	var j := clampi(roundi((z + HALF) / CELL), 0, N - 1)
	return absf(x - _river_x[j]) * _river_c[j]


func _height_row(j: int) -> void:
	var row := PackedFloat32Array()
	row.resize(N)
	var z := j * CELL - HALF
	var rx := _river_x[j]
	var rc := _river_c[j]
	var rh := _river_h[j]
	var rw := _river_w[j]
	for i in N:
		var x := i * CELL - HALF
		var f := _fine.get_noise_2d(x, z)
		var h := _low.get_noise_2d(x, z) * 34.0 + _mid.get_noise_2d(x, z) * 7.0 + f * 0.9
		var rd := absf(x - rx) * rc
		if rd < 260.0:
			var bank := rh + 0.55 + f * 0.25
			h = lerpf(bank, maxf(h, bank), smoothstep(rw + 14.0, 260.0, rd))
			h -= 1.5 * (1.0 - smoothstep(rw * 0.35, rw + 5.0, rd))
		var edge := HALF - maxf(absf(x), absf(z))
		if edge < 230.0:
			var e := 1.0 - smoothstep(0.0, 230.0, edge + f * 25.0)
			h += e * (150.0 + 40.0 * _mid.get_noise_2d(x * 2.0, z * 2.0))
		row[i] = h
	_rows[j] = row


# --- Abfragen -------------------------------------------------------------

func idx(x: float, z: float) -> int:
	return clampi(roundi((z + HALF) / CELL), 0, N - 1) * N + clampi(roundi((x + HALF) / CELL), 0, N - 1)


## Höhe exakt auf den sichtbaren Dreiecken (Diagonale von (1,0) nach (0,1)).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var k := j * N + i
	var b := heights[k + 1]
	var c := heights[k + N]
	if u + v <= 1.0:
		var a := heights[k]
		return a + (b - a) * u + (c - a) * v
	var d := heights[k + N + 1]
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


func normal_at(x: float, z: float) -> Vector3:
	var e := 2.0
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()


func slope_at(x: float, z: float) -> float:
	var n := normal_at(x, z)
	return sqrt(maxf(0.0, 1.0 - n.y * n.y)) / maxf(n.y, 0.01)


func road_dist(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / CELL, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	var k := j * N + i
	return lerpf(lerpf(road_d[k], road_d[k + 1], fx - i), lerpf(road_d[k + N], road_d[k + N + 1], fx - i), fz - j)


## 0 Piste, 1 Fahrspur
func road_kind(x: float, z: float) -> int:
	return road_k[clampi(roundi((z + HALF) / CELL), 0, N - 1) * N + clampi(roundi((x + HALF) / CELL), 0, N - 1)]


## Fahrbahn einer fertigen Brücke an dieser Stelle: Höhe der Bohlen, -INF wenn dort keine ist
func deck_at(x: float, z: float) -> float:
	for d in decks:
		var p := Vector2(x - d.mid.x, z - d.mid.z)
		var n := Vector2(d.dir.x, d.dir.z)
		if absf(p.dot(n)) < float(d.len) * 0.5 + 1.4 and absf(p.cross(n)) < Bridges.HALF_W + 0.3:
			return float(d.top)
	return -INF


## Wie ground(), aber oben auf der Brücke
func floor_at(x: float, z: float) -> Vector3:
	return Vector3(x, maxf(height_at(x, z), deck_at(x, z)), z)


func surface_at(x: float, z: float) -> int:
	var k := idx(x, z)
	var s := surf[k]
	if s == Surf.MUD or s == Surf.WATER:
		return s
	if road_dist(x, z) < 3.4:
		return Surf.TRACK if road_k[k] == 1 else Surf.ROAD
	return s


## Schlüsselstelle unter diesem Punkt: [Art, Tiefe 0 bis 1], leer wenn keine
func trial_at(x: float, z: float) -> Array:
	for t: Dictionary in _trial_tiles.get(Vector2i(floori(x / COL_TILE), floori(z / COL_TILE)), []):
		var d := Vector2(x - t.pos.x, z - t.pos.z).length()
		if d < float(t.r):
			return [t.kind, float(t.depth) * (1.0 - smoothstep(float(t.r) * 0.7, float(t.r), d))]
	return []


func nearest_place(p: Vector3) -> Dictionary:
	var best: Dictionary = places[0]
	for pl in places:
		if flat_dist(pl.pos, p) < flat_dist(best.pos, p):
			best = pl
	return best


## Nächster Ort mit Zapfsäule
func nearest_fuel(p: Vector3) -> Dictionary:
	var best := {}
	for pl in places:
		if (pl.kind == "fuel" or pl.kind == "garage") and (best.is_empty() or flat_dist(pl.pos, p) < flat_dist(best.pos, p)):
			best = pl
	return best


func place_of_kind(kind: String) -> Dictionary:
	for pl in places:
		if pl.kind == kind:
			return pl
	return places[0]


## Ortsnamen im Satz: „nach Kijani“, aber „zur Rangerstation“
static func to(p: Dictionary) -> String:
	return ("nach " if p.kind == "village" else "zur ") + str(p.name)


static func at(p: Dictionary) -> String:
	return ("in " if p.kind == "village" else "an der ") + str(p.name)


static func in_yard(p: Dictionary) -> String:
	return ("im Hof von " if p.kind == "village" else "im Hof der ") + str(p.name)


static func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Zufälliger, erreichbarer Punkt abseits von Orten; {} falls keiner gefunden wurde.
func random_spot(rng: RandomNumberGenerator, center: Vector3, rmin: float, rmax: float, max_slope := 0.16) -> Dictionary:
	for t in 200:
		var a := rng.randf() * TAU
		var d := rng.randf_range(rmin, rmax)
		var x := center.x + cos(a) * d
		var z := center.z + sin(a) * d
		if maxf(absf(x), absf(z)) > HALF - 330.0 or slope_at(x, z) > max_slope:
			continue
		if river_dist(x, z) < 45.0 or road_dist(x, z) < 14.0 or _blocked(x, z, 25.0):
			continue
		var s := surface_at(x, z)
		if s == Surf.WATER or s == Surf.ROCK:
			continue
		var p := ground(x, z)
		if not reachable(p):
			continue
		return {"pos": p}
	return {}


func _blocked(x: float, z: float, margin: float) -> bool:
	var p := Vector3(x, 0, z)
	for pl in places:
		if flat_dist(pl.pos, p) < float(pl.r) + margin:
			return true
	for w in waters:
		if flat_dist(w.pos, p) < float(w.r) + margin:
			return true
	return false


func reachable(p: Vector3) -> bool:
	if _grid == null:
		return false
	var a := RoadNetwork.to_cell(p.x, p.z)
	var b := RoadNetwork.to_cell(places[0].pos.x, places[0].pos.z)
	if _grid.is_point_solid(a):
		return false
	return not _grid.get_id_path(b, a).is_empty()


# --- Bausteine ------------------------------------------------------------

func _spread(pt: Vector2, r: float) -> float:
	var lo := INF
	var hi := -INF
	for k in 12:
		var a := TAU * k / 12.0
		for q: float in [0.5, 1.0]:
			var h := height_at(pt.x + cos(a) * r * q, pt.y + sin(a) * r * q)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo


func _make_places(rng: RandomNumberGenerator) -> void:
	var kinds: Array[String] = ["garage", "clinic", "ranger"]
	for k in rng.randi_range(5, 7):
		kinds.append("village")
	var names: Array[String] = VILLAGE_NAMES.duplicate()
	for i in range(names.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = names[i]
		names[i] = names[j]
		names[j] = tmp
	for kind in kinds:
		var r := 46.0 if kind == "village" else 36.0
		var min_d := 820.0
		var lim := 0.0
		var found := Vector2.ZERO
		while true:
			var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (HALF - 420.0)
			if kind == "garage":
				p *= 0.45
			min_d -= 1.0
			lim += 0.02
			if river_dist(p.x, p.y) < 150.0 or _spread(p, r + 15.0) > 5.0 + lim:
				continue
			var ok := true
			for o in places:
				if Vector2(o.pos.x, o.pos.z).distance_to(p) < maxf(min_d, 260.0):
					ok = false
			if ok:
				found = p
				break
		var title: String = {"garage": "Werkstatt Msafiri", "clinic": "Buschklinik", "ranger": "Rangerstation"}.get(kind, "")
		if title == "":
			title = names.pop_back()
		var h := 0.0
		for k in 8:
			h += height_at(found.x + cos(TAU * k / 8.0) * r * 0.6, found.y + sin(TAU * k / 8.0) * r * 0.6) / 8.0
		_flatten(found, r, 45.0, h)
		places.append({"id": places.size(), "kind": kind, "name": title, "pos": Vector3(found.x, h, found.y), "r": r, "yaw": rng.randf() * TAU})


func _flatten(c: Vector2, r: float, blend: float, h: float) -> void:
	_each(c, r + blend, func(k: int, d: float) -> void:
		heights[k] = lerpf(h, heights[k], smoothstep(r, r + blend, d)))


func _each(c: Vector2, r: float, f: Callable) -> void:
	var i0 := maxi(int((c.x - r + HALF) / CELL), 0)
	var i1 := mini(int((c.x + r + HALF) / CELL) + 1, N - 1)
	var j0 := maxi(int((c.y - r + HALF) / CELL), 0)
	var j1 := mini(int((c.y + r + HALF) / CELL) + 1, N - 1)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var d := Vector2(i * CELL - HALF, j * CELL - HALF).distance_to(c)
			if d <= r:
				f.call(j * N + i, d)


func _make_waters(rng: RandomNumberGenerator) -> void:
	var tries := 0
	while waters.size() < 5 and tries < 5000:
		tries += 1
		# Das erste Gewässer ist ein See, der Rest sind Wasserlöcher
		var lake := waters.is_empty() and tries < 1500
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (HALF - (560.0 if lake else 450.0))
		var r := rng.randf_range(75.0, 105.0) if lake else rng.randf_range(20.0, 32.0)
		if river_dist(p.x, p.y) < 130.0 + r or _blocked(p.x, p.y, 130.0 + r) or _spread(p, r + 20.0) > (12.0 if lake else 5.0) + tries * 0.004:
			continue
		var ok := true
		for w in waters:
			if flat_dist(w.pos, Vector3(p.x, 0, p.y)) < 700.0:
				ok = false
		if not ok:
			continue
		var h := height_at(p.x, p.y)
		var wob := r * (0.55 if lake else 0.3)
		var freq := 2.0 if lake else 4.5
		_flatten(p, r + 14.0, 80.0 if lake else 40.0, h)
		_each(p, r + 6.0, func(k: int, d: float) -> void:
			var q := d + (_mid.get_noise_2d((k % N) * CELL * freq, (k / N) * CELL * freq) + 0.25) * wob
			q = maxf(q, d - (r + 6.0 - d))
			heights[k] -= 1.6 * (1.0 - smoothstep(r * 0.35, r + 5.0, q)))
		waters.append({"pos": Vector3(p.x, h, p.y), "r": r, "level": h - 0.42, "lake": lake})


func _make_peaks(rng: RandomNumberGenerator) -> void:
	var tries := 0
	var want := rng.randi_range(12, 17)
	while peaks.size() < want and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (HALF - 260.0)
		var r := rng.randf_range(55.0, 170.0)
		if river_dist(p.x, p.y) < r + 60.0 or _blocked(p.x, p.y, r + 60.0):
			continue
		var ht := r * rng.randf_range(0.45, 0.75)
		var kx := rng.randf_range(0.0, 900.0)
		_each(p, r * 1.25, func(k: int, d: float) -> void:
			var x := (k % N) * CELL
			var z := (k / N) * CELL
			var n := _fine.get_noise_2d(x + kx, z) * 0.22 + _mid.get_noise_2d(x * 3.0, z * 3.0 + kx) * 0.18
			var q := clampf(1.0 - d / r + n, 0.0, 1.0)
			heights[k] += ht * smoothstep(0.0, 0.62, q) * (0.82 + 0.18 * q + n * 0.4))
		peaks.append({"pos": Vector3(p.x, 0, p.y), "r": r})


## Zwei Tankstellen an Pisten, möglichst weit weg von der nächsten Zapfsäule.
func _make_stations() -> void:
	for title: String in ["Tankstelle Simba", "Tankstelle Twiga"]:
		var best := Vector2.INF
		var score := -INF
		for r in roads:
			var pts: PackedVector2Array = r.pts
			for i in range(6, pts.size() - 6, 3):
				var p := pts[i]
				if maxf(absf(p.x), absf(p.y)) > HALF - 380.0 or river_dist(p.x, p.y) < 130.0:
					continue
				var pump := INF
				var other := INF
				for pl in places:
					var d := Vector2(pl.pos.x, pl.pos.z).distance_to(p)
					other = minf(other, d)
					if pl.kind == "fuel" or pl.kind == "garage":
						pump = minf(pump, d)
				var s := minf(pump, 1500.0) - maxf(420.0 - other, 0.0) * 3.0 - (0.0 if r.kind == 0 else 150.0)
				if s <= score or other < 240.0 or _blocked(p.x, p.y, 45.0):
					continue
				s -= maxf(_spread(p, 28.0) - 1.5, 0.0) * 260.0
				if s > score:
					score = s
					best = p
		if best == Vector2.INF:
			continue
		var h := height_at(best.x, best.y)
		_flatten(best, 24.0, 30.0, h)
		places.append({"id": places.size(), "kind": "fuel", "name": title, "pos": Vector3(best.x, h, best.y), "r": 26.0, "yaw": 0.0})


func _make_mud(rng: RandomNumberGenerator) -> void:
	var tries := 0
	while muds.size() < 26 and tries < 4000:
		tries += 1
		var p := Vector2.ZERO
		if muds.size() < 9 and not roads.is_empty():
			# Schlammlöcher auf schwachen Fahrspuren
			var r0: Dictionary = roads[rng.randi() % roads.size()]
			var pts: PackedVector2Array = r0.pts
			if r0.kind != 1 or pts.size() < 40:
				continue
			p = pts[rng.randi_range(15, pts.size() - 16)]
		else:
			p = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (HALF - 400.0)
			if road_dist(p.x, p.y) < 20.0:
				continue
		if _blocked(p.x, p.y, 60.0) or slope_at(p.x, p.y) > 0.08 or river_dist(p.x, p.y) < 60.0:
			continue
		var r := rng.randf_range(8.0, 15.0)
		_each(p, r + 5.0, func(k: int, d: float) -> void:
			heights[k] -= 0.45 * (1.0 - smoothstep(r * 0.3, r + 5.0, d)))
		muds.append({"pos": ground(p.x, p.y), "r": r})


func _make_surface() -> void:
	await _all_rows(_surface_row)
	if cancelled:
		_rows.clear()
		return
	for r: Array in _rows:
		surf.append_array(r[0] as PackedByteArray)
		colors.append_array(r[1] as PackedByteArray)
	_rows.clear()
	tread.resize(N * N)
	# Festgetretene Erde zwischen den Hütten
	for pl in places:
		var c := Vector2(pl.pos.x, pl.pos.z)
		_each(c, float(pl.r) + 6.0, func(k: int, d: float) -> void:
			if surf[k] != Surf.GRASS and surf[k] != Surf.EARTH:
				return
			var x := (k % N) * CELL - HALF
			var z := (k / N) * CELL - HALF
			var t := trodden(pl, x, z, d)
			tread[k] = maxi(tread[k], int(t * 15.0))
			var o := Color(0.70, 0.525, 0.36)
			for i in 3:
				colors[k * 3 + i] = int(lerpf(colors[k * 3 + i], o[i] * 255.0, t)))
	for w in waters:
		var c := Vector2(w.pos.x, w.pos.z)
		var lvl: float = w.level
		var rr: float = w.r
		_each(c, rr + 9.0, func(k: int, d: float) -> void:
			if heights[k] < lvl - 0.05:
				_paint(k, Surf.WATER, Color(0.52, 0.44, 0.29))
			elif heights[k] < lvl + 0.22 and d < rr + 5.0:
				_paint(k, Surf.MUD, Color(0.42, 0.32, 0.20)))
	for m in muds:
		_each(Vector2(m.pos.x, m.pos.z), m.r, func(k: int, _d: float) -> void:
			_paint(k, Surf.MUD, Color(0.33, 0.235, 0.15)))


## Wie blank der Boden in einem Ort getreten ist (0 bis 1)
func trodden(pl: Dictionary, x: float, z: float, d: float) -> float:
	var r: float = pl.r
	return (1.0 - smoothstep(r * 0.62, r + 4.0, d + _fine.get_noise_2d(x * 2.0, z * 2.0) * 12.0)) * 0.92


func _paint(k: int, s: int, c: Color) -> void:
	surf[k] = s
	var j := 1.0 + (float((k * 7919) % 17) / 17.0 - 0.5) * 0.12
	colors[k * 3] = int(clampf(c.r * j, 0, 1) * 255)
	colors[k * 3 + 1] = int(clampf(c.g * j, 0, 1) * 255)
	colors[k * 3 + 2] = int(clampf(c.b * j, 0, 1) * 255)


func _surface_row(j: int, i0 := 0, i1 := N) -> void:
	var rw := _river_w[j]
	var rh := _river_h[j]
	var sr := PackedByteArray()
	var cr := PackedByteArray()
	sr.resize(N)
	cr.resize(N * 3)
	var z := j * CELL - HALF
	for i in range(i0, i1):
		var x := i * CELL - HALF
		var k := j * N + i
		var hx := heights[k + (1 if i < N - 1 else 0)] - heights[k - (1 if i > 0 else 0)]
		var hz := heights[k + (N if j < N - 1 else 0)] - heights[k - (N if j > 0 else 0)]
		var sl := sqrt(hx * hx + hz * hz) / 8.0
		var v := _veg.get_noise_2d(x, z)
		var f := _fine.get_noise_2d(x * 1.7, z * 1.7)
		var rd := absf(x - _river_x[j]) * _river_c[j]
		var s := Surf.EARTH
		var c := Color(0.67, 0.50, 0.345)
		if sl > 0.52:
			s = Surf.ROCK
			c = Color(0.60, 0.44, 0.34).lerp(Color(0.50, 0.38, 0.32), clampf(f + 0.5, 0, 1))
		elif rd < rw + 7.0 and heights[k] < rh - 0.05:
			s = Surf.WATER
			c = Color(0.60, 0.51, 0.34)
		elif rd < rw + 7.0:
			s = Surf.SAND
			c = Color(0.86, 0.74, 0.52)
		elif v > -0.08 + f * 0.12:
			s = Surf.GRASS
			c = Color(0.76, 0.64, 0.37).lerp(Color(0.58, 0.57, 0.30), clampf(v * 1.7, 0, 1))
			if rd < 90.0:
				c = c.lerp(Color(0.44, 0.54, 0.24), 0.85 * (1.0 - rd / 90.0))
		elif v < -0.42:
			s = Surf.SAND
			c = Color(0.86, 0.70, 0.46)
		if sl > 0.3 and s != Surf.ROCK:
			c = c.lerp(Color(0.62, 0.44, 0.31), (sl - 0.3) * 3.0)
		var h := 1.0 + (float(hash(k) % 100) / 100.0 - 0.5) * 0.1
		sr[i] = s
		cr[i * 3] = int(clampf(c.r * h, 0, 1) * 255)
		cr[i * 3 + 1] = int(clampf(c.g * h, 0, 1) * 255)
		cr[i * 3 + 2] = int(clampf(c.b * h, 0, 1) * 255)
	_rows[j] = [sr, cr]


func _make_scatter(rng: RandomNumberGenerator) -> void:
	# Art: [Versuche, Mindestabstand Straße, max. Steigung, Skala min, Skala max, Stammradius, Höhe]
	var spec := {
		"acacia": [8500, 7.5, 0.4, 0.75, 1.5, 0.24, 5.0],
		"baobab": [260, 12.0, 0.25, 0.8, 1.3, 1.35, 8.0],
		"bush": [9500, 6.0, 0.5, 0.6, 1.5, 0.0, 0.0],
		"termite": [900, 6.5, 0.3, 0.7, 1.6, 0.55, 1.8],
		"rock": [3000, 6.5, 0.9, 0.5, 2.2, 0.75, 1.0],
		"deadtree": [500, 7.0, 0.35, 0.8, 1.2, 0.2, 4.0],
	}
	for kind: String in spec:
		var sp: Array = spec[kind]
		for t in int(sp[0]):
			var x := rng.randf_range(-HALF + 60.0, HALF - 60.0)
			var z := rng.randf_range(-HALF + 60.0, HALF - 60.0)
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var scl := rng.randf_range(sp[3], sp[4])
			var rd := river_dist(x, z)
			var v := _veg.get_noise_2d(x, z)
			var s: int = surf[idx(x, z)]
			if road_dist(x, z) < float(sp[1]) or s == Surf.WATER or s == Surf.MUD:
				continue
			var sl := slope_at(x, z)
			if sl > float(sp[2]) or _blocked(x, z, 6.0):
				continue
			match kind:
				"acacia", "bush":
					var dens := 0.35 + v * 1.1 + (0.5 if rd < 90.0 else 0.0)
					if roll > dens or rd < 20.0:
						continue
				"rock":
					if s != Surf.ROCK and sl < 0.2 and roll > 0.3:
						continue
				_:
					if rd < 22.0:
						continue
			var p := ground(x, z)
			p.y -= 0.08 + sl * 0.3 * scl
			var tf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scl), p)
			var tile := Vector2i(floori(x / TILE), floori(z / TILE))
			if not scatter.has(tile):
				scatter[tile] = {}
			var d: Dictionary = scatter[tile]
			if not d.has(kind):
				d[kind] = []
			(d[kind] as Array).append(tf)
			if float(sp[5]) > 0.0 and (kind != "rock" or scl > 0.65):
				var ct := Vector2i(floori(x / COL_TILE), floori(z / COL_TILE))
				if not colliders.has(ct):
					colliders[ct] = []
				(colliders[ct] as Array).append({"pos": p, "r": float(sp[5]) * scl, "h": float(sp[6]) * scl, "kind": kind})


func _add_plant(kind: String, p: Vector3, scl: float, yaw: float) -> void:
	var tile := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	if not scatter.has(tile):
		scatter[tile] = {}
	var d: Dictionary = scatter[tile]
	if not d.has(kind):
		d[kind] = []
	(d[kind] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scl), p))


## Schilf im flachen Wasser, Palmen und Ufergrün daneben.
func _make_shore(rng: RandomNumberGenerator) -> void:
	var cand: Array[Vector2] = []
	for t in 9000:
		var z := rng.randf_range(-HALF + 180.0, HALF - 180.0)
		var j := roundi((z + HALF) / CELL)
		var off := (_river_w[j] * rng.randf_range(0.55, 1.0) + rng.randf_range(0.0, 14.0)) / _river_c[j]
		cand.append(Vector2(_river_x[j] + (off if rng.randf() < 0.5 else -off), z))
	for w in waters:
		for t in int(float(w.r) * 26.0):
			var a := rng.randf() * TAU
			var d := float(w.r) * rng.randf_range(0.35, 1.0) + rng.randf_range(0.0, 14.0)
			cand.append(Vector2(w.pos.x + cos(a) * d, w.pos.z + sin(a) * d))
	for c in cand:
		var roll := rng.randf()
		var scl := rng.randf_range(0.75, 1.35)
		var yaw := rng.randf() * TAU
		var lv := water_level(c.x, c.y)
		if road_dist(c.x, c.y) < 9.0 or lv == -INF and roll > 0.2:
			continue
		var p := ground(c.x, c.y)
		var dep := lv - p.y
		var clump := _fine.get_noise_2d(c.x * 1.4, c.y * 1.4)
		if dep > -0.25 and dep < 0.5 and clump > -0.05:
			_add_plant("reed", p - Vector3(0, 0.05, 0), scl, yaw)
		elif dep < -0.3 and roll < 0.045 and slope_at(c.x, c.y) < 0.3:
			_add_plant("palm", p - Vector3(0, 0.15, 0), scl, yaw)
			var ct := Vector2i(floori(p.x / COL_TILE), floori(p.z / COL_TILE))
			if not colliders.has(ct):
				colliders[ct] = []
			(colliders[ct] as Array).append({"pos": p, "r": 0.2 * scl, "h": 5.0 * scl, "kind": "palm"})
		elif dep < -0.3 and roll < 0.16:
			_add_plant("bush", p - Vector3(0, 0.1, 0), scl * 0.8, yaw)


func _make_herds(rng: RandomNumberGenerator) -> void:
	var kinds: Array[String] = ["zebra", "giraffe", "elephant", "antelope", "antelope", "zebra", "elephant", "giraffe", "antelope", "zebra", "antelope", "buffalo", "buffalo"]
	for kind in kinds:
		var sp := random_spot(rng, Vector3.ZERO, 150.0, 1650.0)
		if not sp.is_empty():
			var n: int = {"zebra": 7, "giraffe": 4, "elephant": 5, "antelope": 9, "buffalo": 7}[kind]
			herd_spots.append({"id": herd_spots.size(), "kind": kind, "pos": sp.pos, "n": n + rng.randi_range(-1, 1)})


## Weitere Arten, jede in ihrem Lebensraum. Eigener Zufall, damit alte Karten gleich bleiben.
func _make_wildlife() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "wild"])
	# Art, Anzahl der Tiere; bewertet wird jeder Fundort nach Lebensraum
	for q: Array in [["lion", 5], ["lion", 4], ["rhino", 2], ["rhino", 3], ["wildebeest", 12], ["wildebeest", 10], ["warthog", 5], ["warthog", 4], ["warthog", 4], ["ostrich", 6], ["ostrich", 5]]:
		var best := {}
		var bs := -INF
		for t in 6:
			var sp := random_spot(rng, Vector3.ZERO, 120.0, 1650.0)
			if sp.is_empty():
				continue
			var s := _habitat(q[0], sp.pos)
			for h in herd_spots:
				s -= maxf(1.0 - flat_dist(h.pos, sp.pos) / 260.0, 0.0) * 2.0
			if s > bs:
				bs = s
				best = sp
		if not best.is_empty():
			herd_spots.append({"id": herd_spots.size(), "kind": q[0], "pos": best.pos, "n": int(q[1])})
	# Am und im Wasser
	var lake: Dictionary = waters[0] if not waters.is_empty() else {}
	for q: Array in [["hippo", 5, true], ["hippo", 4, false], ["flamingo", 22, true], ["croc", 3, true], ["croc", 4, false], ["croc", 3, false]]:
		var at := Vector3.INF
		if q[2] and not lake.is_empty():
			at = lake.pos
		else:
			for t in 60:
				var j := rng.randi_range(80, N - 81)
				if road_dist(_river_x[j], z_of(j)) > 22.0 and not _blocked(_river_x[j], z_of(j), 30.0):
					at = Vector3(_river_x[j], _river_h[j], z_of(j))
					break
		if at != Vector3.INF:
			wild_spots.append({"kind": q[0], "pos": at, "n": q[1], "r": float(lake.r) if q[2] and not lake.is_empty() else 34.0})
	# Erdmännchen am Termitenbau, Geier über den Herden
	for i in 4:
		var sp := random_spot(rng, Vector3.ZERO, 100.0, 1500.0, 0.10)
		if not sp.is_empty():
			wild_spots.append({"kind": "meerkat", "pos": sp.pos, "n": rng.randi_range(5, 8), "r": 3.0})
	for i in 5:
		var h: Dictionary = herd_spots[rng.randi() % herd_spots.size()]
		wild_spots.append({"kind": "vulture", "pos": h.pos, "n": rng.randi_range(3, 5), "r": 38.0})
	# Vögel: Kuhreiher bei den Büffeln, Kraniche am Wasser, Perlhühner und Racken in der Steppe
	for h: Dictionary in herd_spots:
		if h.kind in ["buffalo", "elephant", "wildebeest"]:
			wild_spots.append({"kind": "egret", "pos": h.pos, "n": rng.randi_range(5, 9), "r": 16.0})
	for i in 3:
		if not waters.is_empty():
			var wt: Dictionary = waters[i % waters.size()]
			wild_spots.append({"kind": "crane", "pos": wt.pos, "n": rng.randi_range(4, 7), "r": float(wt.r) + 22.0})
	for i in 14:
		var sp := random_spot(rng, Vector3.ZERO, 60.0, 1600.0, 0.14)
		if not sp.is_empty():
			var gf := i % 2 == 0
			wild_spots.append({"kind": "guinea" if gf else "roller", "pos": sp.pos, "n": rng.randi_range(7, 12) if gf else rng.randi_range(3, 6), "r": 18.0})


func _habitat(kind: String, p: Vector3) -> float:
	var s := surface_at(p.x, p.z)
	var veg := _veg.get_noise_2d(p.x, p.z)
	var water := absf(river_dist(p.x, p.z))
	for w in waters:
		water = minf(water, flat_dist(w.pos, p) - float(w.r))
	match kind:
		"wildebeest":
			return veg * 2.0 + (1.0 if s == Surf.GRASS else 0.0) + clampf(1.0 - water / 500.0, 0.0, 1.0)
		"rhino":
			return veg + clampf(1.0 - water / 300.0, 0.0, 1.0) * 1.5
		"lion":
			var rock := INF
			for k in peaks:
				rock = minf(rock, absf(flat_dist(k.pos, p) - float(k.r)))
			return clampf(1.0 - rock / 160.0, 0.0, 1.0) * 1.5 + veg
		"warthog":
			var mud := INF
			for m in muds:
				mud = minf(mud, flat_dist(m.pos, p))
			return clampf(1.0 - mud / 250.0, 0.0, 1.0)
	return -veg + (0.6 if s == Surf.EARTH else 0.0)


# --- Texturen (im Hauptthread aufrufen) -------------------------------------

func height_texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, heights.to_byte_array()))


## Farbe je Rasterpunkt; Alpha trägt gepackt den Untergrund für den Bodenshader:
## Bit 0-1 Sand/Erde/Gras/Fels, Bit 2-3 trocken/Schlamm/Wasser, Bit 4-7 festgetreten
func color_texture() -> ImageTexture:
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RGB8, colors)
	img.convert(Image.FORMAT_RGBA8)
	var b := img.get_data()
	var code := PackedByteArray([1, 1, 1, 2, 0, 5, 3, 8])
	for k in N * N:
		b[k * 4 + 3] = code[surf[k]] | (tread[k] << 4)
	return ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, b))


## R: Abstand zur Piste, G: Fahrspur statt Piste, B: Seite und Abstand zur Mitte (±8 m),
## A: Weg entlang der Piste (auf und ab alle 16 m), 0 an Einmündungen
func road_texture() -> ImageTexture:
	var b := PackedByteArray()
	b.resize(N * N * 4)
	for k in N * N:
		b[k * 4] = int(road_d[k] / ROAD_MAX * 255.0)
		b[k * 4 + 1] = 255 if road_k[k] == 1 else 0
	var best := PackedFloat32Array()
	best.resize(N * N)
	best.fill(9.0)
	var owner := PackedByteArray()
	owner.resize(N * N)
	var all := roads + spurs
	for n in all.size():
		var pts: PackedVector2Array = all[n].pts
		var arc := 0.0
		for s in pts.size() - 1:
			var p := (pts[s] + Vector2(HALF, HALF)) / CELL
			var ab := (pts[s + 1] - pts[s]) / CELL
			var l := ab.length()
			if l < 0.001:
				continue
			var t := ab / l
			for j in range(maxi(int(minf(p.y, p.y + ab.y) - 1.2), 0), mini(int(maxf(p.y, p.y + ab.y) + 3.2), N)):
				for i in range(maxi(int(minf(p.x, p.x + ab.x) - 1.2), 0), mini(int(maxf(p.x, p.x + ab.x) + 3.2), N)):
					var q := Vector2(i, j) - p
					var along := q.dot(t)
					var side := q.cross(t)
					var d := absf(side) if along >= 0.0 and along <= l else q.distance_to(ab * clampf(along / l, 0.0, 1.0))
					d *= CELL
					var k := j * N + i
					var o := owner[k]
					if o != 0 and o != n + 1 and d < 7.0:
						b[k * 4 + 3] = 0
						best[k] = minf(best[k], -1.0) if best[k] < 7.0 else 9.0
					if best[k] >= 0.0 and d < best[k]:
						best[k] = d
						owner[k] = n + 1
						b[k * 4 + 2] = clampi(int(127.5 + signf(side) * d / 8.0 * 127.5), 0, 255)
						b[k * 4 + 3] = int(64.0 + 191.0 * absf(fposmod((arc + clampf(along, 0.0, l) * CELL) / 16.0, 2.0) - 1.0))
			arc += l * CELL
	return ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, b))


func map_texture() -> ImageTexture:
	var img := Image.create_empty(512, 512, false, Image.FORMAT_RGB8)
	for j in 512:
		for i in 512:
			var k := (j * 2) * N + i * 2
			var c := Color(colors[k * 3] / 255.0, colors[k * 3 + 1] / 255.0, colors[k * 3 + 2] / 255.0)
			var sh := clampf(1.0 + (heights[k + 1] - heights[k + N + 1 + N]) * 0.07, 0.6, 1.35)
			c = Color(c.r * sh, c.g * sh, c.b * sh).lerp(Color(0.93, 0.85, 0.68), 0.25)
			if surf[k] == Surf.WATER:
				c = Color(0.35, 0.6, 0.7)
			img.set_pixel(i, j, c)
	return ImageTexture.create_from_image(img)

