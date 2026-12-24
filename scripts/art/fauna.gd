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
	# Fernmodell: alles in einem Netz, ohne Lider und Feinheiten
	var far := MeshKit.new()
	var glob := {"": Transform3D.IDENTITY}
	for p: Dictionary in sp.parts:
		var t: Transform3D = glob[p.p] * Transform3D(Basis(Vector3.RIGHT, p.rot), p.at)
		glob[p.n] = t
		var k: MeshKit = p.k
		if not p.get("air", false) and not p.get("close", false):
			for i in k.v.size():
				far.v.append(t * k.v[i])
				far.n.append(t.basis * k.n[i])
				far.c.append(k.c[i])
		p["mesh"] = k.commit()
		if p.has("f"):
			var f: MeshKit = p.f
			f.v = k.v + f.v
			f.n = k.n + f.n
			f.c = k.c + f.c
			p["fine"] = f.commit()
			p.erase("f")
		p.erase("k")
	sp["far"] = far.commit()
	return sp


# --- Fein geformte Körper, Köpfe und Gesichter -----------------------------------

## Seite des Querschnitts -> Zone: 0 oben, 1 Kante oben, 2 Flanke oben, 3 Flanke unten, 4 Kante unten, 5 unten
const ZONE: Array[int] = [2, 1, 0, 1, 2, 3, 4, 5, 4, 3]


## Querschnitte [z, y, hoch, tief, Breite oben, Mitte, unten, (Neigung)] oder kurz [z, y, Breite, Höhe]
## zu Ringen mit zehn Ecken. bumps: [Mitte, Radius, Höhe] schiebt Muskeln heraus oder Mulden hinein.
static func rings(r: Array, sub: int, bumps: Array = []) -> Array:
	var full: Array = []
	for q: Array in r:
		if q.size() == 4:
			full.append([q[0], q[1], q[3], q[3], float(q[2]) * .81, q[2], float(q[2]) * .81, 0.0])
		else:
			full.append(q if q.size() == 8 else q + [0.0])
	var rows: Array = []
	for i in full.size() - 1:
		var q0: Array = full[maxi(i - 1, 0)]
		var q1: Array = full[i]
		var q2: Array = full[i + 1]
		var q3: Array = full[mini(i + 2, full.size() - 1)]
		for s in sub + (1 if i == full.size() - 2 else 0):
			var o: Array[float] = []
			for c in 8:
				o.append(_cr(q0[c], q1[c], q2[c], q3[c], float(s) / sub))
			rows.append(o)
	var out: Array = []
	for i in rows.size():
		var a: Array = rows[maxi(i - 1, 0)]
		var b: Array = rows[mini(i + 1, rows.size() - 1)]
		var w: Array = rows[i]
		var up := Vector3.RIGHT.cross(Vector3(0, float(b[1]) - float(a[1]), float(b[0]) - float(a[0])).normalized())
		if up.y < 0.0:
			up = -up
		up = up.rotated(Vector3.RIGHT, w[7])
		var c := Vector3(0, w[1], w[0])
		var hu := maxf(w[2], .002)
		var hd := maxf(w[3], .002)
		var wt := maxf(w[4], .001)
		var wm := maxf(w[5], .002)
		var wb := maxf(w[6], .001)
		var pts: Array[Vector3] = []
		for q: Vector2 in [Vector2(wm, 0), Vector2(wt, hu * .62), Vector2(wt * .38, hu), Vector2(-wt * .38, hu), Vector2(-wt, hu * .62),
				Vector2(-wm, 0), Vector2(-wb, -hd * .62), Vector2(-wb * .38, -hd), Vector2(wb * .38, -hd), Vector2(wb, -hd * .62)]:
			var p := c + Vector3(q.x, 0, 0) + up * q.y
			for g: Array in bumps:
				var m: Vector3 = g[0]
				m.x = absf(m.x) * signf(p.x)
				var d := p.distance_squared_to(m) / (float(g[1]) * float(g[1]))
				if d < 4.0:
					p += (p - c).normalized() * float(g[2]) * exp(-d)
			pts.append(p)
		out.append([pts, c])
	return out


## Haut über die Ringe a bis b. paint(p, zone, ring) -> Color. over: Fellflecken als erhabene Platten.
static func skin(k: MeshKit, g: Array, a: int, b: int, paint: Callable, over := Color.TRANSPARENT) -> void:
	for i in range(a, b):
		var p: Array[Vector3] = g[i][0]
		var q: Array[Vector3] = g[i + 1][0]
		var m: Vector3 = ((g[i][1] as Vector3) + (g[i + 1][1] as Vector3)) * .5
		for s in 10:
			var n := (s + 1) % 10
			var c := (p[s] + p[n] + q[n] + q[s]) * .25
			k.quad(p[s], p[n], q[n], q[s], paint.call(c, ZONE[s], i), m)
			if over.a > 0.0 and ZONE[s] < 5:
				var h := (i * 37 + s * 91) % 17 / 17.0
				var out := (q[s] - p[s]).cross(p[n] - p[s]).normalized()
				if out.dot(c - m) < 0.0:
					out = -out
				var e: Array[Vector3] = []
				for j in 4:
					var o: Vector3 = [p[s], p[n], q[n], q[s]][j]
					e.append(o.lerp(c, .20 * (.6 + .8 * fposmod(h * (j + 1) * 3.7, 1.0))) + out * .008)
				k.quad_n(e[0], e[1], e[2], e[3], over.lightened(h * .10), out)
	for e: int in [a, b]:
		var o := a + 1 if e == a else b - 1
		var p: Array[Vector3] = g[e][0]
		var c: Vector3 = g[e][1]
		var tip := c + (c - (g[o][1] as Vector3)).normalized() * minf(p[0].distance_to(c), p[2].distance_to(p[7]) * .5) * .40
		for s in 10:
			k.tri(tip, p[s], p[(s + 1) % 10], paint.call(tip, ZONE[s], mini(e, b - 1)), g[o][1])


static func form(k: MeshKit, r: Array, sub: int, paint: Callable, bumps: Array = [], over := Color.TRANSPARENT) -> void:
	var g := rings(r, sub, bumps)
	skin(k, g, 0, g.size() - 1, paint, over)


## Fell nach Zonen: Rücken dunkler, Bauch hell
static func coat(col: Color, belly: Color, back := 0.10) -> Callable:
	return func(_p: Vector3, z: int, _i: int) -> Color:
		return [col.darkened(back), col.darkened(back * .5), col, col.lerp(belly, .28), belly.lerp(col, .12), belly][z]


## Zusatzform eines Teils, die nur aus der Nähe gezeichnet wird
static func fine(parts: Array, n: String) -> MeshKit:
	for p: Dictionary in parts:
		if p.n == n:
			if not p.has("f"):
				var k := MeshKit.new()
				k.jitter = .015
				k.xf = (p.k as MeshKit).xf
				p["f"] = k
			return p.f
	return null


## Außenhaut in Richtung d über dem inneren Punkt p: [Ort, Normale]
static func hit(k: MeshKit, p: Vector3, d: Vector3) -> Array:
	var o := k.xf * p
	var w := (k.xf.basis * d).normalized()
	var best := -1.0
	var n := w
	for i in range(0, k.v.size(), 3):
		var q: Variant = Geometry3D.ray_intersects_triangle(o, w, k.v[i], k.v[i + 1], k.v[i + 2])
		if q != null:
			var t := ((q as Vector3) - o).dot(w)
			if t > best:
				best = t
				n = k.n[i]
	var inv := k.xf.basis.inverse()
	return [p + d.normalized() * maxf(best, 0.0), (inv * n).normalized()]


static func _mx(v: Vector3, sx: float) -> Vector3:
	return Vector3(v.x * sx, v.y, v.z)


## Aufgemalter Fleck, der sich der Haut anschmiegt (gespiegelt, wenn p.x > 0). rot dreht in der Fläche.
static func patch(k: MeshKit, on: MeshKit, p: Vector3, d: Vector3, rx: float, ry: float, rot: float, col: Color, sides := 7, lift := .002, sink := 0.0) -> void:
	for sx: float in ([1.0, -1.0] if p.x > 0.0 else [1.0]):
		var dd := _mx(d, sx).normalized()
		var pp := _mx(p, sx)
		var h := hit(on, pp, dd)
		var up := (Vector3.UP - dd * dd.y).normalized() if absf(dd.y) < .9 else Vector3.FORWARD
		var side := up.cross(dd) * sx
		var rim: Array[Vector3] = []
		for i in sides:
			var a := TAU * i / sides
			var x := cos(a) * rx
			var y := sin(a) * ry
			var q := pp + side * (x * cos(rot) - y * sin(rot)) + up * (x * sin(rot) + y * cos(rot))
			var r := hit(on, q, dd)
			var at: Vector3 = r[0]
			if at.is_equal_approx(q):
				at = q + dd * ((h[0] as Vector3) - pp).dot(dd)
			rim.append(at + dd * lift)
		var c := (h[0] as Vector3) + dd * (lift - sink)
		for i in sides:
			k.tri_n(c, rim[i], rim[(i + 1) % sides], col, dd)


## Beliebiger Umriss auf der Haut, von vorn (d) auf den Kopf gelegt
static func shape(k: MeshKit, on: MeshKit, p: Vector3, d: Vector3, rim: Array, lift: float, col: Color) -> void:
	var o := MeshKit.new()
	o.v = on.v.duplicate()
	o.n = on.n.duplicate()
	o.xf = on.xf
	d = d.normalized()
	var up := (Vector3.UP - d * d.y).normalized()
	var c: Vector3 = hit(o, p, d)[0] + d * lift
	var q: Array[Vector3] = []
	for r: Vector2 in rim:
		q.append((hit(o, p + Vector3(r.x, 0, 0) + up * r.y, d)[0] as Vector3) + d * lift * .4)
	for i in q.size():
		k.tri_n(c, q[i], q[(i + 1) % q.size()], col, d)


## Strich auf der Haut (Maulspalte, Tränenlinie, Falten): Punkte innen, d nach außen
static func stroke(k: MeshKit, on: MeshKit, pts: Array, d: Vector3, w: float, col: Color, taper := true) -> void:
	for sx: float in ([1.0, -1.0] if d.x > 0.0 else [1.0]):
		var c: Array[Vector3] = []
		var n: Array[Vector3] = []
		for p: Vector3 in pts:
			var h := hit(on, _mx(p, sx), _mx(d, sx))
			c.append(h[0])
			n.append(_mx(d, sx).normalized().lerp(h[1], .5).normalized())
		var l: Array[Vector3] = []
		var r: Array[Vector3] = []
		for i in c.size():
			var t := (c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]).normalized()
			var ww := w * (.5 if not taper or (i > 0 and i < c.size() - 1) else .18)
			var s := t.cross(n[i]).normalized() * ww
			l.append(c[i] + s + n[i] * (.002 + w * .38))
			r.append(c[i] - s + n[i] * (.002 + w * .38))
		for i in c.size() - 1:
			k.quad_n(l[i], l[i + 1], r[i + 1], r[i], col, n[i])


## Auge auf der Haut: dunkler Rand (auch fern sichtbar), Regenbogenhaut, Pupille, Glanz, Unterlid und bewegliches Oberlid.
## e: p innerer Punkt, d Blickrichtung, r Größe, iris, pup [Breite, Höhe] im Verhältnis, lid Farbe, rim Randfarbe, lash Wimpern, tilt
static func eye(k: MeshKit, fk: MeshKit, lk: MeshKit, lid_rot: float, e: Dictionary) -> float:
	var r: float = e.r
	var top := 0.0
	var on := MeshKit.new()
	on.v = k.v.duplicate()
	on.n = k.n
	on.xf = k.xf
	var rim: Color = e.get("rim", DARK)
	var iris: Color = e.get("iris", Color(.23, .13, .08))
	var white: Color = e.get("white", iris.darkened(.55))
	var pup: Array = e.get("pup", [.62, .42])
	var lid: Color = e.lid
	var long: float = e.get("long", 1.15)
	var cv: float = e.get("curve", .07)     # Wölbung des Kopfes unter dem Auge
	for sx: float in [1.0, -1.0]:
		var d := _mx(e.d, sx).normalized()
		var h := hit(on, _mx(e.p, sx), d)
		var up := Vector3.UP.rotated(Vector3.RIGHT, lid_rot)
		up = (up - d * up.dot(d)).normalized()
		var u := up.cross(d).normalized()
		if u.dot(Vector3(-sx * .6, 0, -1)) < 0.0:
			u = -u                      # zeigt zur Nase
		u = u.rotated(d, float(e.get("tilt", 0.0)) * (1.0 if u.cross(up).dot(d) > 0.0 else -1.0))
		up = (up - u * up.dot(u)).normalized()
		var c := (h[0] as Vector3) - d * r * float(e.get("deep", .14))
		var at := func(f: float, a: float, out: float) -> Vector3:
			return c + u * cos(a) * r * long * f + up * sin(a) * r * f + d * r * (out - cv * f * f)
		var hub: Vector3 = at.call(0.0, 0.0, .50)
		# Dunkler Lidrand, zur Nase hin spitz
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			var fa := 1.34 + (.34 if i == 0 else 0.0)
			var fb := 1.34 + (.34 if i == 9 else 0.0)
			var p: Vector3 = at.call(fa, a, -.10)
			var q: Vector3 = at.call(fb, b, -.10)
			k.quad(at.call(.80, a, .34), at.call(.80, b, .34), q, p, rim, c - d * r)
			k.tri_n(hub - d * r * .10, at.call(.80, a, .34), at.call(.80, b, .34), rim, d)
		# Augapfel
		var fi: float = e.get("fi", .80)
		for i in 10:
			var a := TAU * i / 10.0
			var b := TAU * (i + 1) / 10.0
			fk.quad_n(at.call(1.0, a, .18), at.call(1.0, b, .18), at.call(fi, b, .42), at.call(fi, a, .42), white, d)
			var pa := hub + u * cos(a) * r * float(pup[0]) + up * sin(a) * r * float(pup[1])
			var pb := hub + u * cos(b) * r * float(pup[0]) + up * sin(b) * r * float(pup[1])
			fk.quad_n(at.call(fi, a, .42), at.call(fi, b, .42), pb, pa, iris if i > 4 else iris.darkened(.22), d)
			fk.tri_n(hub + d * r * .04, pa, pb, Color(.03, .02, .02), d)
		# Glanzpunkte
		for g: Array in [[.36, .40, .23], [-.34, -.34, .12]]:
			var m := hub + u * r * float(g[0]) + up * r * float(g[1]) + d * r * .055
			var s := r * float(g[2])
			fk.quad_n(m + u * s, m + up * s, m - u * s, m - up * s, Color.WHITE, d)
		# Unterlid
		for i in 5:
			var a := PI + PI * i / 5.0
			var b := PI + PI * (i + 1) / 5.0
			fk.quad_n(at.call(.99, a, .28), at.call(.99, b, .28), at.call(1.42, b, .02), at.call(1.42, a, .02), lid.lightened(.10), (d - up * .5).normalized())
		# Oberlid: Vorhang am oberen Rand, wird zum Schließen in der Höhe gestreckt
		top = (h[0] as Vector3).dot(Vector3.UP.rotated(Vector3.RIGHT, lid_rot)) + r * 1.12
		var grid: Array = []
		for j in 4:
			var y := 1.14 - 2.20 * j / 3.0
			var half := sqrt(maxf(1.0 - pow(clampf((y - .02) / 1.24, -1, 1), 2.0), .10))
			var row: Array[Vector3] = []
			for i in 6:
				var x := (i / 2.5 - 1.0) * half * 1.12
				row.append(c + u * x * r * long + up * y * r + d * r * (.20 + .55 * sqrt(maxf(1.0 - x * x * .72 - y * y * .50, 0.0)) - cv * (x * x + y * y)))
			grid.append(row)
		for j in 3:
			for i in 5:
				lk.quad(grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i], lid if j < 2 else lid.darkened(.12), c - d * r)
		if e.get("lash", false):
			for i in 5:
				var a: Vector3 = grid[3][i]
				var b: Vector3 = grid[3][i + 1]
				var oa := d * r * .24 + u * r * .12 * (i - 2.5) - up * r * .12
				var ob := d * r * .24 + u * r * .12 * (i - 1.5) - up * r * .12
				for s: float in [1.0, -1.0]:
					lk.quad_n(a + up * .001 * s, b + up * .001 * s, b + ob * .8, a + oa, DARK, up * s)
	return top


## Ohr als Tüte: außen Fell, innen hell mit dunkler Höhlung. o zeigt aus der Öffnung.
static func ear(k: MeshKit, fk: MeshKit, a: Vector3, b: Vector3, w: float, o: Vector3, col: Color, inner: Color, tip: Color, fat := 0.42, round_tip := 0.0) -> void:
	var d := (b - a).normalized()
	var fw := (o - d * o.dot(d)).normalized()
	var side := d.cross(fw) * w * .5
	var l := a.distance_to(b)
	var cup := w * .42
	var m1 := a + d * l * fat * .55 - fw * cup * .9
	var m2 := a + d * l * (fat + .32) - fw * cup * .7
	var top := b - fw * cup * .1
	var root := a - fw * cup * .3
	for s: float in [1.0, -1.0]:
		var r1 := a + d * l * fat * .5 + side * s * .80
		var r2 := a + d * l * (fat + .12) + side * s
		var r3 := a + d * l * (.84 + round_tip * .1) + side * s * (.45 + round_tip * .4)
		for v: float in [1.0, -1.0]:
			var c0 := inner if v > 0.0 else col
			var c1 := inner.lerp(tip, .5) if v > 0.0 else tip
			var g := -fw * .004 * (1.0 if v < 0.0 else 0.0)
			k.tri_n(root + g, r1, m1 + g, c0.darkened(.15), fw * v)
			k.quad_n(m1 + g, r1, r2, m2 + g, c0, (fw - side.normalized() * s * .5) * v)
			k.tri_n(m2 + g, r2, r3, c0, fw * v)
			k.tri_n(m2 + g, r3, top, c1, fw * v)
		if fk != null:
			# Dunkle Höhlung und helle Randhaare
			var q := m1 + fw * cup * .30
			fk.quad_n(root + fw * cup * .30, a + d * l * fat * .55 + side * s * .42, a + d * l * (fat + .16) + side * s * .40 - fw * cup * .25, m2 + fw * cup * .22, inner.darkened(.45), fw)
			fk.tri_n(q, root + fw * cup * .35, m2 + fw * cup * .25, inner.darkened(.55), fw)


## Geschwungenes Horn oder Stoßzahn ohne Knicke
static func curve_horn(k: MeshKit, p: Array, r0: float, r1: float, seg: int, col: Color, tip: Color, ringed := 0.0, sides := 6, flat := 1.0) -> void:
	var c: Array[Vector3] = []
	for i in seg + 1:
		var t := float(i) / seg * (p.size() - 1)
		var j := mini(int(t), p.size() - 2)
		var q: Array[Vector3] = [p[maxi(j - 1, 0)], p[j], p[j + 1], p[mini(j + 2, p.size() - 1)]]
		c.append(q[1].cubic_interpolate(q[2], q[0], q[3], t - j))
	var u := (c[1] - c[0]).normalized().cross(Vector3.FORWARD).normalized()
	var old: Array[Vector3] = []
	var first: Array[Vector3] = []
	for i in seg + 1:
		var t := (c[mini(i + 1, seg)] - c[maxi(i - 1, 0)]).normalized()
		u = (u - t * u.dot(t)).normalized()
		var w := t.cross(u)
		var f := float(i) / seg
		var r := lerpf(r0, r1, pow(f, 1.25)) * (1.0 + (ringed if i % 2 == 1 and f < .75 else 0.0))
		var row: Array[Vector3] = []
		for s in sides:
			var a := TAU * s / sides
			row.append(c[i] + (u * cos(a) + w * sin(a) * flat) * r)
		if i == 0:
			first = row
		else:
			var m := (c[i] + c[i - 1]) * .5
			var cc := col.lerp(tip, smoothstep(.45, 1.0, f)).darkened(.12 if ringed > 0.0 and i % 2 == 0 and f < .75 else 0.0)
			for s in sides:
				var n := (s + 1) % sides
				k.quad(old[s], old[n], row[n], row[s], cc, m)
		old = row
	for s in sides:
		k.tri(c[0] - (c[1] - c[0]).normalized() * r0 * .5, first[s], first[(s + 1) % sides], col, c[1])
		k.tri(c[seg] + (c[seg] - c[seg - 1]).normalized() * r1, old[s], old[(s + 1) % sides], tip, c[seg - 1])


## Aufrechter Haarkamm von a nach b auf der Haut von on. o: Richtung der Haare. h(t) Höhe, col(i) Farbe
static func crest(k: MeshKit, on: MeshKit, a: Vector3, b: Vector3, o: Vector3, n: int, w: float, h: Callable, col: Callable, sweep := Vector3.ZERO) -> void:
	var low: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		var q := hit(on, a.lerp(b, t), o)
		low.append((q[0] as Vector3) - o * w * .5)
		top.append((q[0] as Vector3) + (o + sweep) * float(h.call(t)))
	var s := Vector3(w * .5, 0, 0)
	for i in n:
		var c: Color = col.call(i)
		var m := (low[i] + low[i + 1]) * .5
		for x: float in [1.0, -1.0]:
			k.quad_n(low[i] + s * x, low[i + 1] + s * x, top[i + 1] + s * x * .30, top[i] + s * x * .30, c, Vector3(x, 0, 0))
		k.quad(top[i] - s * .3, top[i] + s * .3, top[i + 1] + s * .3, top[i + 1] - s * .3, c.lightened(.06), m)
	for e: int in [0, n]:
		k.tri(low[e] + s, low[e] - s, top[e], col.call(mini(e, n - 1)), low[n / 2])


## Büschel aus spitzen Strähnen (Quaste, Bart, Mähne): Wurzel, Richtung, Länge, Breite. Dachförmig, von außen geschlossen.
static func lock(k: MeshKit, a: Vector3, d: Vector3, out: Vector3, l: float, w: float, col: Color, fat := .26) -> void:
	var s := d.cross(out).normalized() * w * .5
	out = s.cross(d).normalized() * (1.0 if s.cross(d).dot(out) > 0.0 else -1.0)
	var m := a + d * l * .45
	var r := out * w * fat
	var tip := a + d * l - out * w * .20
	for x: float in [1.0, -1.0]:
		var c := col if x > 0.0 else col.darkened(.09)
		k.quad_n(a + r * .6, a + s * x * .85, m + s * x, m + r, c, out + s * x)
		k.tri_n(m + r, m + s * x, tip, c.lightened(.05), out + s * x)


# --- Vierbeiner -----------------------------------------------------------------

const BLACK := Color(0.13, 0.12, 0.13)
const PIT := Color(0.05, 0.035, 0.035)
const MOUTH := Color(0.36, 0.17, 0.16)


## Kopfmaße im Kopfsystem: Ursprung am Genick, Schnauze nach -Z, um pitch geneigt. x-Werte positiv, gespiegelt.
static func _head_spec(kind: String, col: Color) -> Dictionary:
	match kind:
		"zebra":
			return {"pitch": -.45,
				"r": [[.06, .035, .07, .09, .05, .066, .05], [-.03, .035, .105, .15, .070, .088, .060], [-.14, .02, .100, .155, .070, .094, .060], [-.27, -.005, .078, .100, .046, .070, .042],
					[-.41, -.02, .062, .054, .036, .053, .038], [-.51, -.025, .062, .046, .040, .062, .048], [-.565, -.035, .046, .038, .030, .050, .036]],
				"jaw": [[-.18, -.085, .035, .072, .036, .058, .038], [-.30, -.078, .034, .054, .036, .052, .034], [-.43, -.075, .026, .040, .034, .047, .036], [-.53, -.073, .022, .034, .030, .042, .032], [-.56, -.073, .014, .020, .018, .026, .02]],
				"eye": {"p": Vector3(0, .055, -.150), "d": Vector3(1, .10, -.30), "r": .031, "iris": Color(.25, .14, .08), "lid": Color(.20, .18, .18), "lash": true}, "lid": .34,
				"nose": [Vector3(.012, -.012, -.525), Vector3(.75, .15, -.60), .021, .012, .9], "mouth": [Vector3(0, -.052, -.40), Vector3(0, -.057, -.47), Vector3(0, -.057, -.535)],
				"bumps": [[Vector3(.085, .080, -.15), .045, .012], [Vector3(.09, -.045, -.10), .075, .010], [Vector3(.07, .01, -.30), .06, -.007]]}
		"giraffe":
			return {"pitch": -.46,
				"r": [[.08, .03, .07, .08, .05, .07, .05], [-.02, .045, .11, .115, .080, .110, .07], [-.14, .035, .105, .11, .080, .112, .06], [-.28, .005, .075, .080, .048, .075, .045],
					[-.42, -.015, .055, .050, .036, .056, .038], [-.53, -.022, .055, .042, .042, .066, .050], [-.60, -.035, .040, .034, .030, .048, .036]],
				"jaw": [[-.17, -.060, .030, .045, .034, .046, .030], [-.30, -.060, .030, .040, .036, .050, .034], [-.44, -.058, .024, .034, .032, .046, .036], [-.55, -.060, .020, .034, .032, .048, .038], [-.595, -.062, .014, .022, .020, .030, .024]],
				"eye": {"p": Vector3(0, .060, -.150), "d": Vector3(1, .10, -.32), "r": .035, "iris": Color(.27, .16, .09), "lid": Color(.78, .62, .42), "rim": Color(.22, .15, .12), "lash": true}, "lid": .40,
				"nose": [Vector3(.012, .004, -.545), Vector3(.70, .55, -.50), .019, .0085, .75], "mouth": [Vector3(0, -.046, -.38), Vector3(0, -.054, -.46), Vector3(0, -.058, -.565)],
				"bumps": [[Vector3(.105, .085, -.15), .05, .018], [Vector3(.0, .15, -.19), .06, .030], [Vector3(.09, -.03, -.08), .07, .008]]}
		"elephant", "calf":
			var big := kind == "elephant"
			return {"pitch": 0.0,
				"r": [[.10, .05, .36, .42, .26, .35, .30], [-.13, .15, .50, .62, .34, .48, .40], [-.40, .10, .50, .62, .30, .45, .41], [-.65, -.10, .42, .50, .24, .37, .33], [-.84, -.32, .28, .32, .20, .27, .24]],
				"jaw": [[-.32, -.44, .10, .14, .16, .22, .15], [-.55, -.50, .08, .12, .13, .18, .11], [-.74, -.54, .06, .08, .08, .11, .07], [-.88, -.55, .03, .04, .03, .05, .03]],
				"eye": {"p": Vector3(0, -.06, -.60), "d": Vector3(1, .05, -.42), "r": .050 if big else .080, "iris": Color(.45, .27, .12), "pup": [.40, .40], "lid": col.darkened(.10), "rim": Color(.24, .21, .21), "lash": true}, "lid": .42 if big else .26,
				"bumps": [[Vector3(.36, .10, -.52), .13, .055], [Vector3(.42, .28, -.30), .17, -.075], [Vector3(.40, -.14, -.42), .16, .040], [Vector3(.0, .10, -.80), .16, .05]]}
		"buffalo":
			return {"pitch": -.52,
				"r": [[.06, .03, .11, .13, .08, .11, .09], [-.05, .04, .145, .17, .110, .142, .10], [-.17, .03, .130, .165, .105, .145, .095], [-.32, .0, .100, .115, .074, .110, .075], [-.46, -.02, .085, .075, .068, .098, .074],
					[-.555, -.025, .082, .062, .076, .108, .082], [-.60, -.04, .058, .046, .058, .084, .062]],
				"jaw": [[-.20, -.095, .04, .055, .05, .068, .045], [-.34, -.090, .036, .050, .054, .074, .050], [-.48, -.088, .028, .042, .056, .078, .060], [-.56, -.090, .022, .032, .044, .062, .05], [-.59, -.090, .014, .02, .028, .040, .03]],
				"eye": {"p": Vector3(0, .040, -.200), "d": Vector3(1, .06, -.38), "r": .032, "iris": Color(.30, .16, .09), "lid": col.darkened(.25), "rim": Color(.07, .05, .05)}, "lid": .44,
				"nose": [Vector3(.030, -.005, -.56), Vector3(.62, .20, -.75), .024, .015, .7], "mouth": [Vector3(0, -.066, -.40), Vector3(0, -.075, -.48), Vector3(0, -.078, -.57)],
				"bumps": [[Vector3(.135, .075, -.19), .05, .016], [Vector3(.13, -.05, -.12), .09, .012], [Vector3(.11, .0, -.33), .08, -.008]]}
		"cattle":
			return {"pitch": -.52,
				"r": [[.06, .03, .10, .12, .07, .10, .08], [-.05, .045, .130, .155, .090, .125, .085], [-.17, .035, .120, .150, .090, .128, .080], [-.33, .0, .088, .100, .058, .090, .062], [-.48, -.02, .070, .062, .050, .078, .060],
					[-.57, -.025, .070, .052, .058, .088, .068], [-.61, -.04, .050, .038, .044, .066, .050]],
				"jaw": [[-.20, -.085, .035, .055, .042, .058, .038], [-.34, -.080, .032, .045, .044, .062, .042], [-.48, -.075, .026, .036, .044, .062, .048], [-.56, -.076, .020, .028, .036, .050, .040], [-.59, -.076, .013, .018, .022, .032, .024]],
				"eye": {"p": Vector3(0, .050, -.185), "d": Vector3(1, .06, -.34), "r": .033, "iris": Color(.26, .14, .08), "lid": Color(.50, .29, .18), "rim": Color(.13, .08, .07), "lash": true}, "lid": .40,
				"nose": [Vector3(.026, -.006, -.572), Vector3(.60, .22, -.75), .018, .012, .7], "mouth": [Vector3(0, -.055, -.40), Vector3(0, -.064, -.48), Vector3(0, -.066, -.575)],
				"bumps": [[Vector3(.12, .085, -.18), .05, .016], [Vector3(.12, -.05, -.10), .09, .010], [Vector3(.09, .0, -.34), .07, -.007]]}
		"wildebeest":
			return {"pitch": -.64,
				"r": [[.05, .02, .07, .085, .05, .068, .05], [-.03, .035, .100, .115, .068, .092, .06], [-.13, .025, .094, .110, .066, .092, .055], [-.28, .0, .074, .076, .042, .066, .047], [-.43, -.01, .062, .054, .038, .060, .044],
					[-.545, -.015, .064, .050, .048, .076, .058], [-.60, -.03, .046, .038, .036, .058, .044]],
				"jaw": [[-.16, -.070, .03, .045, .030, .044, .028], [-.30, -.065, .028, .040, .034, .048, .032], [-.45, -.062, .024, .034, .036, .052, .040], [-.55, -.064, .020, .028, .032, .046, .036], [-.585, -.064, .013, .018, .020, .030, .022]],
				"eye": {"p": Vector3(0, .040, -.140), "d": Vector3(1, .06, -.30), "r": .027, "iris": Color(.33, .19, .10), "lid": Color(.30, .25, .23), "rim": Color(.05, .04, .04)}, "lid": .36,
				"nose": [Vector3(.022, -.002, -.55), Vector3(.72, .20, -.62), .023, .012, .8], "mouth": [Vector3(0, -.050, -.40), Vector3(0, -.058, -.48), Vector3(0, -.060, -.57)],
				"bumps": [[Vector3(.09, .070, -.14), .04, .012], [Vector3(.08, -.03, -.08), .07, .008]]}
		"lion", "lioness":
			# Katze, nicht Hund: kurzer, breiter Schädel, eckige Schnauze, kräftiges Kinn
			return {"pitch": -.14,
				"r": [[.07, .02, .095, .12, .085, .120, .09], [-.02, .026, .114, .14, .108, .152, .122], [-.10, .016, .106, .135, .098, .154, .128], [-.155, -.004, .088, .110, .072, .122, .112], [-.195, -.020, .074, .080, .058, .098, .102],
					[-.245, -.032, .064, .068, .054, .092, .096], [-.280, -.040, .046, .056, .042, .072, .076]],
				"jaw": [[-.10, -.100, .030, .064, .070, .104, .080], [-.17, -.100, .026, .064, .062, .092, .074], [-.228, -.096, .022, .066, .052, .080, .068], [-.268, -.094, .018, .056, .040, .062, .054]],
				"eye": {"p": Vector3(.062, .034, -.11), "d": Vector3(.36, .16, -.92), "r": .0215, "iris": Color(.93, .66, .18), "white": Color(.40, .24, .08), "pup": [.36, .36], "lid": Color(.72, .52, .29), "rim": Color(.10, .06, .05), "tilt": -.50, "long": 1.30, "deep": .16}, "lid": .24,
				"mouth": [Vector3(0, -.082, -.150), Vector3(0, -.087, -.20), Vector3(0, -.082, -.255)],
				"bumps": [[Vector3(.052, -.058, -.240), .040, .014], [Vector3(.066, .066, -.140), .036, .014], [Vector3(.13, -.045, -.10), .07, .012], [Vector3(.0, .090, -.09), .045, -.006]]}
		"rhino":
			return {"pitch": -.55,
				"r": [[.08, .03, .20, .22, .13, .18, .15], [-.06, .04, .22, .24, .15, .22, .16], [-.24, .01, .15, .20, .125, .20, .14], [-.45, -.02, .115, .14, .095, .155, .11], [-.62, -.03, .140, .10, .110, .165, .125],
					[-.75, -.045, .120, .085, .105, .165, .135], [-.82, -.07, .075, .06, .08, .125, .105]],
				"jaw": [[-.30, -.13, .05, .08, .07, .10, .07], [-.48, -.115, .045, .065, .08, .11, .08], [-.66, -.110, .035, .050, .09, .125, .10], [-.76, -.112, .025, .036, .07, .10, .08], [-.80, -.112, .016, .022, .045, .065, .05]],
				"eye": {"p": Vector3(0, .015, -.33), "d": Vector3(1, .08, -.30), "r": .033, "iris": Color(.30, .19, .11), "pup": [.42, .42], "lid": col.darkened(.16), "rim": Color(.22, .19, .18)}, "lid": .46,
				"nose": [Vector3(.05, .010, -.735), Vector3(.85, .15, -.45), .032, .021, .5], "mouth": [Vector3(0, -.088, -.56), Vector3(0, -.095, -.66), Vector3(0, -.098, -.77)],
				"bumps": [[Vector3(.17, .070, -.32), .07, .026], [Vector3(.20, -.05, -.14), .12, .02], [Vector3(.15, -.01, -.50), .09, -.012]]}
		"hippo":
			return {"pitch": 0.0,
				"r": [[.10, .06, .28, .28, .22, .30, .26], [-.10, .10, .26, .28, .20, .33, .28], [-.32, .05, .19, .19, .15, .26, .24], [-.55, -.01, .19, .13, .19, .32, .30], [-.76, -.04, .20, .12, .24, .385, .35], [-.88, -.07, .15, .09, .19, .31, .29]],
				"jaw": [[-.10, -.18, .10, .14, .19, .26, .20], [-.34, -.21, .08, .13, .20, .27, .20], [-.60, -.22, .06, .12, .25, .335, .25], [-.78, -.215, .045, .10, .24, .32, .24], [-.86, -.21, .03, .06, .16, .22, .16]],
				"eye": {"p": Vector3(.18, .335, -.17), "d": Vector3(.86, .22, -.50), "r": .050, "iris": Color(.36, .20, .10), "pup": [.50, .42], "lid": col.lightened(.06), "rim": Color(.70, .48, .48)}, "lid": .40,
				"mouth": [Vector3(0, -.13, -.30), Vector3(0, -.145, -.48), Vector3(0, -.155, -.66), Vector3(0, -.150, -.80)],
				"bumps": [[Vector3(.22, .30, -.16), .12, .10], [Vector3(.28, -.05, -.05), .16, .03], [Vector3(.15, .12, -.78), .10, .045]]}
		"warthog":
			return {"pitch": -.44,
				"r": [[.05, .02, .11, .13, .08, .11, .09], [-.05, .03, .125, .145, .095, .135, .10], [-.15, .015, .095, .120, .075, .120, .088], [-.28, -.01, .068, .075, .050, .086, .062], [-.38, -.015, .058, .052, .046, .078, .060], [-.44, -.013, .066, .056, .058, .088, .066], [-.462, -.013, .064, .054, .056, .085, .064]],
				"jaw": [[-.12, -.095, .03, .05, .05, .07, .045], [-.25, -.075, .026, .040, .042, .060, .040], [-.36, -.068, .020, .030, .036, .052, .040], [-.42, -.066, .013, .020, .024, .036, .026]],
				"eye": {"p": Vector3(.02, .085, -.135), "d": Vector3(1, .30, -.42), "r": .0205, "iris": Color(.24, .13, .08), "pup": [.55, .5], "lid": col.darkened(.22), "rim": Color(.12, .08, .07)}, "lid": .40,
				"mouth": [Vector3(0, -.052, -.27), Vector3(0, -.056, -.34), Vector3(0, -.058, -.42)],
				"bumps": [[Vector3(.10, .100, -.13), .04, .016], [Vector3(.11, -.03, -.10), .07, .012]]}
		"goat":
			return {"pitch": -.38,
				"r": [[.04, .015, .045, .055, .032, .044, .032], [-.02, .03, .062, .070, .044, .062, .042], [-.08, .02, .056, .066, .042, .060, .038], [-.15, .003, .042, .046, .028, .044, .029], [-.205, -.006, .033, .029, .024, .037, .027],
					[-.24, -.010, .030, .023, .022, .034, .026], [-.258, -.016, .020, .016, .015, .023, .018]],
				"jaw": [[-.085, -.040, .018, .028, .020, .029, .019], [-.15, -.037, .016, .022, .019, .027, .019], [-.21, -.034, .012, .017, .018, .025, .019], [-.245, -.034, .008, .011, .011, .016, .012]],
				"eye": {"p": Vector3(0, .037, -.082), "d": Vector3(1, .10, -.38), "r": .0195, "iris": Color(.90, .70, .28), "white": Color(.52, .36, .14), "pup": [.66, .24], "lid": Color(.80, .66, .52), "rim": Color(.26, .17, .14)}, "lid": .32,
				"nose": [Vector3(.006, -.004, -.244), Vector3(.66, .20, -.68), .0095, .0048, .7], "mouth": [Vector3(0, -.026, -.165), Vector3(0, -.029, -.205), Vector3(0, -.0295, -.243)],
				"bumps": [[Vector3(.055, .050, -.08), .024, .009], [Vector3(.055, -.02, -.05), .04, .005]]}
	return {"pitch": -.32,
		"r": [[.05, .02, .045, .055, .032, .043, .032], [-.02, .035, .066, .075, .047, .064, .042], [-.09, .025, .060, .070, .044, .061, .038], [-.17, .008, .045, .050, .028, .043, .027], [-.25, -.004, .034, .031, .021, .032, .023],
			[-.305, -.008, .031, .024, .021, .032, .024], [-.330, -.014, .021, .017, .014, .022, .017]],
		"jaw": [[-.10, -.040, .018, .030, .020, .029, .018], [-.18, -.036, .016, .024, .018, .027, .018], [-.26, -.032, .012, .018, .017, .024, .018], [-.31, -.032, .008, .012, .011, .016, .012]],
		"eye": {"p": Vector3(0, .044, -.088), "d": Vector3(1, .10, -.32), "r": .0235, "iris": Color(.20, .11, .07), "lid": Color(.70, .44, .24), "rim": Color(.09, .06, .05), "lash": true}, "lid": .28,
		"nose": [Vector3(.006, -.002, -.309), Vector3(.68, .20, -.66), .0095, .005, .7], "mouth": [Vector3(0, -.026, -.20), Vector3(0, -.029, -.255), Vector3(0, -.0295, -.31)],
		"bumps": [[Vector3(.058, .062, -.09), .026, .009], [Vector3(.055, -.02, -.05), .045, .005]]}


## Farbe des Gesichts im Kopfsystem
static func _face(kind: String, col: Color, belly: Color, end: float) -> Callable:
	match kind:
		"zebra":
			return func(p: Vector3, z: int, i: int) -> Color:
				if p.z < -.40:
					return BLACK.lightened(.06) if p.z > -.44 else BLACK
				if z >= 4 and p.z < -.16:
					return WHITE
				return BLACK if i % 2 == 0 else WHITE
		"giraffe":
			return func(p: Vector3, z: int, i: int) -> Color:
				if p.z < -.44:
					return Color(.74, .60, .47)
				if z <= 1:
					return Color(.72, .49, .29) if p.z > -.30 else Color(.80, .62, .43)
				if z == 3 and p.z > -.22 and i % 2 == 0:
					return Color(.70, .44, .25)
				return CREAM if z >= 3 else Color(.92, .82, .64)
		"elephant", "calf":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if z == 5 and p.z < -.45:
					return Color(.60, .42, .40)
				return col.lightened(.05) if z <= 1 else (col.darkened(.05) if z >= 3 else col)
		"buffalo":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.49:
					return Color(.12, .10, .10)
				return col.lightened(.08) if z <= 1 else (col.darkened(.10) if z >= 3 else col)
		"cattle":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.52:
					return Color(.88, .69, .60)
				if p.z < -.42 or (z == 0 and p.z < -.08):
					return Color(.93, .87, .78)
				return col.darkened(.10) if z == 1 else (belly if z == 5 else col)
		"wildebeest":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.44:
					return Color(.15, .13, .13)
				if z <= 1:
					return Color(.17, .14, .14)
				return Color(.40, .32, .28) if z == 3 and p.z > -.24 else Color(.25, .21, .20)
		"lion", "lioness":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if z >= 4 or (z == 3 and p.z < -.17) or p.z < -.279:
					return Color(.95, .88, .74)
				if z == 2 and p.z < -.20:
					return Color(.92, .77, .54)
				return col.darkened(.09) if z == 0 else (col.lightened(.06) if z == 3 else col)
		"rhino":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.66:
					return col.darkened(.10) if z > 1 else col.darkened(.04)
				return col.lightened(.05) if z <= 1 else (col.darkened(.06) if z >= 3 else col)
		"hippo":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if z == 5 or (z == 4 and p.z < -.2):
					return Color(.84, .52, .50)
				var pink := Color(.76, .54, .52)
				return col.lerp(pink, smoothstep(-.35, -.70, p.z) * .75 if z < 3 else .75)
		"warthog":
			return func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.41:
					return Color(.50, .36, .32)
				return col.darkened(.10) if z == 0 else (col.lightened(.08) if z >= 3 else col)
		"goat":
			var tan := Color(.66, .42, .25)
			return func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.225:
					return Color(.90, .72, .64)
				return tan if z == 1 or (z == 2 and p.z > -.13 and p.z < -.05) else col
	return func(p: Vector3, z: int, _i: int) -> Color:
		if p.z < end + .018:
			return Color(.13, .10, .10)
		if z == 0:
			return Color(.40, .22, .14) if p.z > -.15 else col.darkened(.12)
		if z >= 4 or p.z < end + .07:
			return WHITE
		return col.lightened(.16) if z == 3 else col


static func _quad(kind: String) -> Dictionary:
	var col := Color(0.76, 0.49, 0.27)
	var belly := WHITE
	var legc := Color.TRANSPARENT
	var scl := 1.0
	var sp := {"type": "quad", "gallop": 1.0, "trot": 1.0, "pace": 0.0, "amble": 0.0, "hop": 0.07, "leap": -0.6, "flex": 0.10, "duty": 0.27, "graze": true, "tail_run": -0.8, "bend": -1.0, "near": 120.0, "close": 42.0, "chew": 1.0, "rise": 0.0}
	var tr: Array
	var nk: Array
	var np: Vector3
	var hp: Vector3
	var ear_at: Array = []   ## Ansatz, Spitze (ab Genick), Breite, Fülle, Rundung
	var inner := Color(0.86, 0.68, 0.60)
	var ear_tip := DARK
	var fl: Array            ## x, z, Höhe, Oberteil, Radien oben/Knie/unten
	var bl: Array
	var foot := "hoof"
	var fr := 0.03
	var fc := DARK
	var tail: Array          ## Ansatz, Länge, Radius
	var tuft := DARK
	var sub := 2
	var mus := [.13, .13, .08]   ## Schulter, Keule, Flanke im Verhältnis zur Breite
	var split := 0.10        ## Gelenk im Rücken (z), INF: steif
	match kind:
		"zebra":
			col = WHITE
			tr = [[.72, 1.10, .10, .13, .055, .09, .06, .5], [.60, 1.07, .24, .25, .15, .225, .16, .75], [.32, 1.03, .27, .28, .19, .280, .20, .45], [-.05, 1.00, .28, .33, .19, .300, .23, .10], [-.35, 1.03, .29, .32, .16, .265, .20, -.05], [-.56, 1.09, .27, .28, .10, .195, .16, -.12], [-.70, 1.13, .17, .19, .06, .115, .10, -.2]]
			np = Vector3(0, 1.15, -.50)
			nk = [[-.45, 1.12, .15, .26], [-.68, 1.36, .105, .19], [-.88, 1.60, .078, .14]]
			hp = Vector3(0, 1.62, -.88)
			ear_at = [Vector3(.048, .098, .010), Vector3(.090, .270, .010), .088, .42, .6]
			fl = [.15, -.48, .92, .46, .10, .052, .034]
			bl = [.15, .50, .96, .48, .15, .056, .035]
			fr = .046
			tail = [Vector3(0, 1.17, .71), .62, .022]
			sub = 4
			sp.rise = 1.0
		"giraffe":
			col = Color(0.93, 0.82, 0.60)
			belly = CREAM
			tr = [[.85, 2.15, .20, .20, .06, .10, .07], [.72, 2.15, .33, .34, .17, .27, .19], [.35, 2.18, .42, .44, .24, .37, .27], [-.10, 2.28, .50, .52, .27, .41, .31], [-.50, 2.42, .55, .55, .20, .37, .28], [-.78, 2.52, .40, .43, .13, .25, .19], [-.92, 2.58, .24, .26, .09, .155, .12]]
			np = Vector3(0, 2.60, -.65)
			nk = [[-.60, 2.55, .22, .42], [-.86, 3.05, .15, .27], [-1.08, 3.65, .115, .185], [-1.26, 4.25, .092, .14], [-1.36, 4.52, .080, .115]]
			hp = Vector3(0, 4.55, -1.36)
			ear_at = [Vector3(.090, .095, .025), Vector3(.345, .165, .050), .115, .38, .0]
			ear_tip = Color(.72, .52, .34)
			fl = [.20, -.60, 2.15, 1.10, .17, .085, .052]
			bl = [.20, .62, 1.95, .95, .23, .085, .052]
			fr = .085
			tail = [Vector3(0, 2.30, .84), .95, .025]
			sp.merge({"graze": false, "trot": 0.0, "pace": 1.0, "amble": .5, "near": 220.0, "close": 60.0, "hop": .05, "leap": .1, "duty": .32, "flex": .05}, true)
			mus = [.10, .12, .08]
		"elephant", "calf":
			col = Color(0.56, 0.53, 0.51)
			belly = col.darkened(0.10)
			inner = Color(0.66, 0.55, 0.52)
			tr = [[1.80, 1.98, .32, .35, .16, .25, .18], [1.52, 2.00, .74, .80, .40, .66, .50], [.85, 2.02, .98, .92, .58, .88, .66], [.10, 1.98, .92, 1.0, .60, .97, .74], [-.70, 2.10, .94, .95, .52, .88, .68], [-1.25, 2.25, .74, .76, .36, .62, .48], [-1.50, 2.35, .50, .52, .26, .42, .34]]
			np = Vector3(0, 2.35, -1.20)
			nk = [[-1.10, 2.25, .60, .75], [-1.50, 2.42, .50, .60]]
			hp = Vector3(0, 2.50, -1.50)
			fl = [.50, -.85, 1.70, .88, .33, .245, .225]
			bl = [.48, 1.00, 1.75, .90, .40, .235, .215]
			foot = "pad"
			fr = .25
			fc = Color(0.80, 0.74, 0.66)
			tail = [Vector3(0, 2.35, 1.74), 1.15, .05]
			sp.merge({"gallop": 0.0, "trot": 0.0, "amble": 1.0, "hop": 0.02, "tail_run": -1.2, "bend": 1.0, "near": 190.0, "close": 60.0, "chew": .6}, true)
			scl = 1.0 if kind == "elephant" else 0.42
			mus = [.05, .05, .03]
			split = INF
		"buffalo", "cattle":
			var cow := kind == "cattle"
			col = Color(0.66, 0.40, 0.25) if cow else Color(0.36, 0.30, 0.27)
			belly = Color(0.90, 0.82, 0.72) if cow else col.darkened(0.15)
			tr = [[.88, 1.17, .15, .16, .07, .10, .07], [.74, 1.15, .28, .31, .20, .285, .20], [.35, 1.10, .35, .40, .24, .365, .26], [-.10, 1.12, .37, .46, .24, .41, .32], [-.50, 1.20, .42, .44, .19, .355, .27], [-.78, 1.24, .32, .36, .13, .24, .19], [-.90, 1.25, .22, .26, .09, .155, .13]]
			np = Vector3(0, 1.24, -.72)
			nk = [[-.66, 1.22, .23, .32], [-.92, 1.27, .165, .24], [-1.08, 1.32, .125, .16]]
			hp = Vector3(0, 1.33, -1.08)
			ear_at = [Vector3(.115, .035, -.02), Vector3(.40, -.09, .02), .15, .42, .2] if not cow else [Vector3(.10, .055, -.02), Vector3(.37, -.045, .03), .135, .42, .2]
			ear_tip = col.darkened(.3)
			fl = [.20, -.55, .98, .50, .14, .07, .052]
			bl = [.20, .60, 1.00, .50, .19, .07, .052]
			fr = .07
			tail = [Vector3(0, 1.28, .86), .75, .026]
			sp.merge({"near": 130.0, "duty": .33, "flex": 0.0, "hop": .05}, true)
			mus = [.09, .10, .08]
			split = INF
		"wildebeest":
			col = Color(0.47, 0.42, 0.41)
			belly = col.darkened(0.12)
			legc = Color(0.62, 0.50, 0.38)
			tr = [[.68, 1.04, .12, .12, .05, .07, .05], [.58, 1.02, .21, .22, .13, .19, .13], [.25, 1.02, .25, .27, .16, .24, .17], [-.10, 1.05, .29, .33, .16, .26, .20], [-.40, 1.12, .34, .34, .12, .235, .18], [-.60, 1.17, .25, .27, .08, .155, .12], [-.70, 1.20, .16, .18, .06, .10, .08]]
			np = Vector3(0, 1.20, -.50)
			nk = [[-.46, 1.18, .15, .26], [-.70, 1.28, .10, .18], [-.90, 1.36, .075, .12]]
			hp = Vector3(0, 1.37, -.90)
			ear_at = [Vector3(.065, .045, .005), Vector3(.245, .015, .045), .080, .40, .0]
			fl = [.15, -.46, 1.00, .50, .095, .044, .028]
			bl = [.14, .48, .92, .46, .14, .046, .028]
			fr = .042
			tail = [Vector3(0, 1.10, .67), .72, .024]
			sub = 3
		"lion", "lioness":
			col = Color(0.84, 0.63, 0.36)
			belly = Color(.93, .81, .61)
			inner = Color(0.90, 0.72, 0.56)
			ear_tip = Color(.30, .19, .12)
			tr = [[.68, .82, .10, .10, .045, .07, .05], [.58, .82, .17, .18, .115, .165, .12], [.25, .80, .195, .19, .135, .190, .14], [-.10, .79, .20, .225, .135, .215, .16], [-.42, .84, .24, .26, .115, .205, .155], [-.60, .90, .18, .20, .075, .14, .11], [-.68, .92, .11, .13, .05, .09, .07]]
			np = Vector3(0, .94, -.50)
			nk = [[-.46, .92, .135, .20], [-.66, 1.00, .138, .170], [-.78, 1.05, .118, .140]]
			hp = Vector3(0, 1.06, -.78)
			ear_at = [Vector3(.108, .078, -.020), Vector3(.176, .150, -.002), .104, .60, 1.0]
			fl = [.135, -.42, .78, .40, .118, .074, .062]
			bl = [.135, .46, .78, .38, .168, .074, .056]
			foot = "paw"
			fr = .084
			fc = col.lightened(0.12)
			tail = [Vector3(0, .90, .66), .80, .024]
			tuft = Color(0.33, 0.18, 0.10)
			sp.merge({"graze": false, "tail_run": -1.1, "chew": 0.0, "flex": .20, "leap": .3, "duty": .25, "hop": .09}, true)
			mus = [.16, .14, .10]
		"rhino":
			col = Color(0.60, 0.57, 0.54)
			belly = col.darkened(0.10)
			tr = [[1.30, 1.17, .18, .20, .08, .12, .08], [1.12, 1.18, .40, .42, .25, .37, .27], [.60, 1.15, .53, .55, .36, .53, .39], [.0, 1.13, .50, .60, .37, .60, .46], [-.50, 1.22, .58, .60, .32, .53, .41], [-.90, 1.32, .50, .48, .20, .37, .29], [-1.05, 1.30, .34, .34, .15, .26, .21]]
			np = Vector3(0, 1.28, -.90)
			nk = [[-.85, 1.28, .36, .46], [-1.15, 1.18, .27, .34], [-1.30, 1.12, .21, .27]]
			hp = Vector3(0, 1.12, -1.28)
			ear_at = [Vector3(.125, .175, .01), Vector3(.215, .44, -.005), .15, .42, .4]
			ear_tip = Color(.25, .20, .18)
			fl = [.32, -.72, .95, .46, .23, .14, .125]
			bl = [.33, .85, 1.00, .48, .29, .145, .125]
			foot = "pad"
			fr = .15
			fc = Color(0.74, 0.68, 0.60)
			tail = [Vector3(0, 1.32, 1.28), .55, .035]
			sp.merge({"near": 150.0, "duty": .36, "hop": .03, "flex": 0.0, "chew": .7}, true)
			mus = [.08, .08, .05]
			split = INF
		"hippo":
			col = Color(0.52, 0.41, 0.42)
			belly = Color(0.80, 0.58, 0.56)
			tr = [[1.35, .95, .20, .20, .10, .15, .11], [1.15, .95, .44, .44, .30, .46, .35], [.60, .93, .58, .58, .42, .64, .50], [.0, .92, .58, .64, .44, .70, .55], [-.50, .98, .58, .60, .38, .61, .48], [-.85, 1.05, .49, .49, .27, .45, .36], [-1.0, 1.08, .38, .39, .21, .345, .28]]
			np = Vector3(0, 1.08, -.85)
			nk = [[-.80, 1.08, .42, .45], [-1.10, 1.12, .34, .37]]
			hp = Vector3(0, 1.12, -1.10)
			ear_at = [Vector3(.215, .315, .03), Vector3(.30, .455, .04), .11, .5, .9]
			fl = [.38, -.60, .72, .36, .22, .17, .155]
			bl = [.38, .80, .74, .37, .26, .17, .155]
			foot = "pad"
			fr = .18
			fc = Color(0.74, 0.58, 0.55)
			tail = [Vector3(0, 1.10, 1.32), .30, .04]
			sp.merge({"near": 160.0, "graze": false, "duty": .40, "hop": .02, "flex": 0.0, "chew": .3}, true)
			mus = [.05, .06, .03]
			split = INF
		"warthog":
			col = Color(0.56, 0.41, 0.33)
			belly = col.lightened(0.10)
			tr = [[.46, .57, .09, .09, .04, .06, .04], [.38, .55, .16, .16, .10, .145, .105], [.10, .53, .185, .19, .125, .185, .14], [-.20, .55, .22, .22, .115, .20, .15], [-.38, .59, .20, .20, .08, .155, .12], [-.46, .60, .14, .14, .055, .10, .08]]
			np = Vector3(0, .59, -.36)
			nk = [[-.34, .59, .15, .19], [-.48, .57, .125, .155]]
			hp = Vector3(0, .57, -.47)
			ear_at = [Vector3(.075, .115, -.01), Vector3(.180, .265, .015), .095, .42, .0]
			ear_tip = Color(.35, .22, .16)
			fl = [.105, -.28, .44, .22, .070, .036, .026]
			bl = [.105, .30, .46, .23, .10, .037, .026]
			fr = .036
			tail = [Vector3(0, .63, .445), .34, .013]
			sp.merge({"lift": .30, "tail_run": -2.9, "near": 90.0, "flex": .08, "chew": .6}, true)
		"goat":
			col = Color(0.93, 0.89, 0.81)
			belly = WHITE
			tr = [[.40, .63, .08, .08, .035, .05, .035], [.35, .61, .14, .145, .085, .125, .09], [.15, .56, .165, .175, .11, .165, .12], [-.10, .55, .165, .195, .11, .175, .135], [-.30, .59, .165, .17, .08, .13, .10], [-.38, .62, .11, .11, .045, .07, .055]]
			np = Vector3(0, .66, -.30)
			nk = [[-.27, .64, .085, .125], [-.38, .76, .058, .088], [-.45, .87, .047, .07]]
			hp = Vector3(0, .88, -.45)
			ear_at = [Vector3(.046, .045, .0), Vector3(.155, -.025, .02), .068, .45, .3]
			ear_tip = Color(.66, .42, .25)
			fl = [.085, -.26, .50, .26, .055, .029, .021]
			bl = [.09, .28, .52, .26, .075, .030, .021]
			fr = .030
			tail = [Vector3(0, .69, .385), .13, .022]
			tuft = WHITE
			sp.merge({"tail_run": -2.4, "near": 80.0, "flex": .10, "hop": .10}, true)
		_:
			kind = "antelope"
			tr = [[.56, .94, .08, .08, .035, .05, .035], [.50, .90, .165, .175, .10, .145, .105], [.25, .86, .19, .195, .125, .18, .13], [-.05, .84, .19, .215, .12, .19, .145], [-.30, .86, .205, .21, .095, .172, .13], [-.46, .91, .17, .175, .065, .115, .09], [-.54, .95, .10, .10, .04, .07, .055]]
			np = Vector3(0, .96, -.40)
			nk = [[-.36, .93, .095, .155], [-.50, 1.10, .062, .10], [-.62, 1.30, .048, .075]]
			hp = Vector3(0, 1.32, -.62)
			ear_at = [Vector3(.042, .080, .010), Vector3(.165, .225, .055), .085, .40, .0]
			fl = [.10, -.36, .80, .40, .07, .031, .019]
			bl = [.105, .40, .84, .42, .105, .034, .020]
			fr = .028
			tail = [Vector3(0, .98, .55), .24, .020]
			tuft = WHITE
			sp.merge({"hop": 0.22, "leap": .7, "duty": .22, "tail_run": -2.0, "flex": .15}, true)
			sub = 3
	if legc.a == 0.0:
		legc = col
	var parts: Array = []
	var mid := Vector3(0, float(fl[2]), 0)
	var stripe := func(_p: Vector3, z: int, i: int) -> Color:
		return BLACK if i % 2 == 0 and z < 5 else WHITE
	var spot := Color(0.62, 0.35, 0.17)
	var giraffe := kind == "giraffe"
	var zebra := kind == "zebra"
	# Rumpf mit Schulterblatt, Keule, Rippen und eingefallener Flanke
	var tp := coat(col, belly)
	if zebra:
		tp = stripe
	elif kind == "wildebeest":
		tp = func(p: Vector3, z: int, i: int) -> Color:
			return col.darkened(0.38) if p.z < 0.15 and i % 2 == 0 and z < 4 else [col.darkened(.14), col.darkened(.06), col, col.darkened(.04), belly, belly][z]
	elif kind == "antelope":
		tp = func(p: Vector3, z: int, _i: int) -> Color:
			if p.z > 0.47 and z > 1:
				return WHITE
			return [col.darkened(.14), col.darkened(.06), col, col.lightened(.20), belly, belly][z]
	elif kind == "cattle":
		tp = func(p: Vector3, z: int, _i: int) -> Color:
			var q := sin(p.z * 5.1 + 1.0) + sin(p.y * 7.0 + p.x * 6.0) + sin(p.z * 23.0 + p.y * 31.0) * .35
			return belly if q > 0.75 or z == 5 else (col.darkened(.12) if z == 0 else col)
	elif kind == "goat":
		tp = func(p: Vector3, z: int, _i: int) -> Color:
			return Color(.66, .42, .25) if (z <= 3 and sin(p.z * 9.0 + 2.2) + sin(p.y * 13.0 + p.x * 9.0) * .8 + sin(p.z * 41.0 + p.y * 53.0) * .3 > .55) else (col.darkened(.05) if z == 0 else (belly if z > 3 else col))
	for r: Array in tr:
		if r.size() > 4:
			r[4] = lerpf(r[4], float(r[5]) * .84, .5)
			r[6] = lerpf(r[6], float(r[5]) * .84, .5)
	var ww := 0.0
	var hh := 0.0
	for r: Array in tr:
		ww = maxf(ww, r[5])
		hh = maxf(hh, r[3])
	var fy := float(tr[4][1])
	var bumps := [[Vector3(ww * .85, fy + hh * .02, float(fl[1]) + hh * .10), hh * .62, ww * float(mus[0])],
		[Vector3(ww * .80, float(tr[1][1]) + hh * .05, float(bl[1]) - hh * .06), hh * .66, ww * float(mus[1])],
		[Vector3(ww * .85, float(tr[2][1]) + hh * .05, lerpf(float(fl[1]), float(bl[1]), .63)), hh * .42, -ww * float(mus[2])],
		[Vector3(ww * .40, float(tr[2][1]) + hh * .85, float(bl[1]) - hh * .40), hh * .30, ww * .06]]
	var b := abs_part(parts, "Body", "", mid, Vector3.ZERO)
	var g := rings(tr, sub, bumps)
	var over := spot if giraffe else Color.TRANSPARENT
	var hind := "Body"
	var pv := mid
	if split < INF:
		# Der Rücken biegt sich: Hinterhand als eigenes Teil, unter der Naht ein schmalerer Zapfen
		var m := 1
		while (g[m][1] as Vector3).z > split and m < g.size() - 3:
			m += 1
		hind = "Rump"
		pv = g[m][1]
		var ru := abs_part(parts, "Rump", "Body", pv, mid)
		skin(b, g, m, g.size() - 1, tp, over)
		var plug := g.slice(0, m + 1)
		for j in 2:
			var c: Vector3 = g[m + j + 1][1]
			var pts: Array[Vector3] = []
			for p: Vector3 in g[m + j + 1][0]:
				pts.append(c.lerp(p, .93 - .05 * j))
			plug.append([pts, c])
		skin(ru, plug, 0, m, tp, over)
		skin(ru, plug, m, m + 2, tp)
		sp["pivot"] = pv
	else:
		skin(b, g, 0, g.size() - 1, tp, over)
	# Hals und Kopf
	var n := abs_part(parts, "Neck", "Body", np, mid)
	# Halsansatz schmaler und mit Kugelgelenk, damit beim Grasen keine Kante heraussteht
	nk[0][2] = float(nk[0][2]) * 0.86
	nk[0][3] = float(nk[0][3]) * 0.70
	if not zebra and not giraffe:
		var js := minf(float(nk[1][3]) * 1.12, float(nk[0][3]) * 1.15)
		b.blob(np, Vector3(float(nk[1][2]) * 1.12, js, js), col, 9, 6, 0.0)
	var throat := belly if kind in ["antelope", "lion", "lioness", "cattle", "goat"] else col.darkened(.05)
	form(n, nk, 6 if zebra else (4 if giraffe else 2), stripe if zebra else coat(col, throat), [], over)
	var hs := _head_spec(kind, col)
	var pitch: float = hs.pitch
	var hb := Basis(Vector3.RIGHT, pitch)
	var h := part(parts, "Head", "Neck", hp - np)
	h.xf.basis = hb
	var hd: Array = hs.r
	var face := _face(kind, col, belly, hd[-1][0])
	var jz: float = hs.jaw[0][0]
	form(h, hd, 3 if zebra else 2, func(p: Vector3, z: int, i: int) -> Color:
		return MOUTH if z == 5 and p.z < jz - .02 and kind != "hippo" and not (kind in ["lion", "lioness"] and p.z < -.225) else face.call(p, z, i), hs.bumps)
	var hf := fine(parts, "Head")
	# Unterkiefer: hängt hinten am Backenknochen, oben Zunge und Gaumen
	var jp := Vector3(0, float(hs.jaw[0][1]) + float(hs.jaw[0][2]), jz)
	var j := part(parts, "Jaw", "Head", hb * jp)
	j.xf = Transform3D(hb, hb * -jp)
	var pink := Color(.78, .46, .45)
	var jr: Array = hs.jaw.duplicate()
	var jl := ln_of(hd)
	var j0: Array = jr[0]
	jr.push_front([jz + jl * .16, float(j0[1]) + float(j0[3]) * .45, j0[2], float(j0[3]) * .9, float(j0[4]) * .8, float(j0[5]) * .8, float(j0[6]) * .8])
	var je: float = jr[-1][0]
	form(j, jr, 1 if kind != "hippo" else 2, func(p: Vector3, z: int, i: int) -> Color:
		return pink if z == 0 and p.z > je + jl * .06 else (MOUTH if z == 1 and kind != "hippo" else (face.call(p, 3 if kind != "zebra" else z, i) as Color).darkened(.05)))
	# Augen und Lider
	var lr := pitch * .35
	var lk := part(parts, "Lids", "Head", Vector3.ZERO, lr)
	parts[-1]["close"] = true
	lk.xf.basis = Basis(Vector3.RIGHT, pitch - lr)
	var top := eye(h, hf, lk, lr - pitch, hs.eye)
	# Drehpunkt der Lider auf die Oberkante des Auges legen
	for i in lk.v.size():
		lk.v[i].y -= top
	parts[-1]["at"] = Basis(Vector3.RIGHT, lr) * Vector3(0, top, 0)
	sp["lid"] = hs.lid
	# Nüstern und Maulspalte
	if hs.has("nose"):
		var q: Array = hs.nose
		var lip: Color = (face.call((q[0] as Vector3) - Vector3(0, 0, .015), 2, 0) as Color).lightened(.10)
		patch(hf, h, q[0] + Vector3(0, float(q[3]) * .35, 0), q[1], float(q[2]) * 1.35, float(q[3]) * 1.6, q[4], lip, 8, .0015)
		patch(hf, h, q[0], q[1], q[2], q[3], q[4], PIT, 8, .004)
	if hs.has("mouth"):
		stroke(hf, h, hs.mouth, Vector3(1, -.12, 0), jl * .016, PIT.lerp(col, .10))
	if not ear_at.is_empty():
		for i in 2:
			var sx := i * 2.0 - 1.0
			var base := _mx(ear_at[0], sx)
			var e := part(parts, "Ear%d" % i, "Head", base)
			var dn := kind in ["buffalo", "cattle", "goat", "wildebeest", "giraffe"]
			ear(e, fine(parts, "Ear%d" % i), Vector3.ZERO, _mx(ear_at[1], sx) - base, ear_at[2], Vector3(sx * (.25 if dn else .55), -.25 if dn else 0.0, -1), (col if not zebra else WHITE).darkened(0.12), inner, ear_tip, ear_at[3], ear_at[4])
	# Beine
	for i in 4:
		var s: Array = fl if i < 2 else bl
		var sx := i % 2 * 2.0 - 1.0
		var at := Vector3(sx * float(s[0]), s[2], s[1])
		_leg(parts, i, at - (mid if i < 2 else pv), hind if i > 1 else "Body", s, foot, fr, fc, legc, kind)
	# Schwanz
	var ta: Vector3 = tail[0]
	var tl: float = tail[1]
	var tw: float = tail[2]
	var q := part(parts, "Tail", hind, ta - pv)
	if zebra:
		loft(q, [[0.0, 0.03, tw * 1.5, tw * 1.5], [0.05, -tl * 0.35, tw, tw], [0.07, -tl * 0.70, tw * 0.8, tw * 0.8]], 6, 3, func(_p: Vector3, _u: float, i: int, _s: int) -> Color: return BLACK if i % 2 == 0 else WHITE)
	else:
		loft(q, [[0.0, 0.03, tw * 1.7, tw * 1.6], [0.05, -tl * 0.35, tw, tw], [0.07, -tl * 0.75, tw * 0.75, tw * 0.75]], 6, 1, plain(col if kind != "antelope" else WHITE))
	var fat := .008 + tw * (1.6 if kind not in ["goat", "antelope"] else 1.2)
	loft(q, [[.068, -tl * .64, tw * .75, tw * .75], [.075, -tl * .80, fat, fat], [.080, -tl * .94, fat * .85, fat * .85], [.085, -tl * 1.10, fat * .12, fat * .12]], 6, 1, func(_p: Vector3, _u: float, _i: int, s: int) -> Color: return tuft.lightened(.07 * (s % 2)))
	_extras(kind, parts, b, n, h, hf, j, col, nk)
	sp.merge({"parts": parts, "scale": scl, "leg": (float(fl[2]) + float(bl[2])) * 0.5, "feet": [fl, fl, bl, bl], "mid": mid.y, "tuck": foot != "paw"})
	# Wie weit der Hals zum Grasen hinunter muss
	var low := INF
	for r: Array in tr:
		low = minf(low, float(r[1]) - float(r[3]))
	sp["drop"] = low - 0.015
	var end: Array = hs.jaw[-1]
	var muzzle := hb * Vector3(0, float(end[1]) - float(end[3]), hd[-1][0])
	sp["graze_neck"] = 0.0
	sp["graze_head"] = 0.0
	sp["graze_drop"] = 0.0
	if sp.graze:
		# Hals und Kopf auf ein steiles, aber natürliches Maß senken, bis das Maul unten ist
		var na := atan2(hp.y - np.y, np.z - hp.z)
		var ha := atan2(muzzle.y, -muzzle.z)
		for jj in 41:
			var part_way := jj / 40.0
			var th := (-1.20 - na) * part_way
			var ho := (-1.25 - ha) * part_way - th
			var p := np + (hp - np).rotated(Vector3.RIGHT, th) + muzzle.rotated(Vector3.RIGHT, th + ho)
			sp["graze_neck"] = th
			sp["graze_head"] = ho
			sp["graze_drop"] = clampf(p.y - 0.06, 0.0, 0.16 * float(fl[2]))
			if p.y < 0.06:
				break
	return sp


static func ln_of(hd: Array) -> float:
	return absf(float(hd[-1][0]) - float(hd[0][0]))


static func _leg(parts: Array, i: int, at: Vector3, on: String, s: Array, foot: String, fr: float, fc: Color, col: Color, kind: String) -> void:
	var u: float = s[3]
	var l := float(s[2]) * 1.02 - u
	var a := part(parts, "Leg%d" % i, on, at)
	var rt: float = s[4]
	var rk: float = s[5]
	var ra: float = s[6]
	var front := i < 2
	var paint := plain(col)
	var low := plain(col)
	var n := 1
	match kind:
		"zebra":
			n = 2
			paint = func(_p: Vector3, _u: float, j: int, _s: int) -> Color: return BLACK if j % 2 == 0 else WHITE
			low = paint
		"giraffe":
			low = plain(CREAM)
		"buffalo", "wildebeest":
			low = plain(col.darkened(0.15))
		"antelope":
			low = plain(col.lightened(0.18))
		"cattle":
			low = func(_p: Vector3, _u: float, j: int, _s: int) -> Color: return Color(.90, .82, .72) if j > 1 else col
	var sx := i % 2 * 2.0 - 1.0
	# Oberteil: vorn Unterarm, hinten breite Keule, nach unten schlank
	var up := [[-.10 * rt, u * .34, rt * .34, rt * .62], [0.0, u * .06, rt * .74, rt * 1.05], [.05 * rt, -u * .20, rt * .80, rt * 1.18], [.08 * rt, -u * .48, lerpf(rt, rk, .42), lerpf(rt, rk, .30) * 1.05], [0.0, -u * .84, rk * 1.02, rk * 1.16], [0.0, -u, rk, rk * 1.08]]
	if not front:
		up = [[-.10 * rt, u * .34, rt * .34, rt * .66], [-.05 * rt, u * .06, rt * .78, rt * 1.18], [-.05 * rt, -u * .20, rt * .82, rt * 1.32], [.0, -u * .52, lerpf(rt, rk, .40), lerpf(rt, rk, .28) * 1.15], [.10 * rt, -u * .84, rk * 1.05, rk * 1.35], [0.0, -u, rk, rk * 1.12]]
	loft(a, up, 8, n, paint, 0.0, 0.18, Color(0.62, 0.35, 0.17) if kind == "giraffe" else Color.TRANSPARENT)
	for m in a.v.size():
		# oben nach innen geneigt, so liegt das Schulterblatt am Rumpf an
		a.v[m].x -= sx * rt * .62 * smoothstep(-u * .30, u * .34, a.v[m].y)
	var b := part(parts, "Shin%d" % i, "Leg%d" % i, Vector3(0, -u, 0))
	b.blob(Vector3.ZERO, Vector3(rk, rk * 1.05, rk * 1.1), low.call(Vector3.ZERO, 0.0, 0, 0), 7, 4, 0.0)
	if foot == "pad":
		loft(b, [[0.0, 0.0, rk, rk * 1.05], [0.0, -l * .40, lerpf(rk, ra, .8), lerpf(rk, ra, .8)], [0.0, -l * .82, ra, ra], [-fr * .06, -l * .93, lerpf(ra, fr, .7), lerpf(ra, fr, .75)], [-fr * .08, -l, fr, fr * 1.05]], 9, 1, low)
		var f := fine(parts, "Shin%d" % i)
		for x: float in [-.70, -.24, .24, .70]:
			f.blob(Vector3(x * fr, -l + fr * .20, -fr * (1.10 - absf(x) * .52)), Vector3(fr * .19, fr * .20, fr * .10), fc, 6, 3, 0.0)
		return
	# Röhrbein mit Sprunggelenk hinten, Fesselkopf und schräger Fessel
	var hk := 0.0 if front else rk * .38
	loft(b, [[hk * .8, 0.0, rk * .95, rk * (1.05 if front else 1.30)], [hk * .8, -l * .15, lerpf(rk, ra, .30), lerpf(rk, ra, .15) * (1.0 if front else 1.15)], [0.0, -l * .36, lerpf(rk, ra, .85), lerpf(rk, ra, .75)], [0.0, -l * .74, ra, ra * 1.08],
		[ra * .25, -l * .84, ra * 1.28, ra * 1.45], [-fr * .10, -l * .93, ra * 1.05, ra * 1.12]], 7, n, low)
	if foot == "hoof":
		var hh := l * .085 + .012
		if kind == "zebra":
			b.frustum(Vector3(0, -l, -fr * .30), Vector2(fr * 2.0, fr * 2.5), Vector2(fr * 1.45, fr * 1.7), hh, fc, Vector2(0, fr * .22))
		else:
			# Paarhufer: zwei Schalen
			for x: float in [-1.0, 1.0]:
				b.frustum(Vector3(x * fr * .53, -l, -fr * .32), Vector2(fr * .98, fr * 2.6), Vector2(fr * .78, fr * 1.7), hh, fc, Vector2(-x * fr * .08, fr * .26))
	else:
		b.blob(Vector3(0, -l + fr * .56, -fr * .35), Vector3(fr * .98, fr * .60, fr * 1.30), fc, 8, 4, 0.0)
		var f := fine(parts, "Shin%d" % i)
		for x: float in [-.66, -.23, .23, .66]:
			f.blob(Vector3(x * fr, -l + fr * .36, -fr * (1.52 - absf(x) * .42)), Vector3(fr * .27, fr * .36, fr * .38), fc.lightened(.04), 6, 3, 0.0)


static func _extras(kind: String, parts: Array, b: MeshKit, n: MeshKit, h: MeshKit, hf: MeshKit, j: MeshKit, col: Color, nk: Array) -> void:
	var horn := Color(0.24, 0.20, 0.17)
	# Hals und Rumpf rechnen in Körperkoordinaten, Kopf und Kiefer im Kopfsystem
	match kind:
		"zebra":
			# Stehmähne im Takt der Halsstreifen
			var g := rings(nk, 6)
			for i in range(1, g.size() - 1):
				var c := BLACK if i % 2 == 0 else WHITE
				var q: Array[Vector3] = []
				for m in 2:
					var pt: Array[Vector3] = g[i + m][0]
					var a := (pt[2] + pt[3]) * .5
					var o := (a - (g[i + m][1] as Vector3)).normalized()
					q.append(a - o * .02)
					q.append(a + o * (.052 + .042 * sin(PI * (i + m) / 14.0)))
				var w := Vector3(.022, 0, 0)
				for sx: float in [-1.0, 1.0]:
					n.quad_n(q[0] + w * sx, q[2] + w * sx, q[3] + w * sx * .4, q[1] + w * sx * .4, c, Vector3(sx, 0, 0))
				n.quad_n(q[1] - w * .4, q[1] + w * .4, q[3] + w * .4, q[3] - w * .4, c.darkened(.1), Vector3(0, 1, .5))
				if i == g.size() - 2:
					n.quad_n(q[2] - w, q[2] + w, q[3] + w * .4, q[3] - w * .4, c, Vector3(0, .3, -1))
			for i in 3:
				lock(h, Vector3((i - 1) * .012, .125, -.015 - i * .012), Vector3((i - 1) * .10, .45, -1).normalized(), Vector3(0, 1, .4), .10, .045, BLACK.lightened(.05 * i))
		"giraffe":
			crest(n, n, Vector3(0, 2.75, -.68), Vector3(0, 4.55, -1.32), Vector3(0, .30, .95), 16, .036, func(t: float) -> float: return .070 - .035 * t, func(i: int) -> Color: return Color(.50, .27, .14).lightened(.06 * (i % 2)), Vector3(0, .25, 0))
			for sx: float in [-1.0, 1.0]:
				curve_horn(h, [Vector3(sx * .050, .125, -.045), Vector3(sx * .062, .22, .025), Vector3(sx * .066, .315, .080)], .032, .025, 3, col, col, 0.0, 7)
				h.blob(Vector3(sx * .067, .328, .088), Vector3(.034, .030, .034), Color(0.24, 0.15, 0.11), 7, 4, 0.0)
			patch(hf, h, Vector3(.01, -.03, -.20), Vector3(1, -.1, 0), .030, .022, .4, Color(.66, .42, .24), 6, .003)
			patch(hf, h, Vector3(.01, .01, -.29), Vector3(1, .0, 0), .020, .015, .1, Color(.70, .47, .28), 6, .003)
		"elephant", "calf":
			_elephant(kind, parts, h, hf, col)
		"buffalo":
			# Hornplatte über der Stirn, Hörner schwingen tief nach außen und wieder hoch
			var ba := Basis(Vector3.RIGHT, .52)
			for sx: float in [-1.0, 1.0]:
				h.blob(Vector3(sx * .068, .185, -.050), Vector3(.092, .050, .095), horn.lightened(.16), 9, 5, 0.05, 3)
				var pts: Array = []
				for q: Vector3 in [Vector3(.03, .15, -.09), Vector3(.13, .165, -.085), Vector3(.25, .11, -.07), Vector3(.40, .035, -.04), Vector3(.54, .08, -.05), Vector3(.575, .22, -.08), Vector3(.49, .35, -.10)]:
					pts.append(ba * _mx(q, sx))
				curve_horn(h, pts, .086, .010, 11, horn.lightened(.08), Color(.12, .10, .10), .05, 7, .75)
			crest(j, j, Vector3(0, -.09, -.22), Vector3(0, -.09, -.50), Vector3.DOWN, 5, .05, func(t: float) -> float: return .042 * sin(PI * (t * .8 + .15)), func(i: int) -> Color: return col.darkened(.22 + .05 * (i % 2)), Vector3(0, 0, .5))
			stroke(hf, h, [Vector3(0, .06, -.27), Vector3(0, .045, -.33)], Vector3(1, .3, 0), .007, col.darkened(.35))
		"cattle":
			b.blob(Vector3(0, 1.60, -.46), Vector3(.13, .17, .25), col.darkened(.05), 9, 6, 0.03, 3)
			# Wamme
			for i in 7:
				var t := i / 6.0
				lock(n, Vector3(0, .98, -.70).lerp(Vector3(0, 1.17, -1.02), t), Vector3(0, -1, .15).normalized(), Vector3(0, 0, -1), .17 - .09 * t, .10, Color(.90, .82, .72).darkened(.05 * (i % 2)))
			var ba := Basis(Vector3.RIGHT, .52)
			for sx: float in [-1.0, 1.0]:
				var pts: Array = []
				for q: Vector3 in [Vector3(.06, .14, -.04), Vector3(.20, .20, -.02), Vector3(.33, .34, .0), Vector3(.36, .53, .0), Vector3(.28, .72, -.03)]:
					pts.append(ba * _mx(q, sx))
				curve_horn(h, pts, .050, .007, 9, CREAM.darkened(.08), Color(.32, .26, .22), 0.0, 7)
			h.blob(Vector3(0, .165, -.045), Vector3(.075, .040, .055), col.darkened(.18), 7, 4, 0.12, 4)
			for x: float in [-.012, .012]:
				lock(h, Vector3(x, .175, -.05), Vector3(x * 9.0, -.12, -1).normalized(), Vector3(0, 1, 0), .11, .05, col.darkened(.22))
		"wildebeest":
			crest(n, n, Vector3(0, 1.24, -.46), Vector3(0, 1.36, -.88), Vector3(0, .93, .36), 9, .036, func(t: float) -> float: return .15 - .05 * t, func(i: int) -> Color: return DARK.lightened(.05 * (i % 2)), Vector3(0, -.2, .35))
			for i in 8:
				var t := i / 7.0
				for sx: float in [-1.0, 1.0]:
					lock(n, Vector3(sx * .018, 1.02, -.60).lerp(Vector3(sx * .012, 1.24, -.88), t), Vector3(sx * .10, -1, .12).normalized(), Vector3(sx * .6, 0, -1), .20 - .05 * t, .065, CREAM.darkened(.14 + .06 * (i % 2)))
			crest(j, j, Vector3(0, -.07, -.16), Vector3(0, -.07, -.48), Vector3.DOWN, 6, .045, func(t: float) -> float: return .085 * sin(PI * (t * .75 + .22)), func(i: int) -> Color: return Color(.33, .27, .24).darkened(.12 * (i % 2)), Vector3(0, 0, .55))
			crest(n, n, Vector3(0, 1.20, -.60), Vector3(0, 1.34, -.90), Vector3(0, -.95, -.3), 7, .06, func(t: float) -> float: return .17 - .05 * t, func(i: int) -> Color: return CREAM.darkened(.16 + .08 * (i % 2)), Vector3(0, -.1, .3))
			for i in 4:
				lock(h, Vector3((i % 2 - .5) * .03, .105 - i * .006, -.05 - i * .035), Vector3((i % 2 - .5) * .3, .10, -1).normalized(), Vector3(0, 1, .2), .075, .05, DARK.lightened(.04 * (i % 2)))
			var ba := Basis(Vector3.RIGHT, .64)
			for sx: float in [-1.0, 1.0]:
				var pts: Array = []
				for q: Vector3 in [Vector3(.0, .120, -.03), Vector3(.13, .115, -.05), Vector3(.25, .09, -.05), Vector3(.315, .17, -.04), Vector3(.255, .31, -.02)]:
					pts.append(ba * _mx(q, sx))
				curve_horn(h, pts, .046, .006, 8, Color(.20, .17, .16), DARK, .06, 6)
		"lion", "lioness":
			_cat(kind, h, hf, n, b, j, col)
		"rhino":
			var ho := Color(0.62, 0.55, 0.46)
			curve_horn(h, [Vector3(0, .075, -.665), Vector3(0, .24, -.755), Vector3(0, .44, -.765), Vector3(0, .62, -.68)], .105, .010, 8, ho, ho.lightened(.18), .03, 8, 1.15)
			curve_horn(h, [Vector3(0, .085, -.43), Vector3(0, .20, -.475), Vector3(0, .31, -.465)], .080, .010, 5, ho, ho.lightened(.14), .03, 7, 1.15)
			# Hautfalten an Schulter, Lende und Hals
			var bf := fine(parts, "Body")
			for q: Array in [[Vector3(.02, 1.60, -.52), Vector3(.02, 1.42, -.46), Vector3(.02, 1.25, -.44), Vector3(.02, 1.08, -.46), Vector3(.02, .92, -.52)], [Vector3(.02, 1.55, .68), Vector3(.02, 1.38, .62), Vector3(.02, 1.18, .60), Vector3(.02, 1.02, .62), Vector3(.02, .88, .68)], [Vector3(.02, 1.55, -.86), Vector3(.02, 1.38, -.85), Vector3(.02, 1.22, -.84), Vector3(.02, 1.08, -.82)]]:
				stroke(bf, b, q, Vector3(1, 0, 0), .035, col.darkened(.24))
			for q: Array in [[Vector3(0, .055, -.385), Vector3(0, .01, -.40), Vector3(0, -.035, -.375)], [Vector3(0, -.03, -.29), Vector3(0, -.04, -.34), Vector3(0, -.03, -.385)], [Vector3(0, .02, -.60), Vector3(0, -.03, -.59), Vector3(0, -.07, -.55)]]:
				stroke(hf, h, q, Vector3(1, 0, 0), .012, col.darkened(.22))
		"hippo":
			for sx: float in [-1.0, 1.0]:
				patch(hf, h, Vector3(.14, .08, -.80), Vector3(.25, .8, -.55), .042, .022, .5, PIT, 8, .004)
				# Hauer
				curve_horn(j, [Vector3(sx * .215, -.19, -.70), Vector3(sx * .235, -.10, -.735), Vector3(sx * .215, -.02, -.745)], .036, .014, 3, CREAM, CREAM, 0.0, 6)
				curve_horn(j, [Vector3(sx * .06, -.19, -.78), Vector3(sx * .062, -.13, -.84)], .020, .010, 2, CREAM, CREAM, 0.0, 5)
				h.cyl(Vector3(sx * .19, -.10, -.80), Vector3(sx * .195, -.165, -.80), .022, .010, CREAM, 5)
			for q: Vector3 in [Vector3(.05, -.02, -.74), Vector3(.05, -.06, -.68), Vector3(.05, .02, -.66), Vector3(.05, -.05, -.80), Vector3(.05, -.01, -.60)]:
				patch(hf, h, q, Vector3(1, .1, -.35), .011, .011, 0.0, Color(.46, .30, .30), 5, .003)
			stroke(hf, h, [Vector3(.0, .27, -.235), Vector3(.0, .245, -.17), Vector3(.0, .255, -.10)], Vector3(1, 0, -.1), .014, col.darkened(.2))
		"warthog":
			crest(b, b, Vector3(0, .60, .075), Vector3(0, .62, -.42), Vector3.UP, 12, .034, func(t: float) -> float: return .015 + .10 * sqrt(t), func(i: int) -> Color: return Color(.30, .17, .11).lightened(.06 * (i % 3)), Vector3(0, -.15, .45))
			for i in 12:
				var t := i / 11.0
				lock(b, Vector3(((i * 7) % 5 - 2) * .012, .715 + .065 * t, .10 - .48 * t), Vector3(((i * 7) % 5 - 2) * .10, .55, .85).normalized(), Vector3(0, 1, -.5), .10 + .10 * t, .055, Color(.36, .21, .13).lightened(.05 * (i % 3)))
			for i in 5:
				lock(h, Vector3((i % 2 - .5) * .03, .125 - i * .008, .02 - i * .028), Vector3((i % 2 - .5) * .7, .75, .6).normalized(), Vector3(0, .6, -1), .10, .045, Color(.33, .19, .12).lightened(.05 * (i % 2)))
			for sx: float in [-1.0, 1.0]:
				curve_horn(h, [Vector3(sx * .055, -.035, -.375), Vector3(sx * .130, -.045, -.40), Vector3(sx * .178, .02, -.405), Vector3(sx * .165, .105, -.375), Vector3(sx * .125, .150, -.335)], .023, .005, 7, CREAM, CREAM, 0.0, 6)
				curve_horn(j, [Vector3(sx * .04, -.055, -.34), Vector3(sx * .085, -.035, -.365), Vector3(sx * .100, .01, -.36)], .014, .003, 3, CREAM.darkened(.06), CREAM, 0.0, 5)
				# Warzen
				for q: Array in [[Vector3(0, .015, -.18), .032], [Vector3(0, .010, -.30), .022]]:
					var at: Vector3 = hit(h, q[0], Vector3(sx, .15, 0))[0]
					h.blob(at, Vector3.ONE * float(q[1]), col.darkened(.14), 6, 4, 0.0)
				# Heller Backenbart
				for i in 5:
					var at: Vector3 = hit(h, Vector3(0, -.055, -.26 + i * .042), Vector3(sx, -.10, 0))[0]
					lock(h, at - Vector3(sx * .012, -.012, .02), Vector3(sx * .22, -.42, .85).normalized(), Vector3(sx, -.1, .1), .085, .042, Color(.86, .78, .66).darkened(.07 * (i % 2)))
				patch(hf, h, Vector3(sx * .030, -.008, -.44), Vector3(0, 0, -1), .013, .018, 0.0, PIT, 7, .003, .004)
		"goat":
			for sx: float in [-1.0, 1.0]:
				curve_horn(h, [Vector3(sx * .022, .080, -.020), Vector3(sx * .032, .155, .025), Vector3(sx * .046, .190, .100), Vector3(sx * .060, .165, .165)], .019, .004, 7, Color(.52, .44, .36), Color(.36, .30, .25), .08, 6)
			curve_horn(j, [Vector3(0, -.042, -.205), Vector3(0, -.095, -.195), Vector3(0, -.165, -.160)], .021, .003, 4, WHITE, WHITE.darkened(.10), .06, 6)
			for i in 3:
				lock(h, Vector3((i - 1) * .012, .085, -.035), Vector3((i - 1) * .35, -.05, -1).normalized(), Vector3(0, 1, 0), .055, .028, Color(.66, .42, .25).darkened(.08 * i))
			patch(hf, h, Vector3(0, -.006, -.235), Vector3(0, .25, -1), .013, .008, 0.0, Color(.62, .42, .38), 6, .002)
		"antelope":
			for sx: float in [-1.0, 1.0]:
				curve_horn(h, [Vector3(sx * .026, .085, -.030), Vector3(sx * .055, .205, .060), Vector3(sx * .130, .305, .155), Vector3(sx * .145, .430, .200), Vector3(sx * .090, .560, .185)], .021, .004, 13, Color(.36, .29, .24), Color(.12, .10, .09), .16, 6)
			# Helle Ringe um die Augen
			patch(hf, h, Vector3(.01, .070, -.092), Vector3(1, .75, -.35), .024, .008, .05, WHITE, 7, .003)
			patch(hf, h, Vector3(.01, .016, -.105), Vector3(1, -.10, -.30), .022, .008, .35, WHITE, 7, .003)
			var ru := fine(parts, "Rump")
			var on: MeshKit = null
			for p: Dictionary in parts:
				if p.n == "Rump":
					on = p.k
			stroke(ru, on, [Vector3(.055, 1.00, .44), Vector3(.055, .90, .44), Vector3(.05, .80, .42)], Vector3(.45, 0, 1), .026, DARK)


## Elefant: Ohren mit Falten, Stoßzähne aus der Zahnscheide, Rüssel aus vier Gliedern
static func _elephant(kind: String, parts: Array, h: MeshKit, hf: MeshKit, col: Color) -> void:
	var big := kind == "elephant"
	for i in 2:
		var sx := i * 2.0 - 1.0
		var pv := Vector3(.42 * sx, .22, -.20)
		var e := part(parts, "Ear%d" % i, "Head", pv)
		var ef := fine(parts, "Ear%d" % i)
		var rim: Array[Vector2] = [Vector2(-.02, .30), Vector2(.22, .46), Vector2(.52, .47), Vector2(.80, .32), Vector2(.94, .02), Vector2(.90, -.30), Vector2(.74, -.62), Vector2(.50, -.98), Vector2(.30, -.92), Vector2(.12, -.62), Vector2(-.02, -.36)]
		var at := func(q: Vector2, f: float, z: float) -> Vector3:
			# Zur Mitte hin gewölbt, der obere Rand kippt nach hinten
			var c := Vector2(.36, -.10)
			var v := c.lerp(q, f)
			return Vector3(sx * v.x, v.y, .16 * v.x + .10 * maxf(v.y - .2, 0.0) - .085 * (1.0 - f * f) + z)
		var ic := Color(0.68, 0.55, 0.52).lerp(col, 0.30)
		for q in rim.size():
			var a := rim[q]
			var b := rim[(q + 1) % rim.size()]
			for s: float in [1.0, -1.0]:
				var z := 0.0 if s > 0.0 else .035
				var out := Vector3(sx * .15, 0, -s)
				var c := (ic if s > 0.0 else col.darkened(.04))
				e.tri_n(at.call(a, 0.0, z), at.call(a, .55, z), at.call(b, .55, z), c.lightened(.03 * (q % 2)), out)
				e.quad_n(at.call(a, .55, z), at.call(b, .55, z), at.call(b, 1.0, 0.0), at.call(a, 1.0, 0.0), c.darkened(.04 + .03 * (q % 2)), out)
		for q: Array in [[Vector2(.02, .0), Vector2(.36, .10), Vector2(.66, .22)], [Vector2(.02, -.08), Vector2(.36, -.16), Vector2(.68, -.24)], [Vector2(.04, -.18), Vector2(.30, -.40), Vector2(.48, -.68)]]:
			for m in 2:
				var a: Vector3 = at.call(q[m], 1.0, 0.0) - Vector3(0, 0, .075 if m == 0 else .095)
				var b: Vector3 = at.call(q[m + 1], 1.0, 0.0) - Vector3(0, 0, .095 if m == 0 else .02)
				ef.quad_n(a + Vector3(0, .012, 0), b + Vector3(0, .005, 0), b - Vector3(0, .005, 0), a - Vector3(0, .012, 0), ic.darkened(.16), Vector3.FORWARD)
		if big:
			var ivory := Color(0.95, 0.91, 0.80)
			curve_horn(h, [Vector3(sx * .20, -.24, -.66), Vector3(sx * .245, -.42, -.80)], .115, .092, 2, col.darkened(.03), col.darkened(.06), 0.0, 8)
			curve_horn(h, [Vector3(sx * .24, -.38, -.77), Vector3(sx * .30, -.64, -1.00), Vector3(sx * .315, -.74, -1.28), Vector3(sx * .26, -.68, -1.54)], .070, .014, 7, ivory.darkened(.05), ivory, 0.0, 7)
	# Falten um das Auge und auf der Wange
	for q: Array in [[Vector3(0, .055, -.66), Vector3(0, .065, -.58), Vector3(0, .035, -.51)], [Vector3(0, -.155, -.66), Vector3(0, -.175, -.58), Vector3(0, -.15, -.50)], [Vector3(0, -.225, -.60), Vector3(0, -.235, -.52), Vector3(0, -.20, -.45)]]:
		stroke(hf, h, q, Vector3(1, .0, -.35), .016, col.darkened(.20))
	var r: Array[float] = [.235, .185, .14, .105, .072]
	var pt := Vector3(0, -.38, -.86)
	for i in 4:
		var t := part(parts, "Trunk%d" % i, "Head" if i == 0 else "Trunk%d" % (i - 1), pt if i == 0 else Vector3(0, -.44, 0), [0.28, -0.20, -0.06, 0.10][i])
		t.blob(Vector3.ZERO, Vector3.ONE * r[i], col, 9, 5, 0.0)
		var ringed := func(_p: Vector3, _u: float, j: int, _s: int) -> Color: return col if j % 2 == 0 else col.darkened(0.09)
		_bone(t, [[0.0, r[i], r[i]], [-.22, (r[i] + r[i + 1]) * .5, (r[i] + r[i + 1]) * .5], [-.44, r[i + 1], r[i + 1]]], 9, 3, ringed, Color.TRANSPARENT)
		if i == 3:
			# Rüsselspitze mit zwei Fingern und Nasenlöchern
			for z: float in [-1.0, 1.0]:
				lock(t, Vector3(0, -.42, z * .040), Vector3(0, -1, z * .10).normalized(), Vector3(0, 0, z), .085, .085, col.lightened(.08))
				lock(t, Vector3(0, -.42, z * .030), Vector3(0, -1, z * .25).normalized(), Vector3(0, 0, -z), .080, .075, Color(.70, .52, .50))
			var f := fine(parts, "Trunk3")
			for x: float in [-.026, .026]:
				f.blob(Vector3(x, -.458, 0), Vector3(.017, .012, .022), PIT, 6, 3, 0.0)
	if not big:
		for i in 9:
			lock(h, Vector3((i % 3 - 1) * .10, .62 - absf(i - 4) * .012, .02 - i * .055), Vector3((i % 3 - 1) * .35, .9, .25 - .08 * (i % 2)).normalized(), Vector3(0, 0, -1), .20, .045, Color(.36, .26, .22))


## Löwin und Löwe: Nasenspiegel, Tasthaarpolster, Reißzähne, volle Mähne in Lagen
static func _cat(kind: String, h: MeshKit, hf: MeshKit, n: MeshKit, b: MeshKit, j: MeshKit, col: Color) -> void:
	var nose := Color(.70, .43, .36)
	var fit := func(v: Vector3) -> Vector3: return Vector3(v.x * 1.32, v.y * 1.08 + .010, v.z + .048)
	# Nasenspiegel: breites Dreieck vorn auf der Schnauze, darunter die Lippenfalte
	var core := Vector3(0, -.03, -.22)
	for sx: float in [-1.0, 1.0]:
		var a := (fit.call(Vector3(sx * .028, -.016, -.344)) as Vector3)
		var c := (fit.call(Vector3(sx * .009, -.050, -.355)) as Vector3)
		var m := (fit.call(Vector3(0, -.022, -.357)) as Vector3)
		var e := (fit.call(Vector3(0, -.052, -.358)) as Vector3)
		h.quad((fit.call(Vector3(0, -.013, -.348)) as Vector3), a, c, e, nose, core)
		h.tri((fit.call(Vector3(0, -.013, -.348)) as Vector3), a, m, nose.lightened(.05), core)
		h.quad((fit.call(Vector3(0, -.007, -.315)) as Vector3), (fit.call(Vector3(sx * .026, -.011, -.315)) as Vector3), a, (fit.call(Vector3(0, -.013, -.348)) as Vector3), nose.lightened(.14), core)
		h.quad(a, (fit.call(Vector3(sx * .036, -.024, -.322)) as Vector3), (fit.call(Vector3(sx * .018, -.054, -.334)) as Vector3), c, nose.darkened(.12), core)
	patch(hf, h, Vector3(.022, -.024, -.22), Vector3(.10, .10, -1), .0115, .0052, -.55, PIT, 7, .003)
	stroke(hf, h, [Vector3(0, -.046, -.20), Vector3(0, -.064, -.20), Vector3(0, -.086, -.20)], Vector3(0, .0, -1), .0065, PIT, false)
	for sx: float in [-1.0, 1.0]:
		# Reißzähne: oben am Kopf, unten am Kiefer
		h.cyl(Vector3(sx * .046, -.076, -.248), Vector3(sx * .045, -.120, -.251), .0100, .002, Color(.97, .95, .88), 5)
		j.cyl(Vector3(sx * .034, -.095, -.240), Vector3(sx * .034, -.060, -.246), .0070, .002, Color(.97, .95, .88), 5)
	# Helle Flecken über und unter den Augen, Punkte der Tasthaare
	patch(hf, h, Vector3(.080, .000, -.12), Vector3(.55, .05, -.83), .030, .012, .32, col.lightened(.24), 8, .002)
	patch(hf, h, Vector3(.066, .072, -.10), Vector3(.35, .60, -.72), .020, .009, .2, col.lightened(.20), 7, .002)
	# Dunkler Strich vom inneren Augenwinkel zur Nase
	stroke(hf, h, [Vector3(.042, .020, -.12), Vector3(.040, .002, -.13), Vector3(.044, -.016, -.14)], Vector3(.30, .30, -.90), .0085, Color(.36, .22, .13))
	for i in 6:
		patch(hf, h, Vector3(.012, -.046 - .015 * (i / 3), -.222 - .018 * (i % 3) - .006 * (i / 3)), Vector3(1, .05, -.25), .0032, .0032, 0.0, Color(.36, .24, .18), 4, .002)
	if kind != "lion":
		return
	var m := Color(0.50, 0.28, 0.13)
	# Grundkörper der Mähne: Kragen am Kopf, Schal um Hals, Nacken und Brust
	h.blob(Vector3(0, .000, .045), Vector3(.225, .250, .100), m.darkened(.10), 12, 6, 0.0)
	h.blob(Vector3(0, -.012, -.010), Vector3(.176, .150, .060), m, 12, 6, 0.0)
	n.blob(Vector3(0, 1.00, -.64), Vector3(.235, .285, .19), m.darkened(.16), 12, 7, 0.0)
	n.blob(Vector3(0, .84, -.60), Vector3(.165, .20, .17), m.darkened(.26), 10, 6, 0.0)
	var shades: Array[Color] = [m.lightened(.24), m.lightened(.10), m, m.darkened(.16), m.darkened(.28)]
	# Lagen von hinten nach vorn: [am Kopf?, Mitte, Radien, Anzahl, Länge, Breite, Rücklage, Farbe]
	for q: Array in [[false, Vector3(0, .93, -.53), Vector2(.185, .275), 16, .22, .135, .95, 4], [false, Vector3(0, .97, -.62), Vector2(.225, .290), 18, .21, .135, .70, 3], [false, Vector3(0, 1.02, -.71), Vector2(.220, .255), 17, .19, .130, .55, 2],
			[true, Vector3(0, .002, -.005), Vector2(.215, .220), 18, .155, .122, .42, 1], [true, Vector3(0, .000, -.058), Vector2(.160, .128), 18, .130, .105, .10, 0]]:
		var k: MeshKit = h if q[0] else n
		var cnt: int = q[3]
		var rr: Vector2 = q[2]
		for i in cnt:
			var an := TAU * (i + .5 * (int(q[7]) % 2)) / cnt
			var o := Vector3(cos(an), sin(an), 0)
			var v := fposmod(i * .618 + float(q[7]) * .37, 1.0)
			# Oben nach hinten gestrichen, an den Seiten nach unten fallend
			var dir := (o * (.40 if o.y < 0.0 else .24) + Vector3(0, -.75 * (1.0 - absf(o.y)) - (.45 if o.y < 0.0 else .10), float(q[6]) + .30 * maxf(o.y, 0.0))).normalized()
			var c := (shades[q[7]] as Color).lightened(.10 * v - .03)
			lock(k, (q[1] as Vector3) + Vector3(o.x * rr.x, o.y * rr.y, 0), dir, (o + Vector3(0, 0, -.45)).normalized(), float(q[4]) * (.85 + .3 * v), q[5], c)
	b.blob(Vector3(0, .74, -.52), Vector3(.10, .12, .14), m.darkened(.30), 8, 5, 0.05, 5)


## Knochen nach unten: [y, halbe Breite, halbe Tiefe]
static func _bone(k: MeshKit, r: Array, sides: int, sub: int, paint: Callable, over: Color) -> void:
	var o: Array = []
	for q: Array in r:
		o.append([0.0, q[0], q[1], q[2]])
	loft(k, o, sides, sub, paint, 0.0, 0.18, over)


static func _horn(k: MeshKit, p: Array, r: float, col: Color) -> void:
	for i in p.size() - 1:
		var a := r * (1.0 - float(i) / (p.size() - 1) * 0.92)
		var b := r * (1.0 - float(i + 1) / (p.size() - 1) * 0.92)
		k.cyl(p[i], p[i + 1], a, b, col.lightened(0.05 * (i % 2)), 7)


# --- Vögel ----------------------------------------------------------------------

static func _bird(kind: String) -> Dictionary:
	var col := Color(0.97, 0.64, 0.64)
	var sp := {"close": 30.0, "type": "bird", "near": 110.0, "beat": 3.2, "glide": 0.0, "scale": 1.0}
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
			wp = Vector3(.33, 1.52, -.12)
			span = .62
			dep = .42
			wc = col
			tipc = WHITE
			sp.near = 140.0
			sp.close = 45.0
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
		skin = func(p: Vector3, u: float, _i: int, _s: int) -> Color: return Color(.42, .40, .50) if p.z < -.12 else (col.darkened(.12) if u > .6 else col)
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
				plate(b, [Vector3(x * 0.5 - w * .20, ty + .01, tz - w * .5), Vector3(x * 0.5 + w * .20, ty + .01, tz - w * .5), Vector3(x + w * .27, ty - .01, tz + w * (1.5 - absf(i - 2) * .15) - w * .06), Vector3(x - w * .27, ty - .01, tz + w * (1.5 - absf(i - 2) * .15))] as Array[Vector3], (tipc if kind != "flamingo" else col) if kind != "egret" else WHITE)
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
	sp["lid"] = _bird_head(kind, parts, hdp, hr, hc, nc, bc)
	if kind == "vulture":
		# Halskrause aus Daunen am ersten Halsglied
		var nk0: MeshKit = null
		for p: Dictionary in parts:
			if p.n == "Neck0":
				nk0 = p.k
		nk0.blob(Vector3(0, 0, -.008), Vector3(.064, .064, .034), CREAM.darkened(.06), 10, 5, 0.0)
		for q in 3:
			for i in 13:
				var a := TAU * (i + .5 * (q % 2)) / 13.0
				var o := Vector3(cos(a), sin(a), 0)
				lock(nk0, o * (.050 - .004 * q) + Vector3(0, 0, .012 - .022 * q), (o * (.75 + .2 * q) + Vector3(0, 0, .55 - .30 * q)).normalized(), (o + Vector3(0, 0, -.6)).normalized(), .074 - .012 * q, .054, CREAM.darkened(.10 - .05 * q + .04 * (i % 2)))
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
	_feathers(kind, parts, b, fold, bd, wc, tipc)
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
		plate(t, [Vector3(-sx * so * .10, -.008, front + dep * .08), Vector3(sx * so * .42, 0, front + dep * .06), Vector3(sx * so * .36, 0, front + dep * .42), Vector3(-sx * so * .26, -.008, front + dep * .80)] as Array[Vector3], wc)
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



## Deckfedern in Lagen auf dem angelegten Flügel, Perlhuhn mit weißen Tupfen
static func _feathers(kind: String, parts: Array, b: MeshKit, fold: MeshKit, bd: Array, wc: Color, tipc: Color) -> void:
	var f := fine(parts, "Fold")
	var z0 := float(bd[3][0]) * .75
	var z1 := float(bd[1][0]) * .80
	var cy: float = bd[2][1]
	var hh: float = bd[2][3]
	var l := (z1 - z0) * .36
	for sx: float in [-1.0, 1.0]:
		for q in 3:
			for c in 4:
				var t := (c + .5 * (q % 2)) / 3.6
				var p := Vector3(0, cy + hh * (.42 - .36 * q) - t * hh * .10, lerpf(z0, z1 - l * .8, t))
				var h := hit(fold, p, Vector3(sx, 0, 0))
				var at: Vector3 = h[0]
				if at.is_equal_approx(p):
					continue
				var o := (h[1] as Vector3).lerp(Vector3(sx, .1, 0), .5).normalized()
				var col := wc.lightened(.10 - .05 * q).lerp(tipc, .12 * q + .10 * t)
				if kind == "roller":
					col = [Color(.62, .42, .26), Color(.20, .56, .92), Color(.12, .30, .70)][q]
				lock(f, at + o * hh * .015, Vector3(0, -.16 - .06 * q, 1).normalized(), o, l * 1.25, hh * .50, col.darkened(.04 * (c % 2)), .10)
	if kind != "guinea":
		return
	var bf := fine(parts, "Body")
	for i in 64:
		var t := fposmod(i * .618, 1.0)
		var an := -.9 + 3.6 * (i / 64.0)
		for sx: float in [-1.0, 1.0]:
			for on: Array in ([[b, bf]] if i % 2 == 0 else [[fold, f]]):
				var p := Vector3(0, cy + .01, lerpf(-.09, .15, t))
				var d := Vector3(sx * cos(an), sin(an), 0)
				if on[0] == fold:
					p.y = cy + hh * (.75 - 1.3 * i / 64.0)
					d = Vector3(sx, .1, 0)
				var h := hit(on[0], p, d)
				var at: Vector3 = h[0]
				if at.is_equal_approx(p):
					continue
				var n: Vector3 = h[1]
				var u := n.cross(Vector3.UP).normalized() * .0062
				var w := n.cross(u).normalized() * .0062
				at += n * (.0015 if on[0] == b else .007)
				(on[1] as MeshKit).quad_n(at + u, at + w, at - u, at - w, WHITE, n)


## Vogelkopf: Schädel, Ober- und Unterschnabel, Augen mit Lid und die Zeichnung der Art. Maße in Kopfgrößen r.
static func _bird_head(kind: String, parts: Array, h: MeshKit, r: float, hc: Color, nc: Color, bc: Color) -> float:
	var sc := func(q: Array) -> Array:
		return q.map(func(a: Array) -> Array: return a.map(func(x: float) -> float: return x * r))
	var skull := [[.80, .06, .55, .55, .42, .55, .42], [.30, .18, .82, .74, .60, .78, .58], [-.35, .20, .84, .74, .62, .82, .60], [-.90, .10, .56, .54, .38, .56, .44], [-1.25, .0, .30, .30, .20, .32, .26]]
	var up := [[-.90, .02, .30, .18, .20, .31, .24], [-1.30, -.03, .22, .11, .13, .22, .17], [-2.25, -.20, .04, .03, .03, .04, .03]]
	var lo := [[-.80, -.16, .10, .20, .20, .26, .16], [-1.30, -.17, .06, .12, .12, .17, .10], [-2.10, -.23, .02, .025, .015, .025, .015]]
	var e := {"p": Vector3(0, .34, -.55) * r, "d": Vector3(1, .10, -.42), "r": .27 * r, "iris": Color(.25, .14, .09), "pup": [.46, .46], "lid": hc.darkened(.15), "rim": DARK, "long": 1.0, "curve": .19}
	var lid := .13
	var tip := bc.darkened(.35)
	var face := func(_p: Vector3, z: int, _i: int) -> Color: return hc.darkened(.08) if z == 0 else hc
	match kind:
		"flamingo":
			up = [[-.80, -.02, .30, .22, .22, .34, .28], [-1.70, -.16, .27, .17, .19, .34, .28], [-2.38, -.72, .24, .15, .15, .28, .22], [-2.56, -1.55, .07, .05, .05, .09, .07]]
			lo = [[-.78, -.22, .14, .22, .22, .30, .20], [-1.58, -.40, .16, .26, .22, .33, .20], [-2.18, -.90, .14, .20, .15, .25, .14], [-2.45, -1.48, .06, .05, .04, .07, .04]]
			e.merge({"iris": Color(.98, .86, .36), "white": Color(.70, .50, .14), "lid": Color(.96, .60, .62), "rim": Color(.80, .38, .42), "r": .24 * r}, true)
		"ostrich":
			skull = [[.75, .06, .50, .52, .42, .54, .42], [.30, .22, .70, .66, .60, .76, .58], [-.30, .24, .70, .64, .60, .80, .60], [-.85, .06, .46, .46, .40, .58, .46], [-1.20, -.06, .26, .28, .24, .38, .32]]
			up = [[-.80, -.04, .30, .20, .26, .42, .34], [-1.40, -.16, .20, .10, .20, .36, .30], [-2.00, -.32, .07, .05, .12, .20, .16]]
			lo = [[-.70, -.24, .10, .20, .26, .36, .24], [-1.35, -.30, .06, .12, .18, .30, .20], [-1.90, -.38, .03, .04, .10, .16, .12]]
			e.merge({"p": Vector3(0, .36, -.36) * r, "r": .33 * r, "iris": Color(.38, .22, .12), "lid": Color(.80, .62, .54), "rim": Color(.24, .17, .15), "lash": true}, true)
			lid = .25
			tip = bc.darkened(.15)
		"vulture":
			up = [[-.85, .06, .42, .26, .24, .38, .30], [-1.45, .06, .36, .18, .16, .27, .20], [-1.92, -.10, .26, .14, .10, .17, .13], [-2.06, -.52, .07, .05, .03, .06, .04]]
			lo = [[-.75, -.22, .12, .24, .22, .30, .20], [-1.35, -.22, .08, .16, .14, .20, .12], [-1.78, -.28, .03, .05, .05, .07, .05]]
			e.merge({"iris": Color(.55, .36, .18), "lid": Color(.74, .56, .50), "rim": Color(.34, .24, .24), "r": .25 * r}, true)
			lid = .26
			face = func(p: Vector3, z: int, i: int) -> Color:
				return Color(.62, .56, .60) if p.z < -.55 * r and z > 1 else (nc.darkened(.10) if (z + i) % 3 == 0 else nc)
		"egret":
			up = [[-.90, .02, .28, .16, .17, .28, .22], [-1.50, -.05, .20, .10, .11, .20, .15], [-3.05, -.26, .03, .025, .02, .03, .025]]
			lo = [[-.80, -.14, .10, .20, .18, .25, .15], [-1.50, -.18, .06, .12, .11, .16, .09], [-2.90, -.29, .02, .02, .015, .02, .015]]
			e.merge({"iris": Color(.98, .84, .30), "white": Color(.60, .44, .10), "lid": Color(.93, .82, .45), "rim": Color(.62, .50, .18), "r": .29 * r}, true)
			tip = bc
			face = func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.80 * r:
					return Color(.94, .78, .30)
				return Color(.95, .72, .42) if z == 0 else WHITE
		"crane":
			e.merge({"iris": Color(.74, .86, .94), "white": Color(.30, .40, .48), "lid": Color(.80, .80, .80), "rim": Color(.09, .08, .09)}, true)
			face = func(p: Vector3, z: int, _i: int) -> Color:
				if (z == 2 or z == 3) and p.z > -.55 * r:
					return Color(.95, .93, .91)
				return Color(.11, .10, .12)
		"guinea":
			up = [[-.80, .02, .34, .20, .24, .36, .28], [-1.35, -.04, .26, .12, .14, .24, .18], [-1.82, -.30, .06, .04, .04, .06, .05]]
			lo = [[-.72, -.20, .10, .20, .20, .28, .18], [-1.25, -.22, .06, .12, .11, .17, .10], [-1.65, -.30, .02, .03, .03, .04, .03]]
			e.merge({"lid": Color(.48, .74, .90), "rim": Color(.12, .16, .24), "r": .28 * r}, true)
			face = func(_p: Vector3, z: int, _i: int) -> Color: return [Color(.30, .24, .26), Color(.24, .44, .66), nc, nc.lightened(.16), nc, nc][z]
		"roller":
			up = [[-.85, .02, .34, .20, .22, .34, .26], [-1.35, .0, .26, .13, .14, .25, .19], [-2.05, -.22, .05, .04, .03, .05, .04]]
			lo = [[-.78, -.18, .10, .20, .20, .27, .17], [-1.35, -.18, .06, .13, .12, .18, .11], [-1.95, -.24, .02, .03, .02, .03, .02]]
			e.merge({"lid": Color(.30, .62, .62), "rim": Color(.09, .12, .16), "r": .27 * r}, true)
			face = func(p: Vector3, z: int, _i: int) -> Color:
				if p.z < -.85 * r and z > 1:
					return Color(.86, .82, .80)
				return [Color(.22, .62, .58), Color(.30, .74, .72), Color(.44, .84, .80), Color(.72, .74, .86), Color(.80, .66, .86), Color(.82, .70, .88)][z]
	form(h, sc.call(skull), 1, face)
	var bk: Array = sc.call(up)
	var n := bk.size() - 1
	form(h, bk, 2, func(_p: Vector3, z: int, i: int) -> Color:
		var c := bc if kind != "flamingo" or i > 1 else Color(.96, .74, .70)
		if kind == "flamingo" and i >= 4:
			c = DARK
		elif i >= n * 2 - 1:
			c = tip
		return c.lightened(.08) if z == 0 else (c.darkened(.18) if z == 5 else c))
	var f := fine(parts, "Head")
	# Unterschnabel öffnet sich beim Picken und Rufen
	var jv := Vector3(0, float(lo[0][1]), float(lo[0][0])) * r
	var j := part(parts, "Jaw", "Head", jv)
	j.xf.origin = -jv
	form(j, sc.call(lo), 1, func(_p: Vector3, z: int, i: int) -> Color:
		if z == 0:
			return Color(.80, .46, .42)
		return DARK if kind == "flamingo" and i >= 2 else bc.darkened(.10))
	var lk := part(parts, "Lids", "Head", Vector3.ZERO)
	parts[-1]["close"] = true
	var top := eye(h, f, lk, 0.0, e)
	for i in lk.v.size():
		lk.v[i].y -= top
	parts[-1]["at"] = Vector3(0, top, 0)
	# Nasenloch
	patch(f, h, Vector3(.01, .02, -1.42) * r, Vector3(1, .35, 0), .085 * r, .028 * r, .15, bc.darkened(.60), 6, .02 * r)
	match kind:
		"crane":
			# Goldene Strahlenkrone
			for i in 22:
				var a := (i % 11 - 5) * 0.21
				var back := .25 + .50 * float(i / 11)
				var d := Vector3(sin(a), cos(a), back).normalized()
				var a0 := Vector3(sin(a) * r * .25, r * .80, r * (.15 + .15 * (i / 11)))
				h.cyl(a0, a0 + d * r * (2.1 - .25 * (i % 2)), .0018, .0042, Color(1.0, 0.84, 0.36).darkened(.08 * (i % 3)), 3)
			h.blob(Vector3(0, r * .78, -r * .55), Vector3(r * .42, r * .26, r * .50), Color(.08, .07, .09), 8, 4, 0.0)
			h.blob(Vector3(0, -r * .85, -r * .45), Vector3(r * .20, r * .42, r * .22), Color(0.86, 0.16, 0.14), 6, 4, 0.0)
			patch(f, h, Vector3(.01, .40, .05) * r, Vector3(1, .25, 0), .26 * r, .11 * r, .1, Color(.84, .20, .18), 7, .03 * r)
		"egret":
			for i in 4:
				lock(h, Vector3((i % 2 - .5) * .3, .76 - .06 * i, -.35 + .28 * i) * r, Vector3((i % 2 - .5) * .25, -.10 + .1 * i, 1).normalized(), Vector3(0, 1, 0), r * 1.15, r * .62, Color(.95, .70, .38).lightened(.06 * (i % 2)))
		"guinea":
			curve_horn(h, [Vector3(0, .62, -.10) * r, Vector3(0, 1.30, .06) * r, Vector3(0, 1.85, .40) * r], .36 * r, .10 * r, 4, Color(.72, .48, .30), Color(.84, .66, .44), 0.0, 7)
			for sx: float in [-1.0, 1.0]:
				lock(h, Vector3(sx * .40, -.35, -.72) * r, Vector3(sx * .30, -1, -.05).normalized(), Vector3(sx, 0, 0), r * .72, r * .42, Color(.88, .20, .18))
		"ostrich":
			# Schütterer Flaum auf dem Scheitel
			for i in 9:
				lock(h, Vector3((i % 3 - 1) * .34, .84 - .10 * absf(i % 3 - 1), -.42 + (i / 3) * .42) * r, Vector3((i % 3 - 1) * .55, 1, .75).normalized(), Vector3(0, .3, -1), r * .40, r * .08, Color(.30, .25, .23))
			patch(f, h, Vector3(.01, .22, .40) * r, Vector3(1, 0, .1), .13 * r, .17 * r, 0.0, nc.darkened(.35), 7, .015 * r)
		"roller":
			stroke(f, h, [Vector3(0, .12, -.92) * r, Vector3(0, .26, -.62) * r], Vector3(1, .1, -.3), .13 * r, Color(.10, .14, .18), false)
			stroke(f, h, [Vector3(0, .32, -.30) * r, Vector3(0, .30, .05) * r, Vector3(0, .22, .35) * r], Vector3(1, .1, 0), .15 * r, Color(.10, .14, .18))
		"vulture":
			stroke(f, h, [Vector3(0, .02, -.75) * r, Vector3(0, -.06, -.40) * r, Vector3(0, -.02, -.05) * r], Vector3(1, 0, -.1), .06 * r, nc.darkened(.28))
			stroke(f, h, [Vector3(0, .62, -.70) * r, Vector3(0, .68, -.40) * r, Vector3(0, .58, -.10) * r], Vector3(1, .5, -.1), .06 * r, nc.darkened(.22))
	return lid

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
	var hf := fine(parts, "Head")
	var lk := part(parts, "Lids", "Head", Vector3.ZERO)
	parts[-1]["close"] = true
	lk.xf.origin = h.xf.origin
	var top := eye(h, hf, lk, 0.0, {"p": Vector3(.115, .452, -1.045), "d": Vector3(.86, .30, -.42), "r": .030, "iris": Color(.90, .76, .24), "white": Color(.48, .42, .12), "pup": [.13, .62], "lid": col.lightened(.04), "rim": Color(.14, .15, .08), "deep": .2})
	for i in lk.v.size():
		lk.v[i].y -= top + h.xf.origin.y
	parts[-1]["at"] = Vector3(0, top + h.xf.origin.y, 0)
	patch(hf, h, Vector3(.045, .345, -1.755), Vector3(.25, 1, -.35), .013, .008, .6, PIT, 6, .003)
	# Lippenlinie über den Zähnen und Schuppen auf der Schnauze
	stroke(hf, h, [Vector3(0, .285, -.96), Vector3(0, .272, -1.12), Vector3(0, .262, -1.30), Vector3(0, .262, -1.50), Vector3(0, .270, -1.68)], Vector3(1, 0, 0), .014, col.darkened(.35))
	for i in 5:
		for sx: float in [-1.0, 1.0]:
			var at: Vector3 = hit(h, Vector3(sx * (.050 - .004 * i), .30, -1.18 - i * .095), Vector3.UP)[0]
			hf.frustum(at - Vector3(0, .006, 0), Vector2(.045, .060), Vector2(.012, .020), .018, col.darkened(.12), Vector2(0, .012))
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
	return {"type": "croc", "parts": parts, "scale": 1.0, "near": 110.0, "lid": .34, "leg": .3, "mid": mid.y}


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
	var dark := Color(.24, .16, .13)
	form(h, [[.046, .036, .030, .034, .022, .032, .026], [.024, .036, .048, .046, .038, .050, .040], [-.012, .034, .053, .046, .040, .055, .043], [-.044, .024, .040, .034, .028, .043, .033], [-.070, .012, .022, .018, .014, .024, .020], [-.094, .008, .013, .010, .008, .013, .011]], 2,
		func(p: Vector3, z: int, _i: int) -> Color:
			if p.z < -.062:
				return CREAM if z > 1 else Color(.72, .56, .40)
			return [col.darkened(.12), col.darkened(.04), col.lightened(.05), CREAM.lerp(col, .35), CREAM, CREAM][z])
	h.blob(Vector3(0, .012, -.100), Vector3(.0105, .0085, .0085), DARK, 7, 4, 0.0)
	# Die dunklen Augenringe machen das Erdmännchen aus
	patch(h, h, Vector3(.012, .044, -.034), Vector3(.72, .15, -.70), .0185, .0150, -.35, dark, 8, .0015)
	for sx: float in [-1.0, 1.0]:
		var at: Vector3 = hit(h, Vector3(0, .042, .012), Vector3(sx, .05, 0))[0]
		h.blob(at, Vector3(.007, .016, .014), dark, 7, 4, 0.0)
	var hf := fine(parts, "Head")
	var lk := part(parts, "Lids", "Head", Vector3.ZERO)
	parts[-1]["close"] = true
	var top := eye(h, hf, lk, 0.0, {"p": Vector3(.012, .045, -.036), "d": Vector3(.72, .15, -.70), "r": .0088, "iris": Color(.42, .24, .12), "pup": [.50, .44], "lid": Color(.34, .24, .18), "rim": dark.darkened(.4)})
	for i in lk.v.size():
		lk.v[i].y -= top
	parts[-1]["at"] = Vector3(0, top, 0)
	stroke(hf, h, [Vector3(0, .003, -.060), Vector3(0, .000, -.076), Vector3(0, .001, -.090)], Vector3(1, -.2, 0), .0028, dark)
	for i in 2:
		var sx := i * 2.0 - 1.0
		var a := part(parts, "Arm%d" % i, "Body", Vector3(sx * .056, .265, -.012) - mid)
		a.tube([Vector3.ZERO, Vector3(sx * .010, -.060, -.022), Vector3(-sx * .022, -.085, -.066)] as Array[Vector3], .0135, col.darkened(0.05), 6)
		a.blob(Vector3(-sx * .024, -.088, -.070), Vector3(.013, .010, .015), Color(0.35, 0.24, 0.18), 6, 4, 0.0)
		var af := fine(parts, "Arm%d" % i)
		for x: float in [-.006, 0.0, .006]:
			af.cyl(Vector3(-sx * .024 + x, -.092, -.080), Vector3(-sx * .024 + x, -.100, -.092), .0022, .0006, DARK, 4)
		b.blob(Vector3(sx * .062, .045, -.012), Vector3(.036, .046, .058), col, 7, 4, 0.0)
		b.blob(Vector3(sx * .060, .012, -.062), Vector3(.020, .013, .052), col.darkened(0.10), 7, 4, 0.0)
	var t := part(parts, "Tail", "Body", Vector3(0, .035, .07) - mid)
	loft(t, [[.0, .0, .020, .020], [.14, -.018, .014, .014], [.27, -.020, .009, .009]], 6, 3, func(p: Vector3, _u: float, _i: int, _s: int) -> Color: return DARK if p.z > .20 else col.darkened(0.08))
	return {"type": "meerkat", "parts": parts, "scale": 1.3, "near": 60.0, "close": 25.0, "lid": .22, "leg": .1, "mid": mid.y}
