class_name Wildlife
extends Node3D
## Tiere mit eigenem Verhalten: Flusspferde und Krokodile am Wasser, Erdmännchen am Bau.

const RANGE := {"hippo": 420.0, "croc": 260.0, "meerkat": 120.0}

var world: WorldGen
var kind := ""
var home := Vector3.ZERO
var radius := 30.0
var animals: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(w: WorldGen, k: String, pos: Vector3, n: int, r: float) -> void:
	world = w
	kind = k
	home = pos
	radius = r
	_rng.seed = hash([w.seed_value, k, int(pos.x), int(pos.z)])
	var anchor := pos
	if k == "croc" or k == "hippo":
		anchor = _spot(pos, r + 12.0)
		if anchor == Vector3.INF:
			return
	for i in n:
		var p := anchor
		match k:
			"meerkat":
				var a := TAU * i / n + _rng.randf() * 0.5
				p = pos + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.6, r)
				p = world.ground(p.x, p.z)
			_:
				p = _spot(anchor, 20.0 if k == "croc" else 13.0)
				if p == Vector3.INF:
					continue
		var ok := true
		for b in animals:
			if k != "meerkat" and WorldGen.flat_dist(b.rest, p) < 3.2:
				ok = false
		if not ok:
			continue
		var node := Models.animal(k)
		node.scale *= _rng.randf_range(0.85, 1.1)
		add_child(node)
		node.set_seed(_rng.randi())
		node.set_range(RANGE[k])
		var yaw := _rng.randf() * TAU
		if k == "croc":
			# Kopf zum Wasser
			var d := _water_dir(p)
			yaw = atan2(-d.x, -d.z) + _rng.randf_range(-0.4, 0.4)
		var a := {"node": node, "rest": p, "pos": p, "yaw": yaw, "ph": _rng.randf() * TAU, "k": 0.0, "r": radius * _rng.randf_range(0.6, 1.15), "v": 0.0, "wait": 0.0}
		animals.append(a)
		_place(a, p, yaw)


## Passende Stelle: Flusspferd tief, Krokodil trocken am Ufer
func _spot(c: Vector3, r: float) -> Vector3:
	for t in 260:
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * r
		var x := c.x + cos(a) * d
		var z := c.z + sin(a) * d
		if world.road_dist(x, z) < 16.0:
			continue
		var lv := world.water_level(x, z)
		if lv == -INF:
			continue
		var depth := lv - world.height_at(x, z)
		var ok := false
		match kind:
			"hippo":
				ok = depth > 0.75
			"croc":
				ok = depth < -0.08 and depth > -0.55 and world.slope_at(x, z) < 0.35
		if ok:
			return Vector3(x, maxf(world.height_at(x, z), lv - 1.18 if kind == "hippo" else -INF), z)
	return Vector3.INF


func _water_dir(p: Vector3) -> Vector3:
	var best := Vector3.FORWARD
	var deep := -INF
	for i in 12:
		var d := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
		var q := p + d * 6.0
		var lv := world.water_level(q.x, q.z)
		var dp := lv - world.height_at(q.x, q.z) if lv > -INF else -9.0
		if dp > deep:
			deep = dp
			best = d
	return best


func _place(a: Dictionary, p: Vector3, yaw: float, tilt := Vector3.ZERO) -> void:
	var n: Node3D = a.node
	var s := n.scale
	n.transform = Transform3D(Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)), p)
	n.scale = s


func _process(dt: float) -> void:
	var tr := Game.truck
	if tr == null or not is_instance_valid(tr):
		return
	dt = minf(dt, 0.1)
	var tp := tr.global_position
	var far := WorldGen.flat_dist(tp, home)
	if far > float(RANGE[kind]) + radius + 40.0:
		return
	var t := Time.get_ticks_msec() * 0.001
	for a in animals:
		var d := WorldGen.flat_dist(tp, a.rest)
		var ph: float = a.ph
		match kind:
			"hippo":
				# Taucht bis zu den Augen ab, wenn jemand näher kommt
				a.k = move_toward(a.k, 1.0 if d < 26.0 else (0.55 if sin(t * 0.13 + ph) > 0.5 else 0.0), dt * 0.5)
				var p: Vector3 = a.rest
				p += Vector3(sin(t * 0.07 + ph), 0, cos(t * 0.06 + ph * 1.7)) * 1.1
				var lv := world.water_level(p.x, p.z)
				if lv > -INF:
					p.y = lv - 1.12 - 0.26 * float(a.k) + sin(t * 0.8 + ph) * 0.03
				_place(a, p, float(a.yaw) + sin(t * 0.11 + ph) * 0.5)
				var h: Critter = a.node
				if d > 24.0 and d < 120.0 and h.yawn <= 0.0 and _rng.randf() < dt * 0.05:
					h.yawn = 1.0
				h.tick(dt, 0.0, tp if d < 45.0 else Vector3.INF)
			"croc":
				if d < 24.0 + tr.speed_kmh() * 0.2:
					a.k = 14.0
				a.k = maxf(float(a.k) - dt, 0.0)
				var goal: Vector3 = a.rest
				if float(a.k) > 0.0:
					goal += _dir(a.yaw) * 10.0
				var p: Vector3 = a.pos
				var step := Vector3(goal.x - p.x, 0, goal.z - p.z)
				var go := step.length() > 0.1
				a.v = move_toward(a.v, (4.5 if float(a.k) > 0.0 else 0.5) if go else 0.0, dt * 6.0)
				p += step.limit_length(float(a.v) * dt)
				var lv := world.water_level(p.x, p.z)
				var h := world.height_at(p.x, p.z)
				p.y = maxf(h, lv - 0.30)
				a.pos = p
				var c: Critter = a.node
				c.air = move_toward(c.air, 1.0 if lv - 0.30 > h else 0.0, dt * 2.0)
				_place(a, p, a.yaw)
				c.tick(dt, a.v if go else 0.0)
			"meerkat":
				# Einer entdeckt den Wagen, dann verschwinden alle nacheinander im Bau
				if far < 17.0 + tr.speed_kmh() * 0.25 and float(a.k) <= 0.0:
					a.wait = float(a.wait) + dt
					if float(a.wait) > ph * 0.11:
						a.k = 5.0 + ph * 0.6
				else:
					a.wait = 0.0
				a.k = maxf(float(a.k) - dt, 0.0)
				var p: Vector3 = a.rest
				var down := float(a.k) > 0.0
				a.v = move_toward(a.v, 1.0 if down else 0.0, dt * (3.2 if down else 0.8))
				var dive: float = a.v
				# Kopfüber hinein, vorsichtig wieder heraus
				var tilt := -sin(minf(dive * 1.6, 1.0) * PI * 0.5) * 1.3 if down else 0.0
				var hop := sin(minf(dive * 2.0, 1.0) * PI) * 0.12 if down else 0.0
				a.pos = Vector3(p.x, p.y + hop - smoothstep(0.25, 1.0, dive) * 0.72, p.z)
				_place(a, a.pos, a.yaw, Vector3(tilt, 0, 0))
				(a.node as Critter).tick(dt, 0.0, tp + Vector3(0, 1.0, 0) if far < 60.0 else Vector3.INF)


func _dir(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))
