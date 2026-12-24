class_name Stones
extends RefCounted
## Felsen und Termitenhügel: gebrochene Flächen, helle Oberseiten, erdige Füße.

const ROCKS := 4              ## „rock“, „rock1“ bis „rock3“
const MOUNDS := 4             ## „termite“, „termite1“ bis „termite3“
const STONE := Color(0.62, 0.48, 0.39)
const SOIL := Color(0.69, 0.43, 0.28)


## Variante für einen Standort, unabhängig von jeder Zufallsfolge. Eine Kachel mischt zwei Formen.
static func variant(kind: String, p: Vector3, tile: Vector2i) -> String:
	var n := absi(hash([kind, tile])) % 12
	if absi(hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0)))) % 5 < 2:
		n += 1 + (n / 4) % 3
	n %= ROCKS if kind == "rock" else MOUNDS
	return kind if n == 0 else kind + str(n)


## Kantiger Brocken: Kugelraster, an einigen Ebenen flach abgeschlagen
static func chunk(k: MeshKit, center: Vector3, radii: Vector3, col: Color, sd: int, sides := 7, rings := 5, cuts := 6, foot := -INF) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var pl: Array[Plane] = []
	for i in cuts:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / cuts
		pl.append(Plane(Vector3(cos(a), rng.randf_range(-0.15, 0.95), sin(a)).normalized(), rng.randf_range(0.62, 0.86)))
	pl.append(Plane(Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)).normalized(), rng.randf_range(0.62, 0.85)))
	var g: Array = []
	for r in rings + 1:
		var row: Array[Vector3] = []
		var th := PI * r / rings
		for s in sides:
			var a := TAU * (s + 0.5 * (r % 2)) / sides
			var q := Vector3(cos(a) * sin(th), cos(th), sin(a) * sin(th))
			if r > 0 and r < rings:
				q *= rng.randf_range(0.90, 1.10)
			for p in pl:
				q -= p.normal * maxf(p.distance_to(q), 0.0)
			row.append(center + q * radii)
		g.append(row)
	for r in rings:
		for s in sides:
			var t := (s + 1) % sides
			_face(k, g[r][s], g[r][t], g[r + 1][t], center, col, foot)
			_face(k, g[r][s], g[r + 1][t], g[r + 1][s], center, col, foot)


## Oben ausgeblichen, unten vom Boden verfärbt
static func _face(k: MeshKit, a: Vector3, b: Vector3, d: Vector3, m: Vector3, col: Color, foot: float) -> void:
	var nn := (b - a).cross(d - a)
	if nn.length_squared() < 1e-10:
		return
	nn = nn.normalized()
	var c := (a + b + d) / 3.0
	if nn.dot(c - m) < 0.0:
		nn = -nn
	var o := col.lerp(Color(0.80, 0.69, 0.56), clampf(nn.y, 0.0, 1.0) * 0.42).darkened(clampf(-nn.y, 0.0, 1.0) * 0.35)
	if foot > -INF:
		o = o.lerp(Color(0.60, 0.42, 0.28), 0.55 * (1.0 - smoothstep(foot, foot + 0.30, c.y)))
	k.tri(a, b, d, o, m)


static func rock(i: int) -> MeshKit:
	var k := MeshKit.new()
	k.jitter = 0.07
	var grey := Color(0.55, 0.46, 0.41)
	match i:
		0:
			chunk(k, Vector3(0, 0.28, 0), Vector3(1.08, 0.86, 0.92), STONE, 9, 7, 5, 6, 0.0)
			chunk(k, Vector3(0.92, 0.10, 0.42), Vector3(0.50, 0.40, 0.52), STONE.darkened(0.08), 11, 6, 3, 5, 0.0)
		1:
			# Plattiger Fels, in Schichten gebrochen
			chunk(k, Vector3(0, 0.10, 0), Vector3(1.22, 0.46, 0.98), grey, 23, 8, 4, 6, 0.0)
			chunk(k, Vector3(-0.14, 0.50, 0.06), Vector3(0.92, 0.36, 0.74), STONE, 27, 7, 4, 6)
		2:
			# Aufrechter Block mit Trümmern
			chunk(k, Vector3(0, 0.50, 0), Vector3(0.80, 1.05, 0.74), STONE.lightened(0.04), 31, 7, 5, 6, 0.0)
			chunk(k, Vector3(-0.72, 0.10, 0.36), Vector3(0.42, 0.36, 0.40), grey, 35, 5, 3, 5, 0.0)
			chunk(k, Vector3(0.46, 0.06, -0.66), Vector3(0.36, 0.27, 0.32), STONE, 37, 5, 3, 5, 0.0)
		_:
			# Gruppe aus drei Brocken
			chunk(k, Vector3(-0.36, 0.26, -0.10), Vector3(0.78, 0.66, 0.74), grey.lightened(0.05), 41, 6, 4, 6, 0.0)
			chunk(k, Vector3(0.62, 0.22, 0.26), Vector3(0.58, 0.54, 0.60), STONE, 43, 6, 4, 5, 0.0)
			chunk(k, Vector3(0.06, 0.70, 0.10), Vector3(0.44, 0.36, 0.42), STONE.lightened(0.06), 47, 6, 3, 5)
	return k


static func _spire(k: MeshKit, base: Vector3, tip: Vector3, r: float, sides: int, rows: int, rng: RandomNumberGenerator) -> void:
	var prev: Array[Vector3] = []
	for j in rows + 1:
		var t := float(j) / rows
		var m := base.lerp(tip, t) + Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05)) * (1.0 - t)
		var w := r * (0.10 if j == rows else (pow(1.0 - t, 0.72) * 0.88 + 0.12) * rng.randf_range(0.90, 1.10))
		var row: Array[Vector3] = []
		for s in sides:
			var a := TAU * (s + 0.5 * (j % 2)) / sides
			# Senkrechte Rippen, wie sie der Regen auswäscht
			var q := w * (1.0 + (0.16 if s % 2 == 0 else -0.12) * (1.0 - t * 0.7)) * rng.randf_range(0.93, 1.07)
			row.append(m + Vector3(cos(a) * q, 0, sin(a) * q))
		if j > 0:
			var c := SOIL.darkened(0.20 * (1.0 - smoothstep(0.0, 0.35, t))).lightened(0.12 * t)
			for s in sides:
				var u := (s + 1) % sides
				k.quad(prev[s], prev[u], row[u], row[s], c, m.lerp(base, 0.5 / rows))
		prev = row
	for s in sides:
		k.tri(prev[s], prev[(s + 1) % sides], tip + Vector3(0, r * 0.09, 0), SOIL.lightened(0.14), tip - Vector3(0, 0.2, 0))


static func mound(i: int) -> MeshKit:
	var k := MeshKit.new()
	k.jitter = 0.08
	var rng := RandomNumberGenerator.new()
	rng.seed = 70 + i
	match i:
		0:
			_spire(k, Vector3(0, -0.2, 0), Vector3(-0.06, 2.05, 0.05), 0.74, 8, 4, rng)
			_spire(k, Vector3(0.42, -0.2, 0.22), Vector3(0.52, 1.15, 0.26), 0.42, 6, 3, rng)
			_spire(k, Vector3(-0.40, -0.2, -0.20), Vector3(-0.48, 0.75, -0.26), 0.36, 5, 2, rng)
		1:
			# Kathedrale mit mehreren Türmen
			for q: Array in [[0.0, 0.0, 1.75, 0.50], [0.38, 0.16, 1.45, 0.38], [-0.36, 0.20, 1.20, 0.36], [0.10, -0.40, 0.95, 0.34], [-0.42, -0.30, 0.60, 0.28]]:
				_spire(k, Vector3(q[0], -0.2, q[1]), Vector3(float(q[0]) * 1.15, q[2], float(q[1]) * 1.15), q[3], 6, 3, rng)
		2:
			# Alter, breit zerlaufener Hügel mit neuer Spitze
			_spire(k, Vector3(0, -0.2, 0), Vector3(0.05, 0.82, 0.0), 1.10, 9, 3, rng)
			_spire(k, Vector3(0.10, 0.25, 0.05), Vector3(0.22, 1.50, 0.0), 0.34, 6, 3, rng)
		_:
			# Schlanker, schiefer Kamin
			_spire(k, Vector3(0, -0.2, 0), Vector3(0.30, 2.45, 0.12), 0.56, 7, 5, rng)
			_spire(k, Vector3(-0.34, -0.2, 0.26), Vector3(-0.36, 0.80, 0.30), 0.34, 5, 2, rng)
	# Fluglöcher
	for j in 3:
		var a := 0.6 + j * 2.0
		k.tri_n(Vector3(cos(a - 0.10) * 0.68, 0.10, sin(a - 0.10) * 0.68), Vector3(cos(a + 0.10) * 0.68, 0.10, sin(a + 0.10) * 0.68), Vector3(cos(a) * 0.62, 0.26, sin(a) * 0.62), SOIL.darkened(0.6), Vector3(cos(a), 0.3, sin(a)))
	return k
