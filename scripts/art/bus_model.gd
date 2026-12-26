class_name BusModel
extends VehicleModel
## Der Kleinbus: ein bunt bemalter Matatu mit Gepäck auf dem Dach, Vorhängen und vier Sitzreihen.

const AXES := [-1.30, 1.30]
const ARCH := 0.455
const SILL := -0.02
const Z0 := -2.22
const Z1 := 2.26
const YELLOW := Color(0.96, 0.74, 0.20)
const GREEN := Color(0.18, 0.52, 0.34)


func _build() -> void:
	paint = Color(0.93, 0.89, 0.78)
	paint_d = Color(0.70, 0.16, 0.14)
	seat_col = Color(0.62, 0.20, 0.18)
	x_out = 0.84
	x_top = 0.745
	y_belt = 0.92
	y_roof = 1.60
	_body()
	_face()
	_upper()
	_pattern()
	_back()
	_luggage()
	_under()
	_inside()
	_benches()
	_things()
	_axle(-1.30, true)
	_axle(1.30, false)
	_antenna_node(Vector3(0.66, 1.70, -1.72), GREEN)


func _body() -> void:
	var p := _k("paint")
	var t := _k("trim")
	for sx: float in [-1.0, 1.0]:
		var pr := _outline([Vector2(Z0 + 0.06, y_belt), Vector2(Z0 - 0.02, 0.45), Vector2(Z0 + 0.02, 0.10), Vector2(Z0 + 0.10, SILL)], AXES, ARCH, SILL,
			[Vector2(Z1 - 0.06, SILL), Vector2(Z1, 0.10), Vector2(Z1, y_belt)])
		_flank(sx, pr, AXES, ARCH, SILL, paint, Vector2(-2.15, 2.20), 0.78, false, -0.06)
		# Schmale Radlaufleisten aus Chrom
		for cz: float in AXES:
			var arc := _arc(cz, ARCH + 0.012, SILL, 14)
			for i in arc.size() - 1:
				_k("chrome").cyl(Vector3(sx * 0.842, arc[i].y, arc[i].x), Vector3(sx * 0.842, arc[i + 1].y, arc[i + 1].x), 0.013, 0.013, CHROME, 6)
		var x := sx * (x_out + 0.001)
		_door_gap(x, -2.02, -0.86 if sx > 0.0 else -0.86, 0.10, 0.92)
		_handle(sx * 0.858, 0.800, -0.98)
		if sx > 0.0:
			# Schiebetür mit Laufschiene
			_door_gap(x, -0.78, 0.36, 0.04, 0.92)
			_handle(0.858, 0.760, -0.64)
			_k("chrome").box(Vector3(0.848, 0.690, 1.00), Vector3(0.014, 0.022, 1.24), CHROME.darkened(0.1))
		_k("chrome").box(Vector3(sx * 0.846, y_belt - 0.012, 0.02), Vector3(0.012, 0.018, 4.30), CHROME)
		t.box(Vector3(sx * 0.83, SILL + 0.03, 0.0), Vector3(0.03, 0.05, 1.66), BLACK)
		_lens("amber").bevel(Vector3(sx * 0.846, 0.60, -1.98), Vector3(0.014, 0.040, 0.08), 0.004, AMBER)
	# Trittbrett an der Schiebetür, Tankdeckel
	_k("metal").box(Vector3(0.87, -0.03, -0.21), Vector3(0.16, 0.022, 1.00), STEEL.darkened(0.2))
	for i in 9:
		_k("metal").box(Vector3(0.87, -0.017, -0.65 + i * 0.11), Vector3(0.12, 0.006, 0.018), STEEL, Vector3(0, 0.6 if i % 2 == 0 else -0.6, 0))
	_k("metal").cyl(Vector3(-0.838, 0.52, 1.92), Vector3(-0.853, 0.52, 1.92), 0.060, 0.056, STEEL, 14)
	t.box(Vector3(0, 0.05, 0.0), Vector3(1.56, 0.06, 1.60), BLACK)
	t.box(Vector3(0, 0.10, 2.0), Vector3(1.56, 0.06, 0.46), BLACK)
	t.box(Vector3(0, 0.28, 0.0), Vector3(0.84, 0.36, 4.30), BLACK)


## Flache Front mit Rundscheinwerfern, Namenszug und Stoßstange
func _face() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	# Untere Front: geneigt, zweifarbig mit V-Linie
	p.hexa([Vector3(-0.82, 0.10, Z0 + 0.10), Vector3(0.82, 0.10, Z0 + 0.10), Vector3(0.82, 0.10, Z0 + 0.02), Vector3(-0.82, 0.10, Z0 + 0.02),
		Vector3(-0.82, 0.46, Z0 + 0.10), Vector3(0.82, 0.46, Z0 + 0.10), Vector3(0.82, 0.46, Z0 - 0.02), Vector3(-0.82, 0.46, Z0 - 0.02)] as Array[Vector3], paint_d)
	p.hexa([Vector3(-0.82, 0.46, Z0 + 0.10), Vector3(0.82, 0.46, Z0 + 0.10), Vector3(0.82, 0.46, Z0 - 0.02), Vector3(-0.82, 0.46, Z0 - 0.02),
		Vector3(-0.82, 0.93, Z0 + 0.14), Vector3(0.82, 0.93, Z0 + 0.14), Vector3(0.82, 0.93, Z0 + 0.06), Vector3(-0.82, 0.93, Z0 + 0.06)] as Array[Vector3], paint)
	for i in 5:
		t.box(Vector3(0, 0.250 + i * 0.030, Z0 - 0.004), Vector3(0.62, 0.012, 0.03), BLACK)
	c.box(Vector3(0, 0.465, Z0 - 0.026), Vector3(1.60, 0.018, 0.016), CHROME)
	# Rundes Emblem mit Sonne
	p.cyl(Vector3(0, 0.63, Z0 + 0.04), Vector3(0, 0.63, Z0 - 0.028), 0.135, 0.135, CHROME, 24)
	p.cyl(Vector3(0, 0.63, Z0 - 0.028), Vector3(0, 0.63, Z0 - 0.034), 0.118, 0.118, GREEN, 24)
	p.cyl(Vector3(0, 0.63, Z0 - 0.034), Vector3(0, 0.63, Z0 - 0.040), 0.055, 0.055, YELLOW, 18)
	for i in 10:
		var a := TAU * i / 10.0
		p.box(Vector3(cos(a) * 0.084, 0.63 + sin(a) * 0.084, Z0 - 0.036), Vector3(0.032, 0.012, 0.006), YELLOW, Vector3(0, 0, a))
	for sx: float in [-1.0, 1.0]:
		_round_lamp(Vector3(sx * 0.58, 0.61, Z0 - 0.025), 0.115)
		_lens("amber").bevel(Vector3(sx * 0.755, 0.50, Z0 - 0.022), Vector3(0.10, 0.055, 0.03), 0.008, AMBER)
		# Augenbrauen über den Lampen: der Bus hat ein Gesicht
		p.box(Vector3(sx * 0.58, 0.775, Z0 + 0.018), Vector3(0.30, 0.030, 0.016), paint_d, Vector3(0.14, 0, -sx * 0.10))
	_text(p, "HAKUNA SHIDA", Vector3(0, 0.840, Z0 + 0.020), 0.0165, paint_d, true)
	_begin()
	c.bevel(Vector3(0, 0.135, Z0 - 0.055), Vector3(1.72, 0.13, 0.12), 0.035, CHROME)
	for sx: float in [-1.0, 1.0]:
		c.hexa([Vector3(sx * 0.84, 0.08, Z0 - 0.105), Vector3(sx * 0.90, 0.08, Z0 + 0.01), Vector3(sx * 0.90, 0.08, Z0 + 0.20), Vector3(sx * 0.84, 0.08, Z0 + 0.20),
			Vector3(sx * 0.84, 0.19, Z0 - 0.105), Vector3(sx * 0.90, 0.19, Z0 + 0.01), Vector3(sx * 0.90, 0.19, Z0 + 0.20), Vector3(sx * 0.84, 0.19, Z0 + 0.20)] as Array[Vector3], CHROME)
		_round_lamp(Vector3(sx * 0.44, 0.165, Z0 - 0.145), 0.060)
	_plate(Vector3(0, 0.140, Z0 - 0.124), true)
	_end("bumper", Vector3(0, 0.14, Z0 - 0.02), Vector3(1.80, 0.16, 0.30), Vector3(-0.82, 0.14, Z0 + 0.02), Vector3(0, 0.05, -0.10))
	_wipers(0.965, Z0 + 0.052, 0.42, [-0.62, 0.05])
	for sx: float in [-1.0, 1.0]:
		_mirror(Vector3(sx * 0.81, 1.00, Z0 + 0.12), Vector3(sx * 1.00, 1.16, Z0 + 0.02), Vector2(0.13, 0.27))


func _upper() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("cloth")
	for sx: float in [-1.0, 1.0]:
		p.hexa(_pillar(sx, Z0 + 0.10, -1.880, 0.070, 0.060), paint)
		for z: float in [-0.82, 0.42, 1.36]:
			p.hexa(_pillar(sx, z, z, 0.085, 0.075), paint)
		p.hexa(_pillar(sx, Z1 - 0.07, Z1 - 0.13, 0.14, 0.13), paint)
		p.hexa([Vector3(sx * 0.68, 1.545, -1.92), Vector3(sx * 0.765, 1.545, -1.92), Vector3(sx * 0.765, 1.545, 2.18), Vector3(sx * 0.68, 1.545, 2.18),
			Vector3(sx * 0.68, 1.605, -1.90), Vector3(sx * 0.745, 1.605, -1.90), Vector3(sx * 0.745, 1.605, 2.16), Vector3(sx * 0.68, 1.605, 2.16)] as Array[Vector3], YELLOW)
		_k("chrome").box(Vector3(sx * 0.775, 1.612, 0.13), Vector3(0.022, 0.016, 4.05), CHROME)
		t.box(Vector3(sx * 0.805, 0.930, 0.05), Vector3(0.05, 0.020, 4.20), BLACK)
		_side_panes(Vector3(sx * 0.812, 0.92, Z0 + 0.14), Vector3(sx * 0.812, 0.92, Z1 - 0.12), Vector3(sx * 0.732, 1.56, Z1 - 0.18), Vector3(sx * 0.732, 1.56, -1.86), [-0.82, 0.42, 1.36])
		# Schiebefenster und geraffte Vorhänge
		for q: Array in [[-0.80, 0.40, RED], [0.44, 1.34, YELLOW], [1.40, 2.10, GREEN]]:
			var z0: float = q[0]
			var z1: float = q[1]
			t.cyl(Vector3(sx * 0.808, 0.94, (z0 + z1) * 0.5), Vector3(sx * 0.735, 1.55, (z0 + z1) * 0.5), 0.009, 0.009, BLACK, 5)
			_k("chrome").cyl(Vector3(sx * 0.715, 1.535, z0 + 0.04), Vector3(sx * 0.715, 1.535, z1 - 0.04), 0.006, 0.006, CHROME, 6)
			for e: Array in [[z0 + 0.10, 1.0], [z1 - 0.10, -1.0]]:
				for i in 4:
					var z: float = float(e[0]) + (i - 1.5) * 0.042
					var knot := Vector3(sx * 0.752, 1.18, float(e[0]) - float(e[1]) * 0.02)
					c.cyl(Vector3(sx * 0.712, 1.53, z), knot, 0.026, 0.013, (q[2] as Color).darkened(0.10 * (i % 2)), 6)
					c.cyl(knot, Vector3(sx * 0.770, 0.97, z), 0.013, 0.025, (q[2] as Color).darkened(0.10 * (i % 2)), 6)
				c.cyl(Vector3(sx * 0.752, 1.165, float(e[0]) - float(e[1]) * 0.02), Vector3(sx * 0.752, 1.195, float(e[0]) - float(e[1]) * 0.02), 0.022, 0.022, CREAM, 8)
	p.box(Vector3(0, 0.945, Z0 + 0.100), Vector3(1.60, 0.045, 0.07), paint)
	p.box(Vector3(0, 1.575, -1.880), Vector3(1.42, 0.060, 0.07), YELLOW)
	t.cyl(Vector3(0, 0.96, Z0 + 0.115), Vector3(0, 1.55, -1.890), 0.012, 0.012, BLACK, 6)
	# Zielschild über der Scheibe
	t.bevel(Vector3(0, 1.665, -1.930), Vector3(0.92, 0.130, 0.10), 0.020, BLACK)
	_lens("dash").box(Vector3(0, 1.665, -1.982), Vector3(0.84, 0.095, 0.006), Color(0.98, 0.86, 0.52))
	_text(_k("trim"), "SAVANNA", Vector3(0, 1.665, -1.988), 0.0155, BLACK, true)
	# Dach in Gelb mit Lüfterhutze
	p.frustum(Vector3(0, 1.600, 0.130), Vector2(1.55, 4.14), Vector2(1.53, 4.12), 0.022, YELLOW)
	p.frustum(Vector3(0, 1.622, 0.130), Vector2(1.53, 4.12), Vector2(1.34, 3.92), 0.045, YELLOW)
	for i in 5:
		p.frustum(Vector3(-0.44 + i * 0.22, 1.664, 0.130), Vector2(0.10, 3.70), Vector2(0.06, 3.64), 0.012, YELLOW.lightened(0.05))
	_pane(Vector3(-0.80, 0.955, Z0 + 0.105), Vector3(0.80, 0.955, Z0 + 0.105), Vector3(0.71, 1.56, -1.885), Vector3(-0.71, 1.56, -1.885), Color(0.24, 0.36, 0.36, 0.22))
	# Fransen und Wimpel an der Oberkante der Scheibe
	for i in 13:
		var x := -0.60 + i * 0.10
		for s: float in [-1.0, 1.0]:
			c.tri_n(Vector3(x - 0.045, 1.545, -1.845), Vector3(x + 0.045, 1.545, -1.845), Vector3(x, 1.470, -1.855), [RED, YELLOW, GREEN, BLUE][i % 4], Vector3(0, 0, s))


## Bemalung: Bänder und Dreiecke rundum wie auf einem Kanga-Tuch
func _pattern() -> void:
	var p := _k("paint")
	var cols: Array[Color] = [RED, YELLOW, GREEN, BLUE, ORANGE]
	for sx: float in [-1.0, 1.0]:
		var x := sx * (x_out + 0.0015)
		var o := Vector3(sx, 0, 0)
		for q: Array in [[0.46, 0.50, paint_d], [0.56, 0.575, GREEN], [0.835, 0.850, GREEN], [0.865, 0.890, paint_d]]:
			var y0: float = q[0]
			var y1: float = q[1]
			for r: Array in [[Z0 + 0.03, -0.875], [-0.845, 0.0 + Z1 - 0.01]]:
				p.quad_n(Vector3(x, y0, r[0]), Vector3(x, y1, r[0]), Vector3(x, y1, r[1]), Vector3(x, y0, r[1]), q[2], o)
		var n := 34
		var w := (Z1 - 0.05 - (Z0 + 0.10)) / n
		for i in n:
			var z := Z0 + 0.10 + (i + 0.5) * w
			var a := cols[i % 5]
			var b := cols[(i + 2) % 5]
			p.tri_n(Vector3(x, 0.590, z - w * 0.48), Vector3(x, 0.590, z + w * 0.48), Vector3(x, 0.705, z), a, o)
			p.tri_n(Vector3(x, 0.820, z), Vector3(x, 0.820, z + w * 0.96), Vector3(x, 0.720, z + w * 0.48), b, o)
			p.box(Vector3(x, 0.712, z + w * 0.5), Vector3(0.004, 0.018, 0.018), paint_d, Vector3(PI * 0.25, 0, 0))
		# Untere Hälfte rot, dazu ein Spruch
		for r: Array in [[Z0 + 0.06, -1.30 - ARCH - 0.03], [-1.30 + ARCH + 0.03, 1.30 - ARCH - 0.03], [1.30 + ARCH + 0.03, Z1 - 0.01]]:
			p.quad_n(Vector3(x, 0.03, r[0]), Vector3(x, 0.455, r[0]), Vector3(x, 0.455, r[1]), Vector3(x, 0.03, r[1]), paint_d, o)
		_side_text("POLE POLE", Vector3(sx * 0.846, 0.255, 0.0), 0.027, CREAM, sx)


func _back() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	p.box(Vector3(0, 0.70, Z1 - 0.02), Vector3(1.64, 0.46, 0.05), paint)
	p.box(Vector3(0, 0.27, Z1 - 0.02), Vector3(1.64, 0.42, 0.05), paint_d)
	p.box(Vector3(0, 1.585, Z1 - 0.13), Vector3(1.42, 0.060, 0.08), YELLOW)
	for x: float in [-0.60, 0.60]:
		t.box(Vector3(x, 0.52, Z1 + 0.007), Vector3(0.012, 0.80, 0.008), BLACK)
	c.box(Vector3(0, 0.455, Z1 + 0.012), Vector3(0.24, 0.030, 0.024), CHROME)
	_text(p, "KWAHERI", Vector3(0, 0.74, Z1 + 0.008), 0.030, paint_d, false)
	for i in 14:
		var x := -0.52 + i * 0.08
		p.tri_n(Vector3(x - 0.038, 0.525, Z1 + 0.007), Vector3(x + 0.038, 0.525, Z1 + 0.007), Vector3(x, 0.605, Z1 + 0.007), [RED, YELLOW, GREEN, BLUE, ORANGE][i % 5], Vector3.BACK)
	for sx: float in [-1.0, 1.0]:
		_tail_lamp(Vector3(sx * 0.725, 0.44, Z1 + 0.022))
	c.bevel(Vector3(0, 0.080, Z1 + 0.05), Vector3(1.72, 0.12, 0.10), 0.030, CHROME)
	_plate(Vector3(0, 0.300, Z1 + 0.010), false)
	t.box(Vector3(0, 0.965, Z1 - 0.045), Vector3(1.46, 0.030, 0.04), BLACK)
	_pane(Vector3(-0.72, 0.96, Z1 - 0.045), Vector3(0.72, 0.96, Z1 - 0.045), Vector3(0.66, 1.555, Z1 - 0.12), Vector3(-0.66, 1.555, Z1 - 0.12))
	# Leiter zum Dach
	for x: float in [-0.66, -0.44]:
		t.tube([Vector3(x, 0.20, Z1 + 0.06), Vector3(x, 0.95, Z1 + 0.06), Vector3(x + 0.03, 1.66, Z1 - 0.03), Vector3(x + 0.03, 1.72, Z1 - 0.14)] as Array[Vector3], 0.013, BLACK, 6)
	for i in 6:
		var y := 0.34 + i * 0.235
		var k := clampf((y - 0.95) / 0.71, 0.0, 1.0)
		t.cyl(Vector3(-0.66 + 0.03 * k, y, Z1 + 0.06 - 0.09 * k), Vector3(-0.44 + 0.03 * k, y, Z1 + 0.06 - 0.09 * k), 0.010, 0.010, BLACK, 6)
	c.cyl(Vector3(0.50, -0.06, Z1 - 0.10), Vector3(0.50, -0.07, Z1 + 0.10), 0.030, 0.032, CHROME, 12, BLACK)


## Vorn auf dem Dach steht immer etwas: Koffer, Matratze, Korb, Hocker
func _luggage() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var p := _k("paint")
	var y := 1.70
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.62, y - 0.04, -1.50), Vector3(sx * 0.62, y + 0.12, -1.50), Vector3(sx * 0.62, y + 0.12, -0.46), Vector3(sx * 0.62, y - 0.04, -0.46)] as Array[Vector3], 0.013, BLACK, 7)
	for z: float in [-1.50, -0.46]:
		t.tube([Vector3(-0.62, y + 0.12, z), Vector3(0.62, y + 0.12, z)] as Array[Vector3], 0.013, BLACK, 7)
	for i in 5:
		t.box(Vector3(0, y - 0.015, -1.42 + i * 0.22), Vector3(1.22, 0.016, 0.040), BLACK)
	# Zwei Koffer
	_solid()
	for q: Array in [[Vector3(-0.30, y + 0.085, -1.22), Vector3(0.52, 0.17, 0.36), Color(0.52, 0.30, 0.16)], [Vector3(-0.27, y + 0.235, -1.20), Vector3(0.44, 0.13, 0.32), BLUE]]:
		var at: Vector3 = q[0]
		var sz: Vector3 = q[1]
		c.bevel(at, sz, 0.018, q[2])
		for sx: float in [-0.28, 0.28]:
			c.box(at + Vector3(sx * sz.x, 0, 0), Vector3(0.03, sz.y + 0.006, sz.z + 0.006), CREAM.darkened(0.25))
		t.box(at + Vector3(0, 0, -sz.z * 0.5 - 0.012), Vector3(0.12, 0.022, 0.02), BLACK)
	# Geflochtener Korb mit Mangos
	c.cyl(Vector3(0.33, y, -1.20), Vector3(0.33, y + 0.19, -1.20), 0.155, 0.200, TAN, 14, TAN.darkened(0.5))
	for i in 3:
		c.ring(Vector3(0.33, y + 0.04 + i * 0.065, -1.20), Vector3.UP, 0.166 + i * 0.0155, 0.010, RUST if i % 2 == 0 else TAN.lightened(0.15), 16, 4)
	for i in 8:
		var a := TAU * i / 7.0
		var r := 0.105 if i < 7 else 0.0
		c.blob(Vector3(0.33 + cos(a) * r, y + 0.205 + (0.05 if i == 7 else 0.0), -1.20 + sin(a) * r), Vector3(0.056, 0.048, 0.066), [ORANGE, YELLOW, Color(0.70, 0.62, 0.20)][i % 3], 8, 5, 0.03, i)
	_solid_end(Vector3(0, y, -1.20), 0.20)
	# Gerollte Matratze mit Schnur, die darf nachgeben
	c.cyl(Vector3(-0.54, y + 0.15, -0.68), Vector3(0.54, y + 0.15, -0.68), 0.145, 0.145, Color(0.86, 0.78, 0.70), 14, CREAM)
	for i in 5:
		c.cyl(Vector3(-0.44 + i * 0.20, y + 0.15, -0.68), Vector3(-0.38 + i * 0.20, y + 0.15, -0.68), 0.147, 0.147, RED if i % 2 == 0 else BLUE, 14)


func _under() -> void:
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-0.40, 0.40]:
		t.box(Vector3(sx, 0.03, 0.02), Vector3(0.08, 0.10, 4.20), BLACK)
	for z: float in [-2.0, -0.75, 0.10, 0.75, 2.05]:
		t.box(Vector3(0, 0.02, z), Vector3(0.80, 0.08, 0.07), BLACK)
	m.box(Vector3(0, 0.02, -0.72), Vector3(0.40, 0.22, 0.70), STEEL.darkened(0.45))
	m.tube([Vector3(0.18, -0.04, -0.6), Vector3(0.24, -0.06, 0.2), Vector3(0.50, -0.03, 0.75), Vector3(0.50, 0.14, 1.30), Vector3(0.50, -0.05, 2.12)] as Array[Vector3], 0.026, RUST, 8)
	m.cyl(Vector3(0.30, -0.06, 0.25), Vector3(0.46, -0.05, 0.65), 0.075, 0.075, RUST.lightened(0.1), 10)
	t.bevel(Vector3(-0.54, 0.0, 0.15), Vector3(0.36, 0.17, 0.80), 0.03, BLACK)


func _inside() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var lino := Color(0.42, 0.44, 0.42)
	c.box(Vector3(0, 0.385, 0.62), Vector3(1.56, 0.030, 3.12), lino)
	for i in 6:
		t.box(Vector3(-0.10 + (i % 2) * 0.20, 0.402, -0.60 + i * 0.52), Vector3(0.18, 0.004, 0.22), lino.darkened(0.25))
	c.box(Vector3(0, 0.305, -1.47), Vector3(1.56, 0.030, 1.22), Color(0.25, 0.18, 0.13))
	t.box(Vector3(0, 0.34, -0.93), Vector3(1.56, 0.10, 0.03), TRIM)
	t.box(Vector3(0, 0.55, -2.095), Vector3(1.58, 0.76, 0.03), TRIM)
	_shift(Vector3(0, -0.02, -1.32))
	_dashboard()
	for sx: float in [-1.0, 1.0]:
		_door_trim(sx * 0.975, 0.0 - 0.10, 1.05, 0.30)
	for sx: float in [-0.40, 0.40]:
		_seat(sx)
	_shift(Vector3.ZERO)
	c = _k("cloth")
	t = _k("trim")
	for sx: float in [-1.0, 1.0]:
		c.box(Vector3(sx * 0.773, 0.65, 0.70), Vector3(0.016, 0.52, 2.96), TAN)
		c.box(Vector3(sx * 0.763, 0.86, 0.70), Vector3(0.012, 0.050, 2.94), WOOD)
	c.box(Vector3(0, 0.66, Z1 - 0.050), Vector3(1.54, 0.54, 0.012), TAN)
	# Motorkiste zwischen den Vordersitzen mit zwei Hebeln
	t.bevel(Vector3(0, 0.50, -1.30), Vector3(0.26, 0.36, 0.86), 0.02, TRIM.lightened(0.02))
	for q: Array in [[Vector3(-0.02, 0.66, -1.62), Vector3(-0.05, 0.90, -1.56)], [Vector3(0.07, 0.66, -1.50), Vector3(0.08, 0.80, -1.40)]]:
		_k("chrome").cyl(q[0], q[1], 0.008, 0.007, CHROME, 6)
		c.blob(q[1], Vector3.ONE * 0.027, YELLOW, 10, 6, 0.0)
	_steering_wheel(Vector3(-0.4, 0.880, -1.750), -0.62)
	var l := _kit()
	l.box(Vector3(0, 1.588, 0.13), Vector3(1.44, 0.012, 4.00), CREAM)
	for i in 6:
		l.box(Vector3(0, 1.580, -1.40 + i * 0.62), Vector3(1.42, 0.006, 0.016), YELLOW.darkened(0.1))
	for sx: float in [-1.0, 1.0]:
		l.bevel(Vector3(sx * 0.42, 1.560, -1.79), Vector3(0.36, 0.013, 0.10), 0.004, TAN.lightened(0.15))
	_headliner(l)
	t.cyl(Vector3(0, 1.57, -1.83), Vector3(0, 1.50, -1.80), 0.008, 0.008, BLACK, 6)
	t.bevel(Vector3(0, 1.475, -1.795), Vector3(0.24, 0.065, 0.025), 0.008, BLACK)
	_k("chrome").box(Vector3(0, 1.475, -1.781), Vector3(0.22, 0.048, 0.003), Color(0.7, 0.8, 0.88))
	# Haltestange an der Decke
	_k("chrome").tube([Vector3(0.16, 1.575, -0.70), Vector3(0.16, 1.500, -0.68), Vector3(0.16, 1.500, 1.10), Vector3(0.16, 1.575, 1.12)] as Array[Vector3], 0.011, CHROME, 8)


## Fahrgastbänke: links Doppelsitz, rechts Einzelsitz zum Einsteigen, ganz hinten durchgehend
func _benches() -> void:
	for q: Array in [[-0.32, false], [0.50, true]]:
		_shift(Vector3(0, -0.04, float(q[0]) - 0.10))
		if q[1]:
			for x: float in [-0.52, 0.0, 0.52]:
				_seat(x)
		else:
			for x: float in [-0.45, 0.45]:
				_seat(x)
		# Schonbezüge mit Muster
		var c := _k("cloth")
		for x: float in ([-0.52, 0.0, 0.52] if q[1] else [-0.45, 0.45]):
			for i in 4:
				c.box(Vector3(x, 1.120 - i * 0.050, 0.262 - i * 0.0070), Vector3(0.40, 0.051, 0.018), [YELLOW, GREEN, CREAM, BLUE][i], Vector3(0.14, 0, 0))
			_k("chrome").tube([Vector3(x - 0.18, 1.18, 0.39), Vector3(x - 0.18, 1.25, 0.41), Vector3(x + 0.18, 1.25, 0.41), Vector3(x + 0.18, 1.18, 0.39)] as Array[Vector3], 0.010, CHROME, 7)
	_shift(Vector3.ZERO)


## Discokugel, Blumen am Spiegel, Kasse, Hupe
func _things() -> void:
	_shift(Vector3(0, -0.02, -1.32))
	_two_way()
	_dice(Vector3(0.0, 1.445, -1.78), GREEN)
	_giraffe(Vector3(0.12, 0.920, -2.02))
	_shift(Vector3.ZERO)
	var c := _k("cloth")
	var t := _k("trim")
	# Plastikblumen auf dem Armaturenbrett
	for i in 7:
		var x := 0.36 + i * 0.055
		var y := 0.985 + 0.02 * (i % 3)
		c.cyl(Vector3(x, 0.92, -2.02), Vector3(x, y, -2.01), 0.004, 0.003, GREEN, 4)
		c.blob(Vector3(x, y + 0.012, -2.01), Vector3(0.024, 0.018, 0.024), [RED, YELLOW, Color(0.86, 0.40, 0.60)][i % 3], 7, 4, 0.2, i)
		c.blob(Vector3(x, y + 0.030, -2.01), Vector3.ONE * 0.008, CREAM, 5, 4, 0.0)
	# Fahrgeld in der Blechdose, Zeitung auf dem Beifahrersitz
	_k("metal").cyl(Vector3(0.02, 0.68, -1.12), Vector3(0.02, 0.76, -1.12), 0.045, 0.045, STEEL, 14, BLACK)
	for i in 3:
		c.box(Vector3(0.01 + i * 0.012, 0.775, -1.12), Vector3(0.004, 0.055, 0.050), [GREEN.lightened(0.4), ORANGE.lightened(0.4), BLUE.lightened(0.4)][i], Vector3(0, 0.2 * i, 0.12 * (i - 1)))
	c.box(Vector3(0.40, 0.740, -1.24), Vector3(0.26, 0.012, 0.30), CREAM, Vector3(0, 0.3, 0))
	for i in 5:
		c.box(Vector3(0.40, 0.747, -1.33 + i * 0.045), Vector3(0.20, 0.002, 0.010 if i > 0 else 0.030), BLACK.lightened(0.2), Vector3(0, 0.3, 0))
	# Feuerlöscher am Einstieg
	c.cyl(Vector3(0.66, 0.40, -0.80), Vector3(0.66, 0.60, -0.80), 0.045, 0.045, RED, 12)
	t.cyl(Vector3(0.66, 0.60, -0.80), Vector3(0.66, 0.65, -0.80), 0.022, 0.014, BLACK, 8)


## Die Schiebetür rechts, samt Vorhang
func _doors() -> Array[Dictionary]:
	var f := _side_door(1.0, PackedVector2Array([Vector2(-0.78, 0.04), Vector2(0.36, 0.04), Vector2(0.36, 0.93), Vector2(-0.78, 0.93)]), PackedVector2Array([Vector2(-0.775, 0.93), Vector2(0.36, 0.93), Vector2(0.365, 1.545), Vector2(-0.775, 1.545)]), 0.750, 0.0)
	f.slide = Vector3(0.085, 0, 1.10)
	f.whole = [AABB(Vector3(0.66, 0.93, -0.775), Vector3(0.2, 0.68, 1.145))]
	return [f]
