extends Node
## Globaler Spielzustand, Eingabebelegung, Speichern. Autoload "Game".

signal toasted(text: String)
signal sound(name: String)
signal car_changed
signal sound_at(name: String, pos: Vector3, vol: float, reach: float)
signal honked(pos: Vector3)          ## der Spieler hupt, bei langem Drücken immer wieder

const SAVE_PATH := "user://spielstand.dat"
const SET_PATH := "user://einstellungen.dat"

const UPGRADES := {
	"tires": {"name": "Geländereifen", "text": "12 % mehr Grip auf jedem Untergrund", "cost": 450, "rep": 20},
	"tank": {"name": "Großer Tank", "text": "Über die Hälfte mehr Diesel, im Geländewagen 95 statt 60 Liter", "cost": 350, "rep": 10},
	"suspension": {"name": "Verstärktes Fahrwerk", "text": "Straffere Federn, nur halb so viel Schaden", "cost": 600, "rep": 35},
	"winch": {"name": "Starke Winde", "text": "4,2 statt 2,7 Tonnen Zugkraft, der Bergetruck zieht 7,6 statt 6,1", "cost": 500, "rep": 25},
	"rack": {"name": "Dachträger", "text": "25 % mehr Lohn für Lieferungen mit Geländewagen und Kleinbus", "cost": 400, "rep": 15},
}

var truck: Truck
var terrain: Terrain
var world: WorldGen
var quests: QuestManager
var playing := false
var demo := false               ## Vorführung im Titel läuft, es wird nichts gespeichert
var auto_test := false
var test_save := false
var using_pad := true
var touch := false              ## Bedienung mit den Fingern
var small := false              ## Handy oder Tablet im Browser: sparsames Bild
var text_scale := 1.0          ## Vergrößerung von Text auf kleinen Bildschirmen
var _hide_cb: JavaScriptObject

var seed_value := 1
var money := 150
var rep := 0
var upgrades: Array[String] = []
var cars: Dictionary = {"gelaende": {}}   ## eigene Fahrzeuge: Art -> {fuel, condition, odo, mode}, leer = wie neu
var clock := 7.2
var day := 1
var done_count := 0
var visited: Array[int] = []
var journal: Array[Dictionary] = []   ## abgeschlossene und abgebrochene Aufträge
var settings := {"volume": 0.8, "radio_volume": 0.8, "vibration": true, "fullscreen": false, "tips": true}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	if OS.has_feature("web"):
		using_pad = not Input.get_connected_joypads().is_empty()
		small = bool(JavaScriptBridge.eval("navigator.maxTouchPoints > 1 && matchMedia('(pointer: coarse)').matches", true))
		touch = small and not using_pad
		# Handys beenden Seiten im Hintergrund ohne Vorwarnung
		_hide_cb = JavaScriptBridge.create_callback(_hidden)
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _hide_cb)
		JavaScriptBridge.get_interface("window").addEventListener("pagehide", _hide_cb)
	get_window().size_changed.connect(fit)
	fit()
	if FileAccess.file_exists(SET_PATH):
		var f := FileAccess.open(SET_PATH, FileAccess.READ)
		var d: Variant = f.get_var()
		if d is Dictionary:
			settings.merge(d as Dictionary, true)
	apply_settings()


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.4):
		using_pad = true
		set_touch(false)
	elif e is InputEventKey:
		using_pad = false
		set_touch(false)
	elif e is InputEventScreenTouch:
		using_pad = false
		set_touch(true)


func set_touch(on: bool) -> void:
	if touch != on:
		touch = on
		fit()


## Auf kleinen Bildschirmen müssen Schrift und Knöpfe größer sein als auf dem Rechner.
func fit(px := Vector2.ZERO, dpr := 0.0) -> void:
	var w := get_window()
	if not touch:
		text_scale = 1.0
		w.content_scale_factor = 1.0
		return
	if px == Vector2.ZERO:
		px = Vector2(w.size)
	if dpr <= 0.0:
		dpr = maxf(DisplayServer.screen_get_scale(), 1.0)
	if px.x < px.y:
		return
	var base := minf(px.x / 1600.0, px.y / 900.0)
	# k: Breite einer Einheit in Bildschirmpunkten
	var k := minf(0.65, minf(px.y / dpr / 520.0, px.x / dpr / 1180.0))
	# Nebentext soll etwa 11 Punkte messen, Fließtext 13 bis 14
	text_scale = clampf(0.78 / k, 1.2, 1.4)
	w.content_scale_factor = maxf(k * dpr / base, 1.0)


## Drückt eine Aktion so, als käme sie von einer Taste
func act(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	e.strength = 1.0 if on else 0.0
	Input.parse_input_event(e)


func tap(a: String) -> void:
	act(a, true)
	act(a, false)


func _hidden(_args: Array) -> void:
	if not playing:
		return
	save_game()
	JavaScriptBridge.force_fs_sync()
	if touch and not get_tree().paused:
		tap("pause")


func toast(t: String) -> void:
	toasted.emit(t)


func sfx(n: String) -> void:
	sound.emit(n)


## Klang an einer Stelle der Welt
func sfx_at(n: String, pos: Vector3, vol := 0.0, reach := 60.0) -> void:
	sound_at.emit(n, pos, vol, reach)


func has_upgrade(k: String) -> bool:
	return k in upgrades


func new_game(s: int) -> void:
	seed_value = s
	money = 150
	rep = 0
	upgrades = []
	cars = {"gelaende": {}}
	clock = 7.2
	day = 1
	done_count = 0
	visited = []
	journal = []


## Tank, Zustand und Kilometer des gefahrenen Fahrzeugs merken
func park() -> void:
	cars[truck.kind] = {"fuel": truck.fuel, "condition": truck.condition, "odo": truck.odometer, "mode": int(truck.dt_train.mode), "damage": truck.damage.to_dict()}


## Werte eines eigenen Fahrzeugs in den Wagen übernehmen; ein neues ist vollgetankt und heil
func unpark(kind: String) -> void:
	var c: Dictionary = cars.get(kind, {})
	truck.fuel = minf(float(c.get("fuel", truck.tank_size())), truck.tank_size())
	truck.condition = float(c.get("condition", 100.0))
	truck.damage.from_dict(c.get("damage"), truck.condition)
	truck.odometer = float(c.get("odo", 0.0))
	var m := int(c.get("mode", truck.spec.mode))
	truck.dt_train.mode = (m if m in (truck.spec.modes as Array) else int(truck.spec.mode)) as Drivetrain.Mode


## Umsteigen, kostenlos und an Ort und Stelle
func switch_car(kind: String) -> bool:
	if not cars.has(kind) or kind == truck.kind or quests != null and quests.why_stay(kind) != "":
		return false
	var old := truck.kind
	park()
	truck.become(kind)
	unpark(kind)
	if quests != null:
		quests.refit(old, kind)
	car_changed.emit()
	return true


func buy_car(kind: String) -> bool:
	var s := Garage.spec(kind)
	if cars.has(kind) or money < int(s.cost) or rep < int(s.rep):
		return false
	money -= int(s.cost)
	cars[kind] = {}
	return true


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings.volume), 0.0001)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


func save_settings() -> void:
	apply_settings()
	var f := FileAccess.open(SET_PATH, FileAccess.WRITE)
	if f != null:
		f.store_var(settings)


## Tests schreiben nie in den echten Spielstand.
func save_path() -> String:
	return "user://autotest_%d.dat" % OS.get_process_id() if test_save else SAVE_PATH


func has_save() -> bool:
	return FileAccess.file_exists(save_path())


func save_game(path := "") -> bool:
	if path == "":
		path = save_path()
	if demo or truck == null or not is_instance_valid(truck):
		return false
	var f := truck.global_basis.z
	park()
	var d := {
		"v": 1, "seed": seed_value, "money": money, "rep": rep, "upgrades": upgrades, "clock": clock, "day": day,
		"done": done_count, "visited": visited, "journal": journal, "pos": truck.global_position, "yaw": atan2(f.x, f.z),
		"fuel": truck.fuel, "condition": truck.condition, "mode": truck.dt_train.mode, "odo": truck.odometer, "damage": truck.damage.to_dict(),
		"quest": quests.to_dict(), "car": truck.kind, "cars": cars,
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(d)
	return true


func read_save(path := "") -> Dictionary:
	if path == "":
		path = save_path()
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = FileAccess.open(path, FileAccess.READ).get_var()
	if not v is Dictionary or int((v as Dictionary).get("v", 0)) != 1:
		return {}
	var d: Dictionary = v
	seed_value = d.seed
	money = d.money
	rep = d.rep
	upgrades.assign(d.upgrades)
	clock = d.clock
	day = d.day
	done_count = d.done
	visited.assign(d.visited)
	journal.assign(d.get("journal", []))
	# Spielstände von früher kennen nur den Geländewagen
	cars = {"gelaende": {}}
	var own: Dictionary = d.get("cars", {})
	for k: String in Garage.ORDER:
		if own.has(k):
			cars[k] = own[k]
	if not cars.has(d.get("car", "gelaende")):
		d["car"] = "gelaende"
	return d


func glyph(action: String) -> String:
	var pad := {"interact": "A", "handbrake": "B", "winch": "X", "camera": "Y", "reel_in": "RB", "reel_out": "LB", "map": "View", "journal": "R3", "radio": "L3", "pause": "Menu", "decline": "B", "drive_mode": "D-Pad hoch", "locks": "D-Pad runter", "horn": "LB"}
	var key := {"interact": "E", "handbrake": "Leertaste", "winch": "F", "camera": "C", "reel_in": "R", "reel_out": "V", "map": "M", "journal": "T", "radio": "B", "pause": "Esc", "decline": "N", "drive_mode": "1", "locks": "2", "horn": "G"}
	if touch:
		return str({"winch": "[Winde]", "reel_in": "[Einziehen]", "reel_out": "[Nachgeben]", "map": "[Karte]", "journal": "[Buch]", "radio": "[Radio]", "pause": "[Pause]", "drive_mode": "[Antrieb]", "locks": "[Sperren]", "horn": "[Hupe]"}.get(action, ""))
	return "[%s]" % (pad if using_pad else key).get(action, "?")


func _setup_input() -> void:
	_axis("throttle", JOY_AXIS_TRIGGER_RIGHT, 1.0, [KEY_W, KEY_UP], 0.04)
	_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0, [KEY_S, KEY_DOWN], 0.04)
	_axis("steer_left", JOY_AXIS_LEFT_X, -1.0, [KEY_A, KEY_LEFT], 0.08)
	_axis("steer_right", JOY_AXIS_LEFT_X, 1.0, [KEY_D, KEY_RIGHT], 0.08)
	_axis("cam_left", JOY_AXIS_RIGHT_X, -1.0, [KEY_J], 0.15)
	_axis("cam_right", JOY_AXIS_RIGHT_X, 1.0, [KEY_L], 0.15)
	_axis("cam_up", JOY_AXIS_RIGHT_Y, -1.0, [KEY_I], 0.15)
	_axis("cam_down", JOY_AXIS_RIGHT_Y, 1.0, [KEY_K], 0.15)
	_btn("interact", JOY_BUTTON_A, [KEY_E])
	_btn("handbrake", JOY_BUTTON_B, [KEY_SPACE])
	_btn("decline", JOY_BUTTON_B, [KEY_N])
	_btn("winch", JOY_BUTTON_X, [KEY_F])
	_btn("camera", JOY_BUTTON_Y, [KEY_C])
	_btn("reel_in", JOY_BUTTON_RIGHT_SHOULDER, [KEY_R])
	_btn("reel_out", JOY_BUTTON_LEFT_SHOULDER, [KEY_V])
	_btn("shift_up", JOY_BUTTON_RIGHT_SHOULDER, [KEY_R])
	_btn("shift_down", JOY_BUTTON_LEFT_SHOULDER, [KEY_V])
	_btn("drive_mode", JOY_BUTTON_DPAD_UP, [KEY_1])
	_btn("locks", JOY_BUTTON_DPAD_DOWN, [KEY_2])
	_btn("lights", JOY_BUTTON_DPAD_LEFT, [KEY_H])
	_btn("auto_manual", JOY_BUTTON_DPAD_RIGHT, [KEY_3])
	_btn("map", JOY_BUTTON_BACK, [KEY_M])
	_btn("journal", JOY_BUTTON_RIGHT_STICK, [KEY_T])
	_btn("radio", JOY_BUTTON_LEFT_STICK, [KEY_B])
	_action("horn", 0.5, [KEY_G])
	_btn("horn_pad", JOY_BUTTON_LEFT_SHOULDER, [])      # gilt nur, wenn LB weder schaltet noch Seil gibt
	_action("next_goal", 0.5, [KEY_Q, KEY_TAB])
	_btn("pause", JOY_BUTTON_START, [KEY_ESCAPE])


	# Menüs: A bestätigt, B geht zurück (in Godot 4.7 nicht vorbelegt)
	for m: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = m[1]
		e.device = -1
		InputMap.action_add_event(m[0], e)


func _action(n: String, dead: float, keys: Array) -> void:
	InputMap.add_action(n, dead)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.device = -1
		InputMap.action_add_event(n, e)


func _btn(n: String, b: JoyButton, keys: Array) -> void:
	_action(n, 0.5, keys)
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.device = -1
	InputMap.action_add_event(n, e)


func _axis(n: String, a: JoyAxis, v: float, keys: Array, dead: float) -> void:
	_action(n, dead, keys)
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	e.device = -1
	InputMap.action_add_event(n, e)
