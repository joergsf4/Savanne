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


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_scales()
	Game.car_changed.connect(_scales)
	speed.caption = "km/h"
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


## Skalen des gefahrenen Fahrzeugs
func _scales() -> void:
	var s: Dictionary = truck.spec if truck != null else Garage.spec("gelaende")
	speed.top = s.dial
	speed.majors = int(speed.top / 20.0)
	speed.labels.assign(range(speed.majors + 1).map(func(i: int) -> String: return str(i * 20)))
	var step := 2 if float(s.rev_top) > 6000.0 else 1
	rev.top = s.rev_top
	rev.majors = int(rev.top / 1000.0) / step
	rev.labels.assign(range(rev.majors + 1).map(func(i: int) -> String: return str(i * step)))
	rope.top = 8.0 if float(s.winch[1]) > 50000.0 else 5.0
	rope.majors = 4 if rope.top > 5.0 else 5
	rope.red_a = 0.0
	_lamp_state = []
	for g: Gauge in [speed, rev, rope]:
		g.queue_redraw()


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
	var d := truck.dt_train
	var v := absf(truck.forward_speed()) * 3.6
	speed.value = lerpf(speed.value, v, k)
	speed.set_lines([[str(int(round(v))), 0.40, 32, CREAM], ["%06d km" % int(truck.odometer / 1000.0), 0.70, 13, Color(CREAM, 0.7)]])
	rev.value = lerpf(rev.value, d.rpm() if d.running else 0.0, k)
	rev.set_lines([[d.gear_name(), 0.40, 32, UiKit.GOLD], ["Auto" if d.auto else "Hand", 0.72, 13, Color(CREAM, 0.75)]])
	var f := truck.fuel / truck.tank_size()
	var low := f < LOW_FUEL
	fuel.value = lerpf(fuel.value, f, k * 0.4 if k < 1.0 else 1.0)
	fuel.warn = low and (truck.fuel <= 0.0 or Time.get_ticks_msec() % 1000 < 600)
	fuel.set_lines([["%d l" % int(ceilf(truck.fuel)), 0.36, 17, Gauge.RED.lightened(0.25) if low else CREAM], ["ca. %d km" % roundi(truck.fuel_range()), 0.65, 12, Color(CREAM, 0.7)]])
	state.value = lerpf(state.value, truck.condition, k * 0.4 if k < 1.0 else 1.0)
	state.warn = truck.condition < 35.0
	state.set_lines([["%d %%" % int(truck.condition), 0.48, 14, Gauge.RED.lightened(0.25) if state.warn else CREAM]])
	var w := truck.winch
	rope.visible = w.attached
	if w.attached:
		var t := w.shown / 9810.0
		var m := w.max_force() / 9810.0 / rope.top * 5.0
		if absf(rope.red_a - m * 0.17) > 0.001:
			rope.red_a = m * 0.17
			rope.red_b = 1.0
			rope.queue_redraw()
		rope.value = lerpf(rope.value, t, k)
		rope.set_lines([["%.1f t" % t, 0.34, 15, CREAM], ["%.0f m Seil" % w.length, 0.62, 12, Color(CREAM, 0.7)]])
	else:
		rope.value = 0.0
	for g: Gauge in [speed, rev, fuel, state, rope]:
		g.lit = truck.lights
	var ls := [d.mode_name(), d.mode != Drivetrain.Mode.H2, d.lock, int(truck.lights) + int(truck.high), truck.in_hand > 0.1, int(truck.spec.locks)]
	if ls != _lamp_state:
		_lamp_state = ls
		_lamps.queue_redraw()


## Allrad, Sperre Mitte, Sperre hinten, Licht, Handbremse
func _draw_lamps() -> void:
	if _lamp_state.is_empty():     # gerade umgestiegen, _process war noch nicht dran
		return
	var l: Array = [
		[_lamp_state[0], _lamp_state[1], Color(0.55, 0.90, 0.50)],
		["M", _lamp_state[2] > 0, UiKit.GOLD],
		["H", _lamp_state[2] > 1, UiKit.GOLD],
		["", _lamp_state[3] > 0, Color(0.36, 0.62, 1.0) if _lamp_state[3] > 1 else Color(0.50, 0.90, 0.55)],
		["P", _lamp_state[4], Color(1.0, 0.36, 0.24)],
	]
	for i in l.size():
		if i in [1, 2] and int(_lamp_state[5]) == 0:
			continue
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
				_lamps.draw_line(c + Vector2(-2, y), c + Vector2(-7, y + (0.0 if _lamp_state[3] > 1 else 2.0)), col, 1.6, true)
		else:
			var s: String = l[i][0]
			var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			_lamps.draw_string(_font, c + Vector2(-w * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
