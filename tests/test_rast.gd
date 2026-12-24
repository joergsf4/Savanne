extends Node
## Rasten im Ort, Lichtautomatik und Helligkeit der Nacht.

var runner: Node
var main: Main


func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func press(part: String) -> bool:
	for b: Button in main._overlay.find_children("*", "Button", true, false):
		if b.text.contains(part) and not b.disabled:
			b.pressed.emit()
			return true
	return false


func run() -> void:
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await wait(2)
	Game.new_game(3)
	main.begin({})
	await main.world_ready
	var t := main.truck
	var p: Dictionary = main.world.places[0]
	# Es wird den Abend über nur dunkler, und tief in der Nacht ist es am dunkelsten
	var dc: DayCycle = main.find_children("*", "DayCycle", true, false)[0]
	var last := INF
	var ok := true
	for h: float in [17.8, 18.7, 19.3, 20.0, 23.0]:
		Game.clock = h
		dc.apply()
		var e := dc.sun.light_energy
		ok = ok and e <= last + 0.001
		last = e
	runner.check(ok and last < 0.25, "Der Abend wird stetig dunkler, Mondlicht %.2f" % last)
	Game.clock = 10.0
	await wait(6)
	runner.check(not t.lights, "Am Tag ist das Licht aus")
	var day := Game.day
	main.open_place(p)
	runner.check(press("Bis zur Nacht warten"), "Am Tag kann man auf die Nacht warten")
	await get_tree().create_timer(2.6).timeout
	runner.check(absf(Game.clock - 20.0) < 0.1 and Game.day == day and not get_tree().paused, "Es ist 20 Uhr am selben Tag, das Spiel läuft weiter (%.2f)" % Game.clock)
	runner.check(t.lights and not t.high, "Licht geht nachts von selbst an")
	var e := InputEventAction.new()
	e.action = "lights"
	e.pressed = true
	t._unhandled_input(e)
	runner.check(t.lights and t.high, "Einmal drücken: Fernlicht")
	t._unhandled_input(e)
	runner.check(not t.lights and not t.high, "Noch einmal: Licht aus")
	await wait(6)
	runner.check(not t.lights, "Von Hand ausgeschaltet bleibt es aus")
	# Mit eiliger Medizin an Bord geht es nicht
	var q := Game.quests.factory.make("medicine", p)
	q.time_left = 100.0
	Game.quests.running.append(q)
	main.open_place(p)
	runner.check(not press("Bis zum Morgen warten"), "Mit eiligem Auftrag kein Rasten")
	main._close_overlay()
	Game.quests.running.erase(q)
	main.open_place(p)
	runner.check(press("Bis zum Morgen warten"), "Nachts kann man auf den Morgen warten")
	await get_tree().create_timer(2.6).timeout
	runner.check(absf(Game.clock - 7.0) < 0.1 and Game.day == day + 1, "Es ist 7 Uhr am nächsten Tag (%.2f, Tag %d)" % [Game.clock, Game.day])
	runner.check(not t.lights, "Am Morgen ist das Licht aus")
	# Nach Mitternacht bleibt es derselbe Tag
	Game.clock = 2.0
	main.rest_until(7.0)
	await get_tree().create_timer(2.6).timeout
	runner.check(Game.day == day + 1, "Nach Mitternacht zählt der Tag nicht doppelt")
	Game.playing = false
