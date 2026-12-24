class_name Herd
extends Node3D
## Tiergruppe. Weidet, weicht dem Auto aus und lässt sich langsam treiben.

const SPEED := {"zebra": 11.0, "giraffe": 9.0, "elephant": 5.5, "antelope": 13.0, "buffalo": 8.0, "cattle": 3.6,
	"lion": 9.0, "rhino": 7.0, "wildebeest": 12.0, "warthog": 8.5, "ostrich": 14.0}
## Wie nah man heran darf: kleiner = gelassener
const NERVES := {"lion": 0.45, "rhino": 0.8, "elephant": 0.8, "ostrich": 1.15, "warthog": 0.8}
## Wie oft weidende Tiere weiterziehen
const ROAM := {"lion": 0.15, "warthog": 0.65, "ostrich": 0.55}
## Wie gern sich ruhende Tiere hinlegen
const LAZY := {"lion": 0.75, "antelope": 0.18, "buffalo": 0.22, "wildebeest": 0.15, "zebra": 0.06, "cattle": 0.10}

var world: WorldGen
var kind := "zebra"
var home := Vector3.ZERO
var goal := Vector3.INF       ## Ziel beim Treiben (z. B. Wasserstelle)
var animals: Array[Dictionary] = []
var calm := 1.0               ## kleiner = lässt den Wagen näher heran
var lead := Vector3.INF       ## Punkt, dem die Herde im Verband folgt (Vorführung)
var lead_dir := Vector3.FORWARD
var lead_v := 0.0
var _rng := RandomNumberGenerator.new()
var _hoof_t := 0
var _alarm := 0.0             ## so lange schreckt die Hupe noch
var _dust: GPUParticles3D


func setup(w: WorldGen, k: String, pos: Vector3, n: int, sd: int) -> void:
	world = w
	kind = k
	home = pos
	_rng.seed = sd
	Game.honked.connect(_hear)
	for i in n:
		var a := _rng.randf() * TAU
		var p := pos + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 6.0 + n * 1.6)
		var s := _rng.randf_range(0.90, 1.08)
		var young := i > 2 and i % 4 == 3 and k != "cattle"
		var look := "lioness" if k == "lion" and i > 0 else k
		if young and k == "elephant":
			look = "calf"
		var node := Models.animal(look)
		if young:
			s *= 0.55 if look != "calf" else 1.15
			node.make_young()
		node.scale *= s
		node.set_seed(_rng.randi())
		add_child(node)
		node.set_range(320.0 if k == "warthog" else (450.0 if k in ["lion", "ostrich"] else 700.0))
		var ad := {"node": node, "pos": world.ground(p.x, p.z), "yaw": _rng.randf() * TAU, "v": 0.0, "want": 0.0, "dir": Vector3.FORWARD, "t": _rng.randf() * 6.0, "ph": _rng.randf() * TAU, "size": s,
			"flee": false, "wait": -1.0, "watch": 0.0, "tilt": Vector2.ZERO}
		node.want_lie = _rng.randf() < float(LAZY.get(k, 0.0))
		node.lie = 1.0 if node.want_lie else 0.0
		animals.append(ad)
		_apply(ad)


func center() -> Vector3:
	var c := Vector3.ZERO
	for a in animals:
		c += (a.pos as Vector3) / animals.size()
	return c


## Abstand zum nächsten Tier
func nearest(p: Vector3) -> float:
	var d := INF
	for a in animals:
		d = minf(d, WorldGen.flat_dist(a.pos, p))
	return d


func fleeing() -> bool:
	return animals.any(func(a: Dictionary) -> bool: return a.flee)


## So schnell (km/h) darf der Wagen in diesem Abstand sein, ohne sie zu erschrecken
func top_speed(d: float) -> float:
	return maxf((d * 0.85 / (float(NERVES.get(kind, 1.0)) * calm) - 16.0) / 3.2 * 3.6, 0.0)


func _apply(a: Dictionary, dt := 1.0) -> void:
	var node: Critter = a.node
	var s := node.scale
	if node.detail:
		# Am Hang mitneigen, damit die Füße auf dem Boden stehen
		var f := Vector3(-sin(a.yaw), 0, -cos(a.yaw))
		var p: Vector3 = a.pos
		var l := 0.6 * s.y
		var up := (world.height_at(p.x + f.x * l, p.z + f.z * l) - world.height_at(p.x - f.x * l, p.z - f.z * l)) / (2.0 * l)
		a.tilt = (a.tilt as Vector2).lerp(Vector2(clampf(atan(up), -0.5, 0.5) if node.sp.type == "quad" else 0.0, 0.0), 1.0 - exp(-dt * 8.0))
	node.transform = Transform3D(Basis.from_euler(Vector3((a.tilt as Vector2).x, a.yaw, 0)), a.pos)
	node.scale = s


## Alarm an die Nachbarn: einer rennt, kurz darauf alle.
func _spread(a: Dictionary) -> void:
	for b in animals:
		if b != a and not b.flee and float(b.wait) < 0.0:
			var d := WorldGen.flat_dist(a.pos, b.pos)
			if d < 30.0:
				b.wait = 0.10 + d * 0.022 + _rng.randf() * 0.25


## Hupe: wer frei lebt, läuft weg. Getriebene Tiere machen nur ein paar schnelle Schritte.
func _hear(from: Vector3) -> void:
	if lead != Vector3.INF:
		return
	if goal == Vector3.INF:
		if nearest(from) < 100.0:
			_alarm = 2.5
		return
	for a in animals:
		var out := (a.pos as Vector3) - from
		out.y = 0.0
		if out.length() < 42.0:
			var g := goal - (a.pos as Vector3)
			g.y = 0.0
			a.dir = (out.normalized() + g.normalized() * 0.6).normalized()
			a.want = 3.4
			a.t = 1.4


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var tr := Game.truck
	if tr == null or not is_instance_valid(tr):
		return
	var tp := tr.global_position
	var c := center()
	if WorldGen.flat_dist(tp, c) > 650.0:
		return
	if lead != Vector3.INF:
		_march(dt, tp)
		return
	var driven := goal != Vector3.INF
	_alarm = maxf(_alarm - dt, 0.0)
	var fast: float = SPEED[kind]
	var tv := tr.linear_velocity.length()
	# Wer langsam fährt, darf näher heran.
	var scare := 17.0 if driven else (16.0 + clampf(maxf(tv * 3.2, 52.0 if _alarm > 0.0 else 0.0), 0.0, 52.0 if _alarm > 0.0 else 45.0)) * float(NERVES.get(kind, 1.0)) * calm
	var mean := Vector3.ZERO
	for a in animals:
		if a.flee:
			mean += a.dir
	var runners := 0
	var dust_at := Vector3.ZERO
	for a in animals:
		var p: Vector3 = a.pos
		var node: Critter = a.node
		var away := p - tp
		away.y = 0
		var d := away.length()
		a.t = float(a.t) - dt
		a.watch = maxf(float(a.watch) - dt, 0.0)
		var out := away / maxf(d, 0.1)
		if driven:
			if d < scare:
				var g := goal - p
				g.y = 0
				a.dir = (out + g.normalized() * 0.6).normalized()
				a.want = 3.4
				a.t = 1.2
		else:
			# Erst aufmerken, dann mit kurzer Schrecksekunde los
			if d < scare * 1.7 and (tv > 1.0 or d < scare):
				a.watch = 2.5
			if d < scare and not a.flee and float(a.wait) < 0.0:
				a.wait = _rng.randf_range(0.03, 0.30) * clampf(d / 12.0, 0.2, 1.0)
			if float(a.wait) >= 0.0:
				a.wait = float(a.wait) - dt
				if float(a.wait) < 0.0 and d < scare * 2.2:
					a.flee = true
					_spread(a)
			if a.flee:
				if d > scare * 1.35 + 6.0:
					# In Sicherheit: stehen bleiben, umdrehen und zurückschauen
					a.flee = false
					a.want = 0.0
					a.watch = _rng.randf_range(3.0, 6.0)
					a.t = _rng.randf_range(3.0, 6.0)
				else:
					var dir := out + mean.normalized() * 0.55
					if kind in ["antelope", "warthog"]:
						dir += Vector3(-out.z, 0, out.x) * sin(float(a.ph) * 0.9) * 0.55
					a.dir = dir.normalized()
					a.ph = float(a.ph) + dt * 2.2
					a.want = fast * clampf(1.45 - d / (scare * 1.5), 0.45, 1.0) * (0.92 + 0.08 * float(a.size))
					a.t = 1.2
		if d < 3.2:
			p += out * maxf(tv, 2.0) * 1.3 * dt
		if not a.flee and float(a.t) <= 0.0:
			a.t = _rng.randf_range(2.5, 9.0)
			var back := (c if driven else home) - p
			back.y = 0
			if float(a.watch) > 0.0 and not driven:
				a.want = 0.0
			elif back.length() > (9.0 if driven else 28.0):
				a.want = 1.3
				a.dir = back.normalized()
			elif _rng.randf() < float(ROAM.get(kind, 0.4)):
				a.want = 0.8
				var an := _rng.randf() * TAU
				a.dir = Vector3(cos(an), 0, sin(an))
				if driven:
					# Durstige Tiere trotten von selbst ein Stück in die richtige Richtung
					a.dir = Vector3(goal.x - p.x, 0, goal.z - p.z).normalized()
			else:
				a.want = 0.0
				node.want_lie = _rng.randf() < float(LAZY.get(kind, 0.0)) and not driven
				if node.want_lie:
					a.t = _rng.randf_range(15.0, 40.0)
		if float(a.want) > 0.0 or float(a.watch) > 0.0 and d < scare * 1.2:
			node.want_lie = false
		for b in animals:
			if b != a:
				var s: Vector3 = p - (b.pos as Vector3)
				s.y = 0
				var sd := s.length()
				if sd < 2.4 and sd > 0.01:
					p += s / sd * (2.4 - sd) * dt * 1.2 * (1.0 - node.lie)
		# Liegende Tiere müssen erst aufstehen
		var want := float(a.want) if node.lie < 0.25 else 0.0
		a.v = move_toward(a.v, want, dt * ((9.0 if a.flee else 2.5) if want > float(a.v) else 4.0))
		var dir: Vector3 = a.dir
		if float(a.v) > 0.05:
			a.yaw = rotate_toward(a.yaw, atan2(-dir.x, -dir.z), dt * (5.0 if a.flee else 2.2))
			var step := Vector3(-sin(a.yaw), 0, -cos(a.yaw)) * float(a.v) * dt
			var q := p + step
			if world.slope_at(q.x, q.z) < 0.6 and maxf(absf(q.x), absf(q.z)) < WorldGen.HALF - 200.0:
				p = q
			else:
				a.dir = -dir
		a.pos = world.ground(p.x, p.z)
		node.fear = move_toward(node.fear, 1.0 if a.flee else 0.0, dt * (5.0 if a.flee else 0.7))
		_apply(a, dt)
		node.tick(dt, a.v, tp + Vector3(0, 0.8, 0) if float(a.watch) > 0.0 and not a.flee and d < 160.0 else Vector3.INF)
		if float(a.v) > 4.0:
			runners += 1
			dust_at += a.pos
	_stir(runners, dust_at / maxf(runners, 1.0))


## Platz im Verband: quer und längs zum Leitpunkt
func form(wide: float, long: float, file := false) -> void:
	var n := animals.size()
	for i in n:
		var a := animals[i]
		a.slot = Vector2(_rng.randf_range(-wide, wide), ((i + 0.5) / n - 0.5) * long + (0.0 if file else _rng.randf_range(-2.0, 2.0)))
		var side := Vector3(-lead_dir.z, 0, lead_dir.x)
		var p := lead + side * (a.slot as Vector2).x + lead_dir * (a.slot as Vector2).y
		a.pos = world.ground(p.x, p.z)
		a.yaw = atan2(-lead_dir.x, -lead_dir.z)
		a.v = lead_v
		var node: Critter = a.node
		node.want_lie = false
		node.lie = 0.0
		_apply(a)


## Im Verband laufen: jedes Tier hält seinen Platz, aber nicht wie am Schnürchen.
func _march(dt: float, tp: Vector3) -> void:
	var side := Vector3(-lead_dir.z, 0, lead_dir.x)
	var runners := 0
	var dust_at := Vector3.ZERO
	for a in animals:
		var node: Critter = a.node
		var p: Vector3 = a.pos
		var slot: Vector2 = a.slot
		a.ph = float(a.ph) + dt * (0.5 + 0.2 * float(a.size))
		var off := lead + side * (slot.x + sin(float(a.ph)) * 1.2) + lead_dir * (slot.y + sin(float(a.ph) * 0.7) * 2.5) - p
		var want := clampf(lead_v + off.dot(lead_dir) * 0.4, 0.0, maxf(lead_v * 1.35, 1.0))
		a.v = move_toward(a.v, want, dt * 5.0)
		var dir := (lead_dir + side * clampf(off.dot(side) * 0.12, -0.45, 0.45)).normalized()
		for b in animals:
			if b != a:
				var s: Vector3 = p - (b.pos as Vector3)
				s.y = 0
				var sd := s.length()
				if sd < 2.4 and sd > 0.01:
					p += s / sd * (2.4 - sd) * dt * 1.2
		var away := p - tp
		away.y = 0
		if away.length() < 5.0:
			p += away.normalized() * 4.0 * dt
		a.yaw = rotate_toward(a.yaw, atan2(-dir.x, -dir.z), dt * 3.0)
		p += Vector3(-sin(a.yaw), 0, -cos(a.yaw)) * float(a.v) * dt
		a.pos = world.ground(p.x, p.z)
		node.fear = 0.7 if float(a.v) > 4.0 else 0.0
		_apply(a, dt)
		node.tick(dt, a.v, Vector3.INF)
		if float(a.v) > 4.0:
			runners += 1
			dust_at += a.pos
	_stir(runners, dust_at / maxf(runners, 1.0))


## Staub hinter rennenden Herden
func _stir(n: int, at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if n > 1 and now > _hoof_t:
		_hoof_t = now + 720
		Game.sfx_at("hooves", at, -9.0 + minf(n, 12.0) * 0.6, 140.0)
	if _dust == null:
		if n < 2:
			return
		_dust = GPUParticles3D.new()
		_dust.amount = 60
		_dust.lifetime = 2.6
		_dust.local_coords = false
		_dust.visibility_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 16, 80))
		_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ParticleProcessMaterial.new()
		m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m.emission_box_extents = Vector3(7, 0.2, 7)
		m.direction = Vector3.UP
		m.spread = 50.0
		m.initial_velocity_min = 0.4
		m.initial_velocity_max = 1.3
		m.gravity = Vector3(0.2, 0.1, 0)
		m.scale_min = 0.8
		m.scale_max = 2.0
		var g := Gradient.new()
		g.set_color(0, Color(0.80, 0.62, 0.44, 0.34))
		g.set_color(1, Color(0.84, 0.70, 0.54, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		m.color_ramp = gt
		_dust.process_material = m
		var q := QuadMesh.new()
		q.size = Vector2(1.3, 1.3)
		var sm := TruckEffects._soft_material()
		sm.billboard_keep_scale = true
		q.material = sm
		_dust.draw_pass_1 = q
		add_child(_dust)
	_dust.emitting = n >= 2
	if n > 0:
		_dust.global_position = at
