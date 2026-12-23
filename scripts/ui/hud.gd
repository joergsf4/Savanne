class_name Hud
extends Control
## Anzeigen während der Fahrt.

var world: WorldGen
var truck: Truck
var cam: ChaseCamera
var quests: QuestManager
var radio: CarRadio
var place_prompt := ""
var zones: Array[Array] = []            ## antippbare Flächen: [Rect2, Aktion]
var _toasts: Array[Dictionary] = []
var _font: Font
var _banner := {}
var _dash: Dashboard
var _fuel_warned := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_dash = Dashboard.new()
	_dash.truck = truck
	add_child(_dash)
	Game.toasted.connect(func(t: String) -> void:
		_toasts.append({"t": t, "l": 4.0})
		if _toasts.size() > 4:
			_toasts.pop_front())


func banner(title: String, lines: Array[String]) -> void:
	_banner = {"title": title, "lines": lines, "l": 6.5}


func _process(dt: float) -> void:
	for t in _toasts:
		t.l = float(t.l) - dt
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return float(t.l) > 0.0)
	if not _banner.is_empty():
		_banner.l = float(_banner.l) - dt
		if float(_banner.l) <= 0.0:
			_banner = {}
	_dash.visible = Game.playing
	# Im Cockpit laufen die echten Instrumente, das HUD macht sich klein
	_dash.pivot_offset = _dash.size
	_dash.scale = Vector2.ONE * (0.66 if cam != null and is_instance_valid(cam) and cam.mode == 2 else 1.0)
	_dash.position = Vector2.ZERO
	if Game.touch:
		# Unten rechts liegen die Pedale, also in die Mitte
		_dash.scale *= 0.65 * Game.text_scale
		_dash.position.x = -(size.x * 0.5 - 235.0 * _dash.scale.x)
	_watch_fuel()
	queue_redraw()


## Hinweis auf die nächste Tankstelle, sobald die Reserve beginnt.
func _watch_fuel() -> void:
	if not Game.playing or not is_instance_valid(truck):
		return
	var f := truck.fuel / truck.tank_size()
	if f > Dashboard.LOW_FUEL + 0.05:
		_fuel_warned = false
	elif f < Dashboard.LOW_FUEL and not _fuel_warned:
		_fuel_warned = true
		var p := world.nearest_fuel(truck.global_position)
		if WorldGen.flat_dist(p.pos, truck.global_position) < 60.0:
			return
		Game.toast("Reserve! Nächste Zapfsäule: %s, %s" % [p.name, UiKit.dist(WorldGen.flat_dist(p.pos, truck.global_position))])


func _box(r: Rect2, c := Color(0.13, 0.08, 0.04, 0.62)) -> void:
	draw_style_box(UiKit.style(c, 10, 0), r)


func _txt(p: Vector2, s: String, size: int, c := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(_font, p, s, align, w, size, c)


func _bar(p: Vector2, w: float, v: float, c: Color, name_: String, right := "") -> void:
	_txt(p + Vector2(0, -5), name_, 14, Color(1, 1, 1, 0.8))
	if right != "":
		_txt(p + Vector2(0, -5), right, 14, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, w)
	draw_rect(Rect2(p, Vector2(w, 8)), Color(1, 1, 1, 0.18))
	draw_rect(Rect2(p, Vector2(w * clampf(v, 0, 1), 8)), c)


func _draw() -> void:
	zones.clear()
	if truck == null or not is_instance_valid(truck) or not Game.playing:
		return
	_status()
	_compass()
	_quest()
	_radio()
	_prompts()


## Tafel ab hier in der Vergrößerung des Bildschirms zeichnen; o ist ihre linke obere Ecke
func _zoom(o: Vector2, k := Game.text_scale) -> void:
	draw_set_transform(o, 0.0, Vector2.ONE * k)


func _unzoom() -> void:
	draw_set_transform(Vector2.ZERO)


func _status() -> void:
	_zoom(Vector2(20, 20) * (1.0 - Game.text_scale))
	var h := int(Game.clock)
	_box(Rect2(20, 20, 210, 62))
	_txt(Vector2(34, 46), "Tag %d  %02d:%02d" % [Game.day, h, int((Game.clock - h) * 60.0)], 18)
	_txt(Vector2(34, 72), "%d Münzen" % Game.money, 18, UiKit.GOLD)
	_txt(Vector2(34, 72), "Ansehen %d" % Game.rep, 14, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 182)
	_unzoom()


func _compass() -> void:
	var w := 340.0 / Game.text_scale if Game.touch else 460.0
	_zoom(Vector2(size.x * 0.5, 20))
	var o := Vector2(-w * 0.5, 0)
	_box(Rect2(o, Vector2(w, 40)))
	var f := -truck.global_basis.z
	var head := atan2(f.x, -f.z)
	for i in 8:
		var a := wrapf(i * PI / 4.0 - head, -PI, PI)
		if absf(a) < 1.25:
			_txt(o + Vector2(w * 0.5 + a / 1.25 * (w * 0.5 - 20) - 20, 27), ["N", "NO", "O", "SO", "S", "SW", "W", "NW"][i], 18 if i % 2 == 0 else 13, Color(1, 1, 1, 0.9 if i % 2 == 0 else 0.55), HORIZONTAL_ALIGNMENT_CENTER, 40)
	draw_line(o + Vector2(w * 0.5, 33), o + Vector2(w * 0.5, 40), Color.WHITE, 2)
	var g: Vector3 = world.nearest_fuel(truck.global_position).pos - truck.global_position
	if truck.fuel < truck.tank_size() * 0.35 and Vector2(g.x, g.z).length() > 40.0:
		var gx := clampf(wrapf(atan2(g.x, -g.z) - head, -PI, PI) / 1.25, -1, 1) * (w * 0.5 - 16)
		var gc := o + Vector2(w * 0.5 + gx, 54)
		var col := Color(1.0, 0.50, 0.32) if truck.fuel < truck.tank_size() * Dashboard.LOW_FUEL else UiKit.PAPER
		draw_circle(gc, 14, Color(0.13, 0.08, 0.04, 0.75), true, -1.0, true)
		UiKit.draw_pump(self, gc, 8.0, col)
		_txt(gc + Vector2(-50, 32), UiKit.dist(Vector2(g.x, g.z).length()), 14, col, HORIZONTAL_ALIGNMENT_CENTER, 100)
	var t := quests.target_pos()
	if t != Vector3.INF:
		var d := t - truck.global_position
		var a := wrapf(atan2(d.x, -d.z) - head, -PI, PI)
		var x := clampf(a / 1.25, -1, 1) * (w * 0.5 - 14)
		var c := o + Vector2(w * 0.5 + x, 42)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 6), c + Vector2(-8, 6)]), UiKit.GOLD)
		var dist := Vector2(d.x, d.z).length()
		_txt(c + Vector2(-50, 24), UiKit.dist(dist), 15, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 100)
	_unzoom()


## Ecke unter der Statustafel
func _corner() -> Vector2:
	return Vector2(20, 34.0 + 62.0 * Game.text_scale)


## Vergrößerung, mit der eine Tafel der Höhe h noch über das Lenkrad passt
func _room(at: Vector2, h: float) -> float:
	return minf(Game.text_scale, (size.y - 246.0 - at.y) / h) if Game.touch else 1.0


func _quest() -> void:
	var q := quests.active
	if q == null or Game.touch and not _banner.is_empty():
		return
	var w := 340.0 if Game.touch else 400.0
	var at := _corner()
	var o := Vector2.ZERO
	var st: String = q.step().get("text", "")
	var th := _font.get_multiline_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, w - 28, 17).y
	var extra := (34.0 if not q.cargo.is_empty() else 0.0) + (24.0 if q.time_left >= 0.0 else 0.0)
	var k := _room(at, 72.0 + th + extra)
	_zoom(at, k)
	_box(Rect2(o, Vector2(w, 72 + th + extra)))
	_txt(o + Vector2(14, 62 + th + extra), "%s     Schritt %d von %d" % ["Antippen: Tagebuch" if Game.touch else Game.glyph("journal") + " Tagebuch", q.idx + 1, q.steps.size()], 14, Color(1, 1, 1, 0.6))
	zones.append([Rect2(at, Vector2(w, 72 + th + extra) * k), "journal"])
	_txt(o + Vector2(14, 26), q.title, 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, w - 28)
	draw_multiline_string(_font, o + Vector2(14, 50), st, HORIZONTAL_ALIGNMENT_LEFT, w - 28, 17)
	var y := 48.0 + th
	if q.time_left >= 0.0:
		var c := Color(1, 0.45, 0.3) if q.time_left < 45.0 else Color.WHITE
		_txt(o + Vector2(14, y + 10), "Zeit abgelaufen, bitte trotzdem helfen" if q.late else "Noch %d:%02d" % [int(q.time_left) / 60, int(q.time_left) % 60], 17, c)
		y += 24.0
	if not q.cargo.is_empty():
		var v: float = q.cargo.q
		_bar(o + Vector2(14, y + 12), w - 28, v, Color(0.55, 0.78, 0.45) if v > 0.6 else Color(0.95, 0.5, 0.25), ("Wohlbefinden: " if q.cargo.people else "Fracht: ") + str(q.cargo.name), "sanfter fahren!" if truck.shake > float(q.cargo.limit) else "%d %%" % int(v * 100))
	_unzoom()


## Sender und Titel, eingeblendet nach dem Umschalten
func _radio() -> void:
	if radio == null or radio.shown <= 0.0:
		return
	var a := clampf(radio.shown, 0.0, 1.0)
	var o := Vector2.ZERO
	_zoom(Vector2(size.x * 0.5 - 180.0 * Game.text_scale, 112) if Game.touch else Vector2(20, size.y - 96))
	_box(Rect2(o, Vector2(360, 76)), Color(0.13, 0.08, 0.04, 0.66 * a))
	if radio.state == CarRadio.OFF:
		_txt(o + Vector2(16, 45), "Radio aus", 18, Color(1, 1, 1, a))
		_unzoom()
		return
	_txt(o + Vector2(14, 29), "%.1f" % radio.dial, 20, Color(UiKit.GOLD, a))
	_txt(o + Vector2(72, 29), radio.station() if radio.state != CarRadio.TUNING else "", 18, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_LEFT, 274)
	_txt(o + Vector2(14, 49), radio.info(), 14, Color(1, 1, 1, 0.8 * a), HORIZONTAL_ALIGNMENT_LEFT, 332)
	_txt(o + Vector2(14, 67), "%s nächster Sender, halten: aus" % Game.glyph("radio"), 14 if Game.touch else 12, Color(1, 1, 1, 0.5 * a))
	_unzoom()


## Der Schritt ist erledigt, die Tafel dazu soll nicht stehen bleiben
func fade_banner() -> void:
	if not _banner.is_empty():
		_banner["l"] = minf(float(_banner.l), 0.4)


func _prompts() -> void:
	var p := ""
	var act := ""
	if truck.flipped_t > 1.5:
		p = ("%s Auto aufrichten" % Game.glyph("interact")).strip_edges()
		act = "interact"
	elif quests.prompt != "":
		p = quests.prompt
		act = quests.prompt_action
	elif place_prompt != "":
		p = place_prompt
		act = "interact"
	elif truck.fuel <= 0.0:
		act = "pause"
		p = "Tank leer: %s Pause, dann abschleppen lassen" % Game.glyph("pause")
	var cy := size.y - (225.0 * 0.65 * Game.text_scale + 34.0 if Game.touch else 110.0)
	var ts := Game.text_scale
	if p != "":
		var fs := UiKit.fit(p, UiKit.fs(22), size.x - 400.0)
		var w := _font.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 44
		var pr := Rect2(size.x * 0.5 - w * 0.5, cy - 30, w, 44)
		if Game.touch and act != "":
			pr = pr.grow(8.0)
			draw_style_box(UiKit.style(Color(UiKit.ACCENT, 0.92), 14, 0, UiKit.PAPER), pr)
			zones.append([pr, act])
		else:
			_box(pr)
		_txt(Vector2(size.x * 0.5 - w * 0.5, cy), p, fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		if quests.hold > 0.0:
			draw_rect(Rect2(size.x * 0.5 - w * 0.5 + 8, cy + 6, (w - 16) * clampf(quests.hold, 0, 1), 5), UiKit.GOLD)
	var y := cy - 60.0 - 8.0 * (ts - 1.0)
	for i in range(_toasts.size() - 1, -1, -1):
		var t := _toasts[i]
		var a := clampf(float(t.l), 0, 1)
		var w := _font.get_string_size(t.t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs(18)).x + 32
		_box(Rect2(size.x * 0.5 - w * 0.5, y - 22 * ts, w, 32 * ts), Color(0.13, 0.08, 0.04, 0.55 * a))
		_txt(Vector2(size.x * 0.5 - w * 0.5, y), t.t, UiKit.fs(18), Color(1, 0.95, 0.85, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		y -= 38.0 * ts
	if quests.radio != null:
		# Ohne laufenden Auftrag ist links Platz, rechts liegen beim Tippen die Knöpfe
		var at := _corner() if Game.touch else Vector2(size.x - 440, 20)
		var o := Vector2.ZERO
		var th := _font.get_multiline_string_size(quests.radio.text, HORIZONTAL_ALIGNMENT_LEFT, 392, 17).y
		var k := _room(at, 128.0 + th)
		_zoom(at, k)
		_box(Rect2(o, Vector2(420, (128.0 if Game.touch else 96.0) + th)), Color(0.25, 0.12, 0.05, 0.85))
		_txt(o + Vector2(14, 28), "Funkspruch: " + quests.radio.title, 18, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 392)
		draw_multiline_string(_font, o + Vector2(14, 54), quests.radio.text, HORIZONTAL_ALIGNMENT_LEFT, 392, 17)
		if Game.touch:
			for b: Array in [[14.0, "Annehmen", "interact", UiKit.ACCENT], [160.0, "Ablehnen", "decline", Color(1, 1, 1, 0.16)]]:
				var r := Rect2(o + Vector2(b[0], 66 + th), Vector2(134, 48))
				draw_style_box(UiKit.style(b[3], 12, 0, UiKit.PAPER), r)
				_txt(r.position + Vector2(0, 31), b[1], 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 134)
				zones.append([Rect2(at + r.position * k, r.size * k), b[2]])
			_txt(o + Vector2(306, 97 + th), "%d Münzen" % quests.radio.reward, 17)
		else:
			_txt(o + Vector2(14, 78 + th), "%s Annehmen   %s Ablehnen   %d Münzen" % [Game.glyph("interact"), Game.glyph("decline"), quests.radio.reward], 17)
		_unzoom()
	if not _banner.is_empty():
		var a := clampf(float(_banner.l), 0, 1)
		var lines: Array = _banner.lines
		var bw := 720.0 if Game.touch else 580.0
		var lh := 28.0 * ts
		var h := 74.0 + lines.size() * lh
		var r := Rect2(size.x * 0.5 - bw * 0.5, minf(size.y * 0.26, cy - 46.0 - h) if Game.touch else size.y * 0.26, bw, h)
		_box(r, Color(0.97, 0.91, 0.78, 0.94 * a))
		_txt(r.position + Vector2(0, 44), _banner.title, 28, Color(UiKit.ACCENT, a), HORIZONTAL_ALIGNMENT_CENTER, bw)
		for i in lines.size():
			_txt(r.position + Vector2(16, 78 + i * lh), lines[i], UiKit.fit(lines[i], UiKit.fs(19), bw - 32.0), Color(UiKit.INK, a), HORIZONTAL_ALIGNMENT_CENTER, bw - 32.0)
