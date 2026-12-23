class_name Gauge
extends Control
## Rundinstrument: Zifferblatt wird einmal gezeichnet, danach dreht sich nur der Zeiger.

const FACE := Color(0.115, 0.085, 0.065)
const PRINT := Color(0.96, 0.90, 0.77)
const LIT := Color(1.0, 0.78, 0.42)
const RED := Color(0.93, 0.27, 0.15)

var r := 90.0
var top := 100.0               ## Skalenende
var from := deg_to_rad(135.0)  ## Winkel bei 0, im Uhrzeigersinn
var sweep := deg_to_rad(270.0)
var majors := 5
var minors := 4                ## Teilstriche je Hauptabschnitt
var labels: Array[String] = []
var red_a := 0.0               ## roter Bereich, Anteile der Skala
var red_b := 0.0
var caption := ""
var caption_y := -0.36
var icon := ""
var value := 0.0:
	set = set_value
var lit := false:
	set(v):
		if v != lit:
			lit = v
			queue_redraw()
var warn := false:
	set(v):
		if v != warn:
			warn = v
			queue_redraw()
var _lines: Array = []         ## [Text, y-Anteil, Größe, Farbe]
var _needle := Control.new()
var _text := Control.new()
var _font: Font


func _init(radius: float) -> void:
	r = radius
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in [_text, _needle]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_text.draw.connect(_draw_text)
	_needle.draw.connect(_draw_needle)
	_font = ThemeDB.fallback_font


func set_value(v: float) -> void:
	value = v
	_needle.rotation = from + sweep * clampf(v / top, -0.01, 1.02)


## Zeilen unter dem Zeiger; neu gezeichnet wird nur bei Änderung.
func set_lines(l: Array) -> void:
	if l != _lines:
		_lines = l
		_text.queue_redraw()


func _center(ci: CanvasItem, p: Vector2, s: String, fs: int, c: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(_font, p + Vector2(-w * 0.5, fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _disc(rad: float, c: Color, off := Vector2.ZERO) -> void:
	draw_circle(off, rad, c, true, -1.0, true)


func _draw() -> void:
	var ink := LIT if lit else PRINT
	for i in 4:
		_disc(r + 7.0 - i * 2.0, Color(0, 0, 0, 0.09), Vector2(0, 4))
	# Messingring mit Lichtkante oben links
	_disc(r, Color(0.36, 0.25, 0.13))
	_disc(r - 1.5, Color(0.72, 0.55, 0.31))
	draw_arc(Vector2.ZERO, r - 3.5, deg_to_rad(185), deg_to_rad(305), 48, Color(1.0, 0.90, 0.66), 3.0, true)
	draw_arc(Vector2.ZERO, r - 3.5, deg_to_rad(15), deg_to_rad(110), 48, Color(0.45, 0.31, 0.16), 3.0, true)
	_disc(r - 6.0, Color(0.05, 0.035, 0.025))
	_disc(r - 8.0, FACE)
	# Zur Mitte hin etwas heller
	for i in 5:
		_disc((r - 8.0) * (0.86 - i * 0.15), Color(1.0, 0.62 if lit else 0.85, 0.30 if lit else 0.65, 0.016 if not lit else 0.030))
	var ro := r - 13.0
	if red_b > red_a:
		draw_arc(Vector2.ZERO, ro - 2.0, from + sweep * red_a, from + sweep * red_b, 32, RED, 4.0, true)
	var n := majors * minors
	for i in n + 1:
		var f := float(i) / n
		var d := Vector2.from_angle(from + sweep * f)
		var big := i % minors == 0
		draw_line(d * ro, d * (ro - (r * 0.11 if big else r * 0.055)), Color(ink, 1.0 if big else 0.6), 2.4 if big else 1.3, true)
		if big and i / minors < labels.size():
			var s := labels[i / minors]
			_center(self, d * (ro - r * 0.235), s, int(maxf(r * 0.155, 13.0) * (1.3 if Game.touch else 1.0)), ink)
	if caption != "" and (not Game.touch or caption == "km/h"):
		_center(self, Vector2(0, r * caption_y), caption, int(maxf(r * 0.12, 11.0) * (1.6 if Game.touch else 1.0)), Color(ink, 0.65))
	var ic := RED.lightened(0.15) if warn else Color(ink, 0.55)
	if icon == "pump":
		UiKit.draw_pump(self, Vector2(0, -r * 0.34), r * 0.25, ic)
	elif icon == "wrench":
		UiKit.draw_wrench(self, Vector2(0, -r * 0.34), r * 0.32, ic)


func _draw_text() -> void:
	for l: Array in _lines:
		_center(_text, Vector2(0, r * float(l[1])), l[0], l[2], l[3])


func _draw_needle() -> void:
	var l := r - 20.0
	var w := maxf(r * 0.034, 2.0)
	var pts := PackedVector2Array([Vector2(-r * 0.17, -w), Vector2(l * 0.8, -w * 0.55), Vector2(l, 0), Vector2(l * 0.8, w * 0.55), Vector2(-r * 0.17, w)])
	_needle.draw_colored_polygon(pts, Color(0.98, 0.42, 0.14))
	pts.append(pts[0])
	_needle.draw_polyline(pts, Color(0.98, 0.42, 0.14), 1.0, true)
	_needle.draw_circle(Vector2.ZERO, r * 0.095, Color(0.62, 0.47, 0.27), true, -1.0, true)
	_needle.draw_circle(Vector2.ZERO, r * 0.070, Color(0.16, 0.12, 0.09), true, -1.0, true)
