class_name Main
extends Node3D
## Ablauf: Titelbild, Welt laden, Spiel, Menüs.

signal world_ready

var world: WorldGen
var root: Node3D
var truck: Truck
var cam: ChaseCamera
var hud: Hud
var map: MapView
var audio: AudioKit
var skip_title := false
var _ui := CanvasLayer.new()
var _overlay: Control
var _thread: Thread
var _growing := false          ## Weltaufbau im Browser, ohne Thread
var _autosave := 45.0
var _loading: Control
var _load_label: Label
var _load_bar: ProgressBar
var _save := {}
var radio: CarRadio
var _settlements: Array[Settlement] = []
var _place := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ui)
	audio = AudioKit.new()
	add_child(audio)
	radio = CarRadio.new()
	add_child(radio)
	if not skip_title:
		_title()


func _title() -> void:
	var bg := TitleArt.new()
	_ui.add_child(bg)
	var m := GameMenu.new()
	bg.add_child(m)
	m.setup(false)
	_overlay = bg
	m.start_new.connect(func(s: int) -> void:
		Game.new_game(s)
		begin({}))
	m.load_save.connect(func() -> void:
		var d := Game.read_save()
		if d.is_empty():
			Game.new_game(randi() % 100000)
		begin(d))


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	get_tree().paused = false


func begin(save: Dictionary) -> void:
	_close_overlay()
	_save = save
	_loading = Control.new()
	_ui.add_child(_loading)
	var v := UiKit.window(_loading, 520.0, 1.0)
	v.add_child(UiKit.label("Die Savanne erwacht", 28, UiKit.ACCENT))
	_load_label = UiKit.label("", 18)
	v.add_child(_load_label)
	_load_bar = ProgressBar.new()
	_load_bar.max_value = 1.0
	_load_bar.step = 0.01
	_load_bar.custom_minimum_size.y = 24
	v.add_child(_load_bar)
	world = WorldGen.new(Game.seed_value)
	if OS.has_feature("web"):
		world.tree = get_tree()
		_growing = true
		await world.generate()
		_growing = false
		_load_label.text = "Gleich geht es los"
		await get_tree().process_frame
		await get_tree().process_frame
		_build()
		return
	_thread = Thread.new()
	_thread.start(world.generate)


func _process(dt: float) -> void:
	if _growing:
		_load_label.text = world.get_status()
		_load_bar.value = world.progress
		return
	if _thread != null:
		_load_label.text = world.get_status()
		_load_bar.value = world.progress
		if not _thread.is_alive():
			_thread.wait_to_finish()
			_thread = null
			_build()
		return
	if not Game.playing or get_tree().paused:
		return
	if OS.has_feature("web"):
		# Ein geschlossener Tab meldet sich nicht ab
		_autosave -= dt
		if _autosave <= 0.0:
			_autosave = 45.0
			Game.save_game()
	_near_place()
	if truck.flipped_t > 1.5 and Input.is_action_just_pressed("interact"):
		truck.set_upright()


func _build() -> void:
	root = Node3D.new()
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	Game.world = world
	var ter := Terrain.new()
	root.add_child(ter)
	ter.setup(world)
	Game.terrain = ter
	var yards := {}
	_settlements.clear()
	for p in world.places:
		var s := Settlement.new()
		root.add_child(s)
		s.setup(world, p)
		_settlements.append(s)
		yards[p.id] = s.yard_pos
	root.add_child(DayCycle.new())
	truck = Truck.new()
	truck.world = world
	truck.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	root.add_child(truck)
	Game.truck = truck
	var qm := QuestManager.new()
	root.add_child(qm)
	qm.setup(world, yards)
	Game.quests = qm
	for h in world.herd_spots:
		var hd := Herd.new()
		root.add_child(hd)
		hd.setup(world, h.kind, h.pos, h.n, int(h.id) + 1)
		qm.herds.append(hd)
	for h in world.wild_spots:
		if Birds.S.has(h.kind):
			var bi := Birds.new()
			root.add_child(bi)
			bi.setup(world, h.kind, h.pos, h.n, h.r)
			continue
		var wl := Wildlife.new()
		root.add_child(wl)
		wl.setup(world, h.kind, h.pos, h.n, h.r)
	qm.finished.connect(_on_finished)
	qm.started.connect(func(q: Quest) -> void: hud.banner(q.title, [q.steps[0].text] as Array[String]))
	cam = ChaseCamera.new()
	cam.truck = truck
	root.add_child(cam)
	cam.make_current()
	radio.bind(truck, cam)
	hud = Hud.new()
	hud.radio = radio
	hud.world = world
	hud.truck = truck
	hud.cam = cam
	hud.quests = qm
	_ui.add_child(hud)
	qm.stepped.connect(hud.fade_banner)
	map = MapView.new()
	map.setup(world)
	map.visible = false
	_ui.add_child(map)
	audio.bind(truck)
	if _save.is_empty():
		var g := world.places[0]
		var st := _start_pose(g)
		truck.reset_to(st.origin, st.basis.get_euler().y)
	else:
		truck.reset_to(free_place(_save.pos - Vector3(0, 0.3, 0), _save.yaw), _save.yaw)
		truck.fuel = _save.fuel
		truck.condition = _save.condition
		truck.odometer = _save.odo
		truck.dt_train.mode = _save.mode as Drivetrain.Mode
		qm.restore(_save.quest)
	ter.update_colliders(truck.global_position)
	_loading.queue_free()
	Game.playing = true
	if _save.is_empty():
		hud.banner("Willkommen in der Savanne", ["Am Schwarzen Brett (Schild mit Strohdach) gibt es Aufträge.", "Gelände: Allrad 4H, für Schlamm und Steigungen 4L.", "Aufgaben und Status stehen im Tagebuch: %s." % Game.glyph("journal"), "Die Steuerung zeigt das Pausenmenü: %s." % Game.glyph("pause")] as Array[String])
	world_ready.emit()


## Startplatz auf der Piste nahe der Ortsmitte, Blick entlang der Straße.
func _start_pose(p: Dictionary) -> Transform3D:
	var c := Vector2(p.pos.x, p.pos.z)
	var best := INF
	var pos := c
	var dir := Vector2(0, -1)
	for r in world.roads:
		var pts: PackedVector2Array = r.pts
		for i in range(1, pts.size() - 1):
			var d := absf(pts[i].distance_to(c) - 4.0)
			if d < best:
				best = d
				pos = pts[i]
				dir = (pts[i + 1] - pts[i - 1]).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), world.ground(pos.x, pos.y))


func _near_place() -> void:
	hud.place_prompt = ""
	var p := world.nearest_place(truck.global_position)
	var inside := WorldGen.flat_dist(p.pos, truck.global_position) < float(p.r) + 12.0
	if inside and _place.get("id", -1) != p.id:
		_place = p
		Game.toast("%s" % p.name)
		if not int(p.id) in Game.visited:
			Game.visited.append(int(p.id))
		Game.save_game()
	elif not inside:
		_place = {}
		return
	if truck.speed_kmh() < 5.0 and Game.quests.prompt == "" and Game.quests.radio == null:
		hud.place_prompt = "%s %s: %s" % [Game.glyph("interact"), p.name, {"garage": "Aufträge, Tanken, Werkstatt", "fuel": "Tanken, Aufträge", "ranger": "Aufträge, Tanken, Reparatur"}.get(p.kind, "Aufträge, Tanken")]
		var task := Game.quests.task_at(p)
		if task != "":
			hud.place_prompt = "%s %s: %s" % [Game.glyph("interact"), p.name, task]
		if Input.is_action_just_pressed("interact") and truck.flipped_t < 0.5:
			open_place(p)


func open_place(p: Dictionary) -> void:
	var m := PlaceMenu.new()
	_ui.add_child(m)
	m.setup(p)
	m.closed.connect(_close_overlay)
	_overlay = m
	get_tree().paused = true


func open_journal() -> void:
	if map.visible:
		toggle_map()
	var m := JournalView.new()
	_ui.add_child(m)
	m.setup()
	m.closed.connect(_close_overlay)
	_overlay = m
	get_tree().paused = true


func open_pause() -> void:
	var m := GameMenu.new()
	_ui.add_child(m)
	m.setup(true)
	_overlay = m
	get_tree().paused = true
	m.resume.connect(_close_overlay)
	m.journal.connect(func() -> void:
		_close_overlay()
		open_journal())
	m.tow.connect(func() -> void:
		_close_overlay()
		tow())
	m.to_title.connect(func() -> void:
		Game.save_game()
		leave())


func leave() -> void:
	_close_overlay()
	Game.playing = false
	Game.truck = null
	Game.terrain = null
	Game.quests = null
	root.queue_free()
	hud.queue_free()
	map.queue_free()
	_title()


## Abschleppen in den nächsten Ort. Wer kein Geld hat, wird trotzdem geholt.
func tow() -> void:
	Game.money = maxi(Game.money - 40, 0)
	var p := world.nearest_place(truck.global_position)
	var t := _start_pose(p)
	truck.reset_to(t.origin, t.basis.get_euler().y)
	truck.fuel = maxf(truck.fuel, 12.0)
	truck.condition = maxf(truck.condition, 35.0)
	Game.terrain.update_colliders(truck.global_position)
	cam.snap()
	Game.toast("Abgeschleppt nach %s" % p.name)


func toggle_map() -> void:
	map.visible = not map.visible
	get_tree().paused = map.visible


func _unhandled_input(e: InputEvent) -> void:
	if not Game.playing or _overlay != null:
		return
	if e.is_action_pressed("map") or (map.visible and (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"))):
		toggle_map()
	elif e.is_action_pressed("journal"):
		open_journal()
	elif e.is_action_pressed("pause"):
		open_pause()


func _on_finished(q: Quest, pay: int, quality: float) -> void:
	var l: Array[String] = [q.thanks, "Lohn: %d von %d Münzen, Ansehen %d" % [pay, q.reward, Game.rep]]
	if quality < 0.95:
		l.append("Unterwegs hat es ganz schön gerumpelt (%d %%)." % int(quality * 100))
	hud.banner("Geschafft!", l)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and Game.playing and not Game.auto_test:
		Game.save_game()


## Ältere Spielstände können dort stehen, wo ein Dorf inzwischen etwas gebaut hat:
## dann den nächsten Platz nehmen, an dem Wagen und Anhänger frei stehen.
func free_place(p: Vector3, yaw: float) -> Vector3:
	var back := Basis(Vector3.UP, yaw).z
	for i in 200:
		var r := i * 0.12
		var q := p + Vector3(cos(i * 2.4) * r, 0, sin(i * 2.4) * r)
		var ok := true
		for s in _settlements:
			if WorldGen.flat_dist(s.info.pos, q) > 90.0:
				continue
			for d: float in [-1.7, 0.0, 1.7, 4.2, 6.0]:
				if s.clearance(q + back * d) < 1.2:
					ok = false
		if ok:
			return p if i == 0 else world.ground(q.x, q.z)
	return p
