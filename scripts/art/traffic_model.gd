class_name TrafficModel
extends Node3D
## Fahrzeuge des Gegenverkehrs: Kombi, Sammeltaxi, Laster. Vorne ist -Z, der Boden liegt bei 0.
## Ein Netz für den Aufbau, eins für die Räder, dazu Lampen, die nachts leuchten.

const KINDS: Array[String] = ["kombi", "taxi", "laster"]
const SIZE := {"kombi": Vector3(1.66, 1.50, 4.2), "taxi": Vector3(1.80, 2.05, 4.7), "laster": Vector3(2.06, 2.45, 6.0)}
const DARK := Color(0.13, 0.13, 0.14)
const TRIM := Color(0.68, 0.68, 0.65)
const SEAT := Color(0.32, 0.22, 0.16)

var kind := "kombi"
var hull := Node3D.new()                ## wippt und legt sich in die Kurve
var wheels: Array[MeshInstance3D] = []
var r := 0.33
var lamp_z := -2.1
var _hub := Vector3.ZERO                ## Nabe des Lenkrads
var _lamps: MeshInstance3D
var _k := MeshKit.new()
var _l := MeshKit.new()

static var _lit: StandardMaterial3D


func setup(k: String, sd: int) -> void:
	kind = k
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	_k.jitter = 0.015
	_l.jitter = 0.0
	add_child(hull)
	var hues: Array = {"kombi": [Color(0.70, 0.62, 0.42), Color(0.42, 0.55, 0.60), Color(0.62, 0.28, 0.20), Color(0.82, 0.80, 0.74)],
		"taxi": [Color(0.86, 0.84, 0.78), Color(0.90, 0.72, 0.28), Color(0.45, 0.62, 0.55)],
		"laster": [Color(0.22, 0.42, 0.58), Color(0.70, 0.30, 0.16), Color(0.36, 0.48, 0.28)]}[k]
	var col: Color = hues[rng.randi() % hues.size()]
	match k:
		"kombi":
			_kombi(col, rng)
			_roll(0.33, 0.20, 0.72, [-1.30, 1.28])
			_folk(rng, [Vector3(-0.36, 0.62, 0.05), Vector3(0.36, 0.62, 0.05)], 1, 0.45)
		"taxi":
			_taxi(col, rng)
			_roll(0.35, 0.22, 0.77, [-1.45, 1.35])
			_folk(rng, [Vector3(-0.42, 0.92, -1.05), Vector3(0.42, 0.92, -1.05), Vector3(-0.42, 0.92, 0.05), Vector3(0.42, 0.92, 0.05), Vector3(0.42, 0.92, 1.05)], 3, 0.53)
		"laster":
			_laster(col, rng)
			_roll(0.46, 0.27, 0.84, [-1.95, 1.55])
			_folk(rng, [Vector3(-0.42, 1.18, -1.36), Vector3(0.45, 1.18, -1.36)], 1, 0.79)
	hull.add_child(_k.instance())
	_lamps = _l.instance()
	if _lit == null:
		_lit = StandardMaterial3D.new()
		_lit.vertex_color_use_as_albedo = true
		_lit.vertex_color_is_srgb = true
		_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(_lamps)
	light(false)


func light(on: bool) -> void:
	_lamps.material_override = _lit if on else null


func roll(way: float, steer: float) -> void:
	for i in wheels.size():
		wheels[i].rotation = Vector3(-way / r, steer if i < 2 else 0.0, 0)


## Fahrer immer, die übrigen Plätze nach Zufall
func _folk(rng: RandomNumberGenerator, at: Array, least: int, ground: float) -> void:
	for i in at.size():
		if i >= least and rng.randf() < 0.45:
			continue
		# Der Fahrer greift ans Lenkrad
		var rim: Array[Vector3] = []
		if i == 0:
			for h in Folk.grips(_hub, -0.42, 0.16):
				rim.append(h - (at[i] as Vector3))
		var p := Models.bust(rng.randi() % 900 + 20, "", ground - (at[i] as Vector3).y, rim)
		p.position = at[i]
		hull.add_child(p)


func _roll(rad: float, w: float, x: float, zs: Array) -> void:
	r = rad
	var k := MeshKit.new()
	k.jitter = 0.0
	k.cyl(Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, 0), rad, rad, DARK.lightened(0.03), 16)
	for s: float in [-1.0, 1.0]:
		k.cyl(Vector3(s * w * 0.5, 0, 0), Vector3(s * (w * 0.5 + 0.012), 0, 0), rad * 0.60, rad * 0.56, TRIM.darkened(0.12), 12)
		k.cyl(Vector3(s * w * 0.5, 0, 0), Vector3(s * (w * 0.5 + 0.035), 0, 0), rad * 0.22, rad * 0.18, DARK.lightened(0.15), 8)
		for i in 5:
			var a := TAU * i / 5.0
			k.cyl(Vector3(s * w * 0.5, sin(a) * rad * 0.40, cos(a) * rad * 0.40), Vector3(s * (w * 0.5 + 0.020), sin(a) * rad * 0.40, cos(a) * rad * 0.40), rad * 0.075, rad * 0.07, DARK, 5)
	for i in 14:
		var a := TAU * i / 14.0
		k.box(Vector3(0, sin(a) * rad * 0.985, cos(a) * rad * 0.985), Vector3(w * 0.96, 0.035, 0.05), DARK.darkened(0.25), Vector3(-a, 0, 0))
	var mesh := k.commit()
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			var m := MeshInstance3D.new()
			m.mesh = mesh
			m.position = Vector3(s * x, rad, z)
			add_child(m)
			wheels.append(m)
			# Radkasten
			_k.cyl(Vector3(s * (x - w * 0.6), rad + 0.03, z), Vector3(s * (x + 0.055), rad + 0.03, z), rad * 1.22, rad * 1.22, DARK.darkened(0.45), 14)


func _face(w: float, y: float, z: float, lamp_x: float, lamp_r: float, tail_z: float, tail_y: float) -> void:
	lamp_z = z
	for s: float in [-1.0, 1.0]:
		_k.cyl(Vector3(s * lamp_x, y, z + 0.02), Vector3(s * lamp_x, y, z - 0.05), lamp_r * 1.2, lamp_r * 1.12, TRIM, 10)
		_l.cyl(Vector3(s * lamp_x, y, z - 0.04), Vector3(s * lamp_x, y, z - 0.065), lamp_r, lamp_r * 0.9, Color(1.0, 0.95, 0.80), 10)
		_l.box(Vector3(s * (w * 0.5 - 0.13), tail_y, tail_z + 0.015), Vector3(0.15, 0.17, 0.04), Color(0.80, 0.10, 0.06))
		_k.box(Vector3(s * (w * 0.5 - 0.13), tail_y - 0.13, tail_z + 0.015), Vector3(0.15, 0.07, 0.035), Color(0.92, 0.55, 0.14))
	_k.box(Vector3(0, y, z - 0.01), Vector3((lamp_x - lamp_r * 1.3) * 2.0, 0.17, 0.03), DARK)
	for i in 4:
		_k.box(Vector3(0, y - 0.06 + i * 0.04, z - 0.03), Vector3((lamp_x - lamp_r * 1.4) * 2.0, 0.012, 0.015), TRIM)
	_k.box(Vector3(0, tail_y - 0.12, tail_z + 0.02), Vector3(0.42, 0.11, 0.02), Color(0.92, 0.82, 0.40))
	_k.box(Vector3(0, y - 0.25, z - 0.08), Vector3(0.42, 0.11, 0.02), Color(0.94, 0.92, 0.86))


## Hohler Aufbau: Bodenwanne, Block vorn und hinten, dazwischen dünne Türwände. at = Mitte, cut = Innenraum von z bis z
func _tub(at: Vector3, size: Vector3, ch: float, cut: Vector2, floor_y: float, col: Color) -> void:
	var y0 := at.y - size.y * 0.5
	var y1 := at.y + size.y * 0.5
	var z0 := at.z - size.z * 0.5
	var z1 := at.z + size.z * 0.5
	_k.bevel(Vector3(0, (y0 + floor_y) * 0.5, at.z), Vector3(size.x, floor_y - y0, size.z), minf(ch, (floor_y - y0) * 0.4), col)
	for e: Vector2 in [Vector2(z0, cut.x), Vector2(cut.y, z1)]:
		_k.bevel(Vector3(0, at.y, (e.x + e.y) * 0.5), Vector3(size.x, size.y, e.y - e.x), minf(ch, (e.y - e.x) * 0.4), col)
	for s: float in [-1.0, 1.0]:
		_k.bevel(Vector3(s * (size.x * 0.5 - 0.045), (y0 + 0.02 + y1) * 0.5, (cut.x + cut.y) * 0.5), Vector3(0.09, y1 - y0 - 0.02, cut.y - cut.x + ch * 2.2), 0.02, col)
	_k.box(Vector3(0, floor_y + 0.005, (cut.x + cut.y) * 0.5), Vector3(size.x - 0.16, 0.02, cut.y - cut.x), DARK.lightened(0.04))


func _cushion(at: Vector3, w: float, col: Color) -> void:
	_k.bevel(at + Vector3(0, -0.10, -0.02), Vector3(w, 0.13, 0.50), 0.03, col.lightened(0.05))


## Offene Fensterreihe zwischen Gürtellinie und Dach: Säulen, Dach, dunkler Innenraum
func _cabin(w: float, y0: float, y1: float, z0: float, z1: float, rake: float, posts: Array, col: Color, roof: Color) -> void:
	var t := w * 0.5 - 0.09
	var b := w * 0.5 - 0.03
	_k.bevel(Vector3(0, y1, (z0 + rake + z1) * 0.5), Vector3(t * 2.0 + 0.06, 0.09, z1 - z0 - rake + 0.10), 0.03, roof)
	for s: float in [-1.0, 1.0]:
		_k.cyl(Vector3(s * b, y0, z0), Vector3(s * t, y1, z0 + rake), 0.040, 0.036, col, 5)
		_k.cyl(Vector3(s * b, y0, z1), Vector3(s * t, y1, z1 - 0.05), 0.055, 0.050, col, 5)
		for z: float in posts:
			_k.cyl(Vector3(s * b, y0, z), Vector3(s * t, y1, z), 0.035, 0.032, col, 5)
		# Spiegel
		_k.box(Vector3(s * (w * 0.5 + 0.09), y0 + 0.13, z0 + 0.16), Vector3(0.13, 0.16, 0.05), DARK)
	# Heckscheibe
	_k.quad(Vector3(-b, y0, z1), Vector3(b, y0, z1), Vector3(t, y1, z1 - 0.05), Vector3(-t, y1, z1 - 0.05), Color(0.20, 0.27, 0.30), Vector3(0, y0, z0))
	# Lenkrad
	_hub = Vector3(-0.38, y0 + 0.07, z0 + rake + 0.10)
	_k.ring(_hub, Basis(Vector3.RIGHT, -0.42) * Vector3.BACK, 0.16, 0.016, DARK, 12, 4)
	_k.cyl(_hub, _hub + Vector3(0, -0.09, -0.18), 0.03, 0.03, DARK, 6)
	_k.box(_hub, Vector3(0.30, 0.03, 0.02), DARK, Vector3(-0.42, 0, 0))
	_k.box(Vector3(0, y0 + 0.02, z0 + rake * 0.5 + 0.05), Vector3(w - 0.16, 0.16, 0.22), DARK.lightened(0.05))


func _flank(w: float, y: float, h: float, col: Color, seams: Array, grips: Array) -> void:
	for s: float in [-1.0, 1.0]:
		for z: float in seams:
			_k.box(Vector3(s * (w * 0.5 + 0.001), y, z), Vector3(0.008, h, 0.018), col.darkened(0.45))
		for z: float in grips:
			_k.box(Vector3(s * (w * 0.5 + 0.012), y + h * 0.28, z), Vector3(0.024, 0.03, 0.14), TRIM)


func _kombi(col: Color, rng: RandomNumberGenerator) -> void:
	_tub(Vector3(0, 0.60, 0), Vector3(1.62, 0.48, 4.1), 0.08, Vector2(-0.80, 1.22), 0.44, col)
	_k.box(Vector3(0, 0.38, 0), Vector3(1.52, 0.12, 3.8), DARK)
	_k.frustum(Vector3(0, 0.82, -1.42), Vector2(1.44, 1.16), Vector2(1.32, 1.02), 0.06, col.lightened(0.05))
	_cabin(1.60, 0.84, 1.44, -0.84, 1.96, 0.46, [0.34, 1.16], col, col.lightened(0.14))
	_flank(1.62, 0.62, 0.38, col, [-0.72, 0.34, 1.10], [0.20, 0.98])
	for x: float in [-0.36, 0.36]:
		_k.box(Vector3(x, 0.92, 0.32), Vector3(0.48, 0.46, 0.11), SEAT, Vector3(0.14, 0, 0))
		_cushion(Vector3(x, 0.62, 0.05), 0.48, SEAT)
	_cushion(Vector3(0, 0.66, 0.80), 1.30, SEAT)
	_k.box(Vector3(0, 0.90, 1.05), Vector3(1.30, 0.42, 0.11), SEAT, Vector3(0.14, 0, 0))
	_face(1.62, 0.66, -2.05, 0.60, 0.115, 2.05, 0.68)
	for z: float in [-2.10, 2.10]:
		_k.bevel(Vector3(0, 0.43, z), Vector3(1.62, 0.13, 0.12), 0.03, TRIM.darkened(0.08))
	# Dachgepäck
	for x: float in [-0.55, 0.55]:
		_k.box(Vector3(x, 1.54, 0.75), Vector3(0.03, 0.04, 1.9), DARK)
	for z: float in [0.0, 0.75, 1.5]:
		_k.box(Vector3(0, 1.54, z), Vector3(1.16, 0.03, 0.04), DARK)
	_bags(Vector3(0, 1.56, 0.75), Vector2(1.0, 1.7), 5, rng)


## Koffer, Säcke, Matratze und Kanister
func _bags(o: Vector3, size: Vector2, n: int, rng: RandomNumberGenerator) -> void:
	var hues := [Color(0.60, 0.42, 0.26), Color(0.70, 0.30, 0.20), Color(0.28, 0.42, 0.46), Color(0.82, 0.70, 0.46), Color(0.46, 0.50, 0.30)]
	for i in n:
		var p := o + Vector3((-0.25 if i % 2 == 0 else 0.25) * size.x, 0, (float(i) / maxi(n - 1, 1) - 0.5) * size.y * 0.8)
		var c: Color = hues[rng.randi() % hues.size()]
		var h := rng.randf_range(0.20, 0.34)
		if rng.randf() < 0.5:
			_k.bevel(p + Vector3(0, h * 0.5, 0), Vector3(size.x * 0.46, h, size.y / n * 1.25), 0.03, c)
			_k.box(p + Vector3(0, h * 0.5, 0), Vector3(size.x * 0.47, h + 0.01, 0.04), c.darkened(0.4))
		else:
			_k.blob(p + Vector3(0, h * 0.48, 0), Vector3(size.x * 0.25, h * 0.55, size.y / n * 0.75), c, 8, 5, 0.10, rng.randi())


func _taxi(col: Color, rng: RandomNumberGenerator) -> void:
	var band: Color = [Color(0.78, 0.26, 0.14), Color(0.16, 0.42, 0.50), Color(0.88, 0.60, 0.14)][rng.randi() % 3]
	_tub(Vector3(0, 0.78, 0), Vector3(1.76, 0.72, 4.6), 0.09, Vector2(-1.98, 1.62), 0.52, col)
	_k.box(Vector3(0, 0.40, 0), Vector3(1.66, 0.12, 4.3), DARK)
	_cabin(1.74, 1.13, 1.92, -2.02, 2.24, 0.42, [-0.72, 0.42, 1.36], col, col.lightened(0.10))
	_flank(1.76, 0.78, 0.60, col, [-1.55, -0.72, 0.42], [-0.86, -0.50])
	# Streifen rundum, vorne spitz
	for s: float in [-1.0, 1.0]:
		_k.box(Vector3(s * 0.882, 0.94, 0.1), Vector3(0.010, 0.12, 4.2), band)
		_k.box(Vector3(s * 0.882, 0.82, 0.1), Vector3(0.010, 0.04, 4.2), band.lightened(0.35))
	_k.box(Vector3(0, 1.02, -2.305), Vector3(1.40, 0.08, 0.012), band)
	for z: float in [-0.70, 0.40, 1.40]:
		for x: float in [-0.42, 0.42]:
			_k.box(Vector3(x, 1.18, z), Vector3(0.58, 0.60, 0.11), SEAT.lerp(band, 0.35), Vector3(0.12, 0, 0))
			_cushion(Vector3(x, 0.92, z - 0.35), 0.58, SEAT.lerp(band, 0.35))
	_face(1.76, 0.80, -2.30, 0.66, 0.12, 2.30, 0.92)
	for z: float in [-2.36, 2.36]:
		_k.bevel(Vector3(0, 0.48, z), Vector3(1.76, 0.16, 0.13), 0.03, DARK.lightened(0.10))
	# Dachträger, hoch beladen
	for x: float in [-0.66, 0.66]:
		_k.box(Vector3(x, 2.08, 0.35), Vector3(0.03, 0.03, 2.9), DARK)
		for z: float in [-1.0, 0.35, 1.7]:
			_k.box(Vector3(x, 2.02, z), Vector3(0.03, 0.12, 0.03), DARK)
	for z: float in [-1.0, -0.1, 0.8, 1.7]:
		_k.box(Vector3(0, 2.03, z), Vector3(1.34, 0.03, 0.04), DARK)
	_bags(Vector3(0, 2.05, 0.45), Vector2(1.2, 2.5), 7, rng)
	# Schriftfeld auf der Stirn
	_k.box(Vector3(0, 1.99, -1.62), Vector3(1.05, 0.15, 0.05), band)
	for i in 5:
		_k.box(Vector3(-0.36 + i * 0.18, 1.99, -1.65), Vector3(0.10, 0.07, 0.012), Color(0.96, 0.92, 0.80))


func _laster(col: Color, rng: RandomNumberGenerator) -> void:
	var wood := Color(0.55, 0.38, 0.22)
	_k.box(Vector3(0, 0.62, 0.1), Vector3(0.90, 0.20, 5.6), DARK)
	# Haube, Kotflügel, Fahrerhaus
	_k.bevel(Vector3(0, 0.98, -2.42), Vector3(1.24, 0.56, 0.98), 0.08, col)
	_k.box(Vector3(0, 0.70, -2.35), Vector3(1.80, 0.14, 1.20), DARK)
	for s: float in [-1.0, 1.0]:
		_k.frustum(Vector3(s * 0.79, 0.80, -2.15), Vector2(0.42, 1.40), Vector2(0.38, 0.95), 0.30, col.darkened(0.10))
	_tub(Vector3(0, 1.06, -1.42), Vector3(1.86, 0.78, 1.24), 0.06, Vector2(-1.94, -0.94), 0.78, col)
	_cabin(1.84, 1.44, 2.14, -1.98, -0.84, 0.26, [], col, col.lightened(0.10))
	_flank(1.86, 1.10, 0.60, col, [-1.92, -0.95], [-1.10])
	_k.box(Vector3(0, 1.42, -1.20), Vector3(1.50, 0.62, 0.12), SEAT, Vector3(0.10, 0, 0))
	_cushion(Vector3(0, 1.18, -1.36), 1.50, SEAT)
	_face(1.90, 0.98, -2.90, 0.50, 0.12, 2.92, 0.80)
	_k.bevel(Vector3(0, 0.60, -2.98), Vector3(1.90, 0.20, 0.14), 0.03, TRIM.darkened(0.15))
	_k.cyl(Vector3(0.86, 1.0, -0.72), Vector3(0.86, 2.45, -0.72), 0.05, 0.05, DARK.lightened(0.1), 7)
	# Pritsche mit Brettern
	_k.box(Vector3(0, 1.02, 1.18), Vector3(2.02, 0.10, 3.55), wood.darkened(0.25))
	for s: float in [-1.0, 1.0]:
		for i in 4:
			_k.box(Vector3(s * 0.99, 1.18 + i * 0.21, 1.18), Vector3(0.05, 0.16, 3.55), wood.lightened(0.04 * (i % 2)))
		for i in 5:
			_k.box(Vector3(s * 1.02, 1.46, -0.52 + i * 0.85), Vector3(0.04, 0.92, 0.09), col.darkened(0.12))
	for z: float in [-0.58, 2.94]:
		for i in 4:
			_k.box(Vector3(0, 1.18 + i * 0.21, z), Vector3(2.02, 0.16, 0.05), wood.lightened(0.04 * ((i + 1) % 2)))
	# Ladung: Säcke, darüber Matratzen, Kanister und Bananen
	for i in 16:
		_k.blob(Vector3((-0.48 if i % 2 == 0 else 0.48) + rng.randf_range(-0.05, 0.05), 1.55 + 0.30 * float(i / 8), -0.25 + (i / 2) % 4 * 0.82 + 0.2 * float(i / 8)), Vector3(0.46, 0.24, 0.42), Color(0.80, 0.70, 0.50).darkened(rng.randf() * 0.18), 9, 5, 0.08, i + 1)
	_k.bevel(Vector3(0.20, 2.22, 0.55), Vector3(1.15, 0.16, 1.75), 0.05, Color(0.40, 0.56, 0.62))
	for i in 7:
		_k.box(Vector3(0.20, 2.225, -0.22 + i * 0.26), Vector3(1.16, 0.165, 0.06), Color(0.86, 0.82, 0.70))
	for i in 3:
		_k.bevel(Vector3(-0.68, 2.20, 0.2 + i * 0.36), Vector3(0.30, 0.38, 0.24), 0.04, Color(0.90, 0.74, 0.22))
	for i in 5:
		_k.blob(Vector3(-0.35 + i * 0.22, 2.10, 2.35), Vector3(0.13, 0.26, 0.20), Color(0.52, 0.66, 0.24), 6, 4, 0.10, i + 3)
	_k.box(Vector3(0, 0.84, 2.88), Vector3(1.96, 0.34, 0.07), DARK)
	# Spritzlappen
	for s: float in [-1.0, 1.0]:
		_k.box(Vector3(s * 0.84, 0.52, 2.20), Vector3(0.34, 0.44, 0.03), DARK)
