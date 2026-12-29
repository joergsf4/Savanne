class_name SiteCrew
extends Node3D
## Die Leute auf einer Baustelle und was dort überall gleich aussieht: Zelte, Zaun, Material.

const REACH := 260.0
const STAND := 0.48             ## so weit steht das Stativ vor den Augen

var folk: Array[Person] = []
var _jobs: Array[Dictionary] = []
var _tripod: MeshInstance3D
var _t := 0.0
var _awake := true


func _ready() -> void:
	top_level = true
	_tripod = MeshInstance3D.new()
	var k := MeshKit.new()
	tripod(k)
	_tripod.mesh = k.commit()
	_tripod.visible = false
	_tripod.visibility_range_end = 160.0
	add_child(_tripod)


## Neue Aufgaben. Wer gerade ausgestiegen ist, geht zu Fuß hin; die anderen stehen schon da.
func assign(jobs: Array[Dictionary], arrivals: Array = []) -> void:
	_jobs = jobs
	var here: Array = arrivals.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	var next: Array[Person] = []
	for j in jobs:
		var p: Person = null
		for pool: Array in [here, folk]:
			for q: Person in pool:
				if is_instance_valid(q) and q.figure.sp.role == j.role and not q in next and p == null:
					p = q
		if p == null:
			p = Person.new()
			add_child(p)
			p.setup(int(j.seed), j.role)
			p.global_position = j.at
			var d := (j.face as Vector3) - (j.at as Vector3)
			p.rotation.y = atan2(-d.x, -d.z)
		elif WorldGen.flat_dist(p.global_position, j.at) > 0.4:
			p.pace = 1.9
			p.pose = ""
			p.figure.hold()
			p.walk_to(j.at)
		p.always_wave = false
		p.watch = j.face
		next.append(p)
	for p in folk:
		if is_instance_valid(p) and not p in next:
			p.queue_free()
	for p: Person in here:
		if not p in next:
			p.queue_free()
	folk = next
	_t = 0.0
	_tripod.visible = false


## Jemand steigt ins Auto: verlässt die Baustelle
func lend(role: String) -> Array:
	for i in folk.size():
		if is_instance_valid(folk[i]) and folk[i].figure.sp.role == role:
			var p := folk[i]
			folk.remove_at(i)
			_jobs.remove_at(i)
			_tripod.visible = false
			p.pose = ""
			p.figure.hold()
			return [p]
	return []


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or Game.truck == null or not is_instance_valid(Game.truck) or folk.is_empty():
		return
	_t = 0.25
	var near := WorldGen.flat_dist(Game.truck.global_position, _jobs[0].at) < REACH
	if near != _awake:
		_awake = near
		for p in folk:
			p.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
	if not near:
		return
	for i in folk.size():
		var p := folk[i]
		var j := _jobs[i]
		if p.walking():
			continue
		# Dem Wagen ausweichen und danach zurück an die Arbeit
		var o := (p.global_position - Game.truck.global_position) * Vector3(1, 0, 1)
		if o.length() < 3.2 and Game.truck.speed_kmh() > 2.0:
			p.pose = ""
			p.figure.hold()
			var g := p.global_position + o.normalized() * 3.0
			p.walk_to(Game.world.floor_at(g.x, g.z))
			continue
		if WorldGen.flat_dist(p.global_position, j.at) > 0.5:
			if o.length() > 5.0 or Game.truck.speed_kmh() < 1.0 and WorldGen.flat_dist(Game.truck.global_position, j.at) > 3.2:
				p.walk_to(j.at)
			continue
		var act: String = j.act
		if act == "survey":
			var f := ((j.face as Vector3) - (j.at as Vector3)) * Vector3(1, 0, 1)
			_tripod.visible = true
			var at := (j.at as Vector3) + f.normalized() * STAND
			p.figure.rig = {"eye": Vector3(0, 1.41 + Game.world.floor_at(at.x, at.z).y - p.global_position.y, 0.14 - STAND)}
			_tripod.global_transform = Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)), Game.world.floor_at(at.x, at.z))
		p.pose = act
		p.figure.hold(str(j.get("hand", "plan" if act == "plan" else "")))


## Zur Einweihung und wenn ein Bau fertig ist
func cheer() -> void:
	for p in folk:
		if is_instance_valid(p):
			p.pose = "cheer"
	_t = 8.0


# --- Baulager ------------------------------------------------------------------

static func tripod(k: MeshKit) -> void:
	var y := Color(0.95, 0.72, 0.12)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		k.cyl(Vector3(0, 1.22, 0), Vector3(cos(a) * 0.36, 0, sin(a) * 0.36), 0.022, 0.018, y if i % 2 == 0 else Models.WOOD.lightened(0.2), 5)
	k.cyl(Vector3(0, 1.20, 0), Vector3(0, 1.28, 0), 0.09, 0.09, Models.DARK, 9)
	k.bevel(Vector3(0, 1.38, 0), Vector3(0.15, 0.18, 0.12), 0.02, y)
	k.cyl(Vector3(0, 1.41, 0.14), Vector3(0, 1.41, -0.16), 0.032, 0.045, Models.DARK, 9, Color(0.35, 0.5, 0.6))


## Zwei Zelte, Tisch mit Plan, Kisten, Schubkarre. Vorne ist -Z.
static func tents(k: MeshKit, n: MeshKit) -> void:
	for i in 2:
		var o := Vector3(-1.7 + i * 0.0, 0, 0.9) if i == 0 else Vector3(1.6, 0, 1.6)
		var c := Color(0.86, 0.80, 0.64) if i == 0 else Color(0.62, 0.66, 0.46)
		var w := 1.25
		var h := 1.85
		var l := 1.5
		for s: float in [-1.0, 1.0]:
			k.quad_n(o + Vector3(s * w, 0, -l), o + Vector3(s * w, 0, l), o + Vector3(0, h, l), o + Vector3(0, h, -l), c.darkened(0.06 if s > 0.0 else 0.0), Vector3(s * h, w, 0).normalized())
			k.quad_n(o + Vector3(s * w * 0.97, 0, -l), o + Vector3(s * w * 0.97, 0, l), o + Vector3(0, h * 0.98, l), o + Vector3(0, h * 0.98, -l), c.darkened(0.45), -Vector3(s * h, w, 0).normalized())
			n.cyl(o + Vector3(s * w, 0.02, -l), o + Vector3(s * (w + 0.45), -0.02, -l - 0.3), 0.012, 0.012, Models.CREAM, 3)
			n.cyl(o + Vector3(s * w, 0.02, l), o + Vector3(s * (w + 0.45), -0.02, l + 0.3), 0.012, 0.012, Models.CREAM, 3)
			# Eingang: zurückgeschlagene Bahnen
			k.tri_n(o + Vector3(s * w, 0, -l), o + Vector3(s * 0.45, 0, -l), o + Vector3(0, h, -l), c.lightened(0.05), Vector3.FORWARD)
		k.tri_n(o + Vector3(-w, 0, l), o + Vector3(w, 0, l), o + Vector3(0, h, l), c.darkened(0.1), Vector3.BACK)
		k.cyl(o + Vector3(0, 0, -l - 0.02), o + Vector3(0, h + 0.15, -l - 0.02), 0.03, 0.025, Models.WOOD, 5)
		n.box(o + Vector3(0, 0.02, 0), Vector3(w * 1.9, 0.03, l * 1.9), Color(0.46, 0.40, 0.32))
	# Tisch mit Bauplan
	k.box(Vector3(0, 0.78, -1.5), Vector3(1.3, 0.06, 0.75), Models.WOOD.lightened(0.18))
	for sx: float in [-0.55, 0.55]:
		for sz: float in [-0.28, 0.28]:
			n.box(Vector3(sx, 0.38, -1.5 + sz), Vector3(0.07, 0.78, 0.07), Models.WOOD)
	n.box(Vector3(0, 0.82, -1.5), Vector3(0.85, 0.012, 0.55), Color(0.30, 0.48, 0.70))
	for i in 4:
		n.box(Vector3(-0.28 + i * 0.18, 0.83, -1.5), Vector3(0.012, 0.004, 0.45), Models.CREAM)
	n.box(Vector3(0, 0.83, -1.42), Vector3(0.75, 0.004, 0.012), Models.CREAM)
	Buildings.stamp(n, "crate", Buildings.at(-3.4, 0, -0.9, 0.3))
	Buildings.stamp(n, "barrel1", Buildings.at(-3.4, 0, -1.8))
	Buildings.stamp(n, "crate", Buildings.at(-2.6, 0, -1.7, -0.4))


static func pile_stones(k: MeshKit, o: Vector3) -> void:
	for i in 11:
		var l := i / 5
		k.box(o + Vector3(-0.8 + 0.42 * (i % 5) + 0.2 * l, 0.15 + 0.28 * l, 0.12 * ((i * 3) % 3 - 1)), Vector3(0.38, 0.27, 0.5), Color(0.62, 0.55, 0.47).darkened(0.05 * (i % 4)), Vector3(0, 0.1 * (i % 3 - 1), 0))


static func pile_planks(k: MeshKit, o: Vector3, rows := 3) -> void:
	for sz: float in [-0.9, 0.9]:
		k.box(o + Vector3(0, 0.06, sz), Vector3(1.4, 0.12, 0.12), Models.WOOD)
	for r in rows:
		for i in 5:
			k.box(o + Vector3(-0.54 + 0.27 * i, 0.16 + 0.085 * r, 0.06 * ((i + r) % 3 - 1)), Vector3(0.24, 0.07, 2.8), Models.WOOD.lightened(0.18 + 0.05 * ((i * 3 + r) % 4)))
