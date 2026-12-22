class_name MeshKit
extends RefCounted
## Kleiner Baukasten für flach schattierte Low-Poly-Meshes mit Vertexfarben.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var xf := Transform3D.IDENTITY
var jitter := 0.05
var _i := 0

static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
		_mat.metallic_specular = 0.2
	return _mat


## Dreieck, dessen Vorderseite von `inside` weg zeigt.
func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, inside: Vector3) -> void:
	var nn := (b - a).cross(d - a)
	if nn.length_squared() < 1e-12:
		return
	nn = nn.normalized()
	if nn.dot((a + b + d) / 3.0 - inside) < 0.0:
		nn = -nn
		var t := b
		b = d
		d = t
	_i += 1
	var s := 1.0 + (float((_i * 7919) % 13) / 13.0 - 0.5) * jitter * 2.0
	var cc := Color(col.r * s, col.g * s, col.b * s, col.a)
	var wn := (xf.basis * nn).normalized()
	for p: Vector3 in [a, d, b]:
		v.append(xf * p)
		n.append(wn)
		c.append(cc)


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, inside: Vector3) -> void:
	tri(a, b, d, col, inside)
	tri(a, d, e, col, inside)


## Beliebiger Quader aus 8 Ecken: 0-3 unten, 4-7 oben (gleiche Reihenfolge).
func hexa(p: Array[Vector3], col: Color) -> void:
	var m := Vector3.ZERO
	for q in p:
		m += q / 8.0
	quad(p[0], p[1], p[2], p[3], col, m)
	quad(p[4], p[5], p[6], p[7], col, m)
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], col, m)


func box(center: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	frustum(center - Basis.from_euler(rot) * Vector3(0, size.y * 0.5, 0), Vector2(size.x, size.z), Vector2(size.x, size.z), size.y, col, Vector2.ZERO, rot)


func frustum(base: Vector3, bottom: Vector2, top: Vector2, h: float, col: Color, shift := Vector2.ZERO, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	var p: Array[Vector3] = []
	for s: Array in [[bottom, 0.0, Vector2.ZERO], [top, h, shift]]:
		var sz: Vector2 = s[0] * 0.5
		var o: Vector2 = s[2]
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(base + b * Vector3(q.x * sz.x + o.x, s[1], q.y * sz.y + o.y))
	hexa(p, col)


func cyl(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 6, cap_col := Color.TRANSPARENT) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.8 else Vector3.UP).normalized()
	var w := ax.cross(u)
	var m := (a + b) * 0.5
	var cc := col if cap_col.a == 0.0 else cap_col
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var d0 := u * cos(t0) + w * sin(t0)
		var d1 := u * cos(t1) + w * sin(t1)
		quad(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, col, m)
		tri(a, a + d0 * ra, a + d1 * ra, cc, m)
		tri(b, b + d0 * rb, b + d1 * rb, cc, m)


## Unregelmäßige Kugel mit Ringen
func blob(center: Vector3, radii: Vector3, col: Color, sides := 7, rings := 4, rough := 0.12, sd := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var g: Array = []
	for r in rings + 1:
		var th := PI * r / rings
		var row: Array[Vector3] = []
		var pole := center + Vector3(0, cos(th) * radii.y, 0)
		for s in sides:
			if r == 0 or r == rings:
				row.append(pole)
				continue
			var a := TAU * (s + 0.5 * (r % 2)) / sides
			var k := 1.0 + rng.randf_range(-rough, rough)
			row.append(center + Vector3(cos(a) * sin(th) * radii.x, cos(th) * radii.y, sin(a) * sin(th) * radii.z) * k)
		g.append(row)
	for r in rings:
		for s in sides:
			var t := (s + 1) % sides
			quad(g[r][s], g[r][t], g[r + 1][t], g[r + 1][s], col, center)


## Mantelfläche oder Kreisring ohne Deckel; out = +1 nach außen, -1 nach innen sichtbar.
func band(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 24, out := 1.0) -> void:
	var ax := Vector3.RIGHT if a.is_equal_approx(b) else (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u).normalized()
	var l := a.distance_to(b)
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var d0 := u * cos(t0) + w * sin(t0)
		var d1 := u * cos(t1) + w * sin(t1)
		var nn := ((d0 + d1) * 0.5 * l + ax * (ra - rb)).normalized() * out
		quad_n(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, col, nn)


## Dreieck mit vorgegebener Außenrichtung (für nicht konvexe Teile).
func tri_n(a: Vector3, b: Vector3, d: Vector3, col: Color, out: Vector3) -> void:
	tri(a, b, d, col, (a + b + d) / 3.0 - out)


func quad_n(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, out: Vector3) -> void:
	tri_n(a, b, d, col, out)
	tri_n(a, d, e, col, out)


## Seitenprofil (x = Längsachse z, y = Höhe) quer extrudiert, Außenkante gefast.
func extrude(pr: PackedVector2Array, x0: float, x1: float, ch: float, col: Color) -> void:
	if Geometry2D.is_polygon_clockwise(pr):
		pr = pr.duplicate()
		pr.reverse()
	var cnt := pr.size()
	var nrm := PackedVector2Array()
	for i in cnt:
		var e := (pr[(i + 1) % cnt] - pr[i]).normalized()
		nrm.append(Vector2(e.y, -e.x))
	var ins := PackedVector2Array()
	for i in cnt:
		var m := (nrm[i] + nrm[(i + cnt - 1) % cnt]).normalized()
		ins.append(pr[i] - m * ch / maxf(m.dot(nrm[i]), 0.5))
	var sx := signf(x1 - x0)
	var xm := x1 - sx * ch
	for i in cnt:
		var j := (i + 1) % cnt
		var o := Vector3(0, nrm[i].y, nrm[i].x)
		quad_n(Vector3(x0, pr[i].y, pr[i].x), Vector3(x0, pr[j].y, pr[j].x), Vector3(xm, pr[j].y, pr[j].x), Vector3(xm, pr[i].y, pr[i].x), col, o)
		quad_n(Vector3(xm, pr[i].y, pr[i].x), Vector3(xm, pr[j].y, pr[j].x), Vector3(x1, ins[j].y, ins[j].x), Vector3(x1, ins[i].y, ins[i].x), col, (o + Vector3(sx, 0, 0)).normalized())
	var ix := Geometry2D.triangulate_polygon(ins)
	for i in range(0, ix.size(), 3):
		tri_n(Vector3(x1, ins[ix[i]].y, ins[ix[i]].x), Vector3(x1, ins[ix[i + 1]].y, ins[ix[i + 1]].x), Vector3(x1, ins[ix[i + 2]].y, ins[ix[i + 2]].x), col, Vector3(sx, 0, 0))


## Quader mit gefasten Längskanten oben und rundum.
func bevel(center: Vector3, size: Vector3, ch: float, col: Color) -> void:
	var s := size
	var b := center - Vector3(0, s.y * 0.5, 0)
	var small := Vector2(s.x - ch * 2.0, s.z - ch * 2.0)
	var full := Vector2(s.x, s.z)
	frustum(b, small, full, ch, col)
	frustum(b + Vector3(0, ch, 0), full, full, s.y - ch * 2.0, col)
	frustum(b + Vector3(0, s.y - ch, 0), full, small, ch, col)


func tube(pts: Array[Vector3], r: float, col: Color, sides := 7) -> void:
	for i in pts.size() - 1:
		cyl(pts[i], pts[i + 1], r, r, col, sides)
	for i in range(1, pts.size() - 1):
		blob(pts[i], Vector3.ONE * r * 1.04, col, sides, 4, 0.0)


func ring(center: Vector3, axis: Vector3, radius: float, r: float, col: Color, seg := 16, sides := 5) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := axis.cross(u).normalized()
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		cyl(center + (u * cos(a) + w * sin(a)) * radius, center + (u * cos(b) + w * sin(b)) * radius, r, r, col, sides)


func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material())
	return m


func instance() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = commit()
	return mi
