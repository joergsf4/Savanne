class_name BuildingSite
extends Node3D
## Bauplatz in einem Ort für ein Gebäude der Hauptgeschichte. Vorne ist -Z, dort hält der Wagen.
##   -1 noch nichts zu sehen   0 Bauschild   1 abgesteckt   2 Baulager   3 Rohbau mit Gerüst   4 fertig

const R := 6.4                ## so viel Platz braucht der Bau ringsum
const FRONT := 9.4            ## Haltepunkt vor der Mitte

var kind := ""
var place: Settlement
var stage := -2
var crew := SiteCrew.new()
var _vis: Array[Node3D] = []
var _body := StaticBody3D.new()
var _solid: Array = []        ## [Größe, Mitte] für Wagen und Leute
var _late := false            ## Körper erst einsetzen, wenn der Wagen weg ist
var _turn: Node3D             ## dreht sich im Wind
var _fans: Array[Dictionary] = []


func setup(s: Settlement, k: String) -> void:
	place = s
	kind = k
	add_child(_body)
	add_child(crew)
	set_process(false)


func drop() -> Vector3:
	var p := transform * Vector3(0, 0, -FRONT)
	return place.world.ground(p.x, p.z)


func build(st: int, arrivals: Array = []) -> void:
	if st == stage:
		return
	stage = st
	for n in _vis:
		n.queue_free()
	_vis.clear()
	_solid = []
	_turn = null
	var k := MeshKit.new()
	var n := MeshKit.new()
	var g := MeshKit.new()
	k.jitter = 0.03
	n.jitter = 0.03
	if st >= 0 and st < 4:
		_board(k, n)
	if st >= 1 and st < 3:
		_stakes(k)
	if st == 2:
		SiteCrew.tents(k, n)
		_fence(k, n)
		_solid = [[Vector3(2.4, 1.8, 3.0), Vector3(-1.7, 0.9, 0.9)], [Vector3(2.4, 1.8, 3.0), Vector3(1.6, 0.9, 1.6)]]
	if st == 3:
		_shell(k, n)
	if st >= 4:
		_solid = LandmarkBuildings.make(kind, k, n, g, self)
	if not k.v.is_empty():
		var a := k.instance()
		a.visibility_range_end = 1500.0
		_show(a)
	if not n.v.is_empty():
		var b := n.instance()
		b.visibility_range_end = 105.0 if Game.small else 170.0
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Game.small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_show(b)
	if not g.v.is_empty():
		var c := g.instance()
		c.material_override = Buildings.glow_material()
		c.visibility_range_end = 800.0
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_show(c)
	_walls()
	crew.assign(_jobs(st), arrivals)
	if st >= 4:
		_visitors()
	set_process(_turn != null or _late)


func refresh() -> void:
	var j := _jobs(stage)
	if crew.folk.size() != j.size():
		crew.assign(j)


## Etwas zeigen, das mit der nächsten Baustufe wieder verschwindet
func _show(n: Node3D) -> void:
	add_child(n)
	_vis.append(n)


## Ein Teil, das sich dreht
func spin(n: Node3D) -> void:
	_show(n)
	_turn = n


func _process(dt: float) -> void:
	if _turn != null and is_instance_valid(_turn):
		_turn.rotate_object_local(Vector3.BACK, dt * 0.55)
	if _late:
		_walls()


## Feste Körper für den Wagen und Umrisse für die Leute im Ort
func _walls() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	place._blocks = place._blocks.filter(func(b: Dictionary) -> bool: return b.get("of") != self)
	_late = false
	var t := Game.truck
	for q: Array in _solid:
		var xf := transform * Transform3D(Basis.IDENTITY, q[1])
		var size: Vector3 = q[0]
		for o: Node3D in ([t, t.trailer] if t != null and is_instance_valid(t) else []):
			if o == null:
				continue
			var l := xf.affine_inverse() * o.global_position
			if absf(l.x) < size.x * 0.5 + 2.8 and absf(l.z) < size.z * 0.5 + 2.8:
				_late = true
		place._blocks.append({"of": self, "inv": xf.affine_inverse(), "xf": xf, "hx": size.x * 0.5, "hz": size.z * 0.5, "p": xf.origin, "r": Vector2(size.x, size.z).length() * 0.5})
	if _late:
		set_process(true)
	else:
		for q: Array in _solid:
			var b := BoxShape3D.new()
			b.size = q[0]
			var cs := CollisionShape3D.new()
			cs.shape = b
			cs.position = q[1]
			_body.add_child(cs)
	if place.life != null and (not _solid.is_empty()) and not _late:
		place.life._make_grid()
		# Wer gerade dort stand, geht zur Seite
		for p in place.life.folk:
			p.pos += place.push(p.pos, 0.45)


# --- Baustufen ------------------------------------------------------------------

func _board(k: MeshKit, n: MeshKit) -> void:
	var o := Vector3(4.6, 0, -5.4)
	for sx: float in [-0.8, 0.8]:
		k.box(o + Vector3(sx, 1.0, 0), Vector3(0.10, 2.4, 0.10), Models.WOOD)
	k.box(o + Vector3(0, 1.65, -0.07), Vector3(2.1, 1.0, 0.05), Models.CREAM)
	n.box(o + Vector3(0, 2.2, -0.07), Vector3(2.2, 0.09, 0.10), Color(0.95, 0.55, 0.12))
	n.box(o + Vector3(0, 1.1, -0.07), Vector3(2.2, 0.09, 0.10), Color(0.95, 0.55, 0.12))
	var l := Label3D.new()
	l.text = "Hier entsteht:\n%s" % Campaign.KINDS[kind].name
	l.font_size = 64
	l.pixel_size = 0.0034
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.modulate = Color(0.24, 0.14, 0.08)
	l.transform = Transform3D(Basis(Vector3.UP, PI), o + Vector3(0, 1.65, -0.11))
	l.visibility_range_end = 110.0
	_show(l)


func _stakes(k: MeshKit) -> void:
	var s: Vector3 = LandmarkBuildings.SIZE[kind]
	var prev := Vector3.INF
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
		var p := Vector3(q.x * (s.x * 0.5 + 0.4), 0, q.y * (s.z * 0.5 + 0.4))
		k.cyl(p - Vector3(0, 0.3, 0), p + Vector3(0, 0.85, 0), 0.05, 0.035, Models.WOOD.lightened(0.15), 5)
		k.box(p + Vector3(0, 0.78, 0), Vector3(0.11, 0.11, 0.11), Color(0.95, 0.45, 0.12))
		if prev != Vector3.INF:
			k.cyl(prev + Vector3(0, 0.66, 0), p + Vector3(0, 0.66, 0), 0.013, 0.013, Models.CREAM, 3)
		prev = p


## Bauzaun hinten herum
func _fence(k: MeshKit, n: MeshKit) -> void:
	for i in 9:
		var a := lerpf(-0.35, PI + 0.35, i / 8.0)
		var p := Vector3(cos(a) * 5.7, 0, sin(a) * 5.0)
		k.cyl(p - Vector3(0, 0.3, 0), p + Vector3(0, 1.15, 0), 0.05, 0.045, Models.WOOD, 5)
		if i > 0:
			var b := lerpf(-0.35, PI + 0.35, (i - 1) / 8.0)
			var q := Vector3(cos(b) * 5.7, 0, sin(b) * 5.0)
			for y: float in [0.45, 0.95]:
				n.cyl(q + Vector3(0, y, 0), p + Vector3(0, y, 0), 0.028, 0.028, Models.WOOD.lightened(0.12), 4)


## Bodenplatte, halbhohe Wände, Gerüst, Mischer
func _shell(k: MeshKit, n: MeshKit) -> void:
	var s: Vector3 = LandmarkBuildings.SIZE[kind]
	var brick := Color(0.70, 0.42, 0.30)
	k.box(Vector3(0, -0.10, 0), Vector3(s.x + 0.4, 0.5, s.z + 0.4), Color(0.66, 0.62, 0.56))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for w: Array in [[Vector3(0, 0, s.z * 0.5 - 0.15), Vector3(s.x, 0, 0.3)], [Vector3(-s.x * 0.5 + 0.15, 0, 0), Vector3(0.3, 0, s.z)], [Vector3(s.x * 0.5 - 0.15, 0, 0), Vector3(0.3, 0, s.z)], [Vector3(-s.x * 0.32, 0, -s.z * 0.5 + 0.15), Vector3(s.x * 0.36, 0, 0.3)]]:
		var c: Vector3 = w[0]
		var d: Vector3 = w[1]
		var long := maxf(d.x, d.z)
		var parts := maxi(int(long / 0.9), 2)
		for i in parts:
			# Oberkante treppig, noch wird gemauert
			var h := 0.9 + 0.28 * float(rng.randi() % 5)
			var t := (i + 0.5) / parts - 0.5
			var at := c + (Vector3(t * d.x, 0, 0) if d.x > d.z else Vector3(0, 0, t * d.z))
			var z := Vector3(long / parts, h, 0.3) if d.x > d.z else Vector3(0.3, h, long / parts)
			k.box(at + Vector3(0, 0.15 + h * 0.5, 0), z, brick.darkened(0.04 * (i % 3)))
			for r in int(h / 0.28):
				n.box(at + Vector3(0, 0.15 + (r + 1) * 0.28, 0), z * Vector3(1.0, 0, 1.0) + Vector3(0.02, 0.02, 0.02), Color(0.80, 0.74, 0.64))
	# Gerüst an Rückseite und einer Flanke
	var pole := Models.WOOD.lightened(0.12)
	var zb := s.z * 0.5
	for i in 5:
		var x := lerpf(-s.x * 0.5, s.x * 0.5, i / 4.0)
		for z: float in [zb + 0.35, zb + 1.35]:
			k.cyl(Vector3(x, -0.2, z), Vector3(x, 3.4, z), 0.05, 0.045, pole, 5)
		n.cyl(Vector3(x, 1.55, zb + 0.2), Vector3(x, 1.55, zb + 1.5), 0.035, 0.035, pole, 4)
		if i < 4:
			n.cyl(Vector3(x, 0.2, zb + 1.35), Vector3(x + s.x * 0.25, 1.6, zb + 1.35), 0.03, 0.03, pole.darkened(0.1), 4)
	for y: float in [1.62, 3.1]:
		k.box(Vector3(0, y, zb + 0.85), Vector3(s.x + 0.6, 0.06, 0.95), Models.WOOD.lightened(0.24))
	for sx: float in [-0.18, 0.18]:
		n.cyl(Vector3(s.x * 0.3 + sx, 0, zb + 2.0), Vector3(s.x * 0.3 + sx, 3.3, zb + 1.4), 0.03, 0.03, pole, 4)
	for i in 8:
		var t := (i + 1) / 9.0
		n.cyl(Vector3(s.x * 0.3 - 0.18, 3.3 * t, lerpf(zb + 2.0, zb + 1.4, t)), Vector3(s.x * 0.3 + 0.18, 3.3 * t, lerpf(zb + 2.0, zb + 1.4, t)), 0.022, 0.022, pole, 4)
	# Mischwanne, Sand und Steine vor dem Bau
	k.box(Vector3(2.6, 0.18, -zb - 1.1), Vector3(1.3, 0.30, 0.8), Models.STEEL)
	k.box(Vector3(2.6, 0.34, -zb - 1.1), Vector3(1.15, 0.03, 0.66), Color(0.62, 0.58, 0.52))
	k.blob(Vector3(3.9, 0.05, -zb - 0.9), Vector3(0.85, 0.55, 0.75), Color(0.82, 0.68, 0.46), 9, 5, 0.08, 4)
	SiteCrew.pile_stones(k, Vector3(-3.2, 0, -zb - 1.1))
	_solid = [[Vector3(s.x + 0.4, 1.7, s.z + 0.4), Vector3(0, 0.85, 0)], [Vector3(s.x + 0.4, 2.0, 1.4), Vector3(0, 1.0, zb + 0.9)]]


# --- Leute --------------------------------------------------------------------

func at(p: Vector3) -> Vector3:
	var q := transform * p
	return place.world.ground(q.x, q.z)


func _jobs(st: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if st < 1 or st > 3:
		return out
	var s: Vector3 = LandmarkBuildings.SIZE[kind]
	var zf := -s.z * 0.5
	out.append({"role": "engineer", "seed": 0, "at": at(Vector3(-4.6, 0, zf - 1.6)), "face": at(Vector3(0.5, 0, 0)), "act": "survey" if st < 3 else "plan"})
	if st >= 3:
		out.append({"role": "builder", "seed": 0, "at": at(Vector3(2.6, 0, zf - 2.0)), "face": at(Vector3(2.6, 0, zf - 1.1)), "act": "hoe", "hand": "hoe"})
		out.append({"role": "builder", "seed": 1, "at": at(Vector3(-1.9, 0, zf - 0.75)), "face": at(Vector3(-1.9, 0, 0)), "act": "hammer", "hand": "hammer"})
		out.append({"role": "builder", "seed": 2, "at": at(Vector3(-3.2, 0, zf - 2.0)), "face": at(Vector3(-3.2, 0, zf - 1.1)), "act": "stoop"})
	return out


## Im fertigen Haus ist immer jemand. Die Leute gehören zum Dorf und gehen abends mit ans Feuer.
func _visitors() -> void:
	var life := place.life
	if life == null or has_meta("guests"):
		return
	set_meta("guests", true)
	var i := 0
	for v: Array in LandmarkBuildings.VISIT.get(kind, []):
		var p := at(v[1])
		var f := at(v[2])
		var plan: Array = [life._step(p, f, v[3], 24.0, 48.0, str(v[4]) if v.size() > 4 else "")]
		if not v[0] in ["boy", "girl"]:
			var d: Vector3 = life._doors[i % life._doors.size()]
			plan.append(life._step(d, f, "idle", 5.0, 10.0))
		var x := life._add(int(place.info.id) * 5 + i * 3 + 2, v[0], "work", plan)
		x.i = 0
		x.pos = plan[0].at
		i += 1
