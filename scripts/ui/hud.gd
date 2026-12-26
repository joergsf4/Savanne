class_name Hud
extends Control
## Anzeigen während der Fahrt.

var world: WorldGen
var truck: Truck
var cam: ChaseCamera
var quests: QuestManager
var radio: CarRadio
var place_prompt := ""
var push_prompt := ""
var fix_prompt := ""
var fix := 0.0                ## Fortschritt beim Flicken
var zones: Array[Array] = []            ## antippbare Flächen: [Rect2, Aktion]
var _toasts: Array[Dictionary] = []
var _font: Font
var _banner := {}
var _next: Array = []           ## Einblendungen, die noch folgen
var _dash: Dashboard
var _fuel_warned := false
var _step := ""                 ## Auftrag und Schritt, zuletzt groß gezeigt
var _step_t := 0.0             ## so lange bleibt die Auftragstafel ausführlich
var _state_t := 0.0            ## nach einem Schaden den Zustand kurz zeigen
var _state := -1.0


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


## stars: [[geschafft, Text], ...] mit einem Stern vor jeder Zeile
## queue: wartet, bis die vorige Einblendung vorbei ist
func banner(title: String, lines: Array[String], stars: Array = [], queue := false) -> void:
	if queue and not _banner.is_empty():
		_next.append([title, lines, stars])
		return
	_banner = {"title": title, "lines": lines, "stars": stars, "l": 6.5 if stars.is_empty() else 9.0}


## Rat vom Beifahrer: wie eine Meldung, aber auffälliger und länger
func tip(t: String) -> void:
	_toasts = _toasts.filter(func(x: Dictionary) -> bool: return not x.has("tip"))
	_toasts.append({"t": t, "l": 8.0, "tip": true})


func _process(dt: float) -> void:
	for t in _toasts:
		t.l = float(t.l) - dt
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return float(t.l) > 0.0)
	if not _banner.is_empty():
		_banner.l = float(_banner.l) - dt
		if float(_banner.l) <= 0.0:
			_banner = {}
			if not _next.is_empty():
				var b: Array = _next.pop_front()
				banner(b[0], b[1], b[2])
	# Im Cockpit zeigen die echten Instrumente alles, auf dem Handy eine schmale Leiste
	_dash.visible = Game.playing and not Game.touch and (cam == null or not is_instance_valid(cam) or cam.mode != 2)
	_step_t -= dt
	_state_t -= dt
	if is_instance_valid(truck):
		if _state >= 0.0 and truck.condition < _state - 0.5:
			_state_t = 5.0
		if _state < 0.0 or absf(truck.condition - _state) > 0.5:
			_state = truck.condition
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
	if Game.touch:
		_strip()
	else:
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
	_box(Rect2(20, 20, 250, 62))
	UiKit.draw_car(self, Vector2(236, 41), 32.0, truck.kind, Color(1, 1, 1, 0.8))
	_txt(Vector2(34, 46), "Tag %d  %02d:%02d" % [Game.day, h, int((Game.clock - h) * 60.0)], 18)
	_txt(Vector2(34, 72), "%d Münzen" % Game.money, 18, UiKit.GOLD)
	_txt(Vector2(34, 72), "Ansehen %d" % Game.rep, 14, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 222)
	_unzoom()


## Weicht der Antrieb vom Üblichen dieses Fahrzeugs ab?
func _odd_mode() -> bool:
	return truck.dt_train.mode != int(truck.spec.mode)


func _strip_w() -> float:
	var d := truck.dt_train
	return 300.0 if truck.winch.attached or _odd_mode() or d.lock > 0 else 244.0


## Fläche der schmalen Fahranzeige unten in der Mitte, zwischen Lenkrad und Pedalen
func strip_rect() -> Rect2:
	var w := _strip_w() * Game.text_scale
	var h := 44.0 * Game.text_scale
	return Rect2(size.x * 0.5 - w * 0.5, size.y - 14.0 - h, w, h)


## Handy: Tempo, Gang und Tank; alles andere nur, wenn es gerade zählt
func _strip() -> void:
	var r := strip_rect()
	zones.append([r, "tools"])
	_zoom(r.position)
	var w := _strip_w()
	_box(Rect2(0, 0, w, 44), Color(0.13, 0.08, 0.04, 0.55))
	_txt(Vector2(8, 34), str(roundi(truck.speed_kmh())), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 62)
	_txt(Vector2(75, 33), "km/h", 14, Color(1, 1, 1, 0.65))
	var d := truck.dt_train
	_txt(Vector2(112, 31), d.gear_name(), 22, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 24)
	# Was vom Üblichen abweicht
	var chips: Array[String] = []
	if _odd_mode():
		chips.append(d.mode_name())
	if d.lock > 0:
		chips.append(["", "M", "M+H"][d.lock])
	var x := 141.0
	for c in chips:
		_txt(Vector2(x, 28), c, 14, Color(0.65, 0.92, 0.55))
		x += _font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 7.0
	var red := Color(1.0, 0.42, 0.28)
	if truck.winch.attached:
		var t := truck.winch.shown / maxf(truck.winch.max_force(), 1.0)
		_meter(Vector2(204, 10), 84.0, t, red if t > 0.85 else UiKit.GOLD, "")
		_txt(Vector2(204, 36), ("%.1f t  %.0f m" % [truck.winch.shown / 9810.0, truck.winch.length]).replace(".", ","), 14)
	else:
		var f := truck.fuel / truck.tank_size()
		var low := f < Dashboard.LOW_FUEL
		var worn := truck.condition < 60.0 or _state_t > 0.0
		var on := not low or Time.get_ticks_msec() % 1000 < 600
		_meter(Vector2(w - 74.0, 9 if worn else 18), 62.0, f, red if low else UiKit.PAPER, "pump" if on else "")
		if worn:
			_meter(Vector2(w - 74.0, 27), 62.0, truck.condition / 100.0, red if truck.condition < 35.0 else UiKit.PAPER, "wrench")
	_unzoom()


## Kleiner Balken mit Zeichen davor
func _meter(p: Vector2, w: float, v: float, c: Color, icon: String) -> void:
	draw_style_box(UiKit.style(Color(1, 1, 1, 0.2), 4, 0), Rect2(p, Vector2(w, 8)))
	draw_style_box(UiKit.style(c, 4, 0), Rect2(p, Vector2(maxf(w * clampf(v, 0, 1), 5.0), 8)))
	if icon == "pump":
		UiKit.draw_pump(self, p + Vector2(-13, 4), 8.0, c)
	elif icon == "wrench":
		UiKit.draw_wrench(self, p + Vector2(-13, 4), 8.0, c)


func _compass() -> void:
	var w := 300.0 / Game.text_scale if Game.touch else 460.0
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
	for oq in quests.running:
		# Die übrigen Ziele klein, damit man sie auf dem Weg mitnehmen kann
		var op := quests.goal_pos(oq)
		if oq == quests.active or op == Vector3.INF or quests.inside(oq):
			continue
		var od := op - truck.global_position
		var ox := clampf(wrapf(atan2(od.x, -od.z) - head, -PI, PI) / 1.25, -1, 1) * (w * 0.5 - 14)
		draw_circle(o + Vector2(w * 0.5 + ox, 41), 5.0, Color(UiKit.PAPER, 0.85), true, -1.0, true)
	var t := quests.goal_pos(quests.active) if quests.active != null else Vector3.INF
	if t != Vector3.INF and quests.inside(quests.active):
		var iw := _font.get_string_size("Im Suchgebiet", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16.0
		_box(Rect2(-iw * 0.5, 46, iw, 22), Color(0.13, 0.08, 0.04, 0.55))
		_txt(Vector2(-100, 62), "Im Suchgebiet", 15, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 200)
	elif t != Vector3.INF:
		var d := t - truck.global_position
		var a := wrapf(atan2(d.x, -d.z) - head, -PI, PI)
		var x := clampf(a / 1.25, -1, 1) * (w * 0.5 - 14)
		var c := o + Vector2(w * 0.5 + x, 42)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 6), c + Vector2(-8, 6)]), UiKit.GOLD)
		var dist := quests.goal_dist(quests.active)
		if Game.touch:
			var dw := _font.get_string_size(UiKit.dist(dist), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12.0
			_box(Rect2(c + Vector2(-dw * 0.5, 9), Vector2(dw, 20)), Color(0.13, 0.08, 0.04, 0.55))
		_txt(c + Vector2(-50, 24), UiKit.dist(dist), 15, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 100)
	_unzoom()


## Ecke unter der Statustafel
func _corner() -> Vector2:
	return Vector2(20, 18.0 if Game.touch else 34.0 + 62.0 * Game.text_scale)


## Vergrößerung, mit der eine Tafel noch über das Lenkrad und neben den Kompass passt
func _room(at: Vector2, w: float, h: float) -> float:
	return minf(Game.text_scale, minf((size.y - 246.0 - at.y) / h, (size.x * 0.5 - 162.0 - at.x) / w)) if Game.touch else 1.0


func _quest() -> void:
	var q := quests.active
	if q == null or Game.touch and (not _banner.is_empty() or quests.radio != null):
		return
	var w := 340.0 if Game.touch else 400.0
	var at := _corner()
	var o := Vector2.ZERO
	var st := quests.step_text(q)
	var th := _font.get_multiline_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, w - 28, 17).y
	var star := Stars.note(q)
	var extra := (34.0 if not q.cargo.is_empty() else 0.0) + (24.0 if q.time_left >= 0.0 else 0.0) + (22.0 if star != "" else 0.0)
	if Game.touch:
		var key := "%s %d" % [q.title, q.idx]
		if key != _step:
			_step = key
			_step_t = 8.0
		if _step_t <= 0.0:
			_quest_small(q, st, at, w, th)
			return
	var k := _room(at, w, 72.0 + th + extra + _others_h())
	_zoom(at, k)
	_box(Rect2(o, Vector2(w, 72 + th + extra)))
	_txt(o + Vector2(14, 62 + th + extra), "%s     Schritt %d von %d" % ["Antippen: Tagebuch" if Game.touch else Game.glyph("journal") + " Tagebuch", q.idx + 1, q.steps.size()], 14, Color(1, 1, 1, 0.6))
	zones.append([Rect2(at, Vector2(w, 72 + th + extra) * k), "journal"])
	_others(at, w, 72.0 + th + extra, k)
	_txt(o + Vector2(14, 26), q.title, UiKit.fit(q.title, 18, w - 28), UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, w - 28)
	draw_multiline_string(_font, o + Vector2(14, 50), st, HORIZONTAL_ALIGNMENT_LEFT, w - 28, 17)
	var y := 48.0 + th
	if q.time_left >= 0.0:
		var c := Color(1, 0.45, 0.3) if q.time_left < 45.0 else Color.WHITE
		_txt(o + Vector2(14, y + 10), "Zeit abgelaufen, bitte trotzdem helfen" if q.late else "Noch %d:%02d" % [int(q.time_left) / 60, int(q.time_left) % 60], 17, c)
		y += 24.0
	if star != "":
		UiKit.draw_star(self, o + Vector2(22, y + 4), 8.0, Stars.still(q), 1.0, Color(1, 1, 1, 0.3))
		_txt(o + Vector2(36, y + 9), star, UiKit.fit(star, 15, w - 50.0), Color(1, 1, 1, 0.85))
		y += 22.0
	if not q.cargo.is_empty():
		var v: float = q.cargo.q
		_bar(o + Vector2(14, y + 12), w - 28, v, Color(0.55, 0.78, 0.45) if v > 0.6 else Color(0.95, 0.5, 0.25), ("Wohlbefinden: " if q.cargo.people else "Fracht: ") + str(q.cargo.name), quests.cargo_note())
	_unzoom()


func _others_h() -> float:
	return 40.0 * (quests.running.size() - 1)


## Weitere laufende Aufträge, je eine Zeile unter der Tafel; antippen wechselt das Ziel
func _others(at: Vector2, w: float, y: float, k: float) -> void:
	var first := true
	for q in quests.running:
		if q == quests.active:
			continue
		y += 6.0
		_box(Rect2(0, y, w, 34), Color(0.13, 0.08, 0.04, 0.5))
		var right := "im Suchgebiet" if quests.inside(q) else UiKit.dist(quests.goal_dist(q))
		if q.time_left > 0.0:
			right = "%d:%02d" % [int(q.time_left) / 60, int(q.time_left) % 60]
		if first and not Game.touch and not Game.using_pad:
			right += "   [Q]"
		first = false
		var rw := _font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_txt(Vector2(14, y + 23), q.title, UiKit.fit(q.title, 16, w - rw - 40.0), Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT, w - rw - 38.0)
		_txt(Vector2(14, y + 23), right, 15, Color(1, 0.45, 0.3) if q.time_left > 0.0 and q.time_left < 45.0 else UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, w - 28)
		if not q.cargo.is_empty():
			var v: float = q.cargo.q
			draw_rect(Rect2(14, y + 29, (w - 28) * clampf(v, 0, 1), 3), Color(0.55, 0.78, 0.45) if v > 0.6 else Color(0.95, 0.5, 0.25))
		zones.append([Rect2(at + Vector2(0, y) * k, Vector2(w, 34) * k), "next_goal"])
		y += 34.0


## Unterwegs reichen Aufgabe, Restzeit und Frachtbalken
func _quest_small(q: Quest, st: String, at: Vector2, w: float, th: float) -> void:
	var timed := q.time_left >= 0.0
	var h := 18.0 + th + (24.0 if timed else 0.0) + (12.0 if not q.cargo.is_empty() else 0.0)
	var k := _room(at, w, h + _others_h())
	_zoom(at, k)
	_box(Rect2(0, 0, w, h), Color(0.13, 0.08, 0.04, 0.5))
	_others(at, w, h, k)
	draw_multiline_string(_font, Vector2(14, 25), st, HORIZONTAL_ALIGNMENT_LEFT, w - 28, 17)
	var y := 13.0 + th
	if timed:
		_txt(Vector2(14, y + 17), "Zeit abgelaufen" if q.late else "Noch %d:%02d" % [int(q.time_left) / 60, int(q.time_left) % 60], 17, Color(1, 0.45, 0.3) if q.time_left < 45.0 else UiKit.GOLD)
		y += 24.0
	if not q.cargo.is_empty():
		var v: float = q.cargo.q
		draw_rect(Rect2(14, y + 3, w - 28, 6), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(14, y + 3, (w - 28) * clampf(v, 0, 1), 6), Color(0.55, 0.78, 0.45) if v > 0.6 else Color(0.95, 0.5, 0.25))
	zones.append([Rect2(at, Vector2(w, h) * k), "journal"])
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


func _banner_h() -> float:
	return 74.0 + ((_banner.lines as Array).size() + (_banner.stars as Array).size()) * 28.0 * Game.text_scale


func _prompts() -> void:
	var p := ""
	var act := ""
	if truck.flipped_t > 1.5:
		p = ("%s %s aufrichten" % [Game.glyph("interact"), "Motorrad" if truck.bike else "Auto"]).strip_edges()
		act = "interact"
	elif push_prompt != "":
		p = push_prompt
		act = "interact"
	elif quests.prompt != "":
		p = quests.prompt
		act = quests.prompt_action
	elif place_prompt != "":
		p = place_prompt
		act = "interact"
	elif fix_prompt != "":
		p = fix_prompt
		act = "interact"
	elif truck.fuel <= 0.0:
		act = "pause"
		p = "Tank leer: %s Pause, dann abschleppen lassen" % Game.glyph("pause")
	var cy := strip_rect().position.y - 32.0 if Game.touch else size.y - 110.0
	var ts := Game.text_scale
	if p != "":
		# Zwischen Lenkrad und Bremse bleiben
		var fs := UiKit.fit(p, UiKit.fs(22), size.x - (600.0 if Game.touch else 400.0))
		var w := _font.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 44
		var pr := Rect2(size.x * 0.5 - w * 0.5, cy - 30, w, 44)
		if Game.touch and act != "":
			pr = pr.grow(8.0)
			draw_style_box(UiKit.style(Color(UiKit.ACCENT, 0.92), 14, 0, UiKit.PAPER), pr)
			zones.append([pr, act])
		else:
			_box(pr)
		_txt(Vector2(size.x * 0.5 - w * 0.5, cy), p, fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		var done := maxf(quests.hold, fix)
		if done > 0.0:
			draw_rect(Rect2(size.x * 0.5 - w * 0.5 + 8, cy + 6, (w - 16) * clampf(done, 0, 1), 5), UiKit.GOLD)
	var y := cy - 60.0
	if Game.touch:
		# Oben unter dem Kompass, damit das Auto frei bleibt
		y = 112.0 + 22.0 * ts
		if not _banner.is_empty():
			y += _banner_h() + 10.0
		elif radio != null and radio.shown > 0.0:
			y += 76.0 * ts + 10.0
	for i in range(_toasts.size() - 1, -1, -1):
		var t := _toasts[i]
		var a := clampf(float(t.l), 0, 1)
		var tf := UiKit.fit(t.t, UiKit.fs(18), size.x * 0.5 if Game.touch else size.x - 700.0)
		var w := _font.get_string_size(t.t, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x + 32
		var x := size.x * 0.5 - w * 0.5
		if Game.touch and (quests.active != null or quests.radio != null):
			x = maxf(x, size.x * 0.5 - 134.0)      # links steht eine Tafel
		_box(Rect2(x, y - 22 * ts, w, 32 * ts), Color(0.50, 0.26, 0.06, 0.88 * a) if t.has("tip") else Color(0.13, 0.08, 0.04, 0.55 * a))
		_txt(Vector2(x, y), t.t, tf, Color(1, 0.95, 0.85, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		y += 38.0 * ts if Game.touch else -38.0
	if quests.radio != null:
		# Ohne laufenden Auftrag ist links Platz, rechts liegen beim Tippen die Knöpfe
		var at := _corner() if Game.touch else Vector2(size.x - 440, 20)
		var o := Vector2.ZERO
		var th := _font.get_multiline_string_size(quests.radio.get_meta("say", quests.radio.text), HORIZONTAL_ALIGNMENT_LEFT, 392, 17).y
		var k := _room(at, 420.0, 128.0 + th)
		_zoom(at, k)
		_box(Rect2(o, Vector2(420, (128.0 if Game.touch else 96.0) + th)), Color(0.25, 0.12, 0.05, 0.85))
		_txt(o + Vector2(14, 28), "Funkspruch: " + quests.radio.title, UiKit.fit("Funkspruch: " + quests.radio.title, 18, 392), UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 392)
		draw_multiline_string(_font, o + Vector2(14, 54), quests.radio.get_meta("say", quests.radio.text), HORIZONTAL_ALIGNMENT_LEFT, 392, 17)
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
		var bw := 660.0 if Game.touch else 580.0
		var lh := 28.0 * ts
		var h := _banner_h()
		var r := Rect2(size.x * 0.5 - bw * 0.5, 112.0 if Game.touch else size.y * 0.26, bw, h)
		_box(r, Color(0.97, 0.91, 0.78, 0.94 * a))
		_txt(r.position + Vector2(0, 44), _banner.title, 28, Color(UiKit.ACCENT, a), HORIZONTAL_ALIGNMENT_CENTER, bw)
		var won: Array = _banner.stars
		for i in won.size():
			var sy := 78.0 + (lines.size() + i) * lh
			var sf := UiKit.fit(won[i][1], UiKit.fs(18), bw - 120.0)
			var sw := _font.get_string_size(won[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, sf).x
			UiKit.draw_star(self, r.position + Vector2(bw * 0.5 - sw * 0.5 - 16.0, sy - 6.0 * ts), 11.0 * ts, won[i][0], a)
			_txt(r.position + Vector2(bw * 0.5 - sw * 0.5 + 6.0, sy), won[i][1], sf, Color(UiKit.INK, a if won[i][0] else a * 0.55))
		for i in lines.size():
			_txt(r.position + Vector2(16, 78 + i * lh), lines[i], UiKit.fit(lines[i], UiKit.fs(19), bw - 32.0), Color(UiKit.INK, a), HORIZONTAL_ALIGNMENT_CENTER, bw - 32.0)
