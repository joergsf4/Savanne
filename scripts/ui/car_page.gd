class_name CarPage
extends HBoxContainer
## Fahrzeuge ansehen, kaufen und wechseln. Links die Liste, rechts das drehbare Modell mit Daten.

signal changed
signal back

var shop := false                 ## in der Werkstatt gibt es auch alles zu kaufen
var _kind := ""
var _list := VBoxContainer.new()
var _head := UiKit.label("", 24, UiKit.ACCENT)
var _text := UiKit.label("", 17)
var _facts := UiKit.label("", 16)
var _note := UiKit.label("", 16, UiKit.GREEN)
var _go: Button
var _turn := Node3D.new()
var _cam := Camera3D.new()
var _spin := 0.0                  ## nach dem Drehen von Hand kurz stillhalten


func setup(is_shop: bool) -> void:
	shop = is_shop
	add_theme_constant_override("separation", 26)
	_list.custom_minimum_size.x = 390.0
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 580.0
	v.add_theme_constant_override("separation", 7)
	add_child(v)
	v.add_child(_stage())
	for l: Label in [_head, _text, _facts, _note]:
		l.custom_minimum_size.x = 580.0
		v.add_child(l)
	_go = UiKit.button("", _act)
	_go.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_go.custom_minimum_size.x = 580.0
	v.add_child(_go)
	_fill(Game.truck.kind)


func _stage() -> Control:
	var c := SubViewportContainer.new()
	c.stretch = true
	c.custom_minimum_size = Vector2(580, 220 if Game.touch else 300)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	c.add_child(vp)
	var e := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.80, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.80)
	env.ambient_light_energy = 0.55
	e.environment = env
	vp.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 0.75, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 25.0
	vp.add_child(sun)
	var k := MeshKit.new()
	k.cyl(Vector3(0, -0.3, 0), Vector3(0, 0, 0), 3.9, 3.7, Color(0.70, 0.46, 0.28), 40, Color(0.80, 0.56, 0.35))
	vp.add_child(k.instance())
	vp.add_child(_turn)
	vp.add_child(_cam)
	_cam.fov = 30.0
	c.gui_input.connect(func(ev: InputEvent) -> void:
		var by := 0.0
		if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask != 0:
			by = (ev as InputEventMouseMotion).relative.x
		elif ev is InputEventScreenDrag:
			by = (ev as InputEventScreenDrag).relative.x
		if by != 0.0:
			_turn.rotation.y += by * 0.01
			_spin = 2.5
			c.accept_event())
	return c


func _process(dt: float) -> void:
	var by := Input.get_axis("cam_left", "cam_right")
	if absf(by) > 0.1:
		_turn.rotation.y += by * dt * 2.5
		_spin = 2.5
	_spin -= dt
	if _spin <= 0.0:
		_turn.rotation.y += dt * 0.35


func _fill(focus: String) -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for k in Garage.ORDER:
		var own := Game.cars.has(k)
		if not own and not shop:
			continue
		var s := Garage.spec(k)
		var state := "%d Münzen, ab Ansehen %d" % [s.cost, s.rep]
		if k == Game.truck.kind:
			state = "Damit bist du unterwegs"
			var hurt := Game.truck.damage.list()
			if not hurt.is_empty():
				state += "\nBeschädigt: %s" % ", ".join(hurt)
		elif own:
			var c: Dictionary = Game.cars[k]
			var tank := float(s.tank) + (float(s.tank_up) if Game.has_upgrade("tank") else 0.0)
			state = "Gehört dir. Tank %d l, Zustand %d %%" % [int(c.get("fuel", tank)), int(c.get("condition", 100.0))]
		var b := UiKit.button("%s\n%s" % [s.name, state], show_car.bind(k))
		b.custom_minimum_size.x = 390.0
		b.add_theme_font_size_override("font_size", UiKit.fs(17))
		b.pressed.connect(func() -> void:
			if Game.using_pad and not _go.disabled:
				_go.grab_focus())
		b.focus_entered.connect(show_car.bind(k))
		_list.add_child(b)
		if k == focus:
			b.grab_focus.call_deferred()
		b.set_meta("car", k)
	var z := UiKit.button("Zurück", func() -> void: back.emit())
	_list.add_child(z)
	show_car(focus)


## Was zugleich hineinpasst, in einem Satz
static func facts(k: String) -> String:
	var s := Garage.spec(k)
	var l: Array[String] = []
	if s.share:
		l.append("ein Mitfahrer oder %d kg" % int(s.cargo))
	else:
		l.append("ein Mitfahrer" if int(s.people) == 1 else "%d Mitfahrer" % int(s.people))
		l.append("%d kg Ladung" % int(s.cargo))
	l.append(("Winde %.1f t" % (float(s.winch[0]) / 9810.0)).replace(".", ",") if float(s.winch[0]) > 0.0 else "keine Winde")
	l.append("Anhänger" if (s.hitch as Vector3) != Vector3.INF else "kein Anhänger")
	l.append("Allrad" if (s.modes as Array).size() > 1 else "Heckantrieb")
	l.append("Tank %d l" % int(s.tank))
	return ", ".join(l)


## Wofür es 25 % mehr Lohn gibt
static func plus(k: String) -> String:
	var names := {"medicine": "Medizin", "light": "leichte Lieferungen bis 100 kg", "safari": "Fotosafaris", "delivery": "Lieferungen", "trailer": "Anhänger", "passenger": "Fahrgäste", "winch": "Bergungen", "offroad": "Geländeaufträge"}
	var l: Array = (Garage.spec(k).best as Array).map(func(t: String) -> String: return names[t])
	return "" if l.is_empty() else "25 %% mehr Lohn: %s" % " und ".join(l)


func show_car(k: String) -> void:
	var s := Garage.spec(k)
	_head.text = s.name
	_text.text = "%s\nStark: %s.\nSchwach: %s." % [s.text, s.good, s.bad]
	_facts.text = facts(k)
	_note.text = plus(k)
	_note.visible = _note.text != ""
	var no := ""
	if k == Game.truck.kind:
		no = "Damit bist du unterwegs"
	elif Game.cars.has(k):
		no = Game.quests.why_stay(k)
	elif Game.rep < int(s.rep):
		no = "Ab Ansehen %d, du hast %d" % [s.rep, Game.rep]
	elif Game.money < int(s.cost):
		no = "Kostet %d Münzen, du hast %d" % [s.cost, Game.money]
	_go.disabled = no != ""
	_go.text = no if no != "" else ("Mit diesem Fahrzeug weiterfahren" if Game.cars.has(k) else "Kaufen für %d Münzen" % s.cost)
	UiKit.stay(_go)
	for b in _list.get_children():
		if b.get_meta("car", "") == k:
			_go.focus_neighbor_left = _go.get_path_to(b)
	if k == _kind:
		return
	_kind = k
	for c in _turn.get_children():
		_turn.remove_child(c)
		c.queue_free()
	var m := Garage.model(k)
	m.position.y = s.r
	_turn.add_child(m)
	if s.bike:
		var d := m.rider()
		d.position.y += float(s.r)
		_turn.add_child(d)
	for i in 4:
		if s.bike and i % 2 == 1:
			continue
		var w := VehicleModel.wheel(s.r, s.wheel)
		var side := 0.0 if s.bike else (-1.0 if i % 2 == 0 else 1.0)
		w.position = Vector3(side * float(s.track), s.r, s.axles[i / 2])
		if side > 0.0:
			w.rotation.y = PI
		_turn.add_child(w)
	_turn.rotation.y = 0.65
	var far := {"motorrad": 6.6, "berge": 13.4}.get(k, 11.6) as float
	_cam.position = Vector3(0, far * 0.27, far)
	_cam.look_at_from_position(_cam.position, Vector3(0, far * 0.075, 0))


func _act() -> void:
	if not Game.cars.has(_kind):
		if Game.buy_car(_kind):
			Game.sfx("success")
			Game.toast("%s gekauft" % Garage.spec(_kind).name)
			changed.emit()
			_fill(_kind)
			_go.grab_focus.call_deferred()
		return
	if Game.switch_car(_kind):
		Game.sfx("door")
		Game.save_game()
		changed.emit()
		back.emit()
