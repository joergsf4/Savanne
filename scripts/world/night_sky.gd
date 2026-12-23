class_name NightSky
extends MeshInstance3D
## Sternenhimmel: die hellsten echten Sterne nach Katalog, dazu Tausende schwache, dichter zur
## Milchstraße hin. Alles dreht sich einmal am Tag um den Himmelspol, wie knapp südlich des Äquators.

const LAT := -0.052                    ## etwa 3 Grad Süd
const FAINT := 9000
# Rektaszension (Stunden), Deklination (Grad), Helligkeit (klein = hell), Farbindex B-V
const BRIGHT: Array[float] = [
	6.752, -16.72, -1.46, 0.0, 6.399, -52.70, -0.74, 0.15, 14.660, -60.83, -0.27, 0.71, 14.261, 19.18, -0.05, 1.23,
	18.616, 38.78, 0.03, 0.0, 5.278, 46.00, 0.08, 0.80, 5.242, -8.20, 0.13, -0.03, 7.655, 5.22, 0.34, 0.42,
	1.629, -57.24, 0.46, -0.16, 5.919, 7.41, 0.50, 1.85, 14.064, -60.37, 0.61, -0.23, 19.846, 8.87, 0.76, 0.22,
	12.443, -63.10, 0.76, -0.24, 4.599, 16.51, 0.86, 1.54, 16.490, -26.43, 0.96, 1.83, 13.420, -11.16, 0.97, -0.23,
	7.755, 28.03, 1.14, 1.00, 22.961, -29.62, 1.16, 0.09, 20.690, 45.28, 1.25, 0.09, 12.795, -59.69, 1.25, -0.23,
	10.140, 11.97, 1.39, -0.11, 6.977, -28.97, 1.50, -0.21, 7.577, 31.89, 1.58, 0.03, 12.519, -57.11, 1.63, 1.59,
	17.560, -37.10, 1.62, -0.22, 5.418, 6.35, 1.64, -0.22, 5.438, 28.61, 1.65, -0.13, 9.220, -69.72, 1.67, 0.0,
	5.604, -1.20, 1.69, -0.18, 22.137, -46.96, 1.74, -0.13, 5.679, -1.94, 1.77, -0.21, 12.900, 55.96, 1.77, -0.02,
	3.405, 49.86, 1.79, 0.48, 11.062, 61.75, 1.79, 1.07, 8.159, -47.34, 1.83, -0.22, 7.140, -26.39, 1.84, 0.68,
	18.403, -34.38, 1.85, -0.03, 13.792, 49.31, 1.86, -0.19, 8.375, -59.51, 1.86, 1.28, 17.622, -43.00, 1.87, 0.40,
	5.992, 44.95, 1.90, 0.03, 16.811, -69.03, 1.92, 1.44, 6.629, 16.40, 1.92, 0.0, 20.427, -56.74, 1.94, -0.20,
	8.745, -54.71, 1.96, 0.04, 6.378, -17.96, 1.98, -0.23, 9.460, -8.66, 1.98, 1.44, 2.120, 23.46, 2.00, 1.15,
	2.530, 89.26, 1.98, 0.60, 18.921, -26.30, 2.02, -0.22, 0.727, -17.99, 2.02, 1.02, 14.111, -36.37, 2.06, 1.01,
	5.796, -9.67, 2.09, -0.17, 0.140, 29.09, 2.06, -0.11, 1.162, 35.62, 2.05, 1.58, 17.582, 12.56, 2.07, 0.15,
	14.845, 74.16, 2.08, 1.47, 22.711, -46.88, 2.10, 1.60, 3.136, 40.96, 2.12, -0.05, 11.818, 14.57, 2.13, 0.09,
	12.692, -48.96, 2.17, -0.01, 20.371, 40.26, 2.20, 0.68, 9.133, -43.43, 2.21, 1.66, 0.675, 56.54, 2.23, 1.17,
	5.533, -0.30, 2.23, -0.22, 15.578, 26.71, 2.23, -0.02, 17.943, 51.49, 2.23, 1.52, 8.060, -40.00, 2.25, -0.26,
	9.285, -59.28, 2.25, 0.18, 2.065, 42.33, 2.26, 1.37, 0.153, 59.15, 2.27, 0.34, 16.836, -34.29, 2.29, 1.15,
	13.665, -53.47, 2.30, -0.22, 16.006, -22.62, 2.32, -0.12, 14.592, -42.16, 2.35, -0.19, 14.699, -47.39, 2.30, -0.20,
	11.031, 56.38, 2.37, -0.02, 14.750, 27.07, 2.37, 0.97, 21.736, 9.88, 2.39, 1.53, 17.708, -39.03, 2.41, -0.22,
	0.438, -42.31, 2.39, 1.09, 17.173, -15.72, 2.43, 0.06, 23.063, 28.08, 2.42, 1.67, 7.402, -29.30, 2.45, -0.08,
	21.310, 62.59, 2.44, 0.22, 9.368, -55.01, 2.50, -0.18, 23.079, 15.21, 2.49, -0.04, 0.945, 60.72, 2.47, -0.15,
	3.038, 4.09, 2.53, 1.64, 16.619, -10.57, 2.56, 0.02, 13.926, -47.29, 2.55, -0.22, 11.235, 20.52, 2.56, 0.12,
	5.545, -17.82, 2.58, 0.21, 12.263, -17.54, 2.59, -0.11, 12.139, -50.72, 2.60, -0.12, 19.044, -29.88, 2.60, 0.08,
	16.091, -19.81, 2.62, -0.07, 5.661, -34.07, 2.64, -0.12, 15.283, -9.38, 2.61, -0.11, 15.738, 6.43, 2.65, 1.17,
	14.848, -16.04, 2.75, 0.15, 15.981, -26.11, 2.89, -0.19, 16.353, -25.59, 2.89, 0.13, 16.598, -28.22, 2.82, -0.25,
	17.202, -43.24, 3.33, 0.41, 16.910, -42.36, 3.62, 1.37, 16.864, -38.05, 3.00, -0.20, 17.793, -40.13, 2.99, 0.51,
	17.512, -37.30, 2.69, -0.22, 18.350, -29.83, 2.70, 1.38, 18.466, -25.42, 2.81, 1.04, 18.097, -30.42, 2.99, 1.00,
	18.761, -26.99, 3.17, -0.11, 19.116, -27.67, 3.32, 1.19, 18.294, -36.76, 3.11, 1.56, 12.252, -58.75, 2.80, -0.23,
	12.356, -60.40, 3.59, 1.42, 12.620, -69.14, 2.69, -0.20, 12.771, -68.11, 3.05, -0.18, 15.315, -68.68, 2.89, 0.0,
	15.919, -63.43, 2.85, 0.29, 17.531, -49.88, 2.95, -0.17, 17.422, -55.53, 2.85, 1.46, 13.343, -36.71, 2.75, 0.04,
	5.586, -5.91, 2.77, -0.24, 5.408, -2.40, 3.36, -0.17, 5.585, 9.93, 3.39, -0.18, 5.130, -5.09, 2.79, 0.13,
	3.791, 24.11, 2.87, -0.09, 3.819, 24.05, 3.63, -0.08, 3.748, 24.11, 3.70, -0.11, 3.763, 24.37, 3.87, -0.07,
	3.772, 23.95, 4.18, -0.06, 4.477, 15.87, 3.40, 0.18, 4.330, 15.63, 3.65, 0.99, 4.382, 17.54, 3.76, 0.98,
	4.477, 19.18, 3.53, 1.01, 19.771, 10.61, 2.72, 1.52, 19.922, 6.41, 3.71, 0.86, 19.512, 27.96, 3.08, 1.13,
	19.749, 45.13, 2.87, -0.03, 20.770, 33.97, 2.46, 1.03, 21.784, -16.13, 2.87, 0.29, 1.933, 20.81, 2.64, 0.13,
	10.716, -64.39, 2.76, -0.22, 9.785, -65.07, 2.96, 0.27, 10.779, -49.42, 2.69, 0.90, 7.286, -37.10, 2.70, 1.62,
]

static var _mesh: ArrayMesh
var mat := ShaderMaterial.new()
var _view: SubViewport


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	mat.shader = load("res://shaders/stars.gdshader")
	mat.render_priority = -100
	if DisplayServer.get_name() == "headless":
		return
	if _mesh == null:
		_mesh = _build()
	mesh = _mesh
	material_override = mat
	_view = SubViewport.new()
	_view.size = Vector2i(4096, 1024)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := ColorRect.new()
	r.size = _view.size
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/milky_way.gdshader")
	r.material = m
	_view.add_child(r)
	add_child(_view)


func milky() -> Texture2D:
	return _view.get_texture() if _view != null else null


static func _eq(ra: float, de: float) -> Vector3:
	return Vector3(cos(de) * cos(ra), cos(de) * sin(ra), sin(de))


## Achsen der galaktischen Koordinaten, gemessen am Himmelsäquator
static func _gal() -> Basis:
	var z := _eq(deg_to_rad(192.86), deg_to_rad(27.13))
	var x := _eq(deg_to_rad(266.40), deg_to_rad(-28.94))
	x = (x - z * x.dot(z)).normalized()
	return Basis(x, z.cross(x), z)


## Himmelsäquator -> Welt (Osten +X, Süden +Z) zur Spielzeit
static func turn(day: int, clock: float) -> Basis:
	var l := (clock - 4.8 + day * 0.0657) / 24.0 * TAU
	return Basis(
		Vector3(-sin(l), cos(l) * cos(LAT), cos(l) * sin(LAT)),
		Vector3(cos(l), sin(l) * cos(LAT), sin(l) * sin(LAT)),
		Vector3(0.0, sin(LAT), -cos(LAT)))


## Welt -> galaktisch
static func galaxy(b: Basis) -> Basis:
	return (b * _gal()).transposed()


static func _tint(bv: float) -> Color:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.42, 0.65, 1.0])
	g.colors = PackedColorArray([Color(0.62, 0.74, 1.0), Color(0.85, 0.91, 1.0), Color(1.0, 0.97, 0.88), Color(1.0, 0.83, 0.62), Color(1.0, 0.62, 0.38)])
	return g.sample(clampf((bv + 0.3) / 2.1, 0.0, 1.0))


static func _build() -> ArrayMesh:
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var put := func(d: Vector3, mag: float, c: Color) -> void:
		var n := pos.size()
		var sd := rng.randf()
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			pos.append(d)
			col.append(c)
			uv.append(q)
			uv2.append(Vector2(mag, sd))
		idx.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))
	for i in range(0, BRIGHT.size(), 4):
		put.call(_eq(BRIGHT[i] / 24.0 * TAU, deg_to_rad(BRIGHT[i + 1])), BRIGHT[i + 2], _tint(BRIGHT[i + 3]))
	var tints: Array[Color] = []
	for i in 12:
		tints.append(_tint(-0.25 + i * 0.15))
	var gal := _gal()
	for i in FAINT:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if i % 5 > 1:
			# Diese hier gehören zur Scheibe der Milchstraße
			var l := rng.randf() * TAU if i % 5 == 2 else rng.randfn(0.0, 1.0)
			var b := rng.randfn(0.0, 0.17)
			d = gal * _eq(l, b)
		# Je schwächer, desto zahlreicher
		var mag := maxf(3.3, 6.9 + log(maxf(rng.randf(), 1e-5)) * 0.95)
		put.call(d, mag, tints[mini(int(absf(rng.randfn(3.0, 2.6))), 11)])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
