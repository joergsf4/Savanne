class_name SafariModel
extends VehicleModel
## Der Safariwagen: gestufte Sitzreihen ohne Türen und Fenster, darüber ein Sonnensegel auf Rohrgestänge.

const AX := 1.55
const ARCH := 0.555
const TOP := 2.10             ## Höhe des Segels
const HOOPS: Array[float] = [0.42, 1.30, 2.22]


func _build() -> void:
	paint = Color(0.70, 0.60, 0.42)
	paint_d = Color(0.42, 0.34, 0.22)
	seat_col = Color(0.36, 0.42, 0.28)
	_body()
	_shift(Vector3(0, 0, -0.175))
	_hood()
	_front("AFRICA")
	_front_lamps()
	_shift(Vector3.ZERO)
	_screen()
	_frame()
	_canvas()
	_back()
	_under()
	_inside()
	_rows()
	_things()
	_axle(-AX, true)
	_axle(AX, false)
	_antenna_node(Vector3(-0.77, 0.85, -1.155), RED)


func _body() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-1.0, 1.0]:
		# Seitenwand mit zwei Stufen: hinten sitzen die Gäste höher
		var pr := _outline([Vector2(-2.165, 0.80), Vector2(-2.165, 0.30), Vector2(-2.13, 0.15)], [-AX, AX], ARCH, 0.15,
			[Vector2(2.30, 0.20), Vector2(2.38, 0.34), Vector2(2.38, 1.20), Vector2(1.36, 1.20), Vector2(1.28, 1.08), Vector2(0.52, 1.08), Vector2(0.44, y_belt), Vector2(0.30, y_belt), Vector2(0.22, 0.60), Vector2(-0.62, 0.60), Vector2(-0.76, 0.78), Vector2(-0.90, y_belt), Vector2(-0.975, y_belt), Vector2(-1.055, 0.84), Vector2(-2.075, 0.84)])
		_flank(sx, pr, [-AX, AX], ARCH, 0.15, paint, Vector2(-0.965, 2.30))
		# Rohr als Kantenschutz entlang der Oberkante
		t.tube([Vector3(sx * 0.835, 0.94, -0.92), Vector3(sx * 0.835, 0.62, -0.62), Vector3(sx * 0.835, 0.62, 0.22), Vector3(sx * 0.835, 0.95, 0.38), Vector3(sx * 0.835, 1.10, 0.52), Vector3(sx * 0.835, 1.10, 1.28), Vector3(sx * 0.835, 1.22, 1.38), Vector3(sx * 0.835, 1.22, 2.36)] as Array[Vector3], 0.022, BLACK, 8)
		var x := sx * (x_out + 0.001)
		_door_gap(x, -0.95, 0.40, 0.20, 0.60)
		# Zebrastreifen hinten, Schriftzug vorn
		for i in 9:
			var z := 0.62 + i * 0.075
			var h := 0.20 + 0.10 * sin(i * 1.7)
			if z > 0.94:
				h *= 0.75
			p.hexa([Vector3(x, 0.99 - h, z - 0.035), Vector3(x, 0.99 - h, z - 0.012), Vector3(x + sx * 0.003, 0.99 - h, z - 0.012), Vector3(x + sx * 0.003, 0.99 - h, z - 0.035),
				Vector3(x, 1.045, z + 0.010), Vector3(x, 1.045, z + 0.046), Vector3(x + sx * 0.003, 1.045, z + 0.046), Vector3(x + sx * 0.003, 1.045, z + 0.010)] as Array[Vector3], paint_d)
		for i in 9:
			var z := 1.46 + i * 0.095
			var h := 0.26 + 0.10 * sin(i * 2.1)
			p.hexa([Vector3(x, 1.10 - h, z - 0.040), Vector3(x, 1.10 - h, z - 0.014), Vector3(x + sx * 0.003, 1.10 - h, z - 0.014), Vector3(x + sx * 0.003, 1.10 - h, z - 0.040),
				Vector3(x, 1.165, z + 0.010), Vector3(x, 1.165, z + 0.052), Vector3(x + sx * 0.003, 1.165, z + 0.052), Vector3(x + sx * 0.003, 1.165, z + 0.010)] as Array[Vector3], paint_d)
		_side_text("SAFARI", Vector3(sx * 0.866, 0.40, -0.28), 0.030, paint_d, sx)
		# Trittstufen zu jeder Reihe
		t.tube([Vector3(sx * 0.70, 0.10, -0.90), Vector3(sx * 0.95, 0.07, -0.80), Vector3(sx * 0.95, 0.07, 0.72), Vector3(sx * 0.70, 0.10, 0.82)] as Array[Vector3], 0.034, TRIM, 8)
		for z: float in [-0.40, 0.42]:
			m.box(Vector3(sx * 0.93, 0.108, z), Vector3(0.12, 0.008, 0.34), STEEL.darkened(0.25))
		for y: float in [0.42, 0.72]:
			m.box(Vector3(sx * 0.900, y, 0.62), Vector3(0.08, 0.020, 0.22), STEEL.darkened(0.2))
			t.box(Vector3(sx * 0.875, y - 0.035, 0.62), Vector3(0.03, 0.06, 0.18), BLACK)
		t.bevel(Vector3(sx * 0.880, 1.00, 0.50), Vector3(0.030, 0.034, 0.12), 0.008, BLACK)
	m.cyl(Vector3(-0.858, 0.80, 2.24), Vector3(-0.874, 0.80, 2.24), 0.060, 0.056, STEEL, 14)
	t.box(Vector3(0, 0.46, -1.535), Vector3(0.90, 0.62, 1.16), BLACK)
	t.box(Vector3(0, 0.36, AX), Vector3(0.89, 0.44, 1.16), BLACK)
	t.box(Vector3(0, 0.24, 0.0), Vector3(1.62, 0.10, 1.96), BLACK)


## Vorderscheibe zum Umklappen, ohne Dach
func _screen() -> void:
	var p := _k("paint")
	var t := _k("trim")
	for sx: float in [-1.0, 1.0]:
		p.hexa(_pillar(sx, -0.975, -0.760, 0.060, 0.045), paint)
		_mirror(Vector3(sx * 0.83, 0.96, -0.84), Vector3(sx * 1.035, 1.09, -0.875))
		_k("chrome").cyl(Vector3(sx * 0.80, 0.965, -0.955), Vector3(sx * 0.86, 0.965, -0.955), 0.022, 0.022, CHROME, 10)
	p.box(Vector3(0, 0.955, -0.975), Vector3(1.58, 0.045, 0.06), paint)
	p.box(Vector3(0, 1.455, -0.760), Vector3(1.52, 0.050, 0.05), paint)
	t.box(Vector3(0, 1.21, -0.868), Vector3(0.028, 0.50, 0.03), TRIM, Vector3(0.40, 0, 0))
	_wipers(0.985, -0.988, 0.42, [-0.62, 0.10])
	_pane(Vector3(-0.79, 0.965, -0.975), Vector3(0.79, 0.965, -0.975), Vector3(0.73, 1.44, -0.768), Vector3(-0.73, 1.44, -0.768), Color(0.24, 0.36, 0.36, 0.22))


## Rohrgestänge: vier Bügel, Längsrohre, Haltegriffe
func _frame() -> void:
	var t := _k("trim")
	var g := Color(0.20, 0.19, 0.17)
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.79, 0.95, -0.92), Vector3(sx * 0.78, 1.48, -0.72), Vector3(sx * 0.76, TOP - 0.10, -0.52), Vector3(sx * 0.70, TOP, -0.44), Vector3(sx * 0.70, TOP, 2.26)] as Array[Vector3], 0.024, g, 9)
		for z in HOOPS:
			var y0 := 1.05 if z < 1.0 else 1.18
			t.tube([Vector3(sx * 0.79, y0 - (0.12 if z < 0.5 else 0.0), z), Vector3(sx * 0.77, TOP - 0.11, z), Vector3(sx * 0.68, TOP - 0.005, z), Vector3(0, TOP + 0.02, z)] as Array[Vector3], 0.024, g, 9)
			_k("metal").box(Vector3(sx * 0.80, y0 - 0.02, z), Vector3(0.05, 0.09, 0.09), STEEL.darkened(0.3))
		# Brüstungsrohr für die Gäste, mit Leder umwickelt
		t.tube([Vector3(sx * 0.785, 1.42, 0.42), Vector3(sx * 0.785, 1.42, 1.30), Vector3(sx * 0.785, 1.55, 1.40), Vector3(sx * 0.785, 1.55, 2.22)] as Array[Vector3], 0.017, g, 8)
		for z: float in [0.86, 1.78]:
			_k("cloth").cyl(Vector3(sx * 0.785, 1.42 if z < 1.3 else 1.55, z - 0.16), Vector3(sx * 0.785, 1.42 if z < 1.3 else 1.55, z + 0.16), 0.026, 0.026, LEATHER, 10)
	t.tube([Vector3(-0.70, TOP, -0.44), Vector3(0.70, TOP, -0.44)] as Array[Vector3], 0.024, g, 9)


## Sonnensegel: leicht durchhängende Bahnen, vorn aufgerollt, Schabracke mit Zacken
func _canvas() -> void:
	var c := _k("cloth")
	var a := Color(0.90, 0.84, 0.68)
	var b := Color(0.55, 0.60, 0.42)
	var n := 12
	for j in n:
		var z0 := lerpf(0.10, 2.36, float(j) / n)
		var z1 := lerpf(0.10, 2.36, float(j + 1) / n)
		for i in 8:
			var x0 := lerpf(-0.86, 0.86, i / 8.0)
			var x1 := lerpf(-0.86, 0.86, (i + 1) / 8.0)
			var q: Array[Vector3] = []
			for v: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				q.append(Vector3(v.x, _sag(v.x, v.y), v.y))
			var col := a if (i / 2) % 2 == 0 else b
			c.quad_n(q[0], q[1], q[2], q[3], col, Vector3.UP)
			c.quad_n(q[0], q[1], q[2], q[3], col.darkened(0.12), Vector3.DOWN)
	for sx: float in [-1.0, 1.0]:
		for j in 14:
			var z0 := lerpf(0.10, 2.36, j / 14.0)
			var z1 := lerpf(0.10, 2.36, (j + 1) / 14.0)
			var y0 := _sag(0.86, z0)
			var y1 := _sag(0.86, z1)
			for s: float in [-1.0, 1.0]:
				c.quad_n(Vector3(sx * 0.86, y0, z0), Vector3(sx * 0.86, y1, z1), Vector3(sx * 0.872, y1 - 0.07, z1), Vector3(sx * 0.872, y0 - 0.07, z0), b, Vector3(sx * s, 0, 0))
				c.tri_n(Vector3(sx * 0.872, y0 - 0.07, z0), Vector3(sx * 0.872, y1 - 0.07, z1), Vector3(sx * 0.875, (y0 + y1) * 0.5 - 0.125, (z0 + z1) * 0.5), a if j % 2 == 0 else b, Vector3(sx * s, 0, 0))
	# Aufgerollte Bahn über dem Fahrer: hier ist das Dach offen
	c.cyl(Vector3(-0.80, TOP + 0.065, 0.06), Vector3(0.80, TOP + 0.065, 0.06), 0.062, 0.062, a, 12, b)
	for x: float in [-0.55, 0.0, 0.55]:
		c.cyl(Vector3(x - 0.02, TOP + 0.065, 0.06), Vector3(x + 0.02, TOP + 0.065, 0.06), 0.067, 0.067, LEATHER, 12)


func _sag(x: float, z: float) -> float:
	var f := fposmod((z - 0.42) / 0.90, 1.0)
	return TOP + 0.055 - 0.05 * absf(x) - 0.028 * sin(f * PI) * (1.0 - absf(x) * 0.6)


func _back() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var m := _k("metal")
	p.box(Vector3(0, 0.76, 2.350), Vector3(1.66, 0.88, 0.05), paint)
	_door_gap_back()
	for sx: float in [-1.0, 1.0]:
		_tail_lamp(Vector3(sx * 0.745, 0.66, 2.402))
		_lens("tail").box(Vector3(sx * 0.72, 0.185, 2.497), Vector3(0.10, 0.035, 0.006), Color(0.75, 0.06, 0.04))
	# Ersatzrad mit Hülle, Emblem Elefant
	_solid()
	var o := Vector3(0.14, 0.82, 0)
	t.box(o + Vector3(0, 0, 2.40), Vector3(0.34, 0.10, 0.06), BLACK)
	for q: Array in [[2.420, 2.460, 0.350, 0.392], [2.460, 2.600, 0.392, 0.392], [2.600, 2.645, 0.392, 0.340]]:
		_k("rubber").cyl(o + Vector3(0, 0, q[0]), o + Vector3(0, 0, q[1]), q[2], q[3], BLACK.lightened(0.03), 24)
	p.cyl(o + Vector3(0, 0, 2.642), o + Vector3(0, 0, 2.656), 0.305, 0.295, CREAM, 24)
	p.cyl(o + Vector3(0, 0, 2.656), o + Vector3(0, 0, 2.660), 0.240, 0.240, seat_col, 24)
	var e := CREAM
	p.blob(o + Vector3(0.02, 0.02, 2.662), Vector3(0.115, 0.080, 0.006), e, 12, 6, 0.0)
	p.blob(o + Vector3(-0.105, 0.045, 2.663), Vector3(0.055, 0.055, 0.007), e, 12, 6, 0.0)
	p.blob(o + Vector3(-0.070, 0.050, 2.667), Vector3(0.036, 0.048, 0.005), e.darkened(0.18), 10, 6, 0.0)
	for x: float in [-0.055, -0.015, 0.06, 0.10]:
		p.box(o + Vector3(x, -0.075, 2.663), Vector3(0.030, 0.085, 0.006), e)
	p.box(o + Vector3(-0.150, -0.025, 2.663), Vector3(0.020, 0.115, 0.006), e, Vector3(0, 0, -0.12))
	_solid_end(Vector3(0.14, 0.82, 2.37), 0.25)
	t.bevel(Vector3(0, 0.185, 2.430), Vector3(1.66, 0.16, 0.13), 0.022, TRIM)
	m.box(Vector3(0, 0.268, 2.430), Vector3(1.10, 0.006, 0.09), STEEL.darkened(0.25))
	m.box(Vector3(0, 0.10, 2.51), Vector3(0.07, 0.07, 0.16), STEEL.darkened(0.3))
	m.ring(Vector3(0, 0.10, 2.605), Vector3.UP, 0.040, 0.012, STEEL, 10)
	_plate(Vector3(-0.44, 0.46, 2.388), false)
	# Wagenheber und Axt
	m.box(Vector3(-0.47, 0.86, 2.395), Vector3(0.045, 0.62, 0.03), Color(0.75, 0.16, 0.12))
	for i in 9:
		t.cyl(Vector3(-0.47, 0.62 + i * 0.055, 2.408), Vector3(-0.47, 0.62 + i * 0.055, 2.414), 0.011, 0.011, BLACK, 6)
	m.box(Vector3(-0.47, 0.68, 2.420), Vector3(0.09, 0.10, 0.06), STEEL.darkened(0.2))
	_k("chrome").cyl(Vector3(0.62, 0.03, 2.28), Vector3(0.62, 0.02, 2.47), 0.034, 0.036, CHROME, 12, BLACK)


func _door_gap_back() -> void:
	var t := _k("trim")
	for x: float in [-0.60, 0.60]:
		t.box(Vector3(x, 0.78, 2.377), Vector3(0.012, 0.78, 0.008), BLACK)
	t.box(Vector3(0, 0.39, 2.377), Vector3(1.20, 0.012, 0.008), BLACK)
	for y: float in [0.52, 1.02]:
		_k("metal").box(Vector3(0.61, y, 2.383), Vector3(0.16, 0.035, 0.020), STEEL.darkened(0.2))


func _under() -> void:
	var t := _k("trim")
	var m := _k("metal")
	for sx: float in [-0.40, 0.40]:
		t.box(Vector3(sx, 0.12, 0.06), Vector3(0.09, 0.13, 4.45), BLACK)
	for z: float in [-2.02, -0.85, 0.10, 0.95, 2.15]:
		t.box(Vector3(0, 0.12, z), Vector3(0.80, 0.09, 0.08), BLACK)
	m.box(Vector3(0, 0.09, -0.52), Vector3(0.34, 0.24, 0.80), STEEL.darkened(0.45))
	m.box(Vector3(0.02, 0.02, 0.08), Vector3(0.30, 0.20, 0.30), STEEL.darkened(0.4))
	m.hexa([Vector3(-0.34, 0.08, -2.19), Vector3(0.34, 0.08, -2.19), Vector3(0.34, 0.06, -2.19), Vector3(-0.34, 0.06, -2.19),
		Vector3(-0.34, -0.04, -1.79), Vector3(0.34, -0.04, -1.79), Vector3(0.34, -0.06, -1.79), Vector3(-0.34, -0.06, -1.79)] as Array[Vector3], STEEL.darkened(0.15))
	m.tube([Vector3(0.20, 0.02, -0.95), Vector3(0.28, -0.01, -0.1), Vector3(0.52, 0.02, 0.80), Vector3(0.52, 0.16, 1.55), Vector3(0.62, 0.03, 2.20)] as Array[Vector3], 0.030, RUST, 8)
	m.cyl(Vector3(0.36, 0.0, 0.30), Vector3(0.50, 0.01, 0.70), 0.085, 0.085, RUST.lightened(0.1), 10)
	t.bevel(Vector3(-0.56, 0.08, 0.40), Vector3(0.34, 0.20, 0.76), 0.03, BLACK)


## Fahrerplatz wie im Geländewagen, dahinter Podeste für die Reihen
func _inside() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var m := _k("metal")
	var mat_ := Color(0.27, 0.24, 0.19)
	t.box(Vector3(0, 0.58, -0.970), Vector3(1.60, 0.72, 0.03), TRIM)
	c.box(Vector3(0, 0.305, -0.33), Vector3(1.58, 0.030, 1.28), mat_)
	c.box(Vector3(0, 0.40, -0.915), Vector3(1.56, 0.26, 0.02), mat_, Vector3(-0.45, 0, 0))
	for q: Array in [[0.31, 1.14, 0.54], [1.14, 2.32, 0.72]]:
		var z0: float = q[0]
		var z1: float = q[1]
		var y: float = q[2]
		c.box(Vector3(0, y - 0.015, (z0 + z1) * 0.5), Vector3(1.58, 0.030, z1 - z0), mat_)
		t.box(Vector3(0, y - 0.13, z0 + 0.012), Vector3(1.58, 0.24, 0.024), BLACK.lightened(0.04))
		m.box(Vector3(0, y + 0.004, z0 + 0.03), Vector3(1.56, 0.010, 0.05), STEEL.darkened(0.1))
	for sx: float in [-1.0, 1.0]:
		c.box(Vector3(sx * 0.792, 0.44, -0.33), Vector3(0.016, 0.28, 1.20), TAN)
		c.box(Vector3(sx * 0.792, 0.79, 0.90), Vector3(0.016, 0.52, 0.76), TAN)
		c.box(Vector3(sx * 0.792, 0.95, 1.84), Vector3(0.016, 0.44, 0.96), TAN)
		c.box(Vector3(sx * 0.780, 0.46, -0.30), Vector3(0.036, 0.14, 0.46), LEATHER.darkened(0.12))
	c.box(Vector3(0, 0.95, 2.318), Vector3(1.58, 0.44, 0.012), TAN)
	_shift(Vector3(0, 0, -0.175))
	_dashboard()
	_console()
	for sx: float in [-0.40, 0.40]:
		_seat(sx)
	_shift(Vector3.ZERO)
	_steering_wheel(Vector3(-0.4, 0.895, -0.605))
	# Spiegel an der Scheibe
	t.bevel(Vector3(0, 1.385, -0.755), Vector3(0.21, 0.060, 0.025), 0.008, BLACK)
	_k("chrome").box(Vector3(0, 1.385, -0.741), Vector3(0.19, 0.044, 0.003), Color(0.7, 0.8, 0.88))


## Zwei Reihen für die Gäste, jede eine Stufe höher als die davor
func _rows() -> void:
	var c := _k("cloth")
	var t := _k("trim")
	_shift(Vector3(0, 0.22, 0.76))
	for sx: float in [-0.42, 0.42]:
		_seat(sx)
	_shift(Vector3.ZERO)
	c = _k("cloth")
	c.box(Vector3(0, 0.86, 1.65), Vector3(1.40, 0.28, 0.40), TRIM)
	c.bevel(Vector3(0, 1.055, 1.63), Vector3(1.50, 0.15, 0.48), 0.035, seat_col)
	for i in 12:
		c.bevel(Vector3(-0.66 + i * 0.12, 1.135, 1.62), Vector3(0.108, 0.026, 0.40), 0.010, seat_col.lightened(0.06))
	c.box(Vector3(0, 1.36, 1.895), Vector3(1.50, 0.50, 0.10), seat_col, Vector3(0.14, 0, 0))
	for i in 12:
		c.box(Vector3(-0.66 + i * 0.12, 1.36, 1.842), Vector3(0.104, 0.42, 0.030), seat_col.lightened(0.06), Vector3(0.14, 0, 0))
	# Haltebügel an den Lehnen davor, Fernglasköcher, Netz mit Karten
	for q: Array in [[0.24, 1.18, 0.40], [1.17, 1.44, 0.42]]:
		var z: float = q[0]
		var y: float = q[1]
		for sx: float in [-1.0, 1.0]:
			var x: float = sx * float(q[2])
			t.tube([Vector3(x - 0.20, y - 0.10, z + 0.10), Vector3(x - 0.20, y + 0.06, z + 0.13), Vector3(x + 0.20, y + 0.06, z + 0.13), Vector3(x + 0.20, y - 0.10, z + 0.10)] as Array[Vector3], 0.013, BLACK, 7)
			_k("cloth").cyl(Vector3(x - 0.13, y + 0.06, z + 0.13), Vector3(x + 0.13, y + 0.06, z + 0.13), 0.020, 0.020, LEATHER, 9)
			_k("cloth").bevel(Vector3(x + 0.10, y - 0.28, z + 0.16), Vector3(0.11, 0.17, 0.07), 0.015, LEATHER.darkened(0.1))
			for e: float in [-0.024, 0.024]:
				t.cyl(Vector3(x + 0.10 + e, y - 0.20, z + 0.16), Vector3(x + 0.10 + e, y - 0.155, z + 0.16), 0.020, 0.023, BLACK, 10)
			_k("cloth").box(Vector3(x - 0.09, y - 0.28, z + 0.145), Vector3(0.15, 0.13, 0.012), CREAM.darkened(0.1))
			_k("cloth").box(Vector3(x - 0.09, y - 0.27, z + 0.152), Vector3(0.12, 0.05, 0.004), Color(0.45, 0.56, 0.32))


## Kühlbox, Hüte, Vogelbuch, Decken: der Wagen ist bereit für einen langen Tag
func _things() -> void:
	_shift(Vector3(0, 0, -0.175))
	_two_way()
	_mug()
	_giraffe()
	_map_and_glasses()
	_shift(Vector3.ZERO)
	var c := _k("cloth")
	var t := _k("trim")
	var p := _k("paint")
	# Kühlbox zwischen den Sitzen
	p.bevel(Vector3(0, 0.69, 0.90), Vector3(0.28, 0.28, 0.42), 0.020, BLUE.lightened(0.12))
	p.bevel(Vector3(0, 0.855, 0.90), Vector3(0.30, 0.055, 0.44), 0.015, CREAM)
	t.tube([Vector3(-0.155, 0.80, 0.78), Vector3(-0.17, 0.90, 0.78), Vector3(-0.17, 0.90, 1.02), Vector3(-0.155, 0.80, 1.02)] as Array[Vector3], 0.007, STEEL, 6)
	# Zwei Flaschen und ein Vogelbuch auf dem Deckel
	for i in 2:
		c.cyl(Vector3(-0.06 + i * 0.09, 0.883, 0.80), Vector3(-0.06 + i * 0.09, 1.00, 0.80), 0.026, 0.026, Color(0.30, 0.50, 0.30) if i == 0 else ORANGE, 10)
		c.cyl(Vector3(-0.06 + i * 0.09, 1.00, 0.80), Vector3(-0.06 + i * 0.09, 1.045, 0.80), 0.012, 0.012, CREAM, 8)
	c.bevel(Vector3(0.01, 0.897, 0.98), Vector3(0.13, 0.026, 0.18), 0.006, RED)
	c.box(Vector3(0.01, 0.912, 0.98), Vector3(0.09, 0.003, 0.06), CREAM)
	# Hut an der Rückenlehne, gefaltete Decken hinten
	c.cyl(Vector3(0.57, 1.50, 0.30), Vector3(0.57, 1.51, 0.305), 0.150, 0.145, TAN, 18)
	c.cyl(Vector3(0.57, 1.51, 0.305), Vector3(0.57, 1.595, 0.31), 0.085, 0.070, TAN.lightened(0.05), 14)
	c.cyl(Vector3(0.57, 1.512, 0.305), Vector3(0.57, 1.535, 0.306), 0.088, 0.086, RUST, 14)
	for i in 4:
		c.bevel(Vector3(0.44, 0.755 + i * 0.055, 2.14), Vector3(0.46, 0.052, 0.26), 0.018, [RED, CREAM, BLUE, ORANGE][i])
	c.bevel(Vector3(-0.46, 0.84, 2.13), Vector3(0.42, 0.24, 0.26), 0.020, Color(0.62, 0.46, 0.26))
	for sx: float in [-1.0, 1.0]:
		c.box(Vector3(-0.46 + sx * 0.12, 0.84, 1.996), Vector3(0.03, 0.245, 0.008), LEATHER)
	# Sicherheitslampe am Gestänge
	t.cyl(Vector3(0, TOP - 0.02, 1.30), Vector3(0, TOP - 0.10, 1.30), 0.004, 0.004, BLACK, 4)
	_k("chrome").cyl(Vector3(0, TOP - 0.10, 1.30), Vector3(0, TOP - 0.13, 1.30), 0.030, 0.045, CHROME, 12)
	_lens("dash").cyl(Vector3(0, TOP - 0.13, 1.30), Vector3(0, TOP - 0.21, 1.30), 0.036, 0.036, Color(1.0, 0.85, 0.55), 12)
	_k("chrome").cyl(Vector3(0, TOP - 0.21, 1.30), Vector3(0, TOP - 0.23, 1.30), 0.045, 0.045, CHROME, 12)


## Halbe Tür für den Beifahrer, dahinter die Pforte zu den Sitzreihen
func _doors() -> Array[Dictionary]:
	var f := _side_door(1.0, PackedVector2Array([Vector2(-0.6, 0.2), Vector2(0.2, 0.2), Vector2(0.2, 0.65), Vector2(-0.6, 0.65)]), PackedVector2Array(), 0.755, 1.15)
	var g := _side_door(1.0, PackedVector2Array([Vector2(0.5, 0.56), Vector2(0.92, 0.56), Vector2(0.92, 1.13), Vector2(0.5, 1.13)]), PackedVector2Array([Vector2(0.5, 1.13), Vector2(0.92, 1.13), Vector2(0.92, 1.46), Vector2(0.5, 1.46)]), 0.765, 1.35)
	g["bare"] = true
	return [f, g]
