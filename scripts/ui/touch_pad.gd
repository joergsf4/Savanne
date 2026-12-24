class_name TouchPad
extends Control
## Bedienung mit den Fingern: links Lenkrad und Hupe, rechts Pedale, oben Pause, Karte und „Auto“.
## „Auto“ klappt die seltenen Schalter auf. Was gerade hilft, erscheint von selbst über den Pedalen.
## Wischen auf der freien Fläche dreht die Kamera, die Hinweistafel des HUD ist antippbar.

const GAP := 8.0
const BTN := 72.0
const WHEEL_R := 98.0
const INK := Color(0.13, 0.08, 0.04, 0.55)
const TOP := [["pause", "map", "tools"]]
const TOOLS := [["lights", "locks", "drive_mode"], ["journal", "radio", "camera"]]
const OPEN_S := 6.0            ## danach klappt die Leiste von selbst zu
const NAMES := {"pause": "Pause", "map": "Karte", "journal": "Buch", "camera": "Kamera", "radio": "Radio", "drive_mode": "Antrieb", "locks": "Sperren", "lights": "Licht", "winch": "Winde", "tools": "Auto", "reel_in": "Einziehen", "reel_out": "Nachgeben", "horn": "Hupe"}

var hud: Hud
var truck: Truck
var cam: ChaseCamera
var steer := 0.0
var gas := 0.0
var brake := 0.0
var open := 0.0               ## Restzeit der aufgeklappten Schalter
var _stuck := 0.0              ## so lange schon Gas ohne Fahrt
var _help := 0.0               ## Restzeit für den Vorschlag beim Feststecken
var _fingers := {}            ## Finger -> Rolle
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func _exit_tree() -> void:
	release_all()


func active() -> bool:
	return Game.touch and Game.playing and not get_tree().paused and is_instance_valid(truck)


func _process(_dt: float) -> void:
	visible = active()
	if not visible:
		release_all()
		return
	if size.x < size.y:
		Game.tap("pause")         # hochkant gehalten: die Seite bittet ums Drehen
		return
	if _fingers.is_empty():
		open = maxf(open - _dt, 0.0)
	_stuck = _stuck + _dt if gas > 0.4 and truck.speed_kmh() < 5.0 else 0.0
	_help = 7.0 if _stuck > 1.5 else maxf(_help - _dt, 0.0)
	steer = move_toward(steer, 0.0, _dt * 5.0) if not "steer" in _fingers.values() else steer
	queue_redraw()


func wheel_pos() -> Vector2:
	return Vector2(148.0, size.y - 132.0)


func pedal(role: String) -> Rect2:
	if role == "throttle":
		return Rect2(size.x - 126.0, size.y - 194.0, 100.0, 170.0)
	return Rect2(size.x - 244.0, size.y - 164.0, 100.0, 140.0)


## Alle gerade sichtbaren Knöpfe mit ihrer Fläche
func buttons() -> Dictionary:
	var d := {"horn": Rect2(268.0, size.y - 98.0, BTN, BTN)}
	var rows: Array = TOP + TOOLS if open > 0.0 else TOP
	var none: Array[String] = []
	if int(truck.spec.locks) == 0:
		none.append("locks")
	if (truck.spec.modes as Array).size() < 2:
		none.append("drive_mode")
	for row in rows.size():
		var x := size.x - 20.0 - BTN
		for id: String in rows[row]:
			if id in none:
				continue
			d[id] = Rect2(x, 18.0 + row * (BTN + GAP), BTN, BTN)
			x -= BTN + GAP
	if open <= 0.0:
		var x := size.x - 26.0 - BTN
		for id in hints():
			d[id] = Rect2(x, size.y - (346.0 if truck.winch.attached else 278.0), BTN, BTN)
			x -= BTN + GAP
	if truck.winch.attached:
		d["reel_in"] = Rect2(size.x - 126.0, size.y - 268.0, 100.0, 60.0)
		d["reel_out"] = Rect2(size.x - 244.0, size.y - 268.0, 100.0, 60.0)
	return d


## Schalter, die im Moment helfen
func hints() -> Array[String]:
	var l: Array[String] = []
	if truck.winch.attached or not truck.winch.candidate.is_empty():
		l.append("winch")
	if _help > 0.0 and not truck.winch.attached and int(truck.spec.locks) > 0:
		if truck.dt_train.mode != Drivetrain.Mode.L4:
			l.append("drive_mode")
		elif truck.dt_train.lock < 2:
			l.append("locks")
	elif Game.quests != null and Game.quests.active != null and Game.quests.active.step().get("t", "") == "skill":
		# Fahrschule: der Schalter, um den es gerade geht
		var s := Game.quests.active.step()
		if s.has("mode") and truck.dt_train.mode != int(s.mode):
			l.append("drive_mode")
		elif s.has("lock") and int(truck.spec.locks) > 0 and (truck.dt_train.lock < int(s.lock) or int(s.lock) == 0 and truck.dt_train.lock > 0):
			l.append("locks")
	if not truck.lights and (Game.clock < 6.0 or Game.clock > 18.5):
		l.append("lights")
	return l


func _role(p: Vector2) -> String:
	var b := buttons()
	if hud != null:
		for z: Array in hud.zones:
			if (z[0] as Rect2).grow(4.0 if z[1] in ["tools", "next_goal", "journal"] else 12.0).has_point(p):
				return z[1]
	for id: String in b:
		if (b[id] as Rect2).grow(GAP * 0.5).has_point(p):
			return id
	for id: String in ["throttle", "brake"]:
		if pedal(id).grow(9.0).has_point(p) or p.y > pedal(id).end.y and absf(p.x - pedal(id).get_center().x) < 59.0:
			return id
	if p.distance_to(wheel_pos()) < WHEEL_R + 55.0 or p.x < 300.0 and p.y > size.y - 200.0:
		return "steer"
	return "look"


func _input(e: InputEvent) -> void:
	if not active():
		return
	var t := e as InputEventScreenTouch
	var d := e as InputEventScreenDrag
	if t != null:
		if t.pressed:
			_down(t.index, t.position)
		else:
			_up(t.index)
		get_viewport().set_input_as_handled()
	elif d != null and _fingers.has(d.index):
		var role: String = _fingers[d.index]
		if role == "look":
			cam.look(d.relative * 0.005)
		else:
			_hold(role, d.position)
		get_viewport().set_input_as_handled()


func _down(i: int, p: Vector2) -> void:
	_up(i)
	var role := _role(p)
	if role in ["steer", "throttle", "brake"] and role in _fingers.values():
		role = "look"
	_fingers[i] = role
	if role in ["steer", "throttle", "brake"]:
		_hold(role, p)
	elif role == "tools":
		open = 0.0 if open > 0.0 else OPEN_S
		if hud != null:
			hud.fade_banner()
		Game.sfx("click")
	elif role != "look":
		Game.act(role, true)
	if open > 0.0:
		open = OPEN_S
	if role == "look":
		open = 0.0


func _up(i: int) -> void:
	if not _fingers.has(i):
		return
	var role: String = _fingers[i]
	_fingers.erase(i)
	match role:
		"steer":
			Input.action_release("steer_left")
			Input.action_release("steer_right")
		"throttle":
			gas = 0.0
			Input.action_release(role)
		"brake":
			brake = 0.0
			Input.action_release(role)
		"look", "tools":
			pass
		_:
			Game.act(role, false)


## Lenkrad: Abstand zur Mitte. Pedale: weiter oben heißt mehr Druck.
func _hold(role: String, p: Vector2) -> void:
	if role == "steer":
		var x := (p.x - wheel_pos().x) / WHEEL_R
		steer = clampf(signf(x) * maxf(absf(x) - 0.08, 0.0) / 0.92, -1.0, 1.0)
		Input.action_press("steer_right", maxf(steer, 0.0))
		Input.action_press("steer_left", maxf(-steer, 0.0))
		return
	var r := pedal(role)
	var v := clampf(lerpf(0.3, 1.0, (r.end.y - 15.0 - p.y) / (r.size.y * 0.7)), 0.3, 1.0)
	if role == "throttle":
		gas = v
	else:
		brake = v
	Input.action_press(role, v)


func release_all() -> void:
	for i: int in _fingers.keys():
		_up(i)
	steer = 0.0
	open = 0.0
	_help = 0.0


func _draw() -> void:
	if not is_instance_valid(truck):
		return
	_draw_wheel()
	_draw_pedal("throttle", "Gas", gas, Color(0.55, 0.80, 0.42))
	_draw_pedal("brake", "Rückwärts" if truck.forward_speed() < -0.3 else "Bremse", brake, Color(0.95, 0.45, 0.28))
	var b := buttons()
	for id: String in b:
		_draw_button(id, b[id])


func _draw_wheel() -> void:
	var c := wheel_pos()
	var k := 1.0 if "steer" in _fingers.values() else 0.65      # in Ruhe zurückhaltend
	draw_circle(c, WHEEL_R + 8.0, Color(INK, 0.32 * k), true, -1.0, true)
	draw_arc(c, WHEEL_R - 9.0, 0, TAU, 64, Color(UiKit.INK, 0.9 * k), 22.0, true)
	draw_arc(c, WHEEL_R - 9.0, 0, TAU, 64, Color(UiKit.PAPER, 0.75 * k), 15.0, true)
	var a := steer * 1.9
	for s: float in [0.0, PI * 0.5, PI]:
		draw_line(c, c + Vector2.from_angle(a + s) * (WHEEL_R - 17.0), Color(UiKit.PAPER, 0.65 * k), 13.0, true)
	draw_circle(c, 25.0, Color(UiKit.ACCENT, 0.9 * k), true, -1.0, true)
	var m := Vector2.from_angle(a - PI * 0.5)
	draw_line(c + m * (WHEEL_R - 17.0), c + m * (WHEEL_R - 1.0), UiKit.ACCENT, 9.0, true)


func _draw_pedal(role: String, text: String, v: float, col: Color) -> void:
	var r := pedal(role)
	draw_style_box(UiKit.style(Color(INK, 0.55 if v > 0.0 else 0.38), 16, 0, Color(UiKit.PAPER, 0.75 if v > 0.0 else 0.5)), r)
	if v > 0.0:
		var h := (r.size.y - 12.0) * v
		draw_style_box(UiKit.style(Color(col, 0.75), 11, 0), Rect2(r.position.x + 6.0, r.end.y - 6.0 - h, r.size.x - 12.0, h))
	for i in 4:
		var y := r.position.y + 28.0 + i * (r.size.y - 84.0) / 3.0
		draw_line(Vector2(r.position.x + 24.0, y), Vector2(r.end.x - 24.0, y), Color(UiKit.PAPER, 0.4), 4.0, true)
	draw_string(_font, Vector2(r.position.x, r.end.y - 16.0), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, UiKit.fit(text, UiKit.fs(18), r.size.x - 10.0), UiKit.PAPER)


func _draw_button(id: String, r: Rect2) -> void:
	var on := id in _fingers.values()
	match id:
		"tools":
			on = on or open > 0.0
		"locks":
			on = on or truck.dt_train.lock > 0
		"lights":
			on = on or truck.lights
		"winch":
			on = on or truck.winch.attached
		"drive_mode":
			on = on or truck.dt_train.mode == Drivetrain.Mode.L4
	draw_style_box(UiKit.style(Color(UiKit.ACCENT, 0.85) if on else INK, 14, 0, Color(UiKit.PAPER, 0.55)), r)
	var c := r.get_center() - Vector2(0, 9)
	var k := UiKit.PAPER
	match id:
		"pause":
			draw_rect(Rect2(c + Vector2(-9, -11), Vector2(6, 22)), k)
			draw_rect(Rect2(c + Vector2(3, -11), Vector2(6, 22)), k)
		"map":
			for i in 3:
				var x := -15.0 + i * 10.0
				var a := 4.0 if i % 2 == 0 else -4.0
				draw_polyline(PackedVector2Array([c + Vector2(x, -8 - a), c + Vector2(x + 10, -8 + a), c + Vector2(x + 10, 8 + a), c + Vector2(x, 8 - a), c + Vector2(x, -8 - a)]), k, 2.2, true)
		"journal":
			draw_rect(Rect2(c + Vector2(-13, -10), Vector2(26, 20)), k, false, 2.4)
			draw_line(c + Vector2(0, -10), c + Vector2(0, 10), k, 2.4)
			for y: float in [-4.0, 2.0]:
				draw_line(c + Vector2(-9, y), c + Vector2(-4, y), k, 1.8)
				draw_line(c + Vector2(4, y), c + Vector2(9, y), k, 1.8)
		"camera":
			draw_rect(Rect2(c + Vector2(-14, -7), Vector2(28, 18)), k, false, 2.4)
			draw_rect(Rect2(c + Vector2(-6, -12), Vector2(12, 5)), k)
			draw_arc(c + Vector2(0, 2), 5.5, 0, TAU, 20, k, 2.4, true)
		"radio":
			draw_rect(Rect2(c + Vector2(-14, -5), Vector2(28, 16)), k, false, 2.4)
			draw_line(c + Vector2(-9, -5), c + Vector2(8, -14), k, 2.2, true)
			draw_arc(c + Vector2(-6, 3), 4.0, 0, TAU, 16, k, 2.0, true)
			draw_line(c + Vector2(3, 3), c + Vector2(10, 3), k, 2.0)
		"lights":
			draw_arc(c + Vector2(2, 0), 10.0, -PI * 0.5, PI * 0.5, 16, k, 2.6, true)
			draw_line(c + Vector2(2, -10), c + Vector2(2, 10), k, 2.6)
			for y: float in [-7.0, 0.0, 7.0]:
				draw_line(c + Vector2(-3, y), c + Vector2(-12, y + 2.0), k, 2.2, true)
		"locks":
			draw_rect(Rect2(c + Vector2(-9, -2), Vector2(18, 13)), k)
			draw_arc(c + Vector2(0, -2), 6.5, PI, TAU, 16, k, 2.8, true)
		"horn":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -4), c + Vector2(8, -11), c + Vector2(8, 11), c + Vector2(-4, 4)]), k)
			draw_rect(Rect2(c + Vector2(-13, -4), Vector2(8, 8)), k)
			for a: float in [6.0, 11.0]:
				draw_arc(c + Vector2(8, 0), a, -0.7, 0.7, 10, k, 2.2, true)
		"winch":
			draw_line(c + Vector2(0, -13), c + Vector2(0, -1), k, 2.6, true)
			draw_arc(c + Vector2(-1, 5), 7.0, -PI * 0.4, PI, 16, k, 3.2, true)
		"drive_mode":
			draw_string(_font, c + Vector2(-26, 8), truck.dt_train.mode_name(), HORIZONTAL_ALIGNMENT_CENTER, 52, 22, k)
		"tools":
			draw_polyline(PackedVector2Array([c + Vector2(-16, 6), c + Vector2(-16, -2), c + Vector2(-8, -3), c + Vector2(-4, -11), c + Vector2(14, -11), c + Vector2(16, -3), c + Vector2(16, 6), c + Vector2(-16, 6)]), k, 2.4, true)
			for x: float in [-9.0, 9.0]:
				draw_circle(c + Vector2(x, 7), 4.5, k, true, -1.0, true)
		"reel_in":
			draw_polyline(PackedVector2Array([c + Vector2(-9, -8), c + Vector2(0, 3), c + Vector2(9, -8)]), k, 3.0, true)
			draw_line(c + Vector2(-10, 8), c + Vector2(10, 8), k, 3.0)
		"reel_out":
			draw_polyline(PackedVector2Array([c + Vector2(-9, 4), c + Vector2(0, -7), c + Vector2(9, 4)]), k, 3.0, true)
	var t: String = NAMES[id]
	if id == "locks" and truck.dt_train.lock > 0:
		t = ["", "Mitte", "M + H"][truck.dt_train.lock]
	draw_string(_font, Vector2(r.position.x, r.end.y - 8.0), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, UiKit.fit(t, UiKit.fs(15), r.size.x - 6.0), k)
