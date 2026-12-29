class_name Figure
extends Node3D
## Ein Mensch mit Gelenken. `act` sagt, was er tut; Gehen und Rennen ergeben sich aus dem Tempo.
## Jede Tätigkeit ist eine Funktion _act_<name>, die Gelenkwinkel und Fußpunkte in _p schreibt.
## Füße (und Hände am Werkzeug) werden als Punkte vorgegeben, Knie und Ellbogen daraus berechnet.

enum { DROP, LEAN, TWIST, ROLL, HX, HY, AL, ALZ, EL, AR, ARZ, ER, LL, KL, LR, KR,
	SX, Z0, Y0, F0, X0, Z1, Y1, F1, X1, S0, S1, W0, W1, V0, V1, P0, P1, SZ, HZ, COUNT }
## SX, SZ Hüfte seitlich und vor; HZ Kopf zur Schulter; je Fuß Z/Y/X und Neigung F; S Ellbogen nach außen, W/V Handgelenk vor und seitlich, P Hand um den Unterarm

const SLIM := 28.0                            ## ab hier wirft das Fernmodell den Schatten
const ARM := Folk.FORE + 0.01                 ## Ellbogen bis Handteller
const PALM := Vector3(0, -ARM, 0)
const LEG2 := 2.0 * Folk.THIGH * Folk.SHIN
const LEGQ := Folk.THIGH * Folk.THIGH + Folk.SHIN * Folk.SHIN
const ANKLE := Folk.HIP - Folk.THIGH - Folk.SHIN
const DOWN := Vector3(0, -1, 0)
const FACE := 25.0                            ## so weit lebt das Gesicht
const FINE := 45.0                            ## so weit federn die Hände nach
## Stiele: Abstand der rechten Hand zum Nullpunkt, Nullpunkt bis Spitze
const SHAFT := {"stick": [0.0, 0.88], "hoe": [0.28, 0.75], "broom": [0.22, 0.80], "pestle": [0.30, 0.70]}
const TWO := ["plan", "camera", "phone", "binocular", "hay", "cloth", "medbox"]
## Mimik: Brauen hoch, Brauen schief, Mund (0 zu, 1 redet, 2 lacht, 3 singt, 4 erschrocken)
const MOOD := {"cheer": [.007, 0.0, 2], "jubel": [.007, 0.0, 2], "dance": [.005, .05, 3], "clap": [.004, 0.0, 3], "wave": [.007, 0.0, 2], "hitch": [.006, 0.0, 2], "laugh": [.005, 0.0, 2],
	"tell": [.005, .08, 1], "talk": [.002, .05, 0], "selfie": [.006, 0.0, 0], "skip": [.005, 0.0, 2], "surrender": [.008, 0.0, 4], "kneel_up": [.007, .06, 0],
	"cuffed": [-.003, 0.0, 0], "captive": [-.005, 0.0, 0], "cuff": [-.005, 0.0, 0], "lead": [-.004, 0.0, 0], "photo": [.003, .10, 0], "kneel_photo": [.003, .10, 0],
	"pound": [-.003, 0.0, 0], "hoe": [-.004, 0.0, 0], "hammer": [-.005, .06, 0], "weave": [-.003, 0.0, 0], "spy": [-.003, 0.0, 0], "survey": [-.003, 0.0, 0], "kick": [-.003, 0.0, 0]}
## Hier wandert der Blick frei umher; bei allem anderen bleibt er bei der Arbeit
const FREE := ["idle", "", "talk", "sit", "carry", "clap", "cuffed", "captive", "spy", "drum", "lead", "climb"]

## Aufgenommene Bewegungen je Person, siehe Moves
const MOVES: Moves = preload("res://assets/moves.res")
const STAND: Array[StringName] = [&"steh_a", &"steh_b", &"steh_c"]
const TALK: Array[StringName] = [&"red_a", &"red_b", &"red_c"]
const LAUGH: Array[StringName] = [&"lach_a", &"lach_b", &"lach_c"]
const DANCE: Array[StringName] = [&"tanz_a", &"tanz_b", &"tanz_c", &"tanz_d"]
const GEST := {1: &"arme", 2: &"huefte", 3: &"schau", 7: &"warte"}

var act := "idle"
var sp: Dictionary
var part := {}
var phase := 0.0              ## Takt gemeinsamer Arbeit (Stampfen, Seilspringen)
var jump := 0.0               ## Höhe über dem Boden
var rig := {}                 ## Vorgaben fürs Ein- und Aussteigen, siehe Boarding
var hand := ""                ## Gegenstand in der Hand
var on_head := ""             ## Last auf dem Kopf
var detail := true
var _t := 0.0
var _step := 0.0
var _p := PackedFloat32Array()
var _back := PackedFloat32Array()             ## Haltung im Bild davor
var _off := PackedFloat32Array()              ## Abstand zur neuen Haltung, klingt beim Wechsel ab
var _k := 1.0
var _dur := 0.4
var _fresh := true
var _since := 0.0                             ## Sekunden seit dem letzten Wechsel
var _fn := Callable()
var _act := "?"
var _had := ""
var _top := ""
var _moving := false
var _gest := 0                                ## Geste im Stehen; beim Reden: hört zu (0) oder spricht (20)
var _was := 0
var _wait := 2.0
var _far := MeshInstance3D.new()
var _proxy := MeshInstance3D.new()
var _casters: Array[GeometryInstance3D] = []
var _slim := false
var _hand := MeshInstance3D.new()
var _load := MeshInstance3D.new()
var _look := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_t := 0.0
var _near := 75.0
var _body0 := 0.0
var _rs := 1
# Eigenart je Person
var _kid := false
var _old := false
var _sway := 0.02
var _swing := 1.0
var _pace := 1.0
var _lean := 0.0
var _gait := &"geh_a"                         ## Gangart aus Aufnahmen
var _kind := 0
var _rs0 := 0
# Gelenke
var _body: Node3D
var _head: Node3D
var _skirt: Node3D
var _hem := Vector2(0.66, 0.2)                ## Rock: Länge und halbe Tiefe am Saum
var _arm: Array[Node3D] = []
var _fore: Array[Node3D] = []
var _palm: Array[Node3D] = []
var _leg: Array[Node3D] = []
var _shin: Array[Node3D] = []
var _foot: Array[Node3D] = []
var _hipx := PackedFloat32Array([-0.078, 0.078])
var _sh: Array[Vector3] = []
var _lag := Vector4.ZERO
var _busy := false
var _free := true
var _tw := 0.0
var _fy := PackedFloat32Array([0, 0])         ## Drehung der Füße gegen den Körper, solange sie am Boden stehen
var _fs := PackedFloat32Array([-1, -1])       ## Umsetzen beim Drehen, 0 bis 1; unter 0 steht der Fuß
var _ff := PackedFloat32Array([0, 0])
var _fv := PackedFloat32Array([0, 0])         ## gezeigte Drehung der Füße
var _arm0: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]      ## Oberarme vor dem Wechsel
var _lead := 0                                ## dieser Fuß setzt beim Wechsel der Haltung zuerst um
var _air := 0.0                               ## gezeigte Sprunghöhe, folgt jump ohne Ruck
var _was_at := Vector3.INF
var _down := PackedByteArray([0, 0])          ## Fuß trägt gerade (beim Gehen)
var _pin: Array[Vector3] = [Vector3.INF, Vector3.INF]     ## dort steht er in der Welt
var _miss: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## Abstand dahin von der gerechneten Stelle
var _slant := 0.0                             ## Winkel zwischen Blick und Laufrichtung
var _gz := Vector3.ZERO
# Rumpf der gerade gerechneten Haltung, für Hände am Werkzeug
var _b := Basis.IDENTITY
var _hip := Vector3.ZERO
var _ax := DOWN                               ## Stiel: von der Hand zur Spitze
var _ax2 := DOWN
var _slip := 0.0                              ## Nullpunkt des Stiels, von der Hand aus
var _prop := ""                               ## gezeigter Gegenstand
var _one := false                             ## Gegenstand nur in der rechten Hand
# Gesicht
var _gaze: Node3D
var _gaze0 := Vector3.ZERO
var _lids: Node3D
var _brows: Node3D
var _brows0 := Vector3.ZERO
var _mouth: Node3D
var _open: Node3D
var _blink := 1.0
var _shut := 0.0
var _dart := Vector2.ZERO
var _dart_t := 0.0
var _mood := Vector2.ZERO
var _mood_to := Vector2.ZERO
var _say := 0
var _odd := false


func setup(sd: int, role := "") -> void:
	sp = Folk.spec(sd, role)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_p.resize(COUNT)
	_back.resize(COUNT)
	_off.resize(COUNT)
	_t = fposmod(sd * 0.7310, 50.0)
	for p: Dictionary in sp.parts:
		var m := MeshInstance3D.new()
		m.name = p.n
		m.mesh = p.mesh
		m.position = p.at
		(self if p.p == "" else part[p.p] as Node3D).add_child(m)
		part[p.n] = m
		m.visibility_range_end = FACE if p.get("face", false) else _near
		m.visible = not p.get("hidden", false)
		if p.get("face", false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_casters.append(m)
	_body = part.Body
	_head = part.Head
	_skirt = part.get("Skirt")
	if _skirt != null:
		var bb := (_skirt as MeshInstance3D).mesh.get_aabb()
		_hem = Vector2(-bb.position.y, bb.end.z)
	for i in 2:
		_arm.append(part["Arm%d" % i])
		_fore.append(part["Fore%d" % i])
		_leg.append(part["Leg%d" % i])
		_shin.append(part["Shin%d" % i])
		if part.has("Hand%d" % i):
			_palm.append(part["Hand%d" % i])
		if part.has("Foot%d" % i):
			_foot.append(part["Foot%d" % i])
		_arm[i].rotation_order = EULER_ORDER_XZY      # Drehung um den Oberarm zuerst
		_sh.append(_arm[i].position)
		_hipx[i] = _leg[i].position.x
	_gaze = part.get("Gaze")
	_lids = part.get("Lids")
	_brows = part.get("Brows")
	_mouth = part.get("Mouth")
	_open = part.get("MouthOpen")
	if _gaze != null:
		_gaze0 = _gaze.position
	if _brows != null:
		_brows0 = _brows.position
	_head.scale = Vector3.ONE * float(sp.head)
	_far.mesh = sp.far
	_far.visibility_range_begin = _near
	_far.visibility_range_end = 380.0
	add_child(_far)
	_proxy.mesh = sp.far
	_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_proxy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_proxy.visible = false
	add_child(_proxy)
	_proxy.visibility_range_end = _near
	_body0 = _body.position.y
	add_child(_hand)
	_head.add_child(_load)
	_load.position = Vector3(0, 0.275, 0)
	_load.visibility_range_end = _near
	_hand.visibility_range_end = _near
	if sp.role in ["engineer", "builder"]:
		_hat = MeshInstance3D.new()
		_hat.mesh = Folk.prop("hardhat")
		_hat.visibility_range_end = 180.0
		_head.add_child(_hat)
	scale = Vector3.ONE * float(sp.scale)
	# Eigenart: jeder geht und steht ein wenig anders
	_rs = absi(hash([sd, role, "gang"])) % 2147483646 + 1
	_kid = sp.kid
	_old = sp.old
	_kind = _rs % 3
	_rs0 = _rs
	_sway = _rand(0.024, 0.036) if sp.role in ["woman", "girl"] else _rand(0.012, 0.022)
	_swing = _rand(0.8, 1.25)
	_pace = _rand(0.93, 1.07)
	_lean = _rand(-0.03, 0.04) + (0.16 if _old else 0.0)
	_step = _rand(0.0, TAU)
	if _old:
		_gait = &"geh_alt"
	elif _kid:
		_gait = &"geh_jung"
	elif sp.role == "woman":
		_gait = &"geh_a" if _kind == 0 else &"geh_frau"
	elif sp.role == "man" and _kind == 0:
		_gait = &"geh_jung"
	_wait = _rand(1.0, 6.0)
	_blink = _rand(0.2, 4.0)


func hold(in_hand := "", head := "") -> void:
	if in_hand != hand:
		hand = in_hand
	if head != on_head:
		on_head = head
		_load.mesh = Folk.prop(head) if head != "" else null


## Sitzt, kniet oder richtet sich gerade auf
func low() -> bool:
	return detail and _p[DROP] > 0.16


## Weiter weg wirft ein einziges einfaches Modell den Schatten statt vieler Einzelteile
func _slim_shadow(on: bool) -> void:
	if on == _slim:
		return
	_slim = on
	_proxy.visible = on
	for m: GeometryInstance3D in _casters:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Eigener Zufall, damit der des Spiels unberührt bleibt
func _rand(a: float, b: float) -> float:
	_rs = _rs * 48271 % 2147483647
	return a + (b - a) * (_rs / 2147483647.0)


## v = Tempo in m/s, focus = wohin die Person schaut
func tick(dt: float, v: float, focus := Vector3.INF) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	var gp := global_position
	var away := cam.global_position.distance_to(gp) if cam != null else 0.0
	detail = away < _near + 5.0
	if not detail:
		_fresh = true
		return
	# Wer sitzt oder liegt, behält seinen eigenen Schatten
	_slim_shadow(away > (SLIM - 3.0 if _slim else SLIM) and _body.position.y > _body0 * 0.85)
	var size := scale.y
	v /= size
	_since += dt
	var moving := v > (0.08 if _moving else 0.14)
	_air = move_toward(_air, jump, dt * 3.8)
	_heading(gp, dt, moving)
	if not moving:
		_choose(dt)
	var fresh := act != _act or moving != _moving or _gest != _was or hand != _had or on_head != _top
	if fresh:
		_change(moving)
	var q := _back
	_back = _p
	_p = q
	q.fill(0.0)
	_ax2 = DOWN
	if moving:
		_walk(q, v, dt)
		if v * size > 4.1:
			# So schnell rennt nur, wer ausweicht
			_mood_to = Vector2(0.008, 0.0)
			_say = 4
		elif _say == 4 and act == "idle":
			_say = 0
			_mood_to = Vector2.ZERO
	else:
		_fn.call(q)
	# Beim Wechsel klingt der Unterschied zur alten Haltung weich ab, danach gilt die neue ohne Verzug
	if _fresh:
		_fresh = false
		_k = 1.0
		_ax = _ax2
	elif fresh:
		_k = 0.0
		for i in COUNT:
			_off[i] = _back[i] - q[i]
		# Arme überblendet _apply als Drehung, einzelne Winkel würden Umwege machen
		for i in [AL, ALZ, S0, AR, ARZ, S1]:
			_off[i] = 0.0
		for i in 2:
			_arm0[i] = _arm[i].quaternion
			_fy[i] = 0.0                          # steckt schon im Abstand der Füße
			_miss[i] = Vector3.ZERO
			_pin[i] = Vector3.INF
			_fs[i] = -1.0
		if moving:
			# Der schwingende Fuß hebt sofort ab, statt am Boden mitzuschleifen
			_off[Y0] = maxf(_off[Y0], 0.0)
			_off[Y1] = maxf(_off[Y1], 0.0)
		_lead = 0 if absf(_off[Z0]) + absf(_off[X0]) + _off[Y0] * 4.0 > absf(_off[Z1]) + absf(_off[X1]) + _off[Y1] * 4.0 else 1
		if _dur > 0.2:
			_dur = clampf(_dur + absf(_off[DROP]) * 0.7, 0.2, 1.1)
	if _k < 1.0:
		_k = minf(_k + dt / _dur, 1.0)
		var w := 1.0 - _k * _k * (3.0 - 2.0 * _k)
		for i in COUNT:
			if i < Z0 or i > X1 or moving:
				q[i] += _off[i] * w
		if not moving:
			# Ein Fuß nach dem anderen umsetzen statt schleifen
			for i in 2:
				var o := i * 4
				var e := clampf(_k * 1.9 - (0.0 if i == _lead else 0.9), 0.0, 1.0)
				var far := absf(_off[Z0 + o]) + absf(_off[X0 + o])
				# Der Fuß ist schon oben, bevor er sich bewegt
				var g := 1.0 - smoothstep(0.12, 0.88, e)
				for c in 4:
					q[Z0 + o + c] += _off[Z0 + o + c] * g
				q[Y0 + o] += minf(far * 0.45, 0.10) * sin(minf(e * 1.15, 1.0) * PI) if far > 0.015 else 0.0
		_ax = _ax.lerp(_ax2, minf(dt * 9.0, 1.0)).normalized()
	else:
		_ax = _ax2
	_gaze_at(dt, moving, size, gp, focus)
	if away < FINE:
		_turning(dt, q, moving)
	# Keine Sohle unter den Boden
	for i in 2:
		var o := i * 4
		var n := sin(q[F0 + o])
		q[Y0 + o] = maxf(q[Y0 + o], ANKLE * cos(q[F0 + o]) - ANKLE + maxf(n * 0.044, -n * 0.108))
	_apply(q, dt, away < FINE)
	if _prop != "":
		_grip()
	# Fürs Gesicht genügt jedes zweite Bild
	_odd = not _odd
	if _odd and away < FACE and _gaze != null:
		_face(dt * 2.0)


## Neue Tätigkeit: Ablauf und Mimik einmal festlegen
func _change(moving: bool) -> void:
	_dur = 0.42
	if act != _act:
		var n := "_act_" + act
		_fn = Callable(self, n) if has_method(n) else _act_idle
		_since = 0.0
		if act == "kick":
			_dur = 0.16
		elif act == "skip" or act == "cheer":
			_dur = 0.28
	elif _gest != _was:
		_dur = 0.65
	if moving and not _moving:
		# Ein Bein trägt, das andere schwingt gerade durch: so passt der erste Schritt zum Stehen
		_step = TAU * (0.30 if _rs % 2 == 0 else 0.80)
		_dur = 0.3
	_busy = act not in FREE
	_free = moving or not _busy
	_act = act
	_moving = moving
	_was = _gest
	_had = hand
	_top = on_head
	_one = act in ["wave", "talk", "point"] or moving and act == "wave"
	var shown := hand
	if hand == "" and act == "drum" and not moving:
		shown = "drum"
	elif hand == "" and act == "hitch" and not moving:
		shown = "thumb"
	if shown != _prop:
		_prop = shown
		_hand.mesh = null if shown == "" else Folk.thumb(sp.skin) if shown == "thumb" else Folk.prop(shown)
		if _palm.size() == 2:
			_palm[1].visible = shown != "thumb"      # dafür die Faust
		_ax = _ax2
	_slip = SHAFT[shown][0] if SHAFT.has(shown) else 0.0
	var m: Array = MOOD.get(act, [0.0, 0.0, 0])
	_mood_to = Vector2(m[0], m[1])
	_say = m[2]
	if act == "talk" and _gest == 20:
		_say = 1
	elif moving and act == "idle":
		_say = 0
	if sp.role == "poacher" and act != "surrender" and act != "kneel_up":
		_mood_to = Vector2(-0.007, 0.0)


## Gesten im Stehen und wer in der Runde gerade redet
func _choose(dt: float) -> void:
	if act == "idle":
		_wait -= dt
		if _wait > 0.0:
			return
		if _gest != 0 or hand != "" or on_head != "":
			_gest = 0
			_wait = _rand(3.0, 11.0)
		else:
			_gest = 1 + int(_rand(0.0, 6.99))
			if _kid and _gest in [1, 7]:
				_gest = 8
			elif _old and _gest in [1, 6]:
				_gest = 7
			_wait = _rand(1.6, 2.6) if _gest in [4, 5, 6] else _rand(6.0, 13.0)
	elif act == "talk":
		# Nachbarn im Baum stehen meist in derselben Runde: einer nach dem anderen
		var turn := int(Time.get_ticks_msec() / 3700.0)
		var me := (turn * 7 / 5 + get_index()) % 3
		_gest = 20 if me == 0 else (1 if me == 1 and hand == "" and not _kid else 0)
	else:
		_gest = 0


## Kopf und Augen: der Blick springt, der Kopf folgt
func _gaze_at(dt: float, moving: bool, size: float, gp: Vector3, focus: Vector3) -> void:
	var want := Vector2.ZERO
	if focus != Vector3.INF:
		var l := (focus - gp) * global_basis / size
		want = Vector2(clampf(atan2(-l.x, -l.z), -1.25, 1.25), clampf(atan2(l.y - 1.6 * size, sqrt(l.x * l.x + l.z * l.z)), -0.6, 0.5))
	elif _free:
		_glance_t -= dt
		if _glance_t <= 0.0:
			_glance_t = _rand(1.2, 5.0)
			_glance = Vector2.ZERO
			if _rand(0.0, 1.0) < 0.62:
				_glance = Vector2(_rand(-0.75, 0.75), _rand(-0.22, 0.12)) * (0.45 if moving else 1.0)
		want = _glance
	_dart = want - _look
	_look += _dart * minf(dt * 5.0, 1.0)
	_tw += ((0.0 if _busy else _look.x * 0.18) - _tw) * minf(dt * 6.0, 1.0)


## Tatsächliche Laufrichtung gegen den Blick: wer ausweicht oder eine Kurve läuft, setzt die Füße schräg
func _heading(gp: Vector3, dt: float, moving: bool) -> void:
	var d := (gp - _was_at) * global_basis if _was_at != Vector3.INF else Vector3.ZERO
	_was_at = gp
	var want := 0.0
	var l := Vector2(d.x, d.z).length()
	if moving and l > 0.15 * dt and l < 9.0 * dt:
		want = atan2(-d.x, -d.z)
	_slant = rotate_toward(_slant, want, dt * 12.0) if moving else 0.0


## Beim Gehen: der tragende Fuß bleibt genau dort, wo er aufgesetzt hat, auch in Kurven, beim Anlaufen und Bremsen
func _track(dt: float, q: PackedFloat32Array, r: float) -> void:
	var gt := global_transform
	var inv := gt.basis.inverse()
	for i in 2:
		var o := i * 4
		var f := q[F0 + o]
		# Mitte der flachen Sohle; der Knöchel wandert beim Abrollen, sie nicht
		var z := q[Z0 + o] - (0.044 if f > 0.0 else -0.100) * (1.0 - cos(f)) - ANKLE * sin(f)
		var at := gt * Vector3(q[X0 + o], 0, z)
		_fy[i] = 0.0
		_fs[i] = -1.0
		if _down[i] == 1 and absf(r) < 0.6:
			if _pin[i] == Vector3.INF:
				_pin[i] = at + _miss[i]
			var m := _pin[i] - at
			m.y = 0.0
			_miss[i] = m.limit_length(0.45)
			_fv[i] = clampf(_fv[i] - r, -1.1, 1.1)
		else:
			_pin[i] = Vector3.INF
			_miss[i] *= maxf(1.0 - dt * 11.0, 0.0)
			_fv[i] = move_toward(_fv[i], 0.0, dt * 8.0)
		var l := inv * _miss[i]
		# Beim Abrollen dreht sich der Knöchel um den Ballen, in Richtung des Fußes
		var roll := q[Z0 + o] - z
		q[X0 + o] += l.x + sin(_fv[i]) * roll
		q[Z0 + o] += l.z + (cos(_fv[i]) - 1.0) * roll


## Wer sich auf der Stelle dreht: der Fuß bleibt am Boden stehen, bis er umgesetzt wird
func _turning(dt: float, q: PackedFloat32Array, moving: bool) -> void:
	var z := global_basis.z.normalized()
	var r := asin(clampf(_gz.z * z.x - _gz.x * z.z, -1.0, 1.0)) if _gz != Vector3.ZERO else 0.0
	_gz = z
	if moving:
		_track(dt, q, r)
		return
	if q[DROP] > 0.3 or absf(r) > 0.6 or _air > 0.02 or act == "kick":
		for i in 2:
			_fs[i] = -1.0
			_fy[i] = move_toward(_fy[i], 0.0, dt * 9.0)
	else:
		var rate := r / maxf(dt, 0.001)
		for i in 2:
			_fy[i] = clampf(_fy[i] - r, -1.3, 1.3)
		if _fs[0] < 0.0 and _fs[1] < 0.0:
			var i := 0 if absf(_fy[0]) > absf(_fy[1]) else 1
			if absf(_fy[i]) > (0.22 if absf(rate) > 0.2 else 0.04):
				_fs[i] = 0.0
				_ff[i] = _fy[i]
		for i in 2:
			if _fs[i] < 0.0:
				continue
			_fs[i] += dt * (4.5 + absf(rate) * 1.2)
			# Gleich ein Stück weiter setzen, dahin, wo der Körper hin will
			_ff[i] -= r
			_fy[i] = lerpf(_ff[i], clampf(rate * 0.10, -0.45, 0.45), smoothstep(0.12, 0.88, _fs[i]))
			q[Y0 + i * 4] += sin(minf(_fs[i], 1.0) * PI) * 0.06
			if _fs[i] >= 1.0:
				_fs[i] = -1.0
	for i in 2:
		_fv[i] = move_toward(_fv[i], _fy[i], dt * 8.0)
		if _fy[i] != 0.0:
			var o := i * 4
			var c := cos(_fy[i])
			var n := sin(_fy[i])
			var x := q[X0 + o]
			q[X0 + o] = x * c + q[Z0 + o] * n
			q[Z0 + o] = q[Z0 + o] * c - x * n


## Haltung auf die Gelenke übertragen
func _apply(q: PackedFloat32Array, dt: float, fine: bool) -> void:
	var lean := q[LEAN]
	var roll := q[ROLL]
	var tw := q[TWIST] + _tw
	var b := Basis.from_euler(Vector3(-lean, tw, roll))
	var hip := Vector3(q[SX], Folk.HIP - q[DROP] + _air, q[SZ])
	_body.transform = Transform3D(b, hip)
	_head.rotation = Vector3(q[HX] + lean * 0.55 + _look.y, q[HY] + _look.x * 0.75, q[HZ] - roll * 0.7)
	_arm[0].rotation = Vector3(q[AL], -q[S0], -q[ALZ])
	_arm[1].rotation = Vector3(q[AR], q[S1], q[ARZ])
	if _k < 1.0:
		var w := _k * _k * (3.0 - 2.0 * _k)
		for i in 2:
			_arm[i].quaternion = _swing_arm(_arm0[i], _arm[i].quaternion, w, 1.0 if i == 1 else -1.0)
	_fore[0].rotation = Vector3(q[EL], 0, 0)
	_fore[1].rotation = Vector3(q[ER], 0, 0)
	hip.y -= ANKLE + _air
	for i in 2:
		# Knie aus Hüfte und Knöchel
		var o := i * 4
		var d := (Vector3(q[X0 + o], q[Y0 + o], q[Z0 + o]) - hip) * b
		d.x -= _hipx[i]
		var c := clampf((d.length_squared() - LEGQ) / LEG2, -0.95, 0.9998)
		var py := Folk.THIGH + Folk.SHIN * c
		var side := asin(clampf(d.x / py, -0.9, 0.9))
		var a := atan2(-d.z, -d.y) + atan2(Folk.SHIN * sqrt(1.0 - c * c), py * cos(side))
		var k := acos(c)
		q[LL + i * 2] = a
		q[KL + i * 2] = k
		_leg[i].rotation = Vector3(a, 0, side)
		_shin[i].rotation = Vector3(-k, 0, 0)
		if _foot.size() == 2:
			# Sohle bleibt eben, auch wenn sich Knie und Rumpf bewegen
			if _fv[i] == 0.0:
				_foot[i].rotation = Vector3(q[F0 + o] + lean - a + k, -tw * 0.8, -side - roll)
			else:
				_foot[i].basis = (b * _leg[i].basis * _shin[i].basis).inverse() * Basis.from_euler(Vector3(q[F0 + o], _fv[i] + tw * 0.2, 0))
	if fine and _palm.size() == 2 and dt > 0.0:
		# Handgelenke hängen der Bewegung nach
		var w := minf(dt * 13.0, 1.0)
		var g := -0.045 / dt if _k >= 1.0 else 0.0
		_lag += (Vector4((q[AL] + q[EL] - _back[AL] - _back[EL]) * g, (q[AR] + q[ER] - _back[AR] - _back[ER]) * g, (q[ALZ] - _back[ALZ]) * -g, (q[ARZ] - _back[ARZ]) * g).clampf(-0.7, 0.7) - _lag) * w
		_palm[0].rotation = Vector3(q[W0] + _lag.x, q[P0], q[V0] + _lag.z)
		_palm[1].rotation = Vector3(q[W1] + _lag.y, q[P1], q[V1] + _lag.w)
	if _skirt != null:
		var sit := q[DROP] > 0.34
		if _skirt.visible == sit:
			_skirt.visible = not sit
		if not sit:
			# Der Stoff legt sich vorn über das Knie und hinten über die Wade
			var fore := 0.0
			var aft := 0.0
			var fy := 1.0
			var ay := 1.0
			for i in 2:
				var l := q[LL + i * 2] - lean
				var k := q[KL + i * 2]
				var y := Folk.THIGH * cos(l) + 0.06
				var z := Folk.THIGH * sin(l)
				var n := minf(_hem.x / maxf(y, 0.05), 1.0)
				var a := atan2(z * n + 0.062, y * n)
				if a > fore:
					fore = a
					fy = y * n
				var c := maxf(cos(l - k), 0.2)
				var e := clampf((_hem.x - y) / c, 0.0, 0.34)
				a = atan2(0.058 - z * n - e * sin(l - k), y * n + e * c)
				if a > aft:
					aft = a
					ay = y * n + e * c
			var tip := (fore - aft) * 0.5
			var half := (fore + aft) * 0.5
			# Tiefe der beiden Punkte im geneigten Rock
			fy = minf(fy / cos(fore) * cos(half), _hem.x)
			ay = minf(ay / cos(aft) * cos(half), _hem.x)
			half = tan(half)
			var wf := half * fy / lerpf(0.116, _hem.y, pow(fy / _hem.x, 0.8))
			var wa := half * ay / lerpf(0.116, _hem.y, pow(ay / _hem.x, 0.8))
			# Zu weit sähe es nach Reifrock aus; dann dahin neigen, wo der Stoff fehlt, vorn geht vor
			tip += clampf(wf - 1.65, 0.0, 0.8) * 0.22 - clampf(wa - 1.65, 0.0, 0.5) * 0.15 * (1.0 - smoothstep(1.1, 1.4, wf))
			_skirt.rotation = Vector3(tip + lean, (sin(q[LL] - lean) - sin(q[LR] - lean)) * 0.12 - q[TWIST], -roll * 0.6 - q[SX] * 0.9)
			_skirt.scale = Vector3(1.0 + q[DROP] * 0.9, 1.0, clampf(maxf(wf, wa), 1.0, 1.65))


## Oberarm im Übergang: Richtung und Drehung um die eigene Achse getrennt. Der kürzeste Drehweg im Ganzen
## führte durch Stellungen, die keine Schulter kann, und der Ellbogen knickte kurz falsch herum.
static func _swing_arm(from: Quaternion, to: Quaternion, w: float, side: float) -> Quaternion:
	var u0 := from * DOWN
	var u1 := to * DOWN
	var t0 := _twist(from, u0)
	var t1 := _twist(to, u1)
	var wide := u0.angle_to(u1)
	var u := u0
	if wide > 0.001:
		# Weite Wege gehen vorn außen herum, nicht durch den Körper
		var m := (u0 + u1 + Vector3(0.7 * side, 0, -0.9) * smoothstep(1.2, 2.4, wide) * 1.4).normalized()
		u = u0.slerp(m, w).slerp(m.slerp(u1, w), w).normalized()
	return Quaternion(u, lerpf(t0, t1, w)) * _lifted(u)


## Arm auf kürzestem Weg aus dem Hängen in Richtung u gehoben
static func _lifted(u: Vector3) -> Quaternion:
	return Quaternion(DOWN, u) if u.y < 0.9995 else Quaternion(Vector3.RIGHT, PI)


static func _twist(q: Quaternion, u: Vector3) -> float:
	var r := _lifted(u).inverse() * q
	return wrapf(2.0 * atan2(-r.y, r.w), -PI, PI)


## Gegenstand in die Hand legen; Stiele zeigen entlang _ax
func _grip() -> void:
	var b := _body.transform
	var r := b * (_arm[1].transform * (_fore[1].transform * PALM))
	if SHAFT.has(_prop) or _prop == "ladle" or _prop == "hammer":
		var y := -_ax
		var z := Vector3.RIGHT.cross(y).normalized()
		_hand.transform = Transform3D(Basis(y.cross(z), y, z), r + _ax * _slip)
		return
	match _prop:
		"drum":
			_hand.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.75), Vector3(0, 0, -0.40))
		"can":
			_hand.transform = Transform3D(Basis.from_euler(Vector3(_lag.y * 0.5, 0, 0)), r + Vector3(0, -0.36, 0))
		"thumb":
			var f := b * (_arm[1].transform * _fore[1].transform)
			var x := (f.basis * DOWN).normalized()
			var z := x.cross(Vector3.UP).normalized()
			_hand.transform = Transform3D(Basis(x, z.cross(x), z), f * Vector3(0, -Folk.FORE, 0))
		"case":
			_hand.transform = Transform3D(Basis.from_euler(Vector3(_lag.y * 0.5, 0, 0)), r)
		"weave":
			# Der Korb liegt im linken Arm, die rechte Hand flicht
			_hand.transform = Transform3D(Basis.from_euler(Vector3(0.25, 0, 0)), b * (_arm[0].transform * (_fore[0].transform * PALM)) + Vector3(0.15, -0.05, 0.02))
		_:
			var at := r
			if not _one:
				at = (r + b * (_arm[0].transform * (_fore[0].transform * PALM))) * 0.5
			_hand.transform = Transform3D(Basis.from_euler(Vector3(_p[HX] + _look.y, _look.x * 0.93, 0)), at)


## Blinzeln, Augen, Brauen, Mund
func _face(dt: float) -> void:
	_blink -= dt
	if _shut > 0.0:
		_shut -= dt
		if _shut <= 0.0:
			_lids.visible = false
			_gaze.visible = true
	elif _blink <= 0.0:
		_lids.visible = true
		_gaze.visible = false
		var tired := act == "sit" or act == "clap" or act == "captive"
		_shut = _rand(0.18, 0.42) if tired else 0.12
		_blink = 0.28 if _rand(0.0, 1.0) < 0.17 else _rand(2.0, 6.0)
	_dart_t -= dt
	if _dart_t <= 0.0:
		_dart_t = _rand(0.35, 2.2)
		_gz.y = _rand(-0.16, 0.16)
	_gaze.position = _gaze0 + Vector3(clampf((_dart.x + _gz.y) * -0.015, -0.006, 0.006), clampf(_dart.y * 0.015 + _gz.y * 0.01, -0.004, 0.005), 0)
	if not _mood.is_equal_approx(_mood_to):
		_mood = _mood.lerp(_mood_to, minf(dt * 7.0, 1.0))
		_brows.position.y = _brows0.y + _mood.x
		_brows.rotation.z = _mood.y
	var o := 0.0
	match _say:
		1:
			# Silben, dazwischen Pausen
			if sin(_t * 1.9 + sin(_t * 0.8) * 2.0) > -0.55:
				o = 0.5 + 0.5 * sin(_t * 15.0 + sin(_t * 4.1) * 2.6)
		2:
			o = 0.72 + 0.28 * sin(_t * 14.0) if sin(_t * 1.3 + _kind) > -0.35 else 0.0
		3:
			o = 0.55 + 0.35 * sin(_t * 5.5) if sin(_t * 0.7 + _kind * 2.0) > -0.2 else 0.0
		4:
			o = 0.42 + 0.06 * sin(_t * 9.0)
	var open := o > 0.22
	if _open.visible != open:
		_open.visible = open
		_mouth.visible = not open
	if open:
		_open.scale.y = clampf(o, 0.3, 1.0)


# --- Hilfen für die Haltungen ----------------------------------------------------------

## Rumpf aus q festhalten; danach _reach. Vorher LEAN, TWIST, ROLL, SX und DROP setzen.
func _trunk(q: PackedFloat32Array) -> void:
	_b = Basis.from_euler(Vector3(-q[LEAN], q[TWIST], q[ROLL]))
	_hip = Vector3(q[SX], Folk.HIP - q[DROP], q[SZ])


## Handteller i an einen Punkt über dem Boden bringen; out dreht den Ellbogen nach außen
func _reach(q: PackedFloat32Array, i: int, at: Vector3, out := 0.3) -> void:
	_touch(q, i, (at - _hip) * _b, out)


## Dasselbe für einen Punkt am Rumpf (Hüftmitte = 0)
func _touch(q: PackedFloat32Array, i: int, at: Vector3, out := 0.3) -> void:
	var d := at - _sh[i]
	var c := clampf((d.length_squared() - Folk.UPPER * Folk.UPPER - ARM * ARM) / (2.0 * Folk.UPPER * ARM), -0.93, 1.0)
	var fz := -ARM * sqrt(1.0 - c * c)
	var px := fz * sin(out) * (1.0 if i == 1 else -1.0)
	var pz := fz * cos(out)
	var py := -(Folk.UPPER + ARM * c)
	var r := sqrt(px * px + py * py)
	var x := clampf(d.x, -r, r)
	var side := -acos(x / r) - atan2(py, px)
	var a := atan2(-d.z, -d.y) - atan2(-pz, sqrt(r * r - x * x))
	if a < -1.5:
		a += TAU
	var o := i * 3
	q[AL + o] = a
	q[ALZ + o] = side if i == 1 else -side
	q[EL + o] = acos(c)
	q[S0 + i] = out


## Fuß i auf den Boden: z der flachen Sohle, tip > 0 auf der Ferse, < 0 auf dem Ballen
func _sole(q: PackedFloat32Array, i: int, z: float, tip: float, lift := 0.0) -> void:
	var o := i * 4
	var s := sin(tip)
	var c := cos(tip)
	var pz := 0.044 if tip > 0.0 else -0.100
	q[Z0 + o] = z + pz * (1.0 - c) + ANKLE * s
	q[Y0 + o] = pz * s - ANKLE * (1.0 - c) + lift
	q[F0 + o] = tip


## Beine bequem unter dem Körper, z versetzt den linken Fuß nach vorn
func _stance(q: PackedFloat32Array, wide := 0.095, z := 0.0) -> void:
	q[X0] = -wide
	q[X1] = wide
	q[Z0] = -z
	q[Z1] = z


## Arme locker
func _loose(q: PackedFloat32Array) -> void:
	q[ALZ] = 0.09
	q[ARZ] = 0.09
	q[EL] = 0.20
	q[ER] = 0.20
	q[S0] = 0.35
	q[S1] = 0.35


## Stehen: Gewicht mal auf dem einen, mal auf dem anderen Bein, Atmen
func _stand(q: PackedFloat32Array) -> void:
	_loose(q)
	_stance(q, 0.088, 0.012 * (_kind - 1))
	var t := _t
	var w := clampf(sin(t * 0.43 * _pace + _kind) * 2.6, -1.0, 1.0)
	w *= 1.5 - 0.5 * w * w
	var br := sin(t * (1.75 if not _kid else 2.3))
	q[SX] = -w * 0.036
	q[ROLL] = -w * 0.030
	q[TWIST] = w * 0.05
	q[DROP] = 0.006 - br * 0.0025
	q[LEAN] = _lean + br * 0.010
	q[HX] = br * -0.012
	var i := 1 if w > 0.0 else 0
	_sole(q, i, lerpf(q[Z0 + i * 4], 0.02 if w > 0.0 else -0.02, w * w), -0.34 * w * w)
	q[ALZ] += br * 0.014 + maxf(-w, 0.0) * 0.05
	q[ARZ] += br * 0.014 + maxf(w, 0.0) * 0.05
	q[AL] = sin(t * 0.9) * 0.025 - 0.02
	q[AR] = sin(t * 0.8 + 1.0) * 0.025 - 0.02


## Beide Knie beugen
func _bend(q: PackedFloat32Array, drop: float, wide := 0.12, z := 0.0) -> void:
	q[DROP] = drop
	_stance(q, wide, z)


## Stiel im Stehen auf den Boden stellen, wie er gerade gehalten wird
func _rest_tool(q: PackedFloat32Array) -> void:
	if SHAFT.has(hand):
		var s: Array = SHAFT[hand]
		_trunk(q)
		var tip := Vector3(0.30, 0.0, -0.24)
		var d := (Vector3(0.23, 1.0, -0.20) - tip).normalized()
		_reach(q, 1, tip + d * (float(s[0]) + float(s[1])), 0.2)
		_ax2 = -d
	elif hand in TWO:
		_trunk(q)
		_hug(q)
	elif hand != "":
		q[ER] = 0.45
		_ax2 = Vector3(0, -0.94, -0.34)


## Kamera, Fernglas oder Heu mit beiden Händen vor dem Bauch
func _hug(q: PackedFloat32Array) -> void:
	var x := 0.16 if hand == "hay" or hand == "medbox" else 0.05
	_touch(q, 0, Vector3(-x, 0.20, -0.24), 0.45)
	_touch(q, 1, Vector3(x, 0.20, -0.24), 0.45)


## Eine Hand hält die Last auf dem Kopf, der Oberkörper bleibt ruhig
func _balance(q: PackedFloat32Array) -> void:
	q[LEAN] = 0.0
	q[HX] = 0.0
	q[ROLL] = 0.0
	q[TWIST] = 0.0
	_touch(q, 1, Vector3(0.165, 0.915, -0.04), -0.2)


## Hände auf dem Rücken, Kopf gesenkt
func _behind(q: PackedFloat32Array) -> void:
	_touch(q, 0, Vector3(-0.035, 0.03, 0.17), 0.2)
	_touch(q, 1, Vector3(0.035, 0.02, 0.18), 0.2)


func _sit(q: PackedFloat32Array) -> void:
	_loose(q)
	q[DROP] = 0.79
	q[LEAN] = _lean * 0.5 + sin(_t * 1.6) * 0.012
	q[ROLL] = sin(_t * 0.33 + _kind) * 0.02
	q[X0] = -0.12
	q[X1] = 0.12
	_sole(q, 0, -0.70, 0.45)
	_sole(q, 1, -0.60 if _kind != 0 else -0.72, 0.30)


# --- Stehen, Reden, Grüßen -------------------------------------------------------------

## Zum Ansehen ganzer Aufnahmen, siehe tests/test_bewegung.gd
func _act_take(q: PackedFloat32Array) -> void:
	(rig.moves as Moves).pose(q, rig.clip, rig.t)


## Aufgenommene Bewegung in die Haltung schreiben. Der Kopf folgt ihr nur halb, den Rest macht der Blick.
func _move(q: PackedFloat32Array, clip: StringName, speed := 1.0, flip := false) -> void:
	MOVES.pose(q, clip, _t * speed, (_rs0 % 2 == 0) != flip)
	q[HY] *= 0.5
	q[HZ] *= 0.4
	# Atmen: davon ist in den Aufnahmen kaum etwas zu sehen
	var br := sin(_t * (1.75 if not _kid else 2.3))
	q[LEAN] += _lean + br * 0.010
	q[HX] -= br * 0.012
	q[ALZ] += br * 0.014
	q[ARZ] += br * 0.014


## Lebendig stehen, während die Hände etwas anderes tun: Körper und Füße aus Aufnahmen, Arme locker
func _live(q: PackedFloat32Array) -> void:
	_move(q, STAND[_kind], _pace)
	_loose(q)
	for c: int in [W0, W1, P0, P1, V0, V1]:
		q[c] = 0.0
	q[HX] *= 0.4
	q[HY] *= 0.4


## Stehen mit freien Händen; Last und Werkzeug brauchen einen ruhigen Stand
func _ease(q: PackedFloat32Array) -> bool:
	if hand != "" or on_head != "":
		_stand(q)
		if on_head != "":
			_balance(q)
		else:
			_rest_tool(q)
		return false
	_move(q, STAND[_kind], _pace)
	return true


func _act_idle(q: PackedFloat32Array) -> void:
	if not _ease(q):
		return
	if GEST.has(_gest):
		_move(q, GEST[_gest], _pace)
	elif _gest != 0:
		_gesture(q)


func _gesture(q: PackedFloat32Array) -> void:
	q.fill(0.0)
	_stand(q)
	var t := _t
	match _gest:
		4:
			# Am Kopf kratzen
			_hold(q, 1, Vector3(0.115 + sin(t * 17.0) * 0.012, 0.77, 0.03 + cos(t * 17.0) * 0.012), Vector3(1.0, -0.4, -0.5))
			q[HY] = -0.12
			q[HX] = -0.12
		5:
			# Hand über die Augen, in die Ferne schauen
			_hold(q, 1, Vector3(0.085, 0.80, -0.145), Vector3(1.0, -0.4, -0.2))
			q[HY] = sin(t * 0.9) * 0.35
			q[HX] = 0.05
		6:
			# Strecken
			_aim(q, 0, Vector3(0.42, 0.90, -0.12), Vector3(-0.12, 1.0, 0.02))
			_aim(q, 1, Vector3(0.48, 0.86, -0.12), Vector3(-0.20, 1.0, 0.02))
			q[LEAN] = _lean - 0.13
			q[HX] = 0.22
		8:
			# Kinder wippen
			var s := 0.5 + 0.5 * sin(t * 6.5)
			q[DROP] = 0.03 - s * 0.045
			_sole(q, 0, 0.0, -0.42 * s)
			_sole(q, 1, 0.0, -0.42 * s)
			q[TWIST] = sin(t * 3.25) * 0.22
			q[SX] = 0.0
			q[ROLL] = 0.0
			q[ALZ] = 0.28
			q[ARZ] = 0.28


func _act_talk(q: PackedFloat32Array) -> void:
	var t := _t
	if hand == "" and on_head == "":
		if _gest == 20:
			_move(q, TALK[_kind], _pace)
		else:
			# Zuhören: die Hand am Kinn, verschränkte Arme oder locker, dazu ab und zu nicken
			_move(q, &"arme" if _gest == 1 else &"hoer" if _kind == 1 and not _kid else STAND[_kind], _pace)
			var nod := maxf(sin(t * 0.95 + _kind * 2.0) - 0.45, 0.0)
			q[HX] += sin(t * 7.5) * nod * 0.26
		return
	_ease(q)
	if _gest != 20:
		var nod := maxf(sin(t * 0.95 + _kind * 2.0) - 0.45, 0.0)
		q[HX] += sin(t * 7.5) * nod * 0.26 - 0.03
		q[ROLL] += 0.02
		return
	# Reden mit Last oder Stock: nur die linke Hand betont, der Kopf geht mit
	var b := maxf(-sin(t * 0.95 + 0.5), 0.0)
	var beat := sin(t * 4.6 + sin(t * 1.3) * 1.2)
	q[HX] += beat * 0.055 + sin(t * 1.7) * 0.05
	q[HY] = sin(t * 1.1) * 0.12
	if hand in TWO:
		return
	q[AL] = 0.45 * b + beat * 0.10 * b
	q[EL] = 0.2 + 1.20 * b - beat * 0.22 * b
	q[S0] = 0.35 - 0.6 * b
	q[W0] = -0.35 * b


func _act_wave(q: PackedFloat32Array) -> void:
	_stand(q)
	_wave(q, 0 if hand != "" or on_head != "" else 1)
	if on_head != "":
		_balance(q)
	elif hand != "":
		_rest_wave(q)
	elif _kid:
		# Kinder winken mit beiden Armen und wippen
		var s := absf(sin(_t * 5.0))
		if _kind != 0:
			_wave(q, 0)
		q[DROP] = 0.035 - s * 0.05
		_sole(q, 0, 0.0, -0.45 * s)
		_sole(q, 1, 0.0, -0.45 * s)


## Anhalter: rechter Arm zur Piste, Daumen hoch, der Unterarm wippt
func _act_hitch(q: PackedFloat32Array) -> void:
	_stand(q)
	var s := sin(_t * 2.6)
	q[AR] = 0.30
	q[ARZ] = 1.38 + s * 0.05
	q[ER] = 0.35 + maxf(s, 0.0) * 0.16
	q[S1] = 0.0
	q[ROLL] -= 0.03
	q[HX] += 0.03


## Mit links winken, während rechts das Werkzeug steht
func _rest_wave(q: PackedFloat32Array) -> void:
	var a := q[AL]
	var z := q[ALZ]
	var e := q[EL]
	var s := q[S0]
	_rest_tool(q)
	q[AL] = a
	q[ALZ] = z
	q[EL] = e
	q[S0] = s


## Winken: Der Ellbogen hängt locker schräg vor der Schulter, der Unterarm steht aufrecht und pendelt
## seitlich, Handfläche zum Gegenüber. Das Pendeln kommt aus der Schulter, der Ellbogen allein würde
## die Hand zum Gesicht ziehen.
func _wave(q: PackedFloat32Array, i: int) -> void:
	var t := _t * (9.0 if not _old else 7.0) + i * 1.3
	var s := sin(t)
	_aim(q, i, Vector3(0.72, -0.56, -0.42), Vector3(0.10 + s * (0.34 if not _old else 0.24), 1.0, -0.16))
	q[V0 + i] = sin(t - 0.9) * (0.22 if i == 1 else -0.22)
	q[W0 + i] = 0.0
	q[HX] = 0.06
	q[ROLL] += s * 0.012 + (0.03 if i == 1 else -0.03)


## Arm so stellen, dass der Oberarm entlang u und der Unterarm entlang f zeigt.
## Gerechnet für den rechten Arm, der linke ist sein Spiegelbild. u nicht waagerecht zur Seite: dort springen die Winkel.
func _aim(q: PackedFloat32Array, i: int, u: Vector3, f: Vector3) -> void:
	var y := -u.normalized()
	f = f.normalized()
	var z := -(f - y * f.dot(y)).normalized()
	var e := Basis(y.cross(z), y, z).get_euler(EULER_ORDER_XZY)      # wie die Schulter in setup
	q[AL + i * 3] = e.x
	q[S0 + i] = e.y
	q[ALZ + i * 3] = e.z
	q[EL + i * 3] = acos(clampf(-y.dot(f), -1.0, 1.0))


## Handteller i an einen Punkt am Rumpf bringen, der Ellbogen zeigt Richtung pole (rechter Arm, links gespiegelt).
## Für gehobene Arme: _touch dreht den Ellbogen nur für hängende Arme glaubhaft.
func _hold(q: PackedFloat32Array, i: int, at: Vector3, pole: Vector3) -> void:
	var d := at - _sh[i]
	if i == 0:
		d.x = -d.x
	var l := clampf(d.length(), 0.12, (Folk.UPPER + ARM) * 0.995)
	var n := d.normalized()
	var c := (Folk.UPPER * Folk.UPPER + l * l - ARM * ARM) / (2.0 * Folk.UPPER * l)
	var u := n * c + (pole - n * pole.dot(n)).normalized() * sqrt(maxf(1.0 - c * c, 0.0))
	_aim(q, i, u, n * l - u * Folk.UPPER)


## Von der jetzigen Armhaltung zu einem Griff am Rumpfpunkt at, w = 0 bis 1. Hand und Ellbogen wandern
## im Raum hinüber; würden nur die Winkel gemischt, schlüge der Arm unterwegs um.
func _grasp(q: PackedFloat32Array, i: int, at: Vector3, w: float) -> void:
	var o := i * 3
	var b := Basis.from_euler(Vector3(q[AL + o], q[S0 + i], q[ALZ + o]), EULER_ORDER_XZY)
	var u := -b.y
	var f := u * cos(q[EL + o]) - b.z * sin(q[EL + o])
	var h := u * Folk.UPPER + f * ARM                  # Hand ab Schulter, rechter Arm
	if i == 0:
		h.x = -h.x
	var n := h.normalized()
	var e := Vector3(-u.x if i == 0 else u.x, u.y, u.z)
	var pole := (e - n * n.dot(e)).normalized()
	pole.x *= -1.0 if i == 0 else 1.0
	_hold(q, i, (_sh[i] + h).lerp(at, w), pole.lerp(Vector3(0.6, -0.7, 0.35), w))


func _act_laugh(q: PackedFloat32Array) -> void:
	if hand == "" and on_head == "":
		_move(q, LAUGH[_kind])
		q[HX] += absf(sin(_t * 7.0)) * 0.05
		return
	_ease(q)
	var h := absf(sin(_t * 7.0))
	if on_head == "":
		q[LEAN] += 0.05 + h * 0.04
	q[HX] += 0.06 + h * 0.05


## Jubeln auf der Stelle, ohne Sprünge (die macht cheer)
func _act_jubel(q: PackedFloat32Array) -> void:
	if hand == "" and on_head == "":
		_move(q, &"jubel_a" if _kind != 1 else &"jubel_b")
	else:
		_act_wave(q)


func _act_surrender(q: PackedFloat32Array) -> void:
	_live(q)
	q[DROP] += 0.03
	var z := sin(_t * 23.0) * 0.012              # zittert
	# Hände hoch: Ellbogen seitlich auf Schulterhöhe, Unterarme aufrecht
	_aim(q, 0, Vector3(0.80, 0.30 + z, -0.22), Vector3(0.16, 1.0, -0.08 + z))
	_aim(q, 1, Vector3(0.80, 0.30 - z, -0.22), Vector3(0.16, 1.0, -0.08 - z))
	q[W0] = -0.1
	q[W1] = -0.1
	q[LEAN] += -0.04 + sin(_t * 3.1) * 0.008
	q[HY] += sin(_t * 1.4) * 0.10


func _act_kneel_up(q: PackedFloat32Array) -> void:
	# Auf den Knien, Hände hinter dem Kopf
	_loose(q)
	_kneel(q, 0)
	_kneel(q, 1)
	q[DROP] = 0.425
	q[LEAN] = 0.03 + sin(_t * 2.2) * 0.012
	q[ROLL] = sin(_t * 0.6) * 0.015
	_hold(q, 0, Vector3(-0.085, 0.69, 0.100), Vector3(1.0, 0.0, -0.9))
	_hold(q, 1, Vector3(0.085, 0.70, 0.100), Vector3(1.0, 0.0, -0.9))
	q[HX] = -0.12


## Auf den Knien, Hände auf dem Rücken: so werden die Handschellen angelegt
func _act_kneel_down(q: PackedFloat32Array) -> void:
	_act_kneel_up(q)
	_behind(q)
	q[LEAN] += 0.10
	q[HX] = -0.24


func _kneel(q: PackedFloat32Array, i: int) -> void:
	var o := i * 4
	q[X0 + o] = -0.10 if i == 0 else 0.10
	q[Z0 + o] = 0.43
	q[Y0 + o] = 0.035
	q[F0 + o] = -2.45


func _act_cuffed(q: PackedFloat32Array) -> void:
	_stand(q)
	q[LEAN] = 0.10 + _lean * 0.5
	_behind(q)
	q[HX] = -0.26


func _act_captive(q: PackedFloat32Array) -> void:
	_sit(q)
	_sole(q, 0, -0.72, 0.4)
	_sole(q, 1, -0.68, 0.4)
	q[LEAN] = 0.10
	_behind(q)
	q[HX] = -0.24


func _act_cuff(q: PackedFloat32Array) -> void:
	# Handschellen anlegen: zupacken, dann einrasten
	_cuffing(q, 0.93, 0.11, 0.38)


## Dasselbe tief gebeugt, bei jemandem auf den Knien
func _act_cuff_low(q: PackedFloat32Array) -> void:
	_cuffing(q, 0.56, 0.27, 0.66)


func _cuffing(q: PackedFloat32Array, y: float, drop: float, lean: float) -> void:
	_loose(q)
	_bend(q, drop, 0.13, 0.12)
	var c := fposmod(_since / 0.85, 1.0)
	var snap := smoothstep(0.55, 0.68, c) * (1.0 - smoothstep(0.78, 1.0, c))
	var side := 1.0 if int(_since / 0.85) % 2 == 0 else -1.0
	q[LEAN] = lean + snap * 0.05
	q[TWIST] = side * 0.10 * snap
	q[HX] = -0.20
	_trunk(q)
	var w := sin(_t * 8.0) * 0.018
	_reach(q, 0, Vector3(-0.075 + snap * 0.045, y + w, -0.47 - (snap * 0.04 if side < 0.0 else 0.0)), 0.5)
	_reach(q, 1, Vector3(0.075 - snap * 0.045, y - w, -0.47 - (snap * 0.04 if side > 0.0 else 0.0)), 0.5)
	q[W0] = 0.3 - snap * 0.6
	q[W1] = 0.3 - snap * 0.6


func _act_lead(q: PackedFloat32Array) -> void:
	_stand(q)
	_led(q)


func _led(q: PackedFloat32Array) -> void:
	# Eine Hand am Arm des Festgenommenen
	_touch(q, 1, Vector3(0.10, 0.24, -0.42), 0.4)


# --- Arbeit ----------------------------------------------------------------------------

func _act_carry(q: PackedFloat32Array) -> void:
	_stand(q)
	_balance(q)


func _act_draw(q: PackedFloat32Array) -> void:
	# Eimer am Seil hochziehen, Hand über Hand
	_loose(q)
	_bend(q, 0.07, 0.10, 0.10)
	var s := sin(_t * 3.4)
	q[LEAN] = 0.26 - absf(s) * 0.07
	q[TWIST] = s * 0.16
	q[SX] = s * 0.015
	q[HX] = -0.30
	_trunk(q)
	for i in 2:
		# Unten am Körper loslassen, oben neu greifen
		var h := s if i == 0 else -s
		var free := maxf(cos(_t * 3.4) * (1.0 if i == 0 else -1.0), 0.0)
		_reach(q, i, Vector3((i * 2 - 1) * (0.03 + free * 0.05), 1.06 + h * 0.22, -0.46 + free * 0.07), 0.55)


func _act_pound(q: PackedFloat32Array) -> void:
	# sin(phase) = -1: Stößel unten. Hart unten, weich oben.
	_loose(q)
	var x := sin(phase) * 0.5 + 0.5
	var a := lerpf(x, sqrt(x), 0.55)
	var tip := -0.38 * a * a
	_bend(q, 0.085 - a * 0.10, 0.13, 0.05)
	_sole(q, 0, -0.05, tip)
	_sole(q, 1, 0.05, tip)
	q[LEAN] = 0.44 - a * 0.36
	q[HX] = -0.22 + a * 0.12
	_trunk(q)
	var foot := Vector3(0, 0.32 + a * 0.42, -0.78 + a * 0.03)
	var d := Vector3(0, 1.0, lerpf(0.32, 0.40, a)).normalized()
	_reach(q, 1, foot + d * 1.00 + Vector3(0.02, 0, 0), 0.5)
	_reach(q, 0, foot + d * 0.78 - Vector3(0.02, 0, 0), 0.5)
	_ax2 = -d


func _act_hoe(q: PackedFloat32Array) -> void:
	_loose(q)
	var a := fposmod(_t * 0.62, 1.0)
	var up := smoothstep(0.08, 0.55, a) * (1.0 - smoothstep(0.58, 0.79, a))
	# Nach dem Schlag die Erde zu sich ziehen
	var pull := smoothstep(0.80, 1.0, a) * (1.0 - smoothstep(0.0, 0.10, a)) + (1.0 - smoothstep(0.0, 0.14, a)) * float(a < 0.14)
	pull = minf(pull, 1.0)
	_bend(q, 0.115 - up * 0.085, 0.13, 0.16)
	_sole(q, 1, 0.16, -0.35 * (1.0 - up))
	q[LEAN] = 0.66 - up * 0.62
	q[TWIST] = up * -0.18
	q[HX] = -0.20 + up * 0.10
	_trunk(q)
	var th := lerpf(0.60, 2.05, up * up)
	var d := Vector3(0, cos(th), sin(th))
	var low := Vector3(0, 0.02, -1.12 + pull * 0.16) + d * 0.95
	var r := low.lerp(Vector3(0.03, 1.50, -0.40), sqrt(up))
	# Das Stielende bleibt vor Brust und Hals
	r.z -= maxf(((r + d * 0.36 - _hip) * _b).z + 0.21, 0.0)
	_reach(q, 1, r, 0.4)
	_reach(q, 0, r + d * (0.30 - up * 0.10) - Vector3(0.03, 0, 0), 0.5)
	_slip = 0.20
	_ax2 = -d


func _act_sweep(q: PackedFloat32Array) -> void:
	_loose(q)
	var s := sin(_t * 2.6)
	var back := maxf(-cos(_t * 2.6), 0.0)        # Rückweg über dem Boden
	_bend(q, 0.085, 0.13, 0.08)
	q[LEAN] = 0.50
	q[TWIST] = s * -0.26
	q[SX] = s * 0.035
	q[HX] = -0.16
	q[HY] = s * -0.12
	_trunk(q)
	var tip := Vector3(s * 0.34, 0.015 + back * 0.09, -0.74 + absf(s) * 0.08)
	var d := (Vector3(-0.05, 1.04, -0.30) - tip).normalized()
	_reach(q, 1, tip + d * 0.80, 0.4)
	_reach(q, 0, tip + d * 1.08, 0.7)
	_slip = 0.0
	_ax2 = -d


func _act_stir(q: PackedFloat32Array) -> void:
	_loose(q)
	var w := _t * 2.6
	_bend(q, 0.07, 0.13, 0.06)
	q[LEAN] = 0.44 + sin(w) * 0.04
	q[ROLL] = cos(w) * -0.03
	q[SX] = cos(w) * 0.02
	q[TWIST] = cos(w) * 0.08
	q[HX] = -0.18
	_trunk(q)
	var tip := Vector3(cos(w) * 0.12, 0.44, -0.79 - sin(w) * 0.09)
	var d := (Vector3(0.10 + cos(w) * 0.05, 1.10, -0.50) - tip).normalized()
	_reach(q, 1, tip + d * 0.64, 0.45)
	# Links auf den Oberschenkel gestützt
	_reach(q, 0, Vector3(-0.13, 0.70, -0.17), 0.8)
	_slip = 0.12
	_ax2 = -d


func _act_hammer(q: PackedFloat32Array) -> void:
	_loose(q)
	var a := fposmod(_t * 1.5, 1.0)
	var up := smoothstep(0.05, 0.6, a) * (1.0 - smoothstep(0.65, 0.8, a))
	_bend(q, 0.075 - up * 0.03, 0.14, 0.09)
	q[LEAN] = 0.40 - up * 0.16
	q[TWIST] = 0.10 - up * 0.26
	q[HX] = -0.24
	_trunk(q)
	_reach(q, 1, Vector3(0.13, 1.02, -0.36).lerp(Vector3(0.22, 1.42, -0.26), up), 0.25)
	_reach(q, 0, Vector3(-0.12, 1.00, -0.46), 0.6)
	var th := lerpf(1.38, 2.75, up)
	_ax2 = Vector3(-0.12, -cos(th), -sin(th)).normalized()


func _act_hang(q: PackedFloat32Array) -> void:
	# Wäsche glattziehen, auf den Zehen
	_loose(q)
	var s := sin(_t * 1.1)
	var toe := 0.5 + 0.5 * sin(_t * 0.55)
	_stance(q)
	q[DROP] = 0.01 - toe * 0.03
	_sole(q, 0, 0.0, -0.36 * toe)
	_sole(q, 1, 0.0, -0.36 * toe)
	q[SX] = s * 0.03
	q[ROLL] = s * -0.03
	q[HX] = 0.24
	_trunk(q)
	var n := sin(_t * 6.0) * 0.012
	_reach(q, 0, Vector3(-0.17 + s * 0.10, 1.74 + toe * 0.05 + n, -0.31), 0.2)
	_reach(q, 1, Vector3(0.17 + s * 0.10, 1.74 + toe * 0.05 - n, -0.31), 0.2)


func _act_feed(q: PackedFloat32Array) -> void:
	# Heu aufschwingen und über den Zaun werfen
	_loose(q)
	var c := sin(_t * 1.5)
	var a := maxf(c, 0.0)
	var low := maxf(-c, 0.0)
	_bend(q, 0.02 + low * 0.08, 0.12, 0.10)
	_sole(q, 1, 0.10, -0.45 * a)
	q[LEAN] = 0.12 + low * 0.22 + a * 0.10
	q[HX] = -0.08
	_trunk(q)
	var at := Vector3(0, 1.0 - low * 0.22 + a * 0.24, -0.33 - a * 0.13)
	_reach(q, 0, at + Vector3(-0.17, 0, 0), 0.3)
	_reach(q, 1, at + Vector3(0.17, 0, 0), 0.3)


func _act_stoop(q: PackedFloat32Array) -> void:
	# Gebückt am Boden hantieren
	_loose(q)
	var s := sin(_t * 2.3)
	_bend(q, 0.27, 0.10, 0.10)
	_sole(q, 1, 0.10, -0.42)
	q[LEAN] = 0.92 + s * 0.03
	q[TWIST] = s * 0.07
	q[HX] = -0.25
	_trunk(q)
	_reach(q, 0, Vector3(-0.13 + maxf(s, 0.0) * 0.06, 0.17 + maxf(s, 0.0) * 0.10, -0.52), 0.35)
	_reach(q, 1, Vector3(0.13 - maxf(-s, 0.0) * 0.06, 0.17 + maxf(-s, 0.0) * 0.10, -0.52), 0.35)


func _act_weave(q: PackedFloat32Array) -> void:
	_sit(q)
	q[LEAN] = 0.14 + sin(_t * 1.25) * 0.02
	q[HX] = -0.36
	q[HY] = sin(_t * 0.6) * 0.06
	_trunk(q)
	_reach(q, 0, Vector3(-0.15, 0.40, -0.27), 0.5)
	# Durchziehen: ein langer Zug nach außen, dann neu ansetzen
	var w := _t * 5.0
	var far := maxf(sin(w * 0.5), 0.0)
	_reach(q, 1, Vector3(0.13 + far * far * 0.12, 0.47 + sin(w) * 0.03 + far * 0.06, -0.33 + cos(w) * 0.03), 0.6)
	q[W1] = cos(w) * 0.3


func _act_read(q: PackedFloat32Array) -> void:
	_sit(q)
	_trunk(q)
	_reach(q, 0, Vector3(-0.09, 0.44, -0.30), 0.4)
	_reach(q, 1, Vector3(0.09, 0.44, -0.30), 0.4)
	q[HX] = -0.32


## Im Stehen auf den Bauplan sehen
func _act_plan(q: PackedFloat32Array) -> void:
	_stand(q)
	_reach(q, 0, Vector3(-0.17, 0.26, -0.30), 0.4)
	_reach(q, 1, Vector3(0.17, 0.26, -0.30), 0.4)
	q[HX] = -0.34


## Durch das Vermessungsgerät sehen: Auge am Okular, eine Hand am Gerät, die andere dreht am Feintrieb.
## rig.eye = Okular über dem Boden, von den Füßen aus (Boden = 0, -Z vorn), in Metern der Welt
func _act_survey(q: PackedFloat32Array) -> void:
	_live(q)
	var s := scale.y
	var eye: Vector3 = (rig.get("eye", Vector3(0, 1.41, -0.34)) as Vector3) / s
	var b := (1.0 - smoothstep(0.90, 0.97, sin(_t * 0.23)))       # ab und zu aufsehen
	q[LEAN] = lerpf(0.04, 0.32, b)
	q[TWIST] = 0.0
	q[ROLL] = 0.0
	q[SX] = 0.0
	q[HX] = lerpf(0.05, 0.27, b)
	q[HY] = 0.0
	# Auge ab Hüfte; der Rest kommt aus den Knien
	var e := Basis(Vector3.RIGHT, -q[LEAN]) * (Vector3(0, 0.57, 0) + Basis(Vector3.RIGHT, q[HX]) * Vector3(0, 0.155, -0.125))
	q[DROP] = clampf(Folk.HIP + e.y - eye.y, 0.0, 0.25) * b
	q[SZ] = (eye.z - e.z + 0.03) * b
	_trunk(q)
	var turn := sin(_t * 1.9) * 0.012 * smoothstep(-0.2, 0.3, sin(_t * 0.31))
	_reach(q, 1, eye + Vector3(0.10, -0.05 + turn, -0.10), 0.5)
	_reach(q, 0, eye + Vector3(-0.10, -0.10, -0.12), 0.5)


# --- Am Feuer --------------------------------------------------------------------------

func _act_sit(q: PackedFloat32Array) -> void:
	_sit(q)
	match _kind:
		0:
			# Zurückgelehnt, Hände hinter sich
			q[LEAN] = -0.30 + sin(_t * 1.6) * 0.01
			q[HX] = 0.02
			_trunk(q)
			_reach(q, 0, Vector3(-0.23, 0.03, 0.24), -0.3)
			_reach(q, 1, Vector3(0.23, 0.03, 0.24), -0.3)
		1:
			# Knie angezogen, Arme darum
			_sole(q, 0, -0.44, 0.0)
			_sole(q, 1, -0.46, 0.0)
			q[X0] = -0.08
			q[X1] = 0.08
			q[LEAN] = 0.14 + sin(_t * 1.6) * 0.012
			_trunk(q)
			_reach(q, 0, Vector3(-0.03, 0.29, -0.43), 0.3)
			_reach(q, 1, Vector3(0.04, 0.32, -0.44), 0.3)
		2:
			# Ein Knie hoch, der Arm darauf
			_sole(q, 1, -0.42, 0.0)
			q[LEAN] = 0.05 + sin(_t * 1.6) * 0.012
			_trunk(q)
			_reach(q, 0, Vector3(-0.24, 0.05, 0.08), 0.0)
			_reach(q, 1, Vector3(0.10, 0.47, -0.36), 0.4)
			q[W1] = 0.5


func _act_drum(q: PackedFloat32Array) -> void:
	# Schlag links, wenn sin(t*11) unter null fällt, rechts eine halbe Runde später
	_sit(q)
	var a := sin(_t * 11.0)
	q[X0] = -0.29
	q[X1] = 0.29
	_sole(q, 0, -0.56, 0.12 + maxf(-a, 0.0) * 0.1)
	_sole(q, 1, -0.56, 0.12)
	q[LEAN] = 0.12 + sin(_t * 5.5) * 0.03
	q[ROLL] = sin(_t * 2.75) * 0.07
	q[TWIST] = a * 0.05
	q[HX] = sin(_t * 5.5) * 0.12
	q[HY] = sin(_t * 1.4) * 0.2
	_trunk(q)
	var l := sqrt(maxf(a, 0.0))
	var r := sqrt(maxf(-a, 0.0))
	_reach(q, 0, Vector3(-0.09, 0.435 + l * 0.15, -0.36), 0.7)
	_reach(q, 1, Vector3(0.09, 0.435 + r * 0.15, -0.36), 0.7)
	q[W0] = -l * 0.45
	q[W1] = -r * 0.45


func _act_clap(q: PackedFloat32Array) -> void:
	# Hände treffen sich bei sin(t*5,5) = 0
	_sit(q)
	var a := absf(sin(_t * 5.5))
	q[ROLL] = sin(_t * 2.75) * 0.09
	q[TWIST] = sin(_t * 2.75) * 0.08
	q[LEAN] = 0.05 + a * 0.02
	q[HX] = 0.05 - a * 0.05
	for i in 2:
		_touch(q, i, Vector3((i * 2 - 1) * (0.022 + a * 0.13), 0.40 + a * 0.02 + i * 0.012, -0.30), 0.55)
		q[W0 + i] = -0.25


func _act_tell(q: PackedFloat32Array) -> void:
	# Geschichte erzählen: große Bögen, mal leise vorgebeugt, mal weit zurück
	_sit(q)
	var t := _t
	var big := 0.5 + 0.5 * sin(t * 0.7)
	q[LEAN] = 0.20 - big * 0.26
	q[TWIST] = sin(t * 0.8) * 0.22
	q[AR] = 0.85 + sin(t * 1.7) * 0.40 + big * 0.35
	q[ER] = 0.85 + sin(t * 2.9) * 0.40
	q[ARZ] = 0.30 + sin(t * 1.1) * 0.25 + big * 0.35
	q[W1] = sin(t * 2.9 - 0.8) * 0.4
	q[AL] = 0.60 + maxf(sin(t * 1.3), 0.0) * 0.6
	q[ALZ] = 0.15 + big * 0.45
	q[EL] = 0.95 + sin(t * 2.3) * 0.2
	q[W0] = sin(t * 2.3 - 0.8) * 0.4
	q[HX] = big * 0.10 + sin(t * 4.6) * 0.04
	q[HY] = sin(t * 0.8 + 0.4) * 0.40


func _act_dance(q: PackedFloat32Array) -> void:
	_move(q, DANCE[_rs0 / 2 % 4])
	# Dazu im Takt der Trommel in die Knie wippen
	var b := cos(_t * 5.5)
	q[DROP] += 0.03 * b * b
	q[HX] += 0.05 * b * b


# --- Kinder ----------------------------------------------------------------------------

func _act_cheer(q: PackedFloat32Array) -> void:
	_loose(q)
	var s := sin(_t * 12.0)
	_aim(q, 0, Vector3(0.62, 0.72, -0.20), Vector3(0.12 + s * 0.22, 1.0, -0.06))
	_aim(q, 1, Vector3(0.62, 0.72, -0.20), Vector3(0.12 - s * 0.22, 1.0, -0.06))
	q[HX] = 0.18
	_leap(q, 0.05, 0.30)


## Sprung: am Boden federn, in der Luft Zehen strecken und Beine anziehen
func _leap(q: PackedFloat32Array, dip: float, tuck: float) -> void:
	var a := clampf(_air * 6.0, 0.0, 1.0)
	_stance(q, 0.10)
	q[DROP] = dip * (1.0 - a) + 0.005
	q[LEAN] = _lean + 0.06 * (1.0 - a)
	_sole(q, 0, 0.0, -0.75 * a, _air * tuck)
	_sole(q, 1, 0.03 * a, -0.75 * a, _air * tuck * 0.7)


func _act_skip(q: PackedFloat32Array) -> void:
	_loose(q)
	_leap(q, 0.035, 0.55)
	q[AL] = 0.15 + jump * 0.6
	q[AR] = 0.15 + jump * 0.6
	q[ALZ] = 0.40 + jump * 0.7
	q[ARZ] = 0.40 + jump * 0.7
	q[EL] = 0.75
	q[ER] = 0.75
	q[HX] = 0.04 - jump * 0.3


func _act_turn_rope(q: PackedFloat32Array) -> void:
	_loose(q)
	_stance(q, 0.12, 0.05)
	var s := sin(phase)
	var c := cos(phase)
	q[DROP] = 0.03 - s * 0.014
	q[TWIST] = c * 0.04
	q[LEAN] = 0.04
	q[AR] = 0.95 + s * 0.42
	q[ARZ] = 0.10 + c * 0.35
	q[ER] = 0.25
	q[W1] = cos(phase + 0.6) * 0.3
	_touch(q, 0, Vector3(-0.150, 0.085, 0.01), 1.35)
	if rig.has("rope"):
		# Die Hand führt das Seilende
		_trunk(q)
		_reach(q, 1, global_transform.affine_inverse() * (rig.rope as Vector3), 0.35)
		q[W1] = 0.0


func _act_kick(q: PackedFloat32Array) -> void:
	# Der Ball ist schon weg: Durchschwung, dann wieder abstellen
	_loose(q)
	_stance(q, 0.09)
	var a := _since
	var hit := smoothstep(0.0, 0.13, a)
	var down := smoothstep(0.32, 0.62, a)
	var on := hit * (1.0 - down)
	q[DROP] = 0.03 - on * 0.012
	q[LEAN] = -0.16 * on
	q[TWIST] = 0.24 * on
	q[SX] = -0.045 * (1.0 - down)
	_sole(q, 1, lerpf(lerpf(0.22, -0.56, hit), 0.0, down), lerpf(lerpf(-0.8, 0.15, hit), 0.0, down), lerpf(lerpf(0.10, 0.34, hit), 0.0, down))
	_sole(q, 0, 0.0, -0.28 * on)
	q[AL] = 0.75 * on
	q[AR] = -0.65 * on
	q[ALZ] = 0.09 + 0.45 * on
	q[ARZ] = 0.09 + 0.45 * on
	q[EL] = 0.45
	q[ER] = 0.35


# --- Reisende --------------------------------------------------------------------------

## Beide Hände halten etwas vors Auge
func _at_eye(q: PackedFloat32Array, x: float) -> void:
	_touch(q, 0, Vector3(-x, 0.712, -0.195), 0.55)
	_touch(q, 1, Vector3(x, 0.712, -0.195), 0.55)


func _act_photo(q: PackedFloat32Array) -> void:
	_live(q)
	# Ausschnitt suchen, dann stillhalten
	var s := sin(_t * 0.8)
	var hunt := maxf(sin(_t * 0.37 + _kind), 0.0)
	q[DROP] += hunt * 0.03
	q[LEAN] += 0.05 + hunt * 0.05
	q[TWIST] += s * 0.10 * hunt
	q[SX] += s * 0.01
	_at_eye(q, 0.062)


func _act_kneel_photo(q: PackedFloat32Array) -> void:
	_loose(q)
	q[DROP] = 0.42
	q[X0] = -0.10
	_sole(q, 0, -0.40, 0.0)
	_kneel(q, 1)
	q[LEAN] = 0.05 + sin(_t * 0.7) * 0.02
	q[TWIST] = sin(_t * 0.5) * 0.06
	_at_eye(q, 0.062)


func _act_selfie(q: PackedFloat32Array) -> void:
	_live(q)
	var s := sin(_t * 0.9)
	q[LEAN] -= 0.05
	q[ROLL] += 0.05 + s * 0.02
	q[HX] = 0.10
	q[HY] = -0.12
	_one = true
	_touch(q, 1, Vector3(0.20, 0.80 + s * 0.02, -0.42), 0.0)
	# Links: Siegeszeichen neben dem Gesicht
	_touch(q, 0, Vector3(-0.23, 0.60 + sin(_t * 3.0) * 0.012, -0.14), -0.2)
	q[V0] = sin(_t * 3.0) * 0.2


func _act_point(q: PackedFloat32Array) -> void:
	_live(q)
	var s := sin(_t * 1.1)
	# Der Arm stößt nach, wie beim Erklären
	var jab := maxf(sin(_t * 2.2) - 0.6, 0.0)
	q[TWIST] += 0.16
	q[LEAN] += 0.03 + jab * 0.05
	q[AR] = 1.46 + s * 0.05 + jab * 0.12
	q[ARZ] = 0.14
	q[ER] = 0.16 - jab * 0.3
	q[HX] = 0.04
	if hand == "":
		_touch(q, 0, Vector3(-0.150, 0.085, 0.01), 1.35)


## Hand über den Augen, Blick in die Ferne
func _act_look_out(q: PackedFloat32Array) -> void:
	_move(q, &"spaeh")


## Aufs Handy schauen und wischen; das Handy liegt immer rechts
func _act_scroll(q: PackedFloat32Array) -> void:
	_one = true
	MOVES.pose(q, &"handy", _t * _pace, true)
	q[LEAN] += _lean


func _act_spy(q: PackedFloat32Array) -> void:
	_live(q)
	q[TWIST] += sin(_t * 0.35) * 0.30
	q[HY] = sin(_t * 0.35 + 0.2) * 0.15
	_at_eye(q, 0.05)


# --- Ein- und Aussteigen ---------------------------------------------------------------

var _hold_w: Array[float] = [0.0, 0.0]      ## wie fest die Hand am Griff ist
var _hold_t := -1.0


## Hüfte, Füße und Griffe gibt Boarding vor; hier werden daraus Gelenke
func _act_climb(q: PackedFloat32Array) -> void:
	_loose(q)
	q[DROP] = rig.drop
	q[LEAN] = float(rig.lean) + sin(_t * 1.6) * 0.008
	q[HX] = float(rig.lean) * 0.25
	var sit: float = rig.sit
	# Im Sitzen liegen die Hände wie bei den Mitfahrern im Auto
	q[AL] = lerpf(0.10, 0.65, sit)
	q[AR] = q[AL]
	q[EL] = lerpf(0.35, 0.95, sit)
	q[ER] = q[EL]
	for i in 2:
		var o := i * 4
		var f: Vector3 = rig.feet[i]
		q[X0 + o] = f.x
		q[Y0 + o] = f.y
		q[Z0 + o] = f.z
		q[F0 + o] = float(rig.tip[i])
	_trunk(q)
	if rig.get("cuffed", false):
		_behind(q)
		q[HX] = -0.24
		return
	for i in 2:
		var at := ((rig.hands[i] as Vector3) - _hip) * _b
		# Loslassen, sobald der Griff neben oder hinter der Schulter liegt oder zu weit weg ist
		var d := at - _sh[i]
		var w: float = rig.grip[i] * smoothstep(0.10, -0.12, d.z) * smoothstep(0.12, 0.26, d.length()) * smoothstep(1.0, 0.7, d.length())
		_hold_w[i] = move_toward(_hold_w[i], w, absf(_t - _hold_t) * 3.5) if _t - _hold_t < 0.2 else w
		w = smoothstep(0.0, 1.0, _hold_w[i])
		if w > 0.0:
			# Bis die Hand los ist, bleibt sie vor der Schulter
			at.z = minf(at.z, _sh[i].z - 0.14)
			_grasp(q, i, at, w)
	_hold_t = _t


## Helm mit beiden Händen auf- oder absetzen: rig.k = 0 vor der Brust, 1 sitzt
func _act_helmet(q: PackedFloat32Array) -> void:
	_stand(q)
	var k: float = rig.get("k", 0.0)
	q[HX] = -0.22 * (1.0 - k)
	var c := _helmet_at(k) + Vector3(0, 0.75, -0.02)
	for i in 2:
		_hold(q, i, c + Vector3(0.175 if i == 1 else -0.175, 0, 0), Vector3(1.0, -0.7, -0.2))


## Weg des Helms am Kopf: von der Brust im Bogen über die Stirn
static func _helmet_at(k: float) -> Vector3:
	return Vector3(0, -0.30, -0.33).lerp(Vector3(0, 0.30, -0.22), smoothstep(0.0, 0.6, k)).lerp(Vector3.ZERO, smoothstep(0.45, 1.0, k))


var _helmet: MeshInstance3D
var _hat: MeshInstance3D       ## Bauhelm, gehört fest zur Rolle


## k < 0: kein Helm, sonst Stelle auf dem Weg wie in _helmet_at
func helmet(k: float) -> void:
	if k >= 0.0 and _helmet == null:
		_helmet = MeshInstance3D.new()
		_helmet.mesh = Folk.prop("helmet")
		_head.add_child(_helmet)
	if _helmet != null:
		_helmet.visible = k >= 0.0
		_helmet.position = _helmet_at(k)


# --- Gehen und Rennen ------------------------------------------------------------------

func _walk(q: PackedFloat32Array, v: float, dt: float) -> void:
	var run := smoothstep(2.1, 3.5, v)
	var calm := on_head != ""
	# Länge eines Doppelschritts; der Fuß bleibt genau so lange stehen, wie der Körper darüber hinweggeht
	var l := sqrt(v) * 1.17 * _pace
	if _old:
		l *= 0.72
	elif calm:
		l *= 0.88
	var duty := minf(lerpf(0.61, 0.33, run), 0.80 / l)
	var st := l * duty
	_step = fposmod(_step + v * dt / l * TAU, TAU)
	var ph := _step / TAU
	var mid := cos((ph - duty * 0.5) * TAU * 2.0)     # 1: ein Bein steht senkrecht
	var side := cos((ph - duty * 0.5) * TAU)          # 1: links trägt, -1: rechts
	var hop := 1.5 if _kid else 1.0
	# Körper: beim Gehen am höchsten über dem Standbein, beim Rennen am tiefsten
	var reach := Folk.THIGH + Folk.SHIN - sqrt(0.7396 - st * st * 0.2304)
	q[DROP] = lerpf(0.014 + reach * (0.12 + (1.0 - mid) * 0.40), 0.085 + 0.05 * hop * mid * run, run)
	q[SX] = -side * _sway * (1.0 - run * 0.4) * (1.5 if calm else 1.0)
	q[ROLL] = side * (0.022 + run * 0.02)
	q[LEAN] = 0.03 + _lean + run * 0.20
	var heel := lerpf(0.30 if not _old else 0.12, -0.04, run)
	var toe := lerpf(0.60 if not _old else 0.34, 0.85, run)
	var high := lerpf(0.02 if _old else (0.09 if _kid else 0.035), 0.24 if _kid else 0.20, run)
	var z0 := -st * lerpf(0.47, 0.40, run)
	for i in 2:
		var p := ph + i * 0.5
		if p >= 1.0:
			p -= 1.0
		_down[i] = 1 if p < duty else 0
		if p < duty:
			# Ferse, ganze Sohle, Ballen
			var s := p / duty
			var e := maxf(s - 0.52, 0.0) * 2.0833
			_sole(q, i, z0 + st * s, heel * maxf(1.0 - s * 6.0, 0.0) - toe * e * e)
		else:
			var u := (p - duty) / (1.0 - duty)
			var u2 := u * u
			var u3 := u2 * u
			var m := st / duty * (1.0 - duty) * 0.95
			var z := z0 + st * (2.0 * u3 - 3.0 * u2 + 1.0) + m * (2.0 * u3 - 3.0 * u2 + u)
			_sole(q, i, z, lerpf(-toe - run * 0.5 * sin(u * PI), heel, smoothstep(0.1, 0.92, u)), sin(sqrt(u) * PI) * high)
	var wide := 0.052 if _sway > 0.023 else 0.068
	if _old:
		wide = 0.09
	q[X0] = -wide
	q[X1] = wide
	if absf(_slant) > 0.03:
		for i in 2:
			var o := i * 4
			q[X0 + o] += q[Z0 + o] * sin(_slant)
			q[Z0 + o] *= cos(_slant)
	# Arme gegen die Beine, etwas verzögert
	var sw := cos(_step - 0.35)
	var tw := cos(_step)
	q[TWIST] = tw * (0.10 + run * 0.09) * _swing
	q[HY] = -q[TWIST] * 0.75
	q[HX] = mid * 0.02
	var amp := lerpf(0.38, 0.80, run) * _swing * minf(v, 1.0) * (0.6 if _old else 1.0) * (1.2 if _kid else 1.0)
	for i in 2:
		var o := i * 3
		var f := sw if i == 1 else -sw
		q[AL + o] = f * amp + run * 0.05 - 0.03
		q[ALZ + o] = 0.09 + run * 0.08
		q[EL + o] = lerpf(0.24 + maxf(f, 0.0) * 0.32, 1.50 + f * 0.28, run)
		q[S0 + i] = lerpf(0.12, 0.45, run)
	if run < 1.0:
		# Rumpf, Kopf und Arme beim Gehen aus Aufnahmen, im Takt der gerechneten Füße
		var k := 1.0 - run
		q[SX] *= run
		q[ROLL] *= run
		q[TWIST] *= run
		q[HX] *= run
		q[HY] *= run
		MOVES.gait(q, _gait, ph, clampf(v / float(MOVES.clips[_gait].v), 0.3, 1.15) * lerpf(1.0, _swing, 0.6) * (0.6 if calm else 1.0) * (1.0 if _gait != &"geh_jung" else 0.85 if _kid else 0.75), k)
		if run > 0.0:
			# Zwischen Gehen und Rennen wandern die Hände dicht am Körper vorbei
			q[ALZ] += sin(run * PI) * 0.07
			q[ARZ] += sin(run * PI) * 0.07
	if calm:
		var a := q[AL]
		var e := q[EL]
		_balance(q)
		q[AL] = a * 0.8
		q[EL] = e
		q[HY] = 0.0
		q[HX] = 0.0
	match act:
		"cuffed":
			_behind(q)
			q[LEAN] += 0.08
			q[HX] = -0.26
			return
		"lead":
			_led(q)
			return
		"wave", "cheer", "jubel":
			_wave(q, 0 if hand != "" or calm else 1)
	if hand == "" or calm:
		return
	if hand == "stick":
		# Der Stock geht mit dem linken Fuß
		_trunk(q)
		var tip := Vector3(0.28, maxf(q[Y0], 0.0) * 0.5, q[Z0] * 0.75 - 0.20)
		var d := (Vector3(0.23, 1.0, -0.22) - tip).normalized()
		_reach(q, 1, tip + d * 0.88, 0.2)
		_ax2 = -d
	elif SHAFT.has(hand):
		# Langes Werkzeug über der Schulter
		_touch(q, 1, Vector3(0.175, 0.20 - mid * 0.006, -0.24), 0.2)
		_slip = 0.42
		_ax2 = Vector3(0.06, 0.78, 0.62).normalized()
	elif hand in TWO:
		_hug(q)
	else:
		q[AR] = q[AR] * 0.6
		_ax2 = Vector3(0, -0.94, -0.34 - q[AR] * 0.5).normalized()
