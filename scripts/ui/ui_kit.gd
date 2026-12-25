class_name UiKit
extends RefCounted
## Gemeinsames Aussehen aller Fenster.

const INK := Color(0.20, 0.13, 0.08)
const PAPER := Color(0.96, 0.90, 0.77)
const ACCENT := Color(0.80, 0.36, 0.16)
const GREEN := Color(0.30, 0.50, 0.28)
const GOLD := Color(1.0, 0.76, 0.30)


static func style(c: Color, radius := 10, pad := 12, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if border.a > 0.0:
		s.set_border_width_all(3)
		s.border_color = border
	return s


## Schriftgröße für diesen Bildschirm; Überschriften sind schon groß genug.
static func fs(n: int) -> int:
	return roundi(n * Game.text_scale) if n <= 22 else maxi(n, roundi(22 * Game.text_scale))


## Größte Schrift bis n, mit der s in die Breite w passt
static func fit(s: String, n: int, w: float) -> int:
	while n > 11 and ThemeDB.fallback_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x > w:
		n -= 1
	return n


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = fs(20)
	var pad := 11 if Game.touch else 10
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", style(PAPER, 16, 26, INK.lightened(0.2)))
	t.set_stylebox("normal", "Button", style(Color(0.88, 0.79, 0.61), 8, pad))
	t.set_stylebox("hover", "Button", style(Color(0.93, 0.80, 0.55), 8, pad))
	t.set_stylebox("pressed", "Button", style(ACCENT.darkened(0.15), 8, pad))
	t.set_stylebox("focus", "Button", style(Color.TRANSPARENT, 8, pad, ACCENT))
	t.set_stylebox("disabled", "Button", style(Color(0.88, 0.82, 0.70, 0.5), 8, pad))
	for s: String in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(s, "Button", INK)
	t.set_color("font_pressed_color", "Button", PAPER)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.42))
	t.set_stylebox("normal", "LineEdit", style(Color.WHITE, 8, 10))
	t.set_stylebox("focus", "LineEdit", style(Color.TRANSPARENT, 8, 10, ACCENT))
	t.set_color("font_color", "LineEdit", INK)
	return t


static func label(text: String, size := 20, col := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if Game.touch:
		b.mouse_filter = Control.MOUSE_FILTER_PASS      # sonst lässt sich über Knöpfen nicht wischen
	b.pressed.connect(func() -> void:
		Game.sfx("click")
		f.call())
	return b


## Abgedunkelter Hintergrund mit zentriertem Fenster; gibt die Inhaltsspalte zurück.
static func window(root: Control, width: float, dim := 0.45) -> VBoxContainer:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = theme()
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.06, 0.03, dim)
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	root.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	if not Game.touch:
		p.add_child(v)
		return v
	# Kleiner Bildschirm: Was nicht hineinpasst, lässt sich wischen
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 12
	p.add_child(s)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(v)
	var adapt := func() -> void:
		var want := v.get_combined_minimum_size()
		s.custom_minimum_size = Vector2(maxf(width - 52.0, want.x), minf(want.y, root.get_viewport_rect().size.y - 76.0))
	v.minimum_size_changed.connect(adapt)
	v.resized.connect(adapt)
	root.resized.connect(adapt)
	return v


static func focus_first(n: Node) -> bool:
	for c in n.get_children():
		if c is Button and not (c as Button).disabled and (c as Button).visible:
			(c as Button).grab_focus()
			return true
		if focus_first(c):
			return true
	return false


## Knöpfe einer Spalte fest verketten: Hoch und runter bleibt in der Spalte, statt zum nächstgelegenen
## Knopf der Nachbarspalte zu springen. above und below: was darüber und darunter kommt, sonst ist dort Schluss.
static func chain(col: Node, above: Button = null, below: Button = null) -> void:
	var l := col.get_children().filter(func(c: Node) -> bool: return c is Button)
	for i in l.size():
		var up: Button = l[i - 1] if i > 0 else above
		var down: Button = l[i + 1] if i < l.size() - 1 else below
		stay(l[i], up, down)


## Nachbarn eines Knopfs nach oben und unten; ohne Angabe bleibt die Auswahl stehen
static func stay(b: Button, up: Button = null, down: Button = null) -> void:
	b.focus_neighbor_top = b.get_path_to(up if up != null else b)
	b.focus_neighbor_bottom = b.get_path_to(down if down != null else b)


static func dist(m: float) -> String:
	return "%d m" % int(m) if m < 1000.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")


## Zapfsäule, h = halbe Höhe
static func draw_pump(ci: CanvasItem, c: Vector2, h: float, col: Color) -> void:
	var o := c + Vector2(-h * 0.22, 0)
	ci.draw_rect(Rect2(o + Vector2(-h * 0.55, -h), Vector2(h * 1.1, h * 0.28)), col)
	ci.draw_rect(Rect2(o + Vector2(-h * 0.55, -h * 0.74), Vector2(h * 0.22, h * 0.52)), col)
	ci.draw_rect(Rect2(o + Vector2(h * 0.33, -h * 0.74), Vector2(h * 0.22, h * 0.52)), col)
	ci.draw_rect(Rect2(o + Vector2(-h * 0.55, -h * 0.24), Vector2(h * 1.1, h * 1.0)), col)
	ci.draw_rect(Rect2(o + Vector2(-h * 0.75, h * 0.76), Vector2(h * 1.5, h * 0.24)), col)
	ci.draw_polyline(PackedVector2Array([o + Vector2(h * 0.55, 0), o + Vector2(h * 0.82, 0.05 * h), o + Vector2(h * 0.86, h * 0.48), o + Vector2(h * 1.12, h * 0.48), o + Vector2(h * 1.14, -h * 0.42), o + Vector2(h * 0.82, -h * 0.78)]), col, maxf(h * 0.15, 1.2), true)


## Kleines Bild des Fahrzeugs von der Seite
static func draw_car(ci: CanvasItem, c: Vector2, w: float, kind: String, col: Color) -> void:
	# Seitenansicht, Front links; Punkte in Anteilen der Breite
	var body: Array = {
		"gelaende": [-.5, .1, -.5, -.06, -.22, -.08, -.14, -.28, .46, -.28, .5, .1],
		"motorrad": [-.26, -.10, -.12, -.20, .06, -.10, .34, -.12, .36, -.04, .10, .08, -.10, .10],
		"safari": [-.5, .1, -.5, -.05, -.22, -.07, -.2, -.02, .5, -.02, .5, .1],
		"pickup": [-.5, .1, -.5, -.06, -.24, -.08, -.16, -.28, .06, -.28, .08, -.06, .5, -.06, .5, .1],
		"bus": [-.5, .1, -.5, -.08, -.42, -.32, .5, -.32, .5, .1],
		"berge": [-.5, .1, -.5, -.36, -.16, -.36, -.14, -.02, .5, -.02, .5, .1],
	}.get(kind, [])
	var pts := PackedVector2Array()
	for i in range(0, body.size(), 2):
		pts.append(c + Vector2(body[i], body[i + 1]) * w)
	ci.draw_colored_polygon(pts, col)
	var line := maxf(w * 0.05, 1.5)
	match kind:
		"safari":
			ci.draw_line(c + Vector2(-.2, -.30) * w, c + Vector2(.5, -.30) * w, col, line * 1.4, true)
			for x: float in [-.18, .16, .47]:
				ci.draw_line(c + Vector2(x, -.30) * w, c + Vector2(x, 0) * w, col, line, true)
		"berge":
			ci.draw_line(c + Vector2(-.04, 0) * w, c + Vector2(.46, -.36) * w, col, line * 1.5, true)
		"motorrad":
			ci.draw_line(c + Vector2(-.36, .14) * w, c + Vector2(-.2, -.30) * w, col, line, true)
	for x: float in ([-.36, .32] if kind == "motorrad" else [-.30, .30]):
		if kind == "motorrad":
			ci.draw_arc(c + Vector2(x, .14) * w, w * 0.15, 0, TAU, 18, col, line, true)
		else:
			ci.draw_circle(c + Vector2(x, .12) * w, w * (0.14 if kind == "berge" else 0.11), col, true, -1.0, true)


## Stern: golden gefüllt oder nur als blasser Umriss
static func draw_star(ci: CanvasItem, c: Vector2, r: float, full: bool, a := 1.0, off := Color(0.45, 0.36, 0.26, 0.35)) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(c + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(p, Color(0.95, 0.66, 0.12, a) if full else Color(off, off.a * a))
	if full:
		p.append(p[0])
		ci.draw_polyline(p, Color(0.62, 0.36, 0.05, a), 1.4, true)


static func draw_wrench(ci: CanvasItem, c: Vector2, h: float, col: Color) -> void:
	var d := Vector2(0.707, -0.707)
	ci.draw_line(c - d * h * 0.85, c + d * h * 0.35, col, h * 0.36, true)
	ci.draw_arc(c + d * h * 0.62, h * 0.36, -PI * 0.25 + 0.75, TAU - PI * 0.25 - 0.75, 20, col, h * 0.30, true)
