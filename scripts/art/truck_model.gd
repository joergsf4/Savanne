class_name TruckModel
extends Node3D
## Der Geländewagen als Schaustück: Karosserie, Fahrwerk, Innenraum, Leuchten. Vorne ist -Z,
## der Nullpunkt liegt auf Höhe der Radnaben in der Mitte des Radstands.

const PAINT := Color(0.38, 0.54, 0.44)
const PAINT_D := Color(0.27, 0.39, 0.32)
const CREAM := Color(0.95, 0.90, 0.77)
const BLACK := Color(0.075, 0.075, 0.08)
const TRIM := Color(0.14, 0.14, 0.15)
const STEEL := Color(0.62, 0.63, 0.64)
const CHROME := Color(0.88, 0.88, 0.86)
const ORANGE := Color(0.90, 0.42, 0.14)
const LEATHER := Color(0.52, 0.31, 0.18)
const WOOD := Color(0.50, 0.32, 0.18)
const RUST := Color(0.30, 0.20, 0.15)

const AX_F := -1.375
const AX_R := 1.375
const ARCH := 0.555
const X_OUT := 0.86           ## halbe Breite an der Gürtellinie
const X_TOP := 0.765          ## halbe Breite an der Dachkante
const Y_SILL := 0.15
const Y_BELT := 0.93
const Y_ROOF := 1.47

const GLYPHS := {
	"A": "010101111101101", "C": "111100100100111", "E": "111100110100111", "I": "111010010010111", "K": "101101110101101",
	"M": "101111111101101", "O": "111101101101111", "R": "110101110101101", "S": "111100111001111", "T": "111010010010010",
	"U": "101101101101111", "Y": "101101010010010", "Z": "111001010100111", "6": "111100111101111", "0": "111101101101111",
	"4": "101101111001001", "-": "000000111000000", " ": "000000000000000",
}

static var _mats: Dictionary = {}

var glass: MeshInstance3D
var steering := Node3D.new()
var axles: Array[Node3D] = []
var _head: StandardMaterial3D
var _tail: StandardMaterial3D
var _rev: StandardMaterial3D
var _dash: StandardMaterial3D
var _antenna: Node3D
var _liner: StandardMaterial3D
var _dangle: Array[Node3D] = []   ## Würfel am Spiegel
var _nod: Node3D                  ## Kopf der Wackelgiraffe
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _nod_a := Vector2.ZERO
var _nod_v := Vector2.ZERO
var _radio_lit: StandardMaterial3D
var _radio_txt: Array[Label3D] = []
var _needles: Dictionary = {}
var _kits: Dictionary = {}


static func mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/paint.gdshader")
	var v: Array = {"paint": [0.30, 0.0, 0.85], "trim": [0.62, 0.0, 0.0], "metal": [0.36, 0.75, 0.0], "chrome": [0.14, 0.95, 0.0], "rubber": [0.90, 0.0, 0.0], "cloth": [0.85, 0.0, 0.0]}[kind]
	m.set_shader_parameter("rough", v[0])
	m.set_shader_parameter("metal", v[1])
	m.set_shader_parameter("coat", v[2])
	_mats[kind] = m
	return m


static func set_dirt(dirt: float, wet: float) -> void:
	for k: String in ["paint", "trim", "metal", "chrome", "rubber"]:
		(mat(k) as ShaderMaterial).set_shader_parameter("dirt", dirt)
		(mat(k) as ShaderMaterial).set_shader_parameter("wet", wet)


static func _kit() -> MeshKit:
	var k := MeshKit.new()
	k.jitter = 0.0
	return k


static func _mesh(k: MeshKit, m: Material) -> MeshInstance3D:
	var mi := k.instance()
	mi.material_override = m
	return mi


func _k(kind: String) -> MeshKit:
	if not _kits.has(kind):
		_kits[kind] = _kit()
	return _kits[kind]


func _init() -> void:
	_body()
	_front()
	_cabin()
	_rear()
	_sides()
	_under()
	_interior()
	for kind: String in _kits:
		add_child(_mesh(_kits[kind], mat(kind)))
	_lamps()
	_glass()
	_axles()
	_antenna_node()
	_fluff()


# --- Karosserie -------------------------------------------------------------

static func _arc(cz: float, r: float, y0: float, seg: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	var a0 := asin(y0 / r)
	for i in seg + 1:
		var a := PI - a0 - (PI - 2.0 * a0) * i / seg
		o.append(Vector2(cz + cos(a) * r, sin(a) * r))
	return o


## +1 oder -1, damit Kantennormalen des Profils nach außen zeigen
static func _winding(pr: PackedVector2Array) -> float:
	return 1.0 if not Geometry2D.is_polygon_clockwise(pr) else -1.0


func _body() -> void:
	var p := _k("paint")
	var t := _k("trim")
	for sx: float in [-1.0, 1.0]:
		# Seitenwand aus einem Stück mit ausgeschnittenen Radhäusern
		var pr := PackedVector2Array([Vector2(-1.99, 0.80), Vector2(-1.99, 0.30), Vector2(-1.955, Y_SILL)])
		pr.append_array(_arc(AX_F, ARCH, Y_SILL, 12))
		pr.append_array(_arc(AX_R, ARCH, Y_SILL, 12))
		pr.append_array(PackedVector2Array([Vector2(2.03, 0.20), Vector2(2.10, 0.34), Vector2(2.10, Y_BELT), Vector2(-0.80, Y_BELT), Vector2(-0.88, 0.84), Vector2(-1.90, 0.84)]))
		p.extrude(pr, sx * 0.80, sx * X_OUT, 0.022, PAINT)
		# Vor und hinter der Kabine reicht die Wand weiter nach innen
		for i in pr.size():
			var e0 := pr[i]
			var e1 := pr[(i + 1) % pr.size()]
			var em := (e0 + e1) * 0.5
			if maxf(e0.x, e1.x) > -0.79 and minf(e0.x, e1.x) < 2.02 or minf(em.distance_to(Vector2(AX_F, 0)), em.distance_to(Vector2(AX_R, 0))) < ARCH + 0.01:
				continue
			var ed := e1 - e0
			p.quad_n(Vector3(sx * 0.60, e0.y, e0.x), Vector3(sx * 0.60, e1.y, e1.x), Vector3(sx * 0.80, e1.y, e1.x), Vector3(sx * 0.80, e0.y, e0.x), PAINT, Vector3(0, -ed.x, ed.y) * _winding(pr))
		# Radhausschalen
		for cz: float in [AX_F, AX_R]:
			var arc := _arc(cz, ARCH + 0.004, Y_SILL, 12)
			for i in arc.size() - 1:
				var a := arc[i]
				var b := arc[i + 1]
				var o := Vector3(0, cz * 0.0 - (a.y + b.y) * 0.5, cz - (a.x + b.x) * 0.5)
				t.quad_n(Vector3(sx * 0.44, a.y, a.x), Vector3(sx * 0.44, b.y, b.x), Vector3(sx * 0.82, b.y, b.x), Vector3(sx * 0.82, a.y, a.x), BLACK, o)
				# Kotflügelverbreiterung
				var c := Vector2(cz, 0)
				var a2 := c + (a - c) * 1.115
				var b2 := c + (b - c) * 1.115
				var am := c + (a - c) * 1.03
				var bm := c + (b - c) * 1.03
				t.hexa([Vector3(sx * 0.80, a.y, a.x), Vector3(sx * 0.80, b.y, b.x), Vector3(sx * 0.80, b2.y, b2.x), Vector3(sx * 0.80, a2.y, a2.x),
					Vector3(sx * 0.935, am.y, am.x), Vector3(sx * 0.935, bm.y, bm.x), Vector3(sx * 0.872, b2.y, b2.x), Vector3(sx * 0.872, a2.y, a2.x)] as Array[Vector3], TRIM)
			for q: Vector2 in [arc[3], arc[6], arc[9]]:
				var d := (q - Vector2(cz, 0)).normalized() * 0.594
				_k("metal").cyl(Vector3(sx * 0.895, d.y, cz + d.x), Vector3(sx * 0.912, d.y, cz + d.x), 0.011, 0.011, STEEL, 6)
			# Schmutzfänger
			t.box(Vector3(sx * 0.775, -0.02, cz + 0.555), Vector3(0.26, 0.34, 0.012), BLACK, Vector3(-0.08, 0, 0))
	# Motorraum, Spritzwand, Wannenboden
	t.box(Vector3(0, 0.46, -1.36), Vector3(0.90, 0.62, 1.16), BLACK)
	t.box(Vector3(0, 0.36, 1.375), Vector3(0.89, 0.44, 1.16), BLACK)
	t.box(Vector3(0, 0.24, 0.05), Vector3(1.62, 0.10, 1.70), BLACK)
	t.box(Vector3(0, 0.60, 1.445), Vector3(1.60, 0.06, 1.29), TRIM)
	t.box(Vector3(0, 0.42, 0.822), Vector3(1.60, 0.36, 0.03), TRIM)
	# Haube: gewölbt, mit Mittelfeld
	var h0: Array[Vector3] = [Vector3(-0.66, 0.80, -1.975), Vector3(0.66, 0.80, -1.975), Vector3(0.70, 0.84, -0.84), Vector3(-0.70, 0.84, -0.84),
		Vector3(-0.585, 0.888, -1.90), Vector3(0.585, 0.888, -1.90), Vector3(0.63, 0.945, -0.84), Vector3(-0.63, 0.945, -0.84)]
	p.hexa(h0, PAINT)
	p.hexa([Vector3(-0.36, 0.885, -1.86), Vector3(0.36, 0.885, -1.86), Vector3(0.44, 0.940, -0.86), Vector3(-0.44, 0.940, -0.86),
		Vector3(-0.31, 0.915, -1.80), Vector3(0.31, 0.915, -1.80), Vector3(0.39, 0.972, -0.88), Vector3(-0.39, 0.972, -0.88)] as Array[Vector3], PAINT)
	# Lufthutze und Schlitze auf der Haube
	for i in 5:
		t.box(Vector3(0.0, 0.953 + i * 0.0045, -1.20 + i * 0.055), Vector3(0.34, 0.012, 0.022), BLACK, Vector3(-0.05, 0, 0))
	for sx: float in [-1.0, 1.0]:
		# Haubenscharniere, Halter und Fugen
		t.box(Vector3(sx * 0.50, 0.957, -0.85), Vector3(0.10, 0.018, 0.09), TRIM)
		_k("metal").box(Vector3(sx * 0.69, 0.850, -1.70), Vector3(0.05, 0.03, 0.10), STEEL)
		t.box(Vector3(sx * 0.665, 0.843, -1.40), Vector3(0.012, 0.012, 1.10), BLACK)
		# Riffelblech auf den Kotflügeln
		_k("metal").box(Vector3(sx * 0.765, 0.846, -1.38), Vector3(0.155, 0.010, 0.86), STEEL.darkened(0.25))
		for i in 9:
			_k("metal").box(Vector3(sx * 0.765, 0.854, -1.76 + i * 0.095), Vector3(0.11, 0.006, 0.018), STEEL, Vector3(0, 0.6 if i % 2 == 0 else -0.6, 0))
	# Windlauf
	t.box(Vector3(0, 0.935, -0.835), Vector3(1.40, 0.03, 0.10), BLACK)


func _front() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	var m := _k("metal")
	# Bug mit eingelassenem Grill
	p.box(Vector3(0, 0.74, -1.945), Vector3(1.24, 0.13, 0.09), PAINT)
	p.box(Vector3(0, 0.315, -1.945), Vector3(1.24, 0.13, 0.09), PAINT)
	for sx: float in [-1.0, 1.0]:
		p.box(Vector3(sx * 0.545, 0.53, -1.945), Vector3(0.15, 0.32, 0.09), PAINT)
		p.box(Vector3(sx * 0.63, 0.53, -1.93), Vector3(0.06, 0.55, 0.10), PAINT)
	t.box(Vector3(0, 0.53, -1.92), Vector3(0.96, 0.32, 0.05), BLACK)
	for i in 5:
		t.box(Vector3(0, 0.410 + i * 0.060, -1.965), Vector3(0.62, 0.020, 0.045), TRIM.lightened(0.10), Vector3(0.45, 0, 0))
	for sx: float in [-1.0, 1.0]:
		t.box(Vector3(sx * 0.325, 0.53, -1.975), Vector3(0.026, 0.33, 0.05), TRIM)
	# Rahmen und Schriftzug
	c.box(Vector3(0, 0.700, -1.988), Vector3(0.66, 0.014, 0.016), CHROME)
	c.box(Vector3(0, 0.360, -1.988), Vector3(0.66, 0.014, 0.016), CHROME)
	_text(c, "COZY", Vector3(0, 0.545, -2.000), 0.030, CHROME, true)
	for sx: float in [-1.0, 1.0]:
		var hp := Vector3(sx * 0.465, 0.545, -1.95)
		t.cyl(hp, hp + Vector3(0, 0, -0.045), 0.135, 0.135, BLACK, 18)
		c.ring(hp + Vector3(0, 0, -0.050), Vector3.BACK, 0.122, 0.013, CHROME, 20)
		# Blinker und Standlicht
		t.cyl(Vector3(sx * 0.735, 0.60, -1.98), Vector3(sx * 0.735, 0.60, -2.005), 0.052, 0.052, BLACK, 12)
		t.cyl(Vector3(sx * 0.735, 0.47, -1.98), Vector3(sx * 0.735, 0.47, -2.005), 0.040, 0.040, BLACK, 12)
	# Stoßstange aus Stahl mit Schrägen
	t.hexa([Vector3(-0.62, 0.075, -2.10), Vector3(0.62, 0.075, -2.10), Vector3(0.62, 0.075, -2.02), Vector3(-0.62, 0.075, -2.02),
		Vector3(-0.70, 0.27, -2.15), Vector3(0.70, 0.27, -2.15), Vector3(0.70, 0.27, -2.00), Vector3(-0.70, 0.27, -2.00)] as Array[Vector3], TRIM)
	for sx: float in [-1.0, 1.0]:
		t.hexa([Vector3(sx * 0.60, 0.12, -2.10), Vector3(sx * 0.86, 0.17, -2.00), Vector3(sx * 0.86, 0.17, -1.93), Vector3(sx * 0.60, 0.12, -2.00),
			Vector3(sx * 0.68, 0.27, -2.15), Vector3(sx * 0.93, 0.27, -2.02), Vector3(sx * 0.93, 0.27, -1.93), Vector3(sx * 0.68, 0.27, -2.00)] as Array[Vector3], TRIM)
		# Bergeösen mit Schäkel
		m.box(Vector3(sx * 0.44, 0.17, -2.16), Vector3(0.026, 0.09, 0.09), STEEL.darkened(0.3))
		m.ring(Vector3(sx * 0.44, 0.125, -2.205), Vector3.RIGHT, 0.042, 0.011, ORANGE, 12)
		# Zusatzscheinwerfer auf dem Bügel
		t.cyl(Vector3(sx * 0.25, 0.80, -2.115), Vector3(sx * 0.25, 0.80, -2.185), 0.080, 0.098, BLACK, 16)
		c.ring(Vector3(sx * 0.25, 0.80, -2.188), Vector3.BACK, 0.094, 0.009, CHROME, 18)
		t.tube([Vector3(sx * 0.33, 0.25, -2.10), Vector3(sx * 0.33, 0.60, -2.12), Vector3(sx * 0.27, 0.70, -2.12), Vector3(0, 0.70, -2.12)] as Array[Vector3], 0.024, BLACK, 8)
		t.tube([Vector3(sx * 0.33, 0.58, -2.12), Vector3(sx * 0.33, 0.50, -1.97)] as Array[Vector3], 0.016, BLACK, 6)
	# Winde: Trommel mit aufgewickeltem Seil, Motor, Seilfenster
	t.box(Vector3(0, 0.285, -2.14), Vector3(0.60, 0.022, 0.30), TRIM)
	for i in 9:
		m.cyl(Vector3(-0.128 + i * 0.032, 0.37, -2.15), Vector3(-0.098 + i * 0.032, 0.37, -2.15), 0.058 + 0.006 * (i % 2), 0.058 + 0.006 * (i % 2), ORANGE.darkened(0.12), 12)
	for sx: float in [-1.0, 1.0]:
		t.cyl(Vector3(sx * 0.150, 0.37, -2.15), Vector3(sx * 0.172, 0.37, -2.15), 0.085, 0.085, BLACK, 14)
		t.cyl(Vector3(sx * 0.172, 0.37, -2.15), Vector3(sx * 0.285, 0.37, -2.15), 0.066, 0.060, TRIM.lightened(0.06), 12)
	m.box(Vector3(0, 0.345, -2.300), Vector3(0.34, 0.020, 0.030), STEEL)
	m.box(Vector3(0, 0.425, -2.300), Vector3(0.34, 0.020, 0.030), STEEL)
	for sx: float in [-0.16, 0.16]:
		m.cyl(Vector3(sx, 0.345, -2.300), Vector3(sx, 0.425, -2.300), 0.017, 0.017, CHROME, 8)
		t.box(Vector3(sx, 0.33, -2.25), Vector3(0.02, 0.09, 0.10), TRIM)
	m.ring(Vector3(0.02, 0.33, -2.345), Vector3.RIGHT, 0.032, 0.010, ORANGE, 10)
	_plate(Vector3(0, 0.165, -2.135), true)


func _cabin() -> void:
	var p := _k("paint")
	var t := _k("trim")
	for sx: float in [-1.0, 1.0]:
		p.hexa(_pillar(sx, -0.80, -0.545, 0.070, 0.055), PAINT)
		t.hexa(_pillar(sx, 0.31, 0.315, 0.070, 0.060), TRIM)
		p.hexa(_pillar(sx, 1.17, 1.155, 0.120, 0.110), PAINT)
		p.hexa(_pillar(sx, 2.050, 1.985, 0.100, 0.100), PAINT)
		# Dachholm und Fensterbrüstung mit Gummi
		p.hexa([Vector3(sx * 0.70, 1.425, -0.57), Vector3(sx * 0.775, 1.425, -0.57), Vector3(sx * 0.775, 1.425, 2.03), Vector3(sx * 0.70, 1.425, 2.03),
			Vector3(sx * 0.70, 1.475, -0.55), Vector3(sx * 0.765, 1.475, -0.55), Vector3(sx * 0.765, 1.475, 2.02), Vector3(sx * 0.70, 1.475, 2.02)] as Array[Vector3], PAINT)
		t.box(Vector3(sx * 0.835, 0.938, 0.62), Vector3(0.05, 0.020, 2.80), BLACK)
		# Regenrinne
		_k("chrome").box(Vector3(sx * 0.795, 1.482, 0.74), Vector3(0.022, 0.016, 2.62), CHROME)
		# Dachreling-Füße
		for z: float in [-0.35, 0.40, 1.15, 1.90]:
			t.box(Vector3(sx * 0.72, 1.545, z), Vector3(0.05, 0.05, 0.08), BLACK)
		# Spiegel mit Arm und Glas
		t.tube([Vector3(sx * 0.83, 0.96, -0.66), Vector3(sx * 0.98, 1.03, -0.70)] as Array[Vector3], 0.012, BLACK, 6)
		t.bevel(Vector3(sx * 1.035, 1.09, -0.70), Vector3(0.15, 0.22, 0.07), 0.018, BLACK)
		_k("chrome").box(Vector3(sx * 1.035, 1.09, -0.662), Vector3(0.12, 0.185, 0.006), Color(0.75, 0.85, 0.92))
	# Scheibenrahmen
	p.box(Vector3(0, 0.955, -0.800), Vector3(1.58, 0.045, 0.06), PAINT)
	p.box(Vector3(0, 1.450, -0.545), Vector3(1.44, 0.050, 0.06), PAINT)
	p.box(Vector3(0, 1.450, 2.005), Vector3(1.44, 0.050, 0.06), PAINT)
	# Dach: Rand, Wölbung, Sicken
	p.frustum(Vector3(0, 1.470, 0.735), Vector2(1.62, 2.74), Vector2(1.60, 2.72), 0.022, CREAM)
	p.frustum(Vector3(0, 1.492, 0.735), Vector2(1.60, 2.72), Vector2(1.44, 2.54), 0.036, CREAM)
	for i in 6:
		p.frustum(Vector3(-0.525 + i * 0.21, 1.526, 0.735), Vector2(0.105, 2.36), Vector2(0.065, 2.30), 0.013, CREAM.lightened(0.03))
	# Sonnenblende über der Scheibe
	t.hexa([Vector3(-0.70, 1.468, -0.70), Vector3(0.70, 1.468, -0.70), Vector3(0.74, 1.468, -0.55), Vector3(-0.74, 1.468, -0.55),
		Vector3(-0.70, 1.482, -0.70), Vector3(0.70, 1.482, -0.70), Vector3(0.74, 1.496, -0.55), Vector3(-0.74, 1.496, -0.55)] as Array[Vector3], BLACK)
	# Scheibenwischer
	for x: float in [-0.52, 0.06]:
		var a := Vector3(x + 0.40, 0.985, -0.812)
		var b := Vector3(x + 0.06, 1.045, -0.785)
		t.cyl(a, b, 0.007, 0.005, BLACK, 5)
		t.cyl(b + Vector3(-0.20, -0.052, -0.022), b + Vector3(0.22, 0.060, 0.026), 0.007, 0.007, BLACK, 4)
		t.cyl(a - Vector3(0, 0.03, 0), a + Vector3(0, 0.01, 0), 0.018, 0.014, BLACK, 8)


static func _pillar(sx: float, z0: float, z1: float, w0: float, w1: float) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for q: Array in [[Y_BELT - 0.01, z0, X_OUT - 0.012, w0], [Y_ROOF, z1, X_TOP, w1]]:
		var y: float = q[0]
		var z: float = q[1]
		var x: float = q[2]
		var w: float = q[3]
		o.append_array([Vector3(sx * (x - 0.055), y, z - w * 0.5), Vector3(sx * x, y, z - w * 0.5), Vector3(sx * x, y, z + w * 0.5), Vector3(sx * (x - 0.055), y, z + w * 0.5)])
	return o


func _rear() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	var m := _k("metal")
	p.box(Vector3(0, 0.63, 2.075), Vector3(1.24, 0.62, 0.05), PAINT)
	# Hecktür mit Fuge, Scharnieren, Griff
	for e: Array in [[Vector3(-0.52, 0.63, 2.102), Vector3(0.012, 0.58, 0.008)], [Vector3(0.52, 0.63, 2.102), Vector3(0.012, 0.58, 0.008)], [Vector3(0, 0.345, 2.102), Vector3(1.05, 0.012, 0.008)]]:
		t.box(e[0], e[1], BLACK)
	for y: float in [0.45, 0.82]:
		m.box(Vector3(0.53, y, 2.108), Vector3(0.16, 0.035, 0.020), STEEL.darkened(0.2))
	t.box(Vector3(-0.44, 0.72, 2.115), Vector3(0.05, 0.13, 0.03), BLACK)
	# Rückleuchten: Gehäuse
	for sx: float in [-1.0, 1.0]:
		t.bevel(Vector3(sx * 0.745, 0.66, 2.105), Vector3(0.135, 0.42, 0.035), 0.012, BLACK)
	# Ersatzrad auf Träger mit Hülle
	t.box(Vector3(0.10, 0.78, 2.13), Vector3(0.34, 0.10, 0.06), BLACK)
	_k("rubber").cyl(Vector3(0.10, 0.80, 2.150), Vector3(0.10, 0.80, 2.190), 0.350, 0.392, BLACK.lightened(0.03), 24)
	_k("rubber").cyl(Vector3(0.10, 0.80, 2.190), Vector3(0.10, 0.80, 2.330), 0.392, 0.392, BLACK.lightened(0.03), 24)
	_k("rubber").cyl(Vector3(0.10, 0.80, 2.330), Vector3(0.10, 0.80, 2.375), 0.392, 0.340, BLACK.lightened(0.03), 24)
	p.cyl(Vector3(0.10, 0.80, 2.372), Vector3(0.10, 0.80, 2.386), 0.305, 0.295, CREAM, 24)
	# Akazie als Emblem auf der Hülle
	p.cyl(Vector3(0.10, 0.80, 2.386), Vector3(0.10, 0.80, 2.390), 0.225, 0.225, ORANGE, 24)
	t.box(Vector3(0.10, 0.700, 2.393), Vector3(0.40, 0.014, 0.006), PAINT_D)
	t.box(Vector3(0.10, 0.765, 2.393), Vector3(0.018, 0.13, 0.006), PAINT_D)
	for q: Array in [[0.0, 0.875, 0.22], [-0.05, 0.852, 0.24], [0.06, 0.832, 0.20]]:
		t.box(Vector3(0.10 + float(q[0]), q[1], 2.393), Vector3(q[2], 0.024, 0.006), PAINT_D)
	# Stoßstange, Haken, Kennzeichen, Leiter, Auspuff
	t.bevel(Vector3(0, 0.185, 2.155), Vector3(1.66, 0.16, 0.13), 0.022, TRIM)
	m.box(Vector3(0, 0.268, 2.155), Vector3(1.10, 0.006, 0.09), STEEL.darkened(0.25))
	m.box(Vector3(0, 0.10, 2.20), Vector3(0.07, 0.07, 0.12), STEEL.darkened(0.3))
	m.ring(Vector3(0, 0.10, 2.285), Vector3.UP, 0.040, 0.012, STEEL, 10)
	_plate(Vector3(-0.40, 0.445, 2.112), false)
	for x: float in [-0.86, -0.66]:
		t.tube([Vector3(x + 0.03, 0.28, 2.17), Vector3(x + 0.03, 0.95, 2.17), Vector3(x + 0.08, 1.50, 2.09), Vector3(x + 0.08, 1.555, 2.00)] as Array[Vector3], 0.014, BLACK, 6)
	for i in 5:
		var y := 0.40 + i * 0.235
		var dx := 0.03 + clampf((y - 0.95) * 0.09, 0.0, 0.05)
		t.cyl(Vector3(-0.86 + dx, y, 2.17 - clampf((y - 0.95) * 0.145, 0.0, 0.08)), Vector3(-0.66 + dx, y, 2.17 - clampf((y - 0.95) * 0.145, 0.0, 0.08)), 0.011, 0.011, BLACK, 6)
	c.cyl(Vector3(0.62, 0.03, 2.02), Vector3(0.62, 0.02, 2.20), 0.034, 0.036, CHROME, 12, BLACK)


func _sides() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-1.0, 1.0]:
		var x := sx * (X_OUT + 0.001)
		# Türfugen
		for e: Array in [[-0.775, 0.56, 0.72], [0.31, 0.56, 0.72], [1.17, 0.76, 0.32]]:
			t.box(Vector3(x, e[1], e[0]), Vector3(0.008, e[2], 0.012), BLACK)
		t.box(Vector3(x, 0.205, -0.232), Vector3(0.008, 0.012, 1.09), BLACK)
		t.box(Vector3(x, 0.205, 0.545), Vector3(0.008, 0.012, 0.46), BLACK)
		# Schulterlinie und Rallyestreifen
		p.box(Vector3(x, 0.865, 0.65), Vector3(0.020, 0.028, 2.86), PAINT.lightened(0.05))
		for s: Array in [[0.735, 0.050, CREAM], [0.690, 0.026, ORANGE], [0.658, 0.012, CREAM]]:
			p.box(Vector3(x, s[0], 0.005), Vector3(0.005, s[1], 1.555), s[2])
			p.box(Vector3(x, s[0], 1.98), Vector3(0.005, s[1], 0.225), s[2])
		# Türemblem
		p.cyl(Vector3(sx * 0.861, 0.44, -0.23), Vector3(sx * 0.866, 0.44, -0.23), 0.135, 0.135, CREAM, 20)
		p.cyl(Vector3(sx * 0.866, 0.44, -0.23), Vector3(sx * 0.868, 0.44, -0.23), 0.112, 0.112, ORANGE, 20)
		t.box(Vector3(sx * 0.869, 0.393, -0.23), Vector3(0.004, 0.008, 0.19), PAINT_D)
		t.box(Vector3(sx * 0.869, 0.425, -0.23), Vector3(0.004, 0.07, 0.010), PAINT_D)
		for q: Array in [[0.0, 0.482, 0.10], [-0.022, 0.470, 0.11], [0.026, 0.459, 0.10]]:
			t.box(Vector3(sx * 0.869, q[1], -0.23 + float(q[0])), Vector3(0.004, 0.013, q[2]), PAINT_D)
		# Griffe, Scharniere
		for z: float in [0.19, 1.05]:
			t.bevel(Vector3(sx * 0.880, 0.808, z), Vector3(0.030, 0.034, 0.15), 0.008, BLACK)
		for z: float in [-0.755, 0.335]:
			for y: float in [0.36, 0.80]:
				t.box(Vector3(sx * 0.870, y, z), Vector3(0.022, 0.055, 0.075), TRIM)
		# Luftauslass im Kotflügel
		if true:
			t.box(Vector3(sx * 0.858, 0.735, -0.835), Vector3(0.012, 0.12, 0.05), BLACK)
		# Schwellerrohr mit Trittplatten
		t.tube([Vector3(sx * 0.70, 0.11, -0.74), Vector3(sx * 0.93, 0.085, -0.66), Vector3(sx * 0.93, 0.085, 0.66), Vector3(sx * 0.70, 0.11, 0.74)] as Array[Vector3], 0.034, TRIM, 8)
		for z: float in [-0.25, 0.50]:
			m.box(Vector3(sx * 0.91, 0.122, z), Vector3(0.10, 0.008, 0.30), STEEL.darkened(0.25))
	# Schnorchel rechts
	t.box(Vector3(0.880, 0.72, -0.93), Vector3(0.05, 0.13, 0.20), BLACK)
	t.tube([Vector3(0.895, 0.74, -0.90), Vector3(0.895, 0.95, -0.86), Vector3(0.835, 1.44, -0.625), Vector3(0.830, 1.60, -0.60)] as Array[Vector3], 0.040, BLACK, 10)
	t.cyl(Vector3(0.830, 1.59, -0.60), Vector3(0.830, 1.64, -0.60), 0.058, 0.070, BLACK, 12)
	t.cyl(Vector3(0.830, 1.64, -0.60), Vector3(0.830, 1.70, -0.60), 0.070, 0.045, BLACK, 12)
	for y: float in [1.05, 1.32]:
		m.box(Vector3(0.868 - (y - 0.95) * 0.12, y, -0.86 + (y - 0.95) * 0.48), Vector3(0.05, 0.022, 0.10), STEEL.darkened(0.2))
	# Tankdeckel links, Sandbleche und Schaufel hinten rechts
	m.cyl(Vector3(-0.858, 0.80, 1.62), Vector3(-0.874, 0.80, 1.62), 0.060, 0.056, STEEL, 14)
	t.box(Vector3(0.868, 1.00, 1.60), Vector3(0.02, 0.03, 0.86), BLACK)


func _under() -> void:
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-0.40, 0.40]:
		t.box(Vector3(sx, 0.12, 0.05), Vector3(0.09, 0.13, 4.05), BLACK)
	for z: float in [-1.85, -0.75, 0.10, 0.85, 1.95]:
		t.box(Vector3(0, 0.12, z), Vector3(0.80, 0.09, 0.08), BLACK)
	m.box(Vector3(0, 0.09, -0.35), Vector3(0.34, 0.24, 0.80), STEEL.darkened(0.45))
	m.box(Vector3(0.02, 0.02, 0.22), Vector3(0.30, 0.20, 0.30), STEEL.darkened(0.4))
	# Unterfahrschutz
	m.hexa([Vector3(-0.34, 0.08, -2.02), Vector3(0.34, 0.08, -2.02), Vector3(0.34, 0.06, -2.02), Vector3(-0.34, 0.06, -2.02),
		Vector3(-0.34, -0.04, -1.62), Vector3(0.34, -0.04, -1.62), Vector3(0.34, -0.06, -1.62), Vector3(-0.34, -0.06, -1.62)] as Array[Vector3], STEEL.darkened(0.15))
	# Auspuffstrang mit Topf, Tank
	m.tube([Vector3(0.20, 0.02, -0.80), Vector3(0.28, -0.01, 0.0), Vector3(0.52, 0.02, 0.70), Vector3(0.52, 0.16, 1.37), Vector3(0.62, 0.03, 1.95)] as Array[Vector3], 0.030, RUST, 8)
	m.cyl(Vector3(0.36, 0.0, 0.28), Vector3(0.50, 0.01, 0.66), 0.085, 0.085, RUST.lightened(0.1), 10)
	t.bevel(Vector3(-0.56, 0.08, 0.35), Vector3(0.34, 0.20, 0.66), 0.03, BLACK)


func _interior() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var h := _k("chrome")
	var tan := Color(0.80, 0.67, 0.48)
	var carpet := Color(0.25, 0.18, 0.13)
	# Spritzwand, Teppich, Heckverkleidung: schließt die Kabine zu den Radhäusern
	t.box(Vector3(0, 0.58, -0.795), Vector3(1.60, 0.72, 0.03), TRIM)
	c.box(Vector3(0, 0.305, 0.05), Vector3(1.58, 0.030, 1.68), carpet)
	c.box(Vector3(0, 0.40, -0.74), Vector3(1.56, 0.26, 0.02), carpet, Vector3(-0.45, 0, 0))
	c.box(Vector3(0, 0.64, 1.43), Vector3(1.58, 0.022, 1.24), carpet)
	c.box(Vector3(0, 0.78, 2.040), Vector3(1.58, 0.30, 0.02), tan)
	for sx: float in [-1.0, 1.0]:
		t.box(Vector3(sx * 0.790, 0.61, 0.30), Vector3(0.024, 0.66, 0.07), TRIM)
		# Türverkleidung mit Holzleiste, Armlehne, Kurbel, Griff und Tasche
		for q: Array in [[-0.245, 1.07], [0.565, 0.51], [1.43, 1.22]]:
			var front: bool = q[0] < 0.0
			var lo := 0.65 if q[0] > 1.0 else 0.28
			c.box(Vector3(sx * 0.792, (lo + 0.92) * 0.5, q[0]), Vector3(0.016, 0.92 - lo, float(q[1])), tan)
			c.box(Vector3(sx * 0.780, 0.865, q[0]), Vector3(0.012, 0.050, float(q[1]) - 0.02), WOOD)
			c.box(Vector3(sx * 0.786, 0.930, q[0]), Vector3(0.050, 0.022, float(q[1])), LEATHER)
			if q[0] > 1.0:
				continue
			var z: float = float(q[0]) + (0.02 if front else 0.0)
			c.bevel(Vector3(sx * 0.752, 0.735, z + 0.10), Vector3(0.062, 0.050, 0.34), 0.012, LEATHER)
			c.box(Vector3(sx * 0.768, 0.46, z), Vector3(0.036, 0.18, 0.46), LEATHER.darkened(0.12))
			h.cyl(Vector3(sx * 0.784, 0.665, z - 0.20), Vector3(sx * 0.760, 0.665, z - 0.20), 0.020, 0.016, CHROME, 12)
			h.cyl(Vector3(sx * 0.764, 0.665, z - 0.20), Vector3(sx * 0.758, 0.715, z - 0.25), 0.006, 0.006, CHROME, 6)
			t.blob(Vector3(sx * 0.748, 0.715, z - 0.25), Vector3.ONE * 0.013, BLACK, 8, 5, 0.0)
			h.box(Vector3(sx * 0.766, 0.800, z - 0.22), Vector3(0.012, 0.016, 0.11), CHROME)
	# Armaturenbrett mit Holzleiste
	t.hexa([Vector3(-0.785, 0.70, -0.79), Vector3(0.785, 0.70, -0.79), Vector3(0.785, 0.70, -0.56), Vector3(-0.785, 0.70, -0.56),
		Vector3(-0.785, 0.955, -0.79), Vector3(0.785, 0.955, -0.79), Vector3(0.785, 0.915, -0.60), Vector3(-0.785, 0.915, -0.60)] as Array[Vector3], TRIM.lightened(0.03))
	c.box(Vector3(0, 0.910, -0.596), Vector3(1.57, 0.022, 0.030), LEATHER)
	c.box(Vector3(0, 0.845, -0.575), Vector3(1.57, 0.066, 0.014), WOOD)
	# Handschuhfach mit Aufkleber, Haltegriff, Lüftungsdüsen
	t.box(Vector3(0.50, 0.755, -0.560), Vector3(0.42, 0.090, 0.012), TRIM.lightened(0.09))
	h.box(Vector3(0.50, 0.787, -0.550), Vector3(0.07, 0.012, 0.012), CHROME)
	c.cyl(Vector3(0.635, 0.752, -0.554), Vector3(0.635, 0.752, -0.551), 0.034, 0.034, ORANGE, 16)
	c.box(Vector3(0.635, 0.760, -0.550), Vector3(0.040, 0.008, 0.003), CREAM)
	c.box(Vector3(0.635, 0.746, -0.550), Vector3(0.005, 0.026, 0.003), CREAM)
	h.tube([Vector3(0.38, 0.845, -0.568), Vector3(0.38, 0.852, -0.535), Vector3(0.58, 0.852, -0.535), Vector3(0.58, 0.845, -0.568)] as Array[Vector3], 0.008, CHROME, 6)
	for x: float in [-0.70, 0.70]:
		h.ring(Vector3(x, 0.845, -0.565), Vector3.BACK, 0.028, 0.004, CHROME, 14, 4)
		t.cyl(Vector3(x, 0.845, -0.570), Vector3(x, 0.845, -0.564), 0.026, 0.026, BLACK, 14)
		for i in 3:
			t.box(Vector3(x, 0.833 + i * 0.012, -0.562), Vector3(0.044, 0.003, 0.004), TRIM.lightened(0.15))
	# Instrumententräger mit Tacho und Drehzahlmesser
	t.bevel(Vector3(-0.40, 0.955, -0.640), Vector3(0.36, 0.155, 0.13), 0.025, BLACK)
	for x: float in [-0.480, -0.320]:
		h.ring(Vector3(x, 0.955, -0.572), Vector3.BACK, 0.064, 0.005, CHROME, 24, 4)
	for i in 3:
		h.ring(Vector3(-0.02 + i * 0.105, 0.845, -0.563), Vector3.BACK, 0.031, 0.004, CHROME, 16, 4)
	# Pedale
	for q: Array in [[-0.52, 0.055], [-0.41, 0.07], [-0.29, 0.045]]:
		t.box(Vector3(q[0], 0.43, -0.665), Vector3(q[1], 0.09, 0.014), BLACK.lightened(0.05), Vector3(-0.5, 0, 0))
		h.cyl(Vector3(q[0], 0.46, -0.68), Vector3(q[0], 0.62, -0.76), 0.007, 0.007, STEEL, 5)
	# Mittelkonsole, zwei Hebel mit Knauf
	t.bevel(Vector3(0, 0.50, -0.20), Vector3(0.22, 0.38, 0.70), 0.02, TRIM.lightened(0.02))
	for q: Array in [[Vector3(-0.03, 0.68, -0.40), Vector3(-0.05, 0.88, -0.34)], [Vector3(0.06, 0.68, -0.33), Vector3(0.07, 0.82, -0.28)]]:
		c.cyl(q[0], (q[0] as Vector3).lerp(q[1], 0.28), 0.034, 0.012, LEATHER.darkened(0.2), 8)
		h.cyl(q[0], q[1], 0.008, 0.007, CHROME, 6)
		c.blob(q[1], Vector3.ONE * 0.025, WOOD, 10, 6, 0.0)
	# Ledersitze mit Nähten und Kopfstützen, hinten eine Bank
	for sx: float in [-0.40, 0.40]:
		c.box(Vector3(sx, 0.45, 0.06), Vector3(0.42, 0.28, 0.42), TRIM)
		c.bevel(Vector3(sx, 0.655, 0.04), Vector3(0.50, 0.15, 0.50), 0.035, LEATHER)
		for i in 4:
			c.bevel(Vector3(sx - 0.165 + i * 0.11, 0.735, 0.03), Vector3(0.100, 0.026, 0.42), 0.010, LEATHER.lightened(0.06))
		c.box(Vector3(sx, 0.95, 0.315), Vector3(0.48, 0.52, 0.10), LEATHER, Vector3(0.14, 0, 0))
		for i in 4:
			c.box(Vector3(sx - 0.165 + i * 0.11, 0.95, 0.262), Vector3(0.096, 0.44, 0.030), LEATHER.lightened(0.06), Vector3(0.14, 0, 0))
		c.bevel(Vector3(sx, 1.275, 0.365), Vector3(0.24, 0.13, 0.08), 0.02, LEATHER.darkened(0.08))
	c.bevel(Vector3(0, 0.63, 0.80), Vector3(1.36, 0.13, 0.40), 0.03, LEATHER)
	c.box(Vector3(0, 0.88, 1.035), Vector3(1.36, 0.42, 0.08), LEATHER, Vector3(0.10, 0, 0))
	# Himmel in hellem Stoff, Sonnenblenden, Haltegriffe
	var l := _kit()
	l.box(Vector3(0, 1.462, 0.74), Vector3(1.50, 0.012, 2.54), CREAM)
	for z: float in [0.10, 0.75, 1.40]:
		l.box(Vector3(0, 1.455, z), Vector3(1.48, 0.006, 0.014), CREAM.darkened(0.12))
	l.box(Vector3(0, 1.4245, -0.545), Vector3(1.44, 0.004, 0.058), CREAM.darkened(0.06))
	l.box(Vector3(0, 1.448, -0.513), Vector3(1.44, 0.046, 0.004), CREAM.darkened(0.04))
	for sx: float in [-1.0, 1.0]:
		l.bevel(Vector3(sx * 0.42, 1.446, -0.445), Vector3(0.36, 0.013, 0.10), 0.004, tan.lightened(0.15))
	_liner = StandardMaterial3D.new()
	_liner.vertex_color_use_as_albedo = true
	_liner.vertex_color_is_srgb = true
	_liner.roughness = 1.0
	_liner.emission_enabled = true
	_liner.emission = Color(0.95, 0.84, 0.66)
	_liner.emission_energy_multiplier = 0.2
	add_child(_mesh(l, _liner))
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.725, 1.435, 0.62), Vector3(sx * 0.70, 1.400, 0.65), Vector3(sx * 0.70, 1.400, 0.78), Vector3(sx * 0.725, 1.435, 0.81)] as Array[Vector3], 0.010, BLACK, 6)
	# Innenspiegel
	t.cyl(Vector3(0, 1.44, -0.53), Vector3(0, 1.395, -0.505), 0.008, 0.008, BLACK, 6)
	t.bevel(Vector3(0, 1.375, -0.50), Vector3(0.21, 0.060, 0.025), 0.008, BLACK)
	h.box(Vector3(0, 1.375, -0.486), Vector3(0.19, 0.044, 0.003), Color(0.7, 0.8, 0.88))
	# Lenkrad
	var w := _kit()
	w.ring(Vector3.ZERO, Vector3.BACK, 0.172, 0.0115, WOOD, 40, 8)
	var wm := _kit()
	for i in 3:
		var a := -PI * 0.5 + TAU * i / 3.0
		wm.cyl(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.166, 0.009, 0.007, CHROME, 6)
	wm.cyl(Vector3(0, 0, -0.16), Vector3(0, 0, 0.012), 0.030, 0.034, BLACK, 16)
	wm.cyl(Vector3(0, 0, 0.012), Vector3(0, 0, 0.017), 0.022, 0.020, ORANGE, 16)
	steering.add_child(_mesh(w, mat("paint")))
	steering.add_child(_mesh(wm, mat("chrome")))
	steering.position = Vector3(-0.4, 0.895, -0.43)
	steering.rotation.x = -0.45
	add_child(steering)


## Alles, was die Kabine wohnlich macht.
func _fluff() -> void:
	var c := _kit()
	var h := _kit()
	var red := Color(0.80, 0.16, 0.12)
	var blue := Color(0.16, 0.38, 0.52)
	# Landkarte und Sonnenbrille auf dem Armaturenbrett (Ablage fällt nach hinten ab)
	var tilt := Vector3(0.218, 0, 0)
	for i in 4:
		c.box(Vector3(0.345 + i * 0.075, 0.9415 + (0.003 if i % 2 == 0 else 0.0), -0.69), Vector3(0.076, 0.003, 0.155), CREAM if i % 2 == 0 else CREAM.darkened(0.07), tilt + Vector3(0, 0, 0.05 if i % 2 == 0 else -0.05))
	for q: Array in [[Vector3(0.40, 0.9475, -0.70), Vector3(0.012, 0.002, 0.13), blue, 0.4], [Vector3(0.50, 0.9475, -0.695), Vector3(0.16, 0.002, 0.007), ORANGE, 0.3], [Vector3(0.54, 0.947, -0.67), Vector3(0.02, 0.002, 0.02), red, 0.0]]:
		c.box(q[0], q[1], q[2], tilt + Vector3(0, q[3], 0))
	for x: float in [-0.028, 0.028]:
		h.cyl(Vector3(-0.13 + x, 0.934, -0.66), Vector3(-0.13 + x, 0.940, -0.659), 0.024, 0.024, BLACK, 12)
		h.box(Vector3(-0.13 + x * 1.8, 0.938, -0.70), Vector3(0.005, 0.005, 0.08), RUST, tilt)
	h.box(Vector3(-0.13, 0.939, -0.655), Vector3(0.02, 0.005, 0.005), RUST)
	# Emaillebecher mit Kaffee
	c.cyl(Vector3(0, 0.690, -0.02), Vector3(0, 0.765, -0.02), 0.033, 0.036, CREAM, 14, Color(0.20, 0.11, 0.06))
	c.ring(Vector3(0, 0.766, -0.02), Vector3.UP, 0.036, 0.003, blue, 14, 4)
	c.ring(Vector3(0.046, 0.728, -0.02), Vector3.BACK, 0.020, 0.004, CREAM, 10, 4)
	# Funkgerät mit Hörer und Spiralkabel
	h.bevel(Vector3(0.17, 0.665, -0.60), Vector3(0.21, 0.065, 0.13), 0.008, BLACK.lightened(0.04))
	for x: float in [0.095, 0.245]:
		h.cyl(Vector3(x, 0.665, -0.535), Vector3(x, 0.665, -0.518), 0.014, 0.012, CHROME, 10)
	h.bevel(Vector3(0.315, 0.665, -0.565), Vector3(0.052, 0.085, 0.036), 0.008, BLACK.lightened(0.07))
	for i in 3:
		h.box(Vector3(0.315, 0.650 + i * 0.012, -0.546), Vector3(0.032, 0.004, 0.003), TRIM.lightened(0.25))
	for i in 16:
		var f := i / 15.0
		h.ring(Vector3(lerpf(0.315, 0.19, f), 0.615 - sin(f * PI) * 0.075, -0.555), Vector3(1, 0.3, 0), 0.010, 0.0025, BLACK, 8, 3)
	# Gewebte Decke über dem Beifahrersitz
	var cloth: Array[Color] = [red, ORANGE, CREAM, blue, CREAM, ORANGE, red]
	for i in 7:
		c.box(Vector3(0.40, 1.105 - i * 0.052, 0.262 - i * 0.0073), Vector3(0.36, 0.053, 0.022), cloth[i], Vector3(0.14, 0, 0))
	c.box(Vector3(0.40, 1.205, 0.345), Vector3(0.36, 0.014, 0.13), red, Vector3(0.14, 0, 0))
	for i in 9:
		c.box(Vector3(0.24 + i * 0.04, 0.752, 0.200), Vector3(0.007, 0.012, 0.055), CREAM)
	# Feuerlöscher, Hut auf der Rückbank, Bild an der Sonnenblende, Rolle in der Türtasche
	c.cyl(Vector3(0.70, 0.33, -0.58), Vector3(0.70, 0.55, -0.58), 0.045, 0.045, red, 12)
	h.cyl(Vector3(0.70, 0.55, -0.58), Vector3(0.70, 0.60, -0.58), 0.022, 0.014, BLACK, 8)
	c.cyl(Vector3(0.34, 0.710, 0.78), Vector3(0.34, 0.720, 0.78), 0.170, 0.165, CREAM.darkened(0.15), 18)
	c.cyl(Vector3(0.34, 0.720, 0.78), Vector3(0.34, 0.815, 0.78), 0.095, 0.080, CREAM.darkened(0.12), 14)
	c.cyl(Vector3(0.34, 0.722, 0.78), Vector3(0.34, 0.745, 0.78), 0.098, 0.096, RUST, 14)
	c.box(Vector3(-0.32, 1.4385, -0.445), Vector3(0.085, 0.003, 0.065), CREAM)
	c.box(Vector3(-0.32, 1.4365, -0.449), Vector3(0.070, 0.002, 0.044), Color(0.90, 0.60, 0.30))
	c.box(Vector3(-0.32, 1.4350, -0.459), Vector3(0.070, 0.002, 0.018), Color(0.40, 0.50, 0.28))
	c.cyl(Vector3(0.752, 0.52, -0.33), Vector3(0.752, 0.60, -0.18), 0.017, 0.017, CREAM, 8)
	add_child(_mesh(c, mat("cloth")))
	add_child(_mesh(h, mat("trim")))
	# Plüschwürfel an zwei Schnüren
	for i in 2:
		var n := Node3D.new()
		n.position = Vector3(-0.012 + i * 0.024, 1.350, -0.478)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var d := _kit()
		var l := 0.075 + i * 0.045
		var s := 0.046
		var col: Color = [red, CREAM][i]
		var dot: Color = [CREAM, red][i]
		var m := Vector3(-0.012 + i * 0.024, -l - s * 0.5, 0)
		d.cyl(Vector3.ZERO, Vector3(m.x, -l, 0), 0.0018, 0.0018, CREAM, 4)
		d.bevel(m, Vector3(s, s, s), 0.007, col)
		for q: Vector2 in ([Vector2(-1, -1), Vector2(1, 1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, -1)] if i == 0 else [Vector2(-1, -1), Vector2(1, 1), Vector2(0, 0)]):
			var u := q * 0.0125
			for sz: float in [-1.0, 1.0]:
				d.cyl(m + Vector3(u.x, u.y, sz * s * 0.48), m + Vector3(u.x, u.y, sz * s * 0.515), 0.0045, 0.0045, dot, 8)
				d.cyl(m + Vector3(sz * s * 0.48, u.y, u.x), m + Vector3(sz * s * 0.515, u.y, u.x), 0.0045, 0.0045, dot, 8)
		n.rotation.y = 0.35 - i * 0.8
		n.add_child(_mesh(d, mat("cloth")))
		add_child(n)
		_dangle.append(n)
	# Wackelgiraffe
	var yel := Color(0.93, 0.70, 0.30)
	var spot := Color(0.55, 0.30, 0.14)
	var g := _kit()
	var o := Vector3(0.12, 0.940, -0.70)
	g.cyl(o - Vector3(0, 0.008, 0), o + Vector3(0, 0.004, 0), 0.036, 0.034, WOOD.darkened(0.2), 14)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		g.cyl(o + Vector3(q.x * 0.018, 0, q.y * 0.009), o + Vector3(q.x * 0.016, 0.042, q.y * 0.008), 0.0042, 0.005, yel, 6)
	g.bevel(o + Vector3(0, 0.054, 0), Vector3(0.050, 0.028, 0.026), 0.006, yel)
	for q: Vector2 in [Vector2(-0.014, 0.058), Vector2(0.004, 0.050), Vector2(0.015, 0.060)]:
		g.box(o + Vector3(q.x, q.y, 0.0130), Vector3(0.009, 0.008, 0.002), spot)
	add_child(_mesh(g, mat("cloth")))
	_nod = Node3D.new()
	_nod.position = o + Vector3(-0.020, 0.062, 0)
	_nod.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var k := _kit()
	k.cyl(Vector3.ZERO, Vector3(-0.014, 0.075, 0), 0.0085, 0.006, yel, 7)
	k.bevel(Vector3(-0.024, 0.080, 0), Vector3(0.034, 0.016, 0.016), 0.004, yel)
	k.box(Vector3(-0.041, 0.078, 0), Vector3(0.006, 0.010, 0.013), spot)
	for sz: float in [-1.0, 1.0]:
		k.cyl(Vector3(-0.014, 0.086, sz * 0.005), Vector3(-0.012, 0.100, sz * 0.006), 0.0018, 0.0025, spot, 5)
		k.box(Vector3(-0.026, 0.083, sz * 0.0082), Vector3(0.004, 0.004, 0.002), BLACK)
		for y: float in [0.022, 0.048]:
			k.box(Vector3(-0.006 - y * 0.1, y, sz * 0.0068), Vector3(0.007, 0.010, 0.002), spot)
	_nod.add_child(_mesh(k, mat("cloth")))
	add_child(_nod)
	_dials()
	_car_radio()


## Autoradio unter den Rundinstrumenten: Skala, zwei Drehknöpfe, Stationstasten
func _car_radio() -> void:
	var c := Vector3(0.09, 0.757, -0.556)
	var k := _kit()
	k.bevel(c, Vector3(0.262, 0.078, 0.020), 0.005, CHROME)
	k.box(c + Vector3(0, 0, 0.009), Vector3(0.250, 0.066, 0.006), BLACK)
	for sx: float in [-1.0, 1.0]:
		k.cyl(c + Vector3(sx * 0.106, 0.002, 0.012), c + Vector3(sx * 0.106, 0.002, 0.030), 0.0150, 0.0130, CHROME, 16)
		k.box(c + Vector3(sx * 0.106, 0.010, 0.0305), Vector3(0.002, 0.008, 0.001), BLACK)
	for i in 5:
		k.bevel(c + Vector3(-0.066 + i * 0.033, -0.0245, 0.014), Vector3(0.028, 0.0095, 0.008), 0.002, CREAM.darkened(0.08))
	add_child(_mesh(k, mat("chrome")))
	_radio_lit = StandardMaterial3D.new()
	_radio_lit.albedo_color = Color(0.10, 0.07, 0.04)
	_radio_lit.emission_enabled = true
	_radio_lit.emission = Color(1.0, 0.58, 0.20)
	_radio_lit.emission_energy_multiplier = 0.0
	var g := _kit()
	g.box(c + Vector3(0, 0.0075, 0.0125), Vector3(0.172, 0.042, 0.001), CREAM)
	add_child(_mesh(g, _radio_lit))
	for q: Array in [[Vector3(-0.082, 0.0205, 0.0135), 30, HORIZONTAL_ALIGNMENT_LEFT], [Vector3(-0.082, 0.0005, 0.0135), 20, HORIZONTAL_ALIGNMENT_LEFT]]:
		var l := Label3D.new()
		l.position = c + (q[0] as Vector3)
		l.pixel_size = 0.00042
		l.font_size = q[1]
		l.outline_size = 0
		l.horizontal_alignment = q[2]
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.modulate = Color(1.0, 0.86, 0.58)
		l.double_sided = false
		l.visibility_range_end = 5.0
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		add_child(l)
		_radio_txt.append(l)


## Anzeige des Autoradios; lange Titel laufen durch
func set_radio(on: bool, mhz: String, station: String, info: String, reception: float) -> void:
	var flick := 1.0 if reception > 0.6 else 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02)
	_radio_lit.emission_energy_multiplier = 0.22 * flick if on else 0.0
	var a := "%s  %s" % [mhz.strip_edges(), station] if on else ""
	var b := info if on else ""
	if b.length() > 34:
		var loop := b + "   ***   "
		var s := int(Time.get_ticks_msec() / 220.0) % loop.length()
		b = (loop + loop).substr(s, 34)
	if _radio_txt[0].text != a:
		_radio_txt[0].text = a
	if _radio_txt[1].text != b:
		_radio_txt[1].text = b


## Zifferblattstriche und bewegliche Zeiger im Armaturenbrett
func _dials() -> void:
	var m := _kit()
	for q: Array in [["speed", Vector3(-0.480, 0.955, -0.566), 0.058, 14], ["rev", Vector3(-0.320, 0.955, -0.566), 0.058, 10], ["fuel", Vector3(-0.02, 0.845, -0.5615), 0.027, 0], ["hour", Vector3(0.085, 0.845, -0.5615), 0.027, 12], ["state", Vector3(0.19, 0.845, -0.5615), 0.027, 0]]:
		var kind: String = q[0]
		var c: Vector3 = q[1]
		var r: float = q[2]
		var n: int = q[3]
		for i in (n + 1 if n > 0 else 5):
			var f := float(i) / (n if n > 0 else 4)
			var a := (TAU * f if kind == "hour" else (deg_to_rad(-135) + deg_to_rad(270) * f if n > 0 else deg_to_rad(-70) + deg_to_rad(140) * f))
			var big := i % 2 == 0
			m.box(c + Vector3(sin(a), cos(a), 0) * r * 0.86, Vector3(r * 0.05, r * (0.22 if big else 0.13), 0.0015), BLACK if not (kind == "rev" and i >= 8 or (kind == "fuel" or kind == "state") and i == 0) else Color(0.80, 0.14, 0.08), Vector3(0, 0, -a))
		_needle(kind, c + Vector3(0, 0, 0.002), r * (0.52 if kind == "hour" else 0.78), Color(0.85, 0.24, 0.10) if kind != "hour" else BLACK)
		if kind == "hour":
			_needle("minute", c + Vector3(0, 0, 0.003), r * 0.76, BLACK)
	add_child(_mesh(m, mat("cloth")))


func _needle(kind: String, c: Vector3, l: float, col: Color) -> void:
	var k := _kit()
	k.box(Vector3(0, l * 0.42, 0), Vector3(l * 0.075, l * 1.16, 0.0015), col)
	k.cyl(Vector3(0, 0, -0.001), Vector3(0, 0, 0.002), l * 0.13, l * 0.13, BLACK, 10)
	var n := Node3D.new()
	n.position = c
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.add_child(_mesh(k, mat("cloth")))
	add_child(n)
	_needles[kind] = n


## Anteile 0 bis 1; clock in Stunden
func set_dials(speed: float, rev: float, fuel: float, state: float, clock: float) -> void:
	for q: Array in [["speed", speed, 135.0], ["rev", rev, 135.0], ["fuel", fuel, 70.0], ["state", state, 70.0]]:
		var n: Node3D = _needles[q[0]]
		var h: float = deg_to_rad(q[2])
		n.rotation.z = lerpf(n.rotation.z, h - 2.0 * h * clampf(q[1], 0.0, 1.0), 0.2)
	(_needles["hour"] as Node3D).rotation.z = -TAU * fmod(clock, 12.0) / 12.0
	(_needles["minute"] as Node3D).rotation.z = -TAU * fmod(clock, 1.0)


# --- Leuchten, Glas -----------------------------------------------------------

static func _emissive(col: Color, glow: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = col
	m.roughness = 0.12
	m.metallic = 0.1
	m.clearcoat_enabled = true
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 0.0
	return m


func _lamps() -> void:
	_head = _emissive(Color.WHITE, Color(1.0, 0.90, 0.68))
	_tail = _emissive(Color.WHITE, Color(1.0, 0.06, 0.03))
	_rev = _emissive(Color.WHITE, Color(1.0, 0.97, 0.90))
	_dash = _emissive(Color.WHITE, Color(1.0, 0.62, 0.28))
	var h := _kit()
	var lens := Color(0.93, 0.95, 0.96)
	for sx: float in [-1.0, 1.0]:
		var hp := Vector3(sx * 0.465, 0.545, -1.995)
		h.cyl(hp, hp + Vector3(0, 0, -0.016), 0.117, 0.095, lens, 18)
		h.cyl(hp + Vector3(0, 0, -0.016), hp + Vector3(0, 0, -0.027), 0.095, 0.045, lens, 18)
		h.cyl(Vector3(sx * 0.25, 0.80, -2.185), Vector3(sx * 0.25, 0.80, -2.200), 0.088, 0.066, Color(1.0, 0.92, 0.66), 16)
		h.cyl(Vector3(sx * 0.735, 0.47, -2.005), Vector3(sx * 0.735, 0.47, -2.015), 0.032, 0.026, lens, 10)
	add_child(_mesh(h, _head))
	var tl := _kit()
	var rv := _kit()
	var am := _kit()
	for sx: float in [-1.0, 1.0]:
		tl.bevel(Vector3(sx * 0.745, 0.775, 2.127), Vector3(0.108, 0.135, 0.018), 0.007, Color(0.72, 0.05, 0.04))
		am.bevel(Vector3(sx * 0.745, 0.645, 2.127), Vector3(0.108, 0.100, 0.018), 0.007, Color(0.95, 0.48, 0.08))
		rv.bevel(Vector3(sx * 0.745, 0.535, 2.127), Vector3(0.108, 0.095, 0.018), 0.007, Color(0.90, 0.90, 0.88))
		tl.box(Vector3(sx * 0.72, 0.185, 2.222), Vector3(0.10, 0.035, 0.006), Color(0.75, 0.06, 0.04))
		am.cyl(Vector3(sx * 0.735, 0.60, -2.005), Vector3(sx * 0.735, 0.60, -2.018), 0.044, 0.036, Color(0.98, 0.52, 0.08), 12)
		am.bevel(Vector3(sx * 0.866, 0.785, -0.94), Vector3(0.014, 0.034, 0.07), 0.004, Color(0.98, 0.52, 0.08))
	# Bremslicht über der Heckscheibe
	tl.box(Vector3(0, 1.455, 2.045), Vector3(0.26, 0.022, 0.012), Color(0.72, 0.05, 0.04))
	add_child(_mesh(tl, _tail))
	add_child(_mesh(rv, _rev))
	add_child(_mesh(am, _emissive(Color.WHITE, Color(1, 0.5, 0.1))))
	var d := _kit()
	for x: float in [-0.480, -0.320]:
		d.cyl(Vector3(x, 0.955, -0.578), Vector3(x, 0.955, -0.567), 0.062, 0.062, Color(0.93, 0.88, 0.74), 24)
	for i in 3:
		d.cyl(Vector3(-0.02 + i * 0.105, 0.845, -0.568), Vector3(-0.02 + i * 0.105, 0.845, -0.562), 0.029, 0.029, Color(0.93, 0.88, 0.74), 16)
	d.box(Vector3(0.17, 0.668, -0.5340), Vector3(0.075, 0.026, 0.003), Color(0.98, 0.62, 0.22))
	add_child(_mesh(d, _dash))


func _glass() -> void:
	var k := _kit()
	var g := Color(0.20, 0.30, 0.30, 0.34)
	var o := Vector3(0, 1.1, 0.7)
	k.quad(Vector3(-0.79, 0.965, -0.800), Vector3(0.79, 0.965, -0.800), Vector3(0.72, 1.44, -0.560), Vector3(-0.72, 1.44, -0.560), Color(0.24, 0.36, 0.36, 0.22), o)
	k.quad(Vector3(-0.79, 0.93, 2.070), Vector3(0.79, 0.93, 2.070), Vector3(0.72, 1.44, 2.000), Vector3(-0.72, 1.44, 2.000), g, o)
	for sx: float in [-1.0, 1.0]:
		k.quad(Vector3(sx * 0.830, 0.93, -0.77), Vector3(sx * 0.830, 0.93, 2.03), Vector3(sx * 0.752, 1.44, 1.98), Vector3(sx * 0.752, 1.44, -0.52), g, o)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic = 0.25
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass = _mesh(k, m)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)


func _plate(c: Vector3, front: bool) -> void:
	var z := -1.0 if front else 1.0
	_k("paint").box(c, Vector3(0.36, 0.085, 0.012), CREAM)
	_text(_k("trim"), "CT 060", c + Vector3(0, 0, z * 0.0075), 0.0108, BLACK, front)


## Blockschrift aus 3x5-Punkten
static func _text(k: MeshKit, s: String, c: Vector3, px: float, col: Color, front: bool) -> void:
	var dir := -1.0 if front else 1.0
	var width := s.length() * 4 - 1
	for i in s.length():
		var g: String = GLYPHS.get(s[i], GLYPHS[" "])
		for n in 15:
			if g[n] == "1":
				var x := (i * 4 + n % 3 - (width - 1) * 0.5) * px * dir
				var y := (2 - n / 3) * px
				k.box(c + Vector3(x, y, 0), Vector3(px * 1.01, px * 1.01, px * 0.5), col)


# --- Bewegliche Teile ---------------------------------------------------------

func _axles() -> void:
	for front: bool in [true, false]:
		var t := _kit()
		var m := _kit()
		var dx := 0.16 if front else 0.0
		t.cyl(Vector3(-0.64, 0, 0), Vector3(0.64, 0, 0), 0.042, 0.042, BLACK.lightened(0.05), 9)
		t.blob(Vector3(dx, 0, 0), Vector3(0.15, 0.135, 0.15), BLACK.lightened(0.08), 10, 6, 0.0)
		m.cyl(Vector3(dx, 0, 0.10 if front else -0.10), Vector3(dx * 0.6, 0.03, 0.96 if front else -0.96), 0.026, 0.026, STEEL.darkened(0.35), 8)
		for sx: float in [-1.0, 1.0]:
			# Blattfedern und Stoßdämpfer
			for i in 4:
				t.box(Vector3(sx * 0.50, 0.055 + i * 0.012, 0), Vector3(0.065, 0.011, 1.02 - i * 0.20), BLACK.lightened(0.04 * (i % 2)))
			m.cyl(Vector3(sx * 0.58, -0.02, 0.09), Vector3(sx * 0.53, 0.20, 0.13), 0.026, 0.026, ORANGE, 8)
			m.cyl(Vector3(sx * 0.53, 0.20, 0.13), Vector3(sx * 0.49, 0.40, 0.17), 0.014, 0.014, CHROME, 6)
			m.cyl(Vector3(sx * 0.63, 0, 0), Vector3(sx * 0.66, 0, 0), 0.13, 0.13, RUST, 12)
		if front:
			m.cyl(Vector3(-0.62, -0.05, -0.15), Vector3(0.62, -0.05, -0.15), 0.016, 0.016, STEEL, 6)
		var n := Node3D.new()
		n.add_child(_mesh(t, mat("trim")))
		n.add_child(_mesh(m, mat("metal")))
		n.position.z = AX_F if front else AX_R
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)
		axles.append(n)


func _antenna_node() -> void:
	_antenna = Node3D.new()
	_antenna.position = Vector3(-0.77, 0.85, -0.98)
	_antenna.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var t := _kit()
	t.cyl(Vector3.ZERO, Vector3(0, 0.07, 0), 0.020, 0.012, BLACK, 8)
	t.cyl(Vector3(0, 0.07, 0), Vector3(0, 1.30, 0), 0.006, 0.003, BLACK, 5)
	for s: float in [-1.0, 1.0]:
		t.tri_n(Vector3(0, 1.29, 0), Vector3(0, 1.13, 0), Vector3(0, 1.21, 0.27), ORANGE, Vector3(s, 0, 0))
	_antenna.add_child(_mesh(t, mat("cloth")))
	add_child(_antenna)


## Pro Bild: Achsen folgen den Rädern, Leuchten, Antenne, Schmutz.
func animate(left_f: float, right_f: float, left_r: float, right_r: float, accel: Vector3, t: float) -> void:
	for i in 2:
		var l := left_f if i == 0 else left_r
		var r := right_f if i == 0 else right_r
		axles[i].position.y = (l + r) * 0.5
		axles[i].rotation.z = atan2(r - l, 1.56)
	_antenna.rotation.x = lerpf(_antenna.rotation.x, clampf(accel.z * 0.018, -0.25, 0.25) + sin(t * 11.0) * 0.012, 0.15)
	_antenna.rotation.z = lerpf(_antenna.rotation.z, clampf(-accel.x * 0.018, -0.25, 0.25) + sin(t * 7.3) * 0.010, 0.15)
	# Würfel pendeln, der Giraffenkopf nickt
	var dt := minf(get_process_delta_time(), 0.033)
	var push := Vector2(clampf(accel.z, -9.0, 9.0), clampf(-accel.x, -9.0, 9.0))
	_swing_v += (push * 3.6 - _swing * 42.0 - _swing_v * 1.6) * dt
	_swing = (_swing + _swing_v * dt).limit_length(0.75)
	for i in _dangle.size():
		_dangle[i].rotation.x = _swing.x * (1.0 - i * 0.22)
		_dangle[i].rotation.z = _swing.y * (1.0 - i * 0.22) + (0.05 - i * 0.10)
	_nod_v += (Vector2(-push.x, -push.y) * 5.0 + Vector2(0, clampf(accel.y, -9.0, 9.0) * 4.0) - _nod_a * 160.0 - _nod_v * 3.0) * dt
	_nod_a = (_nod_a + _nod_v * dt).limit_length(0.45)
	_nod.rotation = Vector3(_nod_a.x, 0, _nod_a.y)


func set_lamps(on: bool, brake: float, reverse: bool, dark: bool) -> void:
	_head.emission_energy_multiplier = 4.5 if on else 0.0
	_tail.emission_energy_multiplier = 4.0 if brake > 0.05 else (1.1 if on else 0.0)
	_rev.emission_energy_multiplier = 2.5 if reverse else 0.0
	_dash.emission_energy_multiplier = 0.55 if on or dark else 0.0
	_liner.emission_energy_multiplier = 0.02 if dark else 0.22


static func wheel(r: float) -> Node3D:
	var root := Node3D.new()
	var t := _kit()
	var hw := 0.125
	# Reifen: runde Schulter, Flanke, Profilblöcke
	t.band(Vector3(-hw * 0.82, 0, 0), Vector3(hw * 0.82, 0, 0), r * 0.955, r * 0.955, BLACK, 28)
	for sx: float in [-1.0, 1.0]:
		t.band(Vector3(sx * hw * 0.82, 0, 0), Vector3(sx * hw * 1.04, 0, 0), r * 0.955, r * 0.86, BLACK, 28)
		t.band(Vector3(sx * hw * 1.04, 0, 0), Vector3(sx * hw * 1.05, 0, 0), r * 0.86, r * 0.64, BLACK.lightened(0.035), 28)
		t.band(Vector3(sx * hw * 1.05, 0, 0), Vector3(sx * 0.045, 0, 0), r * 0.64, r * 0.62, BLACK, 28, -1.0)
		t.ring(Vector3(sx * hw * 1.055, 0, 0), Vector3.RIGHT, r * 0.76, 0.0035, CREAM, 28, 4)
	for i in 28:
		var a := TAU * i / 28.0
		var rot := Vector3(-a, 0, 0)
		var y := cos(a) * r * 0.965
		var z := -sin(a) * r * 0.965
		var alt := i % 2 == 0
		t.box(Vector3(-0.088, y, z), Vector3(0.082, 0.034, 0.056 if alt else 0.044), BLACK.lightened(0.02), rot)
		t.box(Vector3(0.088, y, z), Vector3(0.082, 0.034, 0.044 if alt else 0.056), BLACK.lightened(0.02), rot)
		var a2 := a + TAU / 56.0
		t.box(Vector3(0.022 if alt else -0.022, cos(a2) * r * 0.965, -sin(a2) * r * 0.965), Vector3(0.070, 0.034, 0.042), BLACK.lightened(0.02), Vector3(-a2, 0.35 if alt else -0.35, 0))
	root.add_child(_mesh(t, mat("rubber")))
	# Stahlfelge mit Lochkranz
	var p := _kit()
	var d := _kit()
	var m := _kit()
	for sx: float in [-1.0, 1.0]:
		p.ring(Vector3(sx * 0.117, 0, 0), Vector3.RIGHT, r * 0.635, 0.014, CREAM, 24, 6)
		d.cyl(Vector3(sx * 0.050, 0, 0), Vector3(sx * 0.072, 0, 0), r * 0.63, r * 0.63, BLACK, 24)
		# Speichenscheibe: acht Stege lassen dunkle Löcher frei
		p.cyl(Vector3(sx * 0.070, 0, 0), Vector3(sx * 0.105, 0, 0), r * 0.40, r * 0.33, CREAM, 20)
		for i in 10:
			var a := TAU * i / 10.0
			p.box(Vector3(sx * 0.084, cos(a) * r * 0.49, -sin(a) * r * 0.49), Vector3(0.028, r * 0.30, 0.062), CREAM, Vector3(-a, 0, 0))
		m.cyl(Vector3(sx * 0.100, 0, 0), Vector3(sx * 0.150, 0, 0), 0.058, 0.046, STEEL, 14)
		d.cyl(Vector3(sx * 0.150, 0, 0), Vector3(sx * 0.158, 0, 0), 0.034, 0.028, ORANGE, 12)
		for i in 6:
			var a := TAU * i / 6.0
			m.cyl(Vector3(sx * 0.104, cos(a) * 0.090, sin(a) * 0.090), Vector3(sx * 0.122, cos(a) * 0.090, sin(a) * 0.090), 0.013, 0.012, CHROME, 6)
	root.add_child(_mesh(p, mat("paint")))
	root.add_child(_mesh(d, mat("trim")))
	root.add_child(_mesh(m, mat("chrome")))
	return root


## Umbau Dachträger: Korb, Lichtleiste, Kanister, Zeltrolle, Sandbleche.
static func rack() -> Node3D:
	var root := Node3D.new()
	var t := _kit()
	var p := _kit()
	var c := _kit()
	for z in 9:
		t.box(Vector3(0, 1.585, -0.38 + z * 0.29), Vector3(1.40, 0.018, 0.045), BLACK)
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.72, 1.69, -0.42), Vector3(sx * 0.72, 1.69, 1.98)] as Array[Vector3], 0.015, BLACK, 7)
		t.tube([Vector3(sx * 0.72, 1.585, -0.42), Vector3(sx * 0.72, 1.585, 1.98)] as Array[Vector3], 0.015, BLACK, 7)
		for z in 5:
			t.cyl(Vector3(sx * 0.72, 1.585, -0.42 + z * 0.6), Vector3(sx * 0.72, 1.69, -0.42 + z * 0.6), 0.010, 0.010, BLACK, 6)
	for z: float in [-0.42, 1.98]:
		t.tube([Vector3(-0.72, 1.69, z), Vector3(0.72, 1.69, z)] as Array[Vector3], 0.015, BLACK, 7)
	t.bevel(Vector3(0, 1.655, -0.47), Vector3(1.10, 0.07, 0.06), 0.012, BLACK)
	for i in 9:
		p.box(Vector3(-0.48 + i * 0.12, 1.655, -0.502), Vector3(0.095, 0.045, 0.006), Color(0.95, 0.95, 0.90))
	for i in 2:
		p.bevel(Vector3(0.36 + i * 0.20, 1.76, 1.72), Vector3(0.16, 0.33, 0.34), 0.03, Color(0.30, 0.36, 0.22) if i == 0 else Color(0.70, 0.18, 0.12))
		t.cyl(Vector3(0.36 + i * 0.20, 1.925, 1.64), Vector3(0.36 + i * 0.20, 1.955, 1.64), 0.024, 0.024, BLACK, 8)
	c.cyl(Vector3(-0.60, 1.72, 1.72), Vector3(0.14, 1.72, 1.72), 0.125, 0.125, Color(0.76, 0.62, 0.40), 12, Color(0.62, 0.48, 0.30))
	for x: float in [-0.45, -0.02]:
		c.cyl(Vector3(x, 1.72, 1.72), Vector3(x + 0.035, 1.72, 1.72), 0.130, 0.130, LEATHER, 12)
	for i in 2:
		p.box(Vector3(-0.42, 1.615 + i * 0.030, 0.55), Vector3(0.32, 0.018, 1.25), ORANGE)
		for z in 7:
			t.box(Vector3(-0.42, 1.627 + i * 0.030, 0.02 + z * 0.175), Vector3(0.20, 0.008, 0.05), BLACK)
	root.add_child(_mesh(t, mat("trim")))
	root.add_child(_mesh(p, mat("paint")))
	root.add_child(_mesh(c, mat("cloth")))
	return root
