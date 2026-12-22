class_name GameMenu
extends Control
## Hauptmenü, Pause, Optionen und Steuerungsübersicht.

signal start_new(s: int)
signal resume
signal load_save
signal tow
signal journal
signal to_title
signal watch

const HELP := [
	["Gas / Bremse, rückwärts", "RT / LT", "W / S"],
	["Lenken / Umsehen", "Sticks", "A, D / I J K L"],
	["Interagieren", "A", "E"],
	["Handbremse", "B", "Leertaste"],
	["Winde anhängen, lösen", "X", "F"],
	["Seil einziehen / geben", "RB / LB", "R / V"],
	["Kamera", "Y", "C"],
	["2H, 4H, 4L (Untersetzung)", "D-Pad hoch", "1"],
	["Differenzialsperren", "D-Pad runter", "2"],
	["Automatik / manuell", "D-Pad rechts", "3"],
	["Licht", "D-Pad links", "H"],
	["Radio: an, nächster Sender (halten: aus)", "L3 (linker Stick)", "B"],
	["Tagebuch", "R3 (rechter Stick)", "T"],
	["Karte / Pause", "View / Menu", "M / Esc"],
]

var pause := false
var _v: VBoxContainer
var _seed: LineEdit


func setup(is_pause: bool) -> void:
	pause = is_pause
	_v = UiKit.window(self, 560.0, 0.45 if pause else 0.0)
	_main()


func _clear() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()


func _main() -> void:
	_clear()
	if pause:
		_v.add_child(UiKit.label("Pause", 34, UiKit.ACCENT))
		_v.add_child(UiKit.button("Weiterfahren", func() -> void: resume.emit()))
		_v.add_child(UiKit.button("Tagebuch", func() -> void: journal.emit()))
		if Game.quests.active != null:
			_v.add_child(UiKit.button("Auftrag abbrechen: " + Game.quests.active.title, func() -> void:
				Game.quests.abandon()
				resume.emit()))
		_v.add_child(UiKit.button("Abschleppen lassen (40 Münzen)", func() -> void: tow.emit()))
	else:
		_v.add_child(UiKit.label("CozyTruck", 46, UiKit.ACCENT))
		_v.add_child(UiKit.label("Mit dem Geländewagen durch die Savanne", 18))
		if Game.has_save():
			_v.add_child(UiKit.button("Fortsetzen", func() -> void: load_save.emit()))
		_v.add_child(UiKit.button("Neues Spiel", _new))
		_v.add_child(UiKit.label("Startzahl der Karte (gleiche Zahl, gleiche Welt)", 16))
		_seed = LineEdit.new()
		_seed.text = str(randi() % 100000)
		_v.add_child(_seed)
		_v.add_child(UiKit.button("Savanne anschauen", func() -> void: watch.emit()))
	_v.add_child(UiKit.button("Steuerung", _help))
	_v.add_child(UiKit.button("Optionen", _options))
	if pause:
		_v.add_child(UiKit.button("Speichern und zum Hauptmenü", func() -> void: to_title.emit()))
	elif not OS.has_feature("web"):
		_v.add_child(UiKit.button("Beenden", func() -> void: get_tree().quit()))
	UiKit.focus_first(_v)


func _new() -> void:
	var t := _seed.text.strip_edges()
	start_new.emit(t.to_int() if t.is_valid_int() else hash(t) & 0xfffffff)


func _help() -> void:
	_clear()
	_v.add_child(UiKit.label("Steuerung", 30, UiKit.ACCENT))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 26)
	for r: Array in [["", "Gamepad", "Tastatur"]] + HELP:
		for i in 3:
			var l := UiKit.label(r[i], 17, UiKit.INK if i == 0 else UiKit.ACCENT)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			g.add_child(l)
	_v.add_child(g)
	_v.add_child(UiKit.button("Zurück", _main))
	UiKit.focus_first(_v)


func _options(focus := 0) -> void:
	_clear()
	_v.add_child(UiKit.label("Optionen", 30, UiKit.ACCENT))
	var s := Game.settings
	var b: Array[Button] = [
		UiKit.button("Lautstärke: %d %%" % roundi(float(s.volume) * 100), func() -> void:
			s.volume = 0.0 if float(s.volume) > 0.95 else float(s.volume) + 0.2
			_opt(0)),
		UiKit.button("Autoradio: %d %%" % roundi(float(s.radio_volume) * 100), func() -> void:
			s.radio_volume = 0.0 if float(s.radio_volume) > 0.95 else float(s.radio_volume) + 0.2
			_opt(1)),
		UiKit.button("Vibration: %s" % ("an" if s.vibration else "aus"), func() -> void:
			s.vibration = not s.vibration
			_opt(2)),
		UiKit.button("Vollbild: %s" % ("an" if s.fullscreen else "aus"), func() -> void:
			s.fullscreen = not s.fullscreen
			_opt(3)),
		UiKit.button("Zurück", _main),
	]
	for x in b:
		_v.add_child(x)
	b[focus].grab_focus()


func _opt(i: int) -> void:
	Game.save_settings()
	_options(i)


func _unhandled_input(e: InputEvent) -> void:
	if pause and (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		resume.emit()
