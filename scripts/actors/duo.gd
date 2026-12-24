class_name Duo
extends Node3D
## Ungleiche Freunde: ein Erdmännchen marschiert am Pistenrand, ein Warzenschwein trottet hinterher,
## und ein Löwenjunges tapst als Letztes mit.
## Auf jeder Karte gibt es sie einmal, auf einem zufälligen Pistenstück fern vom Wasser.

const SIDE := 3.5              ## Abstand zur Pistenmitte
const PACE := 1.05
const GAP: Array[float] = [0.0, 1.9, 1.7]     ## Abstand zum Vordermann
const RANGE := 260.0

var world: WorldGen
var path := PackedVector2Array()
var at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var s: Array[float] = [0.0, 0.0, 0.0]     ## Weg entlang der Piste, von vorn nach hinten
var dir := 1.0
var scared := 0.0
var _len := PackedFloat32Array()
var _side: Array[float] = [SIDE, SIDE, SIDE]
var _hand := 1.0
var _yaw: Array[float] = [0.0, 0.0, 0.0]
var _v: Array[float] = [0.0, 0.0, 0.0]
var _nodes: Array[Critter] = []
var _stare := 0.0
var _step := 0.0
var _lead := 0.0               ## 1 marschiert, 0 steht


func setup(w: WorldGen) -> void:
	world = w
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed_value, "freunde"])
	var all := _stretches(w)
	if all.is_empty():
		return
	# Nah an einer anderen Piste oder in engen Kurven liefen sie auf der Fahrbahn
	var first := rng.randi() % all.size()
	_hand = 1.0 if rng.randf() < 0.5 else -1.0
	for i in all.size() * 2:
		_take(all[(first + i / 2) % all.size()])
		if _clear_side():
			break
		_hand = -_hand
	s[0] = rng.randf_range(0.2, 0.8) * _len[-1]
	s[1] = s[0] - GAP[1]
	s[2] = s[1] - GAP[2]
	for k: String in ["meerkat", "warthog", "lioness"]:
		var n := Models.animal(k)
		if k == "lioness":
			n.make_young()
			n.scale *= 0.42
		add_child(n)
		n.set_seed(rng.randi())
		n.set_range(RANGE)
		_nodes.append(n)
	for i in 3:
		at[i] = _point(i)


func _take(p: PackedVector2Array) -> void:
	path = p
	_len = PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		_len.append(_len[i - 1] + path[i].distance_to(path[i - 1]))


func _clear_side() -> bool:
	var d := 1.0
	while d < _len[-1]:
		s[0] = d
		var p := _point(0)
		if world.road_dist(p.x, p.z) < SIDE - 0.8:
			return false
		d += 3.0
	return true


## Zusammenhängende Pistenstücke ohne Orte, Furten und Hänge
static func _stretches(w: WorldGen) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var longest := PackedVector2Array()
	for r in w.roads:
		var run := PackedVector2Array()
		var pts: PackedVector2Array = r.pts
		for i in pts.size() + 1:
			var ok := i < pts.size() and _free(w, pts[i])
			if ok:
				run.append(pts[i])
			if not ok or i == pts.size() - 1:
				var l := 0.0
				for j in range(1, run.size()):
					l += run[j].distance_to(run[j - 1])
				if l > 220.0:
					out.append(run)
				if run.size() > longest.size():
					longest = run
				run = PackedVector2Array()
	if out.is_empty() and longest.size() > 20:
		out.append(longest)
	return out


static func _free(w: WorldGen, p: Vector2) -> bool:
	if w.river_dist(p.x, p.y) < 40.0 or w.water_level(p.x, p.y) > -INF or w.slope_at(p.x, p.y) > 0.25:
		return false
	for m in w.muds:
		if p.distance_to(Vector2(m.pos.x, m.pos.z)) < float(m.r) + 7.0:
			return false
	for pl in w.places:
		if p.distance_to(Vector2(pl.pos.x, pl.pos.z)) < float(pl.r) + 25.0:
			return false
	return true


func _point(i: int) -> Vector3:
	var d := clampf(s[i], 0.0, _len[-1])
	var p := _on(d)
	# Richtung über ein längeres Stück, sonst springt der Rand an jedem Knick
	var t := (_on(d + 5.0) - _on(d - 5.0)).normalized()
	var q := p + Vector2(-t.y, t.x) * _side[i] * _hand
	return world.ground(q.x, q.y)


func _on(d: float) -> Vector2:
	d = clampf(d, 0.0, _len[-1])
	var k := clampi(_len.bsearch(d), 1, path.size() - 1)
	return path[k - 1].lerp(path[k], (d - _len[k - 1]) / maxf(_len[k] - _len[k - 1], 0.001))


func _process(dt: float) -> void:
	var t := Game.truck
	if _nodes.is_empty() or t == null or not is_instance_valid(t):
		return
	step(minf(dt, 0.1), t.global_position, t.speed_kmh())


func step(dt: float, truck: Vector3, kmh: float) -> void:
	var d := WorldGen.flat_dist(truck, at[0])
	if d < 9.0 + kmh * 0.45 and kmh > 14.0:
		scared = 2.5
	scared = maxf(scared - dt, 0.0)
	var near := d < 13.0 and kmh < 14.0 and scared <= 0.0
	# Dem Wagen nachschauen, aber nicht ewig warten
	_stare = _stare + dt if near else maxf(_stare - dt * 0.5, 0.0)
	var halt := near and _stare < 9.0
	var night := (Game.clock > 21.0 or Game.clock < 5.5) and scared <= 0.0
	_lead = move_toward(_lead, 0.0 if halt or night else 1.0, dt * 2.0)
	var pace := PACE * _lead * (3.2 if scared > 0.0 else 1.0)
	s[0] += dir * pace * dt
	if s[0] > _len[-1] - 1.0 or s[0] < 1.0:
		dir = -1.0 if s[0] > 1.0 else 1.0
		s[0] = clampf(s[0], 1.0, _len[-1] - 1.0)
	# Jeder folgt seinem Vordermann; beim Umkehren machen die Hinteren Platz
	var pass_by: Array[bool] = [false, false, false]
	for i in range(1, 3):
		var gap := (s[i - 1] - s[i]) * dir - GAP[i]
		s[i] += dir * clampf(gap * 1.2, 0.0, pace * 1.4 + 0.4) * dt
		pass_by[i] = gap < 0.9 - GAP[i]
	var out := SIDE + (4.0 if scared > 0.0 else 0.0)
	var show := WorldGen.flat_dist(at[0], truck) < RANGE + 20.0
	for i in 3:
		var side := out + (float(i) if pass_by[i] else 0.0)
		if i == 2 and pace > 0.1:
			side += sin(s[2] * 0.9) * 0.3      # das Kleine läuft nicht ganz gerade
		_side[i] = lerpf(_side[i], side, 1.0 - exp(-dt * (3.0 if scared > 0.0 else 0.9)))
		var p := _point(i)
		var m := Vector3(p.x - at[i].x, 0, p.z - at[i].z)
		var v := m.length() / maxf(dt, 0.0001)
		at[i] = p
		_v[i] = lerpf(_v[i], v, 1.0 - exp(-dt * 6.0))
		if v > 0.15:
			_yaw[i] = lerp_angle(_yaw[i], atan2(-m.x, -m.z), 1.0 - exp(-dt * 5.0))
		_nodes[i].visible = show
	if show:
		_pose(dt, truck + Vector3(0, 1.0, 0) if d < 22.0 else Vector3.INF, night)


func _pose(dt: float, focus: Vector3, night: bool) -> void:
	# Vorn: aufrecht, wippt von einem Bein aufs andere und schwingt die Arme
	var k := _nodes[0]
	var go := clampf(_v[0] / PACE, 0.0, 1.5)
	_step += dt * (7.5 + 5.0 * maxf(go - 1.0, 0.0)) * minf(go, 1.0)
	_put(k, at[0] + Vector3(0, absf(sin(_step)) * 0.045 * go, 0), Vector3(-0.10 * go, _yaw[0] + sin(_step) * 0.10 * go, sin(_step) * 0.13 * go))
	if go > 0.2:
		k._mode = 1
		k._mode_t = 1.0
		if focus == Vector3.INF:
			# ab und zu ein Blick zurück zum Freund
			var back := sin(_step * 0.11) > 0.93
			k._aim = Vector2(1.3 * _hand * dir if back else 0.0, 0.05)
	k.tick(dt, 0.0, focus if go < 0.5 else Vector3.INF)
	for i in 2:
		(k.part["Arm%d" % i] as Node3D).rotation.x += sin(_step + i * PI) * 0.75 * minf(go, 1.0)
	# Hinten: vier Beine, Neigung des Bodens mitnehmen
	for i in range(1, 3):
		var w := _nodes[i]
		var f := Vector3(-sin(_yaw[i]), 0, -cos(_yaw[i])) * 0.5
		var rise := world.height_at(at[i].x + f.x, at[i].z + f.z) - world.height_at(at[i].x - f.x, at[i].z - f.z)
		_put(w, at[i], Vector3(atan(rise), _yaw[i], 0))
		w.fear = 0.6 if scared > 0.0 else 0.0
		w.want_lie = night and _v[i] < 0.05
		w.tick(dt, _v[i], focus if _v[i] < 0.3 else Vector3.INF)


func _put(n: Node3D, p: Vector3, r: Vector3) -> void:
	var sc := n.scale
	n.transform = Transform3D(Basis.from_euler(r), p)
	n.scale = sc
