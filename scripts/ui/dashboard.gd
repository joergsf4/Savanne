class_name Dashboard
extends Control
## Armaturen unten rechts: Tacho, Drehzahl, Tank, Zustand, Seilzug und Kontrollleuchten.

const LOW_FUEL := 0.18
const CREAM := Color(0.96, 0.90, 0.77)

var truck: Truck
var speed := Gauge.new(98.0)
var rev := Gauge.new(76.0)
var fuel := Gauge.new(60.0)
var state := Gauge.new(44.0)
var rope := Gauge.new(50.0)
var _lamps := Control.new()
var _lamp_state: Array = []
var _font: Font
var _touch := false            ## kleine Anzeige: nur die wichtigen Zahlen, dafür groß


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	speed.top = 140.0
	speed.majors = 7
	speed.labels = ["0", "20", "40", "60", "80", "100", "120", "140"]
	speed.caption = "km/h"
	rev.top = 5000.0
	rev.majors = 5
	rev.labels = ["0", "1", "2", "3", "4", "5"]
	rev.red_a = 0.8
	rev.red_b = 1.0
	rev.caption = "x1000/min"
	for g: Gauge in [fuel, state, rope]:
		g.from = deg_to_rad(195.0)
		g.sweep = deg_to_rad(150.0)
	fuel.top = 1.0
	fuel.majors = 2
	fuel.labels = ["E", "", "F"]
	fuel.red_b = LOW_FUEL
	fuel.icon = "pump"
	state.majors = 2
	state.minors = 2
	state.red_b = 0.35
	state.icon = "wrench"
	rope.top = 5.0
	rope.majors = 5
	rope.minors = 2
	rope.caption = "Seilzug"
	rope.caption_y = -0.30
	for g: Gauge in [state, fuel, rope, rev, speed]:
		add_child(g)
		g.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_at(speed, Vector2(-118, -118))
	_at(rev, Vector2(-287, -96))
	_at(state, Vector2(-419, -64))
	_at(fuel, Vector2(-419, -174))
	_at(rope, Vector2(-530, -70))
	add_child(_lamps)
	_lamps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lamps.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_at(_lamps, Vector2(-278, -194))
	_lamps.draw.connect(_draw_lamps)
	_update(1.0)


func _at(c: Control, p: Vector2) -> void:
	c.offset_left = p.x
	c.offset_top = p.y
	c.offset_right = p.x
	c.offset_bottom = p.y


func _process(dt: float) -> void:
	if truck == null or not is_instance_valid(truck):
		return
	_update(1.0 - exp(-dt * 12.0))


func _update(k: float) -> void:
	if truck == null:
		return
	if _touch != Game.touch:
		_touch = Game.touch
		_lamps.visible = not _touch      # zeigen dort schon die Knöpfe
		for g: Gauge in [speed, rev, fuel, state, rope]:
			g.queue_redraw()
	var d := truck.dt_train
	var v := absf(truck.forward_speed()) * 3.6
	speed.value = lerpf(speed.value, v, k)
	speed.set_lines([[str(int(round(v))), 0.46, 46, CREAM]] if _touch else [[str(int(round(v))), 0.40, 32, CREAM], ["%06d km" % int(truck.odometer / 1000.0), 0.70, 13, Color(CREAM, 0.7)]])
	rev.value = lerpf(rev.value, d.rpm() if d.running else 0.0, k)
	rev.set_lines([[d.gear_name(), 0.44, 44, UiKit.GOLD]] if _touch else [[d.gear_name(), 0.40, 32, UiKit.GOLD], ["Auto" if d.auto else "Hand", 0.72, 13, Color(CREAM, 0.75)]])
	var f := truck.fuel / truck.tank_size()
	var low := f < LOW_FUEL
	fuel.value = lerpf(fuel.value, f, k * 0.4 if k < 1.0 else 1.0)
	fuel.warn = low and (truck.fuel <= 0.0 or Time.get_ticks_msec() % 1000 < 600)
	fuel.set_lines([["%d l" % int(ceilf(truck.fuel)), 0.46, 25, Gauge.RED.lightened(0.25) if low else CREAM]] if _touch else [["%d l" % int(ceilf(truck.fuel)), 0.36, 17, Gauge.RED.lightened(0.25) if low else CREAM], ["ca. %d km" % roundi(truck.fuel_range()), 0.65, 12, Color(CREAM, 0.7)]])
	state.value = lerpf(state.value, truck.condition, k * 0.4 if k < 1.0 else 1.0)
	state.warn = truck.condition < 35.0
	state.set_lines([["%d %%" % int(truck.condition), 0.48, 21 if _touch else 14, Gauge.RED.lightened(0.25) if state.warn else CREAM]])
	var w := truck.winch
	rope.visible = w.attached
	if w.attached:
		var t := w.shown / 9810.0
		var m := w.max_force() / 9810.0
		if absf(rope.red_a - m * 0.17) > 0.001:
			rope.red_a = m * 0.17
			rope.red_b = 1.0
			rope.queue_redraw()
		rope.value = lerpf(rope.value, t, k)
		rope.set_lines([["%.1f t" % t, 0.42, 24, CREAM]] if _touch else [["%.1f t" % t, 0.34, 15, CREAM], ["%.0f m Seil" % w.length, 0.62, 12, Color(CREAM, 0.7)]])
	else:
		rope.value = 0.0
	for g: Gauge in [speed, rev, fuel, state, rope]:
		g.lit = truck.lights
	var ls := [d.mode_name(), d.mode != Drivetrain.Mode.H2, d.lock, truck.lights, truck.in_hand > 0.1]
	if ls != _lamp_state:
		_lamp_state = ls
		_lamps.queue_redraw()


## Allrad, Sperre Mitte, Sperre hinten, Licht, Handbremse
func _draw_lamps() -> void:
	var l: Array = [
		[_lamp_state[0], _lamp_state[1], Color(0.55, 0.90, 0.50)],
		["M", _lamp_state[2] > 0, UiKit.GOLD],
		["H", _lamp_state[2] > 1, UiKit.GOLD],
		["", _lamp_state[3], Color(0.50, 0.78, 1.0)],
		["P", _lamp_state[4], Color(1.0, 0.36, 0.24)],
	]
	for i in l.size():
		var c := Vector2((i - 2) * 33.0, 0)
		var on: bool = l[i][1]
		var col: Color = l[i][2] if on else Color(CREAM, 0.38)
		_lamps.draw_circle(c, 15.0, Color(0.72, 0.55, 0.31), true, -1.0, true)
		_lamps.draw_circle(c, 13.0, Color(0.09, 0.065, 0.05), true, -1.0, true)
		if on:
			_lamps.draw_circle(c, 13.0, Color(col, 0.22), true, -1.0, true)
		if i == 3:
			_lamps.draw_arc(c + Vector2(1, 0), 5.5, -PI * 0.5, PI * 0.5, 12, col, 2.0, true)
			_lamps.draw_line(c + Vector2(1, -5.5), c + Vector2(1, 5.5), col, 2.0, true)
			for y: float in [-4.0, 0.0, 4.0]:
				_lamps.draw_line(c + Vector2(-2, y), c + Vector2(-7, y + 1.0), col, 1.6, true)
		else:
			var s: String = l[i][0]
			var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			_lamps.draw_string(_font, c + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
