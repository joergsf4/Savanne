class_name Main
extends Node3D
## Ablauf: Titelbild, Welt laden, Spiel, Menüs.

signal world_ready

const FIX := 4.0               ## Sekunden zum Flicken am Wegesrand
var _news: Array = []          ## was gerade kaputtging
var world: WorldGen
var root: Node3D
var truck: Truck
var cam: ChaseCamera
var hud: Hud
var map: MapView
var audio: AudioKit
var skip_title := false
var _ui := CanvasLayer.new()
var _resting := false
var _overlay: Control
var _thread: Thread
var _growing := false          ## Weltaufbau im Browser, ohne Thread
var _autosave := 45.0
var _loading: Control
var _load_label: Label
var _load_bar: ProgressBar
var _save := {}
var radio: CarRadio
var traffic: Traffic
var wayside: Wayside
var _settlements: Array[Settlement] = []
var _place := {}
var attract_on := not Game.auto_test   ## Vorführung im Titel nach kurzer Ruhe
var _attract: Attract
var _menu: GameMenu
var _idle := 0.0
var _watching := false                 ## Menü ausgeblendet, Vorführung läuft
var _stirred := 0.0
var _late: Array[Thread] = []          ## abgebrochene Weltaufbauten, die noch auslaufen

const ATTRACT_LOAD := 6.0              ## Sekunden ohne Eingabe bis zum Aufbau der Vorführwelt
const ATTRACT_HIDE := 14.0             ## ... bis das Menü verschwindet


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ui)
	audio = AudioKit.new()
	add_child(audio)
	radio = CarRadio.new()
	add_child(radio)
	if Game.small:
		add_child(Quality.new())
		attract_on = false        # zweite Welt im Speicher: nur auf Wunsch
	elif not Game.auto_test:
		add_child(Quality.new())
	if not Game.small and DisplayServer.screen_get_scale() >= 1.8:
		# Bei so feinen Bildpunkten reicht zweifache Kantenglättung
		get_viewport().msaa_3d = Viewport.MSAA_2X
	if not skip_title:
		_title()


func _title() -> void:
	var bg := TitleArt.new()
	_ui.add_child(bg)
	var m := GameMenu.new()
	bg.add_child(m)
	m.setup(false)
	_overlay = bg
	_menu = m
	_idle = 0.0
	_watching = false
	m.watch.connect(func() -> void: _watch(true))
	m.start_new.connect(func(s: int) -> void:
		_stop_attract()
		Game.new_game(s)
		begin({}))
	m.load_save.connect(func() -> void:
		_stop_attract()
		var d := Game.read_save()
		if d.is_empty():
			Game.new_game(randi() % 100000)
		begin(d))


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	get_tree().paused = false


## Titel ohne Eingabe: erst entsteht im Hintergrund eine Welt, dann läuft dort die Vorführung.
func _title_step(dt: float) -> void:
	_idle += dt
	if _attract == null:
		if _watching or attract_on and _idle > (ATTRACT_HIDE if OS.has_feature("web") else ATTRACT_LOAD):
			_attract = Attract.new()
			add_child(_attract)
			_attract.start(self)
		return
	if _attract.failed:
		_stop_attract()
		attract_on = false
		_watch(false)
		return
	var bg := _overlay as TitleArt
	if _attract.live:
		bg.self_modulate.a = move_toward(bg.self_modulate.a, 0.0, dt * 0.9)
		if not _watching and attract_on and _idle > ATTRACT_HIDE:
			_watch(true)
	bg.wait = _watching and not _attract.live
	var a := move_toward(_menu.modulate.a, 0.0 if _watching else 1.0, dt * (1.6 if _watching else 5.0))
	if a != _menu.modulate.a:
		_menu.modulate.a = a
		_menu.visible = a > 0.0
	_attract.show_frame = _watching
	_attract.menu_open = not _watching


func _watch(on: bool) -> void:
	_idle = 0.0
	_stirred = 0.0
	if _watching == on:
		return
	_watching = on
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE
	if on:
		_menu.release_focus()
		var f := get_viewport().gui_get_focus_owner()
		if f != null:
			f.release_focus()
	else:
		_menu.visible = true
		UiKit.focus_first(_menu)


## Jede Taste holt das Menü zurück. Sie löst dort noch nichts aus.
func _input(e: InputEvent) -> void:
	if not _overlay is TitleArt:
		return
	var press := e.is_pressed() and not e.is_echo() and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton or e is InputEventScreenTouch)
	var move := e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5
	if e is InputEventMouseMotion:
		# Ein Rempler am Tisch zählt nicht
		_stirred += (e as InputEventMouseMotion).relative.length()
		move = _stirred > 60.0 and _idle > 1.0
	if _watching:
		if press or move and _idle > 1.0:
			_watch(false)
			get_viewport().set_input_as_handled()
	elif press or move or e is InputEventMouseMotion:
		_idle = 0.0
		if OS.has_feature("web") and _attract != null and not _attract.live:
			_stop_attract()      # ohne Threads würde der Aufbau das Menü bremsen


func _stop_attract() -> void:
	if _attract == null:
		return
	var t := _attract.stop()
	if t != null:
		_late.append(t)
	remove_child(_attract)
	_attract.queue_free()
	_attract = null
	audio.level = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _overlay is TitleArt:
		_overlay.self_modulate.a = 1.0


func _exit_tree() -> void:
	_stop_attract()
	for t in _late:
		t.wait_to_finish()
	_late.clear()


func begin(save: Dictionary) -> void:
	_stop_attract()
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
	for t in _late.duplicate():
		if not t.is_alive():
			t.wait_to_finish()
			_late.erase(t)
	if _overlay is TitleArt:
		_title_step(dt)
		return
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
	_push()
	_fix(dt)
	_news = _news.filter(func(t: String) -> bool: return t != "")
	if not _news.is_empty():
		Game.toast(", ".join(_news))
		_news.clear()
	if Game.quests.radio == null and truck.flipped_t > 1.5 and Input.is_action_just_pressed("interact"):
		truck.set_upright()


## Gelände, Orte, Wagen und Tiere. slow verteilt den Aufbau auf viele Bilder, damit der Titel nicht hängt.
func build_land(into: Node3D, w: WorldGen, slow := false) -> Dictionary:
	Game.world = w
	var ter := Terrain.new()
	into.add_child(ter)
	ter.setup(w)
	Game.terrain = ter
	var yards := {}
	var places: Array[Settlement] = []
	for p in w.places:
		if slow:
			await get_tree().process_frame
			if not is_instance_valid(into) or not into.is_inside_tree():
				return {}
		var s := Settlement.new()
		into.add_child(s)
		s.setup(w, p)
		places.append(s)
		yards[p.id] = s.yard_pos
	var marks := Landmarks.new()
	into.add_child(marks)
	marks.setup(w)
	var tr := Trials.new()
	into.add_child(tr)
	tr.setup(w)
	var works: Array[BridgeWork] = []
	for b in w.bridges:
		var bw := BridgeWork.new()
		into.add_child(bw)
		bw.setup(w, b)
		works.append(bw)
	into.add_child(DayCycle.new())
	var t := Truck.new()
	t.world = w
	t.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	into.add_child(t)
	Game.truck = t
	var herds: Array[Herd] = []
	for h in w.herd_spots:
		if slow:
			await get_tree().process_frame
			if not is_instance_valid(into) or not into.is_inside_tree():
				return {}
		var hd := Herd.new()
		into.add_child(hd)
		hd.setup(w, h.kind, h.pos, h.n, int(h.id) + 1)
		herds.append(hd)
	for h in w.wild_spots:
		if Birds.S.has(h.kind):
			var bi := Birds.new()
			into.add_child(bi)
			bi.setup(w, h.kind, h.pos, h.n, h.r)
			continue
		var wl := Wildlife.new()
		into.add_child(wl)
		wl.setup(w, h.kind, h.pos, h.n, h.r)
	var duo := Duo.new()
	into.add_child(duo)
	duo.setup(w)
	return {"truck": t, "settlements": places, "herds": herds, "yards": yards, "bridges": works}


func _build() -> void:
	root = Node3D.new()
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	var land: Dictionary = await build_land(root, world)
	truck = land.truck
	_settlements.assign(land.settlements)
	var qm := QuestManager.new()
	root.add_child(qm)
	qm.setup(world, land.yards)
	qm.settlements.assign(land.settlements)
	qm.bridges.assign(land.bridges)
	Game.quests = qm
	qm.herds.assign(land.herds)
	qm.finished.connect(_on_finished)
	qm.started.connect(func(q: Quest) -> void:
		if Game.touch:                # dort klappt die Auftragstafel groß auf
			hud.fade_banner()
		else:
			hud.banner(q.title, [Quest.say(q.steps[0].text)] as Array[String]))
	traffic = Traffic.new()
	root.add_child(traffic)
	traffic.setup(world, truck, qm)
	wayside = Wayside.new()
	root.add_child(wayside)
	wayside.setup(qm, traffic)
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
	var coach := Coach.new()
	coach.truck = truck
	coach.world = world
	coach.hud = hud
	hud.add_child(coach)
	qm.stepped.connect(hud.fade_banner)
	qm.well_done.connect(func(n: String) -> void: hud.banner("Das Wasser läuft!", ["%s feiert den neuen Brunnen am Dorffeuer. Bleib doch einen Moment." % n, "Ansehen +20, Aufträge aus dem Dorf bringen künftig 10 % mehr Lohn."] as Array[String]))
	qm.show_wells()
	qm.show_sites()
	qm.chapter.connect(func(n: int) -> void: hud.banner("Kapitel %d: %s" % [n, Campaign.TITLES[n]], [Campaign.INTRO[n], "Was gebaut wird, steht im Tagebuch und auf der Karte."] as Array[String], [], true))
	qm.finale.connect(_on_finale)
	var pad := TouchPad.new()
	pad.hud = hud
	pad.truck = truck
	pad.cam = cam
	hud.add_child(pad)
	map = MapView.new()
	map.setup(world)
	map.visible = false
	_ui.add_child(map)
	audio.bind(truck)
	truck.damage.broke.connect(func(_what: String, text: String) -> void: _news.append(text))
	truck.shed.connect(func(n: String) -> void: _news.append({"bumper": "Stoßstange abgefallen", "hood": "Haube abgefallen"}.get(n, "Spiegel abgefallen")))
	if _save.is_empty():
		var g := world.places[0]
		var st := _start_pose(g)
		truck.reset_to(st.origin, st.basis.get_euler().y)
	else:
		if str(_save.get("car", "gelaende")) != "gelaende":
			truck.become(_save.car)
		truck.reset_to(free_place(_save.pos - Vector3(0, 0.3, 0), _save.yaw), _save.yaw)
		truck.fuel = _save.fuel
		truck.condition = _save.condition
		truck.damage.from_dict(_save.get("damage"), truck.condition)
		truck.odometer = _save.odo
		truck.dt_train.mode = _save.mode as Drivetrain.Mode
		qm.restore(_save.quest)
	Game.terrain.update_colliders(truck.global_position)
	_loading.queue_free()
	Game.playing = true
	if _save.is_empty():
		var hello: Array[String] = ["Am Schwarzen Brett (Schild mit Strohdach) gibt es Aufträge.", "Der oberste ist gut zum Üben.", "Rot-weiße Pfosten warnen vor Morast, Tiefsand und Steilhängen.", "Aufgaben und Status stehen im Tagebuch: %s." % Game.glyph("journal"), "Die Steuerung zeigt das Pausenmenü: %s." % Game.glyph("pause")]
		if Game.touch:
			hello = [hello[0], hello[1], "Tagebuch, Steuerung und Optionen stehen unter Pause."]
		if Game.auto_test:
			hud.banner("Willkommen in der Savanne", hello)
		else:
			intro(func() -> void: hud.banner("Willkommen in der Savanne", hello))
	elif not Game.auto_test:
		intro()
	world_ready.emit()


## Schriftzug über der Savanne, erst danach erscheinen die Anzeigen. Gefahren werden kann sofort.
func intro(then := Callable()) -> void:
	var l := Logo.new()
	l.intro = true
	l.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.modulate.a = 0.0
	hud.add_sibling(l)
	l.tree_exited.connect(func() -> void:
		if not is_inside_tree() or not is_instance_valid(hud) or not hud.is_inside_tree():
			return
		hud.create_tween().tween_property(hud, "modulate:a", 1.0, 0.5)
		if then.is_valid() and Game.playing:
			then.call())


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


## Festgefahren ohne Winde: Taste halten und schieben, mit der Bremse rückwärts
func _push() -> void:
	var on := truck.can_push and hud.place_prompt == "" and Game.quests.prompt_action == "" and Game.quests.radio == null
	hud.push_prompt = ("%s halten und schieben" % Game.glyph("interact")).strip_edges() if on else ""
	if Game.touch and on:
		hud.push_prompt = "Halten zum Schieben"
	truck.pushing = (-1.0 if truck.in_brake > 0.1 else 1.0) if on and Input.is_action_pressed("interact") else 0.0


## Notdürftig flicken: anhalten und Taste halten. Alles andere geht vor.
func _fix(dt: float) -> void:
	var on := truck.damage.patchable() and truck.speed_kmh() < 2.5 and truck.flipped_t < 0.5 and not truck.held \
			and hud.push_prompt == "" and hud.place_prompt == "" and Game.quests.prompt == "" and Game.quests.radio == null
	hud.fix = clampf(hud.fix + (dt if Input.is_action_pressed("interact") else -dt) / FIX, 0.0, 1.0) if on else 0.0
	hud.fix_prompt = "" if not on else "Halten: notdürftig flicken" if Game.touch else "%s notdürftig flicken (halten)" % Game.glyph("interact")
	if hud.fix >= 1.0:
		hud.fix = 0.0
		truck.patch()
		Game.sfx("clank")
		Game.toast("Geflickt. Den Rest macht die Werkstatt.")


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
		hud.place_prompt = hud.place_prompt.strip_edges()
		if Input.is_action_just_pressed("interact") and truck.flipped_t < 0.5:
			open_place(p)


func open_place(p: Dictionary) -> void:
	if _resting:
		return
	var m := PlaceMenu.new()
	_ui.add_child(m)
	m.setup(p)
	m.closed.connect(_close_overlay)
	m.rest.connect(rest_until)
	_overlay = m
	get_tree().paused = true


## Im Ort rasten: Bild dunkel, Uhr vor auf h, Bild wieder hell
func rest_until(h: float) -> void:
	if _resting:
		return
	_resting = true
	_close_overlay()
	get_tree().paused = true
	var cover := ColorRect.new()
	cover.color = Color(0.02, 0.02, 0.04, 0.0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(cover)
	var tw := cover.create_tween()
	tw.tween_property(cover, "color:a", 1.0, 0.45)
	await tw.finished
	if h <= Game.clock:
		Game.day += 1
	Game.clock = h
	get_tree().call_group("village_life", "_settle")
	get_tree().paused = false
	# Hinter dem dunklen Bild rechnen Himmel und Wolken neu
	await get_tree().create_timer(0.7).timeout
	tw = cover.create_tween()
	tw.tween_property(cover, "color:a", 0.0, 0.7)
	Game.toast("Guten Morgen. Tag %d" % Game.day if h < 12.0 else "Die Nacht bricht an")
	Game.save_game()
	await tw.finished
	cover.queue_free()
	_resting = false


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
	if _resting:
		return
	var m := GameMenu.new()
	_ui.add_child(m)
	if Game.touch:
		var h := int(Game.clock)
		m.info = "Tag %d, %02d:%02d     %d Münzen     Ansehen %d\nTank %d l, reicht etwa %d km     Zustand %d %%" % [Game.day, h, int((Game.clock - h) * 60.0), Game.money, Game.rep, ceili(truck.fuel), roundi(truck.fuel_range()), roundi(truck.condition)]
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
	truck.patch()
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
	var l: Array[String] = [q.thanks, ("Lohn: %d Münzen, davon %d Zuschlag, Ansehen %d" % [pay, pay - q.reward, Game.rep]) if pay > q.reward else "Lohn: %d von %d Münzen, Ansehen %d" % [pay, q.reward, Game.rep]]
	if quality < 0.95:
		l.append("Unterwegs hat es ganz schön gerumpelt (%d %%)." % int(quality * 100))
	if q.combo:
		l.append("Kombiniert gefahren: %d %% Zuschlag." % (roundi(Game.quests.combo() * 100.0) - 100))
	if q.has_meta("built"):
		var p: Dictionary = q.get_meta("built")
		hud.banner("Fertig gebaut!", l, q.get_meta("stars", []))
		hud.banner("%s %s!" % [p.name, "ist offen" if p.kind == "bridge" else "steht"], ["Ab jetzt: %s." % Campaign.KINDS[p.kind].perk] as Array[String], [], true)
		return
	hud.banner("Geschafft!", l, q.get_meta("stars", []))


## Alles gebaut: Schlussbild mit Bilanz
func _on_finale(village: String) -> void:
	var c := Game.quests.campaign
	var b := c.projects.filter(func(p: Dictionary) -> bool: return p.kind == "bridge").size()
	hud.banner("Danke für alles!", ["%s feiert, und die ganze Gegend feiert mit." % village, "%d Gebäude und %d Brücken stehen, weil du gefahren bist." % [c.projects.size() - b, b], "%d Aufträge, %d km, %d Sterne in %s." % [Game.done_count, int(truck.odometer / 1000.0), Stars.total(), "einem Tag" if Game.day == 1 else "%d Tagen" % Game.day], "Bleib, solange du magst. Morgen gibt es wieder Arbeit."] as Array[String], [], true)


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
