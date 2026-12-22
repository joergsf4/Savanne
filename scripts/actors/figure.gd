class_name Figure
extends Node3D
## Ein Mensch mit Gelenken. `act` sagt, was er tut; Gehen und Rennen ergeben sich aus dem Tempo.

enum { DROP, LEAN, TWIST, ROLL, HX, HY, AL, ALZ, EL, AR, ARZ, ER, LL, KL, LR, KR }

var act := "idle"
var sp: Dictionary
var part := {}
var phase := 0.0              ## Takt gemeinsamer Arbeit (Stampfen, Seilspringen)
var jump := 0.0               ## Höhe über dem Boden
var hand := ""                ## Gegenstand in der Hand
var on_head := ""             ## Last auf dem Kopf
var detail := true
var _t := 0.0
var _step := 0.0
var _p := PackedFloat32Array()
var _far := MeshInstance3D.new()
var _hand := MeshInstance3D.new()
var _load := MeshInstance3D.new()
var _look := Vector2.ZERO
var _near := 75.0


func setup(sd: int, role := "") -> void:
	sp = Folk.spec(sd, role)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_p.resize(16)
	_t = fposmod(sd * 0.7310, 50.0)
	for p: Dictionary in sp.parts:
		var m := MeshInstance3D.new()
		m.name = p.n
		m.mesh = p.mesh
		m.position = p.at
		(self if p.p == "" else part[p.p] as Node3D).add_child(m)
		part[p.n] = m
		m.visibility_range_end = _near
	(part.Head as Node3D).scale = Vector3.ONE * float(sp.head)
	_far.mesh = sp.far
	_far.visibility_range_begin = _near
	_far.visibility_range_end = 380.0
	add_child(_far)
	add_child(_hand)
	(part.Head as Node3D).add_child(_load)
	_load.position = Vector3(0, 0.275, 0)
	_load.visibility_range_end = _near
	_hand.visibility_range_end = _near
	scale = Vector3.ONE * float(sp.scale)


func hold(in_hand := "", head := "") -> void:
	if in_hand != hand:
		hand = in_hand
		_hand.mesh = Folk.prop(in_hand) if in_hand != "" else null
	if head != on_head:
		on_head = head
		_load.mesh = Folk.prop(head) if head != "" else null


## v = Tempo in m/s, focus = wohin die Person schaut
func tick(dt: float, v: float, focus := Vector3.INF) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	detail = cam == null or cam.global_position.distance_to(global_position) < _near + 5.0
	if not detail:
		return
	v /= scale.y
	var q := _pose(v, dt)
	# Kopf folgt dem Blick, der Rumpf hilft ein wenig mit
	var want := Vector2.ZERO
	if focus != Vector3.INF:
		var l := global_transform.affine_inverse() * focus
		want = Vector2(clampf(atan2(-l.x, -l.z), -1.25, 1.25), clampf(atan2(l.y - 1.6, Vector2(l.x, l.z).length()), -0.6, 0.5))
	_look = _look.lerp(want, 1.0 - exp(-dt * 6.0))
	var rate := 1.0 - exp(-dt * (18.0 if v > 0.2 else 11.0))
	for i in 16:
		_p[i] = lerpf(_p[i], q[i], rate)
	var body: Node3D = part.Body
	body.position = Vector3(0, Folk.HIP - _p[DROP] + jump + sin(_t * 1.9) * 0.003, 0)
	body.rotation = Vector3(-_p[LEAN], _p[TWIST] + _look.x * 0.18, _p[ROLL])
	(part.Head as Node3D).rotation = Vector3(_p[HX] + _p[LEAN] * 0.55 + _look.y, _p[HY] + _look.x * 0.75, -_p[ROLL] * 0.6 + sin(_t * 0.7) * 0.03)
	(part.Arm0 as Node3D).rotation = Vector3(_p[AL], 0, -_p[ALZ])
	(part.Arm1 as Node3D).rotation = Vector3(_p[AR], 0, _p[ARZ])
	(part.Fore0 as Node3D).rotation.x = _p[EL]
	(part.Fore1 as Node3D).rotation = Vector3(_p[ER], 0, lerpf((part.Fore1 as Node3D).rotation.z, 1.95 if on_head != "" else 0.0, rate))
	# Beine bleiben unter dem Körper, auch wenn sich der Rumpf neigt
	(part.Leg0 as Node3D).rotation = Vector3(_p[LL] + _p[LEAN], 0, -_p[ROLL])
	(part.Leg1 as Node3D).rotation = Vector3(_p[LR] + _p[LEAN], 0, -_p[ROLL])
	(part.Shin0 as Node3D).rotation.x = -_p[KL]
	(part.Shin1 as Node3D).rotation.x = -_p[KR]
	if part.has("Skirt"):
		var s: Node3D = part.Skirt
		var sit := _p[DROP] > 0.34
		s.visible = not sit
		var sw := (_p[LL] - _p[LR]) * 0.5
		s.rotation = Vector3((_p[LL] + _p[LR]) * 0.42 + _p[LEAN], sw * 0.25, 0)
		s.scale.z = 1.0 + absf(sw) * 0.85
	if hand != "":
		_grip()


## Gegenstand in die rechte Hand legen, Ausrichtung je nach Werkzeug
func _grip() -> void:
	var b: Transform3D = (part.Body as Node3D).transform
	var r := b * (part.Arm1 as Node3D).transform * (part.Fore1 as Node3D).transform * Vector3(0, -Folk.FORE - 0.01, 0)
	var l := b * (part.Arm0 as Node3D).transform * (part.Fore0 as Node3D).transform * Vector3(0, -Folk.FORE - 0.01, 0)
	var rot := Vector3.ZERO
	var at := r
	match hand:
		"pestle":
			at = (r + l) * 0.5
		"hoe":
			at = (r + l) * 0.5
			rot = Vector3(1.25 - _p[LEAN] * 1.1 + maxf(_p[AR] - 1.0, 0.0) * 1.1, 0, 0)
		"broom":
			at = (r + l) * 0.5
			rot = Vector3(0.55, 0, -_p[TWIST] * 1.4)
		"ladle":
			rot = Vector3(0.30, 0, sin(_t * 2.6) * 0.22)
		"camera", "phone", "binocular", "hay", "weave", "cloth":
			at = (r + l) * 0.5
			rot = Vector3(_p[HX] + _look.y, _look.x * 0.75, 0)
		"hammer":
			rot = Vector3(_p[AR] + _p[ER] - 0.2, 0, 0)
		"stick":
			rot = Vector3(0.12, 0, 0)
		"can":
			at = r + Vector3(0, -0.36, 0)
	_hand.transform = Transform3D(Basis.from_euler(rot), at)


func _pose(v: float, dt: float) -> PackedFloat32Array:
	var q := PackedFloat32Array()
	q.resize(16)
	q[ALZ] = 0.10
	q[ARZ] = 0.10
	q[EL] = 0.18
	q[ER] = 0.18
	if sp.old:
		q[LEAN] = 0.20
	if v > 0.12:
		_walk(q, v, dt)
		return q
	var t := _t
	var s := sin(t * 1.3)
	q[AL] = s * 0.03
	q[AR] = -s * 0.03
	q[ROLL] = sin(t * 0.5) * 0.02
	match act:
		"wave":
			q[AR] = 0.15
			q[ARZ] = 2.65 + sin(t * 9.0) * 0.28
			q[ER] = 0.25
			q[HX] = 0.06
		"surrender":
			q[ALZ] = 2.55
			q[ARZ] = 2.55
			q[EL] = 0.35
			q[ER] = 0.35
		"talk":
			var a := maxf(sin(t * 0.9), 0.0)
			var b := maxf(-sin(t * 0.9 + 0.4), 0.0)
			q[AR] = 0.45 * a + sin(t * 4.3) * 0.12 * a
			q[ER] = 0.2 + 1.25 * a + sin(t * 5.1) * 0.22 * a
			q[AL] = 0.40 * b
			q[EL] = 0.2 + 1.15 * b + sin(t * 4.7) * 0.22 * b
			q[HX] = sin(t * 2.3) * 0.06
			q[TWIST] = sin(t * 0.7) * 0.10
		"laugh":
			q[LEAN] = 0.12 + absf(sin(t * 7.0)) * 0.10
			q[HX] = 0.22
			q[AR] = 0.55
			q[ER] = 1.7
			q[ARZ] = -0.25
		"carry":
			_carry(q)
		"draw":
			# Eimer am Seil hochziehen, Hand über Hand
			var a := sin(t * 3.4)
			q[LEAN] = 0.30
			q[AL] = 1.25 + a * 0.45
			q[AR] = 1.25 - a * 0.45
			q[EL] = 0.75 - a * 0.5
			q[ER] = 0.75 + a * 0.5
			q[ALZ] = -0.12
			q[ARZ] = -0.12
			_bend(q, 0.06)
		"pound":
			var a := sin(phase) * 0.5 + 0.5
			a = a * a * (3.0 - 2.0 * a)
			q[LEAN] = 0.34 - a * 0.30
			q[AL] = 1.05 + a * 1.20
			q[AR] = 1.05 + a * 1.20
			q[EL] = 0.70
			q[ER] = 0.45
			q[ALZ] = -0.32
			q[ARZ] = -0.32
			_bend(q, 0.05 * (1.0 - a))
		"hoe":
			var a := fposmod(t * 0.62, 1.0)
			var up := smoothstep(0.0, 0.55, a) * (1.0 - smoothstep(0.62, 0.78, a))
			q[LEAN] = 0.62 - up * 0.55
			q[AL] = 0.75 + up * 1.35
			q[AR] = 0.95 + up * 1.35
			q[EL] = 0.35 + up * 0.5
			q[ER] = 0.35 + up * 0.5
			q[ALZ] = -0.28
			q[ARZ] = -0.28
			_bend(q, 0.07)
			q[HX] = -0.15
		"sweep":
			var a := sin(t * 2.6)
			q[LEAN] = 0.42
			q[TWIST] = a * 0.42
			q[AL] = 0.75
			q[AR] = 0.60
			q[EL] = 0.75
			q[ER] = 0.35
			q[ALZ] = -0.30
			q[ARZ] = -0.15
			q[HX] = -0.10
		"stir":
			q[LEAN] = 0.48 + sin(t * 2.6) * 0.03
			q[AR] = 1.00 + sin(t * 2.6) * 0.16
			q[ARZ] = cos(t * 2.6) * 0.16
			q[ER] = 0.35
			q[AL] = 0.35
			q[EL] = 1.2
			q[ALZ] = 0.35
			_bend(q, 0.10)
			q[HX] = -0.12
		"hang":
			var a := sin(t * 1.1)
			q[AL] = 2.45 + a * 0.18
			q[AR] = 2.45 - a * 0.18
			q[EL] = 0.35
			q[ER] = 0.35
			q[HX] = 0.22
		"feed":
			var a := maxf(sin(t * 1.5), 0.0)
			q[AR] = 0.6 + a * 0.8
			q[AL] = 0.6 + a * 0.8
			q[EL] = 0.9 - a * 0.5
			q[ER] = 0.9 - a * 0.5
			q[LEAN] = 0.10 + a * 0.18
			q[ALZ] = -0.15
			q[ARZ] = -0.15
		"hammer":
			var a := fposmod(t * 1.5, 1.0)
			var up := smoothstep(0.0, 0.6, a) * (1.0 - smoothstep(0.65, 0.8, a))
			q[LEAN] = 0.45
			q[AR] = 0.75 + up * 0.55
			q[ER] = 0.65 + up * 0.8
			q[AL] = 0.85
			q[EL] = 0.35
			_bend(q, 0.12)
			q[HX] = -0.1
		"sit", "weave", "drum", "clap", "tell":
			_sit(q)
			if act == "weave":
				q[AL] = 0.62 + sin(t * 5.0) * 0.10
				q[AR] = 0.62 + cos(t * 5.0) * 0.12
				q[EL] = 1.05
				q[ER] = 1.05
				q[ALZ] = -0.22
				q[ARZ] = -0.22
				q[HX] = -0.34
			elif act == "drum":
				var a := sin(t * 11.0)
				q[AL] = 0.75 + maxf(a, 0.0) * 0.35
				q[AR] = 0.75 + maxf(-a, 0.0) * 0.35
				q[EL] = 0.85
				q[ER] = 0.85
				q[HX] = sin(t * 5.5) * 0.12
				q[ROLL] = sin(t * 2.75) * 0.06
			elif act == "clap":
				var a := absf(sin(t * 5.5))
				q[AL] = 0.85
				q[AR] = 0.85
				q[EL] = 1.1
				q[ER] = 1.1
				q[ALZ] = -0.32 + a * 0.38
				q[ARZ] = -0.32 + a * 0.38
				q[ROLL] = sin(t * 2.75) * 0.07
			elif act == "tell":
				q[AR] = 0.9 + sin(t * 1.7) * 0.4
				q[ER] = 0.8 + sin(t * 2.9) * 0.4
				q[ARZ] = 0.35 + sin(t * 1.1) * 0.3
				q[AL] = 0.6 + maxf(sin(t * 1.3), 0.0) * 0.5
				q[EL] = 0.9
				q[HY] = sin(t * 0.8) * 0.45
		"photo":
			# Kamera am Auge, leicht in die Knie
			q[AL] = 1.18
			q[AR] = 1.18
			q[EL] = 1.82
			q[ER] = 1.82
			q[ALZ] = -0.26
			q[ARZ] = -0.26
			_bend(q, 0.05)
			q[LEAN] = 0.08
		"kneel_photo":
			q[AL] = 1.18
			q[AR] = 1.18
			q[EL] = 1.82
			q[ER] = 1.82
			q[ALZ] = -0.26
			q[ARZ] = -0.26
			q[DROP] = 0.42
			q[LL] = 1.50
			q[KL] = 1.45
			q[LR] = -0.05
			q[KR] = 1.50
		"selfie":
			q[AR] = 1.75
			q[ARZ] = 0.30
			q[ER] = 0.12
			q[AL] = 0.1
			q[ALZ] = 1.0 + sin(t * 3.0) * 0.1
			q[EL] = 1.9
			q[HX] = 0.12
			q[ROLL] = 0.08
		"point":
			q[AR] = 1.50 + sin(t * 1.1) * 0.05
			q[ARZ] = 0.12
			q[ER] = 0.08
			q[AL] = 0.2
			q[EL] = 0.9
			q[HX] = 0.04
		"spy":
			q[AL] = 1.18
			q[AR] = 1.18
			q[EL] = 1.86
			q[ER] = 1.86
			q[ALZ] = -0.28
			q[ARZ] = -0.28
			q[HY] = sin(t * 0.35) * 0.5
		"dance":
			var b := t * 5.5
			q[ROLL] = sin(b) * 0.13
			q[TWIST] = sin(b * 0.5) * 0.35
			q[AL] = 0.8 + sin(b) * 0.6
			q[AR] = 0.8 - sin(b) * 0.6
			q[ALZ] = 0.7
			q[ARZ] = 0.7
			q[EL] = 1.1
			q[ER] = 1.1
			q[LL] = maxf(sin(b), 0.0) * 0.62
			q[KL] = maxf(sin(b), 0.0) * 1.0
			q[LR] = maxf(-sin(b), 0.0) * 0.62
			q[KR] = maxf(-sin(b), 0.0) * 1.0
			q[DROP] = 0.03 * absf(cos(b))
		"cheer":
			q[ALZ] = 2.6 + sin(t * 12.0) * 0.2
			q[ARZ] = 2.6 - sin(t * 12.0) * 0.2
			q[HX] = 0.18
		"skip":
			q[AL] = 0.2
			q[AR] = 0.2
			q[ALZ] = 0.45
			q[ARZ] = 0.45
			var a := clampf(jump * 4.0, 0.0, 1.0)
			q[LL] = 0.55 * a
			q[LR] = 0.55 * a
			q[KL] = 1.1 * a
			q[KR] = 1.1 * a
		"turn_rope":
			q[AR] = 0.95 + sin(phase) * 0.42
			q[ARZ] = 0.10 + cos(phase) * 0.35
			q[ER] = 0.25
		"kick":
			q[LR] = 0.85
			q[KR] = 0.15
			q[LL] = -0.10
			q[AL] = 0.7
			q[AR] = -0.5
			q[LEAN] = -0.12
		"stoop":
			q[LEAN] = 0.95
			q[AL] = 1.0
			q[AR] = 1.0
			_bend(q, 0.16)
		"read":
			_sit(q)
			q[AL] = 0.7
			q[AR] = 0.7
			q[EL] = 1.0
			q[ER] = 1.0
			q[HX] = -0.3
	if on_head != "":
		_carry(q)
	elif hand == "stick" and act in ["idle", "talk"]:
		q[AR] = 0.42
		q[ER] = 0.75
	elif hand == "camera" and act in ["idle", "talk", "laugh"]:
		q[AL] = 0.42
		q[AR] = 0.42
		q[EL] = 1.35
		q[ER] = 1.35
		q[ALZ] = -0.22
		q[ARZ] = -0.22
	return q


func _carry(q: PackedFloat32Array) -> void:
	q[LEAN] = 0.0
	q[HX] = 0.0
	q[ROLL] = 0.0
	q[ARZ] = 2.20
	q[AR] = 0.0
	q[ER] = 0.0


func _bend(q: PackedFloat32Array, drop: float) -> void:
	q[DROP] = drop
	var a := acos(clampf(1.0 - drop / (Folk.THIGH + Folk.SHIN), -1.0, 1.0))
	q[LL] = a
	q[LR] = a
	q[KL] = a * 2.0
	q[KR] = a * 2.0


func _sit(q: PackedFloat32Array) -> void:
	q[DROP] = 0.79
	q[LL] = 1.98
	q[LR] = 1.88
	q[KL] = 0.95
	q[KR] = 0.80
	q[AL] = 0.55
	q[AR] = 0.55
	q[EL] = 0.55
	q[ER] = 0.55


func _walk(q: PackedFloat32Array, v: float, dt: float) -> void:
	var run := smoothstep(1.9, 3.0, v)
	var a := clampf(0.22 + v * 0.15, 0.0, 0.80)
	# Schrittlänge aus dem Ausschlag, damit die Füße nicht rutschen
	_step = fposmod(_step + v * dt / (4.0 * 0.86 * sin(a)) * TAU, TAU)
	for i in 2:
		var w := _step + i * PI
		var th := sin(w) * a
		# Beim Vorschwingen beugt sich das Knie
		var swing := maxf(cos(w), 0.0)
		q[LL + i * 2] = th + run * 0.12
		q[KL + i * 2] = 0.06 + swing * lerpf(0.75, 1.65, run)
		var arm := -sin(w) * lerpf(0.42, 0.85, run)
		q[AL + i * 3] = arm + run * 0.1
		q[EL + i * 3] = lerpf(0.25, 1.55, run)
	q[DROP] = (1.0 - cos(a * absf(sin(_step)))) * 0.80 + run * 0.03 - run * absf(cos(_step)) * 0.07
	q[LEAN] = 0.03 + run * 0.17 + (0.16 if sp.old else 0.0)
	q[TWIST] = sin(_step) * 0.09
	q[ROLL] = cos(_step) * 0.025
	if on_head != "":
		var l := q[AL]
		_carry(q)
		q[AL] = l * 0.8
		q[TWIST] = 0.0
	elif act == "wave":
		q[ARZ] = 2.65 + sin(_t * 9.0) * 0.28
		q[AR] = 0.1
		q[ER] = 0.2
	elif hand == "camera":
		q[AR] = 0.42
		q[AL] = 0.42
		q[EL] = 1.35
		q[ER] = 1.35
		q[ALZ] = -0.22
		q[ARZ] = -0.22
	elif hand == "stick":
		q[AR] = 0.35 + sin(_step) * 0.18
		q[ER] = 0.7
	elif hand in ["hoe", "pestle", "broom", "hammer", "ladle", "hay"]:
		q[AR] = 0.55
		q[AL] = 0.55
		q[EL] = 1.0
		q[ER] = 1.0
		q[ALZ] = -0.2
		q[ARZ] = -0.2
