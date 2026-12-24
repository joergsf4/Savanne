class_name Flora
extends RefCounted
## Pflanzen in Varianten und Fernstufen. Aufbau (_s) und Zierrat (_d) haben getrennten Zufall,
## damit alle Stufen einer Variante dieselbe Silhouette behalten.
## UV.x = Beweglichkeit im Wind, UV.y = Laubanteil (foliage.gdshader); Gras siehe grass.gdshader.

const VARIANTS := {"acacia": 4, "baobab": 3, "deadtree": 2, "palm": 2, "bush": 4, "reed": 2, "grass": 1, "herb": 3, "nest": 1}
const BARK := Color(0.50, 0.41, 0.32)

static var _cache: Dictionary = {}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var _s := RandomNumberGenerator.new()
var _d := RandomNumberGenerator.new()
var _lod := 0
var _top := 6.0          ## Höhe, in der sich die Pflanze voll bewegt
var _stiff := 1.2        ## bis hier steht der Stamm still
var _gain := 1.0


## lod 0 = nah, 1 = mittel, 2 = fern
static func mesh(kind: String, variant := 0, lod := 0) -> ArrayMesh:
	var key := "%s%d_%d" % [kind, variant, lod]
	if _cache.has(key):
		return _cache[key]
	var f := Flora.new()
	f._s.seed = hash(kind) + variant * 101
	f._d.seed = hash(kind) + variant * 101 + 7
	f._lod = lod
	match kind:
		"acacia":
			f._acacia(variant)
		"nest":
			f._nests()
		"baobab":
			f._baobab(variant)
		"deadtree":
			f._dead(variant)
		"palm":
			f._palm(variant)
		"bush":
			f._bush(variant)
		"reed":
			f._reed(variant)
		"grass":
			f._grass()
		"herb":
			f._herb(variant)
	var m := f._commit()
	_cache[key] = m
	return m


func _commit() -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- Grundformen ------------------------------------------------------------

func _w(p: Vector3) -> float:
	return clampf((p.y - _stiff) / (_top - _stiff), 0.0, 1.0) * (0.6 + 0.12 * minf(Vector2(p.x, p.z).length(), 4.0)) * _gain


## Dreieck mit Farbe und Normale je Ecke
func _tri(p: Array[Vector3], col: Array[Color], nn: Array[Vector3], leaf: float) -> void:
	var f := (p[1] - p[0]).cross(p[2] - p[0])
	if f.length_squared() < 1e-12:
		return
	for i: int in ([0, 1, 2] if f.dot(nn[0] + nn[1] + nn[2]) < 0.0 else [0, 2, 1]):
		v.append(p[i])
		c.append(col[i])
		n.append(nn[i])
		uv.append(Vector2(_w(p[i]), leaf))


## Facette mit weichen Normalen: `soft` je Ecke, `k` = Anteil der flachen Normale
func _face(a: Vector3, b: Vector3, d: Vector3, ca: Color, cb: Color, cd: Color, na: Vector3, nb: Vector3, nd: Vector3, k: float, leaf: float) -> void:
	var f := (b - a).cross(d - a).normalized()
	if f.dot(na + nb + nd) < 0.0:
		f = -f
	f *= k
	_tri([a, b, d], [ca, cb, cd], [(na * (1.0 - k) + f).normalized(), (nb * (1.0 - k) + f).normalized(), (nd * (1.0 - k) + f).normalized()], leaf)


static func _sc(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k)


## Ast oder Stamm entlang einer Linie, mit Längsstreifen als Rinde
func _limb(pts: Array[Vector3], rad: Array[float], col: Color, sides: int, ribs := 0.0, top_k := 1.0) -> void:
	var rings: Array = []
	var norms: Array = []
	var u := Vector3.ZERO
	for i in pts.size():
		var ax := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0:
			u = ax.cross(Vector3.RIGHT if absf(ax.x) < 0.8 else Vector3.UP).normalized()
		else:
			u = (u - ax * u.dot(ax)).normalized()
		var w := ax.cross(u)
		var ring: Array[Vector3] = []
		var nn: Array[Vector3] = []
		for s in sides:
			var a := TAU * s / sides
			var dir := u * cos(a) + w * sin(a)
			ring.append(pts[i] + dir * rad[i] * (1.0 + (ribs if s % 2 == 0 else -ribs)))
			nn.append(dir)
		rings.append(ring)
		norms.append(nn)
	var last := pts.size() - 1
	for i in last:
		var k0 := lerpf(0.82, top_k, float(i) / last)
		var k1 := lerpf(0.82, top_k, float(i + 1) / last)
		for s in sides:
			var t := (s + 1) % sides
			var j := _d.randf_range(0.90, 1.10)
			var c0 := _sc(col, k0 * j * (1.06 if s % 2 == 0 else 0.90))
			var c1 := _sc(col, k0 * j * (1.06 if t % 2 == 0 else 0.90))
			var e0 := _sc(col, k1 * j * (1.06 if s % 2 == 0 else 0.90))
			var e1 := _sc(col, k1 * j * (1.06 if t % 2 == 0 else 0.90))
			_face(rings[i][s], rings[i][t], rings[i + 1][t], c0, c1, e1, norms[i][s], norms[i][t], norms[i + 1][t], 0.5, 0.0)
			if rad[i + 1] > 0.004:
				_face(rings[i][s], rings[i + 1][t], rings[i + 1][s], c0, e1, e0, norms[i][s], norms[i + 1][t], norms[i + 1][s], 0.5, 0.0)


## Weich gebogene Verbindung; `up` hebt den Bogen
func _curve(a: Vector3, b: Vector3, up: float, seg: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var m := Vector3(lerpf(a.x, b.x, 0.62), lerpf(a.y, b.y, 0.5 - up), lerpf(a.z, b.z, 0.62))
	for i in seg + 1:
		var t := float(i) / seg
		out.append(a.lerp(m, t).lerp(m.lerp(b, t), t))
	return out


func _taper(r0: float, r1: float, seg: int) -> Array[float]:
	var out: Array[float] = []
	for i in seg + 1:
		out.append(lerpf(r0, r1, float(i) / seg))
	return out


## Flaches Laubpolster mit unregelmäßigem Rand; in der Nähe mit Fransen und Büscheln
func _pad(p: Vector3, r: float, h: float, top: Color, low: Color, sides: int, fringe: int, dense := 1.0) -> void:
	var turn := _s.randf() * TAU
	var ks: Array[float] = []
	var ys: Array[float] = []
	for i in 9:
		ks.append(_s.randf_range(0.68, 1.16))
		ys.append(_s.randf_range(-0.22, 0.12) * h)
	var hue := _s.randf_range(0.92, 1.08)
	top = Color(top.r * hue, top.g, top.b)
	var root := p - Vector3(0, h * 1.3, 0)
	var rim: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for i in sides:
		var a := turn + TAU * i / sides
		var q := fmod(9.0 * i / sides, 9.0)
		var k := lerpf(ks[int(q)], ks[(int(q) + 1) % 9], fposmod(q, 1.0))
		rim.append(p + Vector3(cos(a) * r * k, ys[int(q)], sin(a) * r * k))
		var am := a + PI / sides
		mid.append(p + Vector3(cos(am) * r * 0.60, h * _d.randf_range(0.60, 0.92), sin(am) * r * 0.60))
	var apex := p + Vector3(0, h, 0)
	var under := p - Vector3(0, h * 0.42, 0)
	var edge := top.lerp(low, 0.42)
	var soft := func(q: Vector3) -> Vector3:
		return Vector3((q.x - root.x) / r, (q.y - root.y) / h * 0.62, (q.z - root.z) / r).normalized()
	for i in sides:
		var t := (i + 1) % sides
		var na: Vector3 = soft.call(rim[i])
		var nb: Vector3 = soft.call(rim[t])
		var j := _d.randf_range(0.90, 1.10)
		if _lod == 0:
			var nm: Vector3 = soft.call(mid[i])
			var nm2: Vector3 = soft.call(mid[t])
			var j2 := _d.randf_range(0.90, 1.12)
			_face(rim[i], rim[t], mid[i], _sc(edge, j), _sc(edge, j), _sc(top, j), na, nb, nm, 0.38, 1.0)
			_face(rim[t], mid[t], mid[i], _sc(edge, j2), _sc(top, j2), _sc(top, j2), nb, nm2, nm, 0.38, 1.0)
			_face(mid[i], mid[t], apex, _sc(top, j), _sc(top, j), _sc(top, 1.08 * j), nm, nm2, Vector3.UP, 0.38, 1.0)
		else:
			_face(rim[i], rim[t], apex, _sc(edge, j), _sc(edge, j), _sc(top, 1.04 * j), na, nb, Vector3.UP, 0.38, 1.0)
		# Unterseite: dunkler, Normale eher seitlich, damit Himmelslicht hineinfällt
		var da := Vector3(na.x, -0.12, na.z).normalized()
		var db := Vector3(nb.x, -0.12, nb.z).normalized()
		_face(rim[i], rim[t], under, edge.lerp(low, 0.5), edge.lerp(low, 0.5), _sc(low, 0.86 * j), da, db, Vector3(0, -0.35, 0) + da * 0.7, 0.18, 1.0)
	for i in fringe:
		# Fransen am Rand, darüber einzelne Büschel
		var a := turn + TAU * (i + _d.randf_range(-0.3, 0.3)) / fringe
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var q := fposmod(9.0 * (a - turn) / TAU, 9.0)
		var k := lerpf(ks[int(q)], ks[(int(q) + 1) % 9], fposmod(q, 1.0))
		var wd := r * _d.randf_range(0.10, 0.19) * dense
		var b := p + dir * r * k * 0.84 + Vector3(0, ys[int(q)] * 0.8 + h * 0.06, 0)
		var out := dir * r * _d.randf_range(0.14, 0.30) + Vector3(0, h * _d.randf_range(-0.45, 0.25), 0)
		var nn := (dir + Vector3(0, 0.9, 0)).normalized()
		var fc := edge.lerp(top, _d.randf_range(0.0, 0.8))
		# Lappen statt Zacken: außen schmaler und schief abgeschnitten
		var e0 := b + out * _d.randf_range(0.6, 1.0) - side * wd * _d.randf_range(0.35, 0.75)
		var e1 := b + out * _d.randf_range(0.6, 1.0) + side * wd * _d.randf_range(0.35, 0.75)
		_face(b - side * wd, b + side * wd, e1, _sc(fc, 0.86), _sc(fc, 0.86), _sc(fc, 1.05), nn, nn, nn, 0.0, 1.0)
		_face(b - side * wd, e1, e0, _sc(fc, 0.86), _sc(fc, 1.05), _sc(fc, 1.05), nn, nn, nn, 0.0, 1.0)
		if i % 2 == 0:
			var rr := sqrt(_d.randf()) * 0.72
			var e := p + dir * r * rr + Vector3(0, h * (0.92 - rr * 0.55), 0)
			var up := e + Vector3(_d.randf_range(-0.10, 0.10), h * _d.randf_range(0.14, 0.30), _d.randf_range(-0.10, 0.10)) - dir * wd
			_face(e - side * wd * 1.1, e + side * wd * 1.1, up + side * wd * 0.6, _sc(top, 0.92), _sc(top, 0.92), _sc(top, 1.12), nn, nn, Vector3.UP, 0.0, 1.0)
			_face(e - side * wd * 1.1, up + side * wd * 0.6, up - side * wd * 0.5, _sc(top, 0.92), _sc(top, 1.12), _sc(top, 1.12), nn, Vector3.UP, Vector3.UP, 0.0, 1.0)


# --- Akazien ----------------------------------------------------------------

func _acacia(k: int) -> void:
	var top := Color(0.52, 0.59, 0.25)
	var low := Color(0.36, 0.42, 0.20)
	var bark := BARK
	var pads: Array = []        # [Mitte, Radius, Dicke]
	var mains: Array[Vector3] = []
	var fork := Vector3(0.12, 1.9, 0.05)
	var stems: Array = []       # Wege des Stamms
	match k:
		0:  # klassischer Schirm
			for i in 7:
				var a := TAU * i / 7.0 + _s.randf_range(-0.2, 0.2)
				var d := _s.randf_range(2.1, 2.75)
				pads.append([Vector3(cos(a) * d, _s.randf_range(4.45, 4.85), sin(a) * d), _s.randf_range(1.0, 1.4), 0.42])
			for i in 3:
				var a := TAU * i / 3.0 + 0.4
				pads.append([Vector3(cos(a) * 0.95, _s.randf_range(5.05, 5.30), sin(a) * 0.95), _s.randf_range(1.25, 1.5), 0.46])
			for i in 4:
				var a := TAU * i / 4.0 + 0.5
				mains.append(Vector3(cos(a) * 1.35, 3.75 + 0.15 * (i % 2), sin(a) * 1.35))
			stems = [[Vector3(0, -0.4, 0), Vector3(-0.03, 0.15, 0), Vector3(0.05, 1.0, 0.03), fork]]
		1:  # Etagen
			for q: Array in [[Vector3(-2.1, 3.65, 0.5), 1.45], [Vector3(-3.1, 3.95, -0.4), 0.9], [Vector3(2.0, 4.15, -0.9), 1.55], [Vector3(3.0, 4.45, 0.2), 0.95], [Vector3(0.3, 4.4, 2.0), 1.25], [Vector3(-0.9, 5.05, -1.2), 1.5], [Vector3(0.95, 5.75, 0.35), 1.55], [Vector3(-0.55, 5.95, 0.5), 1.15]]:
				pads.append([q[0], q[1], 0.42])
			fork = Vector3(-0.1, 2.1, 0.08)
			mains = [Vector3(-1.2, 2.95, 0.2), Vector3(1.2, 3.35, -0.4), Vector3(0.1, 3.5, 1.0), Vector3(0.05, 4.4, -0.1)]
			stems = [[Vector3(0, -0.4, 0), Vector3(0.0, 0.15, 0), Vector3(0.08, 1.1, 0.0), fork]]
		2:  # zwei Stämme, breites flaches Dach
			for q: Array in [[Vector3(-3.3, 4.35, 0.3), 1.15], [Vector3(-2.0, 4.7, -0.9), 1.35], [Vector3(-1.7, 4.75, 1.1), 1.25], [Vector3(-0.3, 4.95, 0.0), 1.45], [Vector3(1.3, 5.0, 1.2), 1.2], [Vector3(1.5, 5.05, -0.8), 1.4], [Vector3(2.9, 4.85, 0.4), 1.25], [Vector3(3.9, 4.55, -0.4), 0.85]]:
				pads.append([q[0], q[1], 0.36])
			fork = Vector3(0.0, 0.75, 0.0)
			mains = [Vector3(-1.75, 3.7, 0.15), Vector3(1.85, 3.95, 0.05), Vector3(0.2, 4.0, -0.3)]
			stems = [[Vector3(0, -0.4, 0), Vector3(0.0, 0.1, 0), fork]]
		_:  # junger Baum
			for q: Array in [[Vector3(0.1, 4.15, 0.0), 1.05], [Vector3(1.0, 3.5, 0.45), 0.9], [Vector3(-0.95, 3.65, -0.4), 0.95], [Vector3(0.1, 3.1, -1.05), 0.75], [Vector3(-0.35, 3.0, 1.0), 0.7]]:
				pads.append([q[0], q[1], 0.40])
			top = Color(0.56, 0.65, 0.28)
			fork = Vector3(0.05, 1.7, 0.0)
			mains = [Vector3(0.4, 2.7, 0.3), Vector3(-0.35, 2.75, -0.3)]
			stems = [[Vector3(0, -0.4, 0), Vector3(0, 0.1, 0), Vector3(-0.05, 0.9, 0.04), fork]]
	var thick := 0.62 if k == 3 else 1.0
	var sides: int = [7, 5, 3][_lod]
	for st: Array in stems:
		var pts: Array[Vector3] = []
		pts.assign(st)
		var rad := _taper(0.29 * thick, (0.22 if k == 2 else 0.18) * thick, pts.size() - 1)
		rad[1] *= 0.92
		if _lod == 2:
			pts = [pts[0], pts[-1]]
			rad = [rad[0], rad[-1]]
		_limb(pts, rad, bark, sides, 0.07 if _lod == 0 else 0.0)
	for i in mains.size():
		var seg: int = [3, 2, 1][_lod]
		_limb(_curve(fork - Vector3(0, 0.05, 0), mains[i], 0.10, seg), _taper(0.15 * thick, 0.075 * thick, seg), bark, [5, 4, 3][_lod])
	for q: Array in pads:
		var at: Vector3 = q[0]
		var best := mains[0]
		for m in mains:
			if m.distance_to(at) < best.distance_to(at):
				best = m
		var under := at - Vector3(0, 0.12, 0)
		if _lod < 2:
			var way := _curve(best, under, -0.06, 2 if _lod == 0 else 1)
			_limb(way, _taper(0.072 * thick, 0.028, way.size() - 1), bark, 4 if _lod == 0 else 3)
			if _lod == 0:
				# Feines Geäst unter dem Laub
				for i in 3:
					var a := _d.randf() * TAU
					var e := at + Vector3(cos(a), 0, sin(a)) * float(q[1]) * _d.randf_range(0.55, 0.85) - Vector3(0, 0.02, 0)
					_limb([best.lerp(under, 0.45 + 0.13 * i), e], [0.024, 0.006], bark, 3)
		var t := clampf((at.y - 3.5) / 2.4, 0.0, 1.0)
		_pad(at, q[1], q[2], _sc(top, 0.90 + 0.16 * t), _sc(low, 0.90 + 0.2 * t), [9, 7, 5][_lod], 12 if _lod == 0 else 0)


## Webervogelnester an den Rändern der Etagen-Akazie (Variante 1)
func _nests() -> void:
	var straw := Color(0.76, 0.62, 0.34)
	for q: Vector3 in [Vector3(-2.7, 3.35, 0.9), Vector3(-1.6, 3.3, 1.3), Vector3(-3.3, 3.5, 0.0), Vector3(-2.2, 3.2, -0.2), Vector3(2.6, 3.8, -1.3), Vector3(1.5, 3.75, -1.7), Vector3(3.0, 4.05, 0.3), Vector3(0.6, 4.0, 2.7), Vector3(-0.3, 4.0, 2.5), Vector3(2.0, 3.7, -0.4)]:
		var l := _d.randf_range(0.18, 0.38)
		var p := q - Vector3(0, l, 0)
		_limb([q + Vector3(0, 0.12, 0), p + Vector3(0, 0.12, 0)], [0.012, 0.012], straw, 3)
		var s := _d.randf_range(0.85, 1.15)
		var col := _sc(straw, _d.randf_range(0.85, 1.1))
		_limb([p + Vector3(0, 0.17, 0) * s, p + Vector3(0, 0.08, 0) * s, p - Vector3(0, 0.06, 0) * s, p - Vector3(0, 0.17, 0) * s, p - Vector3(0.04, 0.27, 0) * s], [0.02, 0.12 * s, 0.155 * s, 0.10 * s, 0.05 * s], col, 5, 0.05)


# --- Baobab -----------------------------------------------------------------

func _baobab(k: int) -> void:
	_top = 9.5
	_stiff = 5.0
	var bark := Color(0.63, 0.53, 0.45)
	var th: float = [6.0, 5.0, 6.4][k]
	# Umriss des Stamms: [Höhe, Radius]
	var prof: Array = [
		[[-0.5, 1.95], [0.0, 1.72], [0.7, 1.42], [2.0, 1.30], [3.6, 1.34], [5.0, 1.12], [6.0, 0.78]],
		[[-0.5, 2.0], [0.0, 1.80], [0.6, 1.50], [1.7, 1.46], [3.0, 1.52], [4.2, 1.25], [5.0, 0.88]],
		[[-0.5, 1.85], [0.0, 1.62], [0.8, 1.32], [2.2, 1.18], [3.8, 1.10], [5.2, 1.02], [6.4, 0.70]]][k]
	var sides: int = [18, 9, 7][_lod]
	var lobes: int = [7, 9, 5][k]
	var turn := _s.randf() * TAU
	var rings: Array = []
	var used: Array = prof if _lod == 0 else [prof[0], prof[2], prof[4], prof[6]]
	for q: Array in used:
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			# Wülste, zum Wurzelansatz hin stärker
			var root := clampf(1.0 - float(q[0]) / 1.4, 0.0, 1.6)
			var wave := cos(a * lobes + turn + float(q[0]) * 0.12) * (0.045 + 0.13 * root) + cos(a * 3.0 + turn) * 0.05
			var r := float(q[1]) * (1.0 + (wave if _lod == 0 else wave * 0.5))
			ring.append([Vector3(cos(a) * r, q[0], sin(a) * r), Vector3(cos(a), 0.0, sin(a)), 0.95 + wave * 1.9])
		rings.append(ring)
	for i in rings.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			var j := _d.randf_range(0.94, 1.06)
			var q: Array = [rings[i][s], rings[i][t], rings[i + 1][t], rings[i + 1][s]]
			_face(q[0][0], q[1][0], q[2][0], _sc(bark, q[0][2] * j), _sc(bark, q[1][2] * j), _sc(bark, q[2][2] * j), q[0][1], q[1][1], q[2][1], 0.6, 0.0)
			_face(q[0][0], q[2][0], q[3][0], _sc(bark, q[0][2] * j), _sc(bark, q[2][2] * j), _sc(bark, q[3][2] * j), q[0][1], q[2][1], q[3][1], 0.6, 0.0)
	var m: int = [7, 8, 6][k]
	for i in m:
		var a := TAU * (i + _s.randf_range(-0.25, 0.25)) / m
		var up := _s.randf_range(0.55, 1.25) if i % 3 != 0 else 1.7
		var dir := Vector3(cos(a), up, sin(a)).normalized()
		_baobab_arm(Vector3(cos(a) * 0.35, th - 0.55, sin(a) * 0.35), dir, _s.randf_range(1.9, 2.5), 0.46, 2, bark)


func _baobab_arm(p: Vector3, dir: Vector3, l: float, r: float, depth: int, bark: Color) -> void:
	var bend := Vector3(_s.randf_range(-0.2, 0.2), _s.randf_range(0.05, 0.35), _s.randf_range(-0.2, 0.2))
	var e := p + dir * l * 0.55
	var d2 := (dir + bend).normalized()
	var q := e + d2 * l * 0.45
	if _lod == 0:
		_limb([p, e, q], [r, r * 0.66, r * 0.42], bark, 6 if depth == 2 else (4 if depth == 1 else 3), 0.0, 1.05)
	elif depth == 2 or _lod == 1 and depth == 1:
		_limb([p, q], [r, r * 0.42], bark, 4 if depth == 2 else 3)
	if depth == 0:
		var pr := _s.randf_range(0.55, 0.85)
		_pad(q + Vector3(0, 0.05, 0), pr, 0.34, Color(0.54, 0.61, 0.27), Color(0.31, 0.37, 0.17), [7, 5, 4][_lod], 7 if _lod == 0 else 0, 1.3)
		return
	var kids := 2
	for i in kids:
		var side := Vector3(-d2.z, 0.0, d2.x).normalized() * (0.75 if i == 0 else -0.75)
		var nd := (d2 + side * _s.randf_range(0.7, 1.2) + Vector3(0, _s.randf_range(-0.25, 0.25), 0)).normalized()
		_baobab_arm(q - d2 * 0.05, nd, l * _s.randf_range(0.48, 0.66), r * 0.42, depth - 1, bark)


# --- Toter Baum -------------------------------------------------------------

func _dead(k: int) -> void:
	_top = 5.5
	_gain = 0.35
	var col := Color(0.60, 0.54, 0.47) if k == 0 else Color(0.50, 0.43, 0.36)
	var top := Vector3(0.18, 2.1, 0.0) if k == 0 else Vector3(-0.12, 1.5, 0.1)
	var pts: Array[Vector3] = [Vector3(0, -0.3, 0), Vector3(0.0, 0.15, 0), Vector3(0.08, 1.0, 0.05), top]
	var rad: Array[float] = [0.29, 0.21, 0.18, 0.14]
	if _lod > 0:
		pts = [pts[0], pts[3]]
		rad = [0.24, 0.14]
	_limb(pts, rad, col, 7 if _lod == 0 else 4, 0.08 if _lod == 0 else 0.0)
	var m := 4 if k == 0 else 5
	for i in m:
		var a := TAU * (i + _s.randf_range(-0.3, 0.3)) / m
		_dead_arm(top - Vector3(0, 0.05 + 0.10 * i * (k + 0.4), 0), Vector3(cos(a), _s.randf_range(0.9, 1.9), sin(a)).normalized(), _s.randf_range(1.2, 1.7), 0.095, 3, col)


func _dead_arm(p: Vector3, dir: Vector3, l: float, r: float, depth: int, col: Color) -> void:
	var kink := Vector3(_s.randf_range(-0.4, 0.4), _s.randf_range(-0.15, 0.35), _s.randf_range(-0.4, 0.4))
	var e := p + dir * l * 0.5
	var d2 := (dir + kink).normalized()
	var q := e + d2 * l * 0.5
	if _lod == 0:
		_limb([p, e, q], [r, r * 0.72, r * (0.5 if depth > 0 else 0.0)], col, 5 if depth == 3 else 3, 0.0, 1.1)
	elif depth >= 2:
		_limb([p, q], [r, r * 0.4], col, 3)
	if depth == 0:
		return
	for i in (2 if depth > 1 else 3):
		var sd := Vector3(_s.randf_range(-1, 1), _s.randf_range(-0.3, 0.7), _s.randf_range(-1, 1)).normalized()
		_dead_arm(e.lerp(q, 1.0 if i == 0 else 0.45), (d2 + sd * 0.85).normalized(), l * _s.randf_range(0.5, 0.7), r * (0.5 if i == 0 else 0.42), depth - 1, col)


# --- Palmen -----------------------------------------------------------------

func _palm(k: int) -> void:
	_top = 6.0
	_stiff = 0.8
	var bark := Color(0.56, 0.46, 0.35)
	var way: Array[Vector3] = [Vector3(0, -0.3, 0), Vector3(0.10, 1.5, 0), Vector3(0.36, 3.3, 0.05), Vector3(0.80, 4.95, 0.1)]
	if k == 1:
		way = [Vector3(0, -0.3, 0), Vector3(-0.04, 1.8, 0.05), Vector3(-0.12, 3.9, 0.12), Vector3(-0.26, 5.9, 0.22)]
	var pts: Array[Vector3] = []
	var rad: Array[float] = []
	var seg: int = [9, 3, 2][_lod]
	for i in seg + 1:
		var t := 3.0 * i / seg
		var a := mini(int(t), 2)
		pts.append(way[a].lerp(way[a + 1], t - a))
		# Blattnarben: jeder zweite Ring steht etwas vor
		rad.append(lerpf(0.21, 0.125, float(i) / seg) * (1.10 if _lod == 0 and i % 2 == 1 else 1.0) + (0.05 if i == 0 else 0.0))
	_limb(pts, rad, bark, [7, 5, 3][_lod], 0.0, 1.1)
	var h := pts[-1]
	var cnt: int = [13, 11, 8][_lod]
	for i in cnt:
		var a := TAU * i / cnt * (1.0 if _lod == 0 else 1.0) + 0.25 * (i % 2)
		var up: float = [0.95, 0.35, 0.65][i % 3]
		_frond(h, a, up, 2.55 + 0.25 * (i % 2), Color(0.36, 0.52, 0.21).lerp(Color(0.52, 0.62, 0.27), float(i % 3) * 0.5))
	if _lod == 0:
		for i in 4:
			_frond(h - Vector3(0, 0.12, 0), i * 1.6 + 0.3, -0.95, 1.5, Color(0.62, 0.50, 0.30))
		for i in 5:
			var p := h + Vector3(cos(i * 1.3) * 0.21, -0.2 - 0.05 * (i % 2), sin(i * 1.3) * 0.21)
			_limb([p + Vector3(0, 0.12, 0), p + Vector3(0, 0.02, 0), p - Vector3(0, 0.13, 0)], [0.03, 0.115, 0.03], Color(0.68, 0.44, 0.18), 6)


## Wedel: Mittelrippe mit hängenden Fiedern
func _frond(h: Vector3, a: float, up: float, l: float, g: Color) -> void:
	var d := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-d.z, 0, d.x)
	var m: int = [7, 4, 3][_lod]
	var prev := h
	for q in m:
		var t := float(q + 1) / m
		var nx := h + d * l * t * (1.0 if up > 0.0 else 0.55) + Vector3(0, up * sin(t * 2.2) * 1.25 - t * t * (1.45 if up > 0.0 else 0.9), 0)
		var dir := (nx - prev).normalized()
		var wd := l * (0.10 + 0.20 * sin(PI * (0.12 + 0.80 * t)))
		var cc := _sc(g, 0.80 + 0.32 * t)
		var nrm := side.cross(dir)
		if nrm.y < 0.0:
			nrm = -nrm
		for sx: float in [-1.0, 1.0]:
			var nn := (nrm + side * sx * 0.45 + Vector3(0, 0.3, 0)).normalized()
			var tip := prev.lerp(nx, 0.75) + side * sx * wd + dir * wd * 0.55 - Vector3(0, wd * 0.42, 0)
			if _lod == 0:
				_face(prev, nx, tip, _sc(cc, 0.86), _sc(cc, 0.86), _sc(cc, 1.14), nn, nn, nn, 0.2, 1.0)
				if t > 0.2:
					var tb := prev.lerp(nx, 0.2) + side * sx * wd * 0.94 + dir * wd * 0.5 - Vector3(0, wd * 0.36, 0)
					_face(prev - dir * 0.04, prev.lerp(nx, 0.5), tb, _sc(cc, 0.80), _sc(cc, 0.80), _sc(cc, 1.06), nn, nn, nn, 0.2, 1.0)
			else:
				var w0 := l * (0.10 + 0.20 * sin(PI * (0.12 + 0.80 * (t - 1.0 / m)))) * 0.62
				var w1 := wd * 0.62 if q < m - 1 else 0.02
				var dn := Vector3(0, -0.12, 0)
				_face(prev, prev + side * sx * w0 + dn, nx + side * sx * w1 + dn, _sc(cc, 0.9), cc, _sc(cc, 1.05), nn, nn, nn, 0.2, 1.0)
				_face(prev, nx + side * sx * w1 + dn, nx, _sc(cc, 0.9), _sc(cc, 1.05), cc, nn, nn, nn, 0.2, 1.0)
		prev = nx


# --- Büsche -----------------------------------------------------------------

func _bush(k: int) -> void:
	_top = 1.5
	_stiff = 0.1
	_gain = 0.32
	if _lod > 0:
		# Aus der Ferne sind alle Büsche ein kleiner Haufen, die Farbe kommt je Standort
		_lod = 0
		_pad(Vector3(-0.1, 0.12, 0), 0.75, 0.46, Color(0.56, 0.57, 0.31), Color(0.34, 0.35, 0.20), 5, 0)
		_pad(Vector3(0.55, 0.09, 0.35), 0.50, 0.34, Color(0.58, 0.58, 0.32), Color(0.34, 0.35, 0.20), 4, 0)
		return
	match k:
		0:  # Dornbusch: viele Ruten, lichte Laubpolster in Etagen
			var bark := Color(0.46, 0.38, 0.30)
			for i in 8:
				var a := TAU * i / 8.0 + _s.randf_range(-0.25, 0.25)
				var d := _s.randf_range(0.35, 0.95)
				var h := _s.randf_range(0.45, 1.15) - d * 0.12
				var e := Vector3(cos(a) * d, h, sin(a) * d)
				_limb(_curve(Vector3(cos(a), 0, sin(a)) * 0.07 - Vector3(0, 0.12, 0), e, 0.12, 1), _taper(0.030, 0.012, 1), bark, 3)
				_pad(e, _s.randf_range(0.30, 0.46), 0.19, Color(0.52, 0.56, 0.27), Color(0.34, 0.37, 0.19), 5, 6, 1.2)
				for j in 2:
					var b := a + _d.randf_range(-0.7, 0.7)
					_limb([e * 0.75, e + Vector3(cos(b) * 0.38, _d.randf_range(0.05, 0.38), sin(b) * 0.38)], [0.012, 0.0], _sc(bark, 1.25), 3)
		1:  # Blühstrauch
			for q: Array in [[Vector3(0, 0.42, 0), 0.62, 0.55], [Vector3(0.55, 0.28, 0.25), 0.48, 0.40], [Vector3(-0.5, 0.26, 0.32), 0.45, 0.38], [Vector3(0.05, 0.24, -0.55), 0.50, 0.40]]:
				var p: Vector3 = q[0]
				_pad(p, q[1], q[2], Color(0.45, 0.55, 0.26), Color(0.25, 0.32, 0.16), 7, 9, 1.0)
				for i in 8:
					var a := _d.randf() * TAU
					var rr := _d.randf_range(0.2, 0.95)
					var e := p + Vector3(cos(a) * rr * float(q[1]), float(q[2]) * (1.02 - rr * rr * 0.85), sin(a) * rr * float(q[1]))
					_bloom(e, _d.randf_range(0.055, 0.085), [Color(0.90, 0.40, 0.52), Color(0.96, 0.62, 0.66), Color(0.97, 0.90, 0.86)][_d.randi() % 3])
		2:  # Aloe
			for ring: Array in [[9, 0.80, 0.30], [7, 0.62, 0.62], [5, 0.38, 0.84]]:
				for i in int(ring[0]):
					var a := TAU * (i + 0.5 * float(ring[2])) / float(ring[0]) + _s.randf_range(-0.1, 0.1)
					var d := Vector3(cos(a), 0, sin(a))
					var side := Vector3(-d.z, 0, d.x)
					var l := float(ring[1]) * _s.randf_range(0.88, 1.1)
					var y := float(ring[2])
					var g := Color(0.40, 0.53, 0.38).lerp(Color(0.55, 0.62, 0.40), _d.randf())
					var tipc := Color(0.74, 0.50, 0.36)
					var b := d * 0.07 - Vector3(0, 0.03, 0)
					var m := b + d * l * 0.52 + Vector3(0, y * 0.42, 0)
					var t := b + d * l * 0.95 + Vector3(0, y * 0.98, 0)
					for sx: float in [-1.0, 1.0]:
						var nn := (Vector3.UP * 0.8 - d * y * 0.6 + side * sx * -0.5).normalized()
						var lift := Vector3(0, 0.045, 0)
						_face(b, b + side * sx * 0.085 + lift, m + side * sx * 0.070 + lift, _sc(g, 0.62), _sc(g, 0.7), g, nn, nn, nn, 0.4, 0.4)
						_face(b, m + side * sx * 0.070 + lift, m, _sc(g, 0.62), g, _sc(g, 0.88), nn, nn, nn, 0.4, 0.4)
						_face(m, m + side * sx * 0.070 + lift, t, _sc(g, 0.88), g, tipc, nn, nn, nn, 0.4, 0.4)
			for i in 3:
				var a := i * 2.2 + 0.5
				var e := Vector3(cos(a) * 0.22, 1.12 + 0.14 * i, sin(a) * 0.22)
				_limb([Vector3(0, 0.1, 0), e], [0.020, 0.014], Color(0.55, 0.45, 0.30), 3)
				_limb([e - Vector3(0, 0.05, 0), e + Vector3(0, 0.06, 0), e + Vector3(0, 0.34, 0)], [0.03, 0.062, 0.0], Color(0.93, 0.42, 0.18), 5, 0.12, 1.25)
		_:  # trockener Busch
			for i in 17:
				var a := i * 2.4 + _s.randf_range(-0.3, 0.3)
				var d := _s.randf_range(0.25, 0.85)
				var e := Vector3(cos(a) * d, _s.randf_range(0.45, 1.05), sin(a) * d)
				var col := Color(0.66, 0.54, 0.36).lerp(Color(0.54, 0.44, 0.32), _s.randf())
				var way := _curve(Vector3(cos(a), 0, sin(a)) * 0.05 - Vector3(0, 0.1, 0), e, 0.08, 2)
				_limb(way, [0.022, 0.014, 0.0], col, 3)
				for j in 3:
					var o := way[1].lerp(e, 0.28 * j)
					var b := a + _d.randf_range(-1.1, 1.1)
					var q := o + Vector3(cos(b) * 0.26, _d.randf_range(0.10, 0.30), sin(b) * 0.26)
					var sd := Vector3(-sin(b), 0.3, cos(b)) * 0.012
					var nn := Vector3(cos(b), 0.8, sin(b)).normalized()
					_face(o - sd, o + sd, q, col, col, _sc(col, 1.2), nn, nn, nn, 0.0, 0.3)
					if (i + j) % 3 == 0:
						_face(q - sd * 4.0, q + sd * 4.0, q + Vector3(0, 0.10, 0), Color(0.66, 0.60, 0.32), Color(0.66, 0.60, 0.32), Color(0.76, 0.68, 0.38), nn, nn, nn, 0.0, 1.0)


## Kleine Blüte: flache Pyramide
func _bloom(p: Vector3, r: float, col: Color) -> void:
	var t := p + Vector3(0, r * 0.5, 0)
	for i in 4:
		var a := TAU * i / 4.0
		var b := TAU * (i + 1) / 4.0
		_face(p + Vector3(cos(a), 0.55, sin(a)) * r, p + Vector3(cos(b), 0.55, sin(b)) * r, t - Vector3(0, r * 0.55, 0), col, _sc(col, 0.9), _sc(col, 0.72), Vector3.UP, Vector3.UP, Vector3.UP, 0.3, 0.8)


# --- Schilf -----------------------------------------------------------------

func _reed(k: int) -> void:
	_top = 2.2
	_stiff = 0.0
	_gain = 0.75
	var cnt: int = 13 if _lod == 0 else 6
	for i in cnt:
		var a := i * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * (0.05 + 0.40 * sqrt((i + 0.5) / cnt)) - Vector3(0, 0.1, 0)
		var h := _s.randf_range(0.95, 1.65)
		var g := Color(0.36, 0.50, 0.21).lerp(Color(0.64, 0.64, 0.32), _d.randf())
		_blade(p, d, h, h * _d.randf_range(0.14, 0.34), 0.026 if _lod == 0 else 0.045, g)
	var heads: int = 3 if _lod == 0 else 2
	for i in heads:
		var a := i * 1.9 + 0.7
		var p := Vector3(cos(a), 0, sin(a)) * (0.10 + 0.07 * i)
		var e := p * 1.5 + Vector3(0, 1.55 + 0.16 * (i % 3), 0)
		var stem := Color(0.52, 0.56, 0.28)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.012
		var nn := Vector3(cos(a), 0.4, sin(a)).normalized()
		var foot := p - Vector3(0, 0.1, 0)
		if _lod == 0:
			# Runder Stängel: ein flaches Dreieck verschwindet oben und von der Seite
			_limb([foot, e], [0.015, 0.010], stem, 3, 0.0, 1.1)
		else:
			_face(foot - side * 1.6, foot + side * 1.6, e + side, _sc(stem, 0.7), _sc(stem, 0.7), stem, nn, nn, nn, 0.0, 0.5)
			_face(foot - side * 1.6, e + side, e - side, _sc(stem, 0.7), stem, stem, nn, nn, nn, 0.0, 0.5)
		if k == 0:
			var brown := Color(0.45, 0.28, 0.16)
			if _lod == 0:
				_limb([e - Vector3(0, 0.24, 0), e - Vector3(0, 0.21, 0), e - Vector3(0, 0.03, 0), e], [0.010, 0.030, 0.028, 0.008], brown, 4, 0.0, 1.15)
				_face(e - side * 0.5, e + side * 0.5, e + Vector3(0, 0.13, 0), stem, stem, stem, nn, nn, nn, 0.0, 0.5)
			else:
				_face(e - side * 2.4 - Vector3(0, 0.24, 0), e + side * 2.4 - Vector3(0, 0.24, 0), e + Vector3(0, 0.04, 0), brown, brown, brown, nn, nn, nn, 0.0, 0.0)
		else:
			# Papyrus: Schopf aus feinen, überhängenden Strahlen
			var g := Color(0.52, 0.62, 0.28)
			for j in (9 if _lod == 0 else 4):
				var b := TAU * j / (9.0 if _lod == 0 else 4.0) + i
				var dd := Vector3(cos(b), 0, sin(b))
				var sd := Vector3(-dd.z, 0, dd.x) * (0.014 if _lod == 0 else 0.05)
				var m := e + dd * 0.13 + Vector3(0, 0.13, 0)
				var t := e + dd * 0.30 + Vector3(0, _d.randf_range(-0.04, 0.10), 0)
				var up := (Vector3.UP + dd * 0.4).normalized()
				_face(e, m - sd, m + sd, g, _sc(g, 1.1), _sc(g, 1.1), up, up, up, 0.0, 1.0)
				_face(m - sd, m + sd, t, _sc(g, 1.1), _sc(g, 1.1), Color(0.74, 0.68, 0.36), up, up, up, 0.0, 1.0)


## Gebogener Halm aus drei Dreiecken (fern: eins)
func _blade(p: Vector3, d: Vector3, h: float, lean: float, w: float, g: Color) -> void:
	var side := Vector3(-d.z, 0, d.x) * w
	var nn := (d + Vector3(0, 0.7, 0)).normalized()
	var tip := p + d * lean + Vector3(0, h, 0)
	if _lod > 0:
		_face(p - side, p + side, tip, _sc(g, 0.66), _sc(g, 0.66), _sc(g, 1.1), nn, nn, nn, 0.0, 0.8)
		return
	var m := p + d * lean * 0.30 + Vector3(0, h * 0.58, 0)
	_face(p - side, p + side, m + side * 0.8, _sc(g, 0.62), _sc(g, 0.62), g, nn, nn, nn, 0.0, 0.8)
	_face(p - side, m + side * 0.8, m - side * 0.8, _sc(g, 0.62), g, g, nn, nn, nn, 0.0, 0.8)
	_face(m - side * 0.8, m + side * 0.8, tip, g, g, _sc(g, 1.14), nn, nn, nn, 0.0, 0.8)


# --- Gras und Kräuter (grass.gdshader) --------------------------------------

func _gv(p: Vector3, side: Vector3, col: Color, flag: float, t: float) -> void:
	v.append(p)
	n.append(side)
	c.append(col)
	uv.append(Vector2(flag, t))


## Halm: seg Abschnitte, nach außen übergeneigt. Die Farbe kommt je Büschel dazu.
func _stalk(p: Vector3, d: Vector3, h: float, lean: float, w: float, seg: int, col: Color, flag: float) -> void:
	var sd := Vector3(-d.z, 0, d.x)
	for i in seg:
		var t0 := float(i) / seg
		var t1 := float(i + 1) / seg
		var a := p + d * lean * t0 * t0 + Vector3(0, h * (t0 - 0.16 * t0 * t0 * lean / h), 0)
		var b := p + d * lean * t1 * t1 + Vector3(0, h * (t1 - 0.16 * t1 * t1 * lean / h), 0)
		var wa := w * (1.0 - t0 * 0.55)
		var wb := w * (1.0 - t1 * 0.55)
		if i == seg - 1:
			_gv(a - sd * wa, -sd, col, flag, t0)
			_gv(a + sd * wa, sd, col, flag, t0)
			_gv(b, sd, col, flag, t1)
		else:
			_gv(a - sd * wa, -sd, col, flag, t0)
			_gv(a + sd * wa, sd, col, flag, t0)
			_gv(b + sd * wb, sd, col, flag, t1)
			_gv(a - sd * wa, -sd, col, flag, t0)
			_gv(b + sd * wb, sd, col, flag, t1)
			_gv(b - sd * wb, -sd, col, flag, t1)


func _grass() -> void:
	# Grundhalme, in beiden Lagen an derselben Stelle
	for i in (8 if _lod == 0 else 6):
		var a := i * 2.4 + _s.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * _s.randf_range(0.03, 0.46) + Vector3(_s.randf_range(-0.08, 0.08), 0, _s.randf_range(-0.08, 0.08))
		var h := _s.randf_range(0.34, 0.56)
		var g := _s.randf_range(0.88, 1.10)
		_stalk(p, d, h, h * _s.randf_range(0.15, 0.55), 0.014 if _lod == 0 else 0.021, 2 if _lod == 0 else 1, Color(g, g, g * 0.96), 0.5 if _lod == 0 else 0.0)
	if _lod > 0:
		return
	for i in 8:
		var a := i * 2.4 + 1.1 + _d.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * _d.randf_range(0.0, 0.56)
		var h := _d.randf_range(0.20, 0.48)
		var g := _d.randf_range(0.78, 1.08)
		_stalk(p, d, h, h * _d.randf_range(0.2, 0.8), 0.010, 2, Color(g * 0.98, g, g * 0.92), 0.5)
	# Samenstände: dünner Stängel mit Ähre
	for i in 3:
		var a := i * 2.1 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var p := d * 0.07
		var h := _d.randf_range(0.62, 0.80)
		var e := p + d * h * 0.28 + Vector3(0, h * 0.95, 0)
		var sd := Vector3(-d.z, 0, d.x)
		var col := Color(1.0, 0.96, 0.86)
		_gv(p - sd * 0.005, -sd * 0.3, col, 1.0, 0.0)
		_gv(p + sd * 0.005, sd * 0.3, col, 1.0, 0.0)
		_gv(e, sd * 0.3, col, 1.0, 0.95)
		for j in 3:
			var b := p.lerp(e, 0.80 + 0.09 * j)
			var s := 1.0 if j % 2 == 0 else -1.0
			var t := b + d * 0.03 + sd * s * 0.018 + Vector3(0, 0.060, 0)
			var hc := Color(1.08, 0.94, 0.74)
			_gv(b - Vector3(0, 0.03, 0), sd * 0.3, hc, 1.0, 0.95)
			_gv(b + sd * s * 0.012 + Vector3(0, 0.02, 0), sd * 0.3, hc, 1.0, 0.95)
			_gv(t, sd * 0.3, hc, 1.0, 1.0)


## Kräuter und Blumen, nur in der Nähe
func _herb(k: int) -> void:
	var green: Color = [Color(0.44, 0.55, 0.26), Color(0.50, 0.58, 0.30), Color(0.40, 0.52, 0.28)][k]
	for i in 9:
		var a := i * 2.4
		var d := Vector3(cos(a), 0, sin(a))
		_stalk(d * 0.03, d, _s.randf_range(0.10, 0.20), _s.randf_range(0.08, 0.17), 0.028, 2, _sc(green, _s.randf_range(0.8, 1.15)), 0.5)
	var bloom: Color = [Color(0.98, 0.80, 0.24), Color(0.98, 0.96, 0.90), Color(0.70, 0.50, 0.84)][k]
	for i in ([6, 5, 5][k] as int):
		var a := i * 2.4 + 0.8
		var d := Vector3(cos(a), 0, sin(a))
		var h := _s.randf_range(0.20, 0.36)
		var p := d * _s.randf_range(0.03, 0.12)
		_stalk(p, d, h, h * 0.25, 0.007, 1, green, 0.5)
		var e := p + d * h * 0.25 + Vector3(0, h * 0.96, 0)
		if k == 2:
			# Kerze aus kleinen Blüten
			for j in 5:
				var b := e - Vector3(0, 0.032 * j - 0.03, 0)
				var q := Vector3(cos(j * 2.4), 0.3, sin(j * 2.4)) * (0.018 + 0.006 * j)
				_gv(b + q, Vector3.UP, _sc(bloom, 1.15), 0.7, 1.0)
				_gv(b - Vector3(q.z, 0.01, -q.x), Vector3.UP, bloom, 0.7, 1.0)
				_gv(b + Vector3(q.z, -0.01, -q.x), Vector3.UP, _sc(bloom, 0.85), 0.7, 1.0)
			continue
		for j in 5:
			var b := TAU * j / 5.0
			var q := Vector3(cos(b), 0.25, sin(b)) * 0.042
			var sd := Vector3(-sin(b), 0, cos(b)) * 0.018
			_gv(e, Vector3.UP, Color(0.90, 0.60, 0.16) if k == 1 else _sc(bloom, 0.8), 0.7, 1.0)
			_gv(e + q - sd, Vector3.UP, bloom, 0.7, 1.0)
			_gv(e + q + sd, Vector3.UP, bloom, 0.7, 1.0)
