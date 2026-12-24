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


## Schlüsselstelle: Wellen für Morast, Punkte für Tiefsand, Dreieck für einen Steilhang
func _trial(c: Vector2, kind: String) -> void:
	var ink := Color(0.24, 0.14, 0.08, 0.9)
	match kind:
		"hill":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 6), c + Vector2(0, -8), c + Vector2(8, 6)]), Color(0.62, 0.40, 0.28))
			draw_polyline(PackedVector2Array([c + Vector2(-8, 6), c + Vector2(0, -8), c + Vector2(8, 6), c + Vector2(-8, 6)]), ink, 1.6, true)
		"mud":
			draw_circle(c, 7.0, Color(0.36, 0.25, 0.15), true, -1.0, true)
			for y: float in [-2.5, 2.0]:
				draw_polyline(PackedVector2Array([c + Vector2(-5, y + 1), c + Vector2(-2, y - 1), c + Vector2(1, y + 1), c + Vector2(4.5, y - 1)]), Color(0.80, 0.66, 0.46), 1.4, true)
		_:
			draw_circle(c, 7.0, Color(0.95, 0.83, 0.56), true, -1.0, true)
			draw_arc(c, 7.0, 0, TAU, 20, ink, 1.2, true)
			for o: Vector2 in [Vector2(-3, -1), Vector2(1, -3), Vector2(3, 1), Vector2(-1, 3)]:
				draw_circle(c + o, 1.1, ink)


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
	for t in world.trials:
		_trial(m.call(t.pos.x, t.pos.z), t.kind)
	var q := Game.quests
	# Suchgebiete unter den Ortsnamen; die genaue Stelle muss man selbst finden
	for run: Quest in (q.running if q != null else ([] as Array[Quest])):
		if q.area_of(run) <= 0.0:
			continue
		var g := q.goal_pos(run)
		var gc: Vector2 = m.call(g.x, g.z)
		var ar := q.area_of(run) / WorldGen.SIZE_M * s
		var lead := run == q.active
		draw_circle(gc, ar, Color(1, 0.7, 0.2, 0.40 if lead else 0.25), true, -1.0, true)
		for i in 12:
			draw_arc(gc, ar, TAU * i / 12.0, TAU * (i + 0.6) / 12.0, 6, Color(0.85, 0.15, 0.05, 1.0 if lead else 0.6), 3.0 if lead else 2.0, true)
	var taken: Array[Rect2] = []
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
		var fs := UiKit.fs(17)
		var tw := f.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# Über dem Ort, sonst darunter oder daneben, damit sich Namen nicht verdecken
		var at := Vector2.ZERO
		for off: Vector2 in [Vector2(-tw * 0.5, -18), Vector2(-tw * 0.5, 16 + fs * 0.8), Vector2(18, fs * 0.35), Vector2(-tw - 18, fs * 0.35), Vector2(-tw * 0.5, -18)]:
			at = c + off
			at.x = clampf(at.x, o.x + 4.0, o.x + s - tw - 4.0)
			var box := Rect2(at - Vector2(0, fs * 0.8), Vector2(tw, fs))
			if taken.all(func(b: Rect2) -> bool: return not b.intersects(box)):
				break
		taken.append(Rect2(at - Vector2(0, fs * 0.8), Vector2(tw, fs)))
		draw_string_outline(f, at, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UiKit.PAPER)
		draw_string(f, at, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.INK)
	for run: Quest in (q.running if q != null else ([] as Array[Quest])):
		var t := q.goal_pos(run)
		if t != Vector3.INF:
			var c: Vector2 = m.call(t.x, t.z)
			if q.area_of(run) > 0.0:
				continue
			var main_goal := run == q.active
			var pulse := 12.0 + 3.0 * sin(Time.get_ticks_msec() * 0.005)
			draw_arc(c, pulse if main_goal else 11.0, 0, TAU, 24, Color(0.85, 0.15, 0.05, 1.0 if main_goal else 0.6), 3.0 if main_goal else 2.0, true)
	if Game.truck != null:
		var tp := Game.truck.global_position
		var c: Vector2 = m.call(tp.x, tp.z)
		var d := -Game.truck.global_basis.z
		var a := Vector2(d.x, d.z).normalized()
		var b := a.orthogonal()
		draw_colored_polygon(PackedVector2Array([c + a * 15, c - a * 9 + b * 9, c - a * 9 - b * 9]), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([c + a * 11, c - a * 7 + b * 6, c - a * 7 - b * 6]), Color(0.75, 0.12, 0.06))
		draw_circle(c + Vector2(0, -32), 19.0, UiKit.PAPER, true, -1.0, true)
		UiKit.draw_car(self, c + Vector2(0, -29), 27.0, Game.truck.kind, UiKit.INK)
	var hint := "Gestrichelt: Fahrspur   Wellen: Morast   Punkte: Tiefsand   Dreieck: Steilhang   " + ("Antippen: Schließen" if Game.touch else "%s Tagebuch   %s Schließen" % [Game.glyph("journal"), Game.glyph("map")])
	draw_string(f, Vector2(20, o.y + s + 34), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 40, UiKit.fit(hint, UiKit.fs(16), size.x - 40), UiKit.PAPER)
