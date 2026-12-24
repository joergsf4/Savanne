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
var pump: WindPump                       ## Dorfprojekt, sobald es begonnen hat
var pump_pos := Vector3.INF
var site: BuildingSite                   ## Bauplatz der Hauptgeschichte
var site_pos := Vector3.INF
var _blocks: Array[Dictionary] = []     ## Grundrisse, um die Leute herumgehen
var _n := MeshKit.new()                  ## Feinheiten, nur aus der Nähe zu sehen
var _g := MeshKit.new()                  ## Fensterglas und Laternen, leuchten abends
var _late: Array[Dictionary] = []       ## Körper vor Wänden: erst nach dem Dorfleben, sonst verschieben sich dessen Plätze
var _huts: Array[Dictionary] = []       ## {p, r, yaw}
var _deko := RandomNumberGenerator.new() ## eigener Zufall, die Folge in setup() bleibt unberührt
var _home := Transform3D.IDENTITY        ## Hauptgebäude
var _t := 0.0


func setup(w: WorldGen, pl: Dictionary) -> void:
	world = w
	info = pl
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed_value, pl.id])
	_deko.seed = hash([w.seed_value, pl.id, "deko"])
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
	if pl.kind == "village":
		for r: float in [30.0, 40.0, 56.0]:
			pump_pos = life._spot(12.0, r, 3.6)
			if pump_pos != Vector3.INF:
				break
	_make_site()
	_furnish()
	var mi := _k.instance()
	mi.visibility_range_end = 1500.0
	add_child(mi)
	var fine := _n.instance()
	fine.visibility_range_end = 105.0 if Game.small else 170.0
	fine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Game.small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(fine)
	if not _g.v.is_empty():
		var glass := _g.instance()
		glass.material_override = Buildings.glow_material()
		glass.visibility_range_end = 800.0
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glass)
	Buildings.light_up(Game.clock)
	_people(rng)


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 1.0
		Buildings.light_up(Game.clock)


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
	_n.xf = _k.xf
	_g.xf = _k.xf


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


## Vorbau an einer Wand: fest für den Wagen; für Leute nur, wo niemand arbeitet
func _bump(size: Vector3, local: Vector3) -> void:
	_late.append({"xf": _k.xf, "size": size, "local": local})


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
	var wood := Models.WOOD
	for sx: float in [-0.9, 0.9]:
		_k.box(Vector3(sx, 0.95, 0), Vector3(0.12, 1.9, 0.12), wood)
		_n.cyl(Vector3(sx, -0.2, 0), Vector3(sx, 2.02, 0), 0.085, 0.07, wood.lightened(0.06), 7)
		_n.cyl(Vector3(sx, 1.55, -0.05), Vector3(sx, 2.02, -0.36), 0.03, 0.03, wood, 4)
		_n.blob(Vector3(sx * 1.05, 0.05, 0.05), Vector3(0.20, 0.13, 0.18), Color(0.56, 0.48, 0.42), 6, 3, 0.1, 5)
	_k.box(Vector3(0, 1.35, 0), Vector3(1.9, 1.0, 0.08), wood.lightened(0.15))
	for i in 5:
		_n.box(Vector3(0, 0.95 + i * 0.2, 0), Vector3(1.86, 0.185, 0.10), wood.lightened(0.10 + 0.05 * ((i * 3) % 4)))
	for y: float in [0.84, 1.86]:
		_n.box(Vector3(0, y, 0), Vector3(1.98, 0.08, 0.15), wood.darkened(0.12))
	_k.frustum(Vector3(0, 1.9, 0), Vector2(2.2, 0.6), Vector2(2.2, 0.05), 0.25, Buildings.STRAW)
	for s: float in [-1.0, 1.0]:
		Buildings.flat_thatch(_n, Vector3(-1.25 * s, 1.88, 0.48 * s), Vector3(1.25 * s, 1.88, 0.48 * s), Vector3(-1.18 * s, 2.24, 0.0), Vector3(1.18 * s, 2.24, 0.0), 2, 10, 3)
	for i in 5:
		var y := 1.35 + rng.randf_range(-0.2, 0.2)
		var tilt := rng.randf_range(-0.15, 0.15)
		_k.box(Vector3(-0.7 + i * 0.35, y, -0.055), Vector3(0.24, 0.3, 0.02), Models.CREAM.darkened(0.04 * (i % 3)), Vector3(0, 0, tilt))
		var b := Basis(Vector3.BACK, tilt)
		var o := Vector3(-0.7 + i * 0.35, y, -0.07)
		_n.box(o + b * Vector3(0, 0.13, 0), Vector3(0.035, 0.035, 0.02), [Buildings.RED, Color(0.20, 0.42, 0.56), Color(0.86, 0.62, 0.20)][i % 3])
		_n.box(o + b * Vector3(0, 0.07, 0), Vector3(0.17, 0.035, 0.006), Color(0.30, 0.24, 0.20), Vector3(0, 0, tilt))
		for j in 3:
			_n.box(o + b * Vector3(-0.015 * (j % 2), 0.01 - j * 0.05, 0), Vector3(0.17 - 0.03 * (j % 2), 0.014, 0.006), Color(0.48, 0.42, 0.36), Vector3(0, 0, tilt))
	_box_solid(Vector3(2.0, 2.0, 0.3), Vector3(0, 1.0, 0))
	_label(info.name, board_pos + Vector3(0, 2.8, 0), 64)


func _lamp(rng: RandomNumberGenerator) -> void:
	for i in 2:
		var p := _free_spot(rng, 9.0, 20.0, 2.0)
		_place(p, 0.0)
		_k.cyl(Vector3(0, -0.2, 0), Vector3(0, 2.9, 0), 0.08, 0.055, Models.WOOD, 6)
		_g.cyl(Vector3(0, 2.94, 0), Vector3(0, 3.20, 0), 0.09, 0.12, Color(1.0, 0.86, 0.56), 6)
		_k.cyl(Vector3(0, 3.20, 0), Vector3(0, 3.36, 0), 0.20, 0.05, Color(0.24, 0.26, 0.27), 6)
		_n.cyl(Vector3(0, 2.88, 0), Vector3(0, 2.94, 0), 0.15, 0.13, Color(0.24, 0.26, 0.27), 6)
		_n.ring(Vector3(0, 3.42, 0), Vector3.RIGHT, 0.06, 0.012, Color(0.24, 0.26, 0.27), 8, 3)
		for j in 4:
			var d := Vector3(cos(j * PI * 0.5), 0, sin(j * PI * 0.5))
			_n.cyl(d * 0.13 + Vector3(0, 2.93, 0), d * 0.16 + Vector3(0, 3.22, 0), 0.012, 0.012, Color(0.24, 0.26, 0.27), 3)
			_n.cyl(d * 0.42 - Vector3(0, 0.1, 0), d * 0.06 + Vector3(0, 0.75, 0), 0.035, 0.03, Models.WOOD.darkened(0.12), 4)
			_n.blob(d.rotated(Vector3.UP, 0.7) * 0.26 + Vector3(0, 0.03, 0), Vector3(0.14, 0.10, 0.13), Color(0.56, 0.48, 0.42), 5, 3, 0.1, j)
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
	_huts.append({"p": p, "r": r, "yaw": _face(p)})
	var light := rng.randf() > 0.5
	var i := rng.randi() % 6
	var paint: Color = Models.CLOTHS[i]
	i += 6 if light else 0
	var wall := Buildings.hut_wall(i)
	# Fernansicht; aus der Nähe legt sich die ausführliche Hütte darüber
	var s := r / Buildings.HUT_R
	_k.cyl(Vector3(0, -0.3, 0), Vector3(0, 2.0 * s, 0), r * 0.94, r * 0.92, wall, 10)
	_k.band(Vector3(0, 0.60 * s, 0), Vector3(0, 0.95 * s, 0), r * 0.95, r * 0.95, paint.lerp(wall, 0.25), 10)
	_k.cyl(Vector3(0, 1.95 * s, 0), Vector3(0, 3.0 * s, 0), r * 1.35, r * 0.72, Buildings.STRAW.darkened(0.06), 10, Buildings.STRAW.darkened(0.6))
	_k.cyl(Vector3(0, 3.0 * s, 0), Vector3(0, 4.0 * s, 0), r * 0.74, 0.08, Buildings.STRAW.lightened(0.04), 10)
	_k.box(Vector3(0, 0.95 * s, -r * 0.93), Vector3(0.90 * s, 1.85 * s, 0.10), Color(0.12, 0.09, 0.07))
	var sc := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), Vector3.ZERO)
	Buildings.stamp(_n, "hut%d" % i, sc)
	for sx: float in [-1.0, 1.0]:
		var w := sc * Buildings.hut_window(sx)
		if (i + int(sx > 0.0)) % 3 != 2:
			var was := _g.xf
			_g.xf = was * w
			_g.box(Vector3(0, 0, -0.012), Vector3(0.44, 0.44, 0.02), Color(0.13, 0.10, 0.08))
			_g.xf = was
	# Laterne neben der Tür, leuchtet abends ohne eigenes Licht
	_g.cyl(Vector3(0.74, 1.42, -Buildings.HUT_R - 0.17) * s, Vector3(0.74, 1.62, -Buildings.HUT_R - 0.17) * s, 0.07 * s, 0.085 * s, Color(1.0, 0.86, 0.56), 6)
	_n.cyl(Vector3(0.74, 1.62, -Buildings.HUT_R - 0.17) * s, Vector3(0.74, 1.72, -Buildings.HUT_R - 0.17) * s, 0.11 * s, 0.03 * s, Color(0.24, 0.26, 0.27), 6)
	_n.cyl(Vector3(0.74, 1.38, -Buildings.HUT_R - 0.17) * s, Vector3(0.74, 1.42, -Buildings.HUT_R - 0.17) * s, 0.09 * s, 0.09 * s, Color(0.24, 0.26, 0.27), 6)
	_n.cyl(Vector3(0.54, 1.78, -Buildings.HUT_R - 0.10) * s, Vector3(0.78, 1.74, -Buildings.HUT_R - 0.17) * s, 0.02 * s, 0.02 * s, Buildings.LOG, 4)
	# Feuerschein im Türspalt
	_g.box(Vector3(0, 0.93, -Buildings.HUT_R * 0.965) * s + Vector3(0, 0, -0.055 * s), Vector3(0.88, 1.80, 0.012) * s, Color(0.10, 0.075, 0.06))
	_cyl_solid(r, 3.0)
	doors.append(_door(Vector3(0, 0, -r - 0.75)))


func _door(l: Vector3) -> Vector3:
	var p := _k.xf * l
	return world.ground(p.x, p.z)


func _house(p: Vector3, size: Vector3, wall: Color, roof: Color, yaw: float) -> void:
	_place(p, yaw)
	_home = _k.xf
	_k.box(Vector3(0, size.y * 0.5 - 0.2, 0), size + Vector3(0, 0.4, 0), wall)
	_k.frustum(Vector3(0, size.y, 0), Vector2(size.x + 1.0, size.z + 1.4), Vector2(size.x + 0.6, 0.3), 1.1, roof)
	_k.box(Vector3(0, 1.0, -size.z * 0.5), Vector3(1.1, 2.0, 0.12), Models.WOOD.darkened(0.2))
	_box_solid(size, Vector3(0, size.y * 0.5, 0))
	doors.append(_door(Vector3(0, 0, -size.z * 0.5 - 0.8)))


## Schild, das fest an der Wand sitzt
func _sign(text: String, local: Vector3, px: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = px / 64.0
	l.outline_size = 0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.transform = _k.xf * Transform3D(Basis(Vector3.UP, PI), local)
	l.visibility_range_end = 120.0
	add_child(l)


func _village(rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(8, 11):
		var r := rng.randf_range(1.9, 2.7)
		var p := _free_spot(rng, 21.0, 42.0, 7.0)
		if world.road_dist(p.x, p.z) > r * 1.35 + 3.8:
			_hut(p, r, rng)
	var w := _free_spot(rng, 16.0, 24.0, 4.0)
	_place(w, 0.0)
	_well()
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
			_n.cyl(Vector3(0, -0.2, 0), Vector3(0.05 * sin(i * 2.1), 1.05 + 0.22 * fposmod(i * 0.618, 1.0), 0), 0.10, 0.07, Models.WOOD.lightened(0.05 * (i % 3)), 6, Models.WOOD.lightened(0.35))
			_n.cyl(Vector3(0.06, 0.92 + 0.05 * (i % 2), -0.95), Vector3(0.04, 0.88, 0.95), 0.045, 0.035, Models.WOOD.lightened(0.14), 5)
			_n.cyl(Vector3(-0.05, 0.36, -0.95), Vector3(0.05, 0.42 + 0.06 * (i % 2), 0.95), 0.04, 0.045, Models.WOOD.lightened(0.04), 5)
			for q in 4:
				_n.cyl(Vector3(0.02, -0.1, -0.68 + q * 0.42), Vector3(0.07 * (q % 2), 0.86 + 0.18 * fposmod((i + q) * 0.618, 1.0), -0.62 + q * 0.42), 0.026, 0.014, Models.WOOD.lightened(0.10 * (q % 2)), 4)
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
	var size := Vector3(10, 3.4, 6)
	_house(p, size, Color(0.86, 0.74, 0.52), tin, _face(p))
	_k.box(Vector3(2.6, 1.3, -3.02), Vector3(3.2, 2.6, 0.15), Models.STEEL.darkened(0.2))
	_garage_fine(size)
	_pumps(_free_spot(rng, 10.0, 15.0, 6.0))
	for i in 4:
		var q := _free_spot(rng, 18.0, 32.0, 3.0)
		_place(q, rng.randf() * TAU)
		for j in rng.randi_range(2, 4):
			var o := Vector3(rng.randf_range(-0.05, 0.05), j * 0.25, rng.randf_range(-0.05, 0.05))
			_k.cyl(o + Vector3(0, 0.01, 0), o + Vector3(0, 0.24, 0), 0.40, 0.40, Buildings.RUBBER, 10)
			Buildings.tyre(_n, o + Vector3(0, 0.125, 0), Vector3.UP, 0.43, 0.25)
		_cyl_solid(0.4, 0.9)


## Werkstatt: halb offenes Rolltor, Vordach, Werkbank, Werkzeugwand
func _garage_fine(size: Vector3) -> void:
	var n := _n
	var beige := Color(0.86, 0.74, 0.52)
	var teal := Color(0.24, 0.44, 0.46)
	var wood := Models.WOOD
	Buildings.dress(n, size, Color(0.58, 0.47, 0.36), teal, beige.lightened(0.18))
	Buildings.tin_roof(n, size, Color(0.62, 0.56, 0.50), 0.95, 11)
	# Tor: unten dunkel und offen, oben der aufgerollte Behang
	n.box(Vector3(2.6, 0.9, -3.08), Vector3(3.1, 1.8, 0.08), Color(0.10, 0.09, 0.09))
	Buildings.tin(n, Vector3(1.0, 1.55, -3.19), Vector3(4.2, 1.55, -3.19), Vector3(1.0, 2.62, -3.19), Vector3(4.2, 2.62, -3.19), Models.STEEL.lightened(0.18), 0.35, 5, 0.3, 2)
	n.box(Vector3(2.6, 1.53, -3.2), Vector3(3.2, 0.10, 0.10), Models.STEEL.darkened(0.3))
	for sx: float in [-1.0, 1.0]:
		n.box(Vector3(2.6 + sx * 1.68, 1.35, -3.12), Vector3(0.20, 2.75, 0.30), Models.STEEL.darkened(0.15))
	n.box(Vector3(2.6, 2.80, -3.14), Vector3(3.56, 0.26, 0.36), teal.darkened(0.15))
	n.box(Vector3(2.6, 0.04, -3.45), Vector3(3.4, 0.12, 0.8), Color(0.55, 0.50, 0.45))
	# Regal in der Tiefe des Tores
	for y: float in [0.55, 1.05]:
		n.box(Vector3(3.1, y, -3.13), Vector3(1.7, 0.05, 0.03), wood.lightened(0.05))
		for i in 6:
			n.box(Vector3(2.42 + i * 0.27, y + 0.14, -3.13), Vector3(0.18, 0.18 + 0.05 * (i % 2), 0.03), [Buildings.RED, Color(0.80, 0.58, 0.20), teal, Models.CREAM][(i + int(y * 4.0)) % 4].darkened(0.25))
	Buildings.tyre(n, Vector3(1.45, 0.45, -3.2), Vector3(0, 0.1, 1).normalized(), 0.40, 0.16)
	# Vordach über Tor und Tür
	Buildings.tin(n, Vector3(-0.9, 2.70, -5.2), Vector3(4.9, 2.70, -5.2), Vector3(-0.9, 3.06, -3.05), Vector3(4.9, 3.06, -3.05), Color(0.66, 0.60, 0.54), 1.0, 21, 0.34, 3)
	n.quad_n(Vector3(-0.9, 2.68, -5.2), Vector3(4.9, 2.68, -5.2), Vector3(4.9, 3.04, -3.05), Vector3(-0.9, 3.04, -3.05), Color(0.30, 0.24, 0.20), Vector3.DOWN)
	n.box(Vector3(2.0, 2.66, -5.14), Vector3(5.8, 0.10, 0.08), wood)
	for x: float in [-0.8, 0.72, 4.8]:
		n.cyl(Vector3(x, 2.66, -5.1), Vector3(x, 1.75, -3.05), 0.045, 0.045, wood, 5)
	_g.box(Vector3(2.0, 2.52, -4.1), Vector3(0.5, 0.05, 0.12), Color(0.95, 0.88, 0.70))
	Buildings.door(n, Buildings.at(0, 0, -3.0), 1.0, 2.0, teal, beige.lightened(0.25))
	Buildings.window(n, _g, Buildings.at(-3.2, 1.75, -3.0), 1.2, 0.9, Models.CREAM, teal)
	for sx: float in [-1.0, 1.0]:
		Buildings.window(n, _g, Buildings.at(sx * 5.0, 1.75, 0.6, -sx * PI * 0.5), 1.0, 0.8, Models.CREAM)
		Buildings.window(n, _g, Buildings.at(sx * 2.6, 1.75, 3.0, PI), 1.0, 0.8, Models.CREAM)
	# Werkbank mit Schraubstock und Werkzeugkasten
	n.box(Vector3(-3.0, 0.86, -3.42), Vector3(2.3, 0.08, 0.66), wood.lightened(0.16))
	n.box(Vector3(-3.0, 0.32, -3.40), Vector3(2.1, 0.05, 0.55), wood)
	for x: float in [-4.05, -1.95]:
		for z: float in [-3.68, -3.16]:
			n.box(Vector3(x, 0.40, z), Vector3(0.09, 0.86, 0.09), wood)
	n.box(Vector3(-3.75, 1.0, -3.52), Vector3(0.16, 0.20, 0.26), Models.STEEL.darkened(0.25))
	n.box(Vector3(-3.75, 1.05, -3.70), Vector3(0.20, 0.10, 0.08), Models.STEEL)
	n.box(Vector3(-2.5, 1.0, -3.40), Vector3(0.46, 0.20, 0.24), Buildings.RED)
	n.box(Vector3(-2.5, 1.14, -3.40), Vector3(0.30, 0.03, 0.04), Models.DARK)
	n.box(Vector3(-3.15, 0.93, -3.45), Vector3(0.42, 0.03, 0.05), Models.STEEL, Vector3(0, 0.5, 0))
	Buildings.stamp(n, "crate", Buildings.at(-3.5, 0.34, -3.40, 0.1, 0.8))
	Buildings.stamp(n, "sacks", Buildings.at(-2.4, 0.34, -3.40, 0.0, 0.55))
	_bump(Vector3(2.3, 0.9, 0.7), Vector3(-3.0, 0.45, -3.42))
	# Werkzeugwand
	n.box(Vector3(-1.42, 1.62, -3.05), Vector3(1.0, 0.8, 0.05), wood.lightened(0.22))
	for i in 5:
		var x := -1.80 + i * 0.19
		n.box(Vector3(x, 1.60 - 0.04 * (i % 2), -3.09), Vector3(0.035, 0.34 + 0.08 * (i % 3), 0.03), Models.STEEL if i % 2 == 0 else wood)
		n.box(Vector3(x, 1.80 + 0.03 * (i % 3), -3.09), Vector3(0.10, 0.06, 0.035), Models.STEEL.darkened(0.2))
	Buildings.stamp(n, "barrel1", Buildings.at(-4.75, 0, -3.42))
	Buildings.stamp(n, "tyres", Buildings.at(5.55, 0, -2.3))
	Buildings.stamp(n, "barrel0", Buildings.at(5.42, 0, -1.3))
	Buildings.stamp(n, "barrel2", Buildings.at(5.46, 0, -0.62))
	_bump(Vector3(0.9, 1.0, 2.6), Vector3(5.5, 0.5, -1.5))
	# Schild auf dem Dach
	for x: float in [-2.6, 2.6]:
		n.cyl(Vector3(x, 3.45, -3.40), Vector3(x, 4.55, -3.40), 0.05, 0.05, Models.STEEL, 5)
	_k.box(Vector3(0, 4.18, -3.48), Vector3(6.4, 0.86, 0.08), Models.CREAM)
	n.box(Vector3(0, 4.18, -3.47), Vector3(6.6, 1.02, 0.07), Buildings.RED)
	_sign("WERKSTATT MSAFIRI", Vector3(0, 4.18, -3.54), 0.54, Color(0.30, 0.16, 0.10))
	n.cyl(Vector3(-4.0, 3.6, 1.2), Vector3(-4.0, 5.1, 1.2), 0.09, 0.09, Models.STEEL.darkened(0.25), 7)
	n.cyl(Vector3(-4.0, 5.12, 1.2), Vector3(-4.0, 5.26, 1.2), 0.18, 0.04, Models.STEEL, 7)


func _pumps(f: Vector3) -> void:
	_place(f, _face(f))
	var red := Buildings.RED
	_k.box(Vector3(0, -0.1, 0), Vector3(3.4, 0.6, 1.2), Color(0.66, 0.62, 0.56))
	for sx: float in [-0.9, 0.9]:
		_k.box(Vector3(sx, 0.95, 0), Vector3(0.6, 1.5, 0.45), red)
		_n.box(Vector3(sx, 0.30, 0), Vector3(0.70, 0.12, 0.55), Models.DARK)
		_n.bevel(Vector3(sx, 1.02, 0), Vector3(0.66, 1.40, 0.50), 0.05, red)
		_n.bevel(Vector3(sx, 1.80, 0), Vector3(0.70, 0.26, 0.40), 0.05, Models.CREAM)
		_g.blob(Vector3(sx, 2.06, 0), Vector3(0.17, 0.17, 0.17), Color(0.97, 0.93, 0.80), 9, 5, 0.0)
		for s: float in [-1.0, 1.0]:
			_n.box(Vector3(sx, 1.38, s * 0.26), Vector3(0.48, 0.38, 0.03), Models.CREAM)
			_g.box(Vector3(sx, 1.44, s * 0.28), Vector3(0.36, 0.14, 0.02), Color(0.26, 0.32, 0.30))
			for i in 4:
				_n.box(Vector3(sx - 0.12 + i * 0.08, 1.44, s * 0.292), Vector3(0.045, 0.09, 0.008), Color(0.93, 0.88, 0.70))
			_n.box(Vector3(sx, 0.72, s * 0.255), Vector3(0.42, 0.40, 0.02), red.darkened(0.18))
			_n.box(Vector3(sx, 1.80, s * 0.205), Vector3(0.36, 0.10, 0.02), red)
		# Schlauch und Zapfpistole
		_n.box(Vector3(sx + 0.36, 1.18, 0), Vector3(0.10, 0.26, 0.12), Models.DARK)
		_n.box(Vector3(sx + 0.40, 1.34, -0.04), Vector3(0.06, 0.12, 0.22), Models.STEEL, Vector3(0.5, 0, 0))
		var pts: Array[Vector3] = [Vector3(sx + 0.38, 1.10, 0.02), Vector3(sx + 0.46, 0.62, 0.06), Vector3(sx + 0.47, 0.42, 0.14), Vector3(sx + 0.45, 0.62, 0.22), Vector3(sx + 0.35, 1.52, 0.16)]
		for i in 4:
			_n.cyl(pts[i], pts[i + 1], 0.022, 0.022, Models.DARK, 5)
	for sx: float in [-1.5, 1.5]:
		_k.box(Vector3(sx, 1.7, 0), Vector3(0.12, 3.4, 0.12), Models.CREAM)
		_n.box(Vector3(sx, 0.65, 0), Vector3(0.18, 0.9, 0.18), Color(0.90, 0.70, 0.20))
		for i in 2:
			_n.box(Vector3(sx, 0.45 + 0.36 * i, 0), Vector3(0.19, 0.16, 0.19), Models.DARK)
		for s: float in [-1.0, 1.0]:
			_n.cyl(Vector3(sx, 2.8, 0), Vector3(sx, 3.36, s * 0.9), 0.035, 0.035, Models.CREAM, 5)
	_k.box(Vector3(0, 3.45, 0), Vector3(4.4, 0.16, 3.4), Models.CREAM)
	_k.box(Vector3(0, 3.45, 0), Vector3(4.5, 0.09, 3.5), red)
	for s: float in [-1.0, 1.0]:
		Buildings.tin(_n, Vector3(-2.3 * s, 3.52, 1.8 * s), Vector3(2.3 * s, 3.52, 1.8 * s), Vector3(-2.3 * s, 3.74, 0), Vector3(2.3 * s, 3.74, 0), Color(0.74, 0.70, 0.64), 0.7, 31, 0.32, 2)
		_n.box(Vector3(0, 3.46, 1.76 * s), Vector3(4.6, 0.30, 0.06), Models.CREAM)
		_n.box(Vector3(0, 3.40, 1.79 * s), Vector3(4.6, 0.11, 0.04), red)
		_n.box(Vector3(2.28 * s, 3.46, 0), Vector3(0.06, 0.30, 3.5), Models.CREAM)
		_g.box(Vector3(0.9 * s, 3.34, 0), Vector3(0.9, 0.05, 0.16), Color(0.96, 0.94, 0.86))
	_box_solid(Vector3(3.2, 1.8, 0.8), Vector3(0, 0.9, 0))


func _station(rng: RandomNumberGenerator) -> void:
	_pumps(_free_spot(rng, 9.0, 13.0, 5.0))
	var red := Color(0.78, 0.22, 0.14)
	var p := _free_spot(rng, 17.0, 23.0, 7.0)
	_house(p, Vector3(6.5, 2.9, 4.5), Models.CREAM, red, _face(p))
	_k.box(Vector3(0, 2.55, -2.32), Vector3(6.5, 0.4, 0.1), red)
	_shop_fine(Vector3(6.5, 2.9, 4.5), info.name)
	# Hohes Schild, von der Piste aus zu sehen
	var m := _free_spot(rng, 9.0, 14.0, 3.0)
	_place(m, _face(m))
	_k.cyl(Vector3(0, -0.3, 0), Vector3(0, 6.4, 0), 0.13, 0.10, Models.STEEL, 8)
	_k.box(Vector3(0, 5.6, 0), Vector3(2.6, 1.5, 0.2), red)
	_g.box(Vector3(0, 5.6, 0), Vector3(2.35, 1.25, 0.24), Models.CREAM)
	for i in 4:
		var d := Vector3(cos(i * PI * 0.5 + 0.8), 0, sin(i * PI * 0.5 + 0.8))
		_n.frustum(Vector3(0, -0.1, 0) + d * 0.22, Vector2(0.10, 0.10), Vector2(0.03, 0.03), 0.65, Models.STEEL.darkened(0.15), Vector2(-d.x, -d.z) * 0.10)
	_n.cyl(Vector3(0, -0.2, 0), Vector3(0, 0.12, 0), 0.52, 0.46, Color(0.62, 0.57, 0.50), 8)
	for i in 3:
		_n.cyl(Vector3(0, 1.2 + i * 0.5, 0), Vector3(0, 1.45 + i * 0.5, 0), 0.135, 0.135, red if i % 2 == 0 else Models.CREAM, 8)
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
			_place(q + Vector3(cos(j * TAU / 3.0), 0, sin(j * TAU / 3.0)) * 0.42, j * 1.7)
			var c: Color = [red, Color(0.24, 0.40, 0.46), Color(0.80, 0.58, 0.20)][(i + j) % 3]
			_k.cyl(Vector3(0, -0.1, 0), Vector3(0, 0.87, 0), 0.27, 0.27, c, 8, c.darkened(0.2))
			Buildings.stamp(_n, "barrel%d" % [(i + j) % 3])
		_place(q, 0.0)
		_cyl_solid(0.72, 0.95)


## Laden der Tankstelle: Schaufenster, Vordach, Eistruhe, Gasflaschen
func _shop_fine(size: Vector3, title: String) -> void:
	var n := _n
	var red := Buildings.RED
	var cream := Models.CREAM
	Buildings.dress(n, size, Color(0.62, 0.55, 0.47), Color(0.86, 0.78, 0.60), cream.darkened(0.10))
	Buildings.tin_roof(n, size, Color(0.72, 0.34, 0.26), 0.55, 17)
	Buildings.door(n, Buildings.at(0, 0, -2.25), 1.0, 2.0, Color(0.30, 0.44, 0.46), cream)
	Buildings.window(n, _g, Buildings.at(2.05, 1.50, -2.25), 1.7, 1.1, red.darkened(0.1))
	Buildings.window(n, _g, Buildings.at(-2.05, 1.60, -2.25), 1.1, 0.85, red.darkened(0.1), Color(0.30, 0.44, 0.46))
	for sx: float in [-1.0, 1.0]:
		Buildings.window(n, _g, Buildings.at(sx * 3.25, 1.6, 0.3, -sx * PI * 0.5), 0.9, 0.8, cream)
	Buildings.window(n, _g, Buildings.at(0, 1.6, 2.25, PI), 0.9, 0.8, cream)
	# Waren im Schaufenster
	for i in 7:
		n.box(Vector3(1.38 + i * 0.22, 1.10 + 0.03 * (i % 2), -2.29), Vector3(0.13, 0.20 + 0.06 * (i % 3), 0.015), [red, Color(0.90, 0.68, 0.22), Color(0.26, 0.50, 0.34), Color(0.24, 0.44, 0.60)][i % 4])
	# Markise aus Streifen
	for i in 10:
		var x := -3.2 + i * 0.64
		var c := red if i % 2 == 0 else cream
		n.hexa([Vector3(x, 2.12, -3.45), Vector3(x + 0.64, 2.12, -3.45), Vector3(x + 0.64, 2.36, -2.3), Vector3(x, 2.36, -2.3), Vector3(x, 2.16, -3.45), Vector3(x + 0.64, 2.16, -3.45), Vector3(x + 0.64, 2.41, -2.3), Vector3(x, 2.41, -2.3)] as Array[Vector3], c)
		n.tri_n(Vector3(x, 2.14, -3.46), Vector3(x + 0.64, 2.14, -3.46), Vector3(x + 0.32, 1.94, -3.47), c.darkened(0.06), Vector3.FORWARD)
	for sx: float in [-3.1, -0.95, 0.95, 3.1]:
		n.cyl(Vector3(sx, 2.12, -3.36), Vector3(sx, 1.72, -2.3), 0.028, 0.028, Models.STEEL, 5)
	_k.box(Vector3(0, 3.42, -2.98), Vector3(4.6, 0.66, 0.08), cream)
	n.box(Vector3(0, 3.42, -2.96), Vector3(4.76, 0.80, 0.07), red)
	for x: float in [-1.8, 1.8]:
		n.box(Vector3(x, 3.35, -2.88), Vector3(0.07, 0.95, 0.07), Models.STEEL)
	_sign(title.to_upper(), Vector3(0, 3.42, -3.03), 0.38, red.darkened(0.2))
	# Eistruhe, Bank, Getränkekisten
	n.bevel(Vector3(2.5, 0.48, -2.66), Vector3(1.1, 0.84, 0.62), 0.04, Color(0.88, 0.90, 0.88))
	n.box(Vector3(2.5, 0.92, -2.66), Vector3(1.0, 0.04, 0.54), Color(0.44, 0.60, 0.68))
	n.box(Vector3(2.5, 0.52, -2.98), Vector3(0.7, 0.24, 0.02), Color(0.22, 0.44, 0.62))
	_bump(Vector3(1.1, 0.9, 0.7), Vector3(2.5, 0.45, -2.66))
	Buildings.stamp(n, "gas", Buildings.at(3.72, 0, 1.4, PI * 0.5))
	_bump(Vector3(0.8, 1.0, 1.3), Vector3(3.72, 0.5, 1.4))
	for i in 5:
		var y := 0.02 + 0.27 * (i / 2)
		n.box(Vector3(-2.75 + 0.50 * (i % 2), y + 0.13, -2.55), Vector3(0.46, 0.25, 0.34), [red, Color(0.86, 0.64, 0.20), Color(0.26, 0.50, 0.34)][i % 3])
		for j in 4:
			n.cyl(Vector3(-2.91 + 0.50 * (i % 2) + j * 0.11, y + 0.24, -2.55), Vector3(-2.91 + 0.50 * (i % 2) + j * 0.11, y + 0.31, -2.55), 0.03, 0.025, Color(0.32, 0.22, 0.14), 5)
	_bump(Vector3(1.1, 0.8, 0.4), Vector3(-2.5, 0.4, -2.55))
	n.cyl(Vector3(-2.4, 3.2, 1.0), Vector3(-2.4, 5.0, 1.0), 0.03, 0.02, Models.STEEL, 5)
	for i in 4:
		n.cyl(Vector3(-2.4 - 0.5 + 0.08 * i, 4.9 - i * 0.16, 1.0), Vector3(-2.4 + 0.5 - 0.08 * i, 4.9 - i * 0.16, 1.0), 0.014, 0.014, Models.STEEL, 3)


func _clinic(rng: RandomNumberGenerator) -> void:
	var p := _free_spot(rng, 23.0, 29.0, 11.0)
	var size := Vector3(12, 3.2, 6)
	_house(p, size, Color(0.94, 0.93, 0.89), Color(0.22, 0.48, 0.45), _face(p))
	_k.box(Vector3(0, 2.75, -3.05), Vector3(0.9, 0.28, 0.08), Color(0.15, 0.55, 0.35))
	_k.box(Vector3(0, 2.75, -3.05), Vector3(0.28, 0.9, 0.09), Color(0.15, 0.55, 0.35))
	_clinic_fine(size)
	for i in 3:
		var q := _free_spot(rng, 20.0, 32.0, 6.0)
		_place(q, _face(q))
		_k.frustum(Vector3(0, 0, 0), Vector2(3.4, 4.2), Vector2(0.1, 4.2), 2.3, Models.CREAM)
		_tent(i)
		_box_solid(Vector3(2.6, 1.8, 4.0), Vector3(0, 0.9, 0))


## Krankenzelt: durchhängende Bahnen, Stangen, Leinen, offener Eingang
func _tent(i: int) -> void:
	var n := _n
	var c := Models.CREAM
	for sx: float in [-1.0, 1.0]:
		for q in 6:
			var z0 := -2.15 + q * 0.7167
			var z1 := z0 + 0.7167
			var s0 := 0.05 * sin(PI * q / 6.0)
			var s1 := 0.05 * sin(PI * (q + 1) / 6.0)
			var col := c.darkened(0.05 * (q % 2))
			var o := Vector3(sx, 0.6, 0)
			n.quad_n(Vector3(sx * 1.76, 0.0, z0), Vector3(sx * 1.76, 0.0, z1), Vector3(sx * 1.30, 0.85, z1), Vector3(sx * 1.30, 0.85, z0), col.darkened(0.05), o)
			n.quad_n(Vector3(sx * 1.30, 0.85, z0), Vector3(sx * 1.30, 0.85, z1), Vector3(0, 2.52 - s1, z1), Vector3(0, 2.52 - s0, z0), col, o)
		n.quad_n(Vector3(sx * 1.775, 0.0, -2.15), Vector3(sx * 1.775, 0.0, 2.15), Vector3(sx * 1.68, 0.17, 2.15), Vector3(sx * 1.68, 0.17, -2.15), Color(0.34, 0.48, 0.42), Vector3(sx, 0.6, 0))
		for z: float in [-2.1, 0.0, 2.1]:
			n.cyl(Vector3(sx * 1.32, 0.86, z), Vector3(sx * 2.25, 0.02, z * 1.12), 0.012, 0.012, Color(0.80, 0.74, 0.62), 3)
			n.cyl(Vector3(sx * 2.22, -0.1, z * 1.12), Vector3(sx * 2.30, 0.16, z * 1.12), 0.022, 0.018, Models.WOOD, 4)
	# Giebel vorn, offen mit zurückgeschlagenen Bahnen
	n.tri_n(Vector3(-1.55, 0, -2.12), Vector3(1.55, 0, -2.12), Vector3(0, 2.38, -2.12), Color(0.16, 0.14, 0.12), Vector3.FORWARD)
	for sx: float in [-1.0, 1.0]:
		n.tri_n(Vector3(sx * 1.72, 0, -2.17), Vector3(0, 2.46, -2.17), Vector3(sx * 0.85, 0.0, -2.26), c.darkened(0.08), Vector3.FORWARD)
		n.cyl(Vector3(0, -0.1, sx * 2.19), Vector3(0, 2.62, sx * 2.19), 0.035, 0.03, Models.WOOD, 5)
	n.tri_n(Vector3(-1.72, 0, 2.13), Vector3(1.72, 0, 2.13), Vector3(0, 2.46, 2.13), c.darkened(0.10), Vector3.BACK)
	# Feldbett im Dunkeln und Kreuz auf der Bahn
	n.box(Vector3(0.0, 0.42, -2.16), Vector3(0.62, 0.09, 0.05), Color(0.70, 0.78, 0.76))
	n.box(Vector3(0.0, 0.52, -2.17), Vector3(0.34, 0.10, 0.04), Color(0.92, 0.92, 0.88))
	for sx: float in [-1.0, 1.0]:
		var was := n.xf
		n.xf = was * Transform3D(Basis(Vector3.BACK, sx * -0.905), Vector3(sx * 0.70, 1.665, 0.0))
		n.box(Vector3.ZERO, Vector3(0.62, 0.03, 0.2), Color(0.15, 0.55, 0.35))
		n.box(Vector3.ZERO, Vector3(0.2, 0.032, 0.62), Color(0.15, 0.55, 0.35))
		n.xf = was
	if i == 0:
		Buildings.stamp(n, "crate", Buildings.at(1.1, 0, -2.75, 0.3))


## Klinik: Veranda mit Bänken, Solarplatten, Blumenkästen
func _clinic_fine(size: Vector3) -> void:
	var n := _n
	var white := Color(0.94, 0.93, 0.89)
	var green := Color(0.22, 0.48, 0.45)
	Buildings.dress(n, size, Color(0.60, 0.53, 0.46), Color(0.52, 0.70, 0.64), white)
	Buildings.tin_roof(n, size, green.lightened(0.06), 0.28, 23)
	Buildings.door(n, Buildings.at(0, 0, -3.0), 1.1, 2.0, Color(0.88, 0.90, 0.86), green, 2)
	n.box(Vector3(0, 1.55, -3.13), Vector3(0.62, 0.4, 0.02), Buildings.GLASS)
	n.cyl(Vector3(0, 2.75, -3.06), Vector3(0, 2.75, -3.02), 0.66, 0.66, Color(0.97, 0.96, 0.92), 14)
	for x: float in [-4.4, -2.2, 2.2, 4.4]:
		Buildings.window(n, _g, Buildings.at(x, 1.62, -3.0), 1.0, 0.9, green)
		Buildings.window(n, _g, Buildings.at(x, 1.62, 3.0, PI), 1.0, 0.8, green)
	for sx: float in [-1.0, 1.0]:
		Buildings.window(n, _g, Buildings.at(sx * 6.0, 1.62, 0, -sx * PI * 0.5), 1.0, 0.8, green)
		# Veranda in zwei Hälften, der Eingang mit dem Kreuz bleibt frei
		var x0 := sx * 3.75
		n.box(Vector3(x0, 0.02, -3.95), Vector3(4.7, 0.10, 1.9), Color(0.66, 0.60, 0.53))
		var l := x0 - 2.45
		var r := x0 + 2.45
		Buildings.tin(n, Vector3(l, 2.24, -5.1), Vector3(r, 2.24, -5.1), Vector3(l, 2.62, -3.05), Vector3(r, 2.62, -3.05), green.lightened(0.12), 0.35, 33, 0.33, 2)
		n.quad_n(Vector3(l, 2.22, -5.1), Vector3(r, 2.22, -5.1), Vector3(r, 2.60, -3.05), Vector3(l, 2.60, -3.05), Color(0.42, 0.40, 0.36), Vector3.DOWN)
		n.box(Vector3(x0, 2.18, -5.02), Vector3(4.9, 0.12, 0.09), white)
		for x: float in [-2.25, 0.0, 2.25]:
			n.box(Vector3(x0 + x, 1.08, -4.98), Vector3(0.12, 2.16, 0.12), white)
			n.box(Vector3(x0 + x, 0.2, -4.98), Vector3(0.20, 0.36, 0.20), green)
			for s: float in [-1.0, 1.0]:
				if absf(x + s) < 2.6:
					n.cyl(Vector3(x0 + x, 1.80, -4.98), Vector3(x0 + x + s * 0.34, 2.14, -4.98), 0.03, 0.03, white, 4)
			_bump(Vector3(0.16, 2.0, 0.16), Vector3(x0 + x, 1.0, -4.98))
		Buildings.stamp(n, "bench", Buildings.at(sx * 3.3, 0.06, -3.36, PI))
		Buildings.stamp(n, "flowers", Buildings.at(sx * 5.1, 0.06, -4.75))
	# Solarplatten auf der vorderen Dachfläche
	var was := n.xf
	n.xf = was * Transform3D(Basis(Vector3.RIGHT, -0.299), Vector3(0, 3.80, -1.95))
	for i in 4:
		var x := -4.2 + i * 1.32 + (2.6 if i > 1 else 0.0)
		n.box(Vector3(x, 0.07, 0), Vector3(1.24, 0.06, 1.9), Color(0.78, 0.80, 0.80))
		n.box(Vector3(x, 0.085, 0), Vector3(1.14, 0.06, 1.8), Color(0.10, 0.16, 0.30))
		for j in 3:
			n.box(Vector3(x, 0.09, -0.45 + j * 0.45), Vector3(1.14, 0.056, 0.02), Color(0.40, 0.48, 0.60))
		n.box(Vector3(x, 0.09, 0), Vector3(0.02, 0.056, 1.8), Color(0.40, 0.48, 0.60))
	n.xf = was


func _ranger(rng: RandomNumberGenerator) -> void:
	var p := _free_spot(rng, 23.0, 28.0, 9.0)
	var size := Vector3(8, 3.0, 5.5)
	_house(p, size, Models.WOOD.lightened(0.12), Buildings.STRAW.darkened(0.06), _face(p))
	_ranger_fine(size)
	var t := _free_spot(rng, 20.0, 30.0, 6.0)
	_place(t, _face(t))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_k.cyl(Vector3(q.x * 1.5, -0.3, q.y * 1.5), Vector3(q.x * 1.1, 6.0, q.y * 1.1), 0.12, 0.1, Models.WOOD, 5)
	_k.box(Vector3(0, 6.0, 0), Vector3(3.2, 0.15, 3.2), Models.WOOD.lightened(0.1))
	for s: Array in [[Vector3(0, 6.5, -1.5), Vector3(3.2, 0.7, 0.08)], [Vector3(0, 6.5, 1.5), Vector3(3.2, 0.7, 0.08)], [Vector3(1.5, 6.5, 0), Vector3(0.08, 0.7, 3.2)], [Vector3(-1.5, 6.5, 0), Vector3(0.08, 0.7, 3.2)]]:
		_k.box(s[0], s[1], Models.WOOD)
	_k.frustum(Vector3(0, 8.0, 0), Vector2(4.2, 4.2), Vector2(0.2, 0.2), 1.3, Buildings.STRAW.darkened(0.06))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_k.box(Vector3(q.x * 1.4, 7.1, q.y * 1.4), Vector3(0.1, 2.0, 0.1), Models.WOOD)
	_tower_fine()
	_box_solid(Vector3(3.0, 6.0, 3.0), Vector3(0, 3.0, 0))


## Blockhaus: Rundhölzer, Strohdach, Vordach mit Büffelschädel, Funkmast
func _ranger_fine(size: Vector3) -> void:
	var n := _n
	var wood := Models.WOOD
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	n.box(Vector3(0, 0.08, 0), Vector3(size.x + 0.4, 0.40, size.z + 0.4), Color(0.56, 0.49, 0.43))
	for i in 9:
		var y := 0.40 + i * 0.30
		var c := wood.lightened(0.14 + 0.05 * ((i * 5) % 4))
		for s: float in [-1.0, 1.0]:
			n.cyl(Vector3(-hx - 0.32, y, s * hz), Vector3(hx + 0.32, y, s * hz), 0.165, 0.155, c, 6, c.lightened(0.25))
			n.cyl(Vector3(s * hx, y - 0.15, -hz - 0.32), Vector3(s * hx, y - 0.15, hz + 0.32), 0.16, 0.165, c.darkened(0.06), 6, c.lightened(0.25))
	var cream := Color(0.90, 0.84, 0.68)
	var green := Color(0.24, 0.40, 0.26)
	Buildings.door(n, Buildings.at(0, 0, -hz - 0.14), 1.0, 2.0, green, cream)
	for sx: float in [-1.0, 1.0]:
		Buildings.window(n, _g, Buildings.at(sx * 2.55, 1.55, -hz - 0.14), 1.0, 0.85, cream, green)
		Buildings.window(n, _g, Buildings.at(sx * 2.0, 1.55, hz + 0.14, PI), 0.9, 0.8, cream)
		Buildings.window(n, _g, Buildings.at(sx * (hx + 0.14), 1.55, 0, -sx * PI * 0.5), 0.9, 0.8, cream)
	var j := 0
	for q: Array in Buildings._slopes(size):
		Buildings.flat_thatch(n, q[0], q[1], q[2], q[3], 5, 22, 60 + j)
		j += 1
	n.cyl(Vector3(-hx - 0.4, size.y + 1.18, 0), Vector3(hx + 0.4, size.y + 1.18, 0), 0.17, 0.17, Buildings.OLD_STRAW, 7)
	for i in 7:
		n.cyl(Vector3(-hx + i * size.x / 6.0, size.y + 0.98, -0.32), Vector3(-hx + i * size.x / 6.0 + 0.1, size.y + 1.46, 0.10), 0.035, 0.03, wood, 4)
	# Kleines Vordach, darüber der Schädel
	for sx: float in [-1.0, 1.0]:
		n.cyl(Vector3(sx * 1.15, 2.30, -hz - 1.25), Vector3(sx * 1.15, 1.45, -hz - 0.15), 0.055, 0.05, wood, 5)
	n.box(Vector3(0, 2.33, -hz - 1.2), Vector3(2.7, 0.12, 0.10), wood)
	Buildings.flat_thatch(n, Vector3(-1.45, 2.34, -hz - 1.42), Vector3(1.45, 2.34, -hz - 1.42), Vector3(-1.45, 2.74, -hz - 0.10), Vector3(1.45, 2.74, -hz - 0.10), 2, 9, 71)
	n.quad_n(Vector3(-1.45, 2.36, -hz - 1.38), Vector3(1.45, 2.36, -hz - 1.38), Vector3(1.45, 2.74, -hz - 0.10), Vector3(-1.45, 2.74, -hz - 0.10), Color(0.26, 0.20, 0.14), Vector3.DOWN)
	_k.box(Vector3(0, 3.42, -hz - 0.86), Vector3(4.6, 0.62, 0.08), green)
	n.box(Vector3(0, 3.42, -hz - 0.84), Vector3(4.76, 0.76, 0.07), cream)
	for x: float in [-1.7, 1.7]:
		n.box(Vector3(x, 3.30, -hz - 0.76), Vector3(0.07, 0.9, 0.07), wood)
	_sign("RANGERSTATION", Vector3(0, 3.42, -hz - 0.91), 0.40, Color(0.95, 0.90, 0.74))
	Buildings.stamp(n, "skull", Buildings.at(0, 4.14, -hz - 0.88, 0.0, 1.25))
	Buildings.stamp(n, "bench", Buildings.at(2.55, 0, -hz - 0.52, PI))
	_bump(Vector3(1.7, 0.8, 0.5), Vector3(2.55, 0.4, -hz - 0.5))
	Buildings.stamp(n, "wood", Buildings.at(-hx - 0.62, 0, 0.9, PI * 0.5))
	Buildings.stamp(n, "wood", Buildings.at(-hx - 0.62, 0, -0.7, PI * 0.5))
	_bump(Vector3(0.8, 0.9, 3.0), Vector3(-hx - 0.62, 0.4, 0.1))
	# Funkmast mit Abspannung
	n.cyl(Vector3(2.8, 3.6, 0.8), Vector3(2.8, 7.4, 0.8), 0.04, 0.025, Models.STEEL, 5)
	for i in 3:
		var d := Vector3(cos(i * 2.1), 0, sin(i * 2.1))
		n.cyl(Vector3(2.8, 6.2, 0.8), Vector3(2.8, 3.75, 0.6) + d * Vector3(1.1, 0, 0.8), 0.009, 0.009, Models.STEEL, 3)
		n.cyl(Vector3(2.8, 6.9 - i * 0.25, 0.8) - Vector3(0.35, 0, 0), Vector3(2.8, 6.9 - i * 0.25, 0.8) + Vector3(0.35, 0, 0), 0.012, 0.012, Models.STEEL, 3)


## Wachturm: Verstrebung, Dielen, Leiter, Strohdach in Lagen
func _tower_fine() -> void:
	var n := _n
	var wood := Models.WOOD
	for i in 4:
		var b := Basis(Vector3.UP, i * PI * 0.5)
		for r in 3:
			var y0 := 0.35 + r * 1.85
			var y1 := y0 + 1.75
			var w0 := lerpf(1.5, 1.1, y0 / 6.0)
			var w1 := lerpf(1.5, 1.1, y1 / 6.0)
			n.cyl(b * Vector3(-w0, y0, -w0), b * Vector3(w1, y1, -w1), 0.055, 0.05, wood.lightened(0.10), 5)
			n.cyl(b * Vector3(w0, y0, -w0), b * Vector3(-w1, y1, -w1), 0.055, 0.05, wood.lightened(0.04), 5)
			n.cyl(b * Vector3(-w1 - 0.12, y1 + 0.05, -w1), b * Vector3(w1 + 0.12, y1 + 0.05, -w1), 0.065, 0.06, wood.darkened(0.06), 5)
		# Brüstung aus Brettern
		for q in 9:
			n.box(b * Vector3(-1.44 + q * 0.36, 6.50, -1.53), Vector3(0.30, 0.76 + 0.05 * (q % 2), 0.05), wood.lightened(0.06 + 0.04 * ((q * 5 + i) % 4)), Vector3(0, i * PI * 0.5, 0))
		n.box(b * Vector3(0, 6.93, -1.52), Vector3(3.3, 0.08, 0.16), wood.lightened(0.16), Vector3(0, i * PI * 0.5, 0))
		n.cyl(b * Vector3(-1.4, 7.6, -1.4), b * Vector3(-0.9, 8.02, -1.4), 0.04, 0.04, wood, 4)
		n.cyl(b * Vector3(1.4, 7.6, -1.4), b * Vector3(0.9, 8.02, -1.4), 0.04, 0.04, wood, 4)
		Buildings.flat_thatch(n, b * Vector3(-2.2, 7.96, -2.2), b * Vector3(2.2, 7.96, -2.2), b * Vector3(-0.08, 9.34, -0.08), b * Vector3(0.08, 9.34, -0.08), 4, 9, 80 + i)
	for i in 10:
		n.box(Vector3(-1.62 + i * 0.36, 5.90, 0), Vector3(0.33, 0.09, 3.5), wood.lightened(0.05 * (i % 3)))
	n.cyl(Vector3(0, 9.2, 0), Vector3(0, 9.55, 0), 0.20, 0.08, Buildings.OLD_STRAW, 6)
	for sx: float in [-0.24, 0.24]:
		n.cyl(Vector3(sx, -0.1, -2.35), Vector3(sx, 7.0, -1.62), 0.045, 0.04, wood.lightened(0.14), 5)
	for i in 17:
		var t := (i + 0.5) / 17.5
		n.cyl(Vector3(-0.27, 6.8 * t, lerpf(-2.35, -1.64, t)), Vector3(0.27, 6.8 * t, lerpf(-2.35, -1.64, t)), 0.026, 0.026, wood.lightened(0.05), 4)
	_g.cyl(Vector3(0, 7.45, 0), Vector3(0, 7.68, 0), 0.09, 0.11, Color(1.0, 0.86, 0.56), 6)
	n.cyl(Vector3(0, 7.68, 0), Vector3(0, 8.4, 0), 0.06, 0.02, Models.DARK, 5)
	_bump(Vector3(0.6, 2.0, 0.8), Vector3(0, 1.0, -1.95))


## Platz für das Gebäude der Hauptgeschichte: eben, frei und von der Ortsmitte her gut anzufahren
func _make_site() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.seed_value, info.id, "bauplatz"])
	var bs := INF
	for t in 900:
		var a := rng.randf() * TAU
		var d := rng.randf_range(17.0, float(info.r) + (10.0 if t < 600 else 24.0))
		var p := world.ground(info.pos.x + cos(a) * d, info.pos.z + sin(a) * d)
		var need := BuildingSite.R if t < 600 else BuildingSite.R - 0.9
		var score := d + world.slope_at(p.x, p.z) * 260.0
		if score >= bs or world.road_dist(p.x, p.z) < need + 3.6 or world.slope_at(p.x, p.z) > 0.14 or not _site_free(p, need):
			continue
		bs = score
		site_pos = p
	if site_pos == Vector3.INF:
		push_warning("Kein Bauplatz in %s" % info.name)
		return
	site = BuildingSite.new()
	add_child(site)
	site.position = site_pos
	site.rotation.y = _face(site_pos)
	site.setup(self, _site_kind())
	life._taken.append({"p": site_pos, "r": BuildingSite.R})


func _site_free(p: Vector3, r: float) -> bool:
	if clearance(p) < r or world.river_dist(p.x, p.z) < 26.0:
		return false
	if pump_pos != Vector3.INF and WorldGen.flat_dist(p, pump_pos) < r + 4.0:
		return false
	for q in life._taken:
		if WorldGen.flat_dist(q.p, p) < r + float(q.r) * 0.9:
			return false
	for l: Array in [world.waters, world.muds, world.trials]:
		for q: Dictionary in l:
			if WorldGen.flat_dist(q.pos, p) < r + float(q.r) + 8.0:
				return false
	for q in doors:
		if WorldGen.flat_dist(q, p) < r + 1.4:
			return false
	# Haltepunkt und Weg dorthin
	var d := ((info.pos as Vector3) - p) * Vector3(1, 0, 1)
	d = d.normalized()
	for m: float in [6.5, BuildingSite.FRONT, 12.5, 15.5]:
		if clearance(p + d * m) < 2.3 or _tree_near(p + d * m, 2.0):
			return false
	for f in _busy_spots():
		if WorldGen.flat_dist(f, p) < r + 0.5:
			return false
	return not _tree_near(p, r)


func _busy_spots() -> Array:
	var out: Array = []
	for f in life.folk:
		for s: Dictionary in f.plan:
			out.append(s.at)
	return out


func _tree_near(p: Vector3, r: float) -> bool:
	var c := Vector2i(floori(p.x / WorldGen.COL_TILE), floori(p.z / WorldGen.COL_TILE))
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o: Dictionary in world.colliders.get(c + Vector2i(x, y), []):
				if WorldGen.flat_dist(o.pos, p) < r + float(o.r) + 0.4:
					return true
	return false


func _site_kind() -> String:
	if not world.has_meta("aufbau"):
		world.set_meta("aufbau", Campaign.new(world))
	return str((world.get_meta("aufbau") as Campaign).at_place(info.id).get("kind", "hall"))


## Baustand des Brunnens zeigen, 0 = abgesteckt
func set_pump(stage: int) -> void:
	if pump_pos == Vector3.INF:
		return
	if pump == null:
		pump = WindPump.new()
		add_child(pump)
		pump.position = pump_pos
		pump.rotation.y = _face(pump_pos)
		_place(pump_pos, _face(pump_pos))
		_box_solid(Vector3(3.2, 2.0, 3.2), Vector3(0, 1.0, 0))
		life._make_grid()
	pump.build(stage)


## Wer Waren annimmt und übergibt; alle anderen gehören zu VillageLife
func _people(_rng: RandomNumberGenerator) -> void:
	var role: String = {"clinic": "doctor", "ranger": "ranger"}.get(info.kind, "")
	var host := Person.new()
	host.setup(int(info.id) * 5 + 1, role)
	host.position = yard_pos
	host.rotation.y = _face(yard_pos)
	add_child(host)


## Dorfbrunnen: gemauerter Ring, Kurbel mit Seil und Eimer, Strohdach
func _well() -> void:
	var stone := Color(0.60, 0.50, 0.42)
	_k.cyl(Vector3.ZERO, Vector3(0, 0.8, 0), 0.94, 0.94, stone, 9, Color(0.18, 0.30, 0.36))
	for r in 4:
		for i in 13:
			var a := TAU * (i + 0.5 * (r % 2)) / 13.0
			_n.box(Vector3(cos(a) * 0.94, 0.10 + r * 0.20, sin(a) * 0.94), Vector3(0.22, 0.185, 0.45), stone.darkened(0.05 * ((i * 5 + r * 3) % 4)).lightened(0.04 * r), Vector3(0, -a, 0))
	for i in 13:
		var a := TAU * i / 13.0
		_n.box(Vector3(cos(a) * 0.92, 0.85, sin(a) * 0.92), Vector3(0.34, 0.08, 0.47), Color(0.72, 0.63, 0.53), Vector3(0, -a, 0))
	for sx: float in [-0.9, 0.9]:
		_k.box(Vector3(sx, 1.1, 0), Vector3(0.12, 2.2, 0.12), Models.WOOD)
		_n.cyl(Vector3(sx, 1.45, 0), Vector3(sx, 2.08, 0.48), 0.035, 0.035, Models.WOOD, 4)
		_n.cyl(Vector3(sx, 1.45, 0), Vector3(sx, 2.08, -0.48), 0.035, 0.035, Models.WOOD, 4)
	_k.frustum(Vector3(0, 2.1, 0), Vector2(2.4, 1.6), Vector2(2.4, 0.1), 0.5, Buildings.STRAW)
	for s: float in [-1.0, 1.0]:
		Buildings.flat_thatch(_n, Vector3(-1.3 * s, 2.06, 0.92 * s), Vector3(1.3 * s, 2.06, 0.92 * s), Vector3(-1.25 * s, 2.66, 0.0), Vector3(1.25 * s, 2.66, 0.0), 3, 10, 9)
	_n.cyl(Vector3(-1.02, 1.62, 0), Vector3(1.06, 1.62, 0), 0.06, 0.06, Models.WOOD.lightened(0.12), 6)
	for i in 4:
		_n.cyl(Vector3(-0.14 + i * 0.07, 1.62, 0), Vector3(-0.08 + i * 0.07, 1.62, 0), 0.085, 0.085, Color(0.78, 0.68, 0.48), 7)
	_n.cyl(Vector3(1.06, 1.62, 0), Vector3(1.06, 1.34, 0.12), 0.025, 0.025, Models.STEEL, 4)
	_n.cyl(Vector3(1.04, 1.34, 0.12), Vector3(1.22, 1.34, 0.12), 0.03, 0.03, Models.WOOD, 5)
	_n.cyl(Vector3(0.0, 1.60, 0.07), Vector3(0.0, 1.18, 0.07), 0.012, 0.012, Color(0.78, 0.68, 0.48), 3)
	_n.cyl(Vector3(0.0, 0.92, 0.07), Vector3(0.0, 1.16, 0.07), 0.11, 0.14, Color(0.50, 0.52, 0.52), 8, Color(0.20, 0.32, 0.38))


# --- Kleinkram ------------------------------------------------------------------

## Freier Platz für Deko: niemandem im Weg, weder Leuten noch dem Wagen
func _open(p: Vector3, r: float, wall := 0.7) -> bool:
	if world.road_dist(p.x, p.z) < r + 5.0 or world.slope_at(p.x, p.z) > 0.2 or clearance(p) < r + wall:
		return false
	if WorldGen.flat_dist(p, yard_pos) < r + 10.0 or WorldGen.flat_dist(p, board_pos) < r + 7.0 or WorldGen.flat_dist(p, info.pos) < 17.0:
		return false
	if pump_pos != Vector3.INF and WorldGen.flat_dist(p, pump_pos) < r + 4.5:
		return false
	if site != null and (WorldGen.flat_dist(p, site_pos) < r + BuildingSite.R + 1.2 or WorldGen.flat_dist(p, site.drop()) < r + 4.5):
		return false
	for d in doors:
		if WorldGen.flat_dist(p, d) < r + 1.6:
			return false
	for q in life._taken:
		if WorldGen.flat_dist(p, q.p) < r + float(q.r) + 0.4:
			return false
	return not _busy(p, r + 0.6)


## Arbeitet dort jemand?
func _busy(p: Vector3, r: float) -> bool:
	for f in life.folk:
		for s: Dictionary in f.plan:
			if WorldGen.flat_dist(p, s.at) < r:
				return true
	return false


## Teil auf den ersten freien der angebotenen Plätze stellen (Koordinaten zum Haus)
func _prop(name: String, spots: Array, r: float, size := Vector3.ZERO, turn := 0.0) -> bool:
	for q: Vector2 in spots:
		var g := _home * Vector3(q.x, 0, q.y)
		g = world.ground(g.x, g.z)
		if not _open(g, r):
			continue
		_place(g, _home.basis.get_euler().y + turn)
		Buildings.stamp(_n, name)
		if size != Vector3.ZERO:
			_box_solid(size, Vector3(0, size.y * 0.5, 0))
		return true
	return false


## Alles, was erst nach dem Dorfleben dazukommt. Danach wird dessen Wegenetz neu gerechnet.
func _furnish() -> void:
	for q in _late:
		_k.xf = q.xf
		var at: Vector3 = (q.xf as Transform3D) * (q.local as Vector3)
		var half := Vector2(q.size.x, q.size.z).length() * 0.5
		var free := not _busy(at, half + 0.45)
		for d in doors:
			free = free and WorldGen.flat_dist(at, d) > half + 0.5
		if free:
			_box_solid(q.size, q.local)
		else:
			var b := BoxShape3D.new()
			b.size = q.size
			_solid(b, q.local)
	match info.kind:
		"village":
			for h in _huts:
				_yard_of(h)
			for i in 3:
				_loose(["cart", "oven", "bike"][i], [1.6, 0.8, 0.8][i], [Vector3(1.5, 1.1, 2.2), Vector3(1.4, 1.0, 1.4), Vector3.ZERO][i])
		"garage":
			_prop("tank", [Vector2(-7.2, 1.0), Vector2(7.6, 1.6), Vector2(-3, 5.4), Vector2(3, 5.4)], 1.2, Vector3(1.8, 2.4, 1.8))
			_wreck()
		"fuel":
			_prop("tank", [Vector2(-5.2, 0.8), Vector2(0, 4.6), Vector2(5.8, 0.5)], 1.2, Vector3(1.8, 2.4, 1.8))
			_loose("bike", 0.8, Vector3.ZERO)
		"clinic":
			_prop("tank", [Vector2(8.0, 0.5), Vector2(-8.0, 0.5), Vector2(3, 5.4), Vector2(-3, 5.4)], 1.2, Vector3(1.8, 2.4, 1.8))
			_prop("flag", [Vector2(-7.4, -4.4), Vector2(7.4, -4.4), Vector2(-9.0, -2.0), Vector2(9.0, -2.0)], 0.7, Vector3(0.6, 2.0, 0.6))
		"ranger":
			_prop("flag", [Vector2(-5.4, -4.6), Vector2(5.4, -4.6), Vector2(-7.4, -3.0), Vector2(7.4, -3.0)], 0.7, Vector3(0.6, 2.0, 0.6))
			_prop("map", [Vector2(6.0, -3.0), Vector2(-6.4, -3.0), Vector2(7.4, 0.0), Vector2(-7.6, 0.0)], 1.0, Vector3(2.1, 2.0, 0.3))
			if _prop("sign_animals", [Vector2(-8.6, -3.2), Vector2(8.6, -3.2), Vector2(-6.4, -5.2), Vector2(6.4, -5.2), Vector2(9.0, 1.0), Vector2(-9.0, 1.5)], 1.0, Vector3(1.8, 1.8, 0.2)):
				_sign("KEINE\nTROPHÄEN", Vector3(0.36, 1.46, -0.052), 0.21, Buildings.RED.darkened(0.15))
			_prop("tank", [Vector2(1.5, 5.0), Vector2(-2.5, 5.0), Vector2(6.8, 2.4)], 1.2, Vector3(1.8, 2.4, 1.8))
	life._make_grid()


## Ein einzelnes Stück am Rand des Ortes
func _loose(name: String, r: float, size: Vector3) -> void:
	for t in 60:
		var a := _deko.randf() * TAU
		var d := _deko.randf_range(20.0, float(info.r) - 5.0)
		var p := world.ground(info.pos.x + cos(a) * d, info.pos.z + sin(a) * d)
		if _open(p, r):
			_place(p, _deko.randf() * TAU)
			Buildings.stamp(_n, name)
			if size != Vector3.ZERO:
				_box_solid(size, Vector3(0, size.y * 0.5, 0))
			return


## Hof einer Hütte: hinten Speicher, Holz, Hühner oder Zaun, an der Wand Krüge und Körbe
func _yard_of(h: Dictionary) -> void:
	var r: float = h.r
	var b := Basis(Vector3.UP, h.yaw)
	var what := _deko.randi() % 5
	var pick: Array = [["granary", 1.0, Vector3(1.7, 2.0, 1.7)], ["wood", 0.8, Vector3(1.4, 0.8, 0.8)], ["coop", 0.9, Vector3(1.3, 1.2, 0.9)], ["rack", 1.0, Vector3(2.0, 1.6, 0.5)], ["fence", 0.0, Vector3.ZERO]][what]
	if what < 4:
		for t in 6:
			var a := PI * 0.5 + _deko.randf_range(-1.3, 1.3)
			var d := r + float(pick[1]) + _deko.randf_range(1.0, 2.0)
			var p: Vector3 = (h.p as Vector3) + b * Vector3(cos(a) * d, 0, sin(a) * d)
			p = world.ground(p.x, p.z)
			if _open(p, pick[1]):
				_place(p, float(h.yaw) + _deko.randf_range(-0.4, 0.4))
				if what == 0:
					_k.cyl(Vector3(0, 0.8, 0), Vector3(0, 1.95, 0), 0.76, 0.84, Color(0.70, 0.54, 0.33), 8)
					_k.cyl(Vector3(0, 1.95, 0), Vector3(0, 2.8, 0), 1.2, 0.06, Buildings.STRAW.darkened(0.06), 8)
				Buildings.stamp(_n, pick[0])
				_box_solid(pick[2], Vector3(0, float(pick[2].y) * 0.5, 0))
				break
	if what == 4 or _deko.randf() < 0.35:
		# Zaun aus Ästen im Bogen hinter der Hütte
		var fr := r + 2.6
		var n := 7
		var ok: Array[Transform3D] = []
		for i in n:
			var a := PI * 0.5 + (i - (n - 1) * 0.5) * 1.80 / fr
			var p: Vector3 = (h.p as Vector3) + b * Vector3(cos(a) * fr, 0, sin(a) * fr)
			p = world.ground(p.x, p.z)
			if _open(p, 0.5, 0.42):
				ok.append(Transform3D(Basis(Vector3.UP, float(h.yaw) - a + PI * 0.5), p))
		for x in ok:
			_place(x.origin, x.basis.get_euler().y)
			Buildings.stamp(_n, "fence")
			_box_solid(Vector3(1.7, 1.0, 0.16), Vector3(0, 0.5, 0))
	# Kleines dicht an der Wand
	for i in _deko.randi_range(2, 4):
		var a := -PI * 0.5 + (0.75 + _deko.randf() * 1.6) * (1.0 if i % 2 == 0 else -1.0)
		var kind: String = ["jugs", "basket", "stool", "jug", "crate", "sacks"][_deko.randi() % 6]
		var p: Vector3 = (h.p as Vector3) + b * Vector3(cos(a), 0, sin(a)) * (r + 0.42)
		p = world.ground(p.x, p.z)
		if not _busy(p, 0.7):
			_place(p, float(h.yaw) - a - PI * 0.5 + _deko.randf_range(-0.3, 0.3))
			Buildings.stamp(_n, kind, Buildings.at(0, 0, 0, 0.0, 0.85))


## Ausgeschlachteter Wagen auf Holzklötzen neben der Werkstatt
func _wreck() -> void:
	for q: Vector2 in [Vector2(9.2, 0.5), Vector2(-9.0, 1.0), Vector2(0, 7.0), Vector2(8.5, 5.0), Vector2(-8.5, 5.0)]:
		var g := _home * Vector3(q.x, 0, q.y)
		g = world.ground(g.x, g.z)
		if _open(g, 2.2):
			_place(g, _home.basis.get_euler().y + 0.5)
			Buildings.stamp(_n, "wreck")
			_box_solid(Vector3(1.7, 1.2, 3.8), Vector3(0, 0.6, 0))
			return
