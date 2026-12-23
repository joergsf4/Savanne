class_name MapView
extends Control
## Übersichtskarte mit Orten, Pisten und Auftragsziel.

var world: WorldGen
var tex: Texture2D


func setup(w: WorldGen) -> void:
	world = w
	tex = w.map_texture()
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_d: float) -> void:
	if visible:
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	var b := e as InputEventMouseButton
	if b != null and b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		Game.tap("map")


func _draw() -> void:
	var f := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.06, 0.03, 0.6))
	var s := minf(size.x, size.y) - 104.0
	var o := (size - Vector2(s, s)) * 0.5 - Vector2(0, 10)
	draw_style_box(UiKit.style(UiKit.PAPER, 10, 0, UiKit.INK), Rect2(o - Vector2(14, 14), Vector2(s + 28, s + 28)))
	draw_texture_rect(tex, Rect2(o, Vector2(s, s)), false)
	var m := func(x: float, z: float) -> Vector2:
		return o + Vector2(x + WorldGen.HALF, z + WorldGen.HALF) / WorldGen.SIZE_M * s
	for r in world.roads:
		var pts := PackedVector2Array()
		for p: Vector2 in r.pts:
			pts.append(m.call(p.x, p.y))
		if pts.size() > 1:
			if r.kind == 0:
				draw_polyline(pts, Color(0.35, 0.17, 0.08), 4.0, true)
				draw_polyline(pts, Color(0.85, 0.52, 0.28), 2.0, true)
			else:
				for i in range(0, pts.size() - 3, 6):
					draw_line(pts[i], pts[i + 3], Color(0.40, 0.22, 0.10), 2.0, true)
	for p in world.places:
		var c: Vector2 = m.call(p.pos.x, p.pos.z)
		var col: Color = {"village": UiKit.ACCENT, "clinic": Color(0.12, 0.50, 0.34), "ranger": Color(0.42, 0.40, 0.16), "garage": Color(0.20, 0.32, 0.50), "fuel": Color(0.72, 0.16, 0.10)}[p.kind]
		if p.kind == "fuel" or p.kind == "garage":
			draw_circle(c, 14, UiKit.INK, true, -1.0, true)
			draw_circle(c, 12, col, true, -1.0, true)
			UiKit.draw_pump(self, c, 7.0, UiKit.PAPER)
		else:
			draw_circle(c, 9, UiKit.INK, true, -1.0, true)
			draw_circle(c, 7, col, true, -1.0, true)
		var tw := f.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string_outline(f, c + Vector2(-tw * 0.5, -18), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, UiKit.PAPER)
		draw_string(f, c + Vector2(-tw * 0.5, -18), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.INK)
	var q := Game.quests
	if q != null and q.active != null:
		var t := q.target_pos()
		if t != Vector3.INF:
			var c: Vector2 = m.call(t.x, t.z)
			var area := float(q.active.step().get("area", 0.0))
			if area > 0.0:
				draw_circle(c, area / WorldGen.SIZE_M * s, Color(1, 0.7, 0.2, 0.35))
			var pulse := 12.0 + 3.0 * sin(Time.get_ticks_msec() * 0.005)
			draw_arc(c, pulse, 0, TAU, 24, Color(0.85, 0.15, 0.05), 3.0, true)
	if Game.truck != null:
		var tp := Game.truck.global_position
		var c: Vector2 = m.call(tp.x, tp.z)
		var d := -Game.truck.global_basis.z
		var a := Vector2(d.x, d.z).normalized()
		var b := a.orthogonal()
		draw_colored_polygon(PackedVector2Array([c + a * 15, c - a * 9 + b * 9, c - a * 9 - b * 9]), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([c + a * 11, c - a * 7 + b * 6, c - a * 7 - b * 6]), Color(0.75, 0.12, 0.06))
	draw_string(f, o + Vector2(-200, s + 34), "Durchgezogen: Piste   Gestrichelt: Fahrspur   Zapfsäule: günstig tanken   " + ("Antippen: Schließen" if Game.touch else "%s Tagebuch   %s Schließen" % [Game.glyph("journal"), Game.glyph("map")]), HORIZONTAL_ALIGNMENT_CENTER, s + 400, 16, UiKit.PAPER)
