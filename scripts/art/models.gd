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
	if _cache.has(kind):
		return _cache[kind]
	var k := MeshKit.new()
	match kind:
		"acacia":
			var bark := Color(0.40, 0.29, 0.20)
			k.cyl(Vector3(0, -0.4, 0), Vector3(0.15, 2.3, 0.05), 0.26, 0.17, bark, 6)
			var g := Color(0.42, 0.50, 0.22)
			for b: Array in [[Vector3(1.7, 4.5, 0.6), 2.3, 0.55], [Vector3(-1.6, 4.8, -0.4), 2.5, 0.6], [Vector3(0.2, 5.3, -0.2), 2.6, 0.55], [Vector3(-0.2, 4.4, 1.9), 1.7, 0.45]]:
				var p: Vector3 = b[0]
				k.cyl(Vector3(0.15, 2.2, 0.05), p, 0.13, 0.06, bark, 5)
				k.blob(p, Vector3(b[1], b[2], b[1]), g.lightened(p.y * 0.05 - 0.2), 8, 4, 0.14, int(p.y * 10))
		"baobab":
			var bark := Color(0.60, 0.48, 0.40)
			k.cyl(Vector3(0, -0.5, 0), Vector3(0, 2.0, 0), 1.75, 1.35, bark, 9)
			k.cyl(Vector3(0, 2.0, 0), Vector3(0, 6.5, 0), 1.35, 0.95, bark, 9)
			for i in 7:
				var a := TAU * i / 7.0
				var d := Vector3(cos(a), 0, sin(a))
				var q := Vector3(0, 6.1, 0) + d * 2.1 + Vector3(0, 1.2 + (i % 3) * 0.4, 0)
				k.cyl(Vector3(0, 6.0, 0) + d * 0.4, q, 0.42, 0.2, bark, 5)
				k.cyl(q, q + d * 1.1 + Vector3(0, 0.9, 0), 0.2, 0.06, bark, 4)
				k.blob(q + d * 1.0 + Vector3(0, 1.0, 0), Vector3(1.0, 0.5, 1.0), Color(0.47, 0.54, 0.25), 6, 3, 0.2, i)
		"bush":
			k.blob(Vector3(0, 0.4, 0), Vector3(0.9, 0.75, 0.9), Color(0.50, 0.53, 0.25), 7, 4, 0.2, 3)
			k.blob(Vector3(0.7, 0.25, 0.3), Vector3(0.6, 0.5, 0.6), Color(0.58, 0.55, 0.28), 6, 3, 0.2, 4)
		"termite":
			k.cyl(Vector3(0, -0.2, 0), Vector3(0.05, 0.9, 0), 0.75, 0.45, Color(0.64, 0.38, 0.24), 7)
			k.cyl(Vector3(0.05, 0.9, 0), Vector3(-0.05, 2.0, 0.05), 0.45, 0.08, Color(0.68, 0.41, 0.26), 7)
			k.cyl(Vector3(0.45, -0.2, 0.2), Vector3(0.5, 1.1, 0.2), 0.4, 0.06, Color(0.62, 0.37, 0.23), 6)
		"rock":
			k.blob(Vector3(0, 0.3, 0), Vector3(0.95, 0.75, 0.8), Color(0.60, 0.46, 0.37), 7, 4, 0.18, 9)
			k.blob(Vector3(0.8, 0.1, 0.4), Vector3(0.45, 0.4, 0.5), Color(0.56, 0.43, 0.35), 6, 3, 0.18, 11)
		"deadtree":
			var bark := Color(0.52, 0.44, 0.36)
			k.cyl(Vector3(0, -0.3, 0), Vector3(0.2, 2.4, 0), 0.22, 0.14, bark, 5)
			for q: Vector3 in [Vector3(1.4, 4.2, 0.3), Vector3(-0.9, 4.6, -0.5), Vector3(0.1, 3.8, 1.3)]:
				k.cyl(Vector3(0.2, 2.2, 0), q, 0.12, 0.03, bark, 4)
		"palm":
			var bark := Color(0.52, 0.41, 0.30)
			var pts: Array[Vector3] = [Vector3(0, -0.3, 0), Vector3(0.12, 1.6, 0), Vector3(0.38, 3.3, 0.05), Vector3(0.80, 4.9, 0.1)]
			for i in 3:
				k.cyl(pts[i], pts[i + 1], 0.20 - i * 0.03, 0.17 - i * 0.03, bark.lightened(i * 0.03), 7)
			for i in 11:
				var a := TAU * i / 11.0 + 0.3 * (i % 2)
				var d := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-d.z, 0, d.x)
				var g := Color(0.33, 0.50, 0.20).lerp(Color(0.46, 0.58, 0.25), float(i % 3) / 2.0)
				var prev := pts[3]
				var up := 0.75 if i % 2 == 0 else 0.25
				for q in 4:
					var t := (q + 1) / 4.0
					var nx := pts[3] + d * 2.5 * t + Vector3(0, up * sin(t * 2.2) * 1.3 - t * t * 1.5, 0)
					var w0 := 0.10 + 0.30 * sin(PI * q / 4.0)
					var w1 := 0.30 * sin(PI * t) + 0.02
					var dr := Vector3(0, -0.13, 0)
					for sx: float in [-1.0, 1.0]:
						for n: Vector3 in [Vector3.UP, Vector3.DOWN]:
							k.quad_n(prev, prev + side * sx * w0 + dr, nx + side * sx * w1 + dr, nx, g, (n + side * sx * 0.35 * n.y).normalized())
					prev = nx
			for i in 4:
				k.blob(pts[3] + Vector3(cos(i * 1.6) * 0.2, -0.14, sin(i * 1.6) * 0.2), Vector3.ONE * 0.12, Color(0.62, 0.38, 0.16), 6, 4, 0.0)
		"reed":
			for i in 10:
				var a := i * 2.4
				var p := Vector3(cos(a), 0, sin(a)) * (0.06 + 0.045 * i)
				var side := Vector3(-sin(a), 0, cos(a)) * 0.026
				var h := 1.05 + 0.18 * (i % 4)
				var tip := p * 1.5 + Vector3(0, h, 0)
				var g := Color(0.38, 0.50, 0.20).lerp(Color(0.60, 0.60, 0.28), float(i % 3) / 2.0)
				for s: float in [-1.0, 1.0]:
					k.tri_n(p - side, p + side, tip, g, Vector3(cos(a), 0.3, sin(a)) * s)
				if i % 3 == 0:
					k.cyl(tip - Vector3(0, 0.20, 0), tip + Vector3(0, 0.02, 0), 0.028, 0.024, Color(0.42, 0.25, 0.13), 5)
		"grass":
			for i in 9:
				var a := i * 2.4
				var p := Vector3(cos(a), 0, sin(a)) * (0.08 + 0.05 * i)
				var side := Vector3(-sin(a), 0, cos(a)) * 0.020
				var tip := p * 1.9 + Vector3(0, 0.38 + 0.05 * (i % 4), 0)
				var col := Color(0.80, 0.66, 0.31).lerp(Color(0.62, 0.58, 0.26), float(i % 3) / 2.0)
				for s: float in [-1.0, 1.0]:
					k.tri(p - side, p + side, tip, col, p + Vector3(cos(a), 0, sin(a)) * s)
	var m := k.commit()
	_cache[kind] = m
	return m


# --- Fracht, Hindernisse ----------------------------------------------------

static func cargo(kind: String) -> MeshInstance3D:
	var k := MeshKit.new()
	match kind:
		"water":
			for i in 4:
				k.box(Vector3(-0.33 + 0.66 * (i % 2), 0.25, -0.3 + 0.6 * (i / 2)), Vector3(0.34, 0.5, 0.4), Color(0.25, 0.48, 0.68))
		"seed":
			for i in 5:
				k.blob(Vector3(-0.3 + 0.3 * (i % 3), 0.15 + 0.25 * (i / 3), -0.2 + 0.35 * (i % 2)), Vector3(0.3, 0.17, 0.4), Color(0.80, 0.68, 0.46), 7, 4, 0.06, i)
		"medbox":
			k.box(Vector3(0, 0.25, 0), Vector3(0.7, 0.5, 0.5), Color(0.95, 0.95, 0.93))
			k.box(Vector3(0, 0.505, 0), Vector3(0.28, 0.02, 0.09), Color(0.15, 0.55, 0.35))
			k.box(Vector3(0, 0.505, 0), Vector3(0.09, 0.022, 0.28), Color(0.15, 0.55, 0.35))
		"tire":
			k.cyl(Vector3(0, 0.0, 0), Vector3(0, 0.24, 0), 0.38, 0.38, DARK, 12, STEEL)
		"canister":
			k.box(Vector3(0, 0.25, 0), Vector3(0.35, 0.5, 0.2), Color(0.70, 0.18, 0.12))
			k.box(Vector3(0.05, 0.53, 0), Vector3(0.18, 0.06, 0.06), DARK)
		_:
			var col := WOOD.lightened(0.18)
			k.box(Vector3(-0.28, 0.2, 0), Vector3(0.5, 0.4, 0.7), col)
			k.box(Vector3(0.3, 0.17, 0.05), Vector3(0.52, 0.34, 0.6), col.darkened(0.1))
			k.box(Vector3(-0.1, 0.55, 0), Vector3(0.5, 0.3, 0.6), col.lightened(0.08))
	return k.instance()


static func log_trunk() -> MeshInstance3D:
	var k := MeshKit.new()
	var bark := Color(0.42, 0.30, 0.20)
	k.cyl(Vector3(-3.6, 0, 0), Vector3(3.6, 0, 0), 0.42, 0.32, bark, 8, Color(0.75, 0.58, 0.36))
	k.cyl(Vector3(1.5, 0.1, 0), Vector3(2.4, 1.1, 0.4), 0.14, 0.05, bark, 5)
	k.cyl(Vector3(2.4, 0.1, 0), Vector3(3.4, 0.8, -0.6), 0.12, 0.04, bark, 5)
	return k.instance()


static func boulder() -> MeshInstance3D:
	var k := MeshKit.new()
	k.blob(Vector3.ZERO, Vector3(1.05, 0.8, 0.95), Color(0.60, 0.46, 0.37), 8, 5, 0.1, 21)
	return k.instance()


static func small_car(col: Color) -> MeshInstance3D:
	var k := MeshKit.new()
	k.jitter = 0.02
	k.box(Vector3(0, 0.55, 0), Vector3(1.55, 0.45, 3.7), col)
	k.frustum(Vector3(0, 0.77, 0.2), Vector2(1.45, 2.1), Vector2(1.2, 1.4), 0.5, Color(0.25, 0.32, 0.35))
	k.box(Vector3(0, 1.29, 0.2), Vector3(1.2, 0.05, 1.42), col.lightened(0.15))
	k.box(Vector3(0, 0.4, -1.88), Vector3(1.5, 0.14, 0.1), DARK)
	k.box(Vector3(0, 0.4, 1.88), Vector3(1.5, 0.14, 0.1), DARK)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.55, 0.62, -1.86), Vector3(0.24, 0.14, 0.04), Color(1, 0.95, 0.8))
		for z: float in [-1.15, 1.15]:
			k.cyl(Vector3(sx * 0.62, 0.32, z), Vector3(sx * 0.80, 0.32, z), 0.32, 0.32, DARK, 9, STEEL)
	return k.instance()


# --- Menschen und Tiere -----------------------------------------------------

## Sitzender Oberkörper für Fahrer und Mitfahrer.
static func bust(sd: int, role := "") -> MeshInstance3D:
	return Folk.bust(sd, role)


## Tier mit Gelenken, siehe Fauna und Critter
static func animal(kind: String) -> Critter:
	return Fauna.make(kind)
