class_name TruckModel
extends VehicleModel
## Der Geländewagen als Schaustück: Karosserie, Fahrwerk, Innenraum, Leuchten.

const PAINT := Color(0.38, 0.54, 0.44)
const PAINT_D := Color(0.27, 0.39, 0.32)

const AX_F := -1.375
const AX_R := 1.375
const ARCH := 0.555
const Y_SILL := 0.15


func _build() -> void:
	_body()
	_front("AFRICA")
	_front_lamps()
	_cabin()
	_rear()
	_sides()
	_under()
	_interior()
	_windows()
	_axle(AX_F, true)
	_axle(AX_R, false)
	_antenna_node()
	_fluff()


func _body() -> void:
	var t := _k("trim")
	for sx: float in [-1.0, 1.0]:
		var pr := _outline([Vector2(-1.99, 0.80), Vector2(-1.99, 0.30), Vector2(-1.955, Y_SILL)], [AX_F, AX_R], ARCH, Y_SILL,
			[Vector2(2.03, 0.20), Vector2(2.10, 0.34), Vector2(2.10, y_belt), Vector2(-0.80, y_belt), Vector2(-0.88, 0.84), Vector2(-1.90, 0.84)])
		_flank(sx, pr, [AX_F, AX_R], ARCH, Y_SILL, paint, Vector2(-0.79, 2.02))
	# Motorraum, Spritzwand, Wannenboden
	t.box(Vector3(0, 0.46, -1.36), Vector3(0.90, 0.62, 1.16), BLACK)
	t.box(Vector3(0, 0.36, 1.375), Vector3(0.89, 0.44, 1.16), BLACK)
	t.box(Vector3(0, 0.24, 0.05), Vector3(1.62, 0.10, 1.70), BLACK)
	t.box(Vector3(0, 0.60, 1.445), Vector3(1.60, 0.06, 1.29), TRIM)
	t.box(Vector3(0, 0.42, 0.822), Vector3(1.60, 0.36, 0.03), TRIM)
	_hood()


func _cabin() -> void:
	var p := _k("paint")
	var t := _k("trim")
	for sx: float in [-1.0, 1.0]:
		p.hexa(_pillar(sx, -0.80, -0.545, 0.070, 0.055), paint)
		t.hexa(_pillar(sx, 0.31, 0.315, 0.070, 0.060), TRIM)
		p.hexa(_pillar(sx, 1.17, 1.155, 0.120, 0.110), paint)
		p.hexa(_pillar(sx, 2.050, 1.985, 0.100, 0.100), paint)
		# Dachholm und Fensterbrüstung mit Gummi
		p.hexa([Vector3(sx * 0.70, 1.425, -0.57), Vector3(sx * 0.775, 1.425, -0.57), Vector3(sx * 0.775, 1.425, 2.03), Vector3(sx * 0.70, 1.425, 2.03),
			Vector3(sx * 0.70, 1.475, -0.55), Vector3(sx * 0.765, 1.475, -0.55), Vector3(sx * 0.765, 1.475, 2.02), Vector3(sx * 0.70, 1.475, 2.02)] as Array[Vector3], paint)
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
	p.box(Vector3(0, 0.955, -0.800), Vector3(1.58, 0.045, 0.06), paint)
	p.box(Vector3(0, 1.450, -0.545), Vector3(1.44, 0.050, 0.06), paint)
	p.box(Vector3(0, 1.450, 2.005), Vector3(1.44, 0.050, 0.06), paint)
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


func _rear() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	var m := _k("metal")
	p.box(Vector3(0, 0.63, 2.075), Vector3(1.24, 0.62, 0.05), paint)
	# Hecktür mit Fuge, Scharnieren, Griff
	for e: Array in [[Vector3(-0.52, 0.63, 2.102), Vector3(0.012, 0.58, 0.008)], [Vector3(0.52, 0.63, 2.102), Vector3(0.012, 0.58, 0.008)], [Vector3(0, 0.345, 2.102), Vector3(1.05, 0.012, 0.008)]]:
		t.box(e[0], e[1], BLACK)
	for y: float in [0.45, 0.82]:
		m.box(Vector3(0.53, y, 2.108), Vector3(0.16, 0.035, 0.020), STEEL.darkened(0.2))
	t.box(Vector3(-0.44, 0.72, 2.115), Vector3(0.05, 0.13, 0.03), BLACK)
	# Rückleuchten, Rückstrahler, Bremslicht über der Heckscheibe
	_lens("tail").box(Vector3(0, 1.455, 2.045), Vector3(0.26, 0.022, 0.012), TAIL)
	for sx: float in [-1.0, 1.0]:
		_tail_lamp(Vector3(sx * 0.745, 0.66, 2.127))
		_lens("tail").box(Vector3(sx * 0.72, 0.185, 2.222), Vector3(0.10, 0.035, 0.006), Color(0.75, 0.06, 0.04))
	# Ersatzrad auf Träger mit Hülle
	_solid()
	t.box(Vector3(0.10, 0.78, 2.13), Vector3(0.34, 0.10, 0.06), BLACK)
	_k("rubber").cyl(Vector3(0.10, 0.80, 2.150), Vector3(0.10, 0.80, 2.190), 0.350, 0.392, BLACK.lightened(0.03), 24)
	_k("rubber").cyl(Vector3(0.10, 0.80, 2.190), Vector3(0.10, 0.80, 2.330), 0.392, 0.392, BLACK.lightened(0.03), 24)
	_k("rubber").cyl(Vector3(0.10, 0.80, 2.330), Vector3(0.10, 0.80, 2.375), 0.392, 0.340, BLACK.lightened(0.03), 24)
	p.cyl(Vector3(0.10, 0.80, 2.372), Vector3(0.10, 0.80, 2.386), 0.305, 0.295, CREAM, 24)
	# Akazie als Emblem auf der Hülle
	p.cyl(Vector3(0.10, 0.80, 2.386), Vector3(0.10, 0.80, 2.390), 0.225, 0.225, ORANGE, 24)
	t.box(Vector3(0.10, 0.700, 2.393), Vector3(0.40, 0.014, 0.006), paint_d)
	t.box(Vector3(0.10, 0.765, 2.393), Vector3(0.018, 0.13, 0.006), paint_d)
	for q: Array in [[0.0, 0.875, 0.22], [-0.05, 0.852, 0.24], [0.06, 0.832, 0.20]]:
		t.box(Vector3(0.10 + float(q[0]), q[1], 2.393), Vector3(q[2], 0.024, 0.006), paint_d)
	_solid_end(Vector3(0.10, 0.80, 2.10), 0.25)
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
		var x := sx * (x_out + 0.001)
		# Türfugen
		for e: Array in [[-0.775, 0.56, 0.72], [0.31, 0.56, 0.72], [1.17, 0.76, 0.32]]:
			t.box(Vector3(x, e[1], e[0]), Vector3(0.008, e[2], 0.012), BLACK)
		t.box(Vector3(x, 0.205, -0.232), Vector3(0.008, 0.012, 1.09), BLACK)
		t.box(Vector3(x, 0.205, 0.545), Vector3(0.008, 0.012, 0.46), BLACK)
		# Schulterlinie und Rallyestreifen
		p.box(Vector3(x, 0.865, 0.65), Vector3(0.020, 0.028, 2.86), paint.lightened(0.05))
		for s: Array in [[0.735, 0.050, CREAM], [0.690, 0.026, ORANGE], [0.658, 0.012, CREAM]]:
			p.box(Vector3(x, s[0], 0.005), Vector3(0.005, s[1], 1.555), s[2])
			p.box(Vector3(x, s[0], 1.98), Vector3(0.005, s[1], 0.225), s[2])
		# Türemblem
		p.cyl(Vector3(sx * 0.861, 0.44, -0.23), Vector3(sx * 0.866, 0.44, -0.23), 0.135, 0.135, CREAM, 20)
		p.cyl(Vector3(sx * 0.866, 0.44, -0.23), Vector3(sx * 0.868, 0.44, -0.23), 0.112, 0.112, ORANGE, 20)
		t.box(Vector3(sx * 0.869, 0.393, -0.23), Vector3(0.004, 0.008, 0.19), paint_d)
		t.box(Vector3(sx * 0.869, 0.425, -0.23), Vector3(0.004, 0.07, 0.010), paint_d)
		for q: Array in [[0.0, 0.482, 0.10], [-0.022, 0.470, 0.11], [0.026, 0.459, 0.10]]:
			t.box(Vector3(sx * 0.869, q[1], -0.23 + float(q[0])), Vector3(0.004, 0.013, q[2]), paint_d)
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
	var carpet := Color(0.25, 0.18, 0.13)
	# Spritzwand, Teppich, Heckverkleidung: schließt die Kabine zu den Radhäusern
	t.box(Vector3(0, 0.58, -0.795), Vector3(1.60, 0.72, 0.03), TRIM)
	c.box(Vector3(0, 0.305, 0.05), Vector3(1.58, 0.030, 1.68), carpet)
	c.box(Vector3(0, 0.40, -0.74), Vector3(1.56, 0.26, 0.02), carpet, Vector3(-0.45, 0, 0))
	c.box(Vector3(0, 0.64, 1.43), Vector3(1.58, 0.022, 1.24), carpet)
	c.box(Vector3(0, 0.78, 2.040), Vector3(1.58, 0.30, 0.02), TAN)
	for sx: float in [-1.0, 1.0]:
		t.box(Vector3(sx * 0.790, 0.61, 0.30), Vector3(0.024, 0.66, 0.07), TRIM)
		_door_trim(sx, -0.245, 1.07, 0.28)
		_door_trim(sx, 0.565, 0.51, 0.28)
		_door_trim(sx, 1.43, 1.22, 0.65, false)
	_dashboard()
	_console()
	for sx: float in [-0.40, 0.40]:
		_seat(sx)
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
		l.bevel(Vector3(sx * 0.42, 1.446, -0.445), Vector3(0.36, 0.013, 0.10), 0.004, TAN.lightened(0.15))
	_headliner(l)
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.725, 1.435, 0.62), Vector3(sx * 0.70, 1.400, 0.65), Vector3(sx * 0.70, 1.400, 0.78), Vector3(sx * 0.725, 1.435, 0.81)] as Array[Vector3], 0.010, BLACK, 6)
	_inner_mirror()
	_steering_wheel()


## Alles, was die Kabine wohnlich macht.
func _fluff() -> void:
	_map_and_glasses()
	_mug()
	_two_way()
	_blanket()
	var c := _k("cloth")
	var h := _k("trim")
	# Feuerlöscher, Hut auf der Rückbank, Bild an der Sonnenblende, Rolle in der Türtasche
	c.cyl(Vector3(0.70, 0.33, -0.58), Vector3(0.70, 0.55, -0.58), 0.045, 0.045, RED, 12)
	h.cyl(Vector3(0.70, 0.55, -0.58), Vector3(0.70, 0.60, -0.58), 0.022, 0.014, BLACK, 8)
	c.cyl(Vector3(0.34, 0.710, 0.78), Vector3(0.34, 0.720, 0.78), 0.170, 0.165, CREAM.darkened(0.15), 18)
	c.cyl(Vector3(0.34, 0.720, 0.78), Vector3(0.34, 0.815, 0.78), 0.095, 0.080, CREAM.darkened(0.12), 14)
	c.cyl(Vector3(0.34, 0.722, 0.78), Vector3(0.34, 0.745, 0.78), 0.098, 0.096, RUST, 14)
	c.box(Vector3(-0.32, 1.4385, -0.445), Vector3(0.085, 0.003, 0.065), CREAM)
	c.box(Vector3(-0.32, 1.4365, -0.449), Vector3(0.070, 0.002, 0.044), Color(0.90, 0.60, 0.30))
	c.box(Vector3(-0.32, 1.4350, -0.459), Vector3(0.070, 0.002, 0.018), Color(0.40, 0.50, 0.28))
	c.cyl(Vector3(0.752, 0.52, -0.33), Vector3(0.752, 0.60, -0.18), 0.017, 0.017, CREAM, 8)
	_dice()
	_giraffe()


func _windows() -> void:
	_pane(Vector3(-0.79, 0.965, -0.800), Vector3(0.79, 0.965, -0.800), Vector3(0.72, 1.44, -0.560), Vector3(-0.72, 1.44, -0.560), Color(0.24, 0.36, 0.36, 0.22))
	_pane(Vector3(-0.79, 0.93, 2.070), Vector3(0.79, 0.93, 2.070), Vector3(0.72, 1.44, 2.000), Vector3(-0.72, 1.44, 2.000))
	for sx: float in [-1.0, 1.0]:
		_side_panes(Vector3(sx * 0.830, 0.93, -0.77), Vector3(sx * 0.830, 0.93, 2.03), Vector3(sx * 0.752, 1.44, 1.98), Vector3(sx * 0.752, 1.44, -0.52), [0.31, 1.14])


## Rechts vorn, rechts hinten, links hinten, Heck
func _doors() -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	var f := _side_door(1.0, PackedVector2Array([Vector2(-0.775, 0.205), Vector2(0.31, 0.205), Vector2(0.31, 0.93), Vector2(-0.775, 0.93)]), PackedVector2Array([Vector2(-0.73, 0.93), Vector2(0.272, 0.93), Vector2(0.278, 1.425), Vector2(-0.495, 1.425)]), 0.783, 1.15)
	f.whole = [AABB(Vector3(0.715, 0.34, -0.50), Vector3(0.09, 0.62, 0.78))]
	o.append(f)
	for sx: float in [1.0, -1.0]:
		var r := _side_door(sx, PackedVector2Array([Vector2(0.315, 0.205), Vector2(0.77, 0.205), Vector2(1.15, 0.6), Vector2(1.15, 0.93), Vector2(0.315, 0.93)]), PackedVector2Array([Vector2(0.35, 0.93), Vector2(1.105, 0.93), Vector2(1.095, 1.425), Vector2(0.35, 1.425)]), 0.783, 1.10)
		r.whole = [AABB(Vector3(0.715 if sx > 0.0 else -0.805, 0.34, 0.325), Vector3(0.09, 0.62, 0.50))]
		o.append(r)
	o.append({"side": 1.0, "low": PackedVector2Array([Vector2(-0.52, 0.345), Vector2(0.52, 0.345), Vector2(0.52, 0.93), Vector2(-0.52, 0.93)]), "up": PackedVector2Array([Vector2(-0.52, 0.93), Vector2(0.52, 0.93), Vector2(0.52, 1.4), Vector2(-0.52, 1.4)]), "deep": Vector2(2.025, 2.165), "hinge": Vector3(0.53, 0, 2.11), "turn": 1.75, "slide": Vector3.ZERO,
		"whole": [AABB(Vector3(-0.31, 0.36, 2.10), Vector3(0.82, 0.86, 0.32)), AABB(Vector3(-0.58, 0.36, 2.10), Vector3(0.36, 0.17, 0.05))], "tail": true})
	return o
