class_name Models
extends RefCounted
## Alle Modelle des Spiels, prozedural aus Grundkörpern gebaut. Vorne ist -Z.

const PAINT := Color(0.42, 0.52, 0.36)
const CREAM := Color(0.93, 0.89, 0.78)
const DARK := Color(0.13, 0.13, 0.14)
const STEEL := Color(0.45, 0.46, 0.47)
const WOOD := Color(0.45, 0.30, 0.18)
const THATCH := Color(0.78, 0.62, 0.33)
const CLAY := Color(0.74, 0.50, 0.33)
const SKINS: Array[Color] = [Color(0.36, 0.23, 0.16), Color(0.29, 0.18, 0.12), Color(0.45, 0.30, 0.20)]
const CLOTHS: Array[Color] = [Color(0.83, 0.28, 0.20), Color(0.95, 0.70, 0.18), Color(0.16, 0.50, 0.56), Color(0.45, 0.24, 0.50), Color(0.24, 0.55, 0.32), Color(0.90, 0.47, 0.18)]

static var _cache: Dictionary = {}


static func plant(kind: String) -> Mesh:
	if Flora.VARIANTS.has(kind):
		return Flora.mesh(kind)
	if _cache.has(kind):
		return _cache[kind]
	var k := MeshKit.new()
	match kind:
		"termite", "termite1", "termite2", "termite3":
			k = Stones.mound(int(kind.substr(7)))
		"rock", "rock1", "rock2", "rock3":
			k = Stones.rock(int(kind.substr(4)))
	var m := k.commit()
	_cache[kind] = m
	return m


# --- Fracht, Hindernisse ----------------------------------------------------

static func cargo(kind: String) -> MeshInstance3D:
	var k := MeshKit.new()
	match kind:
		"water":
			for i in 4:
				var o := Vector3(-0.33 + 0.66 * (i % 2), 0.0, -0.3 + 0.6 * (i / 2))
				var blue := Color(0.25, 0.48, 0.68).lightened(0.04 * i)
				k.bevel(o + Vector3(0, 0.23, 0), Vector3(0.34, 0.44, 0.42), 0.05, blue)
				for sx: float in [-1.0, 1.0]:
					k.box(o + Vector3(sx * 0.172, 0.21, 0), Vector3(0.012, 0.24, 0.26), blue.darkened(0.14))
				k.box(o + Vector3(0, 0.49, 0.04), Vector3(0.07, 0.05, 0.24), blue.darkened(0.2))
				k.cyl(o + Vector3(0, 0.44, -0.13), o + Vector3(0, 0.51, -0.13), 0.055, 0.05, CREAM, 7)
			k.box(Vector3(0, 0.34, 0), Vector3(1.04, 0.035, 1.05), Color(0.76, 0.54, 0.20))
		"seed":
			for i in 5:
				var p := Vector3(-0.3 + 0.3 * (i % 3), 0.15 + 0.25 * (i / 3), -0.2 + 0.35 * (i % 2))
				var c := Color(0.80, 0.68, 0.46).darkened(0.05 * (i % 3))
				k.blob(p, Vector3(0.3, 0.17, 0.4), c, 8, 5, 0.06, i)
				k.frustum(p + Vector3(0, 0, -0.36), Vector2(0.14, 0.05), Vector2(0.24, 0.10), 0.13, c.darkened(0.12), Vector2.ZERO, Vector3(-1.4, 0, 0))
				k.box(p + Vector3(0, 0.155, 0.03), Vector3(0.20, 0.025, 0.16), Color(0.30, 0.48, 0.26))
		"medbox":
			var white := Color(0.95, 0.95, 0.93)
			k.bevel(Vector3(0, 0.25, 0), Vector3(0.7, 0.5, 0.5), 0.04, white)
			k.box(Vector3(0, 0.36, 0), Vector3(0.715, 0.025, 0.515), Color(0.60, 0.64, 0.64))
			for y: float in [0.505]:
				Buildings.stamp(k, "medcross", Buildings.at(0, y, 0))
			for x: float in [-0.2, 0.2]:
				k.box(Vector3(x, 0.36, -0.26), Vector3(0.07, 0.10, 0.03), STEEL)
			k.box(Vector3(0, 0.22, -0.255), Vector3(0.20, 0.06, 0.02), Color(0.15, 0.55, 0.35))
			k.box(Vector3(0, 0.22, -0.255), Vector3(0.06, 0.20, 0.022), Color(0.15, 0.55, 0.35))
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(sx * 0.37, 0.24, 0), Vector3(0.04, 0.05, 0.20), DARK)
		"jug":
			k.cyl(Vector3.ZERO, Vector3(0, 0.05, 0), 0.24, 0.24, THATCH, 12)      # Strohring, damit er nicht kippt
			var m := k.instance()
			var jug := MeshInstance3D.new()
			jug.mesh = Folk.prop("jug")
			m.add_child(jug)
			return m
		"tire":
			k.cyl(Vector3(0, 0.0, 0), Vector3(0, 0.05, 0), 0.32, 0.38, DARK.lightened(0.06), 14)
			k.cyl(Vector3(0, 0.05, 0), Vector3(0, 0.19, 0), 0.38, 0.38, DARK.lightened(0.03), 14)
			k.cyl(Vector3(0, 0.19, 0), Vector3(0, 0.24, 0), 0.38, 0.32, DARK.lightened(0.06), 14)
			k.cyl(Vector3(0, 0.235, 0), Vector3(0, 0.25, 0), 0.22, 0.21, STEEL, 12)
			k.cyl(Vector3(0, 0.25, 0), Vector3(0, 0.265, 0), 0.08, 0.08, DARK, 8)
			for i in 5:
				k.cyl(Vector3(cos(i * 1.257) * 0.14, 0.25, sin(i * 1.257) * 0.14), Vector3(cos(i * 1.257) * 0.14, 0.262, sin(i * 1.257) * 0.14), 0.025, 0.025, DARK, 5)
			for i in 14:
				var a := TAU * (i + 0.5) / 14.0
				k.box(Vector3(cos(a) * 0.372, 0.12, sin(a) * 0.372), Vector3(0.025, 0.13, 0.07), DARK.darkened(0.2), Vector3(0, -a, 0.0))
		"canister":
			var red := Color(0.70, 0.18, 0.12)
			k.bevel(Vector3(0, 0.24, 0), Vector3(0.35, 0.48, 0.2), 0.035, red)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0, 0.22, s * 0.101), Vector3(0.30, 0.035, 0.012), red.darkened(0.25), Vector3(0, 0, 0.92))
				k.box(Vector3(0, 0.22, s * 0.101), Vector3(0.30, 0.035, 0.012), red.darkened(0.25), Vector3(0, 0, -0.92))
			for x: float in [-0.05, 0.0, 0.05]:
				k.box(Vector3(0.03, 0.535, x), Vector3(0.18, 0.025, 0.025), red.darkened(0.2))
			for x: float in [-0.05, 0.11]:
				k.box(Vector3(x, 0.505, 0), Vector3(0.025, 0.05, 0.13), red.darkened(0.2))
			k.cyl(Vector3(-0.12, 0.47, 0), Vector3(-0.15, 0.55, 0), 0.04, 0.04, STEEL, 7)
		_:
			var col := WOOD.lightened(0.18)
			Buildings.crate(k, Vector3(0.5, 0.4, 0.7), col, Vector3(-0.28, 0, 0))
			Buildings.crate(k, Vector3(0.52, 0.34, 0.6), col.darkened(0.1), Vector3(0.3, 0, 0.05))
			Buildings.crate(k, Vector3(0.5, 0.3, 0.6), col.lightened(0.08), Vector3(-0.1, 0.40, 0))
			k.box(Vector3(-0.1, 0.56, 0.18), Vector3(0.53, 0.31, 0.035), Color(0.78, 0.68, 0.48))
	return k.instance()


## Umgestürzter Stamm quer über der Piste; der Kollisionskörper bleibt ein Achtkant
static func log_trunk() -> MeshInstance3D:
	var k := MeshKit.new()
	k.jitter = 0.09
	var bark := Color(0.52, 0.39, 0.27)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var prev: Array[Vector3] = []
	for j in 8:
		var t := j / 7.0
		var x := lerpf(-3.6, 3.6, t)
		var r := lerpf(0.43, 0.33, t) * (1.06 if j == 0 else 1.0)
		var row: Array[Vector3] = []
		for s in 10:
			var a := TAU * (s + 0.12 * j) / 10.0
			var q := r * (1.0 + (0.05 if s % 2 == 0 else -0.04)) * rng.randf_range(0.97, 1.03)
			row.append(Vector3(x + rng.randf_range(-0.05, 0.05) * float(j > 0 and j < 7), sin(a) * q, cos(a) * q))
		if j > 0:
			for s in 10:
				var u := (s + 1) % 10
				var c := bark.darkened(0.16 * (s % 2)).lightened(0.05 * ((s + j) % 3))
				if row[s].y > 0.25 and (j * 3 + s) % 4 == 0:
					c = c.lerp(Color(0.46, 0.52, 0.28), 0.5)
				if j == 4 and s in [1, 2, 3]:
					c = Color(0.70, 0.54, 0.35)       # abgeschälte Rinde
				k.quad(prev[s], prev[u], row[u], row[s], c, Vector3(x - 0.5, 0, 0))
		prev = row
	for q: Array in [[-3.6, 0.43, -1.0], [3.6, 0.33, 1.0]]:
		for e: Array in [[1.02, 0.0, Color(0.58, 0.43, 0.27)], [0.84, 0.012, Color(0.78, 0.61, 0.39)], [0.52, 0.022, Color(0.68, 0.50, 0.31)], [0.22, 0.032, Color(0.54, 0.37, 0.23)]]:
			var x: float = float(q[0]) + float(q[2]) * float(e[1])
			k.cyl(Vector3(x - 0.02 * float(q[2]), 0, 0), Vector3(x + 0.01 * float(q[2]), 0, 0), float(q[1]) * float(e[0]), float(q[1]) * float(e[0]), e[2], 10)
	k.cyl(Vector3(1.5, 0.1, 0), Vector3(2.0, 0.75, 0.24), 0.15, 0.09, bark, 6)
	k.cyl(Vector3(2.0, 0.75, 0.24), Vector3(2.5, 1.15, 0.30), 0.09, 0.03, bark.lightened(0.05), 5)
	k.cyl(Vector3(2.0, 0.75, 0.24), Vector3(1.8, 1.10, 0.52), 0.05, 0.02, bark, 4)
	k.cyl(Vector3(2.4, 0.1, 0), Vector3(3.4, 0.8, -0.6), 0.12, 0.04, bark, 5)
	k.cyl(Vector3(-1.6, 0.22, 0), Vector3(-1.72, 0.62, -0.10), 0.12, 0.10, bark, 6, Color(0.78, 0.61, 0.39))
	k.cyl(Vector3(-2.7, 0.2, 0.1), Vector3(-2.9, 0.42, 0.42), 0.08, 0.02, bark, 5)
	return k.instance()


static func boulder() -> MeshInstance3D:
	var k := MeshKit.new()
	k.jitter = 0.06
	Stones.chunk(k, Vector3.ZERO, Vector3(1.14, 0.90, 1.04), Stones.STONE, 21, 9, 6, 7)
	return k.instance()


## Liegengebliebener Wagen
static func small_car(col: Color) -> MeshInstance3D:
	var k := MeshKit.new()
	k.jitter = 0.02
	var glass := Color(0.22, 0.29, 0.33)
	var trim := Color(0.70, 0.70, 0.67)
	k.bevel(Vector3(0, 0.56, 0), Vector3(1.55, 0.42, 3.66), 0.07, col)
	k.box(Vector3(0, 0.38, 0), Vector3(1.50, 0.12, 3.4), DARK)
	k.frustum(Vector3(0, 0.75, -1.15), Vector2(1.36, 1.25), Vector2(1.24, 1.10), 0.07, col.lightened(0.05))
	k.frustum(Vector3(0, 0.75, 1.52), Vector2(1.36, 0.60), Vector2(1.26, 0.50), 0.06, col.lightened(0.05))
	k.frustum(Vector3(0, 0.77, 0.25), Vector2(1.44, 2.05), Vector2(1.16, 1.36), 0.52, glass)
	k.bevel(Vector3(0, 1.31, 0.25), Vector3(1.20, 0.08, 1.44), 0.025, col.lightened(0.12))
	for sx: float in [-1.0, 1.0]:
		# Säulen, Türfugen, Griffe
		k.cyl(Vector3(sx * 0.70, 0.76, -0.74), Vector3(sx * 0.57, 1.29, -0.42), 0.035, 0.03, col, 4)
		k.cyl(Vector3(sx * 0.715, 0.76, 0.28), Vector3(sx * 0.585, 1.29, 0.26), 0.035, 0.03, col, 4)
		k.cyl(Vector3(sx * 0.70, 0.76, 1.24), Vector3(sx * 0.57, 1.29, 0.92), 0.045, 0.04, col, 4)
		for z: float in [-0.72, 0.26, 1.02]:
			k.box(Vector3(sx * 0.777, 0.58, z), Vector3(0.006, 0.32, 0.018), col.darkened(0.45))
		for z: float in [0.12, 0.90]:
			k.box(Vector3(sx * 0.785, 0.66, z), Vector3(0.02, 0.03, 0.13), trim)
		k.box(Vector3(sx * 0.780, 0.48, 0.0), Vector3(0.012, 0.05, 1.5), trim.darkened(0.15))
		k.box(Vector3(sx * 0.84, 0.86, -0.62), Vector3(0.14, 0.10, 0.05), DARK)
		k.cyl(Vector3(sx * 0.56, 0.61, -1.80), Vector3(sx * 0.56, 0.61, -1.86), 0.115, 0.105, trim, 9)
		k.cyl(Vector3(sx * 0.56, 0.61, -1.85), Vector3(sx * 0.56, 0.61, -1.875), 0.09, 0.08, Color(1, 0.95, 0.8), 9)
		k.box(Vector3(sx * 0.62, 0.60, 1.835), Vector3(0.20, 0.14, 0.03), Color(0.72, 0.12, 0.08))
		k.box(Vector3(sx * 0.42, 0.60, 1.835), Vector3(0.10, 0.12, 0.03), Color(0.92, 0.55, 0.14))
		for z: float in [-1.15, 1.15]:
			k.cyl(Vector3(sx * 0.60, 0.36, z), Vector3(sx * 0.785, 0.36, z), 0.385, 0.385, DARK.darkened(0.3), 11)
			k.cyl(Vector3(sx * 0.62, 0.32, z), Vector3(sx * 0.80, 0.32, z), 0.32, 0.31, DARK.lightened(0.05), 12)
			k.cyl(Vector3(sx * 0.79, 0.32, z), Vector3(sx * 0.812, 0.32, z), 0.19, 0.17, trim, 10)
			k.cyl(Vector3(sx * 0.81, 0.32, z), Vector3(sx * 0.825, 0.32, z), 0.06, 0.05, DARK, 7)
	k.box(Vector3(0, 0.60, -1.835), Vector3(0.82, 0.15, 0.03), DARK)
	for i in 5:
		k.box(Vector3(0, 0.545 + i * 0.027, -1.852), Vector3(0.80, 0.009, 0.012), trim)
	for z: float in [-1.88, 1.88]:
		k.bevel(Vector3(0, 0.41, z), Vector3(1.52, 0.12, 0.11), 0.03, trim.darkened(0.1))
	k.box(Vector3(0, 0.50, 1.85), Vector3(0.36, 0.10, 0.02), CREAM)
	k.box(Vector3(0, 0.36, -1.94), Vector3(0.36, 0.10, 0.02), CREAM)
	# Gepäck auf dem Dach
	for x: float in [-0.48, 0.48]:
		k.box(Vector3(x, 1.38, 0.25), Vector3(0.03, 0.03, 1.25), DARK)
	for z: float in [-0.2, 0.7]:
		k.box(Vector3(0, 1.38, z), Vector3(1.0, 0.03, 0.03), DARK)
	k.bevel(Vector3(-0.18, 1.48, 0.12), Vector3(0.60, 0.18, 0.44), 0.03, Color(0.50, 0.30, 0.18))
	k.cyl(Vector3(-0.40, 1.47, 0.58), Vector3(0.36, 1.47, 0.58), 0.10, 0.10, Color(0.30, 0.42, 0.40), 7)
	return k.instance()


# --- Menschen und Tiere -----------------------------------------------------

## Sitzend, für Fahrer und Mitfahrer, siehe Folk.bust
static func bust(sd: int, role := "", floor_y := 0.0, rim: Array[Vector3] = []) -> MeshInstance3D:
	return Folk.bust(sd, role, floor_y, rim)


## Tier mit Gelenken, siehe Fauna und Critter
static func animal(kind: String) -> Critter:
	return Fauna.make(kind)
