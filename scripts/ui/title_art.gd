class_name TitleArt
extends Control
## Gezeichneter Titelhintergrund: Abendhimmel, Hügel, Akazien.

var wait := false:            ## Hinweis, solange die Vorführwelt entsteht
	set(v):
		if v != wait:
			wait = v
			_note.visible = v
var _note := UiKit.label("Die Savanne erwacht ...", 26, Color(1.0, 0.93, 0.80))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.visible = false
	add_child(_note)
	_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 60)
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([Color(0.36, 0.30, 0.50), Color(0.36, 0.30, 0.50), Color(1.0, 0.62, 0.32), Color(1.0, 0.62, 0.32)]))
	draw_circle(Vector2(w * 0.27, h * 0.62), h * 0.09, Color(1.0, 0.90, 0.62))
	var n := FastNoiseLite.new()
	n.seed = 4
	for k in 3:
		var c := Color(0.72, 0.38, 0.24).lerp(Color(0.20, 0.11, 0.08), k / 2.0)
		var base := h * (0.66 + 0.12 * k)
		var step := w / 24.0
		for i in 24:
			var y0 := base + n.get_noise_2d(i * 14.0, k * 200.0) * h * 0.10
			var y1 := base + n.get_noise_2d((i + 1) * 14.0, k * 200.0) * h * 0.10
			draw_colored_polygon(PackedVector2Array([Vector2(i * step, y0), Vector2((i + 1) * step + 1, y1), Vector2((i + 1) * step + 1, h), Vector2(i * step, h)]), c)
		for t: float in [0.08 + k * 0.05, 0.22 - k * 0.03, 0.90 - k * 0.04]:
			var i := t * 24.0
			var p := Vector2(t * w, base + n.get_noise_2d(i * 14.0, k * 200.0) * h * 0.10)
			var s := h * (0.05 + 0.045 * k)
			draw_line(p + Vector2(0, 8), p - Vector2(0, s), c, s * 0.10)
			for b: Vector2 in [Vector2(-0.7, -1.35), Vector2(0.7, -1.3), Vector2(0.0, -1.55)]:
				draw_line(p - Vector2(0, s * 0.8), p + b * s, c, s * 0.06)
				draw_colored_polygon(PackedVector2Array([p + (b + Vector2(-0.95, 0.05)) * s, p + (b + Vector2(-0.4, -0.25)) * s, p + (b + Vector2(0.45, -0.24)) * s, p + (b + Vector2(0.95, 0.05)) * s]), c)
