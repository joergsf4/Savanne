class_name WindPump
extends Node3D
## Das Dorfprojekt: ein Tiefbrunnen mit Windrad, der mit jeder Lieferung wächst.

const STAGES := 4
const COST := 250            ## Münzen für Pumpe und Windrad

var stage := -1
var _mi: MeshInstance3D
var _wheel: MeshInstance3D
var _t := 0.0


func build(st: int) -> void:
	if st == stage:
		return
	stage = st
	if _mi != null:
		_mi.queue_free()
	if _wheel != null:
		_wheel.queue_free()
		_wheel = null
	var k := MeshKit.new()
	k.jitter = 0.02
	var brick := Color(0.68, 0.38, 0.26)
	var wood := Models.WOOD.lightened(0.08)
	if st < STAGES:
		# Baustelle: Pflöcke, Schnur und Aushub
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			var b := TAU * (i + 1.5) / 4.0
			var p := Vector3(cos(a), 0, sin(a)) * 2.5
			var q := Vector3(cos(b), 0, sin(b)) * 2.5
			k.cyl(p + Vector3(0, -0.2, 0), p + Vector3(0, 0.75, 0), 0.05, 0.04, wood, 5)
			k.cyl(p + Vector3(0, 0.62, 0), q + Vector3(0, 0.62, 0), 0.015, 0.015, Models.CREAM, 4)
		k.blob(Vector3(-1.3, 0.05, 1.2), Vector3(0.75, 0.42, 0.6), Color(0.62, 0.40, 0.26), 8, 5, 0.1, 5)
	if st == 0:
		k.cyl(Vector3(0, 0, 0), Vector3(0, 0.05, 0), 1.0, 0.9, Color(0.40, 0.25, 0.17), 10)
	if st == 1:
		for i in 14:
			k.box(Vector3(1.05 + 0.26 * (i % 3), 0.08 + 0.14 * (i / 6), -1.0 + 0.24 * ((i / 3) % 2) + 0.05 * (i % 2)), Vector3(0.24, 0.13, 0.2), brick.darkened(0.03 * (i % 4)))
	if st >= 1:
		var rows := 2 if st == 1 else 5
		for r in rows:
			for i in 14:
				if st == 1 and r == 1 and i > 8:
					continue
				var a := TAU * (i + 0.5 * (r % 2)) / 14.0
				k.box(Vector3(cos(a) * 1.05, 0.09 + r * 0.17, sin(a) * 1.05), Vector3(0.24, 0.16, 0.46), brick.darkened(0.035 * ((i * 5 + r * 3) % 4)), Vector3(0, -a, 0))
	if st >= 2:
		for i in 14:
			var a := TAU * i / 14.0
			k.box(Vector3(cos(a) * 1.05, 0.92, sin(a) * 1.05), Vector3(0.34, 0.08, 0.50), Color(0.78, 0.70, 0.60), Vector3(0, -a, 0))
		var full := st >= STAGES
		k.cyl(Vector3(0, 0.02, 0), Vector3(0, 0.72 if full else 0.10, 0), 0.95, 0.95, brick.darkened(0.5), 12, Color(0.20, 0.46, 0.55) if full else Color(0.15, 0.10, 0.08))
	if st >= 3:
		# Turm
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			k.cyl(Vector3(s.x * 1.45, -0.3, s.y * 1.45), Vector3(s.x * 0.22, 7.0, s.y * 0.22), 0.09, 0.06, wood, 6)
		for r in 4:
			var y := 1.5 + r * 1.45
			var w := lerpf(1.45, 0.22, (y + 0.3) / 7.3)
			var y2 := y + 1.45
			var w2 := lerpf(1.45, 0.22, (y2 + 0.3) / 7.3)
			for i in 4:
				var a := TAU * i / 4.0
				var bs := Basis(Vector3.UP, a)
				k.cyl(bs * Vector3(-w, y, w), bs * Vector3(w, y, w), 0.045, 0.045, wood.darkened(0.1), 5)
				if r < 3:
					k.cyl(bs * Vector3(-w, y, w), bs * Vector3(w2, y2, w2), 0.03, 0.03, wood.darkened(0.18), 4)
		for i in 4:
			k.box(Vector3(-0.33 + i * 0.22, 6.95, 0), Vector3(0.20, 0.07, 0.95), wood.lightened(0.05 * (i % 3)))
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			k.box(Vector3(s.x * 1.44, 0.02, s.y * 1.44), Vector3(0.34, 0.24, 0.34), Color(0.66, 0.61, 0.54))
		# Leiter an einem Turmbein
		for i in 14:
			var y := 0.55 + i * 0.44
			var w := lerpf(1.45, 0.22, (y + 0.3) / 7.3)
			k.cyl(Vector3(w - 0.02, y, -w - 0.15), Vector3(w - 0.02, y, -w + 0.15), 0.018, 0.018, wood.lightened(0.12), 4)
	if st >= STAGES:
		k.cyl(Vector3(0, 0.6, 0), Vector3(0, 7.1, 0), 0.035, 0.035, Models.STEEL, 6)
		k.cyl(Vector3(0, 1.15, 0), Vector3(0, 1.15, 0.75), 0.05, 0.05, Models.STEEL, 6)
		k.cyl(Vector3(0, 1.15, 0.75), Vector3(0, 0.98, 0.80), 0.05, 0.05, Models.STEEL, 6)
		k.cyl(Vector3(0, 7.25, -0.45), Vector3(0, 7.25, 1.9), 0.05, 0.04, Models.STEEL.darkened(0.2), 6)
		var vane := Color(0.80, 0.34, 0.20)
		k.hexa([Vector3(-0.02, 7.17, 1.65), Vector3(0.02, 7.17, 1.65), Vector3(0.02, 6.92, 2.65), Vector3(-0.02, 6.92, 2.65), Vector3(-0.02, 7.42, 1.65), Vector3(0.02, 7.42, 1.65), Vector3(0.02, 7.80, 2.65), Vector3(-0.02, 7.80, 2.65)] as Array[Vector3], vane)
		k.box(Vector3(0, 7.36, 2.30), Vector3(0.05, 0.16, 0.62), Models.CREAM)
		k.bevel(Vector3(0, 7.25, -0.22), Vector3(0.26, 0.28, 0.46), 0.04, Models.STEEL.darkened(0.1))
		# Tränke
		k.box(Vector3(2.35, 0.28, 0), Vector3(0.7, 0.5, 2.0), Color(0.70, 0.62, 0.52))
		for q: float in [-1.0, 1.0]:
			k.box(Vector3(2.35 + q * 0.33, 0.55, 0), Vector3(0.12, 0.06, 2.08), Color(0.78, 0.71, 0.61))
			k.box(Vector3(2.35, 0.55, q * 0.98), Vector3(0.78, 0.06, 0.12), Color(0.78, 0.71, 0.61))
		k.cyl(Vector3(0.9, 0.62, 0), Vector3(2.1, 0.66, 0), 0.035, 0.035, Models.STEEL, 5)
		k.cyl(Vector3(2.1, 0.66, 0), Vector3(2.16, 0.56, 0), 0.04, 0.04, Models.STEEL, 5)
		k.box(Vector3(2.35, 0.50, 0), Vector3(0.52, 0.07, 1.82), Color(0.22, 0.48, 0.56))
		var f := MeshKit.new()
		var blade := Color(0.86, 0.84, 0.78)
		for i in 12:
			var a := TAU * i / 12.0
			var bs := Basis(Vector3(0, 0, 1), a)
			f.quad_n(bs * Vector3(-0.10, 0.45, 0.05), bs * Vector3(0.10, 0.45, -0.05), bs * Vector3(0.24, 1.45, -0.10), bs * Vector3(-0.24, 1.45, 0.10), blade if i % 3 else Color(0.80, 0.34, 0.20), Vector3(0, 0, 1))
			f.quad_n(bs * Vector3(0.10, 0.45, -0.05), bs * Vector3(-0.10, 0.45, 0.05), bs * Vector3(-0.24, 1.45, 0.10), bs * Vector3(0.24, 1.45, -0.10), blade.darkened(0.12), Vector3(0, 0, -1))
			f.cyl(Vector3.ZERO, bs * Vector3(0, 1.42, 0), 0.02, 0.02, Models.STEEL, 4)
			var bn := Basis(Vector3(0, 0, 1), a + TAU / 12.0)
			for q: float in [0.62, 1.30]:
				f.cyl(bs * Vector3(0, q, 0), bn * Vector3(0, q, 0), 0.014, 0.014, Models.STEEL.darkened(0.1), 3)
		f.cyl(Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), 0.14, 0.14, Models.STEEL.darkened(0.2), 8)
		_wheel = f.instance()
		_wheel.position = Vector3(0, 7.25, -0.55)
		add_child(_wheel)
	_mi = k.instance()
	add_child(_mi)
	for m: MeshInstance3D in [_mi, _wheel]:
		if m != null:
			m.visibility_range_end = 900.0


func _process(dt: float) -> void:
	if _wheel != null:
		_t += dt
		_wheel.rotation.z += dt * (1.5 + 0.6 * sin(_t * 0.23) + 0.3 * sin(_t * 0.71))
