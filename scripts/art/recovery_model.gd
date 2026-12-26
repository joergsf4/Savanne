class_name RecoveryModel
extends VehicleModel
## Der Bergetruck: Fernfahrerhaus über dem Motor, Ladefläche mit Kran, Seiltrommel, Werkzeugkästen und Rundumleuchten.

const AX := 1.60
const CAB0 := -2.62
const CAB1 := -0.94
const DECK := 0.88
const HW := 0.96
const STRIPE := Color(0.96, 0.93, 0.84)

var _beacon: Array[Node3D] = []
var _beacon_mat: StandardMaterial3D


func _build() -> void:
	paint = Color(0.86, 0.44, 0.13)
	paint_d = Color(0.52, 0.22, 0.08)
	seat_col = Color(0.24, 0.24, 0.26)
	x_out = 0.94
	x_top = 0.86
	y_belt = 1.36
	y_roof = 2.04
	_body()
	_face()
	_upper()
	_deck()
	_crane()
	_back()
	_under()
	_inside()
	_things()
	_axle_heavy(-AX, true)
	_axle_heavy(AX, false)
	_antenna_node(Vector3(0.80, 2.06, -1.20), YELLOW_FLAG)


const YELLOW_FLAG := Color(0.95, 0.74, 0.22)


func _body() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-1.0, 1.0]:
		var pr := _outline([Vector2(CAB0, y_belt), Vector2(CAB0, 0.42), Vector2(CAB0 + 0.08, 0.30)], [-AX], 0.69, 0.30, [Vector2(CAB1 + 0.02, 0.30), Vector2(CAB1 + 0.02, y_belt)])
		_flank(sx, pr, [-AX], 0.69, 0.30, paint, Vector2(-2.58, CAB1), 0.88, true, -0.06)
		var x := sx * (x_out + 0.001)
		_door_gap(x, -2.44, -1.12, 0.80, y_belt)
		_handle(sx * 0.958, 1.22, -1.26)
		for y: float in [0.92, 1.26]:
			t.box(Vector3(sx * 0.950, y, -2.40), Vector3(0.022, 0.060, 0.080), TRIM)
		# Weiße Bauchbinde mit Namen
		p.box(Vector3(x, 1.06, -1.77), Vector3(0.006, 0.17, 1.66), STRIPE)
		_side_text("NDOVU", Vector3(sx * 0.946, 1.06, -1.76), 0.022, paint_d, sx)
		p.box(Vector3(x, 1.310, -1.77), Vector3(0.020, 0.030, 1.66), paint.lightened(0.06))
		# Leiterstufen vor dem Rad
		for y: float in [0.05, 0.33]:
			m.box(Vector3(sx * 0.93, y, -2.44), Vector3(0.10, 0.022, 0.30), STEEL.darkened(0.2))
		for z: float in [-2.58, -2.30]:
			t.box(Vector3(sx * 0.93, 0.20, z), Vector3(0.05, 0.34, 0.022), BLACK)
		_k("chrome").tube([Vector3(sx * 0.955, 1.22, -1.02), Vector3(sx * 1.00, 1.26, -1.02), Vector3(sx * 1.00, 1.76, -1.02), Vector3(sx * 0.955, 1.80, -1.02)] as Array[Vector3], 0.012, CHROME, 7)
		_lens("amber").bevel(Vector3(sx * 0.950, 1.20, -2.52), Vector3(0.014, 0.05, 0.10), 0.005, AMBER)
	t.box(Vector3(0, 0.52, -1.72), Vector3(1.02, 0.56, 1.70), BLACK)
	p.box(Vector3(0, 0.95, CAB1), Vector3(1.86, 0.84, 0.04), paint)
	t.box(Vector3(0, 0.78, -1.77), Vector3(1.80, 0.06, 1.66), BLACK)


## Steile Front: großer Grill, Doppelscheinwerfer im Stoßfänger, Warnstreifen, schwere Winde
func _face() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	var m := _k("metal")
	var z := CAB0
	p.box(Vector3(0, 0.93, z + 0.02), Vector3(1.80, 0.86, 0.05), paint)
	t.box(Vector3(0, 0.835, z - 0.012), Vector3(1.30, 0.46, 0.03), BLACK)
	for i in 7:
		t.box(Vector3(0, 0.655 + i * 0.060, z - 0.030), Vector3(1.26, 0.022, 0.045), TRIM.lightened(0.10), Vector3(0.45, 0, 0))
	for y: float in [0.605, 1.065]:
		c.box(Vector3(0, y, z - 0.034), Vector3(1.32, 0.018, 0.020), CHROME)
	for sx: float in [-1.0, 1.0]:
		c.box(Vector3(sx * 0.66, 0.835, z - 0.034), Vector3(0.018, 0.46, 0.020), CHROME)
		t.box(Vector3(sx * 0.30, 0.835, z - 0.040), Vector3(0.024, 0.44, 0.05), TRIM)
	_text(c, "NDOVU", Vector3(0, 1.200, z - 0.012), 0.036, CHROME, true)
	# Stoßfänger mit rot-weißen Schrägstreifen
	t.bevel(Vector3(0, 0.40, z - 0.075), Vector3(1.94, 0.32, 0.17), 0.030, TRIM)
	for sx: float in [-1.0, 1.0]:
		for i in 5:
			var x := sx * (0.44 + i * 0.105)
			var w := sx * 0.052
			var y0 := 0.262
			p.quad_n(Vector3(x, y0, z - 0.1615), Vector3(x + w, y0, z - 0.1615), Vector3(x + w + sx * 0.03, y0 + 0.045, z - 0.1615), Vector3(x + sx * 0.03, y0 + 0.045, z - 0.1615), RED, Vector3.FORWARD)
			p.quad_n(Vector3(x + w, y0, z - 0.1615), Vector3(x + w * 2, y0, z - 0.1615), Vector3(x + w * 2 + sx * 0.03, y0 + 0.045, z - 0.1615), Vector3(x + w + sx * 0.03, y0 + 0.045, z - 0.1615), STRIPE, Vector3.FORWARD)
		_round_lamp(Vector3(sx * 0.60, 0.435, z - 0.170), 0.085)
		_round_lamp(Vector3(sx * 0.80, 0.435, z - 0.170), 0.085)
		_lens("amber").bevel(Vector3(sx * 0.935, 0.435, z - 0.150), Vector3(0.05, 0.13, 0.04), 0.008, AMBER)
		m.box(Vector3(sx * 0.38, 0.24, z - 0.18), Vector3(0.034, 0.11, 0.12), STEEL.darkened(0.3))
		m.ring(Vector3(sx * 0.38, 0.185, z - 0.235), Vector3.RIGHT, 0.055, 0.014, ORANGE, 12)
	# Winde mit breiter Trommel
	_solid()
	t.box(Vector3(0, 0.325, z - 0.17), Vector3(0.72, 0.03, 0.30), TRIM)
	for i in 11:
		m.cyl(Vector3(-0.187 + i * 0.034, 0.445, z - 0.14), Vector3(-0.155 + i * 0.034, 0.445, z - 0.14), 0.078 + 0.008 * (i % 2), 0.078 + 0.008 * (i % 2), STEEL.darkened(0.2), 14)
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.195, 0.445, z - 0.14), Vector3(sx * 0.220, 0.445, z - 0.14), 0.115, 0.115, ORANGE.darkened(0.1), 16)
		t.cyl(Vector3(sx * 0.220, 0.445, z - 0.14), Vector3(sx * 0.345, 0.445, z - 0.14), 0.080, 0.070, TRIM.lightened(0.06), 14)
	for y: float in [0.40, 0.49]:
		m.cyl(Vector3(-0.20, y, z - 0.275), Vector3(0.20, y, z - 0.275), 0.017, 0.017, CHROME, 9)
	for x: float in [-0.21, 0.21]:
		m.box(Vector3(x, 0.435, z - 0.255), Vector3(0.020, 0.16, 0.12), STEEL.darkened(0.2))
	m.ring(Vector3(0.03, 0.380, z - 0.315), Vector3.RIGHT, 0.044, 0.014, ORANGE, 11)
	_solid_end(Vector3(0, 0.34, z - 0.10), 0.25)
	_plate(Vector3(0, 0.560, z - 0.050), true)


func _upper() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	for sx: float in [-1.0, 1.0]:
		p.hexa(_pillar(sx, CAB0 + 0.05, CAB0 + 0.24, 0.090, 0.080), paint)
		p.hexa(_pillar(sx, -1.05, -1.06, 0.20, 0.17), paint)
		p.hexa([Vector3(sx * 0.79, 1.985, CAB0 + 0.20), Vector3(sx * 0.872, 1.985, CAB0 + 0.20), Vector3(sx * 0.872, 1.985, CAB1), Vector3(sx * 0.79, 1.985, CAB1),
			Vector3(sx * 0.79, 2.045, CAB0 + 0.22), Vector3(sx * 0.86, 2.045, CAB0 + 0.22), Vector3(sx * 0.86, 2.045, CAB1 - 0.01), Vector3(sx * 0.79, 2.045, CAB1 - 0.01)] as Array[Vector3], paint)
		t.box(Vector3(sx * 0.912, 1.368, -1.80), Vector3(0.05, 0.020, 1.50), BLACK)
		t.cyl(Vector3(sx * 0.908, 1.38, -2.14), Vector3(sx * 0.862, 1.98, -2.08), 0.012, 0.012, BLACK, 5)
		_mirror(Vector3(sx * 0.92, 1.44, -2.46), Vector3(sx * 1.16, 1.66, -2.54), Vector2(0.17, 0.36))
		t.tube([Vector3(sx * 0.88, 1.92, -2.36), Vector3(sx * 1.10, 1.86, -2.53)] as Array[Vector3], 0.012, BLACK, 6)
		_pane(Vector3(sx * 0.908, 1.36, CAB0 + 0.09), Vector3(sx * 0.908, 1.36, -1.15), Vector3(sx * 0.846, 2.00, -1.15), Vector3(sx * 0.846, 2.00, CAB0 + 0.27))
		# Drucklufthörner
		c.cyl(Vector3(sx * 0.34, 2.150, -1.70), Vector3(sx * 0.34, 2.150, -2.16), 0.016, 0.024, CHROME, 10)
		c.cyl(Vector3(sx * 0.34, 2.150, -2.16), Vector3(sx * 0.34, 2.150, -2.26), 0.024, 0.060, CHROME, 14, BLACK)
		c.box(Vector3(sx * 0.34, 2.115, -1.90), Vector3(0.03, 0.05, 0.04), CHROME)
	p.box(Vector3(0, 1.375, CAB0 + 0.045), Vector3(1.78, 0.050, 0.07), paint)
	p.box(Vector3(0, 2.015, CAB0 + 0.240), Vector3(1.66, 0.060, 0.07), paint)
	p.box(Vector3(0, 1.995, CAB1 - 0.02), Vector3(1.66, 0.100, 0.05), paint)
	p.box(Vector3(0, 1.420, CAB1), Vector3(1.80, 0.12, 0.04), paint)
	t.cyl(Vector3(0, 1.39, CAB0 + 0.045), Vector3(0, 2.00, CAB0 + 0.235), 0.012, 0.012, BLACK, 6)
	p.frustum(Vector3(0, 2.040, -1.67), Vector2(1.80, 1.50), Vector2(1.78, 1.48), 0.022, STRIPE)
	p.frustum(Vector3(0, 2.062, -1.67), Vector2(1.78, 1.48), Vector2(1.56, 1.26), 0.046, STRIPE)
	# Sonnenblende mit fünf Begrenzungsleuchten
	t.hexa([Vector3(-0.84, 1.975, CAB0 + 0.02), Vector3(0.84, 1.975, CAB0 + 0.02), Vector3(0.86, 2.030, CAB0 + 0.22), Vector3(-0.86, 2.030, CAB0 + 0.22),
		Vector3(-0.84, 1.990, CAB0 + 0.02), Vector3(0.84, 1.990, CAB0 + 0.02), Vector3(0.86, 2.060, CAB0 + 0.22), Vector3(-0.86, 2.060, CAB0 + 0.22)] as Array[Vector3], paint_d)
	for i in 5:
		_lens("amber").bevel(Vector3(-0.56 + i * 0.28, 2.075, CAB0 + 0.19), Vector3(0.085, 0.036, 0.05), 0.010, AMBER)
	for x: float in [-0.66, -0.20, 0.26]:
		_wipers(1.400, CAB0 + 0.030, 0.30, [x])
	_pane(Vector3(-0.88, 1.38, CAB0 + 0.045), Vector3(0.88, 1.38, CAB0 + 0.045), Vector3(0.82, 2.00, CAB0 + 0.235), Vector3(-0.82, 2.00, CAB0 + 0.235), Color(0.24, 0.36, 0.36, 0.22))
	_pane(Vector3(-0.72, 1.49, CAB1), Vector3(0.72, 1.49, CAB1), Vector3(0.70, 1.94, CAB1 - 0.015), Vector3(-0.70, 1.94, CAB1 - 0.015))
	# Ansaugrohr rechts, Auspuffrohr links hinter dem Fahrerhaus
	t.tube([Vector3(0.80, 0.70, -0.80), Vector3(0.80, 2.05, -0.80)] as Array[Vector3], 0.060, BLACK, 12)
	t.cyl(Vector3(0.80, 2.05, -0.80), Vector3(0.80, 2.11, -0.80), 0.095, 0.110, BLACK, 14)
	t.cyl(Vector3(0.80, 2.11, -0.80), Vector3(0.80, 2.20, -0.80), 0.110, 0.070, BLACK, 14)
	c.cyl(Vector3(-0.80, 0.62, -0.80), Vector3(-0.80, 1.72, -0.80), 0.062, 0.062, CHROME, 14)
	c.cyl(Vector3(-0.80, 1.72, -0.80), Vector3(-0.80, 2.12, -0.80), 0.042, 0.042, CHROME, 12)
	c.cyl(Vector3(-0.80, 2.12, -0.80), Vector3(-0.80, 2.24, -0.74), 0.042, 0.044, CHROME, 12, BLACK)
	for i in 6:
		for s: float in [-0.066, 0.066]:
			t.box(Vector3(-0.80 + s, 0.92 + i * 0.13, -0.80), Vector3(0.006, 0.06, 0.05), BLACK)
	# Rundumleuchten: der Spiegel darin dreht sich
	_beacon_mat = _emissive(Color.WHITE, Color(1.0, 0.55, 0.08))
	for sx: float in [-1.0, 1.0]:
		var o := Vector3(sx * 0.66, 2.105, -1.42)
		t.cyl(o, o + Vector3(0, 0.05, 0), 0.075, 0.070, BLACK, 16)
		_lens("amber").cyl(o + Vector3(0, 0.05, 0), o + Vector3(0, 0.15, 0), 0.062, 0.056, AMBER, 16)
		_lens("amber").cyl(o + Vector3(0, 0.15, 0), o + Vector3(0, 0.175, 0), 0.056, 0.030, AMBER, 16)
		var n := Node3D.new()
		n.position = o + Vector3(0, 0.10, 0)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var k := _kit()
		k.box(Vector3(0, 0, 0.066), Vector3(0.075, 0.085, 0.006), Color(1.0, 0.86, 0.55))
		n.add_child(_mesh(k, _beacon_mat))
		n.visible = false
		add_child(n)
		_beacon.append(n)


## Plattform aus Riffelblech, Kotflügel, Staukästen, Geländer
func _deck() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	var z0 := -0.66
	var z1 := 2.60
	var mid := (z0 + z1) * 0.5
	m.box(Vector3(0, DECK - 0.025, mid), Vector3(HW * 2.0, 0.050, z1 - z0), STEEL.darkened(0.38))
	for i in 16:
		for j in 5:
			m.box(Vector3(-0.72 + j * 0.36, DECK + 0.003, z0 + 0.14 + i * 0.20), Vector3(0.13, 0.006, 0.020), STEEL.darkened(0.12), Vector3(0, 0.7 if (i + j) % 2 == 0 else -0.7, 0))
	for sx: float in [-1.0, 1.0]:
		p.box(Vector3(sx * HW, DECK - 0.05, mid), Vector3(0.05, 0.13, z1 - z0), paint)
		for i in 9:
			p.box(Vector3(sx * (HW + 0.027), DECK - 0.05, z0 + 0.20 + i * 0.355), Vector3(0.006, 0.075, 0.18), STRIPE if i % 2 == 0 else RED)
		# Kotflügel hinten: kantig, mit Gummilippe
		m.hexa([Vector3(sx * 0.68, 0.40, 0.84), Vector3(sx * 1.08, 0.40, 0.84), Vector3(sx * 1.08, 0.40, 0.88), Vector3(sx * 0.68, 0.40, 0.88),
			Vector3(sx * 0.68, 0.76, 1.12), Vector3(sx * 1.08, 0.76, 1.12), Vector3(sx * 1.08, 0.80, 1.12), Vector3(sx * 0.68, 0.80, 1.12)] as Array[Vector3], STEEL.darkened(0.5))
		m.box(Vector3(sx * 0.88, 0.785, AX), Vector3(0.40, 0.030, 0.98), STEEL.darkened(0.5))
		m.hexa([Vector3(sx * 0.68, 0.40, 2.36), Vector3(sx * 1.08, 0.40, 2.36), Vector3(sx * 1.08, 0.40, 2.32), Vector3(sx * 0.68, 0.40, 2.32),
			Vector3(sx * 0.68, 0.80, 2.08), Vector3(sx * 1.08, 0.80, 2.08), Vector3(sx * 1.08, 0.76, 2.08), Vector3(sx * 0.68, 0.76, 2.08)] as Array[Vector3], STEEL.darkened(0.5))
		t.box(Vector3(sx * 0.88, 0.18, 2.36), Vector3(0.36, 0.46, 0.014), BLACK)
		# Staukästen zwischen den Achsen mit Griffen
		p.bevel(Vector3(sx * 0.82, 0.55, 0.05), Vector3(0.30, 0.46, 1.22), 0.018, paint)
		for z: float in [-0.25, 0.35]:
			t.box(Vector3(sx * 0.973, 0.55, z), Vector3(0.006, 0.38, 0.52), paint_d)
			p.box(Vector3(sx * 0.976, 0.55, z), Vector3(0.008, 0.355, 0.495), paint.lightened(0.04))
			_k("chrome").bevel(Vector3(sx * 0.986, 0.66, z), Vector3(0.020, 0.035, 0.12), 0.006, CHROME)
		# Geländerstangen mit Kette
		for z: float in [0.62, 1.60, 2.54]:
			m.cyl(Vector3(sx * 0.90, DECK, z), Vector3(sx * 0.90, DECK + 0.42, z), 0.020, 0.020, YELLOW_FLAG, 8)
			m.blob(Vector3(sx * 0.90, DECK + 0.43, z), Vector3.ONE * 0.028, YELLOW_FLAG, 8, 5, 0.0)
		for s in 2:
			for i in 15:
				var f := i / 14.0
				m.ring(Vector3(sx * 0.90, DECK + 0.40 - sin(f * PI) * 0.11, lerpf(0.62, 1.60, f) + s * 0.96), Vector3(1.0, 0.2, 0) if i % 2 == 0 else Vector3(0.2, 1.0, 0), 0.026, 0.006, STEEL, 7, 3)
	# Stirnwand mit Lochgitter schützt die Kabine
	for x: float in [-0.62, 0.62]:
		m.box(Vector3(x, DECK + 0.52, z0 + 0.03), Vector3(0.06, 1.04, 0.06), paint_d)
	m.box(Vector3(0, DECK + 1.04, z0 + 0.03), Vector3(1.30, 0.06, 0.06), paint_d)
	for i in 9:
		t.cyl(Vector3(-0.50 + i * 0.125, DECK + 0.05, z0 + 0.03), Vector3(-0.50 + i * 0.125, DECK + 1.02, z0 + 0.03), 0.009, 0.009, BLACK, 5)


## Kran mit Seiltrommel, Ausleger, Hubzylinder und Haken
func _crane() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	var c := _k("chrome")
	var foot := Vector3(0, DECK, -0.16)
	_solid()
	m.cyl(foot, foot + Vector3(0, 0.10, 0), 0.34, 0.32, STEEL.darkened(0.45), 22)
	for i in 10:
		var a := TAU * i / 10.0
		c.cyl(foot + Vector3(cos(a) * 0.285, 0.10, sin(a) * 0.285), foot + Vector3(cos(a) * 0.285, 0.125, sin(a) * 0.285), 0.018, 0.018, CHROME, 6)
	p.frustum(foot + Vector3(0, 0.10, 0), Vector2(0.38, 0.42), Vector2(0.30, 0.34), 0.86, YELLOW_FLAG)
	for sx: float in [-1.0, 1.0]:
		p.box(foot + Vector3(sx * 0.17, 1.02, 0), Vector3(0.05, 0.26, 0.30), YELLOW_FLAG)
	var hinge := foot + Vector3(0, 1.05, 0)
	var tip := Vector3(0, 2.52, 2.42)
	c.cyl(hinge + Vector3(-0.22, 0, 0), hinge + Vector3(0.22, 0, 0), 0.050, 0.050, CHROME, 12)
	# Ausleger aus zwei ineinandergeschobenen Kästen
	var d := (tip - hinge).normalized()
	var u := d.cross(Vector3.RIGHT).normalized() * -1.0
	for q: Array in [[0.0, 0.58, 0.115, 0.125], [0.50, 1.0, 0.085, 0.095]]:
		var a := hinge.lerp(tip, q[0])
		var b := hinge.lerp(tip, q[1])
		var w: float = q[2]
		var h: float = q[3]
		p.hexa([a + Vector3(-w, 0, 0) - u * h, a + Vector3(w, 0, 0) - u * h, a + Vector3(w, 0, 0) + u * h, a + Vector3(-w, 0, 0) + u * h,
			b + Vector3(-w, 0, 0) - u * h * 0.85, b + Vector3(w, 0, 0) - u * h * 0.85, b + Vector3(w, 0, 0) + u * h * 0.85, b + Vector3(-w, 0, 0) + u * h * 0.85] as Array[Vector3], YELLOW_FLAG)
	for i in 6:
		var a := hinge.lerp(tip, 0.56 + i * 0.07)
		for sx: float in [-1.0, 1.0]:
			t.box(a + Vector3(sx * 0.087, 0, 0), Vector3(0.004, 0.10, 0.055), BLACK, Vector3(-atan2(d.y, d.z) + 0.6, 0, 0))
	# Hubzylinder
	var lo := foot + Vector3(0, 0.42, 0.20)
	var hi := hinge.lerp(tip, 0.42) - u * 0.11
	t.cyl(lo, lo.lerp(hi, 0.56), 0.062, 0.062, BLACK, 12)
	c.cyl(lo.lerp(hi, 0.56), hi, 0.036, 0.036, CHROME, 10)
	# Seiltrommel am Turm, Seil über die Rolle zum Haken
	for i in 9:
		m.cyl(foot + Vector3(-0.108 + i * 0.027, 0.62, -0.27), foot + Vector3(-0.082 + i * 0.027, 0.62, -0.27), 0.105 + 0.006 * (i % 2), 0.105 + 0.006 * (i % 2), STEEL.darkened(0.15), 14)
	for sx: float in [-1.0, 1.0]:
		m.cyl(foot + Vector3(sx * 0.115, 0.62, -0.27), foot + Vector3(sx * 0.140, 0.62, -0.27), 0.160, 0.160, paint_d, 18)
		m.cyl(tip + Vector3(sx * 0.030, 0.02, 0.05), tip + Vector3(sx * 0.044, 0.02, 0.05), 0.105, 0.105, STEEL.darkened(0.2), 18)
	m.cyl(tip + Vector3(-0.03, 0.02, 0.05), tip + Vector3(0.03, 0.02, 0.05), 0.085, 0.085, STEEL.darkened(0.4), 16)
	var over := tip + Vector3(0, 0.02, 0.13)
	t.cyl(foot + Vector3(0, 0.725, -0.27), hinge + u * 0.17, 0.009, 0.009, BLACK, 5)
	t.cyl(hinge + u * 0.17, tip + u * 0.12, 0.009, 0.009, BLACK, 5)
	t.cyl(over, over + Vector3(0, -0.52, 0), 0.009, 0.009, BLACK, 5)
	var hk := over + Vector3(0, -0.58, 0)
	m.bevel(hk, Vector3(0.10, 0.15, 0.09), 0.015, RED)
	for i in 8:
		var a := -0.4 + i * 0.56
		var b := a + 0.56
		if i < 7:
			m.cyl(hk + Vector3(0, -0.155 - sin(a) * -0.075, cos(a) * 0.075), hk + Vector3(0, -0.155 - sin(b) * -0.075, cos(b) * 0.075), 0.020, 0.020 - i * 0.001, STEEL, 7)
	# Warnschild am Ausleger
	_side_text("6 T", hinge.lerp(tip, 0.30) + Vector3(0.118, 0, 0), 0.022, BLACK, 1.0)
	_side_text("6 T", hinge.lerp(tip, 0.30) + Vector3(-0.118, 0, 0), 0.022, BLACK, -1.0)
	_solid_end(foot, 0.25)


func _back() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	var z := 2.62
	p.box(Vector3(0, DECK - 0.05, z), Vector3(1.92, 0.13, 0.05), paint)
	t.bevel(Vector3(0, 0.44, z + 0.07), Vector3(1.90, 0.20, 0.14), 0.028, TRIM)
	for sx: float in [-1.0, 1.0]:
		t.box(Vector3(sx * 0.42, 0.62, z - 0.02), Vector3(0.10, 0.30, 0.10), BLACK)
		_tail_lamp(Vector3(sx * 0.80, 0.665, z + 0.030))
		for i in 4:
			var x := sx * (0.42 + i * 0.105)
			p.quad_n(Vector3(x, 0.385, z + 0.1415), Vector3(x + sx * 0.05, 0.385, z + 0.1415), Vector3(x + sx * 0.08, 0.495, z + 0.1415), Vector3(x + sx * 0.03, 0.495, z + 0.1415), RED if i % 2 == 0 else STRIPE, Vector3.BACK)
		# Stützfüße, eingefahren
		m.box(Vector3(sx * 0.62, 0.50, 2.46), Vector3(0.12, 0.46, 0.12), YELLOW_FLAG)
		_k("chrome").cyl(Vector3(sx * 0.62, 0.27, 2.46), Vector3(sx * 0.62, 0.16, 2.46), 0.034, 0.034, CHROME, 10)
		m.cyl(Vector3(sx * 0.62, 0.16, 2.46), Vector3(sx * 0.62, 0.13, 2.46), 0.085, 0.100, STEEL.darkened(0.3), 14)
	_text(p, "KARIBUNI", Vector3(0, DECK - 0.05, z + 0.028), 0.016, STRIPE, false)
	m.box(Vector3(0, 0.10, z + 0.02), Vector3(0.10, 0.14, 0.36), STEEL.darkened(0.3))
	m.ring(Vector3(0, 0.12, z + 0.22), Vector3.UP, 0.055, 0.016, STEEL, 12)
	_plate(Vector3(0, 0.44, z + 0.147), false)


func _under() -> void:
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-0.42, 0.42]:
		t.box(Vector3(sx, 0.32, 0.05), Vector3(0.10, 0.20, 5.10), BLACK)
		t.box(Vector3(sx, 0.62, 1.00), Vector3(0.08, 0.42, 3.10), BLACK)
	for z: float in [-2.35, -0.90, 0.10, 0.92, 2.40]:
		t.box(Vector3(0, 0.30, z), Vector3(0.84, 0.14, 0.10), BLACK)
	m.box(Vector3(0, 0.20, -1.10), Vector3(0.44, 0.34, 1.10), STEEL.darkened(0.45))
	m.box(Vector3(0.04, 0.12, 0.05), Vector3(0.38, 0.26, 0.42), STEEL.darkened(0.4))
	m.hexa([Vector3(-0.40, 0.24, -2.60), Vector3(0.40, 0.24, -2.60), Vector3(0.40, 0.21, -2.60), Vector3(-0.40, 0.21, -2.60),
		Vector3(-0.40, 0.06, -2.05), Vector3(0.40, 0.06, -2.05), Vector3(0.40, 0.03, -2.05), Vector3(-0.40, 0.03, -2.05)] as Array[Vector3], STEEL.darkened(0.15))
	m.tube([Vector3(-0.28, 0.12, -1.20), Vector3(-0.50, 0.14, -0.86), Vector3(-0.80, 0.50, -0.80), Vector3(-0.80, 0.66, -0.80)] as Array[Vector3], 0.045, RUST, 9)


## Schwere Außenplanetenachse, Schraubenfedern statt Blattpakete
func _axle_heavy(z: float, front: bool) -> void:
	var t := _kit()
	var m := _kit()
	t.cyl(Vector3(-0.72, 0, 0), Vector3(0.72, 0, 0), 0.075, 0.075, BLACK.lightened(0.05), 12)
	t.blob(Vector3.ZERO, Vector3(0.23, 0.20, 0.22), BLACK.lightened(0.08), 12, 7, 0.0)
	m.cyl(Vector3(0, 0, 0.15 if front else -0.15), Vector3(0, 0.12, 1.15 if front else -1.15), 0.038, 0.038, STEEL.darkened(0.35), 9)
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.70, 0, 0), Vector3(sx * 0.75, 0, 0), 0.20, 0.20, RUST, 16)
		for i in 9:
			t.ring(Vector3(sx * 0.42, 0.10 + i * 0.032, 0.0), Vector3(0.05, 1, 0), 0.075, 0.012, ORANGE.darkened(0.1), 12, 5)
		m.cyl(Vector3(sx * 0.58, 0.0, 0.17), Vector3(sx * 0.56, 0.24, 0.20), 0.038, 0.038, YELLOW_FLAG, 10)
		m.cyl(Vector3(sx * 0.56, 0.24, 0.20), Vector3(sx * 0.54, 0.44, 0.22), 0.020, 0.020, CHROME, 7)
	if front:
		m.cyl(Vector3(-0.70, -0.07, -0.20), Vector3(0.70, -0.07, -0.20), 0.022, 0.022, STEEL, 7)
	var n := Node3D.new()
	n.add_child(_mesh(t, mat("trim")))
	n.add_child(_mesh(m, mat("metal")))
	n.position.z = z
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	axles.append(n)


func _inside() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var mat_ := Color(0.16, 0.15, 0.15)
	c.box(Vector3(0, 0.825, -1.77), Vector3(1.76, 0.030, 1.62), mat_)
	c.box(Vector3(0, 1.20, CAB1 - 0.03), Vector3(1.76, 0.72, 0.012), TAN.darkened(0.3))
	t.box(Vector3(0, 1.06, CAB0 + 0.075), Vector3(1.76, 0.66, 0.05), TRIM)
	for sx: float in [-1.0, 1.0]:
		c.box(Vector3(sx * 0.872, 1.09, -1.77), Vector3(0.016, 0.50, 1.40), TAN.darkened(0.2))
		c.box(Vector3(sx * 0.860, 1.30, -1.77), Vector3(0.012, 0.050, 1.38), WOOD)
		c.bevel(Vector3(sx * 0.835, 1.18, -1.68), Vector3(0.062, 0.055, 0.40), 0.012, LEATHER)
		_k("chrome").box(Vector3(sx * 0.846, 1.25, -2.02), Vector3(0.012, 0.016, 0.11), CHROME)
		# Armaturenbrett reicht bis an die Türen
		t.hexa([Vector3(sx * 0.78, 1.14, -2.61), Vector3(sx * 0.87, 1.14, -2.61), Vector3(sx * 0.87, 1.14, -2.38), Vector3(sx * 0.78, 1.14, -2.38),
			Vector3(sx * 0.78, 1.395, -2.61), Vector3(sx * 0.87, 1.395, -2.61), Vector3(sx * 0.87, 1.355, -2.42), Vector3(sx * 0.78, 1.355, -2.42)] as Array[Vector3], TRIM.lightened(0.03))
		c.box(Vector3(sx * 0.825, 1.285, -2.395), Vector3(0.09, 0.066, 0.014), WOOD)
	_shift(Vector3(0, 0.44, -1.82))
	_dashboard()
	for sx: float in [-0.40, 0.40]:
		_seat(sx)
		_k("trim").cyl(Vector3(sx, 0.38, 0.06), Vector3(sx, 0.34, 0.06), 0.16, 0.18, BLACK, 14)
	_shift(Vector3.ZERO)
	# Motortunnel mit Schalthebeln für Getriebe, Sperren und Kran
	t = _k("trim")
	c = _k("cloth")
	t.bevel(Vector3(0, 0.98, -1.75), Vector3(0.30, 0.30, 1.30), 0.03, TRIM.lightened(0.02))
	for q: Array in [[-0.06, -2.02, 0.26, RED], [0.02, -1.98, 0.20, YELLOW_FLAG], [0.09, -1.94, 0.20, CREAM], [-0.02, -1.80, 0.14, BLUE]]:
		var o := Vector3(q[0], 1.13, q[1])
		var e := o + Vector3(-0.01, q[2], 0.05)
		c.cyl(o, o.lerp(e, 0.25), 0.030, 0.010, BLACK, 8)
		_k("chrome").cyl(o, e, 0.008, 0.007, CHROME, 6)
		c.blob(e, Vector3.ONE * 0.026, q[3], 10, 6, 0.0)
	_steering_wheel(Vector3(-0.4, 1.335, -2.230), -0.72)
	steering.scale = Vector3.ONE * 1.18
	var l := _kit()
	l.box(Vector3(0, 2.030, -1.68), Vector3(1.68, 0.012, 1.40), CREAM.darkened(0.12))
	for z: float in [-1.90, -1.40]:
		l.box(Vector3(0, 2.022, z), Vector3(1.66, 0.006, 0.014), CREAM.darkened(0.25))
	_headliner(l)
	# Ablage mit Netz über der Scheibe
	t.box(Vector3(0, 1.945, -2.27), Vector3(1.60, 0.016, 0.16), TRIM)
	for x: float in [-0.52, -0.30, 0.34]:
		c.bevel(Vector3(x, 1.982, -2.27), Vector3(0.18, 0.055, 0.13), 0.008, [RED, CREAM, BLUE][int(absf(x) * 10.0) % 3])


func _things() -> void:
	_shift(Vector3(0, 0.44, -1.82))
	_two_way()
	_map_and_glasses()
	_dice(Vector3(0, 1.460, -0.42), ORANGE)
	_shift(Vector3.ZERO)
	var c := _k("cloth")
	var t := _k("trim")
	var h := _k("chrome")
	# Schutzhelm auf dem Beifahrersitz, Thermoskanne, Warnweste an der Rückwand
	c.blob(Vector3(0.42, 1.235, -1.74), Vector3(0.125, 0.110, 0.150), YELLOW_FLAG, 14, 8, 0.0)
	c.cyl(Vector3(0.42, 1.205, -1.76), Vector3(0.42, 1.217, -1.76), 0.155, 0.150, YELLOW_FLAG.darkened(0.06), 18)
	h.cyl(Vector3(0.06, 1.13, -1.45), Vector3(0.06, 1.36, -1.45), 0.042, 0.042, STEEL, 14)
	c.cyl(Vector3(0.06, 1.36, -1.45), Vector3(0.06, 1.42, -1.45), 0.036, 0.030, RED, 12)
	for sx: float in [-0.055, 0.055]:
		c.box(Vector3(0.62 + sx, 1.62, CAB1 - 0.045), Vector3(0.10, 0.44, 0.022), ORANGE)
	for y: float in [1.50, 1.62]:
		c.box(Vector3(0.62, y, CAB1 - 0.060), Vector3(0.215, 0.035, 0.006), Color(0.90, 0.92, 0.80))
	# Kleiner Elefant auf dem Armaturenbrett
	var o := Vector3(0.10, 1.400, -2.52)
	var g := Color(0.55, 0.54, 0.54)
	c.blob(o + Vector3(0, 0.040, 0), Vector3(0.042, 0.032, 0.028), g, 10, 6, 0.0)
	c.blob(o + Vector3(-0.042, 0.052, 0), Vector3(0.024, 0.024, 0.021), g, 9, 5, 0.0)
	for sz: float in [-1.0, 1.0]:
		c.blob(o + Vector3(-0.032, 0.054, sz * 0.022), Vector3(0.012, 0.022, 0.005), g.darkened(0.15), 8, 5, 0.0)
		for x: float in [-0.022, 0.022]:
			c.cyl(o + Vector3(x, 0.0, sz * 0.014), o + Vector3(x, 0.030, sz * 0.014), 0.009, 0.010, g, 7)
		c.cyl(o + Vector3(-0.060, 0.042, sz * 0.010), o + Vector3(-0.078, 0.036, sz * 0.012), 0.003, 0.0015, CREAM, 5)
	c.tube([o + Vector3(-0.062, 0.048, 0), o + Vector3(-0.076, 0.026, 0), o + Vector3(-0.086, 0.030, 0)] as Array[Vector3], 0.0055, g, 6)
	t.cyl(o - Vector3(0, 0.010, 0), o, 0.055, 0.052, BLACK, 16)


## Rundumleuchten laufen mit dem Licht oder an der Winde
func animate(lf: float, rf: float, lr: float, rr: float, accel: Vector3, t: float) -> void:
	super.animate(lf, rf, lr, rr, accel, t)
	for i in axles.size():
		var l := lf if i == 0 else lr
		var r := rf if i == 0 else rr
		axles[i].rotation.z = atan2(r - l, 1.80)
	var tr := get_parent() as Truck
	var on := tr != null and tr.winch != null and tr.winch.attached
	for i in _beacon.size():
		_beacon[i].visible = on
		if on:
			_beacon[i].rotation.y = Time.get_ticks_msec() * 0.009 + i * PI
	_beacon_mat.emission_energy_multiplier = 6.0 if on else 0.0
	(_glow.amber as StandardMaterial3D).emission_energy_multiplier = (0.6 + 0.9 * absf(sin(Time.get_ticks_msec() * 0.009))) if on else 0.0


func _doors() -> Array[Dictionary]:
	return [_side_door(1.0, PackedVector2Array([Vector2(-2.44, 0.8), Vector2(-1.12, 0.8), Vector2(-1.12, 1.36), Vector2(-2.44, 1.36)]), PackedVector2Array([Vector2(-2.44, 1.36), Vector2(-1.155, 1.36), Vector2(-1.15, 1.985), Vector2(-2.325, 1.985)]), 0.865, 1.45)]
