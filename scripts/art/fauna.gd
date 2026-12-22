class_name Fauna
extends RefCounted
## Baukasten für alle Tiere: Körper aus Querschnitten geformt, Einzelteile an Gelenken.
## Maße in Metern, vorne ist -Z. Querschnitte: [z, y, halbe Breite, halbe Höhe].

const DARK := Color(0.10, 0.08, 0.08)
const CREAM := Color(0.93, 0.88, 0.78)
const WHITE := Color(0.96, 0.95, 0.92)

static var _cache := {}


## Fertiges Tier mit Gelenken.
static func make(kind: String) -> Critter:
	if not _cache.has(kind):
		_cache[kind] = _build(kind)
	var c := Critter.new()
	c.setup(kind, _cache[kind])
	return c


# --- Formen -------------------------------------------------------------------

static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)


## Schlauch durch Querschnitte, dazwischen weich verlaufend. paint(p, oben, ring, seite) -> Color
static func loft(k: MeshKit, r: Array, sides: int, sub: int, paint: Callable, x := 0.0, inset := 0.0, over := Color.TRANSPARENT) -> void:
	var rows: Array = []
	for i in r.size() - 1:
		var q0: Array = r[maxi(i - 1, 0)]
		var q1: Array = r[i]
		var q2: Array = r[i + 1]
		var q3: Array = r[mini(i + 2, r.size() - 1)]
		for s in sub + (1 if i == r.size() - 2 else 0):
			var o: Array[float] = []
			for c in 4:
				o.append(_cr(q0[c], q1[c], q2[c], q3[c], float(s) / sub))
			rows.append(o)
	var pts: Array = []
	var mid: Array[Vector3] = []
	for i in rows.size():
		var a: Array = rows[maxi(i - 1, 0)]
		var b: Array = rows[mini(i + 1, rows.size() - 1)]
		var t := Vector3(0, float(b[1]) - float(a[1]), float(b[0]) - float(a[0])).normalized()
		var up := Vector3.RIGHT.cross(t)
		var c := Vector3(x, rows[i][1], rows[i][0])
		var row: Array[Vector3] = []
		for s in sides:
			var an := TAU * (s + 0.5) / sides
			row.append(c + Vector3.RIGHT * cos(an) * maxf(rows[i][2], 0.002) + up * sin(an) * maxf(rows[i][3], 0.002))
		pts.append(row)
		mid.append(c)
	var flip := 1.0 if (float(r[0][0]) >= float(r[-1][0])) else -1.0
	for i in rows.size() - 1:
		var m := (mid[i] + mid[i + 1]) * 0.5
		for s in sides:
			var n := (s + 1) % sides
			var q: Array[Vector3] = [pts[i][s], pts[i][n], pts[i + 1][n], pts[i + 1][s]]
			var c := (q[0] + q[1] + q[2] + q[3]) * 0.25
			var u := sin(TAU * (s + 1.0) / sides) * flip
			k.quad(q[0], q[1], q[2], q[3], paint.call(c, u, i, s), m)
			if over.a > 0.0:
				# Fellflecken als leicht erhabene Platten (Giraffe)
				var out := (c - m).normalized() * 0.007
				var h := (i * 37 + s * 91) % 17 / 17.0
				var e: Array[Vector3] = []
				for j in 4:
					e.append(q[j].lerp(c, inset * (0.7 + 0.6 * fposmod(h * (j + 1) * 3.7, 1.0))) + out)
				if u > -0.75:
					k.quad_n(e[0], e[1], e[2], e[3], over.lightened(h * 0.10), out.normalized())
	for e: int in [0, rows.size() - 1]:
		var o := 1 if e == 0 else rows.size() - 2
		var tip := mid[e] + (mid[e] - mid[o]).normalized() * minf(rows[e][2], rows[e][3]) * 0.45
		for s in sides:
			var n := (s + 1) % sides
			var u := sin(TAU * (s + 1.0) / sides) * flip
			k.tri(tip, pts[e][s], pts[e][n], paint.call(tip, u, 0 if e == 0 else rows.size() - 2, s), mid[o])


static func plain(col: Color) -> Callable:
	return func(_p: Vector3, _u: float, _i: int, _s: int) -> Color: return col


## Rücken dunkler, Bauch heller: so wirken Tiere rund.
static func fur(col: Color, belly: Color) -> Callable:
	return func(_p: Vector3, u: float, _i: int, _s: int) -> Color:
		if u < -0.55:
			return belly
		if u < -0.1:
			return col.lerp(belly, 0.28)
		return col.darkened(0.10) if u > 0.75 else col


static func eyes(k: MeshKit, p: Vector3, r: float, iris := DARK) -> void:
	for sx: float in [-1.0, 1.0]:
		var c := Vector3(p.x * sx, p.y, p.z)
		k.blob(c, Vector3(r * 0.75, r, r), iris, 8, 5, 0.0)
		if iris != DARK:
			k.blob(c + Vector3(sx * r * 0.32, 0, -r * 0.42), Vector3.ONE * r * 0.62, DARK, 6, 4, 0.0)
		k.blob(c + Vector3(sx * r * 0.55, r * 0.42, -r * 0.50), Vector3.ONE * r * 0.34, Color.WHITE, 5, 3, 0.0)


## Blattförmiges Ohr, innen heller
static func leaf(k: MeshKit, a: Vector3, b: Vector3, w: float, col: Color, inner: Color, belly := 0.45) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.FORWARD).normalized() * w * 0.5
	var fw := side.cross(d).normalized()
	if fw.z > 0.0:
		fw = -fw
	var m := a.lerp(b, belly)
	var back := m - fw * w * 0.30
	var t := m.lerp(b, 0.62)
	var rim: Array[Vector3] = [a, m + side, t + side * 0.62, b, t - side * 0.62, m - side]
	for i in 6:
		var p := rim[i]
		var q := rim[(i + 1) % 6]
		k.tri_n(back, p, q, inner if i in [1, 2, 3, 4] else inner.lerp(col, 0.5), fw)
		k.tri_n(back - fw * 0.006, p, q, col, -fw)


## Dünne Fläche, beidseitig sichtbar
static func plate(k: MeshKit, p: Array[Vector3], col: Color, out := Vector3.UP) -> void:
	for s: float in [1.0, -1.0]:
		var o := out * 0.004 * s
		k.quad_n(p[0] + o, p[1] + o, p[2] + o, p[3] + o, col if s > 0.0 else col.darkened(0.12), out * s)


static func part(parts: Array, n: String, parent: String, at: Vector3, rot := 0.0) -> MeshKit:
	var k := MeshKit.new()
	k.jitter = 0.025
	parts.append({"n": n, "p": parent, "at": at, "rot": rot, "k": k})
	return k


## Teil, dessen Formen in Körperkoordinaten angegeben werden
static func abs_part(parts: Array, n: String, parent: String, pivot: Vector3, from: Vector3) -> MeshKit:
	var k := part(parts, n, parent, pivot - from)
	k.xf.origin = -pivot
	return k


static func _build(kind: String) -> Dictionary:
	var sp: Dictionary
	match kind:
		"croc":
			sp = _croc()
		"meerkat":
			sp = _meerkat()
		"flamingo", "ostrich", "vulture", "egret", "crane", "guinea", "roller":
			sp = _bird(kind)
		_:
			sp = _quad(kind)
	# Fernmodell: alles in einem Netz
	var far := MeshKit.new()
	var glob := {"": Transform3D.IDENTITY}
	for p: Dictionary in sp.parts:
		var t: Transform3D = glob[p.p] * Transform3D(Basis(Vector3.RIGHT, p.rot), p.at)
		glob[p.n] = t
		var k: MeshKit = p.k
		if not p.get("air", false):
			for i in k.v.size():
				far.v.append(t * k.v[i])
				far.n.append(t.basis * k.n[i])
				far.c.append(k.c[i])
		p["mesh"] = k.commit()
		p.erase("k")
	sp["far"] = far.commit()
	return sp


# --- Vierbeiner -----------------------------------------------------------------

static func _quad(kind: String) -> Dictionary:
	var col := Color(0.76, 0.49, 0.27)
	var belly := WHITE
	var legc := Color.TRANSPARENT
	var scl := 1.0
	var sp := {"type": "quad", "gallop": 1.0, "trot": 1.0, "hop": 0.05, "graze": true, "tail_run": -0.8, "bend": -1.0, "near": 120.0}
	var tr: Array
	var nk: Array
	var np: Vector3
	var hd: Array
	var hp: Vector3
	var eye: Vector3
	var er := 0.026
	var iris := DARK
	var ear: Array          ## Ansatz, Spitze, Breite
	var inner := Color(0.86, 0.68, 0.60)
	var fl: Array           ## x, z, Höhe, Oberteil, Radien oben/Knie/unten
	var bl: Array
	var foot := "hoof"
	var fr := 0.03
	var fc := DARK
	var tail: Array         ## Ansatz, Länge, Radius, Quaste
	var tuft := DARK
	var sub := 2
	var sides := 10
	match kind:
		"zebra":
			col = WHITE
			tr = [[.72, 1.08, .10, .14], [.60, 1.07, .24, .27], [.30, 1.03, .285, .30], [-.05, 1.00, .30, .32], [-.35, 1.03, .27, .32], [-.58, 1.08, .20, .28], [-.70, 1.12, .12, .18]]
			np = Vector3(0, 1.15, -.50)
			nk = [[-.45, 1.12, .15, .26], [-.68, 1.36, .11, .18], [-.88, 1.60, .085, .14]]
			hp = Vector3(0, 1.62, -.88)
			hd = [[-.82, 1.66, .075, .10], [-.93, 1.66, .098, .125], [-1.10, 1.56, .082, .10], [-1.28, 1.45, .058, .07], [-1.38, 1.39, .064, .064], [-1.43, 1.365, .04, .04]]
			eye = Vector3(.092, 1.625, -1.02)
			er = 0.040
			ear = [Vector3(.055, 1.75, -.87), Vector3(.10, 1.94, -.85), .085]
			fl = [.15, -.48, .92, .46, .10, .052, .034]
			bl = [.15, .50, .96, .48, .15, .054, .035]
			fr = .046
			tail = [Vector3(0, 1.16, .72), .62, .022]
			sub = 4
		"giraffe":
			col = Color(0.93, 0.82, 0.60)
			belly = CREAM
			tr = [[.85, 2.15, .10, .20], [.72, 2.15, .28, .34], [.35, 2.18, .38, .44], [-.10, 2.28, .42, .52], [-.50, 2.42, .38, .55], [-.78, 2.52, .26, .42], [-.92, 2.58, .16, .26]]
			np = Vector3(0, 2.60, -.65)
			nk = [[-.60, 2.55, .22, .42], [-.86, 3.05, .15, .26], [-1.08, 3.65, .115, .18], [-1.26, 4.25, .095, .14], [-1.36, 4.52, .085, .115]]
			hp = Vector3(0, 4.55, -1.36)
			hd = [[-1.28, 4.58, .08, .09], [-1.40, 4.60, .125, .13], [-1.55, 4.50, .10, .105], [-1.76, 4.36, .07, .075], [-1.86, 4.31, .072, .062], [-1.91, 4.29, .045, .035]]
			eye = Vector3(.108, 4.57, -1.49)
			er = 0.042
			ear = [Vector3(.10, 4.63, -1.34), Vector3(.36, 4.71, -1.28), .11]
			fl = [.20, -.60, 2.15, 1.10, .17, .085, .055]
			bl = [.20, .62, 1.95, .95, .24, .085, .055]
			fr = .085
			tail = [Vector3(0, 2.30, .84), .95, .025]
			sp.graze = false
			sp.trot = 0.35
			sp.near = 220.0
			sub = 3
		"elephant", "calf":
			col = Color(0.56, 0.53, 0.51)
			belly = col.darkened(0.08)
			inner = Color(0.66, 0.55, 0.52)
			tr = [[1.78, 1.95, .25, .35], [1.50, 2.00, .72, .80], [.80, 2.02, .92, .95], [.0, 1.98, .98, 1.0], [-.70, 2.10, .88, .95], [-1.25, 2.25, .62, .75], [-1.50, 2.35, .40, .50]]
			np = Vector3(0, 2.35, -1.20)
			nk = [[-1.10, 2.25, .60, .75], [-1.50, 2.42, .50, .60]]
			hp = Vector3(0, 2.50, -1.50)
			hd = [[-1.40, 2.55, .35, .42], [-1.70, 2.70, .52, .62], [-2.00, 2.57, .50, .60], [-2.25, 2.30, .37, .45], [-2.42, 2.08, .25, .28]]
			eye = Vector3(.435, 2.44, -2.12)
			er = 0.055 if kind == "elephant" else 0.085
			fl = [.50, -.85, 1.70, .88, .33, .245, .225]
			bl = [.48, 1.00, 1.75, .90, .40, .235, .215]
			foot = "pad"
			fr = .25
			fc = Color(0.80, 0.74, 0.66)
			tail = [Vector3(0, 2.35, 1.74), 1.15, .05]
			sp.merge({"gallop": 0.0, "trot": 0.0, "hop": 0.02, "tail_run": -1.2, "bend": 1.0, "near": 190.0}, true)
			scl = 1.0 if kind == "elephant" else 0.42
		"buffalo", "cattle":
			var cow := kind == "cattle"
			col = Color(0.66, 0.40, 0.25) if cow else Color(0.36, 0.30, 0.27)
			belly = Color(0.90, 0.82, 0.72) if cow else col.darkened(0.15)
			tr = [[.88, 1.15, .10, .16], [.74, 1.14, .30, .32], [.35, 1.10, .385, .40], [-.10, 1.12, .41, .43], [-.50, 1.20, .37, .42], [-.78, 1.24, .25, .32], [-.90, 1.25, .16, .22]]
			np = Vector3(0, 1.24, -.72)
			nk = [[-.66, 1.22, .23, .30], [-.92, 1.27, .17, .22], [-1.08, 1.32, .13, .16]]
			hp = Vector3(0, 1.33, -1.08)
			hd = [[-1.02, 1.36, .11, .13], [-1.14, 1.36, .155, .17], [-1.32, 1.24, .12, .13], [-1.50, 1.10, .098, .10], [-1.58, 1.05, .098, .085], [-1.63, 1.02, .06, .055]]
			eye = Vector3(.135, 1.33, -1.23)
			er = 0.036
			ear = [Vector3(.13, 1.33, -1.10), Vector3(.42, 1.22, -1.07), .14]
			fl = [.20, -.55, .98, .50, .14, .07, .052]
			bl = [.20, .60, 1.00, .50, .19, .07, .052]
			fr = .07
			tail = [Vector3(0, 1.26, .87), .75, .026]
			sp.near = 130.0
		"wildebeest":
			col = Color(0.47, 0.42, 0.41)
			belly = col.darkened(0.12)
			legc = Color(0.62, 0.50, 0.38)
			tr = [[.68, 1.02, .07, .12], [.58, 1.02, .20, .23], [.25, 1.02, .25, .28], [-.10, 1.05, .26, .31], [-.40, 1.12, .24, .33], [-.60, 1.17, .16, .25], [-.70, 1.20, .10, .16]]
			np = Vector3(0, 1.20, -.50)
			nk = [[-.46, 1.18, .15, .25], [-.70, 1.28, .105, .17], [-.90, 1.36, .08, .12]]
			hp = Vector3(0, 1.37, -.90)
			hd = [[-.84, 1.40, .07, .085], [-.94, 1.40, .102, .115], [-1.10, 1.28, .078, .09], [-1.28, 1.12, .062, .07], [-1.37, 1.04, .072, .068], [-1.41, 1.01, .045, .04]]
			eye = Vector3(.088, 1.36, -1.03)
			er = 0.030
			ear = [Vector3(.08, 1.42, -.90), Vector3(.25, 1.39, -.86), .075]
			fl = [.15, -.46, 1.00, .50, .095, .044, .028]
			bl = [.14, .48, .92, .46, .14, .044, .028]
			fr = .042
			tail = [Vector3(0, 1.08, .68), .72, .024]
			sub = 3
		"lion", "lioness":
			col = Color(0.84, 0.63, 0.36)
			belly = CREAM
			inner = Color(0.90, 0.72, 0.56)
			iris = Color(0.93, 0.66, 0.16)
			tr = [[.68, .82, .07, .10], [.58, .82, .17, .19], [.25, .80, .20, .205], [-.10, .79, .225, .23], [-.42, .84, .21, .25], [-.60, .90, .14, .19], [-.68, .92, .09, .12]]
			np = Vector3(0, .94, -.50)
			nk = [[-.46, .92, .15, .20], [-.66, 1.02, .125, .155], [-.78, 1.08, .11, .13]]
			hp = Vector3(0, 1.09, -.78)
			hd = [[-.72, 1.10, .10, .11], [-.82, 1.12, .15, .15], [-.93, 1.09, .135, .125], [-1.03, 1.035, .092, .080], [-1.10, 1.015, .078, .062], [-1.13, 1.01, .045, .035]]
			eye = Vector3(.072, 1.135, -1.005)
			er = 0.033
			ear = [Vector3(.09, 1.20, -.82), Vector3(.155, 1.32, -.80), .13]
			fl = [.14, -.42, .78, .40, .105, .062, .052]
			bl = [.14, .46, .78, .38, .15, .064, .048]
			foot = "paw"
			fr = .072
			fc = col.lightened(0.12)
			tail = [Vector3(0, .90, .66), .80, .026]
			tuft = Color(0.33, 0.18, 0.10)
			sp.graze = false
			sp.tail_run = -1.1
		"rhino":
			col = Color(0.60, 0.57, 0.54)
			belly = col.darkened(0.10)
			tr = [[1.30, 1.15, .12, .20], [1.12, 1.18, .40, .42], [.60, 1.15, .56, .56], [.0, 1.13, .60, .58], [-.50, 1.22, .54, .58], [-.90, 1.32, .38, .46], [-1.05, 1.30, .26, .32]]
			np = Vector3(0, 1.28, -.90)
			nk = [[-.85, 1.28, .36, .44], [-1.15, 1.18, .27, .33], [-1.30, 1.12, .22, .27]]
			hp = Vector3(0, 1.12, -1.28)
			hd = [[-1.20, 1.15, .18, .22], [-1.35, 1.12, .23, .26], [-1.60, .96, .18, .19], [-1.82, .80, .175, .17], [-1.95, .72, .165, .13], [-2.0, .70, .10, .08]]
			eye = Vector3(.202, 1.07, -1.50)
			er = 0.038
			ear = [Vector3(.14, 1.33, -1.30), Vector3(.24, 1.58, -1.32), .16]
			fl = [.32, -.72, .95, .46, .23, .14, .125]
			bl = [.33, .85, 1.00, .48, .29, .145, .125]
			foot = "pad"
			fr = .15
			fc = Color(0.74, 0.68, 0.60)
			tail = [Vector3(0, 1.32, 1.28), .55, .035]
			sp.near = 150.0
		"hippo":
			col = Color(0.52, 0.41, 0.42)
			belly = Color(0.80, 0.58, 0.56)
			tr = [[1.35, .95, .15, .20], [1.15, .95, .48, .45], [.60, .93, .66, .60], [.0, .92, .70, .62], [-.50, .98, .62, .58], [-.85, 1.05, .46, .48], [-1.0, 1.08, .35, .38]]
			np = Vector3(0, 1.08, -.85)
			nk = [[-.80, 1.08, .42, .45], [-1.10, 1.12, .35, .37]]
			hp = Vector3(0, 1.12, -1.10)
			hd = [[-1.00, 1.18, .30, .28], [-1.20, 1.23, .34, .28], [-1.45, 1.16, .28, .21], [-1.70, 1.09, .36, .20], [-1.90, 1.05, .37, .19], [-2.0, 1.02, .25, .12]]
			eye = Vector3(.275, 1.475, -1.30)
			er = 0.056
			ear = [Vector3(.23, 1.44, -1.06), Vector3(.33, 1.59, -1.05), .12]
			fl = [.38, -.60, .72, .36, .22, .17, .155]
			bl = [.38, .80, .74, .37, .26, .17, .155]
			foot = "pad"
			fr = .18
			fc = Color(0.74, 0.58, 0.55)
			tail = [Vector3(0, 1.10, 1.32), .30, .04]
			sp.near = 160.0
			sp.graze = false
		"warthog":
			col = Color(0.56, 0.41, 0.33)
			belly = col.lightened(0.10)
			tr = [[.46, .56, .06, .09], [.38, .55, .15, .17], [.10, .53, .195, .20], [-.20, .55, .20, .22], [-.38, .59, .16, .19], [-.46, .60, .10, .13]]
			np = Vector3(0, .59, -.36)
			nk = [[-.34, .59, .15, .18], [-.48, .57, .13, .15]]
			hp = Vector3(0, .57, -.47)
			hd = [[-.42, .59, .11, .13], [-.52, .585, .145, .15], [-.66, .50, .11, .11], [-.80, .415, .085, .078], [-.88, .38, .098, .076], [-.90, .375, .075, .055]]
			eye = Vector3(.108, .62, -.575)
			er = 0.024
			ear = [Vector3(.09, .69, -.46), Vector3(.19, .84, -.44), .095]
			fl = [.11, -.28, .44, .22, .075, .036, .028]
			bl = [.11, .30, .46, .23, .11, .036, .028]
			fr = .036
			tail = [Vector3(0, .62, .45), .34, .013]
			sp.tail_run = -2.9
			sp.near = 90.0
		"goat":
			col = Color(0.93, 0.89, 0.81)
			belly = WHITE
			tr = [[.40, .62, .05, .08], [.35, .61, .13, .15], [.15, .56, .175, .18], [-.10, .55, .17, .175], [-.30, .59, .13, .16], [-.38, .62, .07, .10]]
			np = Vector3(0, .66, -.30)
			nk = [[-.27, .64, .085, .12], [-.38, .76, .06, .085], [-.45, .87, .052, .07]]
			hp = Vector3(0, .88, -.45)
			hd = [[-.40, .90, .045, .055], [-.47, .905, .066, .075], [-.56, .865, .052, .06], [-.66, .81, .038, .044], [-.69, .795, .025, .028]]
			eye = Vector3(.057, .893, -.52)
			er = 0.023
			ear = [Vector3(.05, .93, -.44), Vector3(.17, .88, -.43), .065]
			fl = [.085, -.26, .50, .26, .055, .029, .022]
			bl = [.09, .28, .52, .26, .08, .030, .022]
			fr = .030
			tail = [Vector3(0, .68, .39), .13, .022]
			tuft = WHITE
			sp.tail_run = -2.4
			sp.near = 80.0
		_:
			kind = "antelope"
			tr = [[.56, .92, .05, .08], [.50, .90, .15, .18], [.25, .86, .185, .205], [-.05, .84, .19, .205], [-.30, .86, .175, .20], [-.46, .91, .12, .17], [-.54, .95, .07, .10]]
			np = Vector3(0, .96, -.40)
			nk = [[-.36, .93, .095, .15], [-.50, 1.10, .065, .10], [-.62, 1.30, .055, .08]]
			hp = Vector3(0, 1.32, -.62)
			hd = [[-.565, 1.345, .045, .06], [-.64, 1.36, .07, .082], [-.74, 1.31, .057, .067], [-.86, 1.245, .037, .044], [-.92, 1.215, .028, .030]]
			eye = Vector3(.061, 1.348, -.70)
			er = 0.028
			ear = [Vector3(.045, 1.41, -.60), Vector3(.16, 1.55, -.55), .085]
			fl = [.10, -.36, .80, .40, .07, .031, .019]
			bl = [.11, .40, .84, .42, .11, .034, .020]
			fr = .028
			tail = [Vector3(0, .97, .55), .24, .022]
			tuft = WHITE
			sp.hop = 0.24
			sp.tail_run = -2.0
			sub = 3
	if legc.a == 0.0:
		legc = col
	var parts: Array = []
	var mid := Vector3(0, float(fl[2]), 0)
	var skin := fur(col, belly)
	var black := Color(0.13, 0.12, 0.13)
	var stripe := func(_p: Vector3, u: float, i: int, _s: int) -> Color:
		return black if i % 2 == 0 and u > -0.85 else WHITE
	var spot := Color(0.62, 0.35, 0.17)
	var giraffe := kind == "giraffe"
	var zebra := kind == "zebra"
	# Rumpf
	var b := abs_part(parts, "Body", "", mid, Vector3.ZERO)
	var tp := skin
	if zebra:
		tp = stripe
	elif kind == "wildebeest":
		tp = func(p: Vector3, u: float, i: int, _s: int) -> Color:
			return col.darkened(0.38) if p.z < 0.15 and i % 2 == 0 and u > -0.3 else (belly if u < -0.5 else col)
	elif kind == "antelope":
		tp = func(p: Vector3, u: float, _i: int, _s: int) -> Color:
			if p.z > 0.47 and u < 0.3:
				return WHITE
			return belly if u < -0.5 else (col.lightened(0.16) if u < 0.35 else col.darkened(0.06))
	elif kind == "cattle":
		tp = func(p: Vector3, u: float, i: int, s: int) -> Color:
			var q := sin(p.z * 5.1 + 1.0) + sin(p.y * 7.0 + p.x * 6.0)
			return belly if q > 0.75 or u < -0.6 else col
	loft(b, tr, 12 if giraffe else sides, sub, tp, 0.0, 0.20, spot if giraffe else Color.TRANSPARENT)
	# Hals und Kopf
	var n := abs_part(parts, "Neck", "Body", np, mid)
	# Halsansatz schmaler und mit Kugelgelenk, damit beim Grasen keine Kante heraussteht
	nk[0][2] = float(nk[0][2]) * 0.86
	nk[0][3] = float(nk[0][3]) * 0.70
	if not zebra and not giraffe:
		var js := minf(float(nk[1][3]) * 1.12, float(nk[0][3]) * 1.15)
		b.blob(np, Vector3(float(nk[1][2]) * 1.12, js, js), col, 9, 6, 0.0)
	loft(n, nk, 8 if not giraffe else 9, sub if not giraffe else 4, stripe if zebra else fur(col, belly if kind in ["antelope", "lion", "lioness", "cattle"] else col), 0.0, 0.20, spot if giraffe else Color.TRANSPARENT)
	var h := abs_part(parts, "Head", "Neck", hp, np)
	var snout: float = hd[-1][0]
	var ln := absf(float(hd[-1][0]) - float(hd[0][0]))
	var nose := {"zebra": black, "antelope": Color(0.20, 0.15, 0.13), "lion": CREAM, "lioness": CREAM, "buffalo": Color(0.13, 0.11, 0.11), "cattle": Color(0.86, 0.68, 0.58), "wildebeest": black, "giraffe": Color(0.70, 0.55, 0.42), "warthog": Color(0.46, 0.33, 0.29), "goat": Color(0.88, 0.70, 0.62), "hippo": Color(0.72, 0.53, 0.52)}
	var nc: Color = nose.get(kind, col.darkened(0.08))
	var part_len := 0.30 if kind != "antelope" else 0.10
	var hsub := 3 if zebra else 2
	var face := func(p: Vector3, u: float, i: int, _s: int) -> Color:
		if p.z < snout + ln * part_len:
			return nc
		if zebra:
			return black if i % 2 == 0 else WHITE
		if kind == "wildebeest":
			return col.darkened(0.42)
		if u < -0.5:
			return belly
		return col.darkened(0.05) if u > 0.7 else col.lightened(0.03)
	loft(h, hd, 9, hsub, face)
	eyes(h, eye, er, iris)
	if not ear.is_empty():
		for i in 2:
			var sx := i * 2.0 - 1.0
			var f := Vector3(sx, 1, 1)
			var e := abs_part(parts, "Ear%d" % i, "Head", (ear[0] as Vector3) * f, hp)
			leaf(e, (ear[0] as Vector3) * f, (ear[1] as Vector3) * f, ear[2], col.darkened(0.12) if not zebra else black, inner)
	# Beine
	for i in 4:
		var s: Array = fl if i < 2 else bl
		var sx := i % 2 * 2.0 - 1.0
		var at := Vector3(sx * float(s[0]), s[2], s[1])
		_leg(parts, i, at, mid, s, foot, fr, fc, legc, kind)
	# Schwanz
	var ta: Vector3 = tail[0]
	var tl: float = tail[1]
	var q := part(parts, "Tail", "Body", ta - mid)
	var tcol := col if not zebra else WHITE
	if kind == "antelope":
		tcol = WHITE
	loft(q, [[0.0, 0.03, tail[2] * 1.5, tail[2] * 1.5], [0.05, -tl * 0.35, tail[2], tail[2]], [0.07, -tl * 0.75, tail[2] * 0.75, tail[2] * 0.75]], 6, 2, plain(tcol))
	q.blob(Vector3(0, -tl * 0.88, 0.075), Vector3(float(tail[2]) * 1.5 + 0.008, tl * 0.16, float(tail[2]) * 1.5 + 0.008), tuft, 6, 4, 0.10)
	_extras(kind, parts, b, n, h, col, hp)
	sp.merge({"parts": parts, "scale": scl, "leg": (float(fl[2]) + float(bl[2])) * 0.5, "feet": [fl, fl, bl, bl], "mid": mid.y, "tuck": foot != "paw"})
	# Wie weit der Hals zum Grasen hinunter muss
	var low := INF
	for r: Array in tr:
		low = minf(low, float(r[1]) - float(r[3]))
	sp["drop"] = low - 0.015
	var muzzle := Vector3(0, float(hd[-1][1]) - float(hd[-1][3]), snout) - hp
	sp["graze_neck"] = 0.0
	sp["graze_head"] = 0.0
	sp["graze_drop"] = 0.0
	if sp.graze:
		# Hals und Kopf auf ein steiles, aber natürliches Maß senken, bis das Maul unten ist
		var na := atan2(hp.y - np.y, np.z - hp.z)
		var ha := atan2(muzzle.y, -muzzle.z)
		for j in 41:
			var part_way := j / 40.0
			var th := (-1.20 - na) * part_way
			var hh := (-1.25 - ha) * part_way - th
			var p := np + (hp - np).rotated(Vector3.RIGHT, th) + muzzle.rotated(Vector3.RIGHT, th + hh)
			sp["graze_neck"] = th
			sp["graze_head"] = hh
			sp["graze_drop"] = clampf(p.y - 0.06, 0.0, 0.16 * float(fl[2]))
			if p.y < 0.06:
				break
	return sp


static func _leg(parts: Array, i: int, at: Vector3, mid: Vector3, s: Array, foot: String, fr: float, fc: Color, col: Color, kind: String) -> void:
	var u: float = s[3]
	var l := float(s[2]) * 1.02 - u
	var a := part(parts, "Leg%d" % i, "Body", at - mid)
	var rt: float = s[4]
	var rk: float = s[5]
	var ra: float = s[6]
	var black := Color(0.13, 0.12, 0.13)
	var paint := plain(col)
	var low := plain(col)
	var n := 2
	if kind == "zebra":
		n = 3
		paint = func(_p: Vector3, _u: float, j: int, _s: int) -> Color: return black if j % 2 == 0 else WHITE
		low = paint
	elif kind == "giraffe":
		low = plain(CREAM)
	elif kind == "buffalo" or kind == "wildebeest":
		low = plain(col.darkened(0.15))
	elif kind == "antelope":
		low = plain(col.lightened(0.18))
	# Oberteil: Muskel, nach unten schlank
	_bone(a, [[0.0, rt * 0.55, rt * 0.80], [-u * 0.22, rt * 0.80, rt * 1.25], [-u * 0.62, lerpf(rt, rk, 0.62), lerpf(rt, rk, 0.55) * 1.1], [-u, rk, rk * 1.08]], 8, n, paint, Color(0.62, 0.35, 0.17) if kind == "giraffe" else Color.TRANSPARENT)
	var b := part(parts, "Shin%d" % i, "Leg%d" % i, Vector3(0, -u, 0))
	b.blob(Vector3.ZERO, Vector3(rk, rk * 1.05, rk * 1.1), low.call(Vector3.ZERO, 0.0, 0, 0), 8, 4, 0.0)
	_bone(b, [[0.0, rk, rk * 1.05], [-l * 0.35, lerpf(rk, ra, 0.75), lerpf(rk, ra, 0.75)], [-l * 0.80, ra, ra], [-l * 0.93, ra * 1.15, ra * 1.2]], 7, n, low, Color.TRANSPARENT)
	match foot:
		"hoof":
			b.frustum(Vector3(0, -l, -fr * 0.25), Vector2(fr * 2.0, fr * 2.5), Vector2(fr * 1.5, fr * 1.8), l * 0.085 + 0.01, fc)
		"paw":
			b.blob(Vector3(0, -l + fr * 0.55, -fr * 0.45), Vector3(fr * 0.95, fr * 0.62, fr * 1.35), fc, 8, 5, 0.0)
			for x: float in [-0.5, 0.0, 0.5]:
				b.blob(Vector3(x * fr, -l + fr * 0.38, -fr * 1.5), Vector3.ONE * fr * 0.36, fc.lightened(0.05), 6, 4, 0.0)
		_:
			b.cyl(Vector3(0, -l * 0.86, 0), Vector3(0, -l, 0), ra * 1.02, fr, col.darkened(0.05), 10)
			for x: float in [-0.55, 0.0, 0.55]:
				b.blob(Vector3(x * fr, -l + 0.05, -fr * (0.98 - absf(x) * 0.3)), Vector3(fr * 0.26, fr * 0.30, fr * 0.14), fc, 6, 4, 0.0)


## Knochen nach unten: [y, halbe Breite, halbe Tiefe]
static func _bone(k: MeshKit, r: Array, sides: int, sub: int, paint: Callable, over: Color) -> void:
	var o: Array = []
	for q: Array in r:
		o.append([0.0, q[0], q[1], q[2]])
	loft(k, o, sides, sub, paint, 0.0, 0.18, over)


static func _extras(kind: String, parts: Array, b: MeshKit, n: MeshKit, h: MeshKit, col: Color, hp: Vector3) -> void:
	var horn := Color(0.24, 0.20, 0.17)
	match kind:
		"zebra":
			for i in 9:
				var t := i / 8.0
				var p := Vector3(0, 1.36, -.44).lerp(Vector3(0, 1.79, -.86), t)
				n.box(p + Vector3(0, 0.045, 0), Vector3(0.035, 0.15, 0.075), Color(0.13, 0.12, 0.13) if i % 2 == 0 else WHITE, Vector3(0.75, 0, 0))
			h.box(Vector3(0, 1.80, -.93), Vector3(0.035, 0.12, 0.08), Color(0.13, 0.12, 0.13), Vector3(0.4, 0, 0))
		"giraffe":
			for i in 14:
				var p := Vector3(0, 2.98, -.55).lerp(Vector3(0, 4.62, -1.25), i / 13.0)
				n.box(p, Vector3(0.03, 0.15, 0.09), Color(0.55, 0.30, 0.15), Vector3(0.38, 0, 0))
			for sx: float in [-1.0, 1.0]:
				h.cyl(Vector3(sx * .055, 4.68, -1.38), Vector3(sx * .075, 4.87, -1.34), .026, .022, col, 6)
				h.blob(Vector3(sx * .076, 4.89, -1.335), Vector3(.036, .036, .036), Color(0.30, 0.18, 0.12), 6, 4, 0.0)
				h.blob(Vector3(sx * .035, 4.335, -1.89), Vector3(.012, .012, .012), DARK, 5, 3, 0.0)
		"elephant", "calf":
			for i in 2:
				var sx := i * 2.0 - 1.0
				var pv := Vector3(sx * .44, 2.72, -1.72)
				var e := abs_part(parts, "Ear%d" % i, "Head", pv, hp)
				var rim: Array[Vector2] = [Vector2(0, .30), Vector2(.42, .44), Vector2(.80, .30), Vector2(.95, -.08), Vector2(.80, -.52), Vector2(.48, -.98), Vector2(.18, -.78), Vector2(0, -.42)]
				var c := pv + Vector3(sx * .42, -.12, .10)
				for j in rim.size():
					var p := pv + Vector3(sx * rim[j].x, rim[j].y, .22 * rim[j].x)
					var r := rim[(j + 1) % rim.size()]
					var q := pv + Vector3(sx * r.x, r.y, .22 * r.x)
					e.tri_n(c, p, q, Color(0.66, 0.55, 0.52).lerp(col, 0.35), Vector3.FORWARD)
					e.tri_n(c + Vector3(0, 0, .05), p, q, col.darkened(0.04), Vector3.BACK)
				if kind == "elephant":
					var ivory := Color(0.95, 0.91, 0.80)
					h.cyl(Vector3(sx * .23, 2.12, -2.25), Vector3(sx * .30, 1.80, -2.62), .075, .06, ivory, 7)
					h.cyl(Vector3(sx * .30, 1.80, -2.62), Vector3(sx * .27, 1.76, -2.98), .06, .012, ivory, 7)
			h.blob(Vector3(0, 1.98, -2.08), Vector3(.20, .16, .26), col.darkened(0.06), 8, 4, 0.0)
			var r: Array[float] = [.235, .185, .14, .105, .075]
			var pt := Vector3(0, 2.12, -2.36)
			for i in 4:
				var t := part(parts, "Trunk%d" % i, "Head" if i == 0 else "Trunk%d" % (i - 1), pt - hp if i == 0 else Vector3(0, -.44, 0), [0.28, -0.20, -0.06, 0.10][i])
				t.blob(Vector3.ZERO, Vector3.ONE * r[i], col, 9, 5, 0.0)
				var ringed := func(_p: Vector3, _u: float, j: int, _s: int) -> Color: return col if j % 2 == 0 else col.darkened(0.07)
				_bone(t, [[0.0, r[i], r[i]], [-.22, (r[i] + r[i + 1]) * .5, (r[i] + r[i + 1]) * .5], [-.44, r[i + 1], r[i + 1]]], 9, 3, ringed, Color.TRANSPARENT)
			if kind == "calf":
				for i in 7:
					h.box(Vector3((i % 3 - 1) * .13, 3.28 - absf(i - 3) * .015, -1.55 - i * .07), Vector3(.03, .17, .03), Color(0.36, 0.26, 0.22), Vector3((i - 3) * .15, 0, (i % 3 - 1) * -.3))
		"buffalo":
			for sx: float in [-1.0, 1.0]:
				h.blob(Vector3(sx * .09, 1.53, -1.13), Vector3(.12, .075, .10), horn.lightened(0.15), 7, 4, 0.04, 3)
				_horn(h, [Vector3(sx * .14, 1.52, -1.12), Vector3(sx * .34, 1.40, -1.11), Vector3(sx * .52, 1.42, -1.12), Vector3(sx * .56, 1.58, -1.15), Vector3(sx * .47, 1.70, -1.17)], .078, horn)
		"cattle":
			b.blob(Vector3(0, 1.60, -.48), Vector3(.16, .20, .26), col, 8, 5, 0.03, 3)
			for sx: float in [-1.0, 1.0]:
				_horn(h, [Vector3(sx * .09, 1.49, -1.10), Vector3(sx * .28, 1.58, -1.08), Vector3(sx * .36, 1.80, -1.08), Vector3(sx * .30, 2.02, -1.10)], .05, CREAM.darkened(0.12))
				h.blob(Vector3(sx * .045, 1.075, -1.63), Vector3(.016, .014, .014), DARK, 5, 3, 0.0)
		"wildebeest":
			for i in 8:
				var p := Vector3(0, 1.42, -.42).lerp(Vector3(0, 1.52, -.84), i / 7.0)
				n.box(p + Vector3(0, .03, 0), Vector3(.03, .17 - .01 * (i % 3), .075), DARK, Vector3(0.55, 0, 0))
				var c := Vector3(0, .97, -.58).lerp(Vector3(0, 1.17, -.90), i / 7.0)
				n.box(c, Vector3(.025, .20 - .015 * (i % 3), .055), CREAM.darkened(0.18), Vector3(-0.15, 0, 0))
			for sx: float in [-1.0, 1.0]:
				_horn(h, [Vector3(sx * .05, 1.50, -.93), Vector3(sx * .20, 1.45, -.95), Vector3(sx * .31, 1.51, -.95), Vector3(sx * .27, 1.70, -.92)], .042, DARK)
		"lion", "lioness":
			h.blob(Vector3(0, 1.062, -1.112), Vector3(.042, .026, .030), Color(0.48, 0.25, 0.21), 7, 4, 0.0)
			for sx: float in [-1.0, 1.0]:
				h.blob(Vector3(sx * .034, 1.012, -1.095), Vector3(.046, .036, .052), WHITE, 8, 5, 0.0)
			h.blob(Vector3(0, .975, -1.04), Vector3(.055, .035, .07), WHITE, 7, 4, 0.0)
			if kind == "lion":
				var m := Color(0.50, 0.28, 0.13)
				var fr := func(k: MeshKit, c: Vector3, rx: float, ry: float, l: float, cc: Color, cnt: int, lean: float) -> void:
					for i in cnt:
						var a := TAU * (i + 0.5 * (int(c.z * 50.0) % 2)) / cnt
						var d := Vector3(cos(a) * rx, sin(a) * ry, 0)
						var o := d.normalized()
						var tg := Vector3(-o.y, o.x, 0) * TAU * rx / cnt * 1.05
						var tip := c + d + o * l * 0.72 + Vector3(0, -l * 0.30, lean)
						var sh := cc.lightened(0.10 * float(i % 3) - 0.08)
						# Breite Strähnen mit runder Spitze
						var ro := c + d * 0.7
						var ma := c + d + o * l * 0.34 + Vector3(0, 0, lean * 0.4)
						for s: float in [1.0, -1.0]:
							var z := Vector3(0, 0, 0.03 - 0.03 * s)
							var cs := sh if s > 0.0 else sh.darkened(0.15)
							var dr := Vector3.FORWARD * s + o * 0.4
							k.quad_n(ro - tg + z, ro + tg + z, ma + tg * 0.85, ma - tg * 0.85, cs, dr)
							k.quad_n(ma - tg * 0.85, ma + tg * 0.85, tip + tg * 0.28, tip - tg * 0.28, cs.lightened(0.04), dr)
				h.blob(Vector3(0, 1.10, -.80), Vector3(.215, .225, .10), m, 12, 6, 0.04, 2)
				fr.call(h, Vector3(0, 1.11, -.86), .175, .185, .10, m.lightened(0.18), 15, .02)
				fr.call(h, Vector3(0, 1.10, -.80), .21, .22, .14, m, 15, .07)
				n.blob(Vector3(0, 1.00, -.66), Vector3(.25, .30, .20), m.darkened(0.12), 12, 7, 0.07, 3)
				fr.call(n, Vector3(0, 1.02, -.70), .22, .26, .15, m.darkened(0.08), 15, .09)
				fr.call(n, Vector3(0, .97, -.58), .22, .28, .14, m.darkened(0.22), 14, .12)
				n.blob(Vector3(0, .76, -.60), Vector3(.13, .15, .15), m.darkened(0.25), 8, 5, 0.09, 5)
		"rhino":
			var ho := Color(0.80, 0.74, 0.63)
			_horn(h, [Vector3(0, .88, -1.90), Vector3(0, 1.10, -2.06), Vector3(0, 1.34, -2.08), Vector3(0, 1.50, -2.02)], .115, ho)
			_horn(h, [Vector3(0, 1.05, -1.64), Vector3(0, 1.22, -1.72), Vector3(0, 1.34, -1.72)], .085, ho.darkened(0.06))
			for sx: float in [-1.0, 1.0]:
				h.blob(Vector3(sx * .135, .77, -1.94), Vector3(.02, .028, .028), DARK, 5, 3, 0.0)
				# Hautfalten
				b.ring(Vector3(0, 1.22, -.62), Vector3(0, .15, 1), .50, .035, col.darkened(0.12), 16, 4) if sx > 0.0 else b.ring(Vector3(0, 1.16, .72), Vector3(0, -.1, 1), .53, .030, col.darkened(0.12), 16, 4)
		"hippo":
			var pink := Color(0.86, 0.60, 0.58)
			for sx: float in [-1.0, 1.0]:
				h.blob(Vector3(sx * .215, 1.44, -1.25), Vector3(.085, .085, .10), col.lightened(0.05), 8, 5, 0.0)
				h.blob(Vector3(sx * .15, 1.245, -1.88), Vector3(.075, .05, .075), col.lightened(0.10), 7, 4, 0.0)
				h.blob(Vector3(sx * .15, 1.275, -1.92), Vector3(.026, .022, .026), DARK, 6, 3, 0.0)
			var j := abs_part(parts, "Jaw", "Head", Vector3(0, .98, -1.22), hp)
			loft(j, [[-1.10, .96, .24, .12], [-1.45, .90, .27, .12], [-1.72, .87, .33, .11], [-1.90, .86, .32, .09], [-1.96, .87, .22, .06]], 9, 2, plain(pink))
			for sx: float in [-1.0, 1.0]:
				j.cyl(Vector3(sx * .21, .93, -1.80), Vector3(sx * .22, 1.10, -1.82), .035, .018, CREAM, 6)
		"warthog":
			for i in 34:
				var p := Vector3(0, .73, .30).lerp(Vector3(0, .77, -.42), i / 33.0)
				var ht := (.055 + .055 * i / 33.0) * (0.75 + 0.5 * fposmod(i * 0.618, 1.0))
				b.cyl(p, p + Vector3(((i * 7) % 5 - 2) * .022, ht, .05 + .02 * (i % 3)), .017, .003, Color(0.36, 0.21, 0.13).lightened(0.05 * (i % 3)), 4)
			for i in 5:
				h.box(Vector3(0, .73 - i * .012, -.44 - i * .035), Vector3(.03, .10, .04), Color(0.30, 0.17, 0.11), Vector3(0.6, 0, 0))
			for sx: float in [-1.0, 1.0]:
				_horn(h, [Vector3(sx * .07, .40, -.80), Vector3(sx * .16, .41, -.84), Vector3(sx * .185, .48, -.85), Vector3(sx * .14, .56, -.85)], .022, CREAM)
				h.blob(Vector3(sx * .125, .515, -.64), Vector3(.032, .028, .032), col.darkened(0.15), 6, 4, 0.0)
				h.blob(Vector3(sx * .035, .378, -.925), Vector3(.016, .020, .010), DARK, 6, 3, 0.0)
		"goat":
			for sx: float in [-1.0, 1.0]:
				_horn(h, [Vector3(sx * .025, .97, -.47), Vector3(sx * .035, 1.06, -.44), Vector3(sx * .05, 1.10, -.36)], .017, Color(0.50, 0.42, 0.34))
			h.cyl(Vector3(0, .775, -.63), Vector3(0, .68, -.61), .022, .004, WHITE, 5)
			h.box(Vector3(0, .803, -.70), Vector3(.026, .016, .012), Color(0.35, 0.22, 0.20))
		"antelope":
			for sx: float in [-1.0, 1.0]:
				_horn(h, [Vector3(sx * .03, 1.42, -.65), Vector3(sx * .07, 1.55, -.60), Vector3(sx * .15, 1.68, -.53), Vector3(sx * .14, 1.82, -.50), Vector3(sx * .09, 1.94, -.54)], .019, horn)
				h.blob(Vector3(sx * .052, 1.385, -.69), Vector3(.018, .010, .022), WHITE, 6, 3, 0.0)
				b.box(Vector3(sx * .10, .88, .545), Vector3(.022, .20, .03), DARK, Vector3(0.25, 0, 0))


static func _horn(k: MeshKit, p: Array, r: float, col: Color) -> void:
	for i in p.size() - 1:
		var a := r * (1.0 - float(i) / (p.size() - 1) * 0.92)
		var b := r * (1.0 - float(i + 1) / (p.size() - 1) * 0.92)
		k.cyl(p[i], p[i + 1], a, b, col.lightened(0.05 * (i % 2)), 7)


# --- Vögel ----------------------------------------------------------------------

static func _bird(kind: String) -> Dictionary:
	var col := Color(0.97, 0.64, 0.64)
	var sp := {"type": "bird", "near": 110.0, "beat": 3.2, "glide": 0.0, "scale": 1.0}
	var bd: Array
	var nb: Vector3
	var nn := 3
	var nl := .10
	var nr: Array[float] = [.03, .024]
	var nc := col
	var up: Array
	var feed: Array
	var fly: Array
	var hr := .05            ## Kopfgröße
	var beak: Array = []     ## Punkte ab Kopfmitte
	var bc := DARK
	var lg: Array            ## x, z, Höhe, Oberteil, Radien
	var lc := Color(0.92, 0.46, 0.48)
	var wp: Vector3
	var span := 0.7
	var dep := 0.26
	var wc := col
	var tipc := DARK
	match kind:
		"flamingo":
			bd = [[.30, .90, .02, .03], [.20, .90, .08, .08], [.02, .90, .135, .135], [-.14, .92, .10, .11], [-.24, .94, .05, .06]]
			nb = Vector3(0, .95, -.21)
			nn = 6
			nl = .115
			up = [35, 80, 118, 122, 95, 55, -30]
			feed = [-40, -65, -82, -92, -98, -108, -165]
			fly = [6, 4, 2, 0, -1, -2, -8]
			hr = .052
			beak = [Vector3(0, -.005, -.04), Vector3(0, -.015, -.095), Vector3(0, -.06, -.135), Vector3(0, -.09, -.135)]
			bc = CREAM
			lg = [.045, .02, .80, .40, .030, .015, .012]
			wp = Vector3(.09, .97, -.08)
			span = .74
			dep = .25
			wc = Color(0.98, 0.52, 0.54)
		"ostrich":
			col = Color(0.15, 0.13, 0.14)
			nc = Color(0.88, 0.68, 0.58)
			lc = nc
			bd = [[.62, 1.42, .10, .12], [.45, 1.42, .30, .28], [.10, 1.38, .38, .36], [-.25, 1.42, .28, .28], [-.42, 1.50, .14, .16]]
			nb = Vector3(0, 1.52, -.38)
			nl = .36
			nr = [.075, .045]
			up = [58, 96, 84, -6]
			feed = [-70, -85, -88, -80]
			fly = [48, 84, 72, -4]
			hr = .085
			beak = [Vector3(0, -.01, -.06), Vector3(0, -.025, -.17)]
			bc = Color(0.80, 0.55, 0.38)
			lg = [.14, .05, 1.22, .58, .12, .05, .036]
			wp = Vector3(.26, 1.52, -.10)
			span = .62
			dep = .42
			wc = col
			tipc = WHITE
			sp.near = 140.0
		"vulture":
			col = Color(0.36, 0.26, 0.19)
			nc = Color(0.88, 0.72, 0.64)
			lc = Color(0.55, 0.47, 0.42)
			bd = [[.36, .44, .04, .04], [.20, .50, .14, .13], [.0, .56, .17, .17], [-.16, .64, .12, .13], [-.22, .68, .07, .08]]
			nb = Vector3(0, .67, -.18)
			nn = 2
			nl = .10
			nr = [.05, .04]
			up = [70, 35, -8]
			feed = [-55, -75, -80]
			fly = [4, 0, -12]
			hr = .062
			beak = [Vector3(0, .0, -.05), Vector3(0, .0, -.11), Vector3(0, -.04, -.125)]
			lg = [.075, .06, .40, .20, .065, .025, .018]
			wp = Vector3(.12, .64, -.10)
			span = 1.30
			dep = .46
			wc = Color(0.40, 0.29, 0.21)
			tipc = Color(0.14, 0.11, 0.10)
			sp.merge({"beat": 1.7, "glide": 0.92, "near": 160.0}, true)
		"egret":
			col = WHITE
			nc = WHITE
			lc = Color(0.86, 0.66, 0.24)
			bd = [[.20, .33, .015, .02], [.12, .35, .055, .05], [.0, .37, .075, .075], [-.09, .40, .05, .06], [-.13, .42, .028, .035]]
			nb = Vector3(0, .42, -.10)
			nl = .085
			nr = [.024, .018]
			up = [75, 110, 60, -4]
			feed = [-20, -60, -75, -70]
			fly = [100, 40, -30, -4]
			hr = .034
			beak = [Vector3(0, .0, -.025), Vector3(0, -.008, -.10)]
			bc = Color(0.96, 0.74, 0.20)
			lg = [.03, .02, .30, .15, .018, .009, .007]
			wp = Vector3(.05, .41, -.06)
			span = .46
			dep = .17
			wc = WHITE
			tipc = WHITE
			sp.merge({"beat": 3.6, "near": 90.0, "scale": 1.15}, true)
		"crane":
			col = Color(0.60, 0.63, 0.68)
			nc = Color(0.68, 0.71, 0.76)
			lc = Color(0.20, 0.20, 0.22)
			bd = [[.36, .74, .05, .05], [.22, .77, .13, .12], [.0, .80, .155, .15], [-.17, .85, .10, .11], [-.24, .89, .05, .06]]
			nb = Vector3(0, .89, -.20)
			nl = .175
			nr = [.040, .028]
			up = [60, 105, 80, -4]
			feed = [-48, -80, -88, -75]
			fly = [6, 2, 0, -4]
			hr = .055
			beak = [Vector3(0, -.005, -.04), Vector3(0, -.012, -.12)]
			lg = [.06, .03, .70, .34, .035, .016, .013]
			wp = Vector3(.11, .87, -.10)
			span = .98
			dep = .33
			wc = WHITE
			tipc = Color(0.36, 0.20, 0.14)
			sp.merge({"beat": 2.5, "glide": 0.25, "near": 130.0}, true)
		"guinea":
			col = Color(0.30, 0.31, 0.38)
			nc = Color(0.33, 0.60, 0.82)
			lc = Color(0.32, 0.30, 0.32)
			bd = [[.24, .20, .02, .03], [.16, .25, .10, .10], [.02, .28, .145, .14], [-.12, .32, .10, .11], [-.18, .36, .045, .05]]
			nb = Vector3(0, .37, -.15)
			nn = 2
			nl = .065
			nr = [.030, .022]
			up = [70, 95, -5]
			feed = [-45, -75, -75]
			fly = [25, 10, -5]
			hr = .036
			beak = [Vector3(0, -.004, -.03), Vector3(0, -.016, -.065)]
			bc = Color(0.86, 0.72, 0.55)
			lg = [.045, .02, .20, .10, .035, .013, .010]
			wp = Vector3(.10, .32, -.07)
			span = .38
			dep = .19
			wc = Color(0.36, 0.37, 0.45)
			tipc = Color(0.22, 0.22, 0.27)
			sp.merge({"beat": 7.0, "near": 80.0, "scale": 1.2}, true)
		_:
			col = Color(0.30, 0.74, 0.80)
			nc = col
			lc = Color(0.72, 0.56, 0.34)
			bd = [[.12, .115, .010, .012], [.07, .135, .036, .036], [.0, .155, .052, .052], [-.05, .185, .040, .042], [-.075, .20, .025, .028]]
			nb = Vector3(0, .195, -.055)
			nn = 1
			nl = .035
			nr = [.032, .030]
			up = [65, -4]
			feed = [-50, -60]
			fly = [5, -4]
			hr = .042
			beak = [Vector3(0, .0, -.03), Vector3(0, -.008, -.085)]
			lg = [.02, .01, .10, .05, .010, .006, .005]
			wp = Vector3(.035, .185, -.035)
			span = .30
			dep = .115
			wc = Color(0.16, 0.48, 0.86)
			tipc = Color(0.12, 0.20, 0.55)
			sp.merge({"beat": 5.5, "glide": 0.15, "near": 70.0, "scale": 1.35}, true)
	var parts: Array = []
	var mid := Vector3(0, lg[2], 0)
	var b := abs_part(parts, "Body", "", mid, Vector3.ZERO)
	var skin := fur(col, col.lightened(0.18))
	if kind == "guinea":
		skin = func(_p: Vector3, _u: float, i: int, s: int) -> Color: return WHITE.darkened(0.12) if (i * 5 + s * 3) % 7 == 0 else col
	elif kind == "roller":
		skin = func(p: Vector3, u: float, _i: int, _s: int) -> Color: return Color(0.72, 0.52, 0.80) if p.z < -.02 and u < 0.2 else (Color(0.66, 0.46, 0.30) if u > 0.5 else col)
	loft(b, bd, 10, 3 if kind == "guinea" else 2, skin)
	# Schwanz
	var tz: float = bd[0][0]
	var ty: float = bd[0][1]
	match kind:
		"ostrich":
			for i in 7:
				b.blob(Vector3((i - 3) * .06, ty + .05 + .06 * (i % 2), tz + .06), Vector3(.08, .11, .13), WHITE, 6, 4, 0.10, i + 1)
		_:
			var w: float = bd[2][2]
			for i in 5:
				var x := (i - 2) * w * 0.38
				plate(b, [Vector3(x * 0.5 - w * .16, ty + .01, tz - w * .5), Vector3(x * 0.5 + w * .16, ty + .01, tz - w * .5), Vector3(x + w * .20, ty - .01, tz + w * (1.5 - absf(i - 2) * .15)), Vector3(x - w * .20, ty - .01, tz + w * (1.5 - absf(i - 2) * .15))] as Array[Vector3], (tipc if kind != "flamingo" else col) if kind != "egret" else WHITE)
	# Hals aus Gliedern
	for i in nn:
		var a: float = up[i]
		var pr: float = up[i - 1] if i > 0 else 0.0
		var k := part(parts, "Neck%d" % i, "Body" if i == 0 else "Neck%d" % (i - 1), nb - mid if i == 0 else Vector3(0, 0, -nl), deg_to_rad(a - pr))
		var r0 := lerpf(nr[0], nr[1], float(i) / nn)
		var r1 := lerpf(nr[0], nr[1], float(i + 1) / nn)
		k.blob(Vector3.ZERO, Vector3.ONE * r0, nc, 8, 5, 0.0)
		loft(k, [[0.0, 0.0, r0, r0], [-nl, 0.0, r1, r1]], 8, 2, plain(nc))
	var hdp := part(parts, "Head", "Neck%d" % (nn - 1), Vector3(0, 0, -nl), deg_to_rad(float(up[nn]) - float(up[nn - 1])))
	var hc := nc
	if kind == "crane":
		hc = DARK
	hdp.blob(Vector3(0, hr * .15, -hr * .35), Vector3(hr * .82, hr * .85, hr * 1.12), hc, 9, 6, 0.0)
	var bt := beak.size() - 1
	for i in bt:
		var fat := .58 if kind == "flamingo" else (.52 if kind == "vulture" else .42)
		var r0 := hr * lerpf(fat, .10, float(i) / bt)
		hdp.cyl(beak[i], beak[i + 1], r0, hr * lerpf(fat, .10, float(i + 1) / bt), DARK if kind == "flamingo" and i == bt - 1 else bc, 7)
	eyes(hdp, Vector3(hr * .70, hr * .35, -hr * .72), hr * (.30 if kind != "ostrich" else .34), DARK if kind != "flamingo" else Color(0.96, 0.85, 0.35))
	match kind:
		"crane":
			for i in 13:
				var a := (i - 6) * 0.17
				hdp.cyl(Vector3(0, hr * .8, hr * .1), Vector3(sin(a) * .11, hr * .8 + cos(a) * .10, .05 + .03 * (i % 2)), .005, .009, Color(0.97, 0.80, 0.28), 4)
			for sx: float in [-1.0, 1.0]:
				hdp.blob(Vector3(sx * hr * .72, hr * .05, -hr * .15), Vector3(hr * .22, hr * .45, hr * .45), WHITE, 6, 4, 0.0)
			hdp.blob(Vector3(0, -hr * .75, -hr * .4), Vector3(hr * .25, hr * .4, hr * .25), Color(0.86, 0.16, 0.14), 6, 4, 0.0)
		"vulture":
			for i in 12:
				var a := TAU * i / 12.0
				b.blob(nb + Vector3(cos(a) * .070, sin(a) * .052 + .008, .010 + sin(a) * .035), Vector3(.034, .030, .034), CREAM.darkened(0.04 * (i % 2)), 6, 4, 0.08, i + 1)
		"egret":
			hdp.blob(Vector3(0, hr * .7, hr * .2), Vector3(hr * .5, hr * .5, hr * 1.1), Color(0.95, 0.72, 0.42), 7, 4, 0.05)
		"guinea":
			hdp.cyl(Vector3(0, hr * .7, -.005), Vector3(0, hr * 1.9, .012), hr * .32, hr * .12, Color(0.80, 0.55, 0.34), 6)
			for sx: float in [-1.0, 1.0]:
				hdp.blob(Vector3(sx * hr * .5, -hr * .75, -hr * .5), Vector3(hr * .16, hr * .36, hr * .16), Color(0.85, 0.20, 0.18), 5, 4, 0.0)
		"ostrich":
			for i in 9:
				hdp.box(Vector3((i % 3 - 1) * .03, hr * .95, -.05 + (i / 3) * .035), Vector3(.008, .05, .008), DARK, Vector3(0, 0, (i % 3 - 1) * -.5))
	# Beine: das sichtbare Gelenk ist die Ferse und knickt nach hinten
	for i in 2:
		var sx := i * 2.0 - 1.0
		var u: float = lg[3]
		var l := float(lg[2]) * 1.01 - u
		var a := part(parts, "Leg%d" % i, "Body", Vector3(sx * float(lg[0]), lg[2], lg[1]) - mid)
		_bone(a, [[0.02, lg[4], float(lg[4]) * 1.4], [-u * .45, lerpf(lg[4], lg[5], .6), lerpf(lg[4], lg[5], .6)], [-u, lg[5], lg[5]]], 7, 2, plain(lc), Color.TRANSPARENT)
		var s := part(parts, "Shin%d" % i, "Leg%d" % i, Vector3(0, -u, 0))
		s.blob(Vector3.ZERO, Vector3.ONE * float(lg[5]) * 1.25, lc.darkened(0.08), 7, 4, 0.0)
		s.cyl(Vector3.ZERO, Vector3(0, -l + .005, 0), float(lg[5]) * .9, lg[6], lc, 6)
		var tl := float(lg[6]) * 5.0 + float(lg[2]) * .035
		for t: float in ([-.45, 0.0, .45, PI] if kind != "ostrich" else [-.2, .35 * sx]):
			var d := Vector3(sin(t), 0, -cos(t)) * tl * (1.0 if t < 3.0 else .5)
			s.cyl(Vector3(0, -l + float(lg[6]) * .6, 0), Vector3(d.x, -l + float(lg[6]) * .35, d.z), float(lg[6]) * .85, float(lg[6]) * .45, lc.darkened(0.12), 5)
	# Flügel: angelegt als Decke am Körper, offen mit Handgelenk und Schwungfedern
	var fold := part(parts, "Fold", "Body", Vector3.ZERO)
	fold.xf.origin = -mid
	for sx: float in [-1.0, 1.0]:
		var w: float = bd[2][2]
		var hh: float = bd[2][3]
		var cy: float = bd[2][1]
		var paint := func(p: Vector3, u: float, _i: int, _s: int) -> Color:
			return (tipc if kind != "ostrich" else WHITE) if p.z > float(bd[1][0]) * .95 else (wc.lightened(0.08) if u > 0.3 else wc)
		loft(fold, [[float(bd[0][0]) + w * .25, ty + hh * .10, w * .06, hh * .10], [float(bd[1][0]), lerpf(cy, ty, .5) + hh * .12, w * .20, hh * .42], [float(bd[2][0]), cy + hh * .12, w * .26, hh * .72], [float(bd[3][0]) * .9, float(bd[3][1]) + hh * .05, w * .18, hh * .48]], 7, 2, paint, sx * w * .84)
	for i in 2:
		var sx := i * 2.0 - 1.0
		var a := part(parts, "Wing%d" % i, "Body", Vector3(wp.x * sx, wp.y, wp.z) - mid)
		parts[-1]["air"] = true
		var si := span * .45
		var front := -dep * .28
		# Armflügel: Deckfedern vorne, Armschwingen hinten
		plate(a, [Vector3(0, 0, front * .6), Vector3(sx * si, 0, front), Vector3(sx * si, 0, front + dep * .5), Vector3(0, 0, front + dep * .55)] as Array[Vector3], wc)
		a.cyl(Vector3(0, 0, front * .6), Vector3(sx * si, 0, front), dep * .075, dep * .05, wc.lightened(0.06), 6)
		for f in 5:
			var x0 := sx * si * f / 5.0
			var x1 := sx * si * (f + 1.08) / 5.0
			plate(a, [Vector3(x0, -.004 * (f % 2), front + dep * .42), Vector3(x1, -.004 * (f % 2), front + dep * .42), Vector3(x1, -.012, front + dep * (1.0 - .03 * f)), Vector3(x0, -.012, front + dep * (.96 - .03 * f))] as Array[Vector3], tipc if kind in ["flamingo", "vulture", "ostrich"] else wc.darkened(0.06 * (f % 2)))
		var t := part(parts, "Tip%d" % i, "Wing%d" % i, Vector3(sx * si, 0, 0))
		parts[-1]["air"] = true
		var so := span * .55
		plate(t, [Vector3(0, 0, front), Vector3(sx * so * .42, 0, front + dep * .06), Vector3(sx * so * .36, 0, front + dep * .42), Vector3(0, 0, front + dep * .55)] as Array[Vector3], wc)
		t.cyl(Vector3(0, 0, front), Vector3(sx * so * .42, 0, front + dep * .06), dep * .05, dep * .025, wc.lightened(0.06), 5)
		for f in 7:
			var an := lerpf(0.02, 1.45, f / 6.0)
			var d := Vector3(sx * cos(an), 0, sin(an))
			var root := Vector3(sx * so * lerpf(.40, .02, f / 6.0), -.003 * f, front + dep * lerpf(.10, .45, f / 6.0))
			var ln := lerpf(so * .62, dep * .56, sqrt(f / 6.0))
			var side := Vector3(-d.z, 0, d.x) * dep * .085
			plate(t, [root - side, root + side, root + d * ln + side * .55, root + d * ln - side * .55] as Array[Vector3], tipc)
	sp.merge({"parts": parts, "leg": float(lg[2]), "feet": [lg, lg], "mid": mid.y, "neck": nn, "up": up, "feed": feed, "fly": fly, "bend": 1.0, "drop": float(lg[2]) * .6})
	return sp


# --- Krokodil und Erdmännchen ---------------------------------------------------

static func _croc() -> Dictionary:
	var parts: Array = []
	var col := Color(0.38, 0.42, 0.25)
	var belly := Color(0.80, 0.75, 0.54)
	var mid := Vector3(0, .26, 0)
	var b := abs_part(parts, "Body", "", mid, Vector3.ZERO)
	var skin := func(_p: Vector3, u: float, i: int, _s: int) -> Color:
		return belly if u < -0.45 else (col.darkened(0.16) if i % 2 == 0 else col)
	loft(b, [[.90, .25, .19, .15], [.55, .26, .31, .19], [.0, .27, .37, .21], [-.50, .27, .30, .19], [-.85, .28, .22, .16]], 10, 4, skin)
	for i in 9:
		for x: float in [-.17, -.06, .06, .17]:
			b.frustum(Vector3(x, .455 - absf(x) * .22 - absf(i - 4.5) * .008, -.70 + i * .18), Vector2(.06, .10), Vector2(.012, .02), .055, col.darkened(0.25), Vector2(0, .03))
	var h := abs_part(parts, "Head", "Body", Vector3(0, .28, -.82), mid)
	loft(h, [[-.78, .31, .21, .13], [-1.0, .33, .215, .125], [-1.18, .31, .15, .075], [-1.50, .29, .105, .05], [-1.72, .30, .115, .055], [-1.80, .30, .07, .035]], 9, 2, fur(col, col.lightened(0.1)))
	for sx: float in [-1.0, 1.0]:
		h.blob(Vector3(sx * .115, .445, -1.03), Vector3(.055, .05, .07), col.lightened(0.05), 7, 4, 0.0)
		h.blob(Vector3(sx * .045, .352, -1.75), Vector3(.028, .022, .028), col.darkened(0.2), 6, 3, 0.0)
		for i in 7:
			h.cyl(Vector3(sx * (.125 - .004 * i), .262, -1.20 - i * .080), Vector3(sx * (.128 - .004 * i), .215, -1.20 - i * .080), .013, .002, WHITE, 5)
	eyes(h, Vector3(.145, .465, -1.055), .034, Color(0.93, 0.78, 0.22))
	var j := abs_part(parts, "Jaw", "Head", Vector3(0, .24, -.95), Vector3(0, .28, -.82))
	loft(j, [[-.85, .215, .19, .07], [-1.15, .205, .14, .05], [-1.50, .205, .10, .035], [-1.74, .21, .09, .03]], 8, 2, func(_p: Vector3, u: float, _i: int, _s: int) -> Color: return Color(0.92, 0.66, 0.58) if u > 0.4 else belly)
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			j.cyl(Vector3(sx * (.108 - .004 * i), .225, -1.26 - i * .080), Vector3(sx * (.110 - .004 * i), .27, -1.26 - i * .080), .012, .002, WHITE, 5)
	var r: Array[float] = [.17, .125, .08, .02]
	for i in 3:
		var t := part(parts, "Tail%d" % i, "Body" if i == 0 else "Tail%d" % (i - 1), Vector3(0, .24, .85) - mid if i == 0 else Vector3(0, -.035, .50))
		loft(t, [[.52, -.035, r[i + 1], r[i + 1] * 1.1], [.0, .0, r[i], r[i] * .95]], 8, 4, skin)
		for k in 4:
			t.frustum(Vector3(0, r[i] * .82 - k * .012, .06 + k * .125), Vector2(.03, .10), Vector2(.008, .02), .085, col.darkened(0.25), Vector2(0, .03))
	for i in 4:
		var sx := i % 2 * 2.0 - 1.0
		var l := part(parts, "Leg%d" % i, "Body", Vector3(sx * .27, -.02, -.52 if i < 2 else .55))
		l.cyl(Vector3.ZERO, Vector3(sx * .22, -.02, .06), .085, .06, col, 7)
		l.cyl(Vector3(sx * .22, -.02, .06), Vector3(sx * .25, -.20, -.02), .06, .045, col.darkened(0.08), 7)
		for x: float in [-.05, 0.0, .05]:
			l.cyl(Vector3(sx * .25, -.21, -.02), Vector3(sx * .27 + x, -.225, -.15), .028, .012, col.darkened(0.12), 5)
	return {"type": "croc", "parts": parts, "scale": 1.0, "near": 110.0, "leg": .3, "mid": mid.y}


static func _meerkat() -> Dictionary:
	var parts: Array = []
	var col := Color(0.80, 0.63, 0.44)
	var mid := Vector3(0, .10, 0)
	var b := abs_part(parts, "Body", "", mid, Vector3.ZERO)
	# Aufrecht sitzend, runder Bauch
	loft(b, [[.02, .03, .055, .055], [.02, .08, .088, .088], [.0, .16, .083, .080], [-.005, .25, .062, .055], [-.01, .315, .040, .038]], 10, 2,
		func(p: Vector3, _u: float, i: int, s: int) -> Color:
			if p.z < -.028 and absf(p.x) < .062:
				return CREAM
			return col.darkened(0.16) if p.z > .03 and i % 2 == 0 else col)
	var h := part(parts, "Head", "Body", Vector3(0, .335, -.01) - mid)
	h.jitter = 0.01
	h.blob(Vector3(0, .032, -.008), Vector3(.060, .055, .062), col.lightened(0.06), 10, 6, 0.0)
	h.cyl(Vector3(0, .018, -.050), Vector3(0, .008, -.098), .030, .013, CREAM, 8)
	h.blob(Vector3(0, .012, -.101), Vector3(.013, .010, .010), DARK, 6, 4, 0.0)
	for sx: float in [-1.0, 1.0]:
		# Die dunklen Augenringe machen das Erdmännchen aus
		h.blob(Vector3(sx * .031, .040, -.048), Vector3(.021, .019, .015), Color(0.26, 0.17, 0.13), 8, 4, 0.0)
		h.blob(Vector3(sx * .058, .038, .008), Vector3(.010, .017, .015), Color(0.24, 0.16, 0.13), 6, 4, 0.0)
	eyes(h, Vector3(.033, .042, -.058), .0125)
	for i in 2:
		var sx := i * 2.0 - 1.0
		var a := part(parts, "Arm%d" % i, "Body", Vector3(sx * .056, .265, -.012) - mid)
		a.tube([Vector3.ZERO, Vector3(sx * .010, -.060, -.022), Vector3(-sx * .022, -.085, -.066)] as Array[Vector3], .0135, col.darkened(0.05), 6)
		a.blob(Vector3(-sx * .024, -.088, -.070), Vector3(.013, .010, .015), Color(0.35, 0.24, 0.18), 6, 4, 0.0)
		b.blob(Vector3(sx * .062, .045, -.012), Vector3(.036, .046, .058), col, 7, 4, 0.0)
		b.blob(Vector3(sx * .060, .012, -.062), Vector3(.020, .013, .052), col.darkened(0.10), 7, 4, 0.0)
	var t := part(parts, "Tail", "Body", Vector3(0, .035, .07) - mid)
	loft(t, [[.0, .0, .020, .020], [.14, -.018, .014, .014], [.27, -.020, .009, .009]], 6, 3, func(p: Vector3, _u: float, _i: int, _s: int) -> Color: return DARK if p.z > .20 else col.darkened(0.08))
	return {"type": "meerkat", "parts": parts, "scale": 1.3, "near": 60.0, "leg": .1, "mid": mid.y}
