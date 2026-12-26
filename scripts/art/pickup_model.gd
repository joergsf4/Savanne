class_name PickupModel
extends VehicleModel
## Der Pickup: Einzelkabine mit kantigem Bug, lange Holzpritsche mit Bordwänden, Bügel mit Suchscheinwerfern.

const AX := 1.55
const ARCH := 0.555
const DECK := 0.60            ## Oberkante der Pritsche
const Z0 := 0.56              ## Pritsche von ...
const Z1 := 2.52              ## ... bis
const SIDE := 0.90            ## halbe Breite der Pritsche


func _build() -> void:
	paint = Color(0.20, 0.42, 0.56)
	paint_d = Color(0.13, 0.29, 0.40)
	seat_col = Color(0.36, 0.38, 0.42)
	_body()
	_nose()
	_cabin()
	_bed()
	_hoop()
	_under()
	_inside()
	_things()
	_axle(-AX, true)
	_axle(AX, false)
	_antenna_node(Vector3(0.77, 0.85, -1.16), Color(0.95, 0.74, 0.22))


func _body() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-1.0, 1.0]:
		var pr := _outline([Vector2(-2.20, 0.82), Vector2(-2.20, 0.30), Vector2(-2.15, 0.15)], [-AX], ARCH, 0.15,
			[Vector2(0.40, 0.15), Vector2(0.44, 0.22), Vector2(0.44, y_belt), Vector2(-0.975, y_belt), Vector2(-1.055, 0.86), Vector2(-2.12, 0.86)])
		_flank(sx, pr, [-AX], ARCH, 0.15, paint, Vector2(-0.965, 0.43))
		var x := sx * (x_out + 0.001)
		_door_gap(x, -0.95, 0.20, 0.20, 0.92)
		_handle(sx * 0.880, 0.800, 0.08)
		for y: float in [0.36, 0.80]:
			t.box(Vector3(sx * 0.870, y, -0.93), Vector3(0.022, 0.055, 0.075), TRIM)
		# Zweifarbig: heller Streifen mit Chromleisten, Kreis mit Pfeil auf der Tür
		p.box(Vector3(x, 0.600, -0.45), Vector3(0.006, 0.150, 1.76), CREAM)
		for y: float in [0.522, 0.678]:
			_k("chrome").box(Vector3(sx * 0.866, y, -0.45), Vector3(0.010, 0.014, 1.76), CHROME)
		_side_text("FUNDI", Vector3(sx * 0.866, 0.600, -0.36), 0.020, paint_d, sx)
		p.box(Vector3(x, 0.875, -0.30), Vector3(0.018, 0.024, 1.46), paint.lightened(0.06))
		# Trittbrett aus Riffelblech
		m.box(Vector3(sx * 0.885, 0.105, -0.38), Vector3(0.20, 0.020, 1.10), STEEL.darkened(0.25))
		for i in 11:
			m.box(Vector3(sx * 0.885, 0.118, -0.88 + i * 0.10), Vector3(0.14, 0.006, 0.018), STEEL, Vector3(0, 0.6 if i % 2 == 0 else -0.6, 0))
		for z: float in [-0.80, 0.05]:
			t.box(Vector3(sx * 0.80, 0.115, z), Vector3(0.18, 0.05, 0.05), BLACK)
	m.cyl(Vector3(-0.860, 0.74, 0.32), Vector3(-0.876, 0.74, 0.32), 0.060, 0.056, STEEL, 14)
	# Motorraum, Wannenboden, Rückwand
	t.box(Vector3(0, 0.46, -1.55), Vector3(0.90, 0.62, 1.16), BLACK)
	t.box(Vector3(0, 0.24, -0.28), Vector3(1.62, 0.10, 1.42), BLACK)
	p.box(Vector3(0, 0.55, 0.425), Vector3(1.66, 0.74, 0.035), paint)
	for y: float in [0.42, 0.62]:
		p.box(Vector3(0, y, 0.446), Vector3(1.30, 0.030, 0.012), paint_d)


## Kantiger Bug: flache Haube mit zwei Sicken, breiter Chromgrill, eckige Doppellampen
func _nose() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	var m := _k("metal")
	_begin()
	p.hexa([Vector3(-0.80, 0.84, -2.18), Vector3(0.80, 0.84, -2.18), Vector3(0.80, 0.86, -1.015), Vector3(-0.80, 0.86, -1.015),
		Vector3(-0.74, 0.895, -2.13), Vector3(0.74, 0.895, -2.13), Vector3(0.74, 0.945, -1.015), Vector3(-0.74, 0.945, -1.015)] as Array[Vector3], paint)
	for sx: float in [-1.0, 1.0]:
		p.hexa([Vector3(sx * 0.30, 0.895, -2.08), Vector3(sx * 0.52, 0.895, -2.08), Vector3(sx * 0.56, 0.940, -1.06), Vector3(sx * 0.30, 0.940, -1.06),
			Vector3(sx * 0.34, 0.920, -2.02), Vector3(sx * 0.48, 0.920, -2.02), Vector3(sx * 0.52, 0.966, -1.10), Vector3(sx * 0.34, 0.966, -1.10)] as Array[Vector3], paint.lightened(0.03))
		t.box(Vector3(sx * 0.755, 0.905, -1.55), Vector3(0.010, 0.014, 1.12), BLACK, Vector3(-0.045, 0, 0))
		t.box(Vector3(sx * 0.46, 0.958, -1.035), Vector3(0.10, 0.018, 0.08), TRIM)
	t.box(Vector3(0, 0.945, -1.010), Vector3(1.44, 0.03, 0.10), BLACK)
	for i in 4:
		t.box(Vector3(0, 0.925 + i * 0.0045, -1.36 + i * 0.06), Vector3(0.26, 0.012, 0.024), BLACK, Vector3(-0.05, 0, 0))
	_end("hood", Vector3(0, 0.90, -1.60), Vector3(1.60, 0.14, 1.16), Vector3(0.70, 0.87, -1.02), Vector3(0.10, 0.03, 0.045))
	# Bug
	p.box(Vector3(0, 0.80, -2.155), Vector3(1.60, 0.11, 0.09), paint)
	p.box(Vector3(0, 0.335, -2.155), Vector3(1.60, 0.09, 0.09), paint)
	for sx: float in [-1.0, 1.0]:
		p.box(Vector3(sx * 0.765, 0.56, -2.150), Vector3(0.09, 0.40, 0.10), paint)
	t.box(Vector3(0, 0.565, -2.13), Vector3(1.46, 0.38, 0.05), BLACK)
	c.box(Vector3(0, 0.745, -2.200), Vector3(1.46, 0.022, 0.030), CHROME)
	c.box(Vector3(0, 0.385, -2.200), Vector3(1.46, 0.022, 0.030), CHROME)
	for i in 6:
		c.box(Vector3(0, 0.430 + i * 0.054, -2.185), Vector3(0.74, 0.013, 0.030), CHROME.darkened(0.15), Vector3(0.35, 0, 0))
	for i in 9:
		t.box(Vector3(-0.36 + i * 0.09, 0.565, -2.178), Vector3(0.010, 0.34, 0.03), TRIM)
	_text(c, "NGUVU", Vector3(0, 0.805, -2.204), 0.0155, CHROME, true)
	for sx: float in [-1.0, 1.0]:
		_box_lamp(Vector3(sx * 0.480, 0.565, -2.195), Vector2(0.165, 0.19))
		_box_lamp(Vector3(sx * 0.665, 0.565, -2.195), Vector2(0.145, 0.19))
		_lens("amber").bevel(Vector3(sx * 0.805, 0.565, -2.185), Vector3(0.060, 0.19, 0.05), 0.010, AMBER)
		_lens("amber").bevel(Vector3(sx * 0.866, 0.785, -1.15), Vector3(0.014, 0.034, 0.07), 0.004, AMBER)
	# Verchromte Stoßstange, davor Winde und Rohrbügel
	_begin()
	c.bevel(Vector3(0, 0.205, -2.250), Vector3(1.78, 0.15, 0.10), 0.030, CHROME)
	for sx: float in [-1.0, 1.0]:
		c.hexa([Vector3(sx * 0.87, 0.14, -2.29), Vector3(sx * 0.93, 0.14, -2.17), Vector3(sx * 0.93, 0.14, -2.02), Vector3(sx * 0.87, 0.14, -2.02),
			Vector3(sx * 0.87, 0.27, -2.29), Vector3(sx * 0.93, 0.27, -2.17), Vector3(sx * 0.93, 0.27, -2.02), Vector3(sx * 0.87, 0.27, -2.02)] as Array[Vector3], CHROME)
		t.bevel(Vector3(sx * 0.44, 0.215, -2.312), Vector3(0.07, 0.17, 0.04), 0.010, BLACK)
		t.tube([Vector3(sx * 0.36, 0.26, -2.28), Vector3(sx * 0.36, 0.52, -2.33), Vector3(sx * 0.29, 0.61, -2.34), Vector3(0, 0.61, -2.34)] as Array[Vector3], 0.022, STEEL.darkened(0.55), 8)
		m.box(Vector3(sx * 0.60, 0.145, -2.30), Vector3(0.026, 0.08, 0.09), STEEL.darkened(0.3))
		m.ring(Vector3(sx * 0.60, 0.105, -2.345), Vector3.RIGHT, 0.040, 0.011, ORANGE, 12)
	_plate(Vector3(0, 0.165, -2.308), true)
	_end("bumper", Vector3(0, 0.28, -2.24), Vector3(1.86, 0.40, 0.30), Vector3(-0.84, 0.21, -2.10), Vector3(0, 0.05, -0.12))
	_solid()
	t.box(Vector3(0, 0.285, -2.33), Vector3(0.60, 0.022, 0.26), TRIM)
	for i in 9:
		m.cyl(Vector3(-0.128 + i * 0.032, 0.365, -2.35), Vector3(-0.098 + i * 0.032, 0.365, -2.35), 0.054 + 0.006 * (i % 2), 0.054 + 0.006 * (i % 2), STEEL.darkened(0.15), 12)
	for sx: float in [-1.0, 1.0]:
		t.cyl(Vector3(sx * 0.150, 0.365, -2.35), Vector3(sx * 0.172, 0.365, -2.35), 0.080, 0.080, BLACK, 14)
		t.cyl(Vector3(sx * 0.172, 0.365, -2.35), Vector3(sx * 0.285, 0.365, -2.35), 0.062, 0.056, TRIM.lightened(0.06), 12)
	for y: float in [0.33, 0.40]:
		m.box(Vector3(0, y, -2.470), Vector3(0.32, 0.018, 0.028), STEEL)
	m.ring(Vector3(0.02, 0.325, -2.505), Vector3.RIGHT, 0.030, 0.010, ORANGE, 10)
	_solid_end(Vector3(0, 0.30, -2.25), 0.20)


func _cabin() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	for sx: float in [-1.0, 1.0]:
		p.hexa(_pillar(sx, -0.975, -0.690, 0.070, 0.055), paint)
		p.hexa(_pillar(sx, 0.330, 0.300, 0.230, 0.200), paint)
		p.hexa([Vector3(sx * 0.70, 1.425, -0.72), Vector3(sx * 0.775, 1.425, -0.72), Vector3(sx * 0.775, 1.425, 0.41), Vector3(sx * 0.70, 1.425, 0.41),
			Vector3(sx * 0.70, 1.475, -0.70), Vector3(sx * 0.765, 1.475, -0.70), Vector3(sx * 0.765, 1.475, 0.40), Vector3(sx * 0.70, 1.475, 0.40)] as Array[Vector3], paint)
		t.box(Vector3(sx * 0.835, 0.938, -0.38), Vector3(0.05, 0.020, 1.16), BLACK)
		c.box(Vector3(sx * 0.795, 1.482, -0.16), Vector3(0.022, 0.016, 1.10), CHROME)
		# Dreiecksfenster vorn, Entlüftung in der breiten Säule
		t.cyl(Vector3(sx * 0.828, 0.95, -0.64), Vector3(sx * 0.772, 1.41, -0.58), 0.010, 0.010, BLACK, 5)
		for i in 4:
			t.box(Vector3(sx * (0.842 - i * 0.006), 1.02 + i * 0.035, 0.335), Vector3(0.012, 0.012, 0.13), BLACK)
		_mirror(Vector3(sx * 0.83, 0.96, -0.82), Vector3(sx * 1.045, 1.10, -0.86), Vector2(0.17, 0.25))
		_pane(Vector3(sx * 0.830, 0.93, -0.94), Vector3(sx * 0.830, 0.93, 0.23), Vector3(sx * 0.752, 1.44, 0.21), Vector3(sx * 0.752, 1.44, -0.67))
	p.box(Vector3(0, 0.955, -0.975), Vector3(1.58, 0.045, 0.06), paint)
	p.box(Vector3(0, 1.450, -0.695), Vector3(1.44, 0.050, 0.06), paint)
	p.box(Vector3(0, 1.435, 0.395), Vector3(1.50, 0.080, 0.05), paint)
	p.box(Vector3(0, 0.955, 0.425), Vector3(1.62, 0.080, 0.035), paint)
	# Dach mit Quersicken und Hutze
	p.frustum(Vector3(0, 1.470, -0.155), Vector2(1.62, 1.22), Vector2(1.60, 1.20), 0.022, CREAM)
	p.frustum(Vector3(0, 1.492, -0.155), Vector2(1.60, 1.20), Vector2(1.42, 1.02), 0.040, CREAM)
	for i in 4:
		p.frustum(Vector3(0, 1.530, -0.50 + i * 0.23), Vector2(1.16, 0.10), Vector2(1.10, 0.06), 0.012, CREAM.lightened(0.03))
	t.hexa([Vector3(-0.70, 1.468, -0.86), Vector3(0.70, 1.468, -0.86), Vector3(0.74, 1.468, -0.70), Vector3(-0.74, 1.468, -0.70),
		Vector3(-0.70, 1.482, -0.86), Vector3(0.70, 1.482, -0.86), Vector3(0.74, 1.496, -0.70), Vector3(-0.74, 1.496, -0.70)] as Array[Vector3], paint_d)
	for x: float in [-0.45, -0.15, 0.15, 0.45]:
		_lens("amber").bevel(Vector3(x, 1.508, -0.80), Vector3(0.075, 0.034, 0.05), 0.010, AMBER)
	_wipers(0.985, -0.988, 0.52, [-0.52, 0.06])
	_pane(Vector3(-0.79, 0.965, -0.975), Vector3(0.79, 0.965, -0.975), Vector3(0.72, 1.44, -0.705), Vector3(-0.72, 1.44, -0.705), Color(0.24, 0.36, 0.36, 0.22))
	_pane(Vector3(-0.72, 0.985, 0.425), Vector3(0.72, 0.985, 0.425), Vector3(0.68, 1.41, 0.400), Vector3(-0.68, 1.41, 0.400))
	# Schnorchel links
	t.box(Vector3(-0.880, 0.74, -1.12), Vector3(0.05, 0.12, 0.18), BLACK)
	t.tube([Vector3(-0.893, 0.76, -1.08), Vector3(-0.893, 0.96, -1.04), Vector3(-0.835, 1.44, -0.78), Vector3(-0.830, 1.58, -0.75)] as Array[Vector3], 0.036, BLACK, 10)
	t.bevel(Vector3(-0.830, 1.63, -0.77), Vector3(0.10, 0.12, 0.13), 0.02, BLACK)


## Pritsche: Rahmen, Bohlen, Bordwände aus Holz mit Beschlägen, Heckklappe, Radabdeckungen
func _bed() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	var c := _k("cloth")
	var plank := WOOD.lightened(0.16)
	var mid := (Z0 + Z1) * 0.5
	var l := Z1 - Z0
	for i in 5:
		t.box(Vector3(0, DECK - 0.075, Z0 + 0.12 + i * (l - 0.24) / 4.0), Vector3(1.74, 0.06, 0.07), BLACK)
	for i in 9:
		c.box(Vector3(-0.776 + i * 0.194, DECK - 0.02, mid), Vector3(0.186, 0.040, l - 0.04), plank.darkened(0.05 * ((i * 5) % 3)))
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(sx * SIDE, DECK - 0.045, mid), Vector3(0.045, 0.10, l), STEEL.darkened(0.45))
		for i in 3:
			c.box(Vector3(sx * SIDE, DECK + 0.085 + i * 0.125, mid), Vector3(0.028, 0.112, l - 0.06), plank.darkened(0.07 * ((i + (1 if sx > 0.0 else 0)) % 2)))
		m.box(Vector3(sx * SIDE, DECK + 0.415, mid), Vector3(0.044, 0.018, l - 0.04), STEEL.darkened(0.3))
		for z: float in [Z0 + 0.03, mid, Z1 - 0.03]:
			m.box(Vector3(sx * (SIDE + 0.004), DECK + 0.19, z), Vector3(0.052, 0.46, 0.05), STEEL.darkened(0.4))
		# Scharniere, Haken und Zurrösen außen
		for z: float in [Z0 + 0.42, mid - 0.30, mid + 0.30, Z1 - 0.42]:
			m.box(Vector3(sx * (SIDE + 0.018), DECK + 0.06, z), Vector3(0.014, 0.20, 0.035), STEEL.darkened(0.25))
			m.ring(Vector3(sx * (SIDE + 0.035), DECK - 0.075, z), Vector3.BACK, 0.028, 0.006, STEEL, 9, 4)
		p.box(Vector3(sx * (SIDE + 0.017), DECK + 0.335, mid), Vector3(0.006, 0.050, l - 0.10), CREAM)
		# Kotflügel über den Hinterrädern
		var arc := _arc(AX, 0.525, 0.12, 10)
		for i in arc.size() - 1:
			var a := arc[i]
			var b := arc[i + 1]
			var up := Vector3(0, (a.y + b.y) * 0.5, (a.x + b.x) * 0.5 - AX)
			if maxf(a.y, b.y) > DECK - 0.11:
				continue
			t.quad_n(Vector3(sx * 0.58, a.y, a.x), Vector3(sx * 0.58, b.y, b.x), Vector3(sx * 0.93, b.y, b.x), Vector3(sx * 0.93, a.y, a.x), BLACK.lightened(0.04), up)
			t.quad_n(Vector3(sx * 0.58, a.y, a.x), Vector3(sx * 0.58, b.y, b.x), Vector3(sx * 0.93, b.y, b.x), Vector3(sx * 0.93, a.y, a.x), BLACK, -up)
		t.box(Vector3(sx * 0.775, -0.02, AX + 0.54), Vector3(0.26, 0.34, 0.012), BLACK, Vector3(-0.08, 0, 0))
		t.box(Vector3(sx * 0.775, 0.32, AX + 0.53), Vector3(0.30, 0.36, 0.016), BLACK)
	# Stirnwand mit Gitter
	for i in 3:
		c.box(Vector3(0, DECK + 0.085 + i * 0.125, Z0 + 0.02), Vector3(1.76, 0.112, 0.028), plank.darkened(0.06 * (i % 2)))
	# Heckklappe mit Schriftzug, Ketten
	for i in 3:
		c.box(Vector3(0, DECK + 0.085 + i * 0.125, Z1), Vector3(1.76, 0.112, 0.028), plank.darkened(0.06 * ((i + 1) % 2)))
	for x: float in [-0.62, 0.0, 0.62]:
		m.box(Vector3(x, DECK + 0.19, Z1 + 0.019), Vector3(0.04, 0.42, 0.012), STEEL.darkened(0.35))
	_text(p, "KARIBU", Vector3(0, DECK + 0.215, Z1 + 0.030), 0.034, CREAM, false)
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.875, DECK + 0.36, Z1 + 0.030), Vector3(sx * 0.80, DECK + 0.36, Z1 + 0.030), 0.012, 0.012, CHROME, 7)
		for i in 9:
			var f := i / 8.0
			m.ring(Vector3(sx * lerpf(0.88, 0.70, f), DECK + 0.33 - 0.20 * f - sin(f * PI) * 0.06, Z1 + 0.034), Vector3(0, 0.4 if i % 2 == 0 else 1.0, 1.0), 0.013, 0.0035, STEEL, 7, 3)
		_tail_lamp(Vector3(sx * 0.80, 0.30, Z1 + 0.030))
		_lens("tail").box(Vector3(sx * 0.55, 0.185, Z1 + 0.150), Vector3(0.10, 0.035, 0.006), Color(0.75, 0.06, 0.04))
	t.bevel(Vector3(0, 0.185, Z1 + 0.09), Vector3(1.40, 0.14, 0.11), 0.020, TRIM)
	m.box(Vector3(0, 0.258, Z1 + 0.09), Vector3(0.90, 0.006, 0.08), STEEL.darkened(0.25))
	m.box(Vector3(0, 0.10, Z1 + 0.10), Vector3(0.08, 0.08, 0.20), STEEL.darkened(0.3))
	m.cyl(Vector3(0, 0.13, Z1 + 0.18), Vector3(0, 0.185, Z1 + 0.18), 0.018, 0.018, CHROME, 8)
	_k("chrome").blob(Vector3(0, 0.205, Z1 + 0.18), Vector3.ONE * 0.030, CHROME, 12, 7, 0.0)
	_plate(Vector3(0, 0.36, Z1 + 0.036), false)
	t.box(Vector3(0, 0.40, Z1 + 0.015), Vector3(1.44, 0.26, 0.02), BLACK)


## Bügel hinter der Kabine: Gitter schützt das Fenster, oben zwei Suchscheinwerfer
func _hoop() -> void:
	var t := _k("trim")
	var c := _k("chrome")
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.80, DECK, 0.63), Vector3(sx * 0.80, 1.44, 0.60), Vector3(sx * 0.70, 1.58, 0.60), Vector3(0, 1.58, 0.60)] as Array[Vector3], 0.030, BLACK, 10)
		t.tube([Vector3(sx * 0.80, 1.36, 0.60), Vector3(sx * 0.82, DECK + 0.43, 1.12)] as Array[Vector3], 0.024, BLACK, 8)
		t.cyl(Vector3(sx * 0.42, 1.60, 0.56), Vector3(sx * 0.42, 1.68, 0.56), 0.014, 0.014, BLACK, 6)
		t.cyl(Vector3(sx * 0.42, 1.74, 0.60), Vector3(sx * 0.42, 1.74, 0.52), 0.060, 0.092, BLACK, 16)
		c.ring(Vector3(sx * 0.42, 1.74, 0.517), Vector3.BACK, 0.090, 0.008, CHROME, 18)
		_lens("far").cyl(Vector3(sx * 0.42, 1.74, 0.522), Vector3(sx * 0.42, 1.74, 0.505), 0.086, 0.064, Color(1.0, 0.92, 0.66), 16)
	for i in 9:
		t.cyl(Vector3(-0.60 + i * 0.15, DECK + 0.40, 0.61), Vector3(-0.60 + i * 0.15, 1.57, 0.60), 0.008, 0.008, BLACK, 5)
	t.cyl(Vector3(-0.80, 1.24, 0.60), Vector3(0.80, 1.24, 0.60), 0.014, 0.014, BLACK, 6)
	# Seilrolle und Spaten am Bügel
	for i in 4:
		_k("cloth").ring(Vector3(-0.52, 1.12, 0.645 + i * 0.022), Vector3.BACK, 0.120 - 0.006 * (i % 2), 0.013, Color(0.80, 0.70, 0.48), 18, 5)
	_k("cloth").cyl(Vector3(0.55, DECK + 0.10, 0.66), Vector3(0.50, 1.40, 0.655), 0.015, 0.015, WOOD, 7)
	_k("metal").box(Vector3(0.552, DECK + 0.17, 0.672), Vector3(0.15, 0.22, 0.012), STEEL.darkened(0.3), Vector3(0, 0, 0.04))


func _under() -> void:
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-0.40, 0.40]:
		t.box(Vector3(sx, 0.15, 0.14), Vector3(0.09, 0.14, 4.70), BLACK)
		t.box(Vector3(sx, 0.36, (Z0 + Z1) * 0.5), Vector3(0.08, 0.28, 1.90), BLACK)
	for z: float in [-2.0, -0.90, 0.10, 0.95, 2.30]:
		t.box(Vector3(0, 0.12, z), Vector3(0.80, 0.09, 0.08), BLACK)
	m.box(Vector3(0, 0.09, -0.55), Vector3(0.34, 0.24, 0.80), STEEL.darkened(0.45))
	m.box(Vector3(0.02, 0.02, 0.05), Vector3(0.30, 0.20, 0.30), STEEL.darkened(0.4))
	m.hexa([Vector3(-0.34, 0.08, -2.18), Vector3(0.34, 0.08, -2.18), Vector3(0.34, 0.06, -2.18), Vector3(-0.34, 0.06, -2.18),
		Vector3(-0.34, -0.04, -1.78), Vector3(0.34, -0.04, -1.78), Vector3(0.34, -0.06, -1.78), Vector3(-0.34, -0.06, -1.78)] as Array[Vector3], STEEL.darkened(0.15))
	m.tube([Vector3(0.20, 0.02, -0.95), Vector3(0.28, -0.01, -0.1), Vector3(0.54, 0.04, 0.70), Vector3(0.54, 0.22, 1.55), Vector3(0.62, 0.04, 2.25)] as Array[Vector3], 0.030, RUST, 8)
	m.cyl(Vector3(0.40, 0.0, 0.18), Vector3(0.52, 0.03, 0.60), 0.085, 0.085, RUST.lightened(0.1), 10)
	_k("chrome").cyl(Vector3(0.62, 0.04, 2.22), Vector3(0.62, 0.02, 2.52), 0.036, 0.038, CHROME, 12, BLACK)
	# Werkzeugkasten links, Tank rechts, Kanister, Unterlegkeile
	_k("paint").bevel(Vector3(-0.70, 0.33, 0.76), Vector3(0.36, 0.32, 0.36), 0.015, paint_d)
	m.box(Vector3(-0.886, 0.42, 0.76), Vector3(0.010, 0.05, 0.08), CHROME)
	m.bevel(Vector3(0.70, 0.33, 0.77), Vector3(0.36, 0.32, 0.38), 0.05, STEEL.darkened(0.1))
	for z: float in [0.66, 0.88]:
		t.box(Vector3(0.70, 0.33, z), Vector3(0.375, 0.335, 0.025), BLACK)
	for sx: float in [-1.0, 1.0]:
		_k("paint").bevel(Vector3(sx * 0.74, 0.36, 2.34), Vector3(0.26, 0.26, 0.18), 0.025, Color(0.70, 0.18, 0.12) if sx > 0.0 else Color(0.30, 0.36, 0.22))


func _inside() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var carpet := Color(0.17, 0.18, 0.21)
	t.box(Vector3(0, 0.58, -0.970), Vector3(1.60, 0.72, 0.03), TRIM)
	c.box(Vector3(0, 0.305, -0.28), Vector3(1.58, 0.030, 1.40), carpet)
	c.box(Vector3(0, 0.40, -0.915), Vector3(1.56, 0.26, 0.02), carpet, Vector3(-0.45, 0, 0))
	c.box(Vector3(0, 0.62, 0.400), Vector3(1.58, 0.64, 0.012), TAN.darkened(0.25))
	_shift(Vector3(0, 0, -0.175))
	for sx: float in [-1.0, 1.0]:
		_door_trim(sx, -0.215, 1.12, 0.28)
		c.xf = _xf
		c.box(Vector3(sx * 0.792, 0.60, 0.465), Vector3(0.016, 0.64, 0.24), TAN.darkened(0.25))
	_dashboard()
	_console()
	for sx: float in [-0.40, 0.40]:
		_seat(sx)
	_inner_mirror()
	_shift(Vector3.ZERO)
	_steering_wheel(Vector3(-0.4, 0.895, -0.605))
	var l := _kit()
	l.box(Vector3(0, 1.462, -0.15), Vector3(1.50, 0.012, 1.08), CREAM.darkened(0.08))
	for z: float in [-0.35, 0.05]:
		l.box(Vector3(0, 1.455, z), Vector3(1.48, 0.006, 0.014), CREAM.darkened(0.18))
	for sx: float in [-1.0, 1.0]:
		l.bevel(Vector3(sx * 0.42, 1.446, -0.615), Vector3(0.36, 0.013, 0.10), 0.004, TAN)
	l.box(Vector3(0, 1.4245, -0.695), Vector3(1.44, 0.004, 0.058), CREAM.darkened(0.10))
	_headliner(l)


## Was ein Lieferfahrer so dabeihat
func _things() -> void:
	_shift(Vector3(0, 0, -0.175))
	_two_way()
	_mug()
	_dice(Vector3(0, 1.350, -0.478), Color(0.95, 0.74, 0.22))
	var c := _k("cloth")
	var h := _k("trim")
	# Klemmbrett mit Lieferscheinen, Arbeitshandschuhe, Thermoskanne, Fußball im Fußraum
	c.box(Vector3(0.42, 0.945, -0.69), Vector3(0.17, 0.006, 0.22), WOOD, Vector3(0.218, 0.25, 0))
	c.box(Vector3(0.42, 0.950, -0.69), Vector3(0.15, 0.004, 0.19), CREAM, Vector3(0.218, 0.25, 0))
	for i in 5:
		c.box(Vector3(0.415 - i * 0.004, 0.954 + 0.0045 * (2 - i), -0.735 + i * 0.022), Vector3(0.10, 0.002, 0.005), BLUE, Vector3(0.218, 0.25, 0))
	_k("chrome").box(Vector3(0.396, 0.968, -0.775), Vector3(0.05, 0.010, 0.018), CHROME, Vector3(0.218, 0.25, 0))
	for i in 2:
		c.bevel(Vector3(-0.12 + i * 0.055, 0.945, -0.68 + i * 0.02), Vector3(0.075, 0.020, 0.11), 0.007, Color(0.86, 0.62, 0.22).darkened(0.08 * i), )
		for f in 4:
			c.box(Vector3(-0.146 + i * 0.055 + f * 0.017, 0.950, -0.76 + i * 0.02), Vector3(0.013, 0.013, 0.07), Color(0.86, 0.62, 0.22).darkened(0.08 * i), Vector3(0.2, 0, 0))
	c.cyl(Vector3(0.10, 0.69, 0.06), Vector3(0.10, 0.90, 0.06), 0.040, 0.040, RED, 14)
	h.cyl(Vector3(0.10, 0.90, 0.06), Vector3(0.10, 0.95, 0.06), 0.034, 0.028, STEEL, 12)
	c.blob(Vector3(0.60, 0.43, -0.50), Vector3.ONE * 0.11, CREAM, 12, 8, 0.0)
	for i in 6:
		var d := Vector3(cos(i * 1.9) * 0.7, 0.5 - 0.17 * i, sin(i * 1.9) * 0.7).normalized()
		c.blob(Vector3(0.60, 0.43, -0.50) + d * 0.085, Vector3.ONE * 0.032, BLACK, 6, 4, 0.0)
	# Karierte Decke auf dem Beifahrersitz
	for i in 6:
		c.box(Vector3(0.40, 1.105 - i * 0.060, 0.262 - i * 0.0084), Vector3(0.38, 0.061, 0.020), [BLUE, CREAM][i % 2], Vector3(0.14, 0, 0))
	for i in 3:
		c.box(Vector3(0.28 + i * 0.12, 0.955, 0.2265), Vector3(0.030, 0.36, 0.006), RED, Vector3(0.14, 0, 0))
	_shift(Vector3.ZERO)


func _doors() -> Array[Dictionary]:
	var f := _side_door(1.0, PackedVector2Array([Vector2(-0.95, 0.2), Vector2(0.2, 0.2), Vector2(0.2, 0.93), Vector2(-0.95, 0.93)]), PackedVector2Array([Vector2(-0.9, 0.93), Vector2(0.2, 0.93), Vector2(0.195, 1.425), Vector2(-0.65, 1.425)]), 0.783, 1.15)
	f.whole = [AABB(Vector3(0.715, 0.34, -0.72), Vector3(0.09, 0.62, 0.90))]
	return [f]
