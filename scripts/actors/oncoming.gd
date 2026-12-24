class_name Oncoming
extends AnimatableBody3D
## Ein Wagen des Gegenverkehrs. Folgt einer Piste, hält sich rechts, macht dem Spieler Platz,
## bremst vor allem, was im Weg steht, und fährt niemanden an.

const KEEP := 0.65             ## seitlicher Abstand beim Vorbeifahren

var world: WorldGen
var kind := "kombi"
var pts := PackedVector2Array()
var at := 0.0                  ## Meter seit Beginn der Strecke
var off := 0.0                 ## Meter rechts der Mitte
var v := 0.0
var met := false               ## schon am Spieler vorbei
var aside := false             ## fährt an den Rand und wartet (Verfolgungsjagd)
var blocked := 0.0             ## so lange geht es schon nicht weiter
var honks := 0
var _len := PackedFloat32Array()
var _wide := PackedFloat32Array()  ## wie weit rechts oder links man hier fahren kann
var _i := 0
var _lane := 1.5
var _want := 0.0
var _think := 0
var _yaw := 0.0
var _way := 0.0
var _cruise := 11.0
var _half := 2.1
var _hw := 0.83
var _model := TrafficModel.new()
var _beam := SpotLight3D.new()
var _dust: GPUParticles3D
var _motor: AudioStreamPlayer3D
var _query := PhysicsRayQueryParameters3D.new()
var _horn_t := -1.0            ## gleich hupen
var _quiet := 0.0              ## so lange nicht wieder hupen
var _shock := 0.0              ## nach einem Rempler stehen bleiben
var _hum := 0.7
var _t := 0.0


func setup(w: WorldGen, path: PackedVector2Array, k: String, sd: int) -> void:
	world = w
	kind = k
	pts = path
	sync_to_physics = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var size: Vector3 = TrafficModel.SIZE[k]
	_half = size.z * 0.5
	_hw = size.x * 0.5
	_cruise = {"kombi": 13.0, "taxi": 12.0, "laster": 9.0}[k]
	_hum = {"kombi": 0.95, "taxi": 0.85, "laster": 0.55}[k]
	var b := BoxShape3D.new()
	b.size = Vector3(size.x, size.y - 0.45, size.z)
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position.y = 0.45 + b.size.y * 0.5
	add_child(cs)
	_model.setup(k, sd)
	add_child(_model)
	_len.resize(pts.size())
	_wide.resize(pts.size())
	for i in pts.size():
		_len[i] = 0.0 if i == 0 else _len[i - 1] + pts[i].distance_to(pts[i - 1])
		_wide[i] = _room(i)
	_dust = PoacherCar.cloud(self, Color(0.88, 0.74, 0.56, 0.36), Vector3(0, 0.3, _half), 30 if Game.small else 60, 3.0, 3.6)
	_beam.light_color = Color(1.0, 0.92, 0.74)
	_beam.position = Vector3(0, 0.8, _model.lamp_z - 0.1)
	_beam.rotation.x = -0.09
	_beam.spot_range = 45.0
	_beam.spot_angle = 36.0
	_beam.light_energy = 8.0
	_beam.visible = false
	add_child(_beam)
	_motor = AudioKit.attach("engine", self, -7.0, 110.0)
	_query.collision_mask = 0xFFFFFFFF
	Game.honked.connect(_hear)
	v = _cruise * 0.8
	_lane = minf(1.6, _wide[0])
	off = _lane
	var d := _dir(0.0)
	_yaw = atan2(-d.x, -d.y)
	_set_at()
	reset_physics_interpolation()


## Pisten sind breiter geebnet als Fahrspuren
func _room(i: int) -> float:
	return 4.3 if world.road_kind(pts[i].x, pts[i].y) == 0 else 3.3


func length() -> float:
	return _len[-1]


func at_end() -> bool:
	return at >= length() - 0.5


func _dir(d: float) -> Vector2:
	return (point(d + 4.0) - point(d - 4.0)).normalized()


func point(d: float) -> Vector2:
	if d <= 0.0:
		return pts[0] + (pts[0] - pts[1]).normalized() * -d
	if d >= _len[-1]:
		return pts[-1] + (pts[-1] - pts[-2]).normalized() * (d - _len[-1])
	var i := clampi(_i, 0, pts.size() - 2)
	while i > 0 and _len[i] > d:
		i -= 1
	while i < pts.size() - 2 and _len[i + 1] < d:
		i += 1
	return pts[i].lerp(pts[i + 1], (d - _len[i]) / maxf(_len[i + 1] - _len[i], 0.01))


## Wo etwas auf der Strecke steht: x = Meter voraus, y = Meter rechts der Mitte
func locate(p: Vector3) -> Vector2:
	var q := Vector2(p.x, p.z)
	var best := Vector2(INF, 0.0)
	var bd := INF
	for i in range(maxi(_i - 6, 0), pts.size() - 1):
		if _len[i] > at + 110.0:
			break
		var ab := pts[i + 1] - pts[i]
		var t := clampf((q - pts[i]).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		var o := q - (pts[i] + ab * t)
		if o.length() < bd:
			bd = o.length()
			best = Vector2(_len[i] + ab.length() * t - at, o.dot(Vector2(-ab.y, ab.x).normalized()))
	return best


func _hear(from: Vector3) -> void:
	if _quiet <= 0.0 and _horn_t < 0.0 and WorldGen.flat_dist(from, global_position) < 80.0:
		_horn_t = 0.45


func _honk() -> void:
	honks += 1
	_quiet = 5.0
	Game.sound_at.emit("honk_low" if kind == "laster" else "honk", global_position, 0.0, 130.0)


## Zwanzigmal je Sekunde: Spur und Tempo wählen
func _plan(tr: Truck) -> void:
	var want := _cruise
	# Wird die Piste gleich schmaler, zählt das schon jetzt, aber nicht mehr mitten im Vorbeifahren
	var room := _wide[_i]
	for i in range(_i, _wide.size()):
		if _len[i] > at + 40.0:
			break
		room = minf(room, _wide[i])
	for n: Node3D in [tr, tr.trailer]:
		if n != null and WorldGen.flat_dist(n.global_position, global_position) < 15.0:
			room = maxf(room, absf(off))
	var lane := minf(1.6, room)
	# Kurven, Furten, Steigungen
	var a := _dir(at + v * 0.8)
	var b := _dir(at + v * 0.8 + 12.0)
	want = minf(want, sqrt(3.2 / maxf(absf(a.angle_to(b)) / 12.0, 0.001)))
	var p := point(at + v * 1.2)
	if world.water_depth(p.x, p.y) > 0.05 or world.water_depth(global_position.x, global_position.z) > 0.05:
		want = minf(want, 4.0)
	want = minf(want, sqrt(maxf(length() - at, 0.0) * 4.0))
	if aside:
		lane = room
		want = 0.0 if off > room - 0.3 else minf(want, 3.0)
	elif length() - at < 25.0:
		lane = room          # am Ziel an den Rand
	var stop := INF
	var stuck := false
	var bodies: Array = [[tr, 0.95, 2.4]]
	if tr.trailer != null:
		bodies.append([tr.trailer, 0.95, 1.9])
	var slow := tr.speed_kmh() < 7.0
	for o: Array in bodies:
		var body: Node3D = o[0]
		var q := locate(body.global_position)
		if q.x == INF or absf(q.y) > 9.0 or q.x < -_half - 4.0 or q.x > 100.0:
			continue
		# Wer quer steht, braucht mehr Breite
		var ob := _dir(at + q.x)
		var turn := absf(Vector2(body.global_basis.z.x, body.global_basis.z.z).normalized().dot(ob))
		var cross := sqrt(maxf(1.0 - turn * turn, 0.0))
		var need: float = _hw + float(o[1]) * turn + float(o[2]) * cross + KEEP
		if absf(q.x) < _half + 8.0 and absf(q.y - off) > need - KEEP + 0.1:
			# Schon auf gleicher Höhe: nicht mehr die Seite wechseln
			lane = maxf(lane, minf(q.y + need, maxf(room, off))) if off > q.y else minf(lane, maxf(q.y - need, minf(-room, off)))
		elif q.x < 65.0 and absf(q.y - lane) < need:
			if q.y + need <= room + 0.05:
				lane = maxf(lane, q.y + need)
			elif slow and q.y - need >= -room:
				lane = q.y - need       # der Spieler steht rechts: links vorbei
			else:
				lane = room
				stuck = true
		if q.x > 0.0 and q.x < 40.0:
			want = minf(want, 3.5 if slow and q.x < 22.0 else 7.5)
		# Erst fahren, wenn die Spur wirklich frei ist
		if q.x > 0.0 and absf(q.y - off) < need - KEEP + 0.25:
			var gap: float = q.x - _half - float(o[2]) * turn - float(o[1]) * cross
			stop = minf(stop, gap - (6.0 if stuck else 2.5))
	# Alles andere, was auf der Piste liegt
	_query.exclude = [get_rid(), tr.get_rid()] if tr.trailer == null else [get_rid(), tr.get_rid(), tr.trailer.get_rid()]
	for x: float in [-0.8, 0.8]:
		var d := _feel(x * _hw, 6.0 + v * v / 7.0)
		if d < INF:
			stop = minf(stop, d - 3.0)
			stuck = true
	for x in _beasts():
		stop = minf(stop, x - _half - 3.0)
		stuck = true
	if stop < INF:
		want = minf(want, sqrt(maxf(stop, 0.0) * 5.0))
		if stop > 0.4:
			want = maxf(want, 1.2)       # langsam vorbeirangieren
	if _shock > 0.0:
		want = 0.0
	_lane = clampf(lane, -room, room)
	_want = want
	if v < 0.6 and stuck and not aside:
		blocked += 0.05
		if _quiet <= 0.0 and blocked > 1.0:
			_honk()
			_quiet = 5.0 + minf(blocked * 0.3, 15.0)
	elif v > 1.5:
		blocked = 0.0


## Tastet die Spur knapp über dem Boden ab, über Kuppen und durch Kurven: Meter bis zum Hindernis
func _feel(side: float, far: float) -> float:
	var space := get_world_3d().direct_space_state
	var a := _spot(at + _half - 0.2, side)
	var way := 0.0
	while way < far:
		var b := _spot(at + _half - 0.2 + way + 4.0, side)
		_query.from = a
		_query.to = b
		var hit := space.intersect_ray(_query)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.6:
			return way + a.distance_to(hit.position)
		a = b
		way += 4.0
	return INF


func _spot(d: float, side: float) -> Vector3:
	var t := _dir(d)
	var q := point(d) + Vector2(-t.y, t.x) * (off + side)
	return world.ground(q.x, q.y) + Vector3(0, 0.42, 0)


## Tiere auf der Fahrbahn: Meter voraus. Steht der Wagen davor, trotten sie gemächlich zur Seite.
func _beasts() -> Array[float]:
	var out: Array[float] = []
	if Game.quests == null:
		return out
	for h: Herd in Game.quests.herds:
		if not is_instance_valid(h) or h.animals.is_empty() or WorldGen.flat_dist(h.animals[0].pos, global_position) > 70.0:
			continue
		for a in h.animals:
			var l := global_transform.affine_inverse() * (a.pos as Vector3)
			if l.z < 0.0 and l.z > -26.0 and absf(l.x) < _hw + 1.1:
				out.append(-l.z)
				if v < 1.0 and not a.flee:
					a.dir = global_basis.x * (1.0 if l.x >= 0.0 else -1.0)
					a.want = 1.3
					a.t = 1.5
	return out


func bumped() -> void:
	_shock = 3.5
	if _quiet < 4.0:
		_horn_t = 0.3


func _set_at() -> void:
	var d := _dir(at)
	var q := point(at) + Vector2(-d.y, d.x) * off
	var g := world.ground(q.x, q.y)
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var r := Vector3(cos(_yaw), 0, -sin(_yaw))
	var e := _half * 0.65
	var up := world.height_at(q.x + f.x * e, q.y + f.z * e) - world.height_at(q.x - f.x * e, q.y - f.z * e)
	var side := world.height_at(q.x + r.x * 0.8, q.y + r.z * 0.8) - world.height_at(q.x - r.x * 0.8, q.y - r.z * 0.8)
	g.y = maxf(g.y, (world.height_at(q.x + f.x * e, q.y + f.z * e) + world.height_at(q.x - f.x * e, q.y - f.z * e)) * 0.5)
	var z := -(f * 2.0 * e + Vector3(0, up, 0)).normalized()
	var x := (r * 1.6 + Vector3(0, side, 0)).normalized()
	var y := z.cross(x).normalized()
	global_transform = Transform3D(Basis(y.cross(z).normalized(), y, z), g)


func _physics_process(dt: float) -> void:
	var tr := Game.truck
	if tr == null or not is_instance_valid(tr):
		return
	_t += dt
	_quiet = maxf(_quiet - dt, 0.0)
	_shock = maxf(_shock - dt, 0.0)
	if _horn_t >= 0.0:
		_horn_t -= dt
		if _horn_t < 0.0:
			_honk()
	_think -= 1
	if _think <= 0:
		_think = maxi(Engine.physics_ticks_per_second / 20, 1)
		_plan(tr)
	v = move_toward(v, _want, dt * (1.8 if _want > v else 5.5))
	if v < 0.02 and _want < 0.02:
		v = 0.0
	at = minf(at + v * dt, length())
	while _i < pts.size() - 2 and _len[_i + 1] < at:
		_i += 1
	var side := clampf(_lane - off, -1.0, 1.0) * minf(v * 0.32, 2.2)
	off += side * dt
	var d := _dir(at)
	var h := d.rotated(atan2(side, maxf(v, 1.0)))
	var was := _yaw
	_yaw = lerp_angle(_yaw, atan2(-h.x, -h.y), 1.0 - exp(-dt * 6.0))
	var turn := wrapf(_yaw - was, -PI, PI) / dt
	_way += v * dt
	_model.roll(_way, clampf(turn * _half * 1.3 / maxf(v, 2.0), -0.5, 0.5))
	var hull := _model.hull
	hull.rotation.z = lerpf(hull.rotation.z, clampf(-turn * v * 0.010, -0.06, 0.06) + sin(_t * 8.0) * 0.0009 * v, 1.0 - exp(-dt * 5.0))
	hull.rotation.x = lerpf(hull.rotation.x, clampf(_want - v, -3.0, 3.0) * 0.008 + sin(_t * 11.0) * 0.0006 * v, 1.0 - exp(-dt * 5.0))
	if v > 0.0:
		_set_at()
	var rel := (tr.global_position - global_position).dot(-global_basis.z)
	if not met and rel < 0.0 and WorldGen.flat_dist(tr.global_position, global_position) < 40.0:
		met = true
		# Man grüßt sich
		if _quiet <= 0.0 and randf() < 0.35 and not DayCycle.is_dark():
			_honk()


func _process(_dt: float) -> void:
	var night := DayCycle.is_dark()
	if _beam.visible != night:
		_beam.visible = night
		_model.light(night)
	_dust.emitting = v > 3.0 and world.water_depth(global_position.x, global_position.z) < 0.02
	_dust.amount_ratio = clampf(v / 13.0, 0.15, 1.0)
	if _motor != null:
		var on := not (at_end() and v < 0.1)
		if _motor.playing != on:
			_motor.playing = on
		_motor.pitch_scale = _hum * (0.75 + fmod(v, 5.0) * 0.07 + v * 0.03)
