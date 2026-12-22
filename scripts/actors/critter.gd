class_name Critter
extends Node3D
## Ein Tier mit Gelenken. Bewegt sich selbst passend zum Tempo: Schritt, Trab, Galopp, Grasen,
## Umsehen, Liegen, Fliegen. Wohin es läuft, entscheiden Herd, Wildlife und Birds.

var kind := ""
var sp: Dictionary
var part := {}                ## Name -> Gelenk
var detail := true            ## nah genug für Einzelteile
var self_run := false         ## läuft ohne Herde (Ziegen im Dorf, Patienten)
var want_lie := false
var lie := 0.0
var fear := 0.0               ## 0 ruhig, 1 auf der Flucht
var air := 0.0                ## Vögel: 0 am Boden, 1 in der Luft
var flap := 1.0               ## Schlagstärke
var yawn := 0.0
var busy := false             ## Vogel pickt gerade
var _far := MeshInstance3D.new()
var _t := 0.0
var _ph := 0.0
var _wing := 0.0
var _graze := 0.0
var _alert := 0.0
var _look := Vector2.ZERO
var _aim := Vector2.ZERO
var _mode := 0                ## 0 schauen, 1 fressen
var _mode_t := 0.0
var _ear_t := 0.0
var _one_leg := 0.0
var _yaw0 := 0.0
var _lean := 0.0
var _rng := RandomNumberGenerator.new()
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _rest := {}

const WALK: Array[float] = [0.25, 0.75, 0.0, 0.5]
const TROT: Array[float] = [0.5, 1.0, 0.0, 0.5]
const RUN: Array[float] = [0.5, 0.62, 0.0, 0.12]


func setup(k: String, s: Dictionary) -> void:
	kind = k
	sp = s
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for p: Dictionary in sp.parts:
		var m := MeshInstance3D.new()
		m.name = p.n
		m.mesh = p.mesh
		m.position = p.at
		m.rotation.x = p.rot
		(self if p.p == "" else part[p.p] as Node3D).add_child(m)
		part[p.n] = m
		_rest[p.n] = p.at
		if p.get("air", false):
			m.visible = false
	for i in 4:
		if part.has("Leg%d" % i):
			_legs.append(part["Leg%d" % i])
		if part.has("Shin%d" % i):
			_shins.append(part["Shin%d" % i])
	_far.mesh = sp.far
	_far.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_far)
	scale = Vector3.ONE * float(sp.scale)
	set_range(500.0)
	set_seed(randi())


func set_seed(s: int) -> void:
	_rng.seed = s
	_t = _rng.randf() * 100.0
	_ph = _rng.randf()
	_mode_t = _rng.randf() * 4.0


## Ab welcher Entfernung das Tier verschwindet; nah Einzelteile, fern ein Netz.
func set_range(end: float) -> void:
	var n := minf(sp.near, end)
	for p: Node3D in part.values():
		(p as MeshInstance3D).visibility_range_end = n
	_far.visibility_range_begin = n
	_far.visibility_range_end = maxf(end, n + 1.0)


## Jungtier: kleiner, aber mit großem Kopf
func make_young() -> void:
	if part.has("Head"):
		(part.Head as Node3D).scale = Vector3.ONE * 1.28


## Selbständig stehen, grasen, sich umsehen
func run_alone(sd: int, lying := false) -> void:
	self_run = true
	set_seed(sd)
	want_lie = lying
	lie = 1.0 if lying else 0.0


func _process(dt: float) -> void:
	if self_run:
		var t := Game.truck
		var f := Vector3.INF
		if t != null and is_instance_valid(t) and t.global_position.distance_to(global_position) < 16.0:
			f = t.global_position + Vector3(0, 0.8, 0)
		tick(minf(dt, 0.1), 0.0, f)


## v = Tempo in m/s, focus = worauf das Tier schaut (INF: nichts Besonderes)
func tick(dt: float, v: float, focus := Vector3.INF) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		detail = cam.global_position.distance_to(global_position) < float(sp.near) + 6.0
	if not detail:
		lie = move_toward(lie, 1.0 if want_lie else 0.0, dt)
		return
	v /= maxf(scale.y, 0.05)
	match sp.type:
		"quad":
			_quad(dt, v, focus)
		"bird":
			_bird(dt, v, focus)
		"croc":
			_croc(dt, v)
		"meerkat":
			_meerkat(dt, focus)


func _ease(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)


## Blickrichtung zum Ziel im Körpersystem: (Gier, Nick)
func _aim_at(f: Vector3, eye: float) -> Vector2:
	var l := global_transform.affine_inverse() * f
	l.y -= eye
	return Vector2(clampf(atan2(-l.x, -l.z), -1.5, 1.5), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.6, 0.5))


## Zwei Knochen auf einen Fußpunkt richten (nach vorn f, unter der Hüfte h).
func _ik(i: int, f: float, h: float, u: float, l: float, bend: float) -> void:
	var d := clampf(sqrt(f * f + h * h), absf(u - l) + 0.01, (u + l) * 0.9995)
	var phi := atan2(f, h)
	var a := acos(clampf((u * u + d * d - l * l) / (2.0 * u * d), -1.0, 1.0))
	var b := acos(clampf((u * u + l * l - d * d) / (2.0 * u * l), -1.0, 1.0))
	_legs[i].rotation.x = phi + a * bend
	_shins[i].rotation.x = -(PI - b) * bend


func _quad(dt: float, v: float, focus: Vector3) -> void:
	var leg: float = sp.leg
	var g := v / sqrt(leg * 9.8)
	var trot := smoothstep(0.65, 1.1, g) * float(sp.trot)
	var run := smoothstep(1.5, 2.3, g) * float(sp.gallop)
	var duty := lerpf(lerpf(0.64, 0.47, trot), 0.31, run)
	var amp := leg * lerpf(lerpf(0.34, 0.44, trot), 0.60, run) * clampf(v / 0.45, 0.0, 1.0)
	if v > 0.02:
		_ph = fposmod(_ph + v * dt * duty / (2.0 * maxf(amp, leg * 0.05)), 1.0)
	lie = move_toward(lie, 1.0 if want_lie and v < 0.1 and fear < 0.2 else 0.0, dt * (0.5 if fear < 0.2 else 2.2))
	var li := smoothstep(0.0, 1.0, lie)
	# Rumpf: federt im Takt, im Galopp mit Sprung und Nicken
	var w := TAU * _ph
	var mv := clampf(v / 0.45, 0.0, 1.0)
	var bob := sin(w * 2.0) * leg * 0.018 * mv * (1.0 - run) + (sin(w - 0.6) * 0.5 + 0.5) * float(sp.hop) * leg * run - leg * 0.03 * run
	var body: Node3D = part.Body
	var drop: float = float(sp.drop) * li
	var breathe := sin(_t * (1.6 + fear * 5.0)) * 0.006 * leg
	body.position.y = float(sp.mid) + bob - drop + breathe
	body.position.x = sin(w) * leg * 0.022 * mv * (1.0 - trot)
	body.rotation.x = cos(w - 0.3) * 0.10 * run * (1.0 + float(sp.hop) * 2.0) - smoothstep(0.0, 1.0, _graze) * (0.07 if float(sp.graze_drop) > 0.0 else 0.0)
	var turn := wrapf(global_rotation.y - _yaw0, -PI, PI) / maxf(dt, 0.001)
	_yaw0 = global_rotation.y
	_lean = lerpf(_lean, clampf(turn * v * 0.035, -0.28, 0.28), _ease(5.0, dt))
	body.rotation.z = _lean + sin(w) * 0.018 * mv * (1.0 - run)
	for i in 4:
		var s: Array = sp.feet[i]
		var off := lerpf(lerpf(WALK[i], TROT[i], trot), RUN[i], run)
		var p := fposmod(_ph + off, 1.0)
		var f := 0.0
		var up := 0.0
		if p < duty:
			f = amp * (1.0 - 2.0 * p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			f = lerpf(-amp, amp, q * q * (3.0 - 2.0 * q))
			up = sin(PI * q) * leg * lerpf(0.10, 0.26, maxf(run, trot * 0.6)) * mv
		var hip: float = s[2]
		var u: float = s[3]
		var l := hip * 1.02 - u
		var h := hip + bob * (0.7 if run > 0.0 else 1.0) - drop - up
		# Körperneigung ausgleichen, damit die Hufe am Boden bleiben
		h += body.rotation.x * float(s[1]) * -1.0 * (1.0 - run * 0.4)
		_ik(i, f, h, u, l, float(sp.bend) if i >= 2 else 1.0)
		_legs[i].rotation.x -= body.rotation.x
		var base: Vector3 = _rest["Leg%d" % i]
		_legs[i].position.z = base.z
		if li > 0.0:
			# Liegen: Unterarm nach vorn (Katzen) oder Vorderbeine untergeschlagen (Huftiere)
			var th := acos(clampf((hip - drop - float(s[6]) * 1.2) / u, 0.0, 1.0))
			var tuck: bool = i < 2 and sp.tuck
			var ua := th if tuck else -th
			_legs[i].rotation.x = lerp_angle(_legs[i].rotation.x, ua, li)
			_shins[i].rotation.x = lerpf(_shins[i].rotation.x, -1.48 - ua if tuck else 1.50 - ua, li)
			_legs[i].position.z = base.z - (0.0 if tuck else leg * (0.34 if i < 2 else 0.26)) * li
	# Verhalten im Stand
	_mode_t -= dt
	if _mode_t <= 0.0:
		_mode = 1 if _mode != 1 and _rng.randf() < 0.75 else 0
		_mode_t = _rng.randf_range(4.0, 11.0) if _mode == 1 else _rng.randf_range(1.8, 4.5)
		_aim = Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.15, 0.15))
	var watching := focus != Vector3.INF
	_alert = lerpf(_alert, 1.0 if watching or fear > 0.3 else 0.0, _ease(7.0, dt))
	var eat := _mode == 1 and not watching and fear < 0.1 and v < 1.4 and lie < 0.2
	_graze = move_toward(_graze, 1.0 if eat else 0.0, dt * (0.8 if fear < 0.1 else 3.5))
	var want := Vector2.ZERO
	if watching:
		want = _aim_at(focus, float(sp.mid) * 1.3)
	elif not eat and v < 1.4:
		want = _aim
	_look = _look.lerp(want, _ease(4.0, dt))
	var gz := smoothstep(0.0, 1.0, _graze)
	var neck: Node3D = part.Neck
	var head: Node3D = part.Head
	var nod := sin(w * 2.0 + 0.6) * 0.045 * mv * (1.0 - run) + sin(w) * 0.10 * run
	var drop_n: Vector3 = _rest.Neck
	neck.position = drop_n + Vector3(0, -0.7, -0.35) * float(sp.graze_drop) * gz
	neck.rotation.x = gz * float(sp.graze_neck) + _alert * 0.14 - run * 0.30 + nod + _look.y * 0.3 + sin(_t * 0.9) * 0.015
	neck.rotation.y = _look.x * 0.5 * (1.0 - gz)
	head.rotation.x = gz * (float(sp.graze_head) + sin(_t * 7.0) * 0.045) + run * 0.16 - nod * 0.7 + _look.y * 0.5 - _alert * 0.05
	head.rotation.y = _look.x * 0.5 * (1.0 - gz) + gz * sin(_t * 0.6) * 0.18
	head.rotation.z = sin(_t * 0.45) * 0.10 * (1.0 - gz) * (1.0 - fear)
	_ears(dt, run)
	if part.has("Tail"):
		# Fliegen verscheuchen in Schüben, beim Rennen hochgestellt
		var sw := smoothstep(0.35, 0.9, sin(_t * 0.7)) * (1.0 - run)
		var tail: Node3D = part.Tail
		tail.rotation.x = lerpf(tail.rotation.x, float(sp.tail_run) * maxf(run, fear * clampf(v * 0.4, 0.0, 1.0)) - trot * 0.3, _ease(6.0, dt))
		tail.rotation.z = sin(_t * 5.5) * 0.65 * sw + sin(w * 2.0) * 0.08 * mv
	if part.has("Trunk0"):
		_trunk(gz)
	if part.has("Jaw"):
		yawn = maxf(yawn - dt * 0.35, 0.0)
		(part.Jaw as Node3D).rotation.x = -sin(minf(yawn, 1.0) * PI) * 0.85
		head.rotation.x += sin(minf(yawn, 1.0) * PI) * 0.42


func _ears(dt: float, run: float) -> void:
	if not part.has("Ear0"):
		return
	_ear_t -= dt
	if _ear_t < -0.35:
		_ear_t = _rng.randf_range(0.6, 4.0)
	var big := part.has("Trunk0")
	for i in 2:
		var sx := i * 2.0 - 1.0
		var e: Node3D = part["Ear%d" % i]
		if big:
			# Elefanten fächeln; bei Unruhe stellen sie die Ohren weit auf
			e.rotation.y = sx * (lerpf(-0.55 + sin(_t * 1.7) * 0.32, 0.30 + sin(_t * 4.0) * 0.08, _alert))
		else:
			var flick := sin(maxf(-_ear_t, 0.0) / 0.35 * TAU * 2.0) * 0.5 if _ear_t < 0.0 and int(_t) % 2 == i else 0.0
			e.rotation.z = flick * sx + sin(_t * 1.3 + i) * 0.05
			e.rotation.x = lerpf(e.rotation.x, -run * 0.9, _ease(8.0, dt))
			e.rotation.y = -sx * _alert * 0.25


func _trunk(gz: float) -> void:
	# Rüssel pendelt; beim Fressen greift er Gras und führt es zum Maul
	var cyc := fposmod(_t * 0.16, 1.0)
	var curl := smoothstep(0.45, 0.62, cyc) * (1.0 - smoothstep(0.80, 0.95, cyc)) * gz
	for i in 4:
		var t: Node3D = part["Trunk%d" % i]
		var base: float = [0.28, -0.20, -0.06, 0.10][i]
		var up: float = [0.75, 0.15, 0.55, 0.65][i]
		var eat: float = [0.45, -0.75, -1.05, -0.95][i]
		t.rotation.x = lerpf(lerpf(base, up, _alert * 0.55), eat, curl) + sin(_t * 1.1 - i * 0.7) * 0.07 - (float(sp.graze_neck) * gz * 0.5 if i == 0 else 0.0)
		t.rotation.z = sin(_t * 0.8 - i * 0.6) * 0.09


func _bird(dt: float, v: float, focus: Vector3) -> void:
	var leg: float = sp.leg
	var ak := smoothstep(0.0, 1.0, air)
	var ost := kind == "ostrich"
	var g := v / sqrt(leg * 9.8)
	var run := smoothstep(0.9, 2.2, g)
	var duty := lerpf(0.62, 0.36, run)
	var amp := leg * lerpf(0.34, 0.66, run) * clampf(v / 0.25, 0.0, 1.0)
	if v > 0.01 and air < 0.5:
		_ph = fposmod(_ph + v * dt * duty / (2.0 * maxf(amp, leg * 0.06)), 1.0)
	var w := TAU * _ph
	var mv := clampf(v / 0.25, 0.0, 1.0) * (1.0 - ak)
	_mode_t -= dt
	if _mode_t <= 0.0:
		_mode = 1 if _mode != 1 and _rng.randf() < 0.75 else 0
		_mode_t = _rng.randf_range(3.0, 9.0) if _mode == 1 else _rng.randf_range(1.5, 5.0)
		_aim = Vector2(_rng.randf_range(-1.1, 1.1), 0.0)
		_one_leg = 1.0 if kind == "flamingo" and _mode == 0 and _rng.randf() < 0.5 else 0.0
	var watching := focus != Vector3.INF
	busy = _mode == 1 and not watching and fear < 0.1 and v < 1.0 and air <= 0.0
	_alert = lerpf(_alert, 1.0 if watching or fear > 0.3 else 0.0, _ease(8.0, dt))
	_graze = move_toward(_graze, 1.0 if busy else 0.0, dt * (1.6 if fear < 0.1 else 5.0))
	var gz := smoothstep(0.0, 1.0, _graze)
	var body: Node3D = part.Body
	var beat := sin(_wing)
	body.position.y = float(sp.mid) + absf(sin(w)) * leg * 0.05 * mv - beat * 0.05 * flap * ak * leg - run * leg * 0.05
	body.rotation.x = -gz * (0.50 if ost else 0.32) * (1.0 - ak) + sin(w * 2.0) * 0.03 * mv
	body.rotation.z = sin(w) * 0.05 * mv
	# Beine: laufen, auf einem Bein stehen, im Flug nach hinten gestreckt
	for i in 2:
		var s: Array = sp.feet[i]
		var p := fposmod(_ph + i * 0.5, 1.0)
		var f := 0.0
		var up := 0.0
		if p < duty:
			f = amp * (1.0 - 2.0 * p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			f = lerpf(-amp, amp, q * q * (3.0 - 2.0 * q))
			up = sin(PI * q) * leg * lerpf(0.16, 0.34, run) * mv
		if i == 1 and _one_leg > 0.0 and v < 0.05 and fear < 0.1 and air <= 0.0:
			up = leg * 0.52
			f = -leg * 0.05
		var hip: float = s[2]
		var h := hip - up + (body.position.y - float(sp.mid)) + body.rotation.x * float(s[1])
		_ik(i, f - (0.02 * leg), h, float(s[3]), hip * 1.01 - float(s[3]), -1.0)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x - body.rotation.x, -1.42, ak)
		_shins[i].rotation.x = lerpf(_shins[i].rotation.x, -0.08, ak)
	# Hals: jedes Glied zwischen aufrecht, fressend und fliegend überblenden
	var n: int = sp.neck
	var pr := 0.0
	var want := _aim_at(focus, float(sp.mid) * 1.5) if watching else (_aim if not busy and v < 1.0 else Vector2.ZERO)
	_look = _look.lerp(want * (1.0 - ak), _ease(6.0, dt))
	var peck := maxf(sin(_t * 6.0) - 0.55, 0.0) * 14.0 * gz if kind != "flamingo" else sin(_t * 3.0) * 4.0 * gz
	var fly := maxf(ak, run if ost else 0.0)
	for i in n + 1:
		var a := lerpf(lerpf(sp.up[i], float(sp.feed[i]) + (peck if i < n else 0.0), gz), sp.fly[i], fly)
		a += sin(_t * 1.1 + i) * 2.0 + (sin(w * 2.0 - i * 0.5) * 5.0 * mv if i < n else -sin(w * 2.0) * 4.0 * mv)
		var nd: Node3D = part["Neck%d" % i] if i < n else part.Head
		nd.rotation.x = deg_to_rad(a - pr) - (body.rotation.x if i == 0 else 0.0)
		pr = a
	(part.Head as Node3D).rotation.y = _look.x * 0.8 * (1.0 - gz)
	# Flügel
	var open := ak
	if ost:
		open = run * 0.55
	var sp_open := open > 0.02
	(part.Fold as Node3D).visible = not sp_open or ost
	if sp_open:
		_wing += dt * TAU * float(sp.beat) * (1.0 if not ost else 0.5) * lerpf(0.75, 1.15, clampf(flap, 0.0, 1.5) / 1.5)
	for i in 2:
		var sx := i * 2.0 - 1.0
		var a: Node3D = part["Wing%d" % i]
		var b: Node3D = part["Tip%d" % i]
		a.visible = sp_open
		b.visible = sp_open
		if not sp_open:
			continue
		var fl := beat * 0.82 * flap + 0.12 + (1.0 - flap) * 0.10
		var tip := sin(_wing - 0.95) * 0.85 * flap - 0.05 + (1.0 - flap) * 0.12
		if ost:
			fl = -0.25 + beat * 0.12
			tip = -0.5
		a.rotation = Vector3(-cos(_wing) * 0.22 * flap, -sx * (1.0 - open) * 1.25, sx * fl)
		b.rotation = Vector3(0, -sx * ((1.0 - open) * 1.3 + maxf(cos(_wing), 0.0) * 0.30 * flap), sx * tip)
		a.scale = Vector3.ONE * lerpf(0.45, 1.0, minf(open * 1.6, 1.0))


func _croc(dt: float, v: float) -> void:
	_ph += dt * (2.0 + v * 3.2)
	var mv := clampf(v / 0.6, 0.0, 1.0)
	var wet := air          ## schwimmend: Beine angelegt, Schwanz schlägt
	for i in 3:
		(part["Tail%d" % i] as Node3D).rotation.y = sin(_ph * (1.3 if mv > 0.0 else 0.25) - i * 0.9) * lerpf(0.10, 0.34, mv) + 0.08
	(part.Body as Node3D).rotation.y = sin(_ph * 1.3 + 0.8) * 0.10 * mv
	(part.Body as Node3D).position.y = float(sp.mid) + 0.10 * mv * (1.0 - wet)
	(part.Head as Node3D).rotation.y = -sin(_ph * 1.3 + 0.8) * 0.12 * mv + sin(_t * 0.23) * 0.15 * (1.0 - mv)
	# Beim Sonnen steht das Maul offen
	yawn = move_toward(yawn, 1.0 if mv < 0.1 and wet < 0.5 and sin(_t * 0.11) > 0.1 else 0.0, dt * 0.7)
	(part.Jaw as Node3D).rotation.x = -0.42 * smoothstep(0.0, 1.0, yawn)
	(part.Head as Node3D).rotation.x = 0.16 * smoothstep(0.0, 1.0, yawn)
	for i in 4:
		var s := 1.0 if i % 3 == 0 else -1.0
		_legs[i].rotation = Vector3(0, sin(_ph * 1.3) * 0.55 * s * mv - wet * (i % 2 * 2.0 - 1.0) * 0.9, 0)
		_legs[i].position.y = float((_rest["Leg%d" % i] as Vector3).y) + maxf(cos(_ph * 1.3) * s, 0.0) * 0.06 * mv - 0.08 * mv * (1.0 - wet)


func _meerkat(dt: float, focus: Vector3) -> void:
	_mode_t -= dt
	if _mode_t <= 0.0:
		_mode = _rng.randi() % 3
		_mode_t = _rng.randf_range(1.2, 4.0)
		_aim = Vector2(_rng.randf_range(-1.3, 1.3), _rng.randf_range(-0.1, 0.3))
	var watching := focus != Vector3.INF
	# Ruckartig umsehen, dann stillhalten
	_look = _look.lerp(_aim_at(focus, 0.4) if watching else _aim, _ease(14.0, dt))
	_graze = lerpf(_graze, 1.0 if _mode == 2 and not watching else 0.0, _ease(5.0, dt))
	_alert = lerpf(_alert, 1.0 if watching else 0.0, _ease(8.0, dt))
	var body: Node3D = part.Body
	body.scale = Vector3(1.0 - _alert * 0.10, 1.0 + _alert * 0.14 + sin(_t * 3.0) * 0.012, 1.0 - _alert * 0.10)
	body.rotation.x = -_graze * 0.75
	body.rotation.y = _look.x * 0.25
	(part.Head as Node3D).rotation = Vector3(_look.y - _graze * 0.35, _look.x * 0.75, sin(_t * 0.8) * 0.16 * (1.0 - _alert))
	for i in 2:
		(part["Arm%d" % i] as Node3D).rotation.x = _graze * (0.9 + sin(_t * 16.0 + i * PI) * 0.55) + sin(_t * 1.5 + i) * 0.06
	(part.Tail as Node3D).rotation.y = sin(_t * 1.2) * 0.3
