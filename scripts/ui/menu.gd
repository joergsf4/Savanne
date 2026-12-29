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
	["Hupe", "LB (bei Automatik)", "G"],
	["Kamera", "Y", "C"],
	["2H, 4H, 4L (Untersetzung)", "D-Pad hoch", "1"],
	["Differenzialsperren", "D-Pad runter", "2"],
	["Automatik / manuell", "D-Pad rechts", "3"],
	["Licht: Abblendlicht, Fernlicht, aus", "D-Pad links", "H"],
	["Radio: an, nächster Sender (halten: aus)", "L3 (linker Stick)", "B"],
	["Tagebuch", "R3 (rechter Stick)", "T"],
	["Nächstes Ziel (mehrere Aufträge)", "im Tagebuch", "Q"],
	["Karte / Pause", "View / Menu", "M / Esc"],
]

const TOUCH_HELP := [
	["Lenken", "Links unten: Daumen aufs Lenkrad legen und zur Seite ziehen."],
	["Gas und Bremse", "Rechts unten. Je weiter oben du drückst, desto kräftiger. Rückwärts: im Stand loslassen und die Bremse erneut drücken."],
	["Hinweistafel antippen", "Unten in der Mitte erscheint, was gerade geht, etwa Aufträge, Einladen oder Helfen. Steht dort „halten“, den Finger liegen lassen."],
	["Hupe", "Rechts neben dem Lenkrad. Leute gehen zur Seite, Tiere laufen weg."],
	["Umsehen", "Auf der freien Fläche wischen."],
	["Schalter fürs Auto", "Oben rechts „Auto“ antippen: Antrieb, Sperren, Licht, Kamera, Radio und Tagebuch. Klappt von selbst wieder zu. Wird es dunkel oder steckst du fest, erscheint der passende Schalter über den Pedalen."],
	["Anzeige unten", "Tempo, Gang und Tank. Der Zustand des Autos erscheint, wenn er schlecht ist, ausführlich steht alles unter Pause."],
	["Antrieb", "2H für die Piste, 4H fürs Gelände, 4L für Schlamm und Steigungen. Sperren helfen beim Freikommen."],
	["Winde", "Erscheint, wenn ein Ankerpunkt in Reichweite ist. Danach Einziehen oder Nachgeben halten."],
	["Aufträge", "Stehen oben links. Antippen öffnet das Tagebuch. Laufen mehrere, wechselt ein Tipp auf die kleine Zeile das Ziel."],
	["Aufbau", "Die Hauptgeschichte: Gebäude und Brücken entstehen Schritt für Schritt. Dazwischen bringen andere Aufträge die Baustellen voran. Den Stand zeigt das Tagebuch."],
	["Kombinieren", "Fahrgäste, Ladung und Anhänger gehen zusammen und bringen mehr Lohn."],
	["Fotosafari", "Langsam heranfahren und anhalten, die Gäste fotografieren von selbst. Näher dran gibt mehr Lohn, aber scheuch die Tiere nicht auf."],
	["Radio", "Antippen: an, nächster Sender. Halten: aus."],
]

var pause := false
var info := ""                 ## Stand der Dinge, auf dem Handy nur hier
var _v: VBoxContainer
var _seed: LineEdit
var _logo: Logo                ## nur im Titel, links neben dem Menü
var _box: Control              ## hält das Fenster in der Mitte seiner Fläche


func setup(is_pause: bool) -> void:
	pause = is_pause
	_v = UiKit.window(self, 560.0, 0.45 if pause else 0.0)
	_box = get_child(1)
	if not pause:
		_logo = Logo.new()
		add_child(_logo)
		resized.connect(_split)
	_main()


## Titelseite: Schriftzug links, Menü rechts. Alle anderen Seiten stehen in der Mitte.
func _split() -> void:
	if _logo == null:
		return
	_box.offset_left = size.x * 0.47 if _logo.visible else 0.0
	_logo.position = Vector2(size.x * 0.05, size.y * 0.14)
	_logo.size = Vector2(size.x * 0.44, size.y * 0.42)


func _clear() -> void:
	if _logo != null:
		_logo.hide()
		_split()
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()


func _main() -> void:
	_clear()
	if pause:
		_v.add_child(UiKit.label("Pause", 34, UiKit.ACCENT))
		if info != "":
			_v.add_child(UiKit.label(info, 16))
		_v.add_child(UiKit.button("Weiterfahren", func() -> void: resume.emit()))
		_v.add_child(UiKit.button("Tagebuch", func() -> void: journal.emit()))
		for q in Game.quests.running:
			_v.add_child(UiKit.button("Auftrag abbrechen: " + q.title, func() -> void:
				Game.quests.abandon(q)
				resume.emit()))
		_v.add_child(UiKit.button("Abschleppen lassen (40 Münzen)", func() -> void: tow.emit()))
	else:
		_logo.show()
		_split()
		_v.add_child(UiKit.label("Mit dem Geländewagen durch die Savanne", 18))
		if Game.has_save():
			_v.add_child(UiKit.button("Fortsetzen", func() -> void: load_save.emit()))
		_v.add_child(UiKit.button("Neues Spiel", _new))
		if not Game.touch:
			_v.add_child(UiKit.label("Startzahl der Karte (gleiche Zahl, gleiche Welt)", 16))
		_seed = LineEdit.new()
		_seed.text = str(randi() % 100000)
		if Game.touch:
			# Ohne Bildschirmtastatur: antippen würfelt eine neue Karte
			_seed.visible = false
			var dice := UiKit.button("Karte %s (antippen: andere)" % _seed.text, func() -> void: pass)
			dice.pressed.connect(func() -> void:
				_seed.text = str(randi() % 100000)
				dice.text = "Karte %s (antippen: andere)" % _seed.text)
			_v.add_child(dice)
		_v.add_child(_seed)
		_v.add_child(UiKit.button("Savanne anschauen", func() -> void: watch.emit()))
	var row: BoxContainer = HBoxContainer.new() if Game.touch and pause else VBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_v.add_child(row)
	for b: Button in [UiKit.button("Steuerung", _help), UiKit.button("Fahrtechnik", _technique), UiKit.button("Optionen", _options)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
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
	if Game.touch:
		for r: Array in TOUCH_HELP:
			_v.add_child(UiKit.label(r[0], 19, UiKit.ACCENT))
			_v.add_child(UiKit.label(r[1], 17))
		_v.add_child(UiKit.button("Zurück", _main))
		return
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


const TECHNIQUE := [
	["2H, 4H, 4L", "2H spart Diesel auf der Piste, 4H ist der Normalfall. 4L macht den Wagen langsam und kräftig: für Morast, Tiefsand und Steilhänge. Umschalten geht nur fast im Stand."],
	["Sperren", "Ohne Sperre bekommt das Rad mit dem wenigsten Halt die Kraft und dreht durch. Die Mittelsperre verbindet Vorder- und Hinterachse, die zweite auch die beiden Hinterräder. Auf festem Boden wieder öffnen, sonst lenkt der Wagen schwer."],
	["Morast", "4L, beide Sperren, wenig und gleichmäßiges Gas. Vollgas gräbt die Räder ein. Schwung hilft, ist aber riskant."],
	["Tiefsand", "4L und Mittelsperre, dann ruhig durchziehen und nicht mittendrin anhalten."],
	["Steilhang", "4L, beide Sperren, gerade ansetzen, halbes Gas. Hinunter in 4L ohne Gas, der Motor bremst."],
	["Winde", "Zieht dich an Bäumen, Felsen und rot-weißen Pfosten heraus, höchstens 30 m weit und nur nach vorn. Lasten ziehst du am besten von festem Boden aus und in gerader Linie."],
	["Sterne", "Jeder Auftrag bringt bis zu drei: geschafft, gut behandelt und ein Bonusziel. Sterne bringen mehr Lohn und schalten schwerere Geländeaufträge frei (ab 5, 12 und 25)."],
]


func _technique() -> void:
	_clear()
	_v.add_child(UiKit.label("Fahrtechnik", 30, UiKit.ACCENT))
	if Game.touch:
		for r: Array in TECHNIQUE:
			_v.add_child(UiKit.label(r[0], 19, UiKit.ACCENT))
			_v.add_child(UiKit.label(r[1], 17))
	else:
		# Ohne Wischen muss alles auf den Schirm passen: Stichwort links, Erklärung rechts
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 22)
		g.add_theme_constant_override("v_separation", 10)
		for r: Array in TECHNIQUE:
			var h := UiKit.label(r[0], 19, UiKit.ACCENT)
			h.autowrap_mode = TextServer.AUTOWRAP_OFF
			h.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			g.add_child(h)
			var l := UiKit.label(r[1], 17)
			l.custom_minimum_size.x = 820.0
			g.add_child(l)
		_v.add_child(g)
	_v.add_child(UiKit.label("Üben kannst du das in der Fahrschule an der Werkstatt.", 17))
	_v.add_child(UiKit.button("Fahrzeuge", _cars))
	_v.add_child(UiKit.button("Zurück", _main))
	UiKit.focus_first(_v)


func _cars() -> void:
	_clear()
	_v.add_child(UiKit.label("Fahrzeuge", 30, UiKit.ACCENT))
	_v.add_child(UiKit.label("Zu kaufen in der Werkstatt. Wechseln kannst du in jedem Ort, solange nichts an Bord ist.", 17))
	for k in Garage.ORDER:
		var s := Garage.spec(k)
		_v.add_child(UiKit.label("%s%s" % [s.name, "" if int(s.cost) == 0 else ", %d Münzen, ab Ansehen %d" % [s.cost, s.rep]], 19, UiKit.ACCENT))
		var l := UiKit.label("Stark: %s. Schwach: %s.\n%s%s" % [s.good, s.bad, CarPage.facts(k), ". " + CarPage.plus(k) if CarPage.plus(k) != "" else ""], 16)
		l.custom_minimum_size.x = 900.0
		_v.add_child(l)
	_v.add_child(UiKit.button("Zurück", _technique))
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
		UiKit.button("Tipps unterwegs: %s" % ("an" if s.get("tips", true) else "aus"), func() -> void:
			s["tips"] = not bool(s.get("tips", true))
			_opt(4)),
		UiKit.button("Zurück", _main),
	]
	if Game.small and not bool(JavaScriptBridge.eval("!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true)):
		b[3].visible = false
		_v.add_child(UiKit.label("Vollbild auf dem iPhone: in Safari auf Teilen und „Zum Home-Bildschirm“ tippen, dann von dort starten. Die App hat einen eigenen Spielstand.", 16))
	for x in b:
		_v.add_child(x)
	_v.add_child(UiKit.label("Gangarten nach dem Bandai Namco Research Motiondataset 2, © 2022 Bandai Namco Research Inc., CC BY-NC 4.0, bearbeitet", 13))
	b[focus].grab_focus()


func _opt(i: int) -> void:
	Game.save_settings()
	_options(i)


func _unhandled_input(e: InputEvent) -> void:
	if pause and (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		resume.emit()
