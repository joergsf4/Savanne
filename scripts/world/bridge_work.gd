class_name BridgeWork
extends Node3D
## Eine Brücke über den Fluss in ihren Baustufen. Lokal liegt die Fahrbahn auf y = 0 und läuft entlang Z.
##   0 Absperrung und Schild    1 Ufer besichtigt    2 vermessen    3 Baulager
##   4 Widerlager, Arbeiter da  5 Pfeiler            6 Träger       7 fertig und befahrbar

const STAGES := 7

var info: Dictionary
var world: WorldGen
var stage := -1
var crew := SiteCrew.new()
var camp := Vector3.INF          ## Lagerplatz neben der Anfahrt
var _vis: Array[Node3D] = []
var _body := StaticBody3D.new()
var _yaw := 0.0


func setup(w: WorldGen, b: Dictionary) -> void:
	world = w
	info = b
	_yaw = atan2(b.dir.x, b.dir.z)
	transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3(b.mid.x, float(b.level), b.mid.z))
	add_child(_body)
	add_child(crew)
	camp = _camp_spot()
	build(0)


## Lagerplatz am ersten Ufer: neben der Stichpiste, eben und frei
func _camp_spot() -> Vector3:
	var s: Dictionary = info.sides[0]
	var out: Vector3 = ((s.pos as Vector3) - (info.mid as Vector3)) * Vector3(1, 0, 1)
	out = out.normalized()
	var side := out.cross(Vector3.UP)
	var best := Vector3.INF
	var bs := INF
	for along: float in [-2.0, 3.0, 8.0, 13.0, 18.0]:
		for off: float in [9.5, 11.5, 14.0]:
			for sg: float in [-1.0, 1.0]:
				var p := (s.pos as Vector3) + out * along + side * off * sg
				p = world.ground(p.x, p.z)
				if world.road_dist(p.x, p.z) < 7.5 or world.river_dist(p.x, p.z) < 7.0:
					continue
				var score := world.slope_at(p.x, p.z) * 60.0 + along * 0.2 + off * 0.3 + absf(p.y - (s.pos as Vector3).y) * 3.0
				if score < bs:
					bs = score
					best = p
	return best if best != Vector3.INF else world.ground(s.pos.x + side.x * 9.0, s.pos.z + side.z * 9.0)


func done() -> bool:
	return stage >= STAGES


## Haltepunkt für Lieferungen
func drop() -> Vector3:
	return info.sides[0].pos


func _clear() -> void:
	for n in _vis:
		n.queue_free()
	_vis.clear()
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func build(st: int, arrivals: Array = []) -> void:
	if st == stage:
		return
	stage = st
	_clear()
	world.decks = world.decks.filter(func(d: Dictionary) -> bool: return d.id != info.id)
	var k := MeshKit.new()
	var n := MeshKit.new()
	k.jitter = 0.03
	n.jitter = 0.03
	if st < STAGES:
		for s in 2:
			_barrier(k, n, s)
	if st >= 1 and st < STAGES:
		_stakes(k, st)
	if st >= 2 and st < 5:
		_rods(k)
	if st >= 3 and st < STAGES:
		_camp(k, n, st)
	if st >= 4:
		_abutments(k, n)
	if st >= 5:
		_piers(k, n)
	if st >= 6:
		_girders(k, n)
	if st >= STAGES:
		_deck(k, n)
	var far := k.instance()
	far.visibility_range_end = 1400.0
	add_child(far)
	_vis.append(far)
	var fine := n.instance()
	fine.visibility_range_end = 130.0 if Game.small else 220.0
	fine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Game.small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(fine)
	_vis.append(fine)
	crew.assign(_jobs(st), arrivals)


## Fehlt jemand auf der Baustelle, weil ein Auftrag abgebrochen wurde, ist er wieder da
func refresh() -> void:
	var j := _jobs(stage)
	if crew.folk.size() != j.size() and not Game.quests.running.any(func(q: Quest) -> bool: return QuestManager.site_of(q) == "b%d" % info.id and q.cargo.get("role", "") == "engineer"):
		crew.assign(j)


# --- Hilfen -------------------------------------------------------------------

## Weltpunkt in Koordinaten der Brücke
func _l(p: Vector3) -> Vector3:
	return transform.affine_inverse() * p


func _hit(size: Vector3, at: Vector3, yaw := 0.0) -> void:
	var b := BoxShape3D.new()
	b.size = size
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	_body.add_child(cs)


func _half() -> float:
	return float(info.len) * 0.5


## Boden unter einem Punkt der Brücke, in ihren Koordinaten
func _bed(x: float, z: float) -> float:
	var p := transform * Vector3(x, 0, z)
	return world.height_at(p.x, p.z) - position.y


# --- Teile --------------------------------------------------------------------

## Quer über die Anfahrt: rot-weiße Balken, Tonnen und ein Schild
func _barrier(k: MeshKit, n: MeshKit, s: int) -> void:
	var sg := -1.0 if s == 0 else 1.0
	var z := sg * (_half() + 2.6)
	var wood := Models.WOOD.lightened(0.1)
	var red := Color(0.82, 0.18, 0.12)
	for sx: float in [-1.0, 1.0]:
		var x := sx * 1.75
		var y := _bed(x, z)
		for e: float in [-1.45, 1.45]:
			k.box(Vector3(x + e, y + 0.45, z), Vector3(0.12, 1.3, 0.12), wood)
			n.cyl(Vector3(x + e, y + 0.75, z), Vector3(x + e, y - 0.05, z + sg * 0.55), 0.04, 0.04, wood, 5)
		for r in 2:
			for i in 7:
				k.box(Vector3(x - 1.44 + i * 0.48, y + 0.50 + r * 0.42, z - sg * 0.08), Vector3(0.48, 0.20, 0.05), red if (i + r) % 2 == 0 else Models.CREAM)
		_hit(Vector3(3.3, 1.6, 0.35), Vector3(x, y + 0.7, z))
	# Schild neben der Piste, dem Fahrer zugewandt
	var at := Vector3(sg * 3.9, _bed(sg * 3.9, z), z + sg * 0.6)
	for e: float in [-0.55, 0.55]:
		k.box(at + Vector3(e, 1.0, 0), Vector3(0.10, 2.4, 0.10), wood)
	k.box(at + Vector3(0, 1.75, sg * 0.07), Vector3(1.9, 0.85, 0.06), Models.CREAM)
	n.box(at + Vector3(0, 2.21, sg * 0.07), Vector3(2.0, 0.08, 0.10), red)
	n.box(at + Vector3(0, 1.29, sg * 0.07), Vector3(2.0, 0.08, 0.10), red)
	var l := Label3D.new()
	l.text = "Brücke\nfehlt" if stage < 3 else "Brückenbau"
	l.font_size = 64
	l.pixel_size = 0.0050 if stage < 3 else 0.0046
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.modulate = Color(0.24, 0.14, 0.08)
	l.position = at + Vector3(0, 1.75, sg * 0.105)
	l.rotation.y = 0.0 if s == 1 else PI
	l.visibility_range_end = 120.0
	add_child(l)
	_vis.append(l)
	_hit(Vector3(1.9, 2.2, 0.2), at + Vector3(0, 1.1, 0))


## Pflöcke mit Schnur, wo die Brückenköpfe entstehen
func _stakes(k: MeshKit, st: int) -> void:
	if st >= 4:
		return
	var wood := Models.WOOD.lightened(0.15)
	for sg: float in [-1.0, 1.0]:
		var z0 := sg * (_half() - 0.6)
		var prev := Vector3.INF
		for q: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(3, -3.2), Vector2(-3, -3.2), Vector2(-3, 0)]:
			var z := z0 + sg * q.y
			var p := Vector3(q.x, _bed(q.x, z), z)
			k.cyl(p - Vector3(0, 0.2, 0), p + Vector3(0, 0.8, 0), 0.04, 0.03, wood, 5)
			k.box(p + Vector3(0, 0.72, 0), Vector3(0.10, 0.10, 0.10), Color(0.95, 0.45, 0.12))
			if prev != Vector3.INF:
				k.cyl(prev + Vector3(0, 0.62, 0), p + Vector3(0, 0.62, 0), 0.012, 0.012, Models.CREAM, 3)
			prev = p


## Rot-weiße Messlatten in der Flucht der künftigen Brücke
func _rods(k: MeshKit) -> void:
	for sg: float in [-1.0, 1.0]:
		for i in 3:
			var z := sg * (_half() - 3.5 - i * 2.6)
			var y := _bed(0, z)
			for j in 5:
				k.cyl(Vector3(0, y + j * 0.42, z), Vector3(0, y + (j + 1) * 0.42, z), 0.028, 0.028, Color(0.85, 0.16, 0.10) if j % 2 == 0 else Models.CREAM, 5)


func _camp(k: MeshKit, n: MeshKit, st: int) -> void:
	var was := k.xf
	var c := _l(camp)
	var face := _l(drop()) - c
	k.xf = Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), c)
	n.xf = k.xf
	SiteCrew.tents(k, n)
	# Baumaterial liegt bereit und wird weniger
	if st in [4, 5]:
		SiteCrew.pile_stones(k, Vector3(2.6, 0, -1.8))
	if st == 6:
		SiteCrew.pile_planks(k, Vector3(2.6, 0, -1.8), 5)
	k.xf = was
	n.xf = was
	_hit(Vector3(2.6, 1.8, 3.0), c + Vector3(0, 0.9, 0) + Basis(Vector3.UP, atan2(-face.x, -face.z)) * Vector3(-1.7, 0, 0.9), atan2(-face.x, -face.z))


## Gemauerte Brückenköpfe an beiden Ufern
func _abutments(k: MeshKit, n: MeshKit) -> void:
	var stone := Color(0.60, 0.54, 0.47)
	for sg: float in [-1.0, 1.0]:
		var z := sg * (_half() - 1.7)
		var low := minf(_bed(0, z - sg * 1.6), minf(_bed(-2.4, z - sg * 1.6), _bed(2.4, z - sg * 1.6))) - 0.6
		var h := -0.62 - low
		k.box(Vector3(0, low + h * 0.5, z), Vector3(5.6, h, 3.2), stone)
		k.box(Vector3(0, -0.56, z), Vector3(5.9, 0.16, 3.4), stone.lightened(0.10))
		# Fugen: versetzte Steine an der Stirnseite und den Flanken
		var rows := maxi(int(h / 0.42), 1)
		for r in rows:
			var y := -0.62 - (r + 0.5) * 0.42
			for i in 7:
				n.box(Vector3(-2.5 + i * 0.82 + 0.35 * (r % 2), y, z - sg * 1.61), Vector3(0.74, 0.36, 0.07), stone.darkened(0.05 * ((i * 3 + r) % 4)))
			for sx: float in [-1.0, 1.0]:
				for i in 4:
					n.box(Vector3(sx * 2.81, y, z - 1.15 + i * 0.78 + 0.2 * (r % 2)), Vector3(0.07, 0.36, 0.70), stone.darkened(0.05 * ((i + r * 2) % 4)))
		_hit(Vector3(5.6, h, 3.2), Vector3(0, low + h * 0.5, z))
		if stage < 7:
			# Bis zum Belag bleibt oben eine flache Schalung
			k.box(Vector3(0, -0.30, z + sg * 1.45), Vector3(5.4, 0.5, 0.12), Models.WOOD.lightened(0.2))


## Zwei bis drei Pfeiler im Fluss: aus Stein oder, bei der zweiten Brücke, aus Holz und Stahl
func _piers(k: MeshKit, n: MeshKit) -> void:
	var stone := Color(0.60, 0.54, 0.47)
	for z: float in _pier_z():
		var low := minf(_bed(0, z), minf(_bed(-2.2, z), _bed(2.2, z))) - 0.8
		if int(info.id) % 2 == 0:
			k.frustum(Vector3(0, low, z), Vector2(5.4, 2.0), Vector2(4.9, 1.5), -0.80 - low, stone)
			for sx: float in [-1.0, 1.0]:
				# Eisbrecherform gegen die Strömung
				k.cyl(Vector3(sx * 2.6, low, z), Vector3(sx * 2.4, -1.0, z), 1.0, 0.74, stone.darkened(0.05), 8, stone.lightened(0.05))
			k.box(Vector3(0, -0.70, z), Vector3(5.6, 0.22, 1.9), stone.lightened(0.10))
			var rows := int((-0.9 - low) / 0.5)
			for r in rows:
				var t := (r + 0.5) / rows
				for s: float in [-1.0, 1.0]:
					for i in 6:
						n.box(Vector3(-2.05 + i * 0.82 + 0.3 * (r % 2), lerpf(low, -0.85, t), z + s * (lerpf(1.0, 0.75, t) + 0.01)), Vector3(0.74, 0.42, 0.07), stone.darkened(0.05 * ((i * 3 + r) % 4)))
			_hit(Vector3(6.4, -0.6 - low, 1.9), Vector3(0, (low - 0.6) * 0.5, z))
		else:
			var steel := Color(0.40, 0.30, 0.25)
			for sx: float in [-1.0, 0.0, 1.0]:
				k.cyl(Vector3(sx * 2.4, low, z), Vector3(sx * 1.9, -0.75, z), 0.24, 0.20, Models.WOOD.darkened(0.05), 9)
				n.ring(Vector3(sx * 2.0, -1.0, z), Vector3.UP, 0.23, 0.03, steel, 10, 4)
			k.box(Vector3(0, -0.68, z), Vector3(5.2, 0.28, 0.46), Models.WOOD.lightened(0.06))
			for s: float in [-1.0, 1.0]:
				k.cyl(Vector3(-2.3 * s, low + 0.9, z + 0.18 * s), Vector3(2.0 * s, -0.9, z + 0.18 * s), 0.07, 0.07, steel, 5)
			_hit(Vector3(5.2, -0.55 - low, 0.6), Vector3(0, (low - 0.55) * 0.5, z))


func _pier_z() -> Array[float]:
	var span := _half() - 3.0
	var out: Array[float] = []
	var c := 3 if float(info.len) > 41.0 else 2
	for i in c:
		out.append(lerpf(-span, span, float(i + 1) / (c + 1)))
	return out


## Stahlträger mit Querverband
func _girders(k: MeshKit, n: MeshKit) -> void:
	var red := Color(0.62, 0.24, 0.16) if int(info.id) % 2 == 0 else Color(0.30, 0.42, 0.44)
	var l := float(info.len) - 1.2
	for x: float in [-1.9, 0.0, 1.9]:
		k.box(Vector3(x, -0.36, 0), Vector3(0.10, 0.36, l), red)
		for y: float in [-0.19, -0.53]:
			k.box(Vector3(x, y, 0), Vector3(0.34, 0.05, l), red.lightened(0.05))
		var c := int(l / 2.4)
		for i in c:
			n.box(Vector3(x, -0.36, -l * 0.5 + (i + 0.5) * l / c), Vector3(0.30, 0.32, 0.03), red.darkened(0.12))
	for i in int(l / 4.0):
		n.box(Vector3(0, -0.40, -l * 0.5 + 2.0 + i * 4.0), Vector3(3.8, 0.10, 0.10), red.darkened(0.1))
	if stage < 7:
		# Laufbohlen für die Arbeiter
		for i in 5:
			n.box(Vector3(-1.9 + 0.02 * (i % 2), -0.14, -l * 0.5 + 2.0 + i * 3.4), Vector3(0.5, 0.05, 3.3), Models.WOOD.lightened(0.25))


## Bohlen, Geländer und der feste Körper, auf dem die Räder rollen
func _deck(k: MeshKit, n: MeshKit) -> void:
	var half := _half()
	var w := Bridges.HALF_W
	var wood := Models.WOOD.lightened(0.16)
	k.box(Vector3(0, -0.10, 0), Vector3(w * 2.0 + 0.5, 0.12, half * 2.0 + 0.8), wood.darkened(0.12))
	var c := int(half * 2.0 / 0.34)
	for i in c:
		var z := -half + (i + 0.5) * half * 2.0 / c
		var dx := 0.05 * ((i * 5) % 3 - 1)
		n.box(Vector3(dx, -0.02, z), Vector3(w * 2.0 + 0.5, 0.075, 0.30), wood.darkened(0.05 * ((i * 7) % 4)))
	# Zwei Fahrspuren aus Längsbohlen
	for sx: float in [-0.78, 0.78]:
		k.box(Vector3(sx, 0.03, 0), Vector3(0.62, 0.05, half * 2.0), wood.lightened(0.10))
	var posts := int(half * 2.0 / 2.6)
	for sx: float in [-1.0, 1.0]:
		var x := sx * (w + 0.12)
		for i in posts + 1:
			var z := lerpf(-half, half, float(i) / posts)
			k.box(Vector3(x, 0.42, z), Vector3(0.14, 1.15, 0.14), Models.WOOD)
			n.box(Vector3(x, 1.02, z), Vector3(0.19, 0.06, 0.19), Models.WOOD.lightened(0.2))
			if int(info.id) % 2 == 1:
				n.cyl(Vector3(x + sx * 0.7, -0.35, z), Vector3(x, 0.7, z), 0.04, 0.04, Models.WOOD, 5)
		k.box(Vector3(x, 0.90, 0), Vector3(0.10, 0.12, half * 2.0), wood)
		k.box(Vector3(x, 0.48, 0), Vector3(0.07, 0.10, half * 2.0), wood.darkened(0.08))
		k.box(Vector3(x, 0.10, 0), Vector3(0.16, 0.16, half * 2.0), wood.darkened(0.16))
		_hit(Vector3(0.24, 1.4, half * 2.0), Vector3(x, 0.4, 0))
		if int(info.id) % 2 == 0:
			_truss(k, x, half)
	# Fahrbahn mit angeschrägten Enden, damit kein Rad an einer Kante hängen bleibt
	var pts := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sg: float in [-1.0, 1.0]:
			pts.append(Vector3(sx * (w + 0.2), 0.05, sg * (half + 0.2)))
			pts.append(Vector3(sx * (w + 0.2), -0.35, sg * (half + 3.2)))
			pts.append(Vector3(sx * (w + 0.2), -0.60, sg * (half - 1.0)))
	var cv := ConvexPolygonShape3D.new()
	cv.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = cv
	_body.add_child(cs)
	# Rampe über dem Boden zeigen
	for sg: float in [-1.0, 1.0]:
		k.hexa([Vector3(-w, -0.30, sg * (half + 1.6)), Vector3(w, -0.30, sg * (half + 1.6)), Vector3(w, -0.30, sg * half), Vector3(-w, -0.30, sg * half), Vector3(-w, -0.13, sg * (half + 1.6)), Vector3(w, -0.13, sg * (half + 1.6)), Vector3(w, 0.05, sg * half), Vector3(-w, 0.05, sg * half)] as Array[Vector3], Color(0.55, 0.42, 0.30))
	var name_ := Label3D.new()
	name_.text = str(info.name)
	name_.font_size = 72
	name_.pixel_size = 0.0055
	name_.outline_size = 12
	name_.modulate = Color(1, 0.95, 0.82)
	name_.outline_modulate = Color(0.25, 0.15, 0.08)
	name_.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	name_.position = Vector3(w + 1.0, 2.0, -half - 1.5)
	name_.visibility_range_end = 140.0
	add_child(name_)
	_vis.append(name_)
	world.decks.append({"id": info.id, "mid": Vector3(position.x, 0, position.z), "dir": info.dir, "len": info.len, "top": position.y + 0.05})


## Fachwerk über dem Geländer
func _truss(k: MeshKit, x: float, half: float) -> void:
	var steel := Color(0.62, 0.24, 0.16)
	var c := 6
	var l := half * 0.86
	var h := 2.3
	for i in c:
		var z0 := lerpf(-l, l, float(i) / c)
		var z1 := lerpf(-l, l, float(i + 1) / c)
		var zm := (z0 + z1) * 0.5
		k.cyl(Vector3(x, 0.0, z0), Vector3(x, h, zm), 0.07, 0.07, steel, 5)
		k.cyl(Vector3(x, h, zm), Vector3(x, 0.0, z1), 0.07, 0.07, steel, 5)
		if i < c - 1:
			k.box(Vector3(x, h, zm + l / c), Vector3(0.16, 0.16, l * 2.0 / c + 0.1), steel.lightened(0.05))


# --- Leute --------------------------------------------------------------------

func _jobs(st: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s0 := float(-1.0 if _l(drop()).z < 0.0 else 1.0)
	var on := func(x: float, z: float) -> Vector3:
		var p := transform * Vector3(x, 0, z)
		return world.floor_at(p.x, p.z)
	if st >= 1 and st < STAGES:
		var at: Vector3 = on.call(3.4, s0 * (_half() + 1.2))
		out.append({"role": "engineer", "seed": 0, "at": at, "face": on.call(0.0, 0.0), "act": "survey" if st < 5 else "plan"})
	if st >= 4 and st < STAGES:
		var b := Basis(Vector3.UP, atan2(-(drop() - camp).x, -(drop() - camp).z))
		var w1 := camp + b * Vector3(2.6, 0, -0.7)
		out.append({"role": "builder", "seed": 0, "at": world.ground(w1.x, w1.z), "face": camp + b * Vector3(2.6, 0, -1.8), "act": "hammer", "hand": "hammer"})
		out.append({"role": "builder", "seed": 1, "at": on.call(-3.6, s0 * (_half() - 0.2)), "face": on.call(-2.4, s0 * (_half() - 2.0)), "act": "hoe", "hand": "hoe"})
		out.append({"role": "builder", "seed": 2, "at": on.call(3.5, s0 * (_half() + 3.6)), "face": on.call(0, 0), "act": "talk"})
	return out
