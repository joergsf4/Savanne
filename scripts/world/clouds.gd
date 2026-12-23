class_name Clouds
extends Node
## Rechnet Volumenwolken in eine Himmelskarte, jedes Bild ein paar Streifen. Ist eine Karte
## fertig, wird weich auf sie übergeblendet; dazwischen schiebt der Wind die alten Karten weiter.

const WIND := Vector2(1500.0, 520.0)   ## Meter je Spielstunde
const PERIOD := 38400.0                ## P im Shader
const STRIPS := 64
const JUMP_H := 0.12                   ## springt die Uhr weiter als das, wird sofort neu gerechnet

static var _perlin: ImageTexture3D
static var _worley: ImageTexture3D
static var _range := Vector4(0, 1, 0, 1)

var light := Vector3.UP
var amount := 0.5
var ready_maps := 0
var _vp: Array[SubViewport] = []
var _rect: Array[ColorRect] = []
var _mat: Array[ShaderMaterial] = []
var _wind: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _from := 0                         ## Karte, aus der geblendet wird
var _to := 0
var _work := 0
var _strip := 0
var _fade := 1.0
var _hours := -1.0
var _rush := true
var _n := 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_noise()
	var web := OS.has_feature("web")
	for i in 3:
		var v := SubViewport.new()
		v.size = Vector2i(2048, 512) if Game.small else Vector2i(3072, 768) if web else Vector2i(4096, 1024)
		v.disable_3d = true
		v.transparent_bg = true
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/cloud_bake.gdshader")
		m.set_shader_parameter("perlin", _perlin)
		m.set_shader_parameter("worley", _worley)
		m.set_shader_parameter("spread", _range)
		m.set_shader_parameter("steps", 90 if Game.small else 130 if web else 200)
		var r := ColorRect.new()
		r.material = m
		r.visible = false
		v.add_child(r)
		add_child(v)
		_vp.append(v)
		_rect.append(r)
		_mat.append(m)


## Zwei nahtlose Rauschkörper, einmal je Programmstart
static func _noise() -> void:
	if _perlin != null:
		return
	var n := FastNoiseLite.new()
	n.seed = 5
	n.noise_type = FastNoiseLite.TYPE_PERLIN
	n.frequency = 0.045
	n.fractal_octaves = 4
	_perlin = _tex(n, 64, false)
	var w := FastNoiseLite.new()
	w.seed = 9
	w.noise_type = FastNoiseLite.TYPE_CELLULAR
	w.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	w.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	w.frequency = 0.07
	w.fractal_octaves = 3
	_worley = _tex(w, 64, true)


static func _tex(n: FastNoiseLite, s: int, inv: bool) -> ImageTexture3D:
	var im := n.get_seamless_image_3d(s, s, s, inv, 0.15, true)
	# Spannweite messen, damit der Shader mit gleichmäßig verteilten Werten rechnet
	var v := PackedByteArray()
	for i in range(0, s, 7):
		var b := im[i].get_data()
		for k in range(0, b.size(), 13):
			v.append(b[k])
	v.sort()
	var lo := v[int(v.size() * 0.04)] / 255.0
	var hi := v[int(v.size() * 0.96)] / 255.0
	if inv:
		_range.z = lo
		_range.w = 1.0 / (hi - lo)
	else:
		_range.x = lo
		_range.y = 1.0 / (hi - lo)
	var t := ImageTexture3D.new()
	t.create(im[0].get_format(), s, s, s, false, im)
	return t


func now_wind() -> Vector2:
	return WIND * (Game.day * 24.0 + Game.clock)


func _process(dt: float) -> void:
	var h := Game.day * 24.0 + Game.clock
	if _hours < 0.0 or absf(h - _hours) > JUMP_H:
		_rush = true
		_strip = 0
	_hours = h
	_fade = minf(_fade + dt / 0.9, 1.0)
	_n += 1
	var v := _vp[_work]
	if _strip == 0:
		# Erst weiterrechnen, wenn die letzte Überblendung fertig ist
		if _fade < 1.0 and not _rush:
			return
		var w := now_wind()
		_wind[_work] = w
		var m := _mat[_work]
		m.set_shader_parameter("wind", Vector2(fposmod(w.x, PERIOD), fposmod(w.y, PERIOD)))
		m.set_shader_parameter("light_dir", light)
		m.set_shader_parameter("amount", amount)
		m.set_shader_parameter("morph", fposmod(h * 0.012, 1.0))
		m.set_shader_parameter("jitter", float(_n % 16))
	if _strip >= STRIPS:
		_swap()
		return
	var k := 4 if _rush else 1
	var r := _rect[_work]
	r.visible = true
	r.position = Vector2(v.size.x * _strip / float(STRIPS), 0)
	r.size = Vector2(v.size.x * k / float(STRIPS), v.size.y)
	_mat[_work].set_shader_parameter("span", Vector2(_strip, _strip + k) / STRIPS)
	if _strip > 0:
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	_strip += k


func _swap() -> void:
	_from = _to if ready_maps > 0 and not _rush else _work
	_to = _work
	_fade = 0.0 if _from != _to else 1.0
	_work = 3 - _from - _to if _from != _to else (_to + 1) % 3
	_strip = 0
	_rush = false
	ready_maps += 1


## Gibt den Stand an einen Himmel-, Wasser- oder Sternshader weiter
func feed(m: ShaderMaterial) -> void:
	if ready_maps == 0:
		m.set_shader_parameter("cloud_on", 0.0)
		return
	var w := now_wind()
	var a := w - _wind[_from]
	var b := w - _wind[_to]
	m.set_shader_parameter("cloud_on", 1.0)
	m.set_shader_parameter("cloud_a", _vp[_from].get_texture())
	m.set_shader_parameter("cloud_b", _vp[_to].get_texture())
	m.set_shader_parameter("cloud_shift", Vector4(a.x, a.y, b.x, b.y))
	m.set_shader_parameter("cloud_fade", smoothstep(0.0, 1.0, _fade))
