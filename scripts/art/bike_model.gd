class_name BikeModel
extends VehicleModel
## Das Motorrad: Enduro mit luftgekühltem Einzylinder, Speichenrädern, Gepäcktaschen und Fahrer mit Helm.
## Gabel, Lenker und Vorderrad drehen um die geneigte Lenkachse, die Schwinge folgt dem Hinterrad.

const HUB_F := Vector3(0, 0, -0.74)
const HUB_R := Vector3(0, 0, 0.72)
const RAKE := 0.47                              ## Neigung der Gabel
const AXIS := Vector3(0, 0.8916, 0.4529)        ## Lenkachse von der Radnabe nach oben
const PIVOT := Vector3(0, 0.10, 0.17)           ## Drehpunkt der Schwinge
const BAR := Vector3(0.36, 0.98, -0.34)         ## rechter Griff in Ruhe
const PEG := Vector3(0.21, 0.02, 0.04)

var _lower := Node3D.new()                      ## Tauchrohre federn mit dem Rad
var _swingarm := Node3D.new()
var _shock := Node3D.new()
var _grips: Dictionary = {}                     ## Handschützer und Spiegel je Seite


func _build() -> void:
	paint = Color(0.78, 0.17, 0.13)
	paint_d = Color(0.46, 0.08, 0.07)
	seat_col = Color(0.20, 0.17, 0.15)
	_steer_turn = 1.0
	_frame()
	_engine()
	_tank()
	_tail()
	_bags()
	_fork()
	_arm()


func own_parts(loose: Dictionary) -> void:
	for n: String in _grips:
		var k := int(loose.get(n, 0))
		(_grips[n] as Node3D).visible = k < 2
		(_grips[n] as Node3D).rotation = Vector3(0.9, 0, 0.25 if n == "mirror_l" else -0.25) if k == 1 else Vector3.ZERO


func scrap(n: String) -> Node3D:
	var x := (_grips[n] as Node3D).duplicate() as Node3D
	x.visible = true
	x.position = Vector3.ZERO
	return x


## Lenkung um die geneigte Achse durch die Radnabe
func turn(steer: float) -> void:
	steering.basis = Basis(AXIS, -steer)


func wheel_pose(_rest: Vector3, comp: float, steer: float, front_wheel: bool) -> Transform3D:
	if front_wheel:
		return Transform3D(Basis(AXIS, -steer), HUB_F + AXIS * comp / AXIS.y)
	return Transform3D(Basis.IDENTITY, HUB_R + Vector3(0, comp, 0))


func animate(lf: float, rf: float, lr: float, rr: float, _accel: Vector3, _t: float) -> void:
	var f := (lf + rf) * 0.5
	var r := (lr + rr) * 0.5
	_lower.position = AXIS * f / AXIS.y
	var d := HUB_R + Vector3(0, r, 0) - PIVOT
	_swingarm.rotation.x = -atan2(d.y, d.z)
	# Federbein zwischen Rahmen und Schwinge
	var top := Vector3(0, 0.50, 0.30)
	var low := PIVOT + Basis(Vector3.RIGHT, _swingarm.rotation.x) * Vector3(0, 0.03, 0.24)
	_shock.position = low
	var s := top - low
	_shock.rotation.x = atan2(s.z, s.y)
	_shock.scale.y = s.length() / 0.40


func _frame() -> void:
	var t := _k("trim")
	var m := _k("metal")
	var g := Color(0.17, 0.17, 0.18)
	var head := HUB_F + AXIS * 0.74
	# Lenkkopf, Oberrohr, Unterzüge, Heckrahmen
	t.cyl(head - AXIS * 0.10, head + AXIS * 0.09, 0.040, 0.040, g, 12)
	t.tube([head, Vector3(0, 0.62, -0.10), Vector3(0, 0.52, 0.24)] as Array[Vector3], 0.026, g, 9)
	for sx: float in [-1.0, 1.0]:
		t.tube([head - AXIS * 0.07, Vector3(sx * 0.07, 0.16, -0.27), Vector3(sx * 0.11, -0.05, -0.18), Vector3(sx * 0.11, -0.05, 0.14), Vector3(sx * 0.10, 0.12, 0.20), Vector3(sx * 0.09, 0.52, 0.24)] as Array[Vector3], 0.017, g, 8)
		t.tube([Vector3(sx * 0.09, 0.52, 0.22), Vector3(sx * 0.10, 0.60, 0.92)] as Array[Vector3], 0.014, g, 8)
		t.tube([Vector3(sx * 0.10, 0.22, 0.21), Vector3(sx * 0.10, 0.56, 0.62)] as Array[Vector3], 0.012, g, 7)
		# Fußrasten mit Zacken
		m.cyl(Vector3(sx * 0.12, PEG.y, PEG.z), Vector3(sx * 0.27, PEG.y, PEG.z), 0.013, 0.013, STEEL.darkened(0.2), 8)
		m.box(Vector3(sx * 0.215, PEG.y + 0.008, PEG.z), Vector3(0.11, 0.018, 0.052), STEEL.darkened(0.3))
		for i in 5:
			m.box(Vector3(sx * (0.175 + i * 0.020), PEG.y + 0.020, PEG.z), Vector3(0.006, 0.010, 0.050), STEEL)
		m.cyl(Vector3(sx * 0.10, 0.16, 0.42), Vector3(sx * 0.22, 0.16, 0.44), 0.010, 0.012, BLACK, 7)
	# Motorschutz aus Lochblech
	m.hexa([Vector3(-0.12, 0.10, -0.31), Vector3(0.12, 0.10, -0.31), Vector3(0.12, 0.11, -0.295), Vector3(-0.12, 0.11, -0.295),
		Vector3(-0.13, -0.085, -0.18), Vector3(0.13, -0.085, -0.18), Vector3(0.13, -0.068, -0.17), Vector3(-0.13, -0.068, -0.17)] as Array[Vector3], STEEL)
	m.box(Vector3(0, -0.077, -0.01), Vector3(0.26, 0.012, 0.36), STEEL)
	# Seitenständer, Schalt- und Bremshebel
	m.cyl(Vector3(-0.13, -0.03, 0.10), Vector3(-0.17, -0.02, 0.38), 0.011, 0.009, STEEL.darkened(0.2), 7)
	m.tube([Vector3(-0.14, 0.03, -0.03), Vector3(-0.16, 0.05, -0.12)] as Array[Vector3], 0.007, STEEL, 6)
	t.cyl(Vector3(-0.15, 0.05, -0.12), Vector3(-0.20, 0.05, -0.12), 0.011, 0.011, BLACK, 7)
	m.tube([Vector3(0.14, 0.02, 0.00), Vector3(0.17, 0.02, -0.14)] as Array[Vector3], 0.007, STEEL, 6)
	m.box(Vector3(0.18, 0.025, -0.14), Vector3(0.045, 0.010, 0.030), STEEL)


## Einzylinder: Gehäuse, zwölf Kühlrippen, Kopf, Vergaser, Krümmer
func _engine() -> void:
	var t := _k("trim")
	var m := _k("metal")
	var c := _k("chrome")
	var alu := STEEL.darkened(0.10)
	_solid()
	m.bevel(Vector3(0, 0.08, 0.00), Vector3(0.23, 0.22, 0.34), 0.040, alu.darkened(0.1))
	m.cyl(Vector3(-0.145, 0.09, 0.02), Vector3(0.145, 0.09, 0.02), 0.115, 0.115, alu, 20)
	for sx: float in [-1.0, 1.0]:
		m.cyl(Vector3(sx * 0.145, 0.09, 0.02), Vector3(sx * 0.160, 0.09, 0.02), 0.105, 0.085, alu.lightened(0.1), 20)
		m.cyl(Vector3(sx * 0.115, 0.07, -0.11), Vector3(sx * 0.140, 0.07, -0.11), 0.065, 0.060, alu, 16)
		for i in 6:
			var a := TAU * i / 6.0
			c.cyl(Vector3(sx * 0.150, 0.09 + sin(a) * 0.096, 0.02 + cos(a) * 0.096), Vector3(sx * 0.158, 0.09 + sin(a) * 0.096, 0.02 + cos(a) * 0.096), 0.008, 0.008, CHROME, 6)
	# Zylinder leicht nach vorn geneigt
	var b := Basis(Vector3.RIGHT, -0.22)
	var o := Vector3(0, 0.17, -0.05)
	t.box(o + b * Vector3(0, 0.12, 0), Vector3(0.125, 0.24, 0.135), BLACK, Vector3(-0.22, 0, 0))
	for i in 12:
		var w := 0.205 if i < 8 else 0.185
		m.box(o + b * Vector3(0, 0.022 + i * 0.0205, 0), Vector3(w, 0.0085, w * 1.02), alu if i < 8 else alu.lightened(0.1), Vector3(-0.22, 0, 0))
	m.bevel(o + b * Vector3(0, 0.285, 0), Vector3(0.135, 0.055, 0.160), 0.018, alu.lightened(0.08))
	t.tube([o + b * Vector3(0.09, 0.22, -0.02), o + b * Vector3(0.14, 0.26, 0.02), Vector3(0.05, 0.52, 0.06)] as Array[Vector3], 0.006, BLACK, 5)
	_solid_end(Vector3(0, 0.15, 0), 0.10)
	# Vergaser und Luftfilterkasten
	m.cyl(Vector3(0.0, 0.34, 0.03), Vector3(0.0, 0.33, 0.14), 0.034, 0.034, alu, 10)
	t.bevel(Vector3(0, 0.36, 0.23), Vector3(0.17, 0.22, 0.17), 0.03, BLACK.lightened(0.03))
	# Krümmer schwingt um den Motor, Topf rechts hinten mit Hitzeblech
	c.tube([o + b * Vector3(0.02, 0.21, -0.09), Vector3(0.05, 0.36, -0.29), Vector3(0.10, 0.12, -0.31), Vector3(0.155, 0.00, -0.16), Vector3(0.165, 0.06, 0.18), Vector3(0.165, 0.24, 0.40)] as Array[Vector3], 0.021, CHROME.darkened(0.1), 10)
	c.cyl(Vector3(0.165, 0.24, 0.40), Vector3(0.175, 0.36, 0.84), 0.046, 0.052, CHROME.darkened(0.15), 14, BLACK)
	t.hexa([Vector3(0.222, 0.27, 0.44), Vector3(0.230, 0.27, 0.44), Vector3(0.236, 0.36, 0.76), Vector3(0.228, 0.36, 0.76),
		Vector3(0.212, 0.325, 0.44), Vector3(0.220, 0.325, 0.44), Vector3(0.226, 0.415, 0.76), Vector3(0.218, 0.415, 0.76)] as Array[Vector3], BLACK)


func _tank() -> void:
	var p := _k("paint")
	var c := _k("cloth")
	# Tropfentank aus Querschnitten: [z, Mitte y, halbe Breite, halbe Höhe]
	var rings: Array = [[-0.40, 0.735, 0.055, 0.050], [-0.35, 0.735, 0.115, 0.090], [-0.24, 0.735, 0.150, 0.115], [-0.10, 0.725, 0.150, 0.112], [0.04, 0.700, 0.118, 0.092], [0.12, 0.670, 0.080, 0.062]]
	var n := 14
	for i in rings.size() - 1:
		for s in n:
			var q: Array[Vector3] = []
			for e: Array in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
				var r: Array = rings[e[0]]
				var a := TAU * float(e[1]) / n
				var y := sin(a)
				q.append(Vector3(cos(a) * float(r[2]), float(r[1]) + (y if y > 0.0 else y * 0.75) * float(r[3]), r[0]))
			var m := (q[0] + q[2]) * 0.5
			var side := absf(m.x) > 0.095 and i in [1, 2, 3]
			p.quad_n(q[0], q[1], q[2], q[3], CREAM if side and m.y > 0.70 and m.y < 0.76 else paint, m - Vector3(0, 0.725, m.z))
	for q: Array in [[0, -1.0], [5, 1.0]]:
		var r: Array = rings[q[0]]
		for s in n:
			var a := TAU * s / n
			var b := TAU * (s + 1) / n
			p.tri_n(Vector3(0, r[1], r[0]), Vector3(cos(a) * float(r[2]), float(r[1]) + (sin(a) if sin(a) > 0.0 else sin(a) * 0.75) * float(r[3]), r[0]),
				Vector3(cos(b) * float(r[2]), float(r[1]) + (sin(b) if sin(b) > 0.0 else sin(b) * 0.75) * float(r[3]), r[0]), paint, Vector3(0, 0, q[1]))
	_k("chrome").cyl(Vector3(0, 0.835, -0.20), Vector3(0, 0.862, -0.20), 0.036, 0.032, CHROME, 16)
	for sx: float in [-1.0, 1.0]:
		_side_text("SWALA", Vector3(sx * 0.151, 0.728, -0.17), 0.0062, paint_d, sx)
		c.bevel(Vector3(sx * 0.128, 0.690, 0.01), Vector3(0.030, 0.085, 0.13), 0.010, BLACK)
	# Tankrucksack mit Kartenfach
	c.bevel(Vector3(0, 0.872, -0.075), Vector3(0.18, 0.085, 0.19), 0.022, Color(0.34, 0.32, 0.22))
	c.box(Vector3(0, 0.917, -0.075), Vector3(0.14, 0.004, 0.145), CREAM)
	for q: Array in [[Vector3(-0.02, 0.920, -0.08), Vector3(0.008, 0.002, 0.11), BLUE, 0.5], [Vector3(0.02, 0.920, -0.07), Vector3(0.09, 0.002, 0.006), RED, 0.3]]:
		c.box(q[0], q[1], q[2], Vector3(0, q[3], 0))


## Sitzbank, Kotflügel, Rücklicht, Gepäckbrücke
func _tail() -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("cloth")
	var pr: Array = [[0.06, 0.585, 0.660, 0.095], [0.16, 0.560, 0.635, 0.120], [0.30, 0.565, 0.645, 0.135], [0.42, 0.585, 0.680, 0.135], [0.64, 0.600, 0.695, 0.125], [0.72, 0.615, 0.685, 0.095]]
	for i in pr.size() - 1:
		var a: Array = pr[i]
		var b: Array = pr[i + 1]
		var za: float = a[0]
		var zb: float = b[0]
		c.hexa([Vector3(-a[3], a[1], za), Vector3(a[3], a[1], za), Vector3(b[3], b[1], zb), Vector3(-b[3], b[1], zb),
			Vector3(-a[3] * 0.80, a[2], za), Vector3(a[3] * 0.80, a[2], za), Vector3(b[3] * 0.80, b[2], zb), Vector3(-b[3] * 0.80, b[2], zb)] as Array[Vector3], seat_col.lightened(0.04 * (i % 2)))
	for sx: float in [-1.0, 1.0]:
		c.box(Vector3(sx * 0.125, 0.600, 0.38), Vector3(0.012, 0.014, 0.58), CREAM.darkened(0.2))
		# Startnummerntafel
		p.hexa([Vector3(sx * 0.130, 0.33, 0.26), Vector3(sx * 0.137, 0.33, 0.26), Vector3(sx * 0.137, 0.42, 0.54), Vector3(sx * 0.130, 0.42, 0.54),
			Vector3(sx * 0.125, 0.55, 0.22), Vector3(sx * 0.132, 0.55, 0.22), Vector3(sx * 0.132, 0.57, 0.56), Vector3(sx * 0.125, 0.57, 0.56)] as Array[Vector3], CREAM)
		_side_text("60", Vector3(sx * 0.1385, 0.480, 0.38), 0.0185, paint_d, sx)
	# Hinterer Kotflügel, gebogen
	var last := Vector3(0, 0.52, 0.34)
	for q: Vector3 in [Vector3(0, 0.555, 0.60), Vector3(0, 0.565, 0.86), Vector3(0, 0.515, 1.02), Vector3(0, 0.425, 1.12)]:
		for s: float in [-1.0, 1.0]:
			p.quad_n(last + Vector3(-0.075, -0.02, 0), last + Vector3(0, 0.012, 0), q + Vector3(0, 0.012, 0), q + Vector3(-0.075, -0.02, 0), paint, Vector3(-0.3, 1, 0.2) * s)
			p.quad_n(last + Vector3(0.075, -0.02, 0), last + Vector3(0, 0.012, 0), q + Vector3(0, 0.012, 0), q + Vector3(0.075, -0.02, 0), paint, Vector3(0.3, 1, 0.2) * s)
		last = q
	t.bevel(Vector3(0, 0.475, 1.105), Vector3(0.11, 0.085, 0.05), 0.012, BLACK)
	_lens("tail").bevel(Vector3(0, 0.480, 1.132), Vector3(0.092, 0.062, 0.018), 0.008, TAIL)
	_k("paint").box(Vector3(0, 0.365, 1.140), Vector3(0.20, 0.115, 0.008), CREAM, Vector3(-0.2, 0, 0))
	var pk := _k("trim")
	pk.xf = Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.365, 1.1455))
	_text(pk, "HA", Vector3(0, 0.026, 0), 0.0105, BLACK, false)
	_text(pk, "060", Vector3(0, -0.026, 0), 0.0105, BLACK, false)
	pk.xf = _xf
	for sx: float in [-1.0, 1.0]:
		t.cyl(Vector3(sx * 0.05, 0.50, 1.07), Vector3(sx * 0.15, 0.50, 1.08), 0.007, 0.007, BLACK, 5)
		_lens("amber").cyl(Vector3(sx * 0.16, 0.50, 1.055), Vector3(sx * 0.16, 0.50, 1.11), 0.026, 0.022, AMBER, 12)
		t.tube([Vector3(sx * 0.10, 0.60, 0.66), Vector3(sx * 0.13, 0.655, 0.70), Vector3(sx * 0.13, 0.655, 1.06), Vector3(0, 0.655, 1.09)] as Array[Vector3], 0.010, BLACK, 7)
	for i in 5:
		t.box(Vector3(0, 0.655, 0.72 + i * 0.085), Vector3(0.26, 0.010, 0.022), BLACK)


## Gepäcktaschen aus Segeltuch und Leder, Schlafrolle quer
func _bags() -> void:
	var c := _k("cloth")
	var m := _k("metal")
	var tuch := Color(0.52, 0.45, 0.30)
	for sx: float in [-1.0, 1.0]:
		var o := Vector3(sx * 0.255, 0.44, 0.82) if sx < 0.0 else Vector3(0.285, 0.44, 0.84)
		c.bevel(o, Vector3(0.13, 0.27, 0.32), 0.022, tuch)
		c.bevel(o + Vector3(sx * 0.008, 0.085, 0), Vector3(0.135, 0.12, 0.335), 0.018, LEATHER)
		for z: float in [-0.085, 0.085]:
			c.box(o + Vector3(sx * 0.075, 0.00, z), Vector3(0.008, 0.21, 0.026), LEATHER.darkened(0.25))
			m.ring(o + Vector3(sx * 0.082, -0.010, z), Vector3.RIGHT, 0.017, 0.004, CHROME, 8, 4)
		c.bevel(o + Vector3(sx * 0.055, -0.065, 0), Vector3(0.05, 0.12, 0.18), 0.012, tuch.lightened(0.08))
		c.box(o + Vector3(-sx * 0.04, 0.155, 0), Vector3(0.18, 0.012, 0.07), LEATHER.darkened(0.2))


## Alles, was sich mit dem Lenker dreht. Der Nullpunkt ist die Radnabe.
func _fork() -> void:
	steering.position = HUB_F
	add_child(steering)
	var t := _kit()
	var m := _kit()
	var p := _kit()
	var c := _kit()
	var h := _lens_node("head")
	var am := _lens_node("amber")
	for sx: float in [-1.0, 1.0]:
		var o := Vector3(sx * 0.095, 0, 0)
		m.cyl(o + AXIS * 0.40, o + AXIS * 0.84, 0.021, 0.021, CHROME, 12)
		# Faltenbälge
		for i in 7:
			t.cyl(o + AXIS * (0.42 + i * 0.022), o + AXIS * (0.436 + i * 0.022), 0.034, 0.028, BLACK, 12)
		# Lenker: Riser, Rohr, Griffe, Hebel, Handschützer, Spiegel
		var top := AXIS * 0.86
		var g := BAR * Vector3(sx, 1, 1) - HUB_F
		m.tube([top + Vector3(sx * 0.04, 0.03, 0.0), top + Vector3(sx * 0.10, 0.09, 0.0), g - Vector3(sx * 0.13, 0, 0.02), g + Vector3(sx * 0.04, 0, 0.012)] as Array[Vector3], 0.012, CHROME, 9)
		t.cyl(g - Vector3(sx * 0.075, 0, 0.014), g + Vector3(sx * 0.045, 0, 0.012), 0.018, 0.018, BLACK, 10)
		t.cyl(g + Vector3(sx * 0.045, 0, 0.012), g + Vector3(sx * 0.052, 0, 0.013), 0.022, 0.020, BLACK, 10)
		t.box(g - Vector3(sx * 0.10, 0, 0.018), Vector3(0.035, 0.036, 0.040), BLACK)
		m.tube([g + Vector3(-sx * 0.10, 0.0, -0.035), g + Vector3(-sx * 0.05, -0.004, -0.065), g + Vector3(sx * 0.045, -0.008, -0.055)] as Array[Vector3], 0.005, CHROME, 6)
		var gp := _kit()
		var gt := _kit()
		var gm := _kit()
		gp.hexa([g + Vector3(-sx * 0.09, -0.045, -0.085), g + Vector3(sx * 0.06, -0.050, -0.065), g + Vector3(sx * 0.06, -0.050, -0.058), g + Vector3(-sx * 0.09, -0.045, -0.078),
			g + Vector3(-sx * 0.07, 0.050, -0.090), g + Vector3(sx * 0.055, 0.040, -0.070), g + Vector3(sx * 0.055, 0.040, -0.063), g + Vector3(-sx * 0.07, 0.050, -0.083)] as Array[Vector3], CREAM)
		gt.tube([g - Vector3(sx * 0.10, -0.01, 0.018), g + Vector3(-sx * 0.05, 0.15, -0.02), g + Vector3(0, 0.18, -0.02)] as Array[Vector3], 0.005, BLACK, 5)
		gt.cyl(g + Vector3(sx * 0.012, 0.20, -0.028), g + Vector3(sx * 0.012, 0.20, -0.010), 0.052, 0.054, BLACK, 16)
		gm.cyl(g + Vector3(sx * 0.012, 0.20, -0.010), g + Vector3(sx * 0.012, 0.20, -0.007), 0.047, 0.047, Color(0.75, 0.85, 0.92), 16)
		# Handschützer und Spiegel sind das Erste, was ein Sturz kostet
		var grip := Node3D.new()
		grip.position = g
		for q: Array in [[gp, "paint"], [gt, "trim"], [gm, "chrome"]]:
			var mi := _mesh(q[0], mat(q[1]))
			mi.position = -g
			grip.add_child(mi)
		steering.add_child(grip)
		var side := "mirror_l" if sx < 0.0 else "mirror_r"
		_grips[side] = grip
		_tags[side] = {"r": {}, "at": HUB_F + g + Vector3(0, 0.1, 0), "size": Vector3(0.2, 0.3, 0.15), "hinge": Vector3.ZERO, "turn": Vector3.ZERO}
		t.cyl(AXIS * 0.72 + Vector3(sx * 0.09, 0, -0.03), AXIS * 0.72 + Vector3(sx * 0.17, 0, -0.04), 0.007, 0.007, BLACK, 5)
		am.cyl(AXIS * 0.72 + Vector3(sx * 0.18, 0, -0.065), AXIS * 0.72 + Vector3(sx * 0.18, 0, -0.015), 0.022, 0.026, AMBER, 12)
	for s: float in [0.60, 0.80]:
		t.box(AXIS * s, Vector3(0.25, 0.028, 0.075), BLACK.lightened(0.06), Vector3(RAKE, 0, 0))
	m.cyl(AXIS * 0.81, AXIS * 0.835, 0.024, 0.020, CHROME, 6)
	# Lampenmaske mit rundem Scheinwerfer
	var l := AXIS * 0.70 + Vector3(0, 0.01, -0.095)
	p.hexa([l + Vector3(-0.115, -0.11, 0.035), l + Vector3(0.115, -0.11, 0.035), l + Vector3(0.115, -0.11, 0.055), l + Vector3(-0.115, -0.11, 0.055),
		l + Vector3(-0.100, 0.17, 0.030), l + Vector3(0.100, 0.17, 0.030), l + Vector3(0.100, 0.17, 0.045), l + Vector3(-0.100, 0.17, 0.045)] as Array[Vector3], paint)
	_text(p, "60", l + Vector3(0, 0.125, 0.028), 0.0095, CREAM, true)
	t.cyl(l + Vector3(0, 0, 0.04), l + Vector3(0, 0, -0.035), 0.060, 0.086, BLACK, 18)
	m.ring(l + Vector3(0, 0, -0.037), Vector3.BACK, 0.084, 0.008, CHROME, 20)
	h.cyl(l + Vector3(0, 0, -0.030), l + Vector3(0, 0, -0.048), 0.079, 0.060, LENS, 18)
	h.cyl(l + Vector3(0, 0, -0.048), l + Vector3(0, 0, -0.056), 0.060, 0.025, LENS, 18)
	# Hoher Kotflügel wie bei einer Enduro
	var last := Vector3(0, 0.46, 0.30)
	for q: Vector3 in [Vector3(0, 0.485, 0.12), Vector3(0, 0.485, -0.10), Vector3(0, 0.455, -0.30), Vector3(0, 0.400, -0.42)]:
		for s: float in [-1.0, 1.0]:
			for sx: float in [-1.0, 1.0]:
				p.quad_n(last + Vector3(sx * 0.068, -0.022, 0), last + Vector3(0, 0.010, 0), q + Vector3(0, 0.010, 0), q + Vector3(sx * 0.068, -0.022, 0), paint, Vector3(sx * 0.3, 1, 0) * s)
		last = q
	# Instrumente: Tacho und Drehzahl, darunter Tankanzeige
	var tilt := 0.75
	var ib := Basis(Vector3.RIGHT, -tilt)
	var at := AXIS * 0.90 + Vector3(0, 0.055, -0.045)
	t.bevel(at - ib * Vector3(0, 0, 0.03), Vector3(0.21, 0.115, 0.040), 0.010, BLACK)
	var face := _kit()
	var ink := _kit()
	for q: Array in [["speed", -0.052, 0.045, 16], ["rev", 0.052, 0.045, 10], ["fuel", 0.0, 0.014, 4]]:
		var r: float = q[2]
		var o := at + ib * Vector3(q[1], 0.0 if r > 0.02 else -0.044, 0.0)
		m.ring(o + ib * Vector3(0, 0, 0.010), ib * Vector3.BACK, r * 1.05, r * 0.09, CHROME, 22, 5)
		face.cyl(o - ib * Vector3(0, 0, 0.004), o + ib * Vector3(0, 0, 0.008), r, r, Color(0.93, 0.88, 0.74), 22)
		var n: int = q[3]
		var span := 135.0 if r > 0.02 else 70.0
		for i in n + 1:
			var a := deg_to_rad(-span) + deg_to_rad(span * 2.0) * i / n
			var tick := Transform3D(ib * Basis(Vector3.BACK, -a), o + ib * Vector3(sin(a) * r * 0.84, cos(a) * r * 0.84, 0.0088))
			ink.xf = tick
			ink.box(Vector3.ZERO, Vector3(r * 0.06, r * (0.24 if i % 2 == 0 else 0.14), 0.001), BLACK if not (q[0] == "rev" and i > 8) else RED)
		ink.xf = Transform3D.IDENTITY
		var needle := Node3D.new()
		needle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var hub := Node3D.new()
		hub.transform = Transform3D(ib, o + ib * Vector3(0, 0, 0.0105))
		var k := _kit()
		k.box(Vector3(0, r * 0.33, 0), Vector3(r * 0.08, r * 0.92, 0.0012), Color(0.85, 0.24, 0.10))
		k.cyl(Vector3(0, 0, -0.001), Vector3(0, 0, 0.0015), r * 0.13, r * 0.13, BLACK, 10)
		needle.add_child(_mesh(k, mat("cloth")))
		hub.add_child(needle)
		steering.add_child(hub)
		_needles[q[0]] = needle
	steering.add_child(_mesh(face, _glow.dash))
	steering.add_child(_mesh(ink, mat("cloth")))
	# Glücksbringer: Perlenband am Lenker
	for i in 9:
		var a := PI * i / 8.0
		c.blob(AXIS * 0.86 + Vector3(-0.075 + 0.012 * sin(a * 2.0), 0.075 - 0.052 * sin(a) * 1.0 - 0.004 * i, 0.012 + 0.006 * cos(a)), Vector3.ONE * 0.0075, [RED, CREAM, BLUE, ORANGE][i % 4], 6, 4, 0.0)
	# Züge
	t.tube([BAR * Vector3(-1, 1, 1) - HUB_F + Vector3(0.10, 0, -0.03), AXIS * 0.80 + Vector3(-0.07, 0.05, -0.10), AXIS * 0.55 + Vector3(-0.06, 0, -0.05)] as Array[Vector3], 0.005, BLACK, 5)
	t.tube([BAR - HUB_F + Vector3(-0.10, 0, -0.03), AXIS * 0.80 + Vector3(0.07, 0.05, -0.10), AXIS * 0.45 + Vector3(0.10, 0, -0.03)] as Array[Vector3], 0.005, BLACK, 5)
	for q: Array in [[t, "trim"], [m, "chrome"], [p, "paint"], [c, "cloth"]]:
		steering.add_child(_mesh(q[0], mat(q[1])))
	steering.add_child(_mesh(h, _glow.head))
	steering.add_child(_mesh(am, _glow.amber))
	# Tauchrohre mit Bremssattel und Schutzblechstreben
	var lt := _kit()
	var lm := _kit()
	for sx: float in [-1.0, 1.0]:
		var o := Vector3(sx * 0.095, 0, 0)
		lm.cyl(o - AXIS * 0.03, o + AXIS * 0.42, 0.031, 0.029, STEEL, 12)
		lm.cyl(o + Vector3(-sx * 0.035, 0, 0), o + Vector3(sx * 0.035, 0, 0), 0.032, 0.030, STEEL.darkened(0.15), 12)
	lt.bevel(Vector3(-0.068, 0.030, 0.095), Vector3(0.050, 0.060, 0.080), 0.010, BLACK)
	_lower.add_child(_mesh(lt, mat("trim")))
	_lower.add_child(_mesh(lm, mat("metal")))
	_lower.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	steering.add_child(_lower)


func _lens_node(_kind: String) -> MeshKit:
	return _kit()


## Schwinge mit Kette, Kettenblatt und Federbein
func _arm() -> void:
	_swingarm.position = PIVOT
	_swingarm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var l := (HUB_R - PIVOT).length()
	var m := _kit()
	var t := _kit()
	for sx: float in [-1.0, 1.0]:
		m.hexa([Vector3(sx * 0.070, -0.028, 0), Vector3(sx * 0.105, -0.028, 0), Vector3(sx * 0.105, -0.020, l + 0.05), Vector3(sx * 0.072, -0.020, l + 0.05),
			Vector3(sx * 0.070, 0.028, 0), Vector3(sx * 0.105, 0.028, 0), Vector3(sx * 0.105, 0.020, l + 0.05), Vector3(sx * 0.072, 0.020, l + 0.05)] as Array[Vector3], STEEL)
		m.cyl(Vector3(sx * 0.104, 0, l), Vector3(sx * 0.120, 0, l), 0.018, 0.018, CHROME, 6)
	m.cyl(Vector3(-0.10, 0, 0), Vector3(0.10, 0, 0), 0.030, 0.030, STEEL.darkened(0.3), 12)
	m.box(Vector3(0, 0.0, 0.15), Vector3(0.15, 0.040, 0.05), STEEL)
	# Kettenrad und Kette links, Glied für Glied
	var x := -0.062
	m.cyl(Vector3(x - 0.004, 0, l), Vector3(x + 0.004, 0, l), 0.098, 0.098, STEEL.darkened(0.15), 26)
	for i in 26:
		var a := TAU * i / 26.0
		m.box(Vector3(x, sin(a) * 0.102, l + cos(a) * 0.102), Vector3(0.007, 0.012, 0.010), STEEL.darkened(0.15), Vector3(-a, 0, 0))
	var n := 22
	for s: float in [-1.0, 1.0]:
		for i in n:
			var f := (i + 0.5) / n
			var y := lerpf(0.036, 0.102, f) * s - (0.014 * sin(f * PI) if s < 0.0 else 0.0)
			t.box(Vector3(x, y, lerpf(-0.03, l, f)), Vector3(0.012 if i % 2 == 0 else 0.007, 0.012, l / n * 0.96), BLACK.lightened(0.12), Vector3(-0.115 * s, 0, 0))
	t.hexa([Vector3(x - 0.025, 0.055, 0.06), Vector3(x + 0.02, 0.055, 0.06), Vector3(x + 0.02, 0.115, l - 0.02), Vector3(x - 0.025, 0.115, l - 0.02),
		Vector3(x - 0.025, 0.063, 0.06), Vector3(x + 0.02, 0.063, 0.06), Vector3(x + 0.02, 0.123, l - 0.02), Vector3(x - 0.025, 0.123, l - 0.02)] as Array[Vector3], BLACK)
	_swingarm.add_child(_mesh(m, mat("metal")))
	_swingarm.add_child(_mesh(t, mat("trim")))
	add_child(_swingarm)
	var sm := _kit()
	var st := _kit()
	sm.cyl(Vector3.ZERO, Vector3(0, 0.40, 0), 0.016, 0.016, CHROME, 8)
	sm.cyl(Vector3(0, 0.20, 0), Vector3(0, 0.38, 0), 0.027, 0.027, STEEL.darkened(0.2), 10)
	for i in 9:
		st.ring(Vector3(0, 0.05 + i * 0.033, 0), Vector3(0.08, 1, 0), 0.040, 0.0075, YELLOW_SPRING, 12, 5)
	_shock.add_child(_mesh(sm, mat("chrome")))
	_shock.add_child(_mesh(st, mat("paint")))
	_shock.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_shock)


const YELLOW_SPRING := Color(0.95, 0.74, 0.22)


## Der Fahrer hält den Lenker und steht mit den Füßen auf den Rasten.
func rider() -> Node3D:
	return Folk.ride(4, "", Vector3(0, 0.66, 0.20), 0.30, [BAR * Vector3(-1, 1, 1) + Vector3(0.015, 0.01, 0.02), BAR + Vector3(-0.015, 0.01, 0.02)], [PEG * Vector3(-1, 1, 1), PEG], paint)


## Mitfahrer dahinter, Hände an den Hüften des Fahrers
func passenger(sd: int, role := "") -> Node3D:
	return Folk.ride(sd, role, Vector3(0, 0.71, 0.53), 0.12, [Vector3(-0.15, 0.80, 0.24), Vector3(0.15, 0.80, 0.24)], [Vector3(-0.23, 0.17, 0.44), Vector3(0.23, 0.17, 0.44)], CREAM)
