class_name DayCycle
extends Node3D
## Sonne, Himmel, Nebel und Umgebungslicht nach Uhrzeit (Game.clock in Stunden).

const MIN_PER_DAY := 28.0
const MORNING := 7.0          ## so weit dreht das Warten im Ort die Uhr vor
const EVENING := 20.0
## Die Lichtquelle rückt nur in Schritten weiter (Grad): Bei jeder Drehung rutscht das Raster der
## Schattenkarte über den Boden, laufend gedreht flimmern alle Schattenkanten
const STEP := 0.5
# Stunde: [oben, Horizont, Sonnenfarbe, Sonnenstärke, Umgebung, Saum um die Sonne, Bodenreflex]
const KEYS := [
	[0.0, Color(0.02, 0.04, 0.12), Color(0.09, 0.14, 0.27), Color(0.55, 0.68, 1.0), 0.16, 1.15, Color(0.1, 0.12, 0.2), Color(0.07, 0.08, 0.12)],
	[4.6, Color(0.05, 0.09, 0.25), Color(0.22, 0.24, 0.42), Color(0.58, 0.66, 1.0), 0.20, 1.60, Color(0.45, 0.28, 0.34), Color(0.10, 0.10, 0.15)],
	[5.4, Color(0.12, 0.19, 0.42), Color(0.58, 0.42, 0.50), Color(0.78, 0.68, 0.90), 0.45, 2.10, Color(0.80, 0.36, 0.28), Color(0.12, 0.10, 0.13)],
	[6.3, Color(0.27, 0.40, 0.66), Color(0.96, 0.72, 0.56), Color(1.0, 0.71, 0.48), 1.15, 0.85, Color(1.0, 0.56, 0.24), Color(0.36, 0.23, 0.17)],
	[8.0, Color(0.20, 0.45, 0.78), Color(0.90, 0.84, 0.72), Color(1.0, 0.88, 0.70), 1.52, 0.72, Color(1.0, 0.80, 0.50), Color(0.46, 0.32, 0.20)],
	[12.5, Color(0.13, 0.40, 0.78), Color(0.74, 0.84, 0.88), Color(1.0, 0.95, 0.85), 1.50, 0.68, Color(1.0, 0.92, 0.75), Color(0.50, 0.38, 0.25)],
	[16.0, Color(0.18, 0.42, 0.75), Color(0.92, 0.82, 0.66), Color(1.0, 0.87, 0.67), 1.62, 0.72, Color(1.0, 0.78, 0.45), Color(0.48, 0.33, 0.20)],
	[17.8, Color(0.24, 0.30, 0.58), Color(1.0, 0.68, 0.46), Color(1.0, 0.77, 0.55), 1.45, 0.90, Color(1.0, 0.44, 0.14), Color(0.38, 0.27, 0.20)],
	[18.7, Color(0.16, 0.20, 0.48), Color(0.86, 0.46, 0.42), Color(1.0, 0.62, 0.48), 0.62, 1.75, Color(1.0, 0.36, 0.18), Color(0.26, 0.18, 0.20)],
	[19.3, Color(0.08, 0.14, 0.36), Color(0.34, 0.32, 0.54), Color(0.66, 0.68, 1.0), 0.26, 2.10, Color(0.62, 0.30, 0.34), Color(0.13, 0.12, 0.18)],
	[20.0, Color(0.02, 0.04, 0.12), Color(0.09, 0.14, 0.27), Color(0.55, 0.68, 1.0), 0.16, 1.15, Color(0.1, 0.12, 0.2), Color(0.07, 0.08, 0.12)],
	[24.0, Color(0.02, 0.04, 0.12), Color(0.09, 0.14, 0.27), Color(0.55, 0.68, 1.0), 0.16, 1.15, Color(0.1, 0.12, 0.2), Color(0.07, 0.08, 0.12)],
]

var env := Environment.new()
var sun := DirectionalLight3D.new()
var _sky := ShaderMaterial.new()
var _clouds := Clouds.new()
var _night := NightSky.new()
var _t := 0.0
var _lit := Vector3.ZERO      ## Richtung, aus der die Schatten gerade fallen
## WebGL addiert das Sonnenlicht erst nach der Farbumrechnung, deshalb wirkt es dort stärker
var _gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"


func _ready() -> void:
	_sky.shader = load("res://shaders/sky.gdshader")
	var s := Sky.new()
	s.sky_material = _sky
	s.radiance_size = Sky.RADIANCE_SIZE_64
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 60.0
	env.fog_depth_end = 3400.0
	env.fog_depth_curve = 0.9
	env.fog_density = 0.80
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.22
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 0.96
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 1.5
	if _gl:
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.04
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 90.0 if Game.small else 160.0
	if _gl:
		sun.shadow_normal_bias = 3.0
		sun.shadow_bias = 0.2
	add_child(sun)
	add_child(_clouds)
	add_child(_night)
	_sky.set_shader_parameter("milky", _night.milky())
	if _gl:
		_sky.set_shader_parameter("night_gain", 1.9)
		_night.mat.set_shader_parameter("gain", 1.8)
	apply()


func _process(dt: float) -> void:
	Game.clock += dt * 24.0 / (MIN_PER_DAY * 60.0)
	if Game.clock >= 24.0:
		Game.clock -= 24.0
		Game.day += 1
	_t -= dt
	if _t <= 0.0:
		_t = 0.2
		apply()
	var turn := NightSky.turn(Game.day, Game.clock)
	_night.basis = turn
	_sky.set_shader_parameter("galaxy", NightSky.galaxy(turn))
	_clouds.feed(_sky)
	_clouds.feed(_night.mat)


func apply() -> void:
	var h := Game.clock
	var a: Array = KEYS[0]
	var b: Array = KEYS[1]
	for i in KEYS.size() - 1:
		if h >= float(KEYS[i][0]) and h <= float(KEYS[i + 1][0]):
			a = KEYS[i]
			b = KEYS[i + 1]
	var t := smoothstep(float(a[0]), float(b[0]), h)
	var top: Color = (a[1] as Color).lerp(b[1], t)
	var hor: Color = (a[2] as Color).lerp(b[2], t)
	var col: Color = (a[3] as Color).lerp(b[3], t)
	var ang := (h - 6.0) / 12.6 * PI
	var dir := Vector3(cos(ang), sin(ang), 0.42).normalized()
	var night := h < 5.8 or h > 18.7
	var light := dir if not night else Vector3(-dir.x, maxf(-dir.y, 0.25), -dir.z).normalized()
	if not night:
		light.y = maxf(light.y, 0.09)
	light = light.normalized()
	if _lit == Vector3.ZERO or _lit.angle_to(light) > deg_to_rad(STEP):
		_lit = light
		sun.look_at_from_position(light * 100.0, Vector3.ZERO, Vector3.UP if absf(light.y) < 0.98 else Vector3.RIGHT)
	sun.light_color = col
	sun.light_energy = lerpf(a[4], b[4], t)
	env.ambient_light_energy = lerpf(a[5], b[5], t)
	env.background_energy_multiplier = 1.0
	if _gl:
		# Nachts braucht die Browser-Darstellung mehr Licht und weniger Farbe
		var deep := 1.0 - smoothstep(4.8, 6.0, h) if h < 12.0 else smoothstep(18.6, 20.0, h)
		sun.light_energy *= lerpf(0.36, 1.25, deep)
		env.ambient_light_energy *= lerpf(1.3, 5.0, deep)
		env.adjustment_saturation = lerpf(1.04, 0.82, deep)
	env.fog_light_color = hor.lerp(top, 0.18)
	var dark := 1.0 - smoothstep(5.2, 6.3, h) if h < 12.0 else smoothstep(18.2, 19.3, h)
	var glow: Color = (a[6] as Color).lerp(b[6], t)
	# Beim Laden kurz sichtbar, damit der Shader nicht erst in der ersten Nacht übersetzt wird
	_night.visible = dark > 0.01 or _clouds.ready_maps == 0
	var moon := Vector3(-dir.x, maxf(-dir.y, 0.25), -dir.z).normalized()
	# Kurz nach Sonnenuntergang leuchten die Wolken noch von unten
	_clouds.light = moon if dark > 0.5 else Vector3(dir.x, maxf(dir.y, -0.03), dir.z).normalized()
	# Nachts lösen sich die Haufenwolken auf und geben die Sterne frei
	_clouds.amount = (0.07 + 0.11 * sin((Game.day * 24.0 + h) * 0.45)) * lerpf(1.0, 0.35, dark)
	var mats: Array[ShaderMaterial] = [_sky, _night.mat]
	if Game.terrain != null and is_instance_valid(Game.terrain):
		mats.append_array(Game.terrain.water_mats)
	for m in mats:
		m.set_shader_parameter("top", top)
		m.set_shader_parameter("horizon", hor)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("sun_col", col)
		m.set_shader_parameter("sun_dir", dir)
		m.set_shader_parameter("stars", dark)
		m.set_shader_parameter("moon_dir", moon)
		m.set_shader_parameter("cloud_lift", lerpf(2.1, 2.6, dark) if _gl else 1.0)
		_clouds.feed(m)
	_sky.set_shader_parameter("bounce", (a[7] as Color).lerp(b[7], t))
	var cl := col.srgb_to_linear() * sun.light_energy * clampf(light.y * 1.6, 0.15, 1.0) * 0.42 + hor.srgb_to_linear() * 0.45
	for m in mats.slice(2):
		m.set_shader_parameter("light", Vector3(cl.r, cl.g, cl.b))
		m.set_shader_parameter("fog_col", env.fog_light_color)
	for l in get_tree().get_nodes_in_group("night_light"):
		(l as OmniLight3D).light_energy = dark * 2.2
		(l as OmniLight3D).visible = dark > 0.02


static func is_dark() -> bool:
	return Game.clock < 6.0 or Game.clock > 18.4
