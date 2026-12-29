class_name Faces
extends RefCounted
## Köpfe für Folk: Schädel als Höhenfläche mit Augenhöhlen, Wangen und Kinn, dazu Nase, Augen,
## Lippen, Haare. Höhen (y) gelten im Körpermaß, vorne ist -Z.

const PIVOT := Vector3(0, 1.47, 0)
const TOP := 1.740
## Querschnitte von oben nach unten: Höhe, vorn, hinten, halbe Breite
const ROWS: Array[Vector4] = [
	Vector4(1.740, .012, .012, 0.0), Vector4(1.735, -.024, .048, .036), Vector4(1.722, -.060, .082, .063),
	Vector4(1.702, -.084, .102, .0800), Vector4(1.678, -.098, .112, .0890), Vector4(1.652, -.1050, .115, .0925),
	Vector4(1.630, -.1050, .112, .0922), Vector4(1.610, -.1020, .104, .0908), Vector4(1.590, -.1005, .092, .0885),
	Vector4(1.570, -.1010, .076, .0845), Vector4(1.550, -.1015, .058, .0775), Vector4(1.530, -.0995, .040, .0675),
	Vector4(1.512, -.0960, .020, .0545), Vector4(1.500, -.0890, -.004, .0390), Vector4(1.494, -.058, -.058, 0.0)]
## Winkel der Spalten ab Gesichtsmitte, vorn dichter
const COLS: Array[float] = [0.0, .10, .20, .33, .50, .72, .98, 1.28, 1.65, 2.10, 2.60, PI]
const LEVELS: Array[float] = [1.740, 1.733, 1.718, 1.698, 1.676, 1.656, 1.641, 1.629, 1.618, 1.607, 1.594, 1.580, 1.566, 1.553, 1.541, 1.530, 1.519, 1.508, 1.499, 1.494]
const HCOLS: Array[float] = [0.0, .22, .46, .70, .90, 1.10, 1.30, 1.50, 1.75, 2.10, 2.50, 2.85, PI]
## Haaransatz: Winkel, Höhe
const LINE: Array[Vector2] = [Vector2(0, 1.694), Vector2(.46, 1.692), Vector2(.75, 1.676), Vector2(1.0, 1.655), Vector2(1.10, 1.624), Vector2(1.30, 1.617), Vector2(1.5, 1.640), Vector2(1.75, 1.624), Vector2(2.0, 1.575), Vector2(2.5, 1.556), Vector2(PI, 1.552)]
const LINE_OLD: Array[Vector2] = [Vector2(0, 1.722), Vector2(.35, 1.722), Vector2(.72, 1.708), Vector2(1.0, 1.666), Vector2(1.10, 1.628), Vector2(1.30, 1.617), Vector2(1.5, 1.640), Vector2(1.75, 1.624), Vector2(2.0, 1.575), Vector2(2.5, 1.556), Vector2(PI, 1.552)]
const SCARF: Array[Vector2] = [Vector2(0, 1.686), Vector2(.5, 1.683), Vector2(.9, 1.664), Vector2(1.3, 1.640), Vector2(1.75, 1.622), Vector2(2.2, 1.585), Vector2(PI, 1.560)]
const CAP: Array[Vector2] = [Vector2(0, 1.678), Vector2(1.0, 1.668), Vector2(1.5, 1.655), Vector2(2.2, 1.640), Vector2(PI, 1.632)]


## Maße eines Gesichts, je Rolle und Aussehen fest ausgewürfelt
static func traits(role: String, i: int, fem: bool, old: bool, kid: bool, fair: bool) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = 7717 + i * 131 + role.length() * 977 + role.unicode_at(0) * 31
	var f := {
		"w": g.randf_range(.93, 1.03), "jaw": g.randf_range(.90, 1.0) if fem else g.randf_range(.98, 1.13),
		"chin": g.randf_range(.3, .9) if fem else g.randf_range(.7, 1.6), "cheek": g.randf_range(.5, 1.2),
		"ridge": .2 if fem else g.randf_range(.6, 1.4),
		"nw": g.randf_range(.0135, .0170) if fair else g.randf_range(.0165, .0200), "nh": g.randf_range(.021, .028) if fair else g.randf_range(.018, .024),
		"nl": g.randf_range(-.003, .003), "lw": g.randf_range(.0215, .0265), "lf": g.randf_range(.72, .95) if fair else g.randf_range(.98, 1.22),
		"es": g.randf_range(.95, 1.08), "ed": g.randf_range(.0345, .0385), "ey": 1.617, "tilt": g.randf_range(-.02, .09),
		"my": 1.5485 + g.randf_range(-.002, .002), "smile": g.randf_range(.8, 1.3), "arch": g.randf_range(.6, 1.3), "bw": .0030 if fem else g.randf_range(.0038, .0050),
		"age": 1.0 if old else 0.0, "kid": kid}
	if fem:
		f.nw *= .93
		f.es *= 1.06
		f.arch += .3
	if old:
		f.cheek *= .35
		f.jaw *= .97
	if kid:
		f.merge({"w": g.randf_range(.98, 1.04), "jaw": g.randf_range(1.0, 1.06), "chin": .2, "cheek": g.randf_range(1.5, 2.1), "ridge": 0.0, "nw": f.nw * .82, "nh": f.nh * .68,
			"es": g.randf_range(1.20, 1.30), "ey": 1.607, "nl": .001, "lw": f.lw * .88, "bw": .0028, "smile": 1.4}, true)
	f["ny"] = 1.5745 + float(f.nl)
	return f


static func _g(x: float) -> float:
	return exp(-x * x)


## Querschnitt auf Höhe y: vorn, hinten, halbe Breite
static func _row(f: Dictionary, y: float) -> Vector3:
	var i := 0
	while i < ROWS.size() - 2 and ROWS[i + 1].x > y:
		i += 1
	var q := ROWS[i].lerp(ROWS[i + 1], clampf((ROWS[i].x - y) / (ROWS[i].x - ROWS[i + 1].x), 0.0, 1.0))
	var w := q.w * float(f.w) * lerpf(1.0, f.jaw, smoothstep(1.590, 1.530, y))
	if q.w > 0.03:
		w += .0045 * float(f.cheek) * _g((y - 1.574) / .020)
	return Vector3(q.y, q.z, w)


static func _dent(f: Dictionary, x: float, y: float) -> float:
	var ax := absf(x)
	var ey: float = f.ey
	var my: float = f.my
	var z := .0085 * _g((ax - float(f.ed)) / .021) * _g((y - ey) / .0135)
	z -= .0032 * float(f.ridge) * _g((ax - .026) / .030) * _g((y - ey - .021) / .009)
	z -= .0042 * minf(f.cheek, 1.3) * _g((ax - .050) / .020) * _g((y - float(f.ny) - .008) / .018)
	z -= .0055 * _g(x / .027) * _g((y - my) / .018)
	z -= .0050 * float(f.chin) * _g(x / .020) * _g((y - 1.508) / .011)
	z += .0030 * _g(x / .017) * _g((y - my + .020) / .006)
	return z


static func _surf(f: Dictionary, q: Vector3, a: float, y: float) -> Vector3:
	var cz := q.x * .45 + q.y * .55
	var c := cos(a)
	var e := .84 if c > 0.0 else 1.0
	var x := signf(a) * q.z * pow(absf(sin(a)), e)
	if c > 0.0:
		return Vector3(x, y, cz - (cz - q.x) * pow(c, e) + _dent(f, x, y) * smoothstep(0.0, .35, c))
	return Vector3(x, y, cz - c * (q.y - cz))


## Punkt auf der Haut zu Gesichtskoordinaten, lift = Abstand nach außen
static func on(f: Dictionary, x: float, y: float, lift := 0.0) -> Vector3:
	var q := _row(f, y)
	var s := pow(clampf(absf(x) / maxf(q.z, .001), 0.0, .995), 1.0 / .84)
	var p := _surf(f, q, asin(s) * (1.0 if x >= 0.0 else -1.0), y)
	return p + Vector3(p.x * 4.0 * s, 0, -1).normalized() * lift


static func _line(l: Array[Vector2], a: float) -> float:
	a = absf(a)
	for i in l.size() - 1:
		if a <= l[i + 1].x:
			return lerpf(l[i].y, l[i + 1].y, (a - l[i].x) / (l[i + 1].x - l[i].x))
	return l[-1].y


## Schädel; was unter Haar oder Tuch liegt (cover), entfällt
static func _skull(k: MeshKit, f: Dictionary, cover: Array[Vector2], paint: Callable) -> void:
	var g: Array = []
	for y in LEVELS:
		var q := _row(f, y)
		var r: Array[Vector3] = []
		for a in COLS:
			r.append(_surf(f, q, a, y))
		g.append(r)
	var m := Vector3(0, 1.61, .005)
	for c in COLS.size() - 1:
		# Am Hinterkopf reicht jede zweite Reihe
		var st := 1 if c < 8 else 2
		var i := 0
		while i < LEVELS.size() - 1:
			var j := mini(i + st, LEVELS.size() - 1)
			if cover.is_empty() or LEVELS[j] < maxf(_line(cover, COLS[c]), _line(cover, COLS[c + 1])) + .012:
				var p: Array[Vector3] = [g[i][c], g[i][c + 1], g[j][c + 1], g[j][c]]
				var col: Color = paint.call((p[0] + p[1] + p[2] + p[3]) * .25)
				var h := Vector3(-1, 1, 1)
				if c == 8 and j - i == 2:
					# Übergang von feinen zu groben Reihen ohne Spalt
					var e: Vector3 = g[i + 1][c]
					for x: Vector3 in [Vector3.ONE, h]:
						k.tri(p[0] * x, p[1] * x, e * x, col, m)
						k.tri(e * x, p[1] * x, p[2] * x, col, m)
						k.tri(e * x, p[2] * x, p[3] * x, col, m)
				else:
					k.quad(p[0], p[1], p[2], p[3], col, m)
					k.quad(p[0] * h, p[1] * h, p[2] * h, p[3] * h, col, m)
			i = j


## Haar, Tuch oder Kappe: Schale über dem Schädel ab der Linie; fold hebt jede zweite Spalte
static func shell(k: MeshKit, f: Dictionary, l: Array[Vector2], th: float, paint: Callable, edge := .25, fold := 0.0, rows := 5, rough := 0.0) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var m := Vector3(0, 1.62, .010)
	for sx: float in [-1.0, 1.0]:
		var pts: Array = []
		for c in HCOLS.size():
			var a := HCOLS[c]
			var y0 := _line(l, a)
			var col: Array[Vector3] = []
			for r in rows + 1:
				var t := float(r) / rows
				var y := lerpf(y0, TOP, sin(t * PI * .5))
				var p := _surf(f, _row(f, y), a, y)
				var h := th * (edge if r == 0 else 1.0) + (fold if c % 2 == 1 and r < rows else 0.0) + (.003 if r == 0 and a > 1.7 else 0.0)
				if r > 0 and r < rows and c > 0 and c < HCOLS.size() - 1:
					h += g.randf_range(-rough, rough)
				p += (p - m).normalized() * h
				p.x *= sx
				col.append(p)
			pts.append(col)
		for c in HCOLS.size() - 1:
			# Unterkante schließt an die Haut an
			var e: Array[Vector3] = []
			for q: int in [c, c + 1]:
				var y := _line(l, HCOLS[q])
				var w := _surf(f, _row(f, y), HCOLS[q], y)
				e.append(Vector3((w.x) * sx * .97, y + .001, .010 + (w.z - .010) * .97))
			k.quad_n(e[0], e[1], pts[c + 1][0], pts[c][0], (paint.call(c, 0, sx) as Color).darkened(.12), Vector3(0, -1, 0))
			for r in rows:
				k.quad(pts[c][r], pts[c + 1][r], pts[c + 1][r + 1], pts[c][r + 1], paint.call(c, r, sx), m)


## Streifen auf der Haut; Punkte: x, y, halbe Höhe. thick = mit Kanten (Brauen, Bart)
static func stripe(k: MeshKit, f: Dictionary, pts: Array[Vector3], lift: float, col: Color, thick := false) -> void:
	var u: Array[Vector3] = []
	var d: Array[Vector3] = []
	var ub: Array[Vector3] = []
	var db: Array[Vector3] = []
	for p in pts:
		u.append(on(f, p.x, p.y + p.z * .8, lift))
		d.append(on(f, p.x, p.y - p.z * .8, lift))
		ub.append(on(f, p.x, p.y + p.z, -.001))
		db.append(on(f, p.x, p.y - p.z, -.001))
	for i in pts.size() - 1:
		var o := Vector3((u[i].x + u[i + 1].x) * 4.0, 0, -1)
		k.quad_n(u[i], u[i + 1], d[i + 1], d[i], col, o)
		if thick:
			k.quad_n(ub[i], ub[i + 1], u[i + 1], u[i], col, Vector3(0, 1, -.3))
			k.quad_n(db[i], db[i + 1], d[i + 1], d[i], col, Vector3(0, -1, -.3))


static func _nose(k: MeshKit, f: Dictionary, col: Color) -> void:
	var ey: float = f.ey
	var ny: float = f.ny
	var nw: float = f.nw
	var nh: float = f.nh
	var xs: Array[float] = [-1.0, -.74, -.30, .30, .74, 1.0]
	var zs: Array[float] = [-.04, .50, .96, .96, .50, -.04]
	var rows: Array = [[ey + .010, .0085, .0015], [ey - .008, .0095, nh * .42], [ny + .016, nw * .74, nh * .82], [ny + .007, nw * .98, nh], [ny - .0005, nw * .92, nh * .74], [ny - .0045, nw * .62, -.001]]
	var pts: Array = []
	for r: Array in rows:
		var row: Array[Vector3] = []
		for j in 6:
			var x: float = xs[j] * float(r[1])
			row.append(on(f, x, r[0]) - Vector3(0, 0, float(r[2]) * zs[j]))
		pts.append(row)
	for r in 5:
		for j in 5:
			var c := col
			if r == 4:
				c = col.darkened(.50 if j in [1, 3] else .16)
			elif j in [0, 4]:
				# Flanken abgesetzt, damit die Nase auch ohne Sonne lesbar bleibt
				c = col.darkened(.15 if r == 3 else .11)
			elif j == 2:
				c = col.lightened(.045)
			var o := Vector3((j - 2) * .5, -.2 if r < 4 else -1.2, -1)
			k.quad_n(pts[r][j], pts[r][j + 1], pts[r + 1][j + 1], pts[r + 1][j], c, o)


## Punkt auf dem flachen Augapfel: t = -1..1 von innen nach außen, el = Höhe als Bruchteil des Radius
static func _eye(o: Vector3, r: float, t: float, el: float, lift: float) -> Vector3:
	var x := t * .86
	var d := 1.0 - x * x - el * el
	return o + Vector3(x * r, el * r, -sqrt(maxf(d, 0.0)) * r * .55 - lift)


static func _lid(t: float, top: bool, tilt: float) -> float:
	var a := maxf(1.0 - pow(absf(t), 2.3), 0.0)
	return (a * .40 if top else -a * .40) + t * tilt


static func _eyes(k: MeshKit, gaze: MeshKit, lids: MeshKit, f: Dictionary, skin: Color, iris: Color, lash: Color) -> void:
	var r := .0182 * float(f.es)
	var lc := skin.darkened(.05) if skin.get_luminance() > .45 else skin.lightened(.07)
	var ts: Array[float] = [-1.14, -1.0, -.62, -.22, .22, .62, 1.0, 1.14]
	for sx: float in [-1.0, 1.0]:
		var s := on(f, sx * float(f.ed), f.ey)
		var o := Vector3(s.x, s.y, s.z + r * .55 - .0050)
		var tilt: float = f.tilt
		var out := Vector3(0, 0, -1)
		for i in ts.size() - 1:
			var a := ts[i]
			var b := ts[i + 1]
			var ta := a * sx
			var tb := b * sx
			var ua := _lid(clampf(a, -1, 1), true, tilt)
			var ub := _lid(clampf(b, -1, 1), true, tilt)
			var da := _lid(clampf(a, -1, 1), false, tilt)
			var db := _lid(clampf(b, -1, 1), false, tilt)
			# Augapfel nur im Lidspalt
			if i > 0 and i < 6:
				var white := Color(.90, .88, .84) if i in [2, 3, 4] else Color(.80, .76, .72)
				k.quad_n(_eye(o, r, ta, ua + .08, 0), _eye(o, r, tb, ub + .08, 0), _eye(o, r, tb, 0, 0), _eye(o, r, ta, 0, 0), white.darkened(.10), out)
				k.quad_n(_eye(o, r, ta, da - .08, 0), _eye(o, r, tb, db - .08, 0), _eye(o, r, tb, 0, 0), _eye(o, r, ta, 0, 0), white, out)
				# Wimpernkante
				k.quad_n(_eye(o, r, ta, ua + .10, .0058), _eye(o, r, tb, ub + .10, .0058), _eye(o, r, tb, ub - .02, .0050), _eye(o, r, ta, ua - .02, .0050), lash, out)
			for e: Array in [[ua + .09, .62, true], [.62, .95, true], [da, -.80, false]]:
				var up: bool = e[2]
				var a0: float = e[0] if up == false or e[0] == .62 else ua + .09
				var b0: float = e[0] if e[0] == .62 else (ub + .09 if up else db)
				var l0 := .0052 if up else .0034
				var l1 := (.0042 if e[0] != .62 else -.004) if up else -.0035
				var c := lc if up else skin.lerp(lc, .5)
				if e[0] == .62:
					c = skin.darkened(.10)
				k.quad_n(_eye(o, r, ta, a0, l0 if e[0] != .62 else .0042), _eye(o, r, tb, b0, l0 if e[0] != .62 else .0042), _eye(o, r, tb, e[1], l1), _eye(o, r, ta, e[1], l1), c, out + Vector3(0, .4 if up else -.4, 0))
			if i > 0 and i < 6:
				var ma := lerpf(ua, da, .82)
				var mb := lerpf(ub, db, .82)
				lids.quad_n(_eye(o, r, ta * 1.05, ua + .12, .0064), _eye(o, r, tb * 1.05, ub + .12, .0064), _eye(o, r, tb * 1.05, mb, .0070), _eye(o, r, ta * 1.05, ma, .0070), lc, out)
				lids.quad_n(_eye(o, r, tb * 1.05, mb, .0070), _eye(o, r, ta * 1.05, ma, .0070), _eye(o, r, ta * 1.05, da - .06, .0056), _eye(o, r, tb * 1.05, db - .06, .0056), lash, out)
		# Iris, Pupille, Glanzpunkt
		var ir := .0074 * float(f.es)
		var c := o + Vector3(0, .0004, 0)
		for l: Array in [[ir, .0006, iris], [ir * .52, .0011, Color(.05, .04, .04)]]:
			var rr: float = l[0]
			var z0 := -r * .55 - float(l[1])
			var z1 := -sqrt(r * r - rr * rr) * .55 - float(l[1])
			for i in 8:
				var a := TAU * i / 8.0
				var b := TAU * (i + 1) / 8.0
				gaze.tri_n(c + Vector3(0, 0, z0), c + Vector3(cos(a) * rr, sin(a) * rr, z1), c + Vector3(cos(b) * rr, sin(b) * rr, z1), l[2], out)
		var h := c + Vector3(-.0024, .0028, -r * .55 - .0013)
		var hs := .0017 * float(f.es)
		gaze.quad_n(h + Vector3(-hs, 0, 0), h + Vector3(0, hs, 0), h + Vector3(hs, 0, 0), h + Vector3(0, -hs, 0), Color.WHITE, out)


static func _lips(k: MeshKit, f: Dictionary, skin: Color) -> void:
	var lip := lip_color(skin)
	var lw: float = f.lw
	var lf: float = f.lf
	var my: float = f.my
	var ts: Array[float] = [-1.0, -.66, -.28, 0.0, .28, .66, 1.0]
	var g: Array = []
	for t in ts:
		var x := t * lw
		var a := sqrt(maxf(1.0 - t * t, 0.0))
		var ym := my + .0042 * float(f.smile) * t * t - .0006
		var bow := .0010 if absf(t) > .2 and absf(t) < .4 else (-.0004 if t == 0.0 else 0.0)
		var up := (.0072 * a + bow) * lf
		var dn := .0092 * pow(a, 1.2) * lf
		g.append([on(f, x, ym + up, .0002), on(f, x, ym + up * .42, .0002 + .0062 * a * lf), on(f, x, ym + .0008, .0010 + .0026 * a), on(f, x, ym - .0010, .0010 + .0024 * a), on(f, x, ym - dn * .45, .0002 + .0068 * a * lf), on(f, x, ym - dn, .0002)])
	var cols: Array[Color] = [lip.darkened(.06), lip.darkened(.16), lip.darkened(.62), lip.lightened(.09), lip]
	for i in ts.size() - 1:
		for r in 5:
			k.quad_n(g[i][r], g[i + 1][r], g[i + 1][r + 1], g[i][r + 1], cols[r], Vector3(0, [.5, -.5, 0.0, .5, -.5][r], -1))


## Offener Mund, hängt an der Oberkante
static func _open(k: MeshKit, f: Dictionary, skin: Color) -> void:
	var lip := lip_color(skin)
	var lw: float = float(f.lw) * .92
	var lf: float = f.lf
	var top: float = float(f.my) + .0065 * lf
	var hh := .0092 + .003 * lf
	var c := Vector2(0, top - hh)
	var n := 12
	var mid := on(f, 0, c.y, .0012)
	for i in n:
		var p: Array = []
		for q: int in [i, i + 1]:
			var a := TAU * q / n
			var d := Vector2(cos(a), sin(a))
			var d2 := Vector2(signf(d.x) * pow(absf(d.x), .8), d.y)
			var ou := c + d2 * Vector2(lw, hh)
			var inn := c + d2 * Vector2(lw - .0050, hh - .0052 * lf)
			p.append([on(f, ou.x, ou.y, .0002), on(f, lerpf(ou.x, inn.x, .55), lerpf(ou.y, inn.y, .55), .0050), on(f, inn.x, inn.y, .0014)])
		k.quad_n(p[0][0], p[1][0], p[1][1], p[0][1], lip if i >= n / 2 else lip.darkened(.08), Vector3(0, 0, -1))
		k.quad_n(p[0][1], p[1][1], p[1][2], p[0][2], lip.darkened(.20), Vector3(0, 0, -1))
		k.tri_n(mid, p[0][2], p[1][2], Color(.16, .05, .05), Vector3(0, 0, -1))
	# Obere Zähne, Zunge
	var ty := top - .0056 * lf
	for t: Array in [[-.011, -.0036], [-.0036, .0036], [.0036, .011]]:
		var x0: float = t[0]
		var x1: float = t[1]
		k.quad_n(on(f, x0, ty - .0004, .0026), on(f, x1, ty - .0004, .0026), on(f, x1 * .92, ty - .0048, .0024), on(f, x0 * .92, ty - .0048, .0024), Color(.90, .87, .80), Vector3(0, 0, -1))
	var by := top - hh * 2.0 + .0060 * lf
	k.quad_n(on(f, -.008, by, .0020), on(f, .008, by, .0020), on(f, .006, by + .0050, .0022), on(f, -.006, by + .0050, .0022), Color(.52, .22, .20), Vector3(0, 0, -1))


static func lip_color(skin: Color) -> Color:
	return skin.lerp(Color(.66, .30, .27), .36) if skin.get_luminance() < .45 else skin.lerp(Color(.68, .26, .25), .48)


## Schläfe, Backe, Kinn: Vollbart als Schale bis unter das Kinn
static func _beard(k: MeshKit, f: Dictionary, col: Color, th: float, full: bool) -> void:
	var my: float = f.my
	var cs: Array[float] = [0.0, .14, .30, .48, .72, .98, 1.22, 1.42]
	var last := cs.size() if full else 4
	var pts: Array = []
	for c in last:
		var t := cs[c] / 1.42
		var y0 := my - .0165 + .070 * pow(t, 1.5) + (.012 if c >= 3 and full else 0.0)
		var y1 := lerpf(1.4975, 1.545, pow(t, 1.6))
		if full:
			# läuft vor dem Ohr schmal in die Kotelette aus
			var up := smoothstep(.62, 1.0, t)
			y0 += .034 * up
			y1 += .038 * up
		if not full:
			y0 = my - .0165 - .010 * pow(c / 3.0, 2.0)
			y1 = lerpf(1.4975, 1.512, c / 3.0)
		var row: Array[Vector3] = []
		for r in 5:
			var y := lerpf(y0, y1, r / 4.0)
			var p := _surf(f, _row(f, y), cs[c] + (.42 * t * t * r / 4.0 if full else 0.0), y)
			var h: float = th * [.12, .8, 1.0, 1.0, .7][r] * (1.0 if c < last - 1 else .15)
			row.append(p + (p - Vector3(0, 1.56, 0)).normalized() * h + Vector3(0, -th * .5 if r >= 3 and c < last - 1 else 0.0, 0))
		row.append(Vector3(row[4].x * .6, row[4].y + .010, lerpf(row[4].z, -.02, .5)))
		pts.append(row)
	for sx: float in [-1.0, 1.0]:
		var m := Vector3(sx, 1, 1)
		for c in last - 1:
			for r in 5:
				k.quad(pts[c][r] * m, pts[c + 1][r] * m, pts[c + 1][r + 1] * m, pts[c][r + 1] * m, col.lightened(.03 * ((c + r) % 2)), Vector3(0, 1.56, -.01))


static func _tache(k: MeshKit, f: Dictionary, col: Color, th: float) -> void:
	var y: float = (float(f.my) + .0072 * float(f.lf) + float(f.ny) - .004) * .5 + .0008
	for sx: float in [-1.0, 1.0]:
		stripe(k, f, [Vector3(sx * .001, y, .0030 * th), Vector3(sx * .013, y, .0038 * th), Vector3(sx * .024, y - .0042, .0026 * th), Vector3(sx * .029, y - .010, .0010)], .0042, col, true)


## Kompletter Kopf: legt Head, Gaze, Lids, Brows, Mouth, MouthOpen an und gibt Kopf und Maße zurück
static func build(parts: Array, body_at: Vector3, role: String, i: int, skin: Color, o: Dictionary) -> Dictionary:
	var fem: bool = o.fem
	var old: bool = o.old
	var kid: bool = o.kid
	var f := traits(role, i, fem, old, kid, o.fair)
	var h := Fauna.abs_part(parts, "Head", "Body", PIVOT, body_at)
	# Kopf sitzt tief auf dem Hals, bei Kindern noch tiefer
	var sink := Vector3(0, -.028 if kid else -.012, 0)
	h.xf.origin += sink
	h.jitter = .010
	var hair: Color = o.hair
	var stubble: float = o.get("stubble", 0.0)
	var ey: float = f.ey
	var my: float = f.my
	var warm := skin.lerp(Color(.80, .36, .28), .05 if skin.get_luminance() > .45 else .03)
	_skull(h, f, o.cover, func(p: Vector3) -> Color:
		var c := skin
		var ax := absf(p.x)
		if p.z < -.05:
			if absf(p.y - ey) < .013 and absf(ax - float(f.ed)) < .017:
				return skin.darkened(.14)
			if absf(p.y - 1.582) < .015 and absf(ax - .050) < .014:
				c = warm
			if absf(p.y - my + .019) < .005 and ax < .014:
				c = skin.darkened(.12)
			if p.y < 1.503:
				c = skin.darkened(.12)
		if stubble > 0.0 and p.z < .02 and p.y < my + .024 + ax * .32 - (.012 if ax < .030 else 0.0):
			c = c.lerp(hair, stubble * smoothstep(0.0, .026, my + .026 + ax * .32 - p.y) * smoothstep(.02, -.03, p.z))
		return c)
	_nose(h, f, skin.lightened(.025))
	Folk.fine(h, 0)
	# Grobe Kopfform für die Ferne
	var rough := MeshKit.new()
	rough.xf = h.xf
	rough.blob(Vector3(0, 1.620, .006), Vector3(.094, .122, .112), skin, 8, 5, 0.0)
	rough.blob(Vector3(0, 1.550, -.040), Vector3(.070, .060, .068), skin, 7, 4, 0.0)
	parts[-1]["far"] = rough
	var brow_col: Color = o.get("brow", hair)
	var lash := skin.darkened(.72) if skin.get_luminance() < .45 else Color(.24, .16, .13)
	var fine := h.v.size()
	if o.get("shades", false):
		_glasses(h, f, true)
	else:
		var gz := on(f, 0, ey)
		var gaze := Fauna.abs_part(parts, "Gaze", "Head", Vector3(0, ey, gz.z), PIVOT)
		parts[-1]["face"] = true
		var lids := Fauna.abs_part(parts, "Lids", "Head", Vector3(0, ey, gz.z), PIVOT)
		parts[-1]["face"] = true
		parts[-1]["hidden"] = true
		gaze.jitter = 0.0
		lids.jitter = .008
		_eyes(h, gaze, lids, f, skin, o.iris, lash)
		Folk.fine(gaze, 0)
		if o.get("glasses", false):
			_glasses(h, f, false)
	Folk.fine(h, fine)
	# Brauen
	var by := ey + .0218 + (.002 if kid else 0.0)
	var brows := Fauna.abs_part(parts, "Brows", "Head", Vector3(0, by, on(f, 0, by).z), PIVOT)
	parts[-1]["face"] = true
	var ar: float = .0045 * float(f.arch)
	var bw: float = f.bw
	var ed: float = f.ed
	for sx: float in [-1.0, 1.0]:
		stripe(brows, f, [Vector3(sx * (ed - .0205), by + .0016, bw * .8), Vector3(sx * (ed - .010), by + ar * .75, bw), Vector3(sx * (ed + .004), by + ar, bw * .85), Vector3(sx * (ed + .0205), by - .0032, bw * .28)], .0019, brow_col, true)
	# Mund
	var mp := on(f, 0, my)
	var mouth := Fauna.abs_part(parts, "Mouth", "Head", mp, PIVOT)
	parts[-1]["face"] = true
	mouth.jitter = .008
	_lips(mouth, f, skin)
	var tp := on(f, 0, my + .0065 * float(f.lf))
	var open := Fauna.abs_part(parts, "MouthOpen", "Head", tp, PIVOT)
	parts[-1]["face"] = true
	parts[-1]["hidden"] = true
	open.jitter = .008
	_open(open, f, skin)
	for p: Dictionary in parts:
		if p.p == "Head":
			p.at += sink
	# Ohren
	for sx: float in [-1.0, 1.0]:
		var ew := _row(f, 1.605).z
		h.blob(Vector3(sx * (ew + .0045), 1.609, .018), Vector3(.0130, .0285, .0185), skin.darkened(.10), 8, 4, 0.0)
		fine = h.v.size()
		h.blob(Vector3(sx * (ew + .0145), 1.611, .0150), Vector3(.0045, .0180, .0100), skin.darkened(.34), 6, 3, 0.0)
		Folk.fine(h, fine)
	fine = h.v.size()
	# Lachfältchen, Stirnfalten
	var wc := skin.darkened(.20)
	for sx: float in [-1.0, 1.0]:
		if old or o.get("lined", false):
			stripe(h, f, [Vector3(sx * .0205, float(f.ny) + .003, .0006), Vector3(sx * .0285, my + .013, .0010), Vector3(sx * .0325, my - .002, .0005)], .0009, wc)
			stripe(h, f, [Vector3(sx * (ed + .0215), ey + .003, .0004), Vector3(sx * (ed + .029), ey + .0065, .0010)], .0010, wc)
			stripe(h, f, [Vector3(sx * (ed + .0215), ey - .001, .0004), Vector3(sx * (ed + .029), ey - .0025, .0010)], .0010, wc)
			stripe(h, f, [Vector3(sx * (ed - .012), ey - .0130, .0004), Vector3(sx * ed, ey - .0160, .0009), Vector3(sx * (ed + .013), ey - .0125, .0004)], .0014, wc)
		if old:
			for r in 2:
				stripe(h, f, [Vector3(0, ey + .039 + r * .012, .0010), Vector3(sx * .020, ey + .0405 + r * .012, .0010), Vector3(sx * (.042 - r * .006), ey + .037 + r * .012, .0004)], .0009, wc)
	Folk.fine(h, fine)
	# Bart
	var beard: String = o.get("beard", "")
	if beard in ["full", "goatee"]:
		_beard(h, f, hair, .012 if old else .0065, beard == "full")
	if beard in ["full", "goatee", "tache"]:
		_tache(h, f, hair, 1.0 if beard != "goatee" else .75)
	return {"k": h, "f": f}


static func _glasses(k: MeshKit, f: Dictionary, dark: bool) -> void:
	var ed: float = f.ed
	var ey: float = f.ey
	var col := Models.DARK if dark else Color(.30, .20, .14)
	var z := on(f, .012, ey + .01).z - .0105
	for sx: float in [-1.0, 1.0]:
		var p: Array[Vector3] = []
		var q: Array[Vector3] = []
		for j in 10:
			var a := TAU * (j + .5) / 10.0
			var d := Vector3(signf(cos(a)) * pow(absf(cos(a)), .7) * .0245, signf(sin(a)) * pow(absf(sin(a)), .7) * .0185, 0)
			var o := Vector3(sx * (ed + .001), ey - .001, z)
			d.z = maxf(sx * d.x, 0.0) * .22
			p.append(o + d)
			q.append(o + Vector3(d.x * .82, d.y * .80, d.z - .0004))
		for j in 10:
			var n := (j + 1) % 10
			var out := Vector3(0, 0, -1)
			k.quad_n(p[j], p[n], q[n], q[j], col, out)
			k.quad_n(p[j], p[n], p[n] + Vector3(0, 0, .004), p[j] + Vector3(0, 0, .004), col, p[j] - Vector3(sx * ed, ey, z))
			k.quad_n(q[j], q[n], q[n] + Vector3(0, 0, .004), q[j] + Vector3(0, 0, .004), col, Vector3(sx * ed, ey, z) - q[j])
			if dark:
				k.tri_n(Vector3(sx * ed, ey, z - .001), q[j], q[n], Color(.09, .11, .15).lightened(.10 if j in [1, 2, 3] else 0.0), out)
		# Bügel
		var ew := _row(f, 1.61).z + .0035
		var a0 := Vector3(sx * (ed + .0245), ey + .004, z + .005)
		var a1 := Vector3(sx * ew, ey + .003, -.030)
		k.cyl(a0, a1, .0022, .0022, col, 4)
		k.cyl(a1, Vector3(sx * (ew + .002), ey + .002, .016), .0022, .0022, col, 4)
	k.cyl(Vector3(-(ed - .023), ey + .003, z), Vector3(ed - .023, ey + .003, z), .0022, .0022, col, 4)


# --- Haare und Kopfbedeckung -----------------------------------------------------

## Mützenschirm, steht vor der Stirn
static func _visor(k: MeshKit, f: Dictionary, col: Color, y: float, reach: float) -> void:
	var a: Array[Vector3] = []
	var b: Array[Vector3] = []
	for j in 9:
		var an := lerpf(-1.12, 1.12, j / 8.0)
		var p := _surf(f, _row(f, y), an, y)
		p += Vector3(p.x, 0, p.z).normalized() * .006
		a.append(p)
		b.append(Vector3(p.x * 1.04, y - .012 - .010 * absf(an), p.z - reach * pow(cos(an * 1.28), .6)))
	var d := Vector3(0, -.006, 0)
	for j in 8:
		k.quad_n(a[j], a[j + 1], b[j + 1], b[j], col, Vector3.UP)
		k.quad_n(a[j] + d, a[j + 1] + d, b[j + 1] + d, b[j] + d, col.darkened(.25), Vector3.DOWN)
		k.quad_n(b[j], b[j + 1], b[j + 1] + d, b[j] + d, col.darkened(.12), Vector3(b[j].x, 0, -.1))


static func _cap(k: MeshKit, f: Dictionary, c: Color, brim: Color) -> void:
	shell(k, f, CAP, .013, func(_c: int, r: int, _s: float) -> Color: return c.darkened(.14) if r == 0 else c, .85)
	_visor(k, f, brim, 1.684, .066)
	k.blob(Vector3(0, TOP + .013, .012), Vector3(.008, .005, .008), brim, 6, 3, 0.0)


## Hut mit Krempe: r = Krempe, h = Höhe der Krone
static func _hat(k: MeshKit, c: Color, band: Color, r: float, hh: float, taper: float, sag := .012) -> void:
	var y := 1.678
	var cc := c.lightened(.05)
	var rows: Array = [[y + .004, .098, .112, .008], [y - sag * .2, r * .75, r * .78, .006], [y - sag, r, r * 1.04, .006], [y - sag + .005, r, r * 1.04, .006], [y + .006, r * .72, r * .76, .006],
		[y + .009, .107, .121, .008], [y + .030, .105, .119, .008], [y + hh * .75, .105 * lerpf(1.0, taper, .5), .118 * lerpf(1.0, taper, .5), .010], [y + hh, .100 * taper, .110 * taper, .012], [y + hh - .012, .030, .075 * taper, .012], [y + hh - .013, 0.0, 0.0, .012]]
	Folk.turn(k, rows, 14, func(ro: int, _s: int) -> Color:
		if ro == 5:
			return band
		return c.darkened(.18) if ro < 2 else (cc if ro > 5 else c))


static func hair(h: MeshKit, f: Dictionary, role: String, i: int, fem: bool, c: Color, skin: Color, a: Color, b: Color) -> void:
	var dark := c.darkened(.18 if c.get_luminance() < .3 else .07)
	var tint := func(cc: int, r: int, _s: float) -> Color: return dark if (cc + r) % 3 == 0 else c
	# Seiten kurz rasiert
	var fade := func(_c: int, r: int, _s: float) -> Color: return c.lerp(skin, .38) if r == 0 else (c.lerp(skin, .16) if r == 1 else c)
	var ew := _row(f, 1.605).z
	match role:
		"tourist":
			if fem:
				shell(h, f, LINE, .012, tint, .3)
				if i == 2:
					# Pferdeschwanz
					Folk.limb(h, [Vector3(0, 1.655, .118), Vector3(0, 1.640, .160), Vector3(0, 1.570, .172), Vector3(0, 1.490, .158)], [.018, .028, .026, .006], 7, c)
					h.blob(Vector3(0, 1.655, .128), Vector3(.021, .021, .010), a, 7, 4, 0.0)
				else:
					# Schulterlang, hinter den Ohren
					Folk.turn(h, [[1.500, .064, .030, .070], [1.505, .082, .046, .070], [1.560, .088, .058, .066], [1.625, .092, .060, .062], [1.66, .080, .050, .062]], 11, func(r: int, s: int) -> Color: return dark if (r + s) % 3 == 0 else c, .035)
			else:
				shell(h, f, LINE, .009, tint, .3)
			if i % 2 == 0 or i == 5:
				_hat(h, Color(.84, .76, .56), a.darkened(.2), .200, .098, .92)
			else:
				_cap(h, f, b, b.darkened(.12))
		"ranger", "guide":
			if fem:
				shell(h, f, LINE, .006, tint, .3)
				h.blob(Vector3(0, 1.600, .118), Vector3(.040, .036, .030), c, 9, 5, .03)
			else:
				shell(h, f, LINE, .0045, fade, .3)
			if i % 3 == 2:
				# Barett mit Abzeichen
				var g := Color(.24, .30, .18)
				Folk.turn(h, [[1.672, .097, .112, .008], [1.690, .100, .114, .008], [1.704, .120, .128, .012], [1.722, .116, .126, .014], [1.748, .070, .084, .016], [1.754, 0.0, 0.0, .016]], 14, func(r: int, _s: int) -> Color: return g.darkened(.3) if r == 0 else g)
				h.blob(Vector3(.045, 1.696, -.100), Vector3(.010, .012, .006), Color(.92, .76, .30), 6, 4, 0.0)
			else:
				_hat(h, Color(.46, .42, .25), Color(.24, .17, .11), .190, .100, .86)
		"poacher":
			shell(h, f, LINE, .005, fade, .3)
			if i % 3 == 2:
				# Wollmütze
				var w := a.darkened(.25)
				shell(h, f, CAP, .014, func(cc: int, r: int, _s: float) -> Color: return w.lightened(.10) if r == 0 else (w if cc % 2 == 0 else w.darkened(.12)), 1.1, .003)
			else:
				_cap(h, f, a.darkened(.28), a.darkened(.42))
		"woman":
			match i:
				0, 2, 4, 6:
					# Kopftuch, vorn hochgeschlagen, Knoten hinten
					var p := i / 2 % 2
					shell(h, f, SCARF, .011, func(cc: int, r: int, _s: float) -> Color:
						if r == 0:
							return a.lightened(.12)
						return b.lightened(.14) if (p == 0 and (cc + r) % 3 == 0) or (p == 1 and r % 2 == 0) else b, .9, .0035)
					if p == 0:
						h.blob(Vector3(0, 1.650, .128), Vector3(.026, .024, .020), b.lightened(.10), 8, 5, 0.0)
						for sx: float in [-1.0, 1.0]:
							Folk.limb(h, [Vector3(sx * .008, 1.648, .134), Vector3(sx * .038, 1.612, .146), Vector3(sx * .046, 1.556, .134)], [.010, .020, .003], 5, b)
					else:
						# Hoch gewickelt
						h.blob(Vector3(0, 1.700, .088), Vector3(.066, .052, .056), b, 10, 6, .04)
						h.blob(Vector3(0, 1.712, .120), Vector3(.030, .030, .030), b.lightened(.14), 7, 4, .04)
				1:
					shell(h, f, LINE, .007, tint, .3)
					h.blob(Vector3(0, 1.722, .072), Vector3(.050, .046, .048), c, 10, 6, .03)
					h.blob(Vector3(0, 1.704, .056), Vector3(.046, .020, .044), b, 9, 4, 0.0)
				3:
					# Runder Afro mit Haarband
					shell(h, f, LINE, .034, tint, .45, 0.0, 6, .003)
				5:
					# Flechten zum Zopf
					shell(h, f, LINE, .004, func(cc: int, _r: int, _s: float) -> Color: return c if cc % 2 == 1 else c.lerp(skin, .20), .3, .0055)
					h.blob(Vector3(0, 1.640, .124), Vector3(.034, .034, .026), c, 9, 5, .03)
					for x: float in [-.024, 0.0, .024]:
						Folk.limb(h, [Vector3(x, 1.632, .138), Vector3(x * 1.7, 1.575, .150), Vector3(x * 2.1, 1.505, .134)], [.009, .010, .004], 5, c)
						h.blob(Vector3(x * 2.05, 1.516, .136), Vector3(.008, .007, .008), BEAD[absi(int(x * 100.0)) % 3], 5, 3, 0.0)
				_:
					# Kurz und schlicht
					shell(h, f, LINE, .008, tint, .35)
			var y := 1.574
			var from := h.v.size()
			for sx: float in [-1.0, 1.0]:
				if i % 3 == 2:
					h.blob(Vector3(sx * (ew + .013), y + .004, .012), Vector3(.005, .008, .006), Color(.94, .76, .28), 6, 4, 0.0)
				else:
					Folk.torus(h, Vector3(sx * (ew + .011), y - .007, .012), Vector3.RIGHT, .014, .0026, Color(.94, .76, .28), 9, 3)
			Folk.fine(h, from)
		"girl":
			match i:
				0, 3:
					shell(h, f, LINE, .006, tint, .3)
					for sx: float in [-1.0, 1.0]:
						h.blob(Vector3(sx * .078, 1.722, .040), Vector3(.042, .042, .042), c, 9, 6, .04)
						h.blob(Vector3(sx * .060, 1.702, .030), Vector3(.022, .020, .022), b, 7, 4, 0.0)
				1:
					# Kleine Zöpfe mit Perlen
					shell(h, f, LINE, .004, func(cc: int, _r: int, _s: float) -> Color: return c if cc % 2 == 1 else c.lerp(skin, .20), .3, .005)
					for sx: float in [-1.0, 1.0]:
						for z: float in [.030, .064]:
							Folk.limb(h, [Vector3(sx * .088, 1.650, z), Vector3(sx * .108, 1.600, z + .006), Vector3(sx * .104, 1.545, z + .010)], [.011, .011, .006], 5, c)
							h.blob(Vector3(sx * .104, 1.542, z + .010), Vector3(.010, .010, .010), BEAD[int(z * 30.0) % 3], 6, 4, 0.0)
				2:
					shell(h, f, LINE, .006, tint, .3)
					h.blob(Vector3(0, 1.735, .062), Vector3(.048, .044, .046), c, 10, 6, .04)
					h.blob(Vector3(0, 1.712, .046), Vector3(.040, .016, .038), b, 9, 4, 0.0)
				_:
					shell(h, f, LINE, .020, tint, .4, 0.0, 5, .002)
					# Haarreif
					var rg: Array[Vector3] = []
					for j in 9:
						var t := PI * j / 8.0
						rg.append(Vector3(-cos(t) * .114, 1.632 + sin(t) * .131, -.004))
					Folk.limb(h, rg, [.007, .008, .009, .009, .009, .009, .009, .008, .007], 5, b)
		"boy":
			if i % 5 == 3:
				_cap(h, f, b, b.darkened(.15))
				shell(h, f, LINE, .003, fade, .3)
			elif i % 5 == 1:
				shell(h, f, LINE, .016, tint, .3, 0.0, 5, .002)
			else:
				shell(h, f, LINE, .005 + .003 * (i % 2), fade if i % 2 == 0 else tint, .3)
		"elder":
			if i == 1:
				# Bestickte Kappe
				var w := Color(.93, .89, .78)
				shell(h, f, LINE_OLD, .005, fade, .3)
				Folk.turn(h, [[1.690, .094, .110, .008], [1.735, .090, .104, .010], [1.752, .080, .092, .010], [1.756, 0.0, 0.0, .010]], 14, func(r: int, s: int) -> Color: return (a if s % 2 == 0 else w) if r == 0 else w)
			else:
				shell(h, f, LINE_OLD if i == 0 else LINE, .006, tint, .3, 0.0, 5, .001)
		"doctor":
			if fem:
				shell(h, f, LINE, .008, tint, .3)
				h.blob(Vector3(0, 1.655, .128), Vector3(.044, .042, .034), c, 9, 6, .03)
			else:
				shell(h, f, LINE_OLD if i == 1 else LINE, .006, fade, .3)
		_:
			if role == "mechanic":
				if i == 0:
					_cap(h, f, Color(.80, .28, .16), Color(.70, .22, .12))
				else:
					# Stirntuch
					var r1: Array[Vector2] = [Vector2(0, 1.680), Vector2(1.3, 1.660), Vector2(PI, 1.625)]
					shell(h, f, r1, .010, func(cc: int, r: int, _s: float) -> Color: return Color(.80, .28, .16).lightened(.35 if (cc * 2 + r) % 5 == 0 else 0.0), .8)
					h.blob(Vector3(0, 1.640, .124), Vector3(.018, .014, .014), Color(.80, .28, .16), 6, 4, 0.0)
				shell(h, f, LINE, .004, fade, .3)
				return
			if role in ["engineer", "builder"]:
				# Darüber sitzt der Bauhelm, siehe Folk.prop("hardhat")
				shell(h, f, LINE, .004, fade, .3)
				if fem:
					h.blob(Vector3(0, 1.596, .112), Vector3(.036, .032, .028), c, 9, 5, .03)
				return
			match i:
				1, 4:
					shell(h, f, LINE, .005, fade, .3)
					_hat(h, Models.THATCH, Models.THATCH.darkened(.35), .215, .098, .80, .020)
				0, 6:
					shell(h, f, LINE, .004, fade, .3)
				2:
					shell(h, f, LINE, .012, tint, .3, 0.0, 5, .001)
				3:
					# Geflochtene Reihen
					shell(h, f, LINE, .003, func(cc: int, _r: int, _s: float) -> Color: return c if cc % 2 == 1 else c.lerp(skin, .25), .3, .006)
				_:
					shell(h, f, LINE, .006, fade, .3)


const BEAD: Array[Color] = [Color(.95, .70, .20), Color(.88, .32, .20), Color(.92, .92, .90)]
