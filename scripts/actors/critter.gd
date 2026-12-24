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
var snug := false             ## liegt im Auto: Hals gesenkt, achtet nicht auf den Wagen
var snug_turn := 1.0          ## wie weit es dabei den Kopf zur Seite dreht
var lie := 0.0
var fear := 0.0               ## 0 ruhig, 1 auf der Flucht
var air := 0.0                ## Vögel: 0 am Boden, 1 in der Luft
var flap := 1.0               ## Schlagstärke
var yawn := 0.0
var busy := false             ## Vogel pickt gerade
var _far := MeshInstance3D.new()
var _proxy := MeshInstance3D.new()
var _casters: Array[GeometryInstance3D] = []
var _slim := false
var _slim_at := 40.0       ## ab hier wirft das Fernmodell den Schatten, bei großen Tieren später
var _t := 0.0
var _ph := 0.0
var _wing := 0.0
var _graze := 0.0
var _alert := 0.0
var _look := Vector2.ZERO
var _look1 := Vector2.ZERO    ## Zwischenstufe: der Kopf folgt mit Verzögerung
var _aim := Vector2.ZERO
var _mode := 0                ## 0 schauen, 1 fressen (im Liegen: dösen)
var _mode_t := 0.0
var _one_leg := 0.0
var _yaw0 := 0.0
var _lean := 0.0
var _close := false           ## nah genug für Lider und Feinheiten
var _rng := RandomNumberGenerator.new()
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _rest := {}
# Kleine Regungen: laufen je Tier nach eigener Uhr
var _blink := 1.0             ## Zeit bis zum nächsten Lidschlag, danach negativ
var _lid := -1.0
var _doze := 0.0
var _ear_t := 0.0
var _ear_i := 0
var _ear_a := Vector2.ZERO    ## Ohrstellung links, rechts
var _ear_w := Vector2.ZERO
var _ev_t := 2.0
var _ev := 0                  ## 1 Kopfschütteln, 2 Hautzucken, 3 Aufstampfen
var _ev_k := 1.0
var _fly_t := 1.0             ## Schwanzschlagen: Zeit bis zum Schub
var _fly := 0.0
var _side := 1.0
var _cud := 0.0
var _swap := 0.0
var _peck := 0.0
var _peck_t := 0.0
# Oft gebrauchte Gelenke und Maße, damit tick nicht im Wörterbuch sucht
var _body: Node3D
var _rump: Node3D
var _neck: Node3D
var _head: Node3D
var _jaw: Node3D
var _lids: Node3D
var _tail: Node3D
var _ears: Array[Node3D] = []
var _trunk: Array[Node3D] = []
var _necks: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _fold: Node3D
var _fine: Array[Array] = []
var _u0 := 1.0
var _leg := 1.0
var _mid := 0.0
var _near := 120.0
var _near2 := 40.0
var _neck0 := Vector3.ZERO
var _piv := Vector3.ZERO
var _hips: Array[Vector3] = []    ## Hüfte ab Rumpfmitte
var _hip: Array[float] = []
var _thigh: Array[float] = []
var _bend := 1.0
var _ktrot := 0.0
var _krun := 0.0
var _kamble := 0.0
var _kpace := 0.0
var _hop := 0.0
var _leap := 0.0
var _flex := 0.0
var _duty := 0.3
var _gneck := 0.0
var _ghead := 0.0
var _gdrop := 0.0
var _drop := 0.0
var _tail_run := 0.0
var _chew := 0.0
var _lid0 := 0.3
var _cat := false
var _raise := 0.0           ## im Liegen den Kopf anheben (Hauer)
var _lag := 0.0             ## lag im letzten Bild noch

## Aufsetzen im Takt (1 - Zeitpunkt): vorn links, vorn rechts, hinten links, hinten rechts
const WALK: Array[float] = [0.75, 0.25, 0.0, 0.5]     ## Viertakt: HL, VL, HR, VR
const PACE: Array[float] = [0.89, 0.39, 0.0, 0.5]     ## Passgang: beide Beine einer Seite fast zugleich
const TROT: Array[float] = [0.5, 0.0, 0.0, 0.5]       ## Diagonal
const RUN: Array[float] = [0.5, 0.62, 0.0, 0.12]      ## Galopp: HR, HL, Streckung, VR, VL, Schwebephase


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
		if p.get("air", false) or p.get("close", false):
			m.visible = false
		if p.get("close", false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_casters.append(m)
		if p.has("fine"):
			_fine.append([m, p.mesh, p.fine])
	for i in 4:
		if part.has("Leg%d" % i):
			_legs.append(part["Leg%d" % i])
		if part.has("Shin%d" % i):
			_shins.append(part["Shin%d" % i])
		if part.has("Trunk%d" % i):
			_trunk.append(part["Trunk%d" % i])
	for i in 2:
		if part.has("Ear%d" % i):
			_ears.append(part["Ear%d" % i])
		if part.has("Wing%d" % i):
			_wings.append(part["Wing%d" % i])
			_tips.append(part["Tip%d" % i])
	for i in 8:
		if part.has("Neck%d" % i):
			_necks.append(part["Neck%d" % i])
	_body = part.get("Body")
	_rump = part.get("Rump")
	_neck = part.get("Neck")
	_head = part.get("Head")
	_jaw = part.get("Jaw")
	_lids = part.get("Lids")
	_tail = part.get("Tail")
	_fold = part.get("Fold")
	_leg = sp.leg
	_u0 = sqrt(_leg * 9.8)
	_mid = sp.mid
	_near = sp.near
	_slim_at = minf(_near * 0.5, 60.0)
	_near2 = sp.get("close", 40.0)
	_lid0 = sp.get("lid", 0.3)
	if sp.type == "quad":
		_neck0 = _rest.Neck
		_bend = sp.bend
		_ktrot = sp.trot
		_krun = sp.gallop
		_kamble = sp.amble
		_kpace = sp.pace
		_hop = sp.hop
		_leap = sp.leap
		_flex = sp.flex if _rump != null else 0.0
		_duty = sp.duty
		_gneck = sp.graze_neck
		_ghead = sp.graze_head
		_gdrop = sp.graze_drop
		_drop = sp.drop
		_tail_run = sp.tail_run
		_chew = sp.chew
		_raise = sp.get("lift", 0.0)
		_cat = not bool(sp.tuck)
		if _rump != null:
			_piv = _rest.Rump
	if sp.has("feet"):
		for i in _legs.size():
			var f: Array = sp.feet[i]
			_hips.append(Vector3(float(f[0]) * (i % 2 * 2.0 - 1.0), float(f[2]) - _mid, f[1]))
			_hip.append(f[2])
			_thigh.append(f[3])
	_far.mesh = sp.far
	_far.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_far)
	_proxy.mesh = sp.far
	_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_proxy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_proxy.visible = false
	add_child(_proxy)
	scale = Vector3.ONE * float(sp.scale)
	set_range(500.0)
	set_seed(randi())


func set_seed(s: int) -> void:
	_rng.seed = s
	_t = _rng.randf() * 100.0
	_ph = _rng.randf()
	_mode_t = _rng.randf() * 4.0
	_blink = _rng.randf_range(0.3, 5.0)
	_ear_t = _rng.randf_range(0.2, 3.0)
	_ev_t = _rng.randf_range(2.0, 14.0)
	_fly_t = _rng.randf_range(0.5, 6.0)
	_side = 1.0 if _rng.randf() < 0.5 else -1.0


## Ab welcher Entfernung das Tier verschwindet; nah Einzelteile, fern ein Netz.
func set_range(end: float) -> void:
	var n := minf(sp.near, end)
	for p: Node3D in part.values():
		(p as MeshInstance3D).visibility_range_end = n
	_far.visibility_range_begin = n
	_proxy.visibility_range_end = n
	_far.visibility_range_end = maxf(end, n + 1.0)


## Jungtier: kleiner, aber mit großem Kopf
func make_young() -> void:
	if _head != null:
		_head.scale = Vector3.ONE * 1.28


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
		if not snug and t != null and is_instance_valid(t) and t.global_position.distance_to(global_position) < 16.0:
			f = t.global_position + Vector3(0, 0.8, 0)
		tick(minf(dt, 0.1), 0.0, f)


## v = Tempo in m/s, focus = worauf das Tier schaut (INF: nichts Besonderes)
func tick(dt: float, v: float, focus := Vector3.INF) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var d := cam.global_position.distance_to(global_position)
		detail = d < _near + 6.0
		_slim_shadow(sp.type == "quad" and lie < 0.05 and _graze < 0.3 and d > _slim_at - (3.0 if _slim else 0.0))
		if (d < _near2) != _close:
			_close = not _close
			_set_close()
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


## Weiter weg wirft ein einziges einfaches Modell den Schatten statt vieler Einzelteile
func _slim_shadow(on: bool) -> void:
	if on == _slim:
		return
	_slim = on
	_proxy.visible = on
	for m: GeometryInstance3D in _casters:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Augen, Nüstern, Lider und Zehen nur aus der Nähe
func _set_close() -> void:
	for f in _fine:
		(f[0] as MeshInstance3D).mesh = f[2 if _close else 1]
	if _lids != null:
		_lids.visible = _close


func _ease(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)


## Blickrichtung zum Ziel im Körpersystem: (Gier, Nick)
func _aim_at(f: Vector3, eye: float) -> Vector2:
	var l := global_transform.affine_inverse() * f
	l.y -= eye
	return Vector2(clampf(atan2(-l.x, -l.z), -1.5, 1.5), clampf(atan2(l.y, Vector2(l.x, l.z).length()), -0.6, 0.5))


## Zwei Knochen auf einen Fußpunkt richten (nach vorn f, unter der Hüfte h): (Oberteil, Unterteil)
static func _ik(f: float, h: float, u: float, l: float, bend: float) -> Vector2:
	var d := clampf(sqrt(f * f + h * h), absf(u - l) + 0.01, (u + l) * 0.9995)
	var a := acos(clampf((u * u + d * d - l * l) / (2.0 * u * d), -1.0, 1.0))
	var b := acos(clampf((u * u + l * l - d * d) / (2.0 * u * l), -1.0, 1.0))
	return Vector2(atan2(f, h) + a * bend, (b - PI) * bend)


## Lidschlag: hält die Augen auf Weite rest (0 offen, 1 zu) und blinzelt zwischendurch, manchmal doppelt.
func _eyes(dt: float, rest: float) -> void:
	_blink -= dt
	if not _close or _lids == null:
		if _blink < 0.0:
			_blink = 1.0
		return
	var k := rest
	if _blink < 0.0:
		k = maxf(rest, 1.0 - absf(_blink + 0.09) / 0.09)
		if _blink < -0.18:
			_blink = 0.12 if _rng.randf() < 0.18 else _rng.randf_range(1.4, 6.5) * (1.0 - fear * 0.4)
	if absf(k - _lid) > 0.012:
		_lid = k
		_lids.scale.y = k
		_lids.visible = k > 0.2        # Vögel haben offen kein sichtbares Oberlid


func _quad(dt: float, v: float, focus: Vector3) -> void:
	var leg := _leg
	var g := v / _u0
	var mv := minf(v / 0.45, 1.0)
	var trot := smoothstep(0.65, 1.1, g) * _ktrot
	var run := smoothstep(1.5, 2.3, g) * _krun
	var amble := smoothstep(0.6, 1.5, g) * _kamble
	var duty := lerpf(lerpf(0.64, 0.46, trot) - 0.10 * amble, _duty, run)
	var amp := leg * lerpf(lerpf(0.34, 0.44, trot) + 0.09 * amble, 0.60, run) * mv
	if v > 0.02:
		_ph = fposmod(_ph + v * dt * duty / (2.0 * maxf(amp, leg * 0.05)), 1.0)
	var down := want_lie and v < 0.1 and fear < 0.2
	lie = move_toward(lie, 1.0 if down else 0.0, dt * (0.42 if fear < 0.2 else 2.2))
	# Wiederkäuer gehen vorn zuerst nieder und stehen hinten zuerst auf, Pferde und Katzen vorn zuerst auf
	var kf := 0.0
	var kh := 0.0
	if lie > 0.0:
		_swap = move_toward(_swap, 0.0 if down else float(sp.rise), dt * 4.0) if lie < 0.98 else float(sp.rise) * (0.0 if down else 1.0)
		kf = lerpf(smoothstep(0.0, 0.62, lie), smoothstep(0.38, 1.0, lie), _swap)
		kh = lerpf(smoothstep(0.34, 1.0, lie), smoothstep(0.0, 0.62, lie), _swap)
		if _cat:
			kf = smoothstep(0.12, 1.0, lie)
			kh = smoothstep(0.0, 0.80, lie)
	var li := (kf + kh) * 0.5
	var w := TAU * _ph
	var sw := sin(w)
	var cw := cos(w)
	var s2 := sin(w * 2.0)
	# Rumpf: Schritt wiegt, Trab federt, Galopp springt und beugt den Rücken
	var bob := leg * mv * (1.0 - run) * (s2 * 0.014 * (1.0 - trot) + cos(w * 2.0) * 0.030 * trot)
	var pit := 0.0
	var flex := 0.0
	if run > 0.0:
		var e := w - 2.04                  # Mitte der Streckung; die Schwebephase liegt gegenüber
		bob += run * leg * (_hop * (0.5 + 0.5 * (_leap * cos(e) + (1.0 - absf(_leap)) * cos(2.0 * e))) - 0.035)
		pit = cos(w - 0.75) * (0.075 + _hop * 0.25) * run
		flex = -cos(e) * _flex * run
	_ev_k += dt
	var shake := 0.0
	var shiver := 0.0
	if _ev_k < 1.0:
		var env := sin(_ev_k * PI)
		if _ev == 1:
			shake = sin(_ev_k * 34.0) * env * (0.3 if snug else 1.0)
		elif _ev == 2:
			shiver = sin(_ev_k * 58.0) * env * maxf(1.0 - _ev_k * 1.8, 0.0)
	else:
		_ev_t -= dt
		if _ev_t < 0.0:
			_ev_t = _rng.randf_range(5.0, 22.0)
			_ev_k = 0.0
			_ev = _rng.randi_range(1, 3)
			if fear > 0.1 or v > 2.0:
				_ev = 0
	var dropf := _drop * kf
	var droph := _drop * kh
	var gz := smoothstep(0.0, 1.0, _graze)
	if li > 0.0 or gz > 0.0:
		pit += atan2(droph - dropf, _hips[2].z - _hips[0].z) - (gz * 0.07 if _gdrop > 0.0 else 0.0)
	var breathe := sin(_t * (1.5 + fear * 5.0) / sqrt(leg))
	var yaw := global_rotation.y
	var turn := wrapf(yaw - _yaw0, -PI, PI) / maxf(dt, 0.001)
	_yaw0 = yaw
	_lean = lerpf(_lean, clampf(turn * v * 0.035, -0.28, 0.28), _ease(5.0, dt))
	var roll := _lean + sw * 0.020 * mv * (1.0 - run) + shiver * 0.012 + li * _side * 0.06
	var by := _mid + bob - (dropf + droph) * 0.5 + breathe * 0.004 * leg
	_body.transform = Transform3D(Basis.from_euler(Vector3(pit, 0, roll)).scaled_local(Vector3(1.0 + breathe * 0.010 + shiver * 0.006, 1.0, 1.0)), Vector3(sw * leg * 0.020 * mv * (1.0 - trot), by, 0))
	var ry := 0.0
	if _rump != null:
		# Hinterhand schwingt im Schritt mit und zieht in Kurven nach
		ry = clampf(-turn * 0.10, -0.16, 0.16) * mv - cw * 0.030 * mv * (1.0 - run)
		_rump.rotation = Vector3(flex, ry, -sw * 0.030 * mv * (1.0 - run) + li * _side * 0.10)
	# Beine: Fußpunkt am Boden festhalten, Rumpf- und Rückenbewegung genau ausgleichen
	var ca := cos(pit)
	var sa := sin(pit)
	var cb := cos(flex)
	var sb := sin(flex)
	var lift := leg * lerpf(0.10, 0.27, maxf(run, trot * 0.6)) * mv
	for i in 4:
		var off := lerpf(lerpf(lerpf(WALK[i], PACE[i], _kpace), TROT[i], trot), RUN[i], run)
		var p := fposmod(_ph + off, 1.0)
		var f := 0.0
		var up := 0.0
		if p < duty:
			f = amp * (1.0 - 2.0 * p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			f = lerpf(-amp, amp, q * q * (3.0 - 2.0 * q))
			up = sin(PI * q * (1.30 - 0.30 * q)) * lift * (1.0 if i < 2 else 0.85)
		var hp := _hips[i]
		var y := hp.y
		var z := hp.z
		var tilt := pit
		if i > 1:
			var py := y - _piv.y
			var pz := z - _piv.z
			y = _piv.y + py * cb - pz * sb
			z = _piv.z + py * sb + pz * cb
			tilt += flex
		var h := by + y * ca - z * sa + hp.x * roll - up
		var ff := y * sa + z * ca - hp.z + f
		if i == 1 and _ev == 3 and _ev_k < 1.0 and mv <= 0.0 and li <= 0.0:
			# Aufstampfen gegen Fliegen
			var st := maxf(sin(minf(_ev_k * 2.0, 1.0) * TAU * 1.0 - 0.4), 0.0)
			h -= st * leg * 0.16
			ff += st * leg * 0.05
		var u := _thigh[i]
		var r := _ik(ff, h, u, _hip[i] * 1.02 - u, _bend if i > 1 else 1.0)
		r.x -= tilt
		var k := kf if i < 2 else kh
		if li > 0.0:
			# Liegen: Unterarm nach vorn (Katzen) oder Vorderbeine untergeschlagen (Huftiere)
			var s: Array = sp.feet[i]
			var th := acos(clampf((_hip[i] - _drop - float(s[6]) * 1.2) / u, 0.0, 1.0))
			var tuck := i < 2 and not _cat
			var ua := th if tuck else -th
			r.x = lerp_angle(r.x, ua, k)
			r.y = lerpf(r.y, -1.48 - ua if tuck else 1.50 - ua, k)
			var fold := 0.34 if i < 2 else 0.26
			if tuck:
				fold = -0.20
			_legs[i].position.z = hp.z - (_piv.z if i > 1 else 0.0) - leg * fold * k
		elif _lag > 0.0:
			_legs[i].position.z = hp.z - (_piv.z if i > 1 else 0.0)
		_legs[i].rotation = Vector3(r.x, 0.0, k * hp.x * (0.35 if i > 1 else 0.10))
		_shins[i].rotation.x = r.y
	_lag = li
	# Verhalten im Stand
	_mode_t -= dt
	if _mode_t <= 0.0:
		_mode = 1 if _mode != 1 and _rng.randf() < 0.75 else 0
		_mode_t = _rng.randf_range(4.0, 11.0) if _mode == 1 else _rng.randf_range(1.8, 4.5)
		_aim = Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.15, 0.15))
		_cud = 1.0 if _chew > 0.9 and _rng.randf() < 0.55 else 0.0
		if _cat and _mode == 0 and _rng.randf() < (0.45 if lie > 0.9 else 0.12) and yawn <= 0.0 and fear < 0.1:
			yawn = 1.0
	var watching := focus != Vector3.INF
	_alert = lerpf(_alert, 1.0 if watching or fear > 0.3 else 0.0, _ease(7.0, dt))
	var eat := _mode == 1 and not watching and fear < 0.1 and v < 1.4 and lie < 0.2
	_graze = move_toward(_graze, 1.0 if eat else 0.0, dt * (0.8 if fear < 0.1 else 3.5))
	_doze = move_toward(_doze, 1.0 if lie > 0.8 and _mode == 1 and not watching and yawn <= 0.0 else 0.0, dt * (0.35 if not watching else 3.0))
	var want := Vector2.ZERO
	if watching:
		want = _aim_at(focus, _mid * 1.3)
	elif not eat and v < 1.4:
		want = _aim * Vector2(0.35 * snug_turn, 0.35) if snug else _aim
	# Erst reagieren Augen und Ohren, dann zieht der Kopf nach
	var er := _ease(6.5, dt)
	_look1 = _look1.lerp(want, er)
	_look = _look.lerp(_look1, er)
	var nod := (s2 * 0.030 + sin(w * 2.0 + 0.6) * 0.022) * mv * (1.0 - run) * (1.0 - trot * 0.6) + sin(w + 0.5) * 0.11 * run
	var free := 1.0 - gz
	var dz := smoothstep(0.0, 1.0, _doze)
	var idle := sin(_t * 0.9 + sin(_t * 0.37) * 1.5)
	var ny := _look.x * 0.5 * free
	if gz > 0.0:
		_neck.position = _neck0 + Vector3(0, -0.7, -0.35) * _gdrop * gz
	_neck.rotation = Vector3(gz * _gneck + _alert * 0.14 - run * 0.30 + nod + _look.y * 0.3 + idle * 0.015 - dz * (0.34 if _cat else 0.16) - pit * 0.6 * (1.0 - gz) + li * _raise, ny - ry * 0.4, shake * 0.05)
	if snug:
		_neck.rotation += Vector3(-0.50, 0.55 * snug_turn, 0)
	# Maul: rupfen und mahlen, wiederkäuen, gähnen
	var gape := 0.0
	var grind := 0.0
	var tug := 0.0
	if gz > 0.5:
		var bout := smoothstep(-0.5, -0.1, sin(_t * 0.83 + _side))
		var c := sin(_t * 7.4)
		gape = maxf(c, 0.0) * 0.16 * bout
		grind = cos(_t * 7.4) * 0.05 * bout
		tug = -maxf(sin(_t * 3.7), 0.0) * 0.10 * bout
	elif _cud > 0.0 and v < 1.0 and fear < 0.1 and not watching:
		gape = maxf(sin(_t * 5.6), 0.0) * 0.10
		grind = cos(_t * 5.6) * 0.09
	var lid := _lid0 * (1.0 - _alert * 0.45) + dz * (0.92 - _lid0)
	if yawn > 0.0:
		yawn = maxf(yawn - dt * (0.35 if not _cat else 0.42), 0.0)
		var ya := pow(sin(minf(yawn, 1.0) * PI), 0.8)
		gape = maxf(gape, ya * 0.85)
		tug += ya * (0.42 if not _cat else 0.30)
		if _cat:
			lid = lerpf(lid, 0.95, ya)
	elif run > 0.5:
		gape = 0.05 + 0.03 * sw
	if _jaw != null:
		_jaw.rotation = Vector3(-gape * maxf(minf(_chew + 0.3, 1.0), 0.8 if yawn > 0.0 else 0.0), grind, 0)
	_head.rotation = Vector3(gz * _ghead + tug + run * 0.16 - nod * 0.7 + _look.y * 0.5 - _alert * 0.05 - pit * 0.3 * free + dz * 0.06,
		ny + gz * sin(_t * 0.6) * 0.18, idle * 0.06 * free * (1.0 - fear) + shake * 0.30 + _look.x * 0.10 * free)
	if snug:
		_head.rotation += Vector3(0.80, 0.45 * snug_turn, 0)
	_eyes(dt, lid)
	_ear(dt, run, shake)
	if _tail != null:
		# Fliegen verscheuchen in Schüben, beim Rennen hochgestellt
		_fly_t -= dt
		if _fly_t < 0.0:
			if _fly_t < -_side * 0.4 - 1.4:
				_fly_t = _rng.randf_range(1.0, 7.0)
		_fly = lerpf(_fly, 1.0 - run if _fly_t < 0.0 else 0.0, _ease(5.0, dt))
		_tail.rotation = Vector3(lerpf(_tail.rotation.x, _tail_run * maxf(run, fear * clampf(v * 0.4, 0.0, 1.0)) - trot * 0.3 - flex * 0.8, _ease(6.0, dt)), 0,
			sin(_t * 6.1) * 0.75 * _fly + idle * 0.06 + s2 * 0.08 * mv + li * _side * 0.5)
	if not _trunk.is_empty():
		_trunk_move(gz)


func _ear(dt: float, run: float, shake: float) -> void:
	if _ears.is_empty():
		return
	_ear_t -= dt
	if _ear_t < -0.32:
		# Ein Ohr zuckt, beide drehen sich gelegentlich woandershin
		_ear_t = _rng.randf_range(0.5, 4.5)
		_ear_i = 0 if _rng.randf() < 0.5 else 1
		if _rng.randf() < 0.5:
			_ear_w = Vector2(_rng.randf_range(-0.5, 0.35), _rng.randf_range(-0.5, 0.35))
	var big := not _trunk.is_empty()
	_ear_a = _ear_a.lerp(_ear_w * (1.0 - _alert) + Vector2(0.28, 0.28) * _alert, _ease(9.0, dt))
	for i in 2:
		var sx := i * 2.0 - 1.0
		if big:
			# Elefanten fächeln in Schüben; bei Unruhe stellen sie die Ohren weit auf
			var fan := sin(_t * 1.9 + sin(_t * 0.31) * 2.0 + i * 0.35) * (0.16 + 0.20 * smoothstep(-0.2, 0.5, sin(_t * 0.23)))
			_ears[i].rotation = Vector3(0, sx * lerpf(-0.55 + fan, 0.34 + sin(_t * 4.0) * 0.07, _alert) + shake * 0.5, shake * 0.2)
			continue
		var flick := sin(_ear_t / -0.32 * TAU * 2.0) * 0.55 if _ear_t < 0.0 and _ear_i == i else 0.0
		_ears[i].rotation = Vector3(lerpf(_ears[i].rotation.x, -run * 0.75 - fear * 0.15, _ease(8.0, dt)), -sx * _ear_a[i], (flick + _doze * 0.12) * sx + shake * 0.45)


func _trunk_move(gz: float) -> void:
	# Rüssel pendelt; beim Fressen greift er Gras und führt es zum Maul
	var cyc := fposmod(_t * 0.16, 1.0)
	var curl := smoothstep(0.45, 0.62, cyc) * (1.0 - smoothstep(0.80, 0.95, cyc)) * gz
	var sway := sin(_t * 0.21 + _side)
	for i in 4:
		var base: float = [0.28, -0.20, -0.06, 0.10][i]
		var up: float = [0.75, 0.15, 0.55, 0.65][i]
		var eat: float = [0.45, -0.75, -1.05, -0.95][i]
		_trunk[i].rotation = Vector3(lerpf(lerpf(base, up, _alert * 0.55), eat, curl) + sin(_t * 1.1 - i * 0.7) * (0.05 + 0.04 * sway) - (_gneck * gz * 0.5 if i == 0 else 0.0) - (maxf(sway, 0.0) * 0.16 * i * (1.0 - gz)), 0,
			sin(_t * 0.8 - i * 0.6) * (0.07 + 0.05 * sway))


func _bird(dt: float, v: float, focus: Vector3) -> void:
	var leg := _leg
	var ak := smoothstep(0.0, 1.0, air)
	var ost := kind == "ostrich"
	var g := v / _u0
	var run := smoothstep(0.9, 2.2, g)
	var duty := lerpf(0.62, 0.36, run)
	var mv0 := minf(v / 0.25, 1.0)
	var amp := leg * lerpf(0.34, 0.66, run) * mv0
	if v > 0.01 and air < 0.5:
		_ph = fposmod(_ph + v * dt * duty / (2.0 * maxf(amp, leg * 0.06)), 1.0)
	var w := TAU * _ph
	var mv := mv0 * (1.0 - ak)
	_mode_t -= dt
	if _mode_t <= 0.0:
		_mode = 1 if _mode != 1 and _rng.randf() < 0.75 else 0
		_mode_t = _rng.randf_range(3.0, 9.0) if _mode == 1 else _rng.randf_range(1.2, 4.5)
		_aim = Vector2(_rng.randf_range(-1.1, 1.1), _rng.randf_range(-0.15, 0.15))
		_one_leg = 1.0 if kind == "flamingo" and _mode == 0 and _rng.randf() < 0.5 else 0.0
	_ev_k += dt
	_ev_t -= dt
	if _ev_t < 0.0:
		_ev_t = _rng.randf_range(7.0, 26.0)
		_ev_k = 0.0
	# Gefieder ausschütteln
	var ruffle := sin(_ev_k * 46.0) * sin(_ev_k / 0.7 * PI) * (1.0 - ak) if _ev_k < 0.7 and fear < 0.1 else 0.0
	var watching := focus != Vector3.INF
	busy = _mode == 1 and not watching and fear < 0.1 and v < 1.0 and air <= 0.0
	_alert = lerpf(_alert, 1.0 if watching or fear > 0.3 else 0.0, _ease(8.0, dt))
	_graze = move_toward(_graze, 1.0 if busy else 0.0, dt * (1.6 if fear < 0.1 else 5.0))
	var gz := smoothstep(0.0, 1.0, _graze)
	# Abschlag gestreckt und kräftig, Aufschlag schneller mit angewinkelter Hand
	var wp := _wing + sin(_wing) * 0.30
	var beat := sin(wp)
	var rise := maxf(cos(wp), 0.0)
	var byo := absf(sin(w)) * leg * 0.05 * mv - beat * 0.05 * flap * ak * leg - run * leg * 0.05
	var bx := -gz * (0.50 if ost else 0.32) * (1.0 - ak) + sin(w * 2.0) * 0.03 * mv + rise * 0.05 * ak * flap
	var br := 1.0 + sin(_t * 2.6) * 0.012 + absf(ruffle) * 0.10
	_body.transform = Transform3D(Basis.from_euler(Vector3(bx, ruffle * 0.10, sin(w) * 0.05 * mv + ruffle * 0.07)).scaled_local(Vector3(br, br, 1.0)), Vector3(0, _mid + byo, 0))
	# Beine: laufen, auf einem Bein stehen, im Flug nach hinten gestreckt
	for i in 2:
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
		var hip := _hip[i]
		var r := _ik(f - (0.02 * leg), hip - up + byo + bx * _hips[i].z, _thigh[i], hip * 1.01 - _thigh[i], -1.0)
		_legs[i].rotation.x = lerpf(r.x - bx, -1.42, ak)
		_shins[i].rotation.x = lerpf(r.y, -0.08, ak)
	# Schnabelhiebe in unregelmäßigen Abständen
	if gz > 0.6:
		_peck_t -= dt
		if _peck_t < -0.30:
			_peck_t = _rng.randf_range(0.05, 1.1)
		_peck = 1.0 - absf(_peck_t + 0.10) / 0.12 if _peck_t < 0.02 and _peck_t > -0.22 else 0.0
	else:
		_peck = 0.0
	# Hals: jedes Glied zwischen aufrecht, fressend und fliegend überblenden
	var n := _necks.size()
	var pr := 0.0
	var want := _aim_at(focus, _mid * 1.5) if watching else (_aim if not busy and v < 1.0 else Vector2.ZERO)
	# Vögel schauen ruckweise
	_look = _look.lerp(want * (1.0 - ak), _ease(11.0, dt))
	var fla := kind == "flamingo"
	var peck := maxf(_peck, 0.0) * 13.0 * gz if not fla else sin(_t * 3.0) * 4.0 * gz
	var fly := maxf(ak, run if ost else 0.0)
	# Beim Gehen bleibt der Kopf stehen und wird dann vorgeworfen
	var st := fposmod(_ph * 2.0, 1.0)
	var hold := (1.0 - 2.0 * st / 0.65 if st < 0.65 else -cos((st - 0.65) / 0.35 * PI)) * mv * (1.0 - run * 0.6)
	var up_a: Array = sp.up
	var fe_a: Array = sp.feed
	var fl_a: Array = sp.fly
	for i in n + 1:
		var a := lerpf(lerpf(float(up_a[i]) + _alert * (5.0 if i < n else 0.0), float(fe_a[i]) + (peck if i < n else -peck * 0.4), gz), fl_a[i], fly)
		a += sin(_t * 1.1 + i) * 1.6 + (hold * (-6.0 if i == 0 else 5.0) if i < n else 0.0)
		var x := deg_to_rad(a - pr) - (bx if i == 0 else 0.0)
		if i < n:
			_necks[i].rotation = Vector3(x, _look.x * 0.25 / n * (1.0 - gz) + (sin(_t * 0.9) * 0.10 * gz if fla and i == 0 else 0.0), ruffle * 0.10)
		else:
			_head.rotation = Vector3(x + _look.y * (1.0 - gz), _look.x * 0.75 * (1.0 - gz), sin(_t * 0.53 + sin(_t * 0.9)) * 0.10 * (1.0 - ak) + ruffle * 0.5)
		pr = a
	if _jaw != null:
		var cry := maxf(sin(_t * 9.0), 0.0) * 0.18 * fear * (1.0 - smoothstep(0.0, 0.6, absf(sin(_t * 0.4))))
		_jaw.rotation.x = -(maxf(_peck, 0.0) * 0.30 * gz if not fla else maxf(sin(_t * 11.0), 0.0) * 0.12 * gz) - cry
	_eyes(dt, _lid0 * (1.0 - _alert * 0.5))
	# Flügel; der Strauß lüpft beim Rennen nur die angelegten
	if ost:
		_wing = fposmod(_wing + dt * 9.0, TAU)
		_fold.scale.x = 1.0 + run * (0.20 + sin(_wing) * 0.05)
		return
	var sp_open := ak > 0.02
	_fold.visible = not sp_open
	if sp_open:
		_wing = fposmod(_wing + dt * TAU * float(sp.beat) * lerpf(0.75, 1.15, clampf(flap, 0.0, 1.5) / 1.5), TAU)
	for i in 2:
		var a := _wings[i]
		var b := _tips[i]
		a.visible = sp_open
		b.visible = sp_open
		if not sp_open:
			continue
		var sx := i * 2.0 - 1.0
		var glide := 1.0 - flap
		var fl := beat * 0.80 * flap + 0.10 + glide * 0.12
		var tip := -cos(wp - 0.35) * (0.62 if cos(wp) > 0.0 else 0.30) * flap - 0.04 + glide * 0.12
		var fold := (1.0 - ak) * 1.3 + rise * 0.62 * flap
		a.transform = Transform3D(Basis.from_euler(Vector3(-cos(wp) * 0.24 * flap * ak, -sx * ((1.0 - ak) * 1.25 - rise * 0.16 * flap * ak), sx * fl)) * lerpf(0.45, 1.0, minf(ak * 1.6, 1.0)), a.position)
		b.rotation = Vector3(0, -sx * fold, sx * tip)


func _croc(dt: float, v: float) -> void:
	_ph += dt * (2.0 + v * 3.2)
	var mv := clampf(v / 0.6, 0.0, 1.0)
	var wet := air          ## schwimmend: Beine angelegt, Schwanz schlägt
	for i in 3:
		(part["Tail%d" % i] as Node3D).rotation.y = sin(_ph * (1.3 if mv > 0.0 else 0.25) - i * 0.9) * lerpf(0.10, 0.34, mv) + 0.08 * _side
	var br := sin(_t * 0.9)
	_body.transform = Transform3D(Basis(Vector3.UP, sin(_ph * 1.3 + 0.8) * 0.10 * mv).scaled_local(Vector3(1.0 + br * 0.012, 1.0 + br * 0.010, 1.0)), Vector3(0, _mid + 0.10 * mv * (1.0 - wet), 0))
	# Beim Sonnen steht das Maul offen; ab und zu schnappt es zu
	_mode_t -= dt
	if _mode_t < 0.0:
		_mode = 1 - _mode
		_mode_t = _rng.randf_range(9.0, 24.0) if _mode == 1 else _rng.randf_range(5.0, 16.0)
		_aim.x = _rng.randf_range(-0.22, 0.22)
	var open := _mode == 1 and mv < 0.1 and wet < 0.5
	yawn = move_toward(yawn, 1.0 if open else 0.0, dt * (0.5 if open else 3.2))
	_look.x = lerpf(_look.x, _aim.x, _ease(1.2, dt))
	var ya := smoothstep(0.0, 1.0, yawn)
	_jaw.rotation.x = -(0.40 + br * 0.02) * ya
	_head.rotation = Vector3(0.18 * ya, -sin(_ph * 1.3 + 0.8) * 0.12 * mv + _look.x * (1.0 - mv), 0)
	_eyes(dt, _lid0 + ya * 0.25)
	for i in 4:
		var s := 1.0 if i % 3 == 0 else -1.0
		_legs[i].rotation = Vector3(0, sin(_ph * 1.3) * 0.55 * s * mv - wet * (i % 2 * 2.0 - 1.0) * 0.9, 0)
		_legs[i].position.y = float((_rest["Leg%d" % i] as Vector3).y) + maxf(cos(_ph * 1.3) * s, 0.0) * 0.06 * mv - 0.08 * mv * (1.0 - wet)


func _meerkat(dt: float, focus: Vector3) -> void:
	_mode_t -= dt
	if _mode_t <= 0.0:
		_mode = _rng.randi() % 3
		_mode_t = _rng.randf_range(0.8, 3.6)
		_aim = Vector2(_rng.randf_range(-1.3, 1.3), _rng.randf_range(-0.1, 0.3))
	var watching := focus != Vector3.INF
	# Ruckartig umsehen, dann stillhalten; der Kopf eilt dem Körper voraus
	_look = _look.lerp(_aim_at(focus, 0.4) if watching else _aim, _ease(14.0, dt))
	_look1 = _look1.lerp(_look, _ease(3.5, dt))
	_graze = lerpf(_graze, 1.0 if _mode == 2 and not watching else 0.0, _ease(5.0, dt))
	_alert = lerpf(_alert, 1.0 if watching or _mode == 1 else 0.0, _ease(8.0, dt))
	var br := sin(_t * 3.4) * 0.012
	_body.transform = Transform3D(Basis.from_euler(Vector3(-_graze * 0.75 + _alert * 0.04, _look1.x * 0.35, sin(_t * 0.7) * 0.02)).scaled_local(Vector3(1.0 - _alert * 0.08 + br, 1.0 + _alert * 0.12, 1.0 - _alert * 0.08 + br)), Vector3(0, _mid, 0))
	_head.rotation = Vector3(_look.y - _graze * 0.35 + (sin(_t * 9.0) * 0.05 * _graze), _look.x - _look1.x * 0.35, sin(_t * 0.8) * 0.14 * (1.0 - _alert))
	_eyes(dt, _lid0 * (1.0 - _alert * 0.6))
	for i in 2:
		(part["Arm%d" % i] as Node3D).rotation.x = _graze * (0.9 + sin(_t * 16.0 + i * PI) * 0.55) + sin(_t * 1.5 + i) * 0.06 - _alert * 0.10
	_tail.rotation.y = sin(_t * 1.2) * 0.3
