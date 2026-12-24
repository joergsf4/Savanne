class_name Logo
extends Control
## Schriftzug des Spiels: groß im Titel, einmal eingeblendet zu Spielbeginn, klein in der Vorführung.

const NAME := "Heart of Africa"
const FONT := preload("res://assets/fonts/BerkshireSwash-Regular.ttf")
const CREAM := Color(1.0, 0.93, 0.76)
const DARK := Color(0.16, 0.07, 0.04)
const IN := 1.0
const HOLD := 2.6
const OUT := 1.1

var lines: Array[String] = ["Heart", "of Africa"]
var intro := false             ## Einblendung über dem Spiel, löst sich danach selbst auf
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	if intro:
		lines = [NAME]
		modulate.a = 0.0
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	if not intro:
		return
	_t += minf(dt, 0.05)            # das erste Bild nach dem Laden dauert länger
	modulate.a = smoothstep(0.0, IN, _t) * (1.0 - smoothstep(IN + HOLD, IN + HOLD + OUT, _t))
	queue_redraw()
	if _t >= IN + HOLD + OUT:
		queue_free()


func _draw() -> void:
	# Größte Schrift, die in Breite und Höhe passt
	var wide := 0.0
	for l in lines:
		wide = maxf(wide, FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x)
	var room := Vector2(size.x * 0.62, size.y * 0.24) if intro else size
	var fs := int(minf(room.x / wide * 100.0, room.y / (lines.size() * 1.02)))
	if fs < 8:
		return
	var mid := Vector2(size.x * 0.5, size.y * (0.30 if intro else 0.5))
	if intro:
		# Kommt langsam näher
		var k := 1.0 + 0.035 * _t / (IN + HOLD + OUT)
		draw_set_transform(mid * (1.0 - k), 0.0, Vector2.ONE * k)
	var y := mid.y - fs * lines.size() * 0.5 + fs * 0.80
	for l in lines:
		var w := FONT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(mid.x - w * 0.5, y)
		draw_string_outline(FONT, p + Vector2(0, fs * 0.045), l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(fs / 7, 4), Color(DARK, 0.30))
		draw_string_outline(FONT, p + Vector2(0, fs * 0.025), l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(fs / 16, 3), Color(DARK, 0.75))
		draw_string(FONT, p, l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CREAM)
		y += fs * 1.02
	if intro:
		# Zwei auslaufende Linien mit einer Akazie dazwischen
		var c := Vector2(mid.x, mid.y + fs * 0.78)
		var r := fs * 0.17
		for s: float in [-1.0, 1.0]:
			var a := c + Vector2(s * r * 1.7, 0)
			var b := c + Vector2(s * wide * fs * 0.0046, 0)
			draw_polygon(PackedVector2Array([a + Vector2(0, -1.6), b, a + Vector2(0, 1.6)]), PackedColorArray([CREAM, Color(CREAM, 0.0), CREAM]))
			draw_line(c + Vector2(0, -r * 0.15), c + Vector2(s * r * 0.55, -r * 0.8), CREAM, r * 0.10, true)
		draw_line(c + Vector2(0, r * 0.35), c + Vector2(0, -r * 0.8), CREAM, r * 0.13, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-1.05, -0.72) * r, c + Vector2(-0.5, -1.1) * r, c + Vector2(0.5, -1.1) * r, c + Vector2(1.05, -0.72) * r]), CREAM)
