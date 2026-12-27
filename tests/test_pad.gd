extends Node
## Ablauf nur mit simulierten Gamepad-Ereignissen: Menü, Fahren, Pause, Karte, Auftrag.

var runner: Node
var main: Main


func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func btn(b: JoyButton) -> void:
	for on: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = on
		e.pressure = 1.0 if on else 0.0
		Input.parse_input_event(e)
		await wait(4)


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	await wait(2)


func buttons(n: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		else:
			out.append_array(buttons(c))
	return out


## Hoch und runter bleibt in der Spalte, links und rechts wechselt sie
func _columns() -> void:
	Game.money = 5000
	Game.rep = 100
	Game.quests.salts["intro"] = 3
	Game.truck.fuel = 20.0
	Game.truck.condition = 60.0
	for kind: String in ["garage", "village", "fuel", "ranger"]:
		main.open_place(main.world.place_of_kind(kind))
		await wait(4)
		var m := main._overlay as PlaceMenu
		var cols := m.cols.get_children()
		var go := m.go
		var l := buttons(cols[0])
		var r := buttons(cols[1])
		for col: Array[Button] in [l, r]:
			var bad := PackedStringArray()
			if col.is_empty():
				continue
			col[0].grab_focus()
			for i in range(1, col.size()):
				await btn(JOY_BUTTON_DPAD_DOWN)
				if not col[i].has_focus():
					bad.append("runter zu %d" % i)
					col[i].grab_focus()
			await btn(JOY_BUTTON_DPAD_DOWN)
			if not go.has_focus():
				bad.append("runter zu Weiterfahren")
			col[-1].grab_focus()
			for i in range(col.size() - 2, -1, -1):
				await btn(JOY_BUTTON_DPAD_UP)
				if not col[i].has_focus():
					bad.append("hoch zu %d" % i)
					col[i].grab_focus()
			await btn(JOY_BUTTON_DPAD_UP)
			if not col[0].has_focus():
				bad.append("oben bleibt nicht stehen")
			runner.check(bad.is_empty(), "%s, Spalte %s mit %d Knöpfen: %s" % [kind, "links" if col == l else "rechts", col.size(), "in Ordnung" if bad.is_empty() else ", ".join(bad)])
		r[0].grab_focus()
		await btn(JOY_BUTTON_DPAD_LEFT)
		var over := l.any(func(b: Button) -> bool: return b.has_focus())
		await btn(JOY_BUTTON_DPAD_RIGHT)
		runner.check(l.is_empty() or over and r.any(func(b: Button) -> bool: return b.has_focus()), "%s: links und rechts wechselt die Spalte" % kind)
		await btn(JOY_BUTTON_B)
	# Tagebuch: der Knopf rechts bleibt beim gewählten Auftrag
	await btn(JOY_BUTTON_RIGHT_STICK)
	var j := main._overlay as JournalView
	var row: Button
	for x in j.rows:
		if (x.get_meta("entry") as Dictionary).state == "open":
			row = x
	row.grab_focus()
	await btn(JOY_BUTTON_A)
	for b: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		await btn(b)
		runner.check(j.take != null and j.take.has_focus(), "Tagebuch: rechts bleibt der Knopf gewählt")
		if j.take != null:
			j.take.grab_focus()
	await btn(JOY_BUTTON_DPAD_LEFT)
	runner.check(row.has_focus(), "Tagebuch: links geht zurück zum selben Eintrag")
	await btn(JOY_BUTTON_B)
	# Fahrzeuge
	main.open_place(main.world.place_of_kind("garage"))
	await wait(4)
	(main._overlay as PlaceMenu)._cars()
	await wait(4)
	var page := main._overlay.find_children("*", "CarPage", true, false)
	var cp: CarPage = page[0] if not page.is_empty() else null
	var car: Button = cp._list.get_child(1)
	car.grab_focus()
	await btn(JOY_BUTTON_A)
	for b: JoyButton in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		await btn(b)
		runner.check(cp._go.has_focus(), "Fahrzeuge: rechts bleibt der Knopf gewählt")
		cp._go.grab_focus()
	await btn(JOY_BUTTON_DPAD_LEFT)
	runner.check(car.has_focus(), "Fahrzeuge: links geht zurück zum selben Wagen")
	await btn(JOY_BUTTON_B)


func run() -> void:
	Game.auto_test = false
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await wait(5)
	var a := OS.get_cmdline_user_args()
	main._menu._seed.text = a[1] if a.size() > 1 else "3"
	await btn(JOY_BUTTON_A)
	runner.check(main._thread != null or Game.playing, "A startet ein neues Spiel")
	if not Game.playing:
		await main.world_ready
	await wait(30)
	var t := main.truck
	var c := t.dt_train
	await btn(JOY_BUTTON_A)
	runner.check(main._overlay is PlaceMenu and get_tree().paused, "A öffnet das Schwarze Brett")
	await btn(JOY_BUTTON_B)
	runner.check(main._overlay == null and not get_tree().paused, "B schließt es")
	await btn(JOY_BUTTON_A)
	await btn(JOY_BUTTON_A)
	runner.check(Game.quests.active != null and not get_tree().paused, "A nimmt den ersten Auftrag an")
	await btn(JOY_BUTTON_START)
	runner.check(main._overlay is GameMenu, "Menu öffnet die Pause")
	await btn(JOY_BUTTON_START)
	runner.check(main._overlay == null and not get_tree().paused, "Menu schließt die Pause")
	await btn(JOY_BUTTON_BACK)
	runner.check(main.map.visible, "View öffnet die Karte")
	await btn(JOY_BUTTON_BACK)
	runner.check(not main.map.visible and not get_tree().paused, "View schließt die Karte")
	await btn(JOY_BUTTON_RIGHT_STICK)
	var j := main._overlay as JournalView
	runner.check(j != null and get_tree().paused, "R3 öffnet das Tagebuch")
	if j != null:
		var n := j.rows.size()
		runner.check(n >= 2 and j.rows[0].has_focus() and (j.rows[0].get_meta("entry") as Dictionary).state == "active", "Tagebuch zeigt laufenden und offene Aufträge (%d)" % n)
		await btn(JOY_BUTTON_DPAD_DOWN)
		runner.check(j.rows[1].has_focus(), "D-Pad wählt den nächsten Eintrag")
	await btn(JOY_BUTTON_B)
	runner.check(main._overlay == null and not get_tree().paused, "B schließt das Tagebuch")
	var old := Game.quests.active
	await btn(JOY_BUTTON_RIGHT_STICK)
	await btn(JOY_BUTTON_DPAD_DOWN)
	await btn(JOY_BUTTON_A)
	runner.check(Game.quests.active == old, "A auf einem offenen Auftrag wählt erst den Annehmen-Knopf")
	await btn(JOY_BUTTON_A)
	runner.check(Game.quests.active != null and Game.quests.active != old and main._overlay == null and not get_tree().paused, "zweites A nimmt den Auftrag dazu oder wechselt")
	# Abbrechen im Tagebuch: fragt einmal nach
	var had := Game.quests.running.size()
	await btn(JOY_BUTTON_RIGHT_STICK)
	await btn(JOY_BUTTON_A)
	j = main._overlay as JournalView
	runner.check(j.drop != null and j.drop.has_focus(), "Tagebuch: laufender Auftrag hat einen Abbrechen-Knopf")
	await btn(JOY_BUTTON_A)
	runner.check(Game.quests.running.size() == had and j.drop.text.begins_with("Wirklich"), "Erster Druck fragt nach: %s" % j.drop.text)
	await btn(JOY_BUTTON_A)
	runner.check(Game.quests.running.size() == had - 1 and main._overlay == null and not get_tree().paused, "Zweiter Druck bricht ab")
	Game.journal.clear()
	while Game.quests.active != null:
		Game.quests.abandon()
	Game.journal.clear()
	await btn(JOY_BUTTON_RIGHT_STICK)
	await btn(JOY_BUTTON_A)
	await btn(JOY_BUTTON_A)
	runner.check(Game.quests.active != null and main._overlay == null, "Annehmen ohne laufenden Auftrag")
	Game.journal.clear()
	while Game.quests.active != null:
		Game.quests.abandon()
	await _columns()
	await btn(JOY_BUTTON_BACK)
	await btn(JOY_BUTTON_RIGHT_STICK)
	runner.check(main._overlay is JournalView and not main.map.visible, "R3 wechselt von der Karte ins Tagebuch")
	await btn(JOY_BUTTON_RIGHT_STICK)
	runner.check(main._overlay == null and not get_tree().paused, "R3 schließt das Tagebuch")
	await axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(180)
	runner.check(t.forward_speed() > 4.0, "RT gibt Gas: %.0f km/h" % t.speed_kmh())
	await axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await axis(JOY_AXIS_LEFT_X, 0.8)
	await wait(20)
	runner.check(t.steer > 0.05, "Stick rechts lenkt nach rechts")
	await axis(JOY_AXIS_LEFT_X, 0.0)
	await axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(360)
	runner.check(t.speed_kmh() < 1.0 and c.gear > 0, "LT bremst bis zum Stand, ohne gleich zurückzusetzen")
	await axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait(10)
	await axis(JOY_AXIS_TRIGGER_LEFT, 0.7)
	await wait(120)
	runner.check(t.forward_speed() < -0.5, "LT erneut gedrückt fährt rückwärts")
	await axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait(20)
	print("   Tempo nach Loslassen: %.1f km/h" % t.speed_kmh())
	Input.action_press("handbrake")
	await wait(240)
	await btn(JOY_BUTTON_DPAD_UP)
	runner.check(c.mode == Drivetrain.Mode.L4, "D-Pad hoch schaltet 4H auf 4L")
	await btn(JOY_BUTTON_DPAD_DOWN)
	runner.check(c.lock == 1, "D-Pad runter sperrt das Mittendifferenzial")
	Input.action_release("handbrake")
	await btn(JOY_BUTTON_DPAD_RIGHT)
	await btn(JOY_BUTTON_RIGHT_SHOULDER)
	runner.check(not c.auto and c.gear == 2, "Manuell: RB schaltet hoch")
	await btn(JOY_BUTTON_DPAD_LEFT)
	runner.check(t.lights, "D-Pad links schaltet das Licht")
	await btn(JOY_BUTTON_Y)
	runner.check(main.cam.mode == 1, "Y wechselt die Kamera")
	# Auf der Seite liegend aufrichten
	t.global_transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), t.global_position + Vector3(0, 1.2, 0))
	t.linear_velocity = Vector3.ZERO
	await wait(400)
	var lying := t.flipped_t > 1.5
	await btn(JOY_BUTTON_A)
	await wait(120)
	runner.check(lying and t.global_basis.y.y > 0.9, "A richtet das umgekippte Auto auf")
	# Reservewarnung und Tagebucheintrag
	t.fuel = 5.0
	await wait(5)
	runner.check(main.hud._fuel_warned, "Reservewarnung kommt")
	Game.quests.abandon()
	runner.check(Game.journal.size() == 1 and Game.journal[0].state == "aborted", "Abbruch steht im Tagebuch")
	Game.quests.start(Game.quests.offers_for(main.world.places[0])[0])
	# Speichern, Hauptmenü, Fortsetzen
	Game.money = 777
	var title := Game.quests.active.title
	var pos := t.global_position
	main.open_pause()
	await wait(3)
	(main._overlay as GameMenu).to_title.emit()
	await wait(10)
	runner.check(not Game.playing and main._overlay is TitleArt, "zurück im Hauptmenü")
	Game.money = 0
	await btn(JOY_BUTTON_A)
	if not Game.playing:
		await main.world_ready
	await wait(60)
	runner.check(Game.money == 777 and Game.quests.active != null and Game.quests.active.title == title and Game.journal.size() == 1 and Game.truck.global_position.distance_to(pos) < 3.0, "Fortsetzen stellt Geld, Auftrag und Position wieder her")
	Game.playing = false
