class_name Settlement
extends Node3D
## Ein Ort: Gebäude, Schwarzes Brett, Bewohner. Der Mittelpunkt bleibt als Fahrfläche frei.

var info: Dictionary
var world: WorldGen
var board_pos: Vector3
var yard_pos: Vector3
var _k := MeshKit.new()
var _body := StaticBody3D.new()
var _spots: Array[Vector3] = []
var doors: Array[Vector3] = []          ## vor jedem Eingang
var well := Vector3.INF
var pen := Vector3.INF
var life: VillageLife
var _blocks: Array[Dictionary] = []     ## Grundrisse, um die Leute herumgehen


func setup(w: WorldGen, pl: Dictionary) -> void:
	world = w
	info = pl
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed_value, pl.id])
	add_child(_body)
	board_pos = _free_spot(rng, 13.0, 18.0, 4.0)
	yard_pos = _free_spot(rng, 11.0, 17.0, 5.0)
	_board(rng)
	match pl.kind:
		"village":
			_village(rng)
		"garage":
			_garage(rng)
		"fuel":
			_station(rng)
		"clinic":
			_clinic(rng)
		"ranger":
			_ranger(rng)
	_lamp(rng)
	life = VillageLife.new()
	add_child(life)
	life.setup(self)
	var mi := _k.instance()
	mi.visibility_range_end = 1500.0
	add_child(mi)
	_people(rng)


func _free_spot(rng: RandomNumberGenerator, rmin: float, rmax: float, gap: float) -> Vector3:
	var best := Vector3.ZERO
	for t in 80:
		var a := rng.randf() * TAU
		var d := rng.randf_range(rmin, rmax)
		var x: float = info.pos.x + cos(a) * d
		var z: float = info.pos.z + sin(a) * d
		best = world.ground(x, z)
		if world.road_dist(x, z) < 4.5 + gap * 0.6:
			continue
		var ok := true
		for s in _spots:
			if WorldGen.flat_dist(s, best) < gap + 4.0:
				ok = false
		if ok:
			break
	_spots.append(best)
	return best


func _place(p: Vector3, yaw: float) -> void:
	_k.xf = Transform3D(Basis(Vector3.UP, yaw), p)


func _face(p: Vector3) -> float:
	var d: Vector3 = info.pos - p
	return atan2(-d.x, -d.z)


func _solid(shape: Shape3D, local: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = _k.xf * Transform3D(Basis.IDENTITY, local)
	_body.add_child(cs)


func _box_solid(size: Vector3, local: Vector3) -> void:
	var b := BoxShape3D.new()
	b.size = size
	_solid(b, local)
	var t := _k.xf * Transform3D(Basis.IDENTITY, local)
	_blocks.append({"inv": t.affine_inverse(), "xf": t, "hx": size.x * 0.5, "hz": size.z * 0.5, "p": t.origin, "r": Vector2(size.x, size.z).length() * 0.5})


## Vom nächsten Hindernis weg, Länge = Abstand; Null, wenn im Umkreis nichts steht
func nearest(p: Vector3, within: float) -> Vector3:
	var best := within
	var o := Vector3.ZERO
	for b in _blocks:
		var d := WorldGen.flat_dist(p, b.p) - float(b.r)
		if d > best:
			continue
		var n := p - (b.p as Vector3)
		if b.has("inv"):
			var l: Vector3 = (b.inv as Transform3D) * p
			var c := Vector3(clampf(l.x, -float(b.hx), float(b.hx)), l.y, clampf(l.z, -float(b.hz), float(b.hz)))
			n = (b.xf as Transform3D).basis * (l - c)
			d = n.length()
		n.y = 0.0
		if d < best and n.length() > 0.001:
			best = d
			o = n.normalized() * maxf(d, 0.01)
	return o


func clearance(p: Vector3) -> float:
	var n := nearest(p, 40.0)
	return 40.0 if n == Vector3.ZERO else n.length()


## Verschiebung, die einen Körper mit Radius r aus Gebäuden herausbringt
func push(p: Vector3, r: float) -> Vector3:
	var o := Vector3.ZERO
	for b in _blocks:
		var n := p + o - (b.p as Vector3)
		n.y = 0.0
		if n.length() > float(b.r) + r:
			continue
		if not b.has("inv"):
			o += n.normalized() * (float(b.r) + r - n.length())
			continue
		var l: Vector3 = (b.inv as Transform3D) * (p + o)
		var ex := float(b.hx) + r - absf(l.x)
		var ez := float(b.hz) + r - absf(l.z)
		if ex > 0.0 and ez > 0.0:
			o += (b.xf as Transform3D).basis * (Vector3(signf(l.x) * ex, 0, 0) if ex < ez else Vector3(0, 0, signf(l.z) * ez))
	return o


func _cyl_solid(r: float, h: float) -> void:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	_solid(c, Vector3(0, h * 0.5, 0))
	_blocks.append({"p": _k.xf.origin, "r": r})


func _label(text: String, p: Vector3, size := 48) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.008
	l.outline_size = 10
	l.modulate = Color(1, 0.95, 0.82)
	l.outline_modulate = Color(0.25, 0.15, 0.08)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = p
	l.visibility_range_end = 160.0
	add_child(l)


func _board(rng: RandomNumberGenerator) -> void:
	_place(board_pos, _face(board_pos))
	for sx: float in [-0.9, 0.9]:
		_k.box(Vector3(sx, 0.95, 0), Vector3(0.12, 1.9, 0.12), Models.WOOD)
	_k.box(Vector3(0, 1.35, 0), Vector3(1.9, 1.0, 0.08), Models.WOOD.lightened(0.15))
	_k.frustum(Vector3(0, 1.9, 0), Vector2(2.2, 0.6), Vector2(2.2, 0.05), 0.25, Models.THATCH)
	for i in 5:
		_k.box(Vector3(-0.7 + i * 0.35, 1.35 + rng.randf_range(-0.2, 0.2), -0.05), Vector3(0.24, 0.3, 0.02), Models.CREAM, Vector3(0, 0, rng.randf_range(-0.15, 0.15)))
	_box_solid(Vector3(2.0, 2.0, 0.3), Vector3(0, 1.0, 0))
	_label(info.name, board_pos + Vector3(0, 2.8, 0), 64)


func _lamp(rng: RandomNumberGenerator) -> void:
	for i in 2:
		var p := _free_spot(rng, 9.0, 20.0, 2.0)
		_place(p, 0.0)
		_k.cyl(Vector3.ZERO, Vector3(0, 3.0, 0), 0.07, 0.05, Models.WOOD, 5)
		_k.box(Vector3(0, 3.05, 0), Vector3(0.22, 0.28, 0.22), Color(1.0, 0.85, 0.5))
		_cyl_solid(0.1, 3.0)
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 3.3, 0)
		l.light_color = Color(1.0, 0.72, 0.38)
		l.omni_range = 22.0
		l.light_energy = 0.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 220.0
		l.add_to_group("night_light")
		add_child(l)


func _hut(p: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	_place(p, _face(p))
	var wall := Models.CLAY.lerp(Models.CREAM, rng.randf() * 0.5)
	_k.cyl(Vector3(0, -0.3, 0), Vector3(0, 2.1, 0), r, r * 0.97, wall, 10)
	_k.cyl(Vector3(0, 0.55, 0), Vector3(0, 0.85, 0), r * 1.01, r * 1.01, Models.CLOTHS[rng.randi() % 6], 10)
	_k.cyl(Vector3(0, 1.95, 0), Vector3(0, 3.0, 0), r * 1.35, r * 0.72, Models.THATCH, 10)
	_k.cyl(Vector3(0, 3.0, 0), Vector3(0, 4.0, 0), r * 0.78, 0.08, Models.THATCH.lightened(0.08), 10)
	_k.box(Vector3(0, 0.95, -r * 0.96), Vector3(0.95, 1.9, 0.2), Models.WOOD.darkened(0.35))
	_cyl_solid(r, 3.0)
	doors.append(_door(Vector3(0, 0, -r - 0.75)))


func _door(l: Vector3) -> Vector3:
	var p := _k.xf * l
	return world.ground(p.x, p.z)


func _house(p: Vector3, size: Vector3, wall: Color, roof: Color, yaw: float) -> void:
	_place(p, yaw)
	_k.box(Vector3(0, size.y * 0.5 - 0.2, 0), size + Vector3(0, 0.4, 0), wall)
	_k.frustum(Vector3(0, size.y, 0), Vector2(size.x + 1.0, size.z + 1.4), Vector2(size.x + 0.6, 0.3), 1.1, roof)
	_k.box(Vector3(0, 1.0, -size.z * 0.5), Vector3(1.1, 2.0, 0.12), Models.WOOD.darkened(0.2))
	for sx: float in [-1.0, 1.0]:
		_k.box(Vector3(sx * size.x * 0.32, 1.5, -size.z * 0.5), Vector3(0.95, 0.85, 0.1), Color(0.28, 0.40, 0.45))
	_box_solid(size, Vector3(0, size.y * 0.5, 0))
	doors.append(_door(Vector3(0, 0, -size.z * 0.5 - 0.8)))


func _village(rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(8, 11):
		var r := rng.randf_range(1.9, 2.7)
		var p := _free_spot(rng, 21.0, 42.0, 7.0)
		if world.road_dist(p.x, p.z) > r * 1.35 + 3.8:
			_hut(p, r, rng)
	var w := _free_spot(rng, 16.0, 24.0, 4.0)
	_place(w, 0.0)
	_k.cyl(Vector3.ZERO, Vector3(0, 0.8, 0), 1.0, 1.0, Color(0.60, 0.50, 0.42), 9, Color(0.18, 0.30, 0.36))
	for sx: float in [-0.9, 0.9]:
		_k.box(Vector3(sx, 1.1, 0), Vector3(0.12, 2.2, 0.12), Models.WOOD)
	_k.frustum(Vector3(0, 2.1, 0), Vector2(2.4, 1.6), Vector2(2.4, 0.1), 0.5, Models.THATCH)
	_cyl_solid(1.0, 1.0)
	well = w
	# Viehgehege
	var c := _free_spot(rng, 26.0, 36.0, 9.0)
	if world.road_dist(c.x, c.z) > 9.5:
		pen = c
		for i in 18:
			if i == 0:
				continue
			var a := TAU * i / 18.0
			_place(c + Vector3(cos(a), 0, sin(a)) * 5.0, -a)
			_k.box(Vector3(0, 0.5, 0), Vector3(0.14, 1.2, 0.14), Models.WOOD)
			_k.box(Vector3(0, 0.7, 0), Vector3(0.07, 0.09, 1.8), Models.WOOD.lightened(0.1))
			_box_solid(Vector3(0.2, 1.1, 1.7), Vector3(0, 0.5, 0))
		for i in 4:
			var g := Models.animal("goat")
			g.position = world.ground(c.x + rng.randf_range(-3, 3), c.z + rng.randf_range(-3, 3))
			g.rotation.y = rng.randf() * TAU
			g.run_alone(i * 7 + 3, i == 3)
			add_child(g)


func _garage(rng: RandomNumberGenerator) -> void:
	var p := _free_spot(rng, 24.0, 30.0, 10.0)
	var tin := Color(0.60, 0.36, 0.26)
	_house(p, Vector3(10, 3.4, 6), Color(0.86, 0.74, 0.52), tin, _face(p))
	_k.box(Vector3(2.6, 1.3, -3.02), Vector3(3.2, 2.6, 0.15), Models.STEEL.darkened(0.2))
	_pumps(_free_spot(rng, 10.0, 15.0, 6.0))
	for i in 4:
		var q := _free_spot(rng, 18.0, 32.0, 3.0)
		_place(q, rng.randf() * TAU)
		for j in rng.randi_range(2, 4):
			var o := Vector3(rng.randf_range(-0.05, 0.05), j * 0.25, rng.randf_range(-0.05, 0.05))
			var rubber := Color(0.23, 0.215, 0.205)
			_k.cyl(o, o + Vector3(0, 0.07, 0), 0.34, 0.43, rubber, 12)
			_k.cyl(o + Vector3(0, 0.07, 0), o + Vector3(0, 0.18, 0), 0.43, 0.43, rubber.darkened(0.25), 12)
			_k.cyl(o + Vector3(0, 0.18, 0), o + Vector3(0, 0.25, 0), 0.43, 0.34, rubber, 12, rubber.lightened(0.08))
			_k.cyl(o + Vector3(0, 0.24, 0), o + Vector3(0, 0.256, 0), 0.21, 0.21, Color(0.62, 0.58, 0.50), 12)
		_cyl_solid(0.4, 0.9)


func _pumps(f: Vector3) -> void:
	_place(f, _face(f))
	_k.box(Vector3(0, -0.1, 0), Vector3(3.4, 0.6, 1.2), Color(0.66, 0.62, 0.56))
	for sx: float in [-0.9, 0.9]:
		_k.box(Vector3(sx, 0.95, 0), Vector3(0.6, 1.5, 0.45), Color(0.78, 0.22, 0.14))
		_k.box(Vector3(sx, 1.4, -0.23), Vector3(0.4, 0.3, 0.03), Models.CREAM)
		_k.box(Vector3(sx + 0.34, 1.05, 0), Vector3(0.08, 0.35, 0.12), Models.DARK)
	for sx: float in [-1.5, 1.5]:
		_k.box(Vector3(sx, 1.7, 0), Vector3(0.12, 3.4, 0.12), Models.CREAM)
	_k.box(Vector3(0, 3.45, 0), Vector3(4.4, 0.16, 3.4), Models.CREAM)
	_k.box(Vector3(0, 3.45, 0), Vector3(4.5, 0.09, 3.5), Color(0.78, 0.22, 0.14))
	_box_solid(Vector3(3.2, 1.8, 0.8), Vector3(0, 0.9, 0))


func _station(rng: RandomNumberGenerator) -> void:
	_pumps(_free_spot(rng, 9.0, 13.0, 5.0))
	var red := Color(0.78, 0.22, 0.14)
	var p := _free_spot(rng, 17.0, 23.0, 7.0)
	_house(p, Vector3(6.5, 2.9, 4.5), Models.CREAM, red, _face(p))
	_k.box(Vector3(0, 2.55, -2.32), Vector3(6.5, 0.4, 0.1), red)
	# Hohes Schild, von der Piste aus zu sehen
	var m := _free_spot(rng, 9.0, 14.0, 3.0)
	_place(m, _face(m))
	_k.cyl(Vector3(0, -0.3, 0), Vector3(0, 6.4, 0), 0.13, 0.10, Models.STEEL, 8)
	_k.box(Vector3(0, 5.6, 0), Vector3(2.6, 1.5, 0.2), red)
	_k.box(Vector3(0, 5.6, 0), Vector3(2.35, 1.25, 0.24), Models.CREAM)
	for sz: float in [-1.0, 1.0]:
		var z := sz * 0.14
		_k.box(Vector3(0, 5.55, z), Vector3(0.52, 0.78, 0.04), red)
		_k.box(Vector3(0, 5.74, z * 1.2), Vector3(0.32, 0.22, 0.04), Models.CREAM)
		_k.box(Vector3(0, 5.12, z), Vector3(0.72, 0.10, 0.04), red)
		_k.box(Vector3(0.40, 5.62, z), Vector3(0.09, 0.62, 0.04), red)
	_cyl_solid(0.15, 6.0)
	# Fässer
	for i in 2:
		var q := _free_spot(rng, 14.0, 24.0, 2.5)
		for j in 3:
			_place(q + Vector3(cos(j * TAU / 3.0), 0, sin(j * TAU / 3.0)) * 0.42, 0.0)
			var c: Color = [red, Color(0.24, 0.40, 0.46), Color(0.80, 0.58, 0.20)][(i + j) % 3]
			_k.cyl(Vector3(0, -0.1, 0), Vector3(0, 0.92, 0), 0.31, 0.31, c, 10, c.darkened(0.2))
			_k.cyl(Vector3(0, 0.42, 0), Vector3(0, 0.48, 0), 0.33, 0.33, c.lightened(0.12), 10)
		_place(q, 0.0)
		_cyl_solid(0.72, 0.95)


func _clinic(rng: RandomNumberGenerator) -> void:
	var p := _free_spot(rng, 23.0, 29.0, 11.0)
	_house(p, Vector3(12, 3.2, 6), Color(0.94, 0.93, 0.89), Color(0.22, 0.48, 0.45), _face(p))
	_k.box(Vector3(0, 2.75, -3.05), Vector3(0.9, 0.28, 0.08), Color(0.15, 0.55, 0.35))
	_k.box(Vector3(0, 2.75, -3.05), Vector3(0.28, 0.9, 0.09), Color(0.15, 0.55, 0.35))
	for i in 3:
		var q := _free_spot(rng, 20.0, 32.0, 6.0)
		_place(q, _face(q))
		_k.frustum(Vector3(0, 0, 0), Vector2(3.4, 4.2), Vector2(0.1, 4.2), 2.3, Models.CREAM)
		_box_solid(Vector3(2.6, 1.8, 4.0), Vector3(0, 0.9, 0))


func _ranger(rng: RandomNumberGenerator) -> void:
	var p := _free_spot(rng, 23.0, 28.0, 9.0)
	_house(p, Vector3(8, 3.0, 5.5), Models.WOOD.lightened(0.12), Models.THATCH, _face(p))
	var t := _free_spot(rng, 20.0, 30.0, 6.0)
	_place(t, _face(t))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_k.cyl(Vector3(q.x * 1.5, -0.3, q.y * 1.5), Vector3(q.x * 1.1, 6.0, q.y * 1.1), 0.12, 0.1, Models.WOOD, 5)
	_k.box(Vector3(0, 6.0, 0), Vector3(3.2, 0.15, 3.2), Models.WOOD.lightened(0.1))
	for s: Array in [[Vector3(0, 6.5, -1.5), Vector3(3.2, 0.7, 0.08)], [Vector3(0, 6.5, 1.5), Vector3(3.2, 0.7, 0.08)], [Vector3(1.5, 6.5, 0), Vector3(0.08, 0.7, 3.2)], [Vector3(-1.5, 6.5, 0), Vector3(0.08, 0.7, 3.2)]]:
		_k.box(s[0], s[1], Models.WOOD)
	_k.frustum(Vector3(0, 8.0, 0), Vector2(4.2, 4.2), Vector2(0.2, 0.2), 1.3, Models.THATCH)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_k.box(Vector3(q.x * 1.4, 7.1, q.y * 1.4), Vector3(0.1, 2.0, 0.1), Models.WOOD)
	_box_solid(Vector3(3.0, 6.0, 3.0), Vector3(0, 3.0, 0))


## Wer Waren annimmt und übergibt; alle anderen gehören zu VillageLife
func _people(_rng: RandomNumberGenerator) -> void:
	var role: String = {"clinic": "doctor", "ranger": "ranger"}.get(info.kind, "")
	var host := Person.new()
	host.setup(int(info.id) * 5 + 1, role)
	host.position = yard_pos
	host.rotation.y = _face(yard_pos)
	add_child(host)
