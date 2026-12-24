extends Node
## Ablauf nur mit simulierten Fingern auf einem iPhone-Bildschirm: Menü, Fahren, Karte, Auftrag, Winde.
## Nicht headless mit Ordner als Argument: legt dort Bilder ab.

var runner: Node
var main: Main
var dir := ""


func wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func finger(p: Vector2, on: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_viewport().get_final_transform() * p
	e.pressed = on
	Input.parse_input_event(e)


func drag(p: Vector2, i := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_final_transform() * p
	e.relative = Vector2(60, 0)
	Input.parse_input_event(e)
	await wait(3)


func tap(p: Vector2) -> void:
	finger(p, true)
	await wait(4)
	finger(p, false)
	await wait(4)


func button(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(text):
			return b
	return null


func press(root: Node, text: String) -> void:
	var b := button(root, text)
	runner.check(b != null, "Knopf „%s“ ist da" % text)
	if b != null:
		await tap(b.get_global_rect().get_center())


func tools(pad: TouchPad) -> void:
	if pad.open <= 0.0:
		await tap((pad.buttons()["tools"] as Rect2).get_center())
	runner.check(pad.open > 0.0, "„Auto“ klappt die Schalter auf")


## Knöpfe, Pedale, Lenkrad, Anzeige und Tafeln dürfen sich nicht überdecken
func clear(pad: TouchPad) -> bool:
	var l := {"gas": pad.pedal("throttle"), "bremse": pad.pedal("brake"), "rad": Rect2(pad.wheel_pos(), Vector2.ZERO).grow(TouchPad.WHEEL_R + 8.0), "kompass": Rect2(pad.size.x * 0.5 - 150.0, 20.0, 300.0, 80.0)}
	l.merge(pad.buttons())
	for z: Array in main.hud.zones:
		l["tafel " + str(z[1])] = z[0]
	var k := l.keys()
	var ok := true
	for i in k.size():
		if not pad.get_rect().encloses(l[k[i]]):
			print("   ragt heraus: ", k[i], l[k[i]])
			ok = false
		for j in i:
			if (l[k[i]] as Rect2).intersects(l[k[j]]):
				print("   überlappt: ", k[i], l[k[i]], " ", k[j], l[k[j]])
				ok = false
	return ok


func shot(n: String) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])


func fits(root: Node) -> bool:
	for p in root.find_children("*", "PanelContainer", true, false):
		if not get_viewport().get_visible_rect().encloses((p as Control).get_global_rect()):
			print("   ragt heraus: ", (p as Control).get_global_rect(), " in ", get_viewport().get_visible_rect())
			return false
	return true


func run() -> void:
	Game.auto_test = false
	Game.touch = true
	Game.small = true
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		dir = a[1]
	var px := Vector2i(1704, 786)
	if a.size() > 2:
		px = Vector2i(int(a[2].get_slice("x", 0)), int(a[2].get_slice("x", 1)))
	get_window().size = px
	await wait(3)
	get_window().size_changed.disconnect(Game.fit)
	Game.fit(Vector2(px), 2.0)
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	await wait(10)
	print("   Fläche: ", get_viewport().get_visible_rect().size, "  Faktor ", get_window().content_scale_factor, "  Fenster ", get_window().size)
	runner.check(fits(main._menu), "Hauptmenü passt")
	var pt := px.y / 2.0 / get_viewport().get_visible_rect().size.y
	runner.check(UiKit.fs(14) * pt > 10.5 and UiKit.fs(18) * pt > 13.5, "Schrift ist groß genug: Nebentext %.1f, Fließtext %.1f Punkte" % [UiKit.fs(14) * pt, UiKit.fs(18) * pt])
	await shot("menu")
	main._menu._seed.text = "3"
	await press(main._menu, "Neues Spiel")
	if not Game.playing:
		await main.world_ready
	await wait(30)
	var pad: TouchPad = main.hud.find_children("*", "TouchPad", true, false)[0]
	var t := main.truck
	runner.check(pad.visible, "Fingerbedienung ist sichtbar")
	await shot("start")
	var hz := main.hud.zones.filter(func(z: Array) -> bool: return z[1] == "interact")
	runner.check(hz.size() == 1, "Hinweistafel ist antippbar")
	await tap((hz[0][0] as Rect2).get_center())
	runner.check(main._overlay is PlaceMenu, "Tafel öffnet das Schwarze Brett")
	runner.check(fits(main._overlay), "Ortsfenster passt")
	await shot("ort")
	var sc := main._overlay.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	print("   Ortsfenster: Inhalt %.0f, sichtbar %.0f" % [(sc.get_child(0) as Control).size.y, sc.size.y])
	var qb := main._overlay.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.contains("Lohn bis"))[0] as Button
	await tap(qb.get_global_rect().get_center())
	runner.check(Game.quests.active != null and not get_tree().paused, "Auftrag antippen nimmt ihn an")
	await wait(5)
	await shot("auftrag")
	runner.check(pad.buttons().size() <= 4, "Beim Fahren sind höchstens vier Knöpfe zu sehen (%d)" % pad.buttons().size())
	runner.check(clear(pad), "Nichts überlappt")
	for id: String in ["map", "journal", "pause"]:
		if id == "journal":
			await tools(pad)
			await shot("schalter")
			runner.check(clear(pad), "Aufgeklappt überlappt nichts")
		await tap((pad.buttons()[id] as Rect2).get_center())
		await wait(4)
		runner.check(get_tree().paused and not pad.visible, "Knopf %s öffnet und hält an" % id)
		await shot(id)
		if id == "map":
			await tap(get_viewport().get_visible_rect().size * 0.5)
		else:
			runner.check(fits(main._overlay), "Fenster %s passt" % id)
			if id == "pause":
				await press(main._overlay, "Steuerung")
				runner.check(fits(main._overlay), "Hilfe passt")
				await shot("hilfe")
				var h := main._overlay.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
				h.scroll_vertical = 9999
				await wait(3)
				await press(main._overlay, "Zurück")
				await wait(3)
			await press(main._overlay, "Schließen" if id == "journal" else "Weiterfahren")
		runner.check(not get_tree().paused, "%s schließt wieder" % id)
	await wait(3)
	var gas := pad.pedal("throttle")
	finger(Vector2(gas.get_center().x, gas.position.y + 5.0), true, 7)
	await wait(180)
	runner.check(t.forward_speed() > 4.0, "Gaspedal fährt: %.0f km/h" % t.speed_kmh())
	finger(pad.wheel_pos() + Vector2(20, 0), true, 1234567)
	await wait(2)
	await drag(pad.wheel_pos() + Vector2(80, 10), 1234567)
	await wait(20)
	runner.check(t.steer > 0.05, "Lenkrad nach rechts lenkt nach rechts, Gas bleibt (%.2f)" % t.in_gas)
	await shot("fahrt")
	finger(Vector2(700, 300), true, 3)
	var yaw := main.cam._yaw
	await drag(Vector2(760, 300), 3)
	runner.check(main.cam._yaw < yaw, "Wischen dreht die Kamera")
	for i: int in [7, 1234567, 3]:
		finger(Vector2.ZERO, false, i)
	await wait(3)
	runner.check(t.in_gas == 0.0 and Input.get_action_strength("steer_right") == 0.0, "Loslassen gibt alles frei")
	var br := pad.pedal("brake")
	finger(br.get_center(), true, 7)
	await wait(400)
	runner.check(t.speed_kmh() < 1.0, "Bremse hält an")
	finger(br.get_center(), false, 7)
	await wait(10)
	finger(br.get_center(), true, 7)
	await wait(150)
	runner.check(t.forward_speed() < -0.5, "Erneut bremsen fährt rückwärts")
	await tap((pad.buttons()["pause"] as Rect2).get_center())
	await wait(3)
	runner.check(get_tree().paused and Input.get_action_strength("brake") == 0.0, "Pause lässt die Pedale los")
	finger(br.get_center(), false, 7)
	await press(main._overlay, "Weiterfahren")
	await wait(240)
	runner.check(not pad.buttons().has("drive_mode"), "Schalter sind zugeklappt")
	await tools(pad)
	var m := t.dt_train.mode
	await tap((pad.buttons()["drive_mode"] as Rect2).get_center())
	runner.check(t.dt_train.mode != m, "Antrieb schaltet um")
	await tap((pad.buttons()["lights"] as Rect2).get_center())
	runner.check(t.lights, "Licht geht an")
	await tap((pad.buttons()["camera"] as Rect2).get_center())
	runner.check(main.cam.mode == 1, "Kamera wechselt")
	await tap((pad.buttons()["camera"] as Rect2).get_center())
	await wait(5)
	await shot("cockpit")
	await tap((pad.buttons()["camera"] as Rect2).get_center())
	# Volle Auftragstafel
	var q := Game.quests.active
	var old := [q.cargo, q.time_left]
	q.cargo = {"q": 0.8, "name": "Impfstoff", "people": false, "limit": 9.0}
	q.time_left = 100.0
	await wait(4)
	var jz := main.hud.zones.filter(func(z: Array) -> bool: return z[1] == "journal")
	runner.check(jz.size() == 1 and (jz[0][0] as Rect2).end.y < pad.wheel_pos().y - TouchPad.WHEEL_R - 12.0, "Volle Auftragstafel lässt das Lenkrad frei")
	await shot("klein")
	main.hud._step = ""
	await wait(4)
	await shot("tafel")
	q.cargo = old[0]
	q.time_left = old[1]
	# Vorschläge erscheinen von selbst
	pad.open = 0.0
	t.lights = false
	var clock := Game.clock
	Game.clock = 20.0
	await wait(6)
	runner.check(t.lights, "In der Dunkelheit geht das Licht von selbst an")
	t.lights = false
	t.fuel = 6.0
	t.condition = 30.0
	pad._help = 5.0
	t.dt_train.mode = Drivetrain.Mode.H4
	await wait(4)
	runner.check(pad.buttons().has("lights") and pad.buttons().has("drive_mode"), "Nachts und beim Feststecken erscheinen Licht und Antrieb")
	runner.check(clear(pad), "Vorschläge überlappen nichts")
	await shot("vorschlag")
	await tap((pad.buttons()["lights"] as Rect2).get_center())
	runner.check(t.lights and not pad.buttons().has("lights"), "Licht an, Vorschlag verschwindet")
	Game.clock = clock
	t.fuel = t.tank_size()
	t.condition = 100.0
	pad._help = 0.0
	# Winde
	t.winch.attach({"body": null, "pos": t.winch.origin() - t.global_basis.z * 12.0 + Vector3.UP * 0.3, "name": "Test"})
	await wait(5)
	var len := t.winch.length
	finger((pad.buttons()["reel_in"] as Rect2).get_center(), true, 2)
	await wait(60)
	await shot("winde")
	runner.check(t.winch.length < len - 0.2, "Einziehen halten zieht das Seil ein")
	finger(Vector2.ZERO, false, 2)
	await tap((pad.buttons()["winch"] as Rect2).get_center())
	runner.check(not t.winch.attached, "Winde löst sich")
	# Funkspruch
	Game.quests.abandon()
	Game.quests.radio = Game.quests.offers_for(main.world.places[0])[0]
	Game.quests.radio_t = 18.0
	await wait(5)
	await shot("funk")
	var no := main.hud.zones.filter(func(z: Array) -> bool: return z[1] == "decline")
	runner.check(no.size() == 1, "Funkspruch hat Knöpfe")
	if no.size() == 1:
		await tap((no[0][0] as Rect2).get_center())
	runner.check(Game.quests.radio == null and Game.quests.active == null, "Ablehnen lehnt ab")
	Game.act("handbrake", true)
	await wait(2)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_H
	k.pressed = true
	Input.parse_input_event(k)
	await wait(3)
	runner.check(not Game.touch and not pad.visible and get_window().content_scale_factor == 1.0, "Taste blendet die Fingerbedienung aus")
