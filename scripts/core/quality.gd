class_name Quality
extends Node
## Passt die Auflösung der 3D-Ansicht laufend an die Bildrate an; Schrift und Knöpfe bleiben scharf.
## Handys beginnen mit weniger Bildpunkten und kleineren Schatten, Rechner mit voller Auflösung.

const START := 720.0          ## Bildhöhe der 3D-Ansicht zu Beginn
const LOW := 380.0
const HIGH := 900.0
const FLOOR := 0.62            ## Rechner: weiter sinkt die Auflösung nicht

var lines := START
var part := 1.0               ## Rechner: Anteil der vollen Auflösung
var _t := 0.0
var _n := 0
var _ups := 0
var _good := 0
var _low := 0
var _goal := 60.0             ## so viele Bilder je Sekunde kann der Bildschirm höchstens zeigen


func _ready() -> void:
	var v := get_viewport()
	if not Game.small:
		var hz := DisplayServer.screen_get_refresh_rate()
		_goal = minf(60.0, hz) if hz > 20.0 else 60.0
		return
	v.msaa_3d = Viewport.MSAA_2X
	v.positional_shadow_atlas_size = 512
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	# Lieber kurz langsamer spielen als mit immer mehr Rechenschritten ganz stecken bleiben
	Engine.max_physics_steps_per_frame = 6
	v.size_changed.connect(_set_scale)
	_set_scale()


func _set_scale() -> void:
	var s := DisplayServer.window_get_size()
	get_viewport().scaling_3d_scale = clampf(lines / maxf(mini(s.x, s.y), 1.0), 0.25, 1.0)


func _process(dt: float) -> void:
	if not Game.playing or get_tree().paused or dt > 0.4:
		_t = 0.0
		_n = 0
		return
	_t += dt
	_n += 1
	if _t < 2.5:
		return
	var fps := _n / _t
	_t = 0.0
	_n = 0
	if not Game.small:
		_desktop(fps)
		return
	if fps < 42.0 and lines > LOW:
		lines = maxf(lines * 0.86, LOW)
		_good = 0
		_set_scale()
	elif fps > 57.0 and lines < HIGH and _ups < 3:
		_good += 1
		if _good >= 4:
			_good = 0
			_ups += 1
			lines = minf(lines * 1.12, HIGH)
			_set_scale()
	else:
		_good = 0


## Rechner: nur wenn die Bildrate dauerhaft fehlt, etwas gröber, und vorsichtig wieder zurück
func _desktop(fps: float) -> void:
	if fps < _goal * 0.88:
		_good = 0
		_low += 1
		if _low >= 2 and part > FLOOR:
			_low = 0
			part = maxf(part * 0.88, FLOOR)
			_apply()
		return
	_low = 0
	if fps > _goal * 0.96 and part < 1.0 and _ups < 3:
		_good += 1
		if _good >= 6:
			_good = 0
			_ups += 1
			part = minf(part * 1.09, 1.0)
			_apply()


func _apply() -> void:
	var v := get_viewport()
	var fsr := part < 1.0 and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = part
