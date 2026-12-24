class_name Attract
extends Node3D
## Vorführung im Titelbild: Der Wagen fährt von selbst durch eine eigene Welt, die Kamera
## zeigt eine Szene nach der anderen vom Morgen bis in die Nacht.

## Methode, Uhrzeit, Dauer in Sekunden. Jede Methode stellt ihre Szene auf und liefert die Kamera.
const SCENES := [
	["_drone", 6.55, 12.0],
	["_stampede", 7.1, 14.0],
	["_village", 8.6, 15.0],
	["_flamingos", 10.2, 14.0],
	["_ford", 14.6, 10.0],
	["_giraffes", 16.7, 14.0],
	["_cockpit", 17.35, 12.0],
	["_sunset", 17.95, 16.0],
	["_lions", 18.6, 12.5],
	["_campfire", 19.1, 15.0],
	["_stars", 20.8, 14.0],
]
const SEEDS: Array[int] = [3, 7, 11]
const FADE := 0.8
const WARM := 1.1            ## Schwarzbild, in dem Federung und Gras zur Ruhe kommen

var live := false            ## Welt steht, Bild ist zu sehen
var failed := false
var show_frame := false      ## Kinobalken und Schriftzug
var menu_open := true
var world: WorldGen
var truck: Truck
var cam := Camera3D.new()
var scene := ""
var scene_t := 0.0
var played: Array[String] = []
var order: Array = SCENES    ## Tests und Bilder wählen einzelne Szenen aus
var _main: Main
var _root: Node3D
var _set: Node3D             ## nur für die laufende Szene
var _towns: Array[Settlement] = []
var _thread: Thread
var _growing := false
var _i := 0
var _len := 10.0
var _shot := Callable()
var _black := 1.0
var _bars := 0.0
var _rng := RandomNumberGenerator.new()
var _used: Array[Vector2] = []
var _path := PackedVector2Array()
var _pi := 0
var _kmh := 0.0
var _off := false            ## querfeldein, die Pistenprüfung entfällt
var _stuck := 0.0
var _hd := 0.0               ## beruhigte Fahrtrichtung
var _y := 0.0                ## beruhigte Höhe
var _aim := Vector3.ZERO
var _snap := true
var _ui := CanvasLayer.new()
var _cover := ColorRect.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _logo: Label
var _hint: Label


func start(m: Main) -> void:
	_main = m
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10
	_frame()
	add_child(cam)
	world = WorldGen.new(SEEDS[_rng.randi() % SEEDS.size()])
	if OS.has_feature("web"):
		world.tree = get_tree()
		_growing = true
		await world.generate()
		_growing = false
		if not world.cancelled:
			_build()
		return
	_thread = Thread.new()
	_thread.start(world.generate, Thread.PRIORITY_LOW)


## Beendet die Vorführung. Ein noch laufender Weltaufbau wird zurückgegeben und muss auslaufen.
func stop() -> Thread:
	world.cancelled = true
	live = false
	set_process(false)
	set_physics_process(false)
	Game.demo = false
	if _root != null:
		Game.truck = null
		Game.terrain = null
		Game.world = null
	var t := _thread
	_thread = null
	return t


func _build() -> void:
	_root = Node3D.new()
	add_child(_root)
	var land: Dictionary = await _main.build_land(_root, world, true)
	if land.is_empty() or world.cancelled:
		return
	truck = land.truck
	_towns.assign(land.settlements)
	truck.autopilot = true
	truck.controls_enabled = false
	truck.dt_train.mode = Drivetrain.Mode.H4
	Game.demo = true
	_main.audio.level = 0.0
	_main.audio.bind(truck)
	cam.far = 4200.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.make_current()
	_next()
	live = not failed


# --- Bildrahmen ---------------------------------------------------------------

func _frame() -> void:
	_ui.layer = 0
	add_child(_ui)
	_cover.color = Color.BLACK
	_ui.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for b: ColorRect in [_top, _bottom]:
		b.color = Color.BLACK
		_ui.add_child(b)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_logo = UiKit.label(Logo.NAME, 40, Color(1.0, 0.86, 0.62))
	_logo.add_theme_font_override("font", Logo.FONT)
	_hint = UiKit.label("Antippen" if Game.touch else "Taste drücken", 22, Color(1.0, 0.95, 0.86))
	for l: Label in [_logo, _hint]:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_y", 2)
		_ui.add_child(l)


func _layout(dt: float) -> void:
	_bars = move_toward(_bars, 1.0 if show_frame else 0.0, dt * 1.2)
	var e := smoothstep(0.0, 1.0, _bars)
	var s := get_viewport().get_visible_rect().size
	var h := s.y * 0.105 * e
	_top.offset_bottom = h
	_bottom.offset_top = -h
	_logo.modulate.a = e
	_logo.position = Vector2(s.x * 0.04, s.y * 0.105 * 0.5 - _logo.size.y * 0.5)
	_hint.modulate.a = e * (0.68 + 0.32 * sin(Time.get_ticks_msec() * 0.0028))
	_hint.position = Vector2(s.x * 0.96 - _hint.size.x, s.y * (1.0 - 0.105 * 0.5) - _hint.size.y * 0.5)
	_cover.color.a = _black


# --- Ablauf -------------------------------------------------------------------

func _process(dt: float) -> void:
	if _thread != null and not _thread.is_alive():
		_thread.wait_to_finish()
		_thread = null
		_build()
	_layout(dt)
	if not live:
		return
	dt = minf(dt, 0.1)
	scene_t += dt
	var t := scene_t - WARM
	_black = maxf(1.0 - t / FADE, (t - _len + FADE) / FADE)
	_black = clampf(_black, 0.0, 1.0)
	_main.audio.level = (0.25 if menu_open else 0.55) * (1.0 - _black) * clampf(1.25 - cam.global_position.distance_to(truck.global_position) / 60.0, 0.25, 1.0)
	if t >= _len:
		_next()
		return
	if _lost(dt) and t < _len - FADE:
		scene_t = WARM + _len - FADE
	var b := truck.get_global_transform_interpolated()
	var f := -b.basis.z
	var h := atan2(-f.x, -f.z)
	var y := b.origin.y
	_hd = h if _snap else lerp_angle(_hd, h, 1.0 - exp(-dt * 1.8))
	_y = y if _snap else lerpf(_y, y, 1.0 - exp(-dt * 4.0))
	_shot.call(maxf(t, 0.0), dt)
	_snap = false


## Umgekippt, von der Piste abgekommen oder festgefahren: Szene vorzeitig ausblenden.
func _lost(dt: float) -> bool:
	if scene_t < WARM:
		return false
	var p := truck.global_position
	_stuck = _stuck + dt if _kmh > 5.0 and truck.speed_kmh() < 2.0 else 0.0
	return truck.global_basis.y.y < 0.5 or _stuck > 2.5 or not _off and world.road_dist(p.x, p.z) > 9.0


func _next() -> void:
	truck.driver.visible = true
	truck.glass.visible = true
	for k in order.size() * 2:
		var s: Array = order[_i % order.size()]
		_i += 1
		if _set != null:
			_set.queue_free()
		_set = Node3D.new()
		_root.add_child(_set)
		_off = false
		_stuck = 0.0
		_snap = true
		cam.near = 0.12
		cam.fov = 50.0
		truck.fuel = truck.tank_size()
		truck.condition = 100.0
		Game.clock = s[1]
		_weather(s[1])
		var c: Callable = call(s[0])
		if not c.is_valid():
			continue
		_shot = c
		_len = s[2]
		scene = str(s[0]).substr(1)
		scene_t = 0.0
		played.append(scene)
		truck.lights = DayCycle.is_dark()
		for n in _root.get_children():
			if n is DayCycle:
				(n as DayCycle).apply()
		return
	failed = true
	live = false


## Die Wolken hängen am Kalendertag: nachts klar, sonst locker bewölkt.
func _weather(h: float) -> void:
	var want := -0.95 if h > 19.0 else -0.1
	var best := INF
	for d in range(1, 29):
		var x := absf(sin((d * 24.0 + h) * 0.45) - want) + _rng.randf() * 0.12
		if x < best:
			best = x
			Game.day = d


# --- Fahrer -------------------------------------------------------------------

func _physics_process(_dt: float) -> void:
	if truck == null or _path.is_empty():
		return
	var p := Vector2(truck.global_position.x, truck.global_position.z)
	var v := truck.speed_kmh()
	var ahead := 7.0 + v * 0.12
	while _pi < _path.size() - 1 and _path[_pi].distance_to(p) < ahead:
		_pi += 1
	var end := _pi >= _path.size() - 1 and _path[_pi].distance_to(p) < ahead
	var l := truck.to_local(Vector3(_path[_pi].x, truck.global_position.y, _path[_pi].y))
	truck.in_steer = clampf(atan2(l.x, -l.z) * 2.2, -1.0, 1.0) if not end else 0.0
	# Vor Kurven vom Gas gehen
	var q := _path[mini(_pi + 3, _path.size() - 1)]
	var m := truck.to_local(Vector3(q.x, truck.global_position.y, q.y))
	var want := _kmh * clampf(1.15 - absf(atan2(m.x, -m.z)) * 0.9, 0.45, 1.0) if not end else 0.0
	var e := want - v
	truck.in_gas = clampf(e * 0.12, 0.0, 0.85)
	truck.in_brake = clampf(-e * 0.05 - 0.1, 0.0, 0.6) if truck.forward_speed() > 1.0 else 0.0
	truck.in_hand = 0.0


## Wagen auf den Anfang des Wegs setzen, schon in Fahrt.
func _launch(path: PackedVector2Array, kmh: float, rolling := true) -> void:
	_path = path
	_pi = 1
	_kmh = kmh
	var d := (path[2] - path[0]).normalized()
	var yaw := atan2(-d.x, -d.y)
	truck.reset_to(world.ground(path[0].x, path[0].y) - Vector3(0, 0.3, 0), yaw)
	Game.terrain.update_colliders(truck.global_position)
	if rolling:
		truck.linear_velocity = Vector3(d.x, 0, d.y) * kmh / 3.6
		for w in truck.wheels:
			w.omega = kmh / 3.6 / TruckWheel.R
	_used.append(path[path.size() / 2])
	if _used.size() > 12:
		_used.pop_front()


# --- Drehorte suchen ----------------------------------------------------------

## Pistenstück ab Punkt i in Richtung d
func _cut(pts: PackedVector2Array, i: int, d: int, length: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[i]])
	var sum := 0.0
	i += d
	while i >= 0 and i < pts.size() and sum < length:
		sum += pts[i].distance_to(pts[i - d])
		out.append(pts[i])
		i += d
	return out if sum >= length else PackedVector2Array()


## Punkt auf dem Weg nach m Metern: [Ort, Richtung]
func _along(path: PackedVector2Array, m: float) -> Array[Vector2]:
	for i in range(1, path.size()):
		var l := path[i].distance_to(path[i - 1])
		if m <= l or i == path.size() - 1:
			var d := (path[i] - path[i - 1]) / maxf(l, 0.01)
			return [path[i - 1] + d * minf(m, l), d]
		m -= l
	return [path[0], Vector2.UP]


## Bäume und Felsen im Umkreis
func _clutter(p: Vector2, r: float) -> int:
	var n := 0
	var c := WorldGen.COL_TILE
	for y in range(floori((p.y - r) / c), floori((p.y + r) / c) + 1):
		for x in range(floori((p.x - r) / c), floori((p.x + r) / c) + 1):
			for o: Dictionary in world.colliders.get(Vector2i(x, y), []):
				if Vector2(o.pos.x - p.x, o.pos.z - p.y).length() < r + float(o.r):
					n += 1
	return n


## Schilf und Büsche vor der Linse
func _plants(p: Vector2, r: float) -> int:
	var n := 0
	var d: Dictionary = world.scatter.get(Vector2i(floori(p.x / WorldGen.TILE), floori(p.y / WorldGen.TILE)), {})
	for kind: String in ["reed", "bush", "palm"]:
		for t: Transform3D in d.get(kind, []):
			if Vector2(t.origin.x - p.x, t.origin.z - p.y).length() < r:
				n += 1
	return n


## Wie unruhig der Streifen neben der Piste ist. side 1 = rechts
func _rough(path: PackedVector2Array, side: float, near: float, far: float) -> float:
	var s := 0.0
	var n := 0
	for m in range(10, 100, 15):
		var a := _along(path, m)
		var h := world.height_at(a[0].x, a[0].y)
		var o := near
		while o <= far:
			var p := a[0] + Vector2(-a[1].y, a[1].x) * side * o
			s += _clutter(p, 3.0) * 1.5 + maxf(absf(world.height_at(p.x, p.y) - h) - 1.0, 0.0) * 0.8
			if world.water_depth(p.x, p.y) > 0.05:
				s += 3.0
			n += 1
			o += 7.0
	return s / maxf(n, 1.0) * 10.0


## Bestes von vielen zufälligen Pistenstücken; der kleinste Wert gewinnt.
func _stretch(length: float, cost: Callable, tries := 70) -> PackedVector2Array:
	var best := PackedVector2Array()
	var bs := INF
	for k in tries:
		var pts: PackedVector2Array = world.roads[_rng.randi() % world.roads.size()].pts
		if pts.size() < 8:
			continue
		var path := _cut(pts, _rng.randi_range(1, pts.size() - 2), 1 if _rng.randf() < 0.5 else -1, length)
		if path.is_empty():
			continue
		var s := _rng.randf()
		var mid := path[path.size() / 2]
		for p in world.places:
			for q: Vector2 in [path[0], mid, path[path.size() - 1]]:
				s += maxf(150.0 - q.distance_to(Vector2(p.pos.x, p.pos.z)), 0.0) * 0.1
		for u in _used:
			s += maxf(200.0 - u.distance_to(mid), 0.0) * 0.03
		for m in range(0, int(length), 12):
			s += maxf(world.water_depth(_along(path, m)[0].x, _along(path, m)[0].y), 0.0) * 20.0
		# Kurven kosten Tempo und Bildruhe
		s += absf(angle_difference((path[2] - path[0]).angle(), (path[path.size() - 1] - path[path.size() - 3]).angle())) * 2.0
		if s < bs:
			s += float(cost.call(path))
			if s < bs:
				bs = s
				best = path
	return best


func _side(d: Vector2, s: float) -> Vector2:
	return Vector2(-d.y, d.x) * s


## Bodennahe Kameraposition, nie unter Grund oder Wasser
func _over(p: Vector2, h: float) -> Vector3:
	return Vector3(p.x, maxf(world.height_at(p.x, p.y), world.water_level(p.x, p.y)) + h, p.y)


func _herd(kind: String, at: Vector2, n: int) -> Herd:
	var h := Herd.new()
	_set.add_child(h)
	h.setup(world, kind, world.ground(at.x, at.y), n, _rng.randi() & 0xffff)
	return h


# --- Kamerahilfen -------------------------------------------------------------

func _pos() -> Vector3:
	var p := truck.get_global_transform_interpolated().origin
	return Vector3(p.x, _y, p.z)


## Punkt relativ zum Wagen: rechts, hoch, vorn. Folgt der beruhigten Fahrtrichtung.
func _rel(right: float, up: float, ahead: float) -> Vector3:
	var p := _pos() + Basis(Vector3.UP, _hd) * Vector3(right, up, -ahead)
	p.y = maxf(p.y, maxf(world.height_at(p.x, p.z), world.water_level(p.x, p.z)) + 0.7)
	return p


func _look(from: Vector3, to: Vector3, dt: float, soft := 6.0) -> void:
	_aim = to if _snap else _aim.lerp(to, 1.0 - exp(-dt * soft))
	cam.global_position = from
	if from.distance_to(_aim) > 0.1:
		cam.look_at(_aim)


# --- Szenen -------------------------------------------------------------------

## Morgens hoch über der Piste, die Kamera senkt sich zum Wagen.
func _drone() -> Callable:
	var path := _stretch(190.0, func(p: PackedVector2Array) -> float: return _rough(p, 1.0, 8.0, 15.0) * 0.4)
	if path.is_empty():
		return Callable()
	_launch(path, 40.0)
	return func(t: float, dt: float) -> void:
		var e := smoothstep(0.0, 12.0, t)
		cam.fov = 46.0
		var a := lerpf(-0.5, 0.75, e)
		var r := lerpf(50.0, 10.0, e)
		_look(_rel(sin(a) * r, lerpf(13.0, 2.8, e), -cos(a) * r), _pos() + Vector3(0, 1.0, 0), dt)


## Neben rennenden Zebras und Gnus her.
func _stampede() -> Callable:
	var best := [1.0]
	var path := _stretch(190.0, func(p: PackedVector2Array) -> float:
		return minf(_rough(p, 1.0, 9.0, 30.0) + _rough(p, -1.0, 6.0, 9.0), _rough(p, -1.0, 9.0, 30.0) + _rough(p, 1.0, 6.0, 9.0)))
	if path.is_empty():
		return Callable()
	var s: float = 1.0 if _rough(path, 1.0, 9.0, 30.0) + _rough(path, -1.0, 6.0, 9.0) < _rough(path, -1.0, 9.0, 30.0) + _rough(path, 1.0, 6.0, 9.0) else -1.0
	best[0] = s
	_launch(path, 36.0)
	var a := _along(path, 0.0)
	var herds: Array[Herd] = []
	for q: Array in [["zebra", 9, 13.0, 4.0], ["wildebeest", 9, 23.0, 2.0]]:
		var h := _herd(q[0], a[0], q[1])
		h.lead_dir = Vector3(a[1].x, 0, a[1].y)
		h.lead_v = 10.0
		var c := a[0] + _side(a[1], s) * float(q[2]) + a[1] * float(q[3])
		h.lead = Vector3(c.x, 0, c.y)
		h.form(3.2, 26.0)
		herds.append(h)
	return func(t: float, dt: float) -> void:
		var d := Basis(Vector3.UP, _hd) * Vector3.FORWARD
		var r := Vector3(-d.z, 0, d.x) * s
		for i in herds.size():
			var h := herds[i]
			h.lead_dir = d
			h.lead_v = maxf(truck.linear_velocity.length(), 2.0)
			h.lead = _pos() + r * (13.0 + i * 10.0) + d * (3.0 + i * 1.5 + t * 0.25)
		var e := smoothstep(0.0, 14.0, t)
		cam.fov = lerpf(44.0, 52.0, e)
		_look(_rel(-s * lerpf(8.5, 6.0, e), lerpf(1.1, 2.6, e), lerpf(6.0, -5.5, e)), _pos() + r * 4.0 + d * lerpf(0.0, 3.0, e) + Vector3(0, 0.9, 0), dt)


## Freie Sicht im Ort: Winkel mit wenig im Weg, möglichst mit Blick in Richtung facing
func _spot(s: Settlement, focus: Vector3, r: float, facing := Vector3.ZERO) -> float:
	var best := 0.0
	var bs := -INF
	for i in 24:
		var a := TAU * i / 24.0
		var d := Vector3(cos(a), 0, sin(a))
		var w := d.dot(facing) * -14.0
		for sweep: float in [-0.25, 0.0, 0.25]:
			var e := d.rotated(Vector3.UP, sweep)
			for k in range(2, 6):
				w += minf(s.clearance(focus + e * r * k / 5.0), 2.5)
		w -= _clutter(Vector2(focus.x + d.x * r, focus.z + d.z * r), 2.0) * 4.0
		if w > bs:
			bs = w
			best = a
	return best


## Weg in einen Ort hinein, der beim Punkt nahe der Mitte endet
func _into(s: Settlement, before: float, after: float) -> PackedVector2Array:
	var c := Vector2(s.info.pos.x, s.info.pos.z)
	var best := PackedVector2Array()
	var bs := INF
	for r in world.roads:
		var pts: PackedVector2Array = r.pts
		for i in pts.size():
			var d := pts[i].distance_to(c)
			if d < 30.0 and d < bs:
				for way: int in [1, -1]:
					var back := _cut(pts, i, way, before)
					if back.is_empty():
						continue
					back.reverse()
					var on := _cut(pts, i, -way, after)
					if not on.is_empty():
						back.append_array(on.slice(1))
					best = back
					bs = d
	return best


func _town() -> Settlement:
	var l: Array[Settlement] = []
	for s in _towns:
		if s.info.kind == "village" and s.life != null and s.life._fire != Vector3.INF:
			l.append(s)
	return l[_rng.randi() % l.size()] if not l.is_empty() else null


## Langsam ins Dorf, Kinder laufen mit.
func _village() -> Callable:
	var s := _town()
	if s == null:
		return Callable()
	var path := _into(s, 52.0, 26.0)
	if path.is_empty():
		return Callable()
	_launch(path, 17.0)
	s.life.awake = false
	var mid := _along(path, 50.0)
	var f := world.ground(mid[0].x, mid[0].y)
	var a0 := _spot(s, f, 13.0)
	return func(t: float, dt: float) -> void:
		var e := smoothstep(0.0, 15.0, t)
		cam.fov = 48.0
		var a := a0 + lerpf(-0.22, 0.22, e)
		var p := f + Vector3(cos(a), 0, sin(a)) * lerpf(16.0, 9.5, e)
		_look(_over(Vector2(p.x, p.z), lerpf(6.0, 1.5, e)), f.lerp(_pos(), 0.65) + Vector3(0, 0.8, 0), dt, 3.0)


## Am Ufer entlang; die Flamingos fliegen über der Kamera auf.
func _flamingos() -> Callable:
	var ws := world.waters.duplicate()
	ws.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.r > b.r)
	for l: Dictionary in ws:
		var c := _shore(l)
		if c.is_valid():
			return c
	return Callable()


func _shore(l: Dictionary) -> Callable:
	var c := Vector2(l.pos.x, l.pos.z)
	var best := PackedVector2Array()
	var bs := INF
	var shoal := 16.0
	for k in 48:
		var a0 := TAU * (k / 2) / 24.0
		var way := 1.0 if k % 2 == 0 else -1.0
		var path := PackedVector2Array()
		var s := 0.0
		var r := float(l.r) + 9.0
		var hb := INF
		for i in 32:
			var a := a0 + way * i * 4.5 / r
			var p := c + Vector2(cos(a), sin(a)) * r
			path.append(p)
			var h := world.height_at(p.x, p.y)
			s += _clutter(p, 2.6) * 25.0 + maxf(world.water_depth(p.x, p.y), 0.0) * 30.0 + maxf(world.slope_at(p.x, p.y) - 0.15, 0.0) * 10.0
			if hb < INF:
				s += absf(h - hb)
			hb = h
		# Flaches Wasser für die Vögel soll nah am Weg liegen
		var gap := INF
		for m in range(6, 60, 2):
			var p := path[18] + (c - path[18]).normalized() * m
			var deep := world.water_depth(p.x, p.y)
			if deep > 0.15 and deep < 0.4:
				gap = m
				break
		s += gap * 0.4 + _rng.randf() * 4.0
		if s < bs:
			bs = s
			best = path
			shoal = gap
	if bs > 30.0:
		return Callable()
	var mid := best[18]
	var inward := (c - mid).normalized()
	var birds := Birds.new()
	_set.add_child(birds)
	var at := mid + inward * (shoal + 2.0)
	birds.setup(world, "flamingo", Vector3(at.x, l.level, at.y), 30, 0.0)
	if birds.flock.size() < 8:
		return Callable()
	birds._left = 60.0
	_off = true
	_launch(best, 27.0)
	# Der Schwarm kreist über dem Ufer, damit er im Bild bleibt
	birds.home = birds._site - Vector3(inward.x, 0, inward.y) * 48.0
	var from := Vector2(birds._site.x, birds._site.z) + inward * 17.0
	var least := INF
	for k: float in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0]:
		var p := Vector2(birds._site.x, birds._site.z) + inward * 17.0 + _side(inward, k)
		var n := _plants(p, 7.0) + absf(k) * 0.05
		if n < least:
			least = n
			from = p
	return func(t: float, dt: float) -> void:
		var e := smoothstep(0.0, 14.0, t)
		cam.fov = 54.0
		var eye := _over(from - inward * 3.0 * e, 1.3 + e * 0.8)
		var up := smoothstep(0.0, 3.0, birds._lead.y - float(l.level)) * 0.62 if birds.flying else 0.0
		var goal := _pos().lerp(birds._site, 0.72) + Vector3(0, 1.4, 0)
		goal = goal.lerp(birds._lead, up)
		# Blick zum Schwarm heben, aber Ufer und Wagen im Bild behalten
		goal.y = clampf(goal.y, eye.y, eye.y + WorldGen.flat_dist(eye, goal) * 0.2)
		_look(eye, goal, dt, 1.8)


## Durch die Furt auf die Kamera zu.
func _ford() -> Callable:
	var best := PackedVector2Array()
	var bs := INF
	for r in world.roads:
		var pts: PackedVector2Array = r.pts
		for i in pts.size():
			var d := world.water_depth(pts[i].x, pts[i].y)
			if d < 0.12:
				continue
			for way: int in [1, -1]:
				var path := _cut(pts, i, -way, 48.0)
				var on := _cut(pts, i, way, 45.0)
				if path.is_empty() or on.is_empty():
					continue
				path.reverse()
				path.append_array(on.slice(1))
				var s := -d * 6.0 + _rng.randf() * 3.0
				for u in _used:
					s += maxf(80.0 - u.distance_to(pts[i]), 0.0) * 0.2
				if s < bs:
					bs = s
					best = path
	if best.is_empty():
		return Callable()
	_launch(best, 30.0)
	var m := _along(best, 48.0)
	var side := 1.0
	var q := INF
	for s: float in [1.0, -1.0]:
		var n := float(_clutter(m[0] + _side(m[1], s) * 7.0 + m[1] * 9.0, 4.0))
		if n < q:
			q = n
			side = s
	return func(t: float, dt: float) -> void:
		cam.fov = 48.0
		_look(_over(m[0] + _side(m[1], side * 7.0) + m[1] * (10.0 + t * 0.2), 1.0 + t * 0.05), _pos() + Vector3(0, 0.6, 0), dt, 5.0)


## Kranfahrt über den Wagen hinauf zu den Giraffen.
func _giraffes() -> Callable:
	var path := _stretch(150.0, func(p: PackedVector2Array) -> float: return minf(_rough(p, 1.0, 10.0, 26.0), _rough(p, -1.0, 10.0, 26.0)))
	if path.is_empty():
		return Callable()
	var s := 1.0 if _rough(path, 1.0, 10.0, 26.0) < _rough(path, -1.0, 10.0, 26.0) else -1.0
	_launch(path, 24.0)
	var a := _along(path, 72.0)
	var at := a[0] + _side(a[1], s) * 17.0
	var h := _herd("giraffe", at, 6)
	h.calm = 0.28
	# Ein Tier nah an der Piste, die anderen locker dahinter
	for i in h.animals.size():
		var p := a[0] + _side(a[1], s) * (8.0 + (i % 3) * 6.0) + a[1] * (i - 2.5) * 7.0
		h.animals[i].pos = world.ground(p.x, p.y)
		h.animals[i].t = 3.0 + i
	return func(t: float, dt: float) -> void:
		var e := smoothstep(1.0, 12.0, t)
		cam.fov = 52.0
		var g := world.ground(at.x, at.y) + Vector3(0, 2.6, 0)
		_look(_rel(-s * lerpf(3.0, 8.0, e), lerpf(1.2, 5.5, e), lerpf(-7.5, -10.0, e)), _pos().lerp(g, 0.45 * (1.0 - smoothstep(9.0, 14.0, t))) + Vector3(0, 1.0, 0), dt, 2.5)


## Goldene Stunde aus dem Fahrersitz, Antilopen springen von der Piste.
func _cockpit() -> Callable:
	var sun := _sun(17.35)
	var path := _stretch(170.0, func(p: PackedVector2Array) -> float:
		return _rough(p, 1.0, 7.0, 14.0) * 0.4 + _rough(p, -1.0, 7.0, 14.0) * 0.4 + absf((p[p.size() / 2] - p[0]).normalized().dot(sun) - 0.75) * 6.0)
	if path.is_empty():
		return Callable()
	_launch(path, 34.0)
	var herds: Array[Herd] = []
	var a := _along(path, 0.0)
	for q: Array in [["antelope", 9, 16.0], ["zebra", 8, 20.0]]:
		var h := _herd(q[0], a[0], q[1])
		h.lead_dir = Vector3(a[1].x, 0, a[1].y)
		h.lead = Vector3(a[0].x, 0, a[0].y) + h.lead_dir * float(q[2])
		h.lead_v = 9.0
		h.form(2.5, 12.0)
		herds.append(h)
	return func(t: float, _dt2: float) -> void:
		# Erst laufen sie neben dem Wagen her, dann wechseln sie vor ihm die Seite
		var d := Basis(Vector3.UP, _hd) * Vector3.FORWARD
		var r := Vector3(-d.z, 0, d.x)
		for i in 2:
			herds[i].lead_dir = d
			herds[i].lead_v = maxf(truck.linear_velocity.length(), 2.0)
			var way := [lerpf(-7.5, 9.0, smoothstep(2.5, 8.0, t)), lerpf(15.0, -9.0, smoothstep(5.0, 11.0, t))][i] as float
			herds[i].lead = _pos() + r * way + d * (12.0 + i * 11.0 + minf(t, 5.0) * 0.8)
		truck.driver.visible = false
		truck.glass.visible = false
		cam.near = 0.05
		cam.fov = 72.0
		var look := Vector3(-0.04, sin(t * 0.35) * 0.16, 0)
		cam.global_transform = truck.get_global_transform_interpolated() * Transform3D(Basis.from_euler(look), Vector3(-0.38, 1.235, 0.06))


## Richtung zur Sonne in der Ebene
func _sun(h: float) -> Vector2:
	return Vector2(cos((h - 6.0) / 12.6 * PI), 0.42).normalized()


## Elefanten ziehen vor der tiefen Sonne, der Wagen fährt dazwischen durch.
func _sunset() -> Callable:
	var sun := _sun(18.0)
	var path := _stretch(150.0, func(p: PackedVector2Array) -> float:
		var d := _along(p, 75.0)[1]
		var s := signf(_side(d, 1.0).dot(sun))
		return absf(d.dot(sun)) * 16.0 + _rough(p, s, 10.0, 45.0) + _rough(p, -s, 8.0, 22.0), 110)
	if path.is_empty():
		return Callable()
	_launch(path, 25.0)
	var m := _along(path, 62.0)
	var s := signf(_side(m[1], 1.0).dot(sun))
	var h := _herd("elephant", m[0], 6)
	h.calm = 0.2
	h.lead_dir = Vector3(m[1].x, 0, m[1].y)
	h.lead_v = 1.3
	var c := m[0] + _side(m[1], s * 17.0) - m[1] * 8.0
	h.lead = Vector3(c.x, 0, c.y)
	h.form(0.8, 34.0, true)
	return func(t: float, dt: float) -> void:
		h.lead += h.lead_dir * 1.3 * dt
		cam.fov = lerpf(42.0, 36.0, smoothstep(0.0, 16.0, t))
		var from := m[0] - sun * 19.0 + m[1] * (t * 0.35 - 2.0)
		var goal := m[0] + sun * 14.0
		var tp := _pos()
		var off := clampf((Vector2(tp.x, tp.z) - m[0]).dot(m[1]), -9.0, 9.0) * 0.55
		goal += m[1] * off
		_look(_over(from, 1.1), _over(goal, 2.6), dt, 1.6)


## Das Dorf sitzt am Feuer, der Wagen kommt mit Licht dazu.
func _campfire() -> Callable:
	var s := _town()
	if s == null:
		return Callable()
	var path := _into(s, 58.0, 5.0)
	if path.is_empty():
		return Callable()
	_launch(path, 19.0)
	s.life.awake = false
	var f := s.life._fire
	var far := _along(path, 38.0)[0]
	var a0 := _spot(s, f, 10.0, (Vector3(far.x, f.y, far.y) - f).normalized())
	return func(t: float, dt: float) -> void:
		var e := smoothstep(0.0, 15.0, t)
		cam.fov = 46.0
		var a := a0 + lerpf(-0.3, 0.3, e)
		var p := f + Vector3(cos(a), 0, sin(a)) * lerpf(13.0, 7.8, e)
		_look(_over(Vector2(p.x, p.z), lerpf(3.4, 1.5, e)), f + Vector3(0, lerpf(1.3, 1.0, e), 0), dt)


## Löwen am Pistenrand, die Scheinwerfer kommen näher.
func _lions() -> Callable:
	var path := _stretch(130.0, func(p: PackedVector2Array) -> float: return minf(_rough(p, 1.0, 5.0, 12.0), _rough(p, -1.0, 5.0, 12.0)))
	if path.is_empty():
		return Callable()
	var s := 1.0 if _rough(path, 1.0, 5.0, 12.0) < _rough(path, -1.0, 5.0, 12.0) else -1.0
	_launch(path, 22.0)
	var a := _along(path, 66.0)
	var h := _herd("lion", a[0] + _side(a[1], s * 8.0), 5)
	h.calm = 0.12
	for i in h.animals.size():
		var p := a[0] + _side(a[1], s * (5.0 + (i % 2) * 2.4)) + a[1] * (i * 2.6 - 6.0)
		var an := h.animals[i]
		an.pos = world.ground(p.x, p.y)
		an.yaw = atan2(a[1].x, a[1].y) + _rng.randf_range(-0.5, 0.5)
		an.t = 20.0
		var node: Critter = an.node
		node.want_lie = i % 3 != 1
		node.lie = 1.0 if node.want_lie else 0.0
	return func(t: float, dt: float) -> void:
		cam.fov = 42.0
		var tp := _pos()
		var pass_by := clampf((Vector2(tp.x, tp.z) - a[0]).dot(a[1]), -40.0, 14.0)
		var goal := a[0] + _side(a[1], s * 2.8) + a[1] * minf(pass_by * 0.6, 0.0)
		_look(_over(a[0] + _side(a[1], s * (8.5 - t * 0.12)) + a[1] * 12.5, 1.15), _over(goal, 0.9), dt, 2.0)


## Nachtfahrt; zum Schluss steigt der Blick in die Sterne.
func _stars() -> Callable:
	var path := _stretch(160.0, func(p: PackedVector2Array) -> float: return _rough(p, 1.0, 6.0, 10.0) * 0.5)
	if path.is_empty():
		return Callable()
	_launch(path, 30.0)
	return func(t: float, dt: float) -> void:
		var e := smoothstep(5.0, 13.5, t)
		var k := smoothstep(0.0, 6.0, t)
		cam.fov = lerpf(50.0, 60.0, e)
		var from := _rel(lerpf(4.5, 1.5, k), lerpf(1.0, 2.6, k) + e * 2.0, lerpf(-5.0, -8.5, k))
		var d := Basis(Vector3.UP, _hd) * Vector3.FORWARD
		_look(from, _pos() + Vector3(0, 1.1 + e * 9.5, 0) + d * (4.0 + 6.0 * e), dt)
