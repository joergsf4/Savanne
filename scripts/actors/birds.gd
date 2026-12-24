class_name Birds
extends Node3D
## Vogelschwarm. Pickt und läuft am Boden, fliegt auf, wenn der Wagen kommt, kreist und landet woanders.

const S := {
	# Reichweite, Fluchtabstand, Tempo, Flughöhe, Kreis, Zeit am Boden, Zeit in der Luft, Streuung
	"flamingo": {"range": 460.0, "scare": 34.0, "v": 11.0, "h": 17.0, "r": 42.0, "ground": [70.0, 160.0], "sky": [14.0, 24.0], "slot": 5.5},
	"vulture": {"range": 900.0, "scare": 40.0, "v": 9.0, "h": 42.0, "r": 36.0, "ground": [30.0, 60.0], "sky": [50.0, 100.0], "slot": 15.0},
	"egret": {"range": 380.0, "scare": 26.0, "v": 8.0, "h": 9.0, "r": 26.0, "ground": [35.0, 90.0], "sky": [7.0, 13.0], "slot": 4.0},
	"crane": {"range": 460.0, "scare": 32.0, "v": 10.0, "h": 16.0, "r": 45.0, "ground": [50.0, 120.0], "sky": [12.0, 22.0], "slot": 5.5},
	"guinea": {"range": 240.0, "scare": 17.0, "v": 8.0, "h": 3.6, "r": 16.0, "ground": [60.0, 140.0], "sky": [2.0, 4.0], "slot": 3.5},
	"roller": {"range": 240.0, "scare": 22.0, "v": 9.0, "h": 7.0, "r": 20.0, "ground": [18.0, 45.0], "sky": [6.0, 11.0], "slot": 5.0},
}

enum { SIT, FLY, LAND }

var world: WorldGen
var kind := ""
var home := Vector3.ZERO
var radius := 30.0
var flock: Array[Dictionary] = []
var flying := false
var _c: Dictionary
var _site := Vector3.ZERO     ## Rastplatz
var _lead := Vector3.ZERO     ## der Schwarm folgt diesem Punkt
var _head := 0.0
var _left := 0.0              ## Sekunden bis zum Wechsel
var _side := 1.0
var _rng := RandomNumberGenerator.new()


func setup(w: WorldGen, k: String, pos: Vector3, n: int, r: float) -> void:
	world = w
	kind = k
	home = pos
	radius = r
	_c = S[k]
	_rng.seed = hash([w.seed_value, k, int(pos.x), int(pos.z)])
	var a := _find_site(pos, r + 12.0)
	if a == Vector3.INF:
		return
	_site = a
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	for i in n:
		var p := _seat(i)
		if p == Vector3.INF:
			continue
		var c := Fauna.make(k)
		c.scale *= _rng.randf_range(0.88, 1.08)
		c.set_seed(_rng.randi())
		add_child(c)
		c.set_range(_c.range)
		var b := {"c": c, "seat": p, "pos": p, "vel": Vector3.ZERO, "yaw": _rng.randf() * TAU, "st": SIT, "wait": 0.0, "go": p, "gt": _rng.randf() * 5.0, "v": 0.0,
			"slot": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.35, 0.35), _rng.randf_range(-1, 1)) * float(_c.slot), "ph": _rng.randf() * TAU, "bank": 0.0, "pitch": 0.0}
		flock.append(b)
		_put(b)
	_left = _rng.randf_range(_c.ground[0], _c.ground[1])
	if kind == "vulture" and _rng.randf() < 0.75:
		_start_high()


## Geier kreisen meist schon, wenn man ankommt.
func _start_high() -> void:
	flying = true
	Game.sfx_at("wings", _site + Vector3(0, 1.5, 0), -2.0, 80.0)
	_left = _rng.randf_range(_c.sky[0], _c.sky[1])
	_head = _rng.randf() * TAU
	_lead = home + Vector3(float(_c.r), float(_c.h), 0)
	for b in flock:
		b.st = FLY
		b.wait = 0.0
		b.pos = _lead + (b.slot as Vector3)
		b.vel = _dir(_head) * float(_c.v)
		(b.c as Critter).air = 1.0
		_put(b)


func _wet() -> bool:
	return kind == "flamingo"


func _ok(x: float, z: float) -> bool:
	if world.road_dist(x, z) < 12.0 or maxf(absf(x), absf(z)) > WorldGen.HALF - 160.0:
		return false
	var lv := world.water_level(x, z)
	var depth := lv - world.height_at(x, z) if lv > -INF else -9.0
	if _wet():
		return depth > 0.08 and depth < 0.45
	return depth < -0.1 and world.slope_at(x, z) < 0.4


func _find_site(c: Vector3, r: float) -> Vector3:
	for t in 260:
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * r
		var x := c.x + cos(a) * d
		var z := c.z + sin(a) * d
		if _ok(x, z):
			return Vector3(x, world.height_at(x, z), z)
	return Vector3.INF


## Freier Platz nahe dem Rastplatz
func _seat(me: int) -> Vector3:
	var gap: float = {"flamingo": 1.0, "vulture": 1.6, "crane": 1.8, "egret": 1.5, "guinea": 0.8}.get(kind, 1.3)
	var wide := 13.0 if _wet() else 3.0 + gap * 2.5
	for t in 60:
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * wide
		var x := _site.x + cos(a) * d
		var z := _site.z + sin(a) * d
		if not _ok(x, z):
			continue
		var free := true
		for i in flock.size():
			if i != me and WorldGen.flat_dist(flock[i].seat, Vector3(x, 0, z)) < gap:
				free = false
				break
		if free:
			return Vector3(x, world.height_at(x, z), z)
	return Vector3.INF


func _dir(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _put(b: Dictionary) -> void:
	var c: Critter = b.c
	var s := c.scale
	c.transform = Transform3D(Basis.from_euler(Vector3(b.pitch, b.yaw, b.bank)), b.pos)
	c.scale = s


func scare(from: Vector3) -> void:
	if flying or flock.is_empty():
		return
	flying = true
	_left = _rng.randf_range(_c.sky[0], _c.sky[1])
	var away := _site - from
	_head = atan2(-away.x, -away.z)
	_lead = _site + Vector3(0, 2.0, 0)
	# Wer dem Wagen am nächsten ist, startet zuerst; die Welle läuft durch den Schwarm.
	for b in flock:
		b.wait = maxf(WorldGen.flat_dist(b.pos, from) - away.length() + 8.0, 0.0) * 0.055 + _rng.randf() * 0.35


func _process(dt: float) -> void:
	var tr := Game.truck
	if tr == null or not is_instance_valid(tr) or flock.is_empty():
		return
	dt = minf(dt, 0.1)
	var tp := tr.global_position
	if WorldGen.flat_dist(tp, _lead if flying else _site) > float(_c.range) + 60.0:
		return
	var tv := tr.linear_velocity.length()
	var reach := float(_c.scare) * clampf(0.55 + tv * 0.09, 0.55, 1.7)
	_left -= dt
	if not flying:
		for b in flock:
			if WorldGen.flat_dist(tp, b.pos) < reach:
				scare(tp)
				break
		if not flying and _left <= 0.0:
			scare(_site + _dir(_rng.randf() * TAU) * 10.0)
	else:
		_fly_lead(dt, tp)
	var near := WorldGen.flat_dist(tp, _site) < reach * 2.0
	for b in flock:
		match int(b.st):
			SIT:
				_sit(b, dt, tp, near)
			_:
				_wing(b, dt)


func _fly_lead(dt: float, tp: Vector3) -> void:
	var v: float = _c.v
	var rel := _lead - home
	rel.y = 0.0
	var r: float = _c.r
	# Tangente am Kreis, bei Abweichung nach innen oder außen gedreht
	var out := rel.normalized() if rel.length() > 0.5 else Vector3.RIGHT
	var tan := Vector3(-out.z, 0, out.x) * _side
	var want := (tan - out * clampf((rel.length() - r) / r, -0.5, 1.4)).normalized()
	_head = rotate_toward(_head, atan2(-want.x, -want.z), dt * v / r * 2.2)
	_lead += _dir(_head) * v * dt
	var g := maxf(world.height_at(_lead.x, _lead.z), home.y - 2.0) + float(_c.h)
	_lead.y = move_toward(_lead.y, g, dt * 3.2)
	if _left > 0.0:
		return
	# Landen: neuer Platz mit Abstand zum Wagen
	for t in 12:
		var s := _find_site(home, radius + 14.0)
		if s != Vector3.INF and WorldGen.flat_dist(s, tp) > float(_c.scare) * 1.5:
			_site = s
			flying = false
			break
	if flying:
		_left = 5.0
		return
	_left = _rng.randf_range(_c.ground[0], _c.ground[1])
	for b in flock:
		b.seat = Vector3(0, 0, 1e6)
	for i in flock.size():
		var b := flock[i]
		var p := _seat(i)
		b.seat = p if p != Vector3.INF else _site
		b.go = b.seat
		b.st = LAND
		b.wait = 0.0


func _sit(b: Dictionary, dt: float, tp: Vector3, near: bool) -> void:
	var c: Critter = b.c
	c.air = move_toward(c.air, 0.0, dt * 4.0)
	c.fear = 0.0
	b.pitch = move_toward(b.pitch, 0.0, dt * 3.0)
	b.bank = move_toward(b.bank, 0.0, dt * 3.0)
	if flying:
		b.wait = float(b.wait) - dt
		if float(b.wait) <= 0.0:
			b.st = FLY
			b.wait = 0.0
			var away: Vector3 = (b.pos as Vector3) - tp
			away.y = 0.0
			b.vel = (_dir(_head) + away.normalized() * 0.5).normalized() * float(_c.v) * 0.35 + Vector3(0, 2.2, 0)
			return
	# Umherlaufen, sich nie weit vom Platz entfernen
	b.gt = float(b.gt) - dt
	if float(b.gt) <= 0.0:
		b.gt = _rng.randf_range(2.0, 8.0)
		var a := _rng.randf() * TAU
		var q: Vector3 = (b.seat as Vector3) + Vector3(cos(a), 0, sin(a)) * _rng.randf() * (0.7 if _wet() else 2.4)
		if _ok(q.x, q.z):
			b.go = q
	var p: Vector3 = b.pos
	var to: Vector3 = (b.go as Vector3) - p
	to.y = 0.0
	var pace := 0.35 if kind != "guinea" else 0.7
	var v := pace if to.length() > 0.08 and not (near and c.scale.y > 0.5) else 0.0
	if v > 0.0:
		b.yaw = rotate_toward(b.yaw, atan2(-to.x, -to.z), dt * 3.0)
		p += to.normalized() * minf(v * dt, to.length())
	p.y = world.height_at(p.x, p.z)
	b.pos = p
	_put(b)
	c.tick(dt, v, tp + Vector3(0, 1.0, 0) if near else Vector3.INF)


func _wing(b: Dictionary, dt: float) -> void:
	var c: Critter = b.c
	var p: Vector3 = b.pos
	var vel: Vector3 = b.vel
	var cruise: float = _c.v
	var want: Vector3
	var land := int(b.st) == LAND
	var flare := 0.0
	if land:
		var to: Vector3 = (b.seat as Vector3) - p
		var flat := Vector2(to.x, to.z).length()
		# Gleitpfad: erst heran, dann abbremsen und aufsetzen
		var goal := (b.seat as Vector3) + Vector3(0, clampf((flat - 1.5) * 0.30, 0.0, float(_c.h)), 0)
		flare = 1.0 - clampf((flat - 1.0) / 6.0, 0.0, 1.0)
		want = (goal - p).limit_length(1.0) * lerpf(cruise, 1.6, flare)
		if p.distance_to(b.seat) < 0.35:
			b.st = SIT
			b.pos = b.seat
			b.vel = Vector3.ZERO
			_put(b)
			return
	else:
		var t := Time.get_ticks_msec() * 0.001
		var off: Vector3 = (b.slot as Vector3).rotated(Vector3.UP, _head) + Vector3(sin(t * 0.5 + float(b.ph)), sin(t * 0.7 + float(b.ph) * 2.0) * 0.6, cos(t * 0.43 + float(b.ph))) * float(_c.slot) * 0.25
		want = _dir(_head) * cruise + (_lead + off - p) * 0.7
		want = want.limit_length(cruise * 1.45)
	vel = vel.lerp(want, 1.0 - exp(-dt * lerpf(1.7, 5.0, flare)))
	p += vel * dt
	var floor_y := maxf(world.height_at(p.x, p.z), world.water_level(p.x, p.z) if not land else -INF)
	if p.y < floor_y:
		p.y = floor_y
		vel.y = maxf(vel.y, 0.5)
	b.vel = vel
	b.pos = p
	c.air = move_toward(c.air, 1.0, dt * 3.5)
	c.fear = 1.0
	var hs := Vector2(vel.x, vel.z).length()
	if hs > 0.4:
		var y := atan2(-vel.x, -vel.z)
		var turn := wrapf(y - float(b.yaw), -PI, PI)
		b.yaw = rotate_toward(b.yaw, y, dt * 5.0)
		b.bank = lerpf(b.bank, clampf(turn * 2.4 + (_side * -0.22 if kind == "vulture" and not land else 0.0), -0.7, 0.7), 1.0 - exp(-dt * 3.0))
	b.pitch = lerpf(b.pitch, clampf(atan2(vel.y, maxf(hs, 2.0)) * 0.6, -0.5, 0.6) + flare * 0.55, 1.0 - exp(-dt * 5.0))
	# Kräftig schlagen beim Steigen und Landen, sonst zwischendurch gleiten
	var gl: float = c.sp.glide
	var lazy := smoothstep(0.1, 0.5, sin(Time.get_ticks_msec() * 0.0008 + float(b.ph)) + gl * 1.4 - 0.5) if gl > 0.0 else 0.0
	var need := clampf(0.55 + vel.y * 0.22, 0.30, 1.15)
	if vel.y < 0.8:
		need *= 1.0 - lazy * 0.95
	c.flap = lerpf(c.flap, maxf(need, flare * 1.15), 1.0 - exp(-dt * 4.0))
	_put(b)
	c.tick(dt, 0.0)
