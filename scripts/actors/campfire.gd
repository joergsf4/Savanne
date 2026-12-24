class_name Campfire
extends Node3D
## Lagerfeuer eines Verirrten: nachts als heller Schein, tagsüber am Rauch zu erkennen.

var _flames: Node3D
var _glow := OmniLight3D.new()
var _halo := MeshInstance3D.new()
var _t := 0.0


func _init() -> void:
	var k := MeshKit.new()
	for i in 8:
		k.blob(Vector3(cos(TAU * i / 8.0) * 0.5, 0.06, sin(TAU * i / 8.0) * 0.5), Vector3(0.16, 0.13, 0.16), Color(0.46, 0.42, 0.39), 6, 4, 0.1, i)
	sticks(k)
	add_child(k.instance())
	_flames = VillageLife.make_flames()
	add_child(_flames)
	_glow.light_color = Color(1.0, 0.56, 0.22)
	_glow.omni_range = 14.0
	_glow.position.y = 1.1
	add_child(_glow)
	var s := Camp._smoke()
	s.position.y = 0.6
	add_child(s)
	# Schein, der auch aus großer Entfernung noch zu sehen ist
	var q := QuadMesh.new()
	q.size = Vector2(9, 9)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.62, 0.26, 0.55))
	g.set_color(1, Color(1.0, 0.45, 0.12, 0.0))
	g.add_point(0.18, Color(1.0, 0.52, 0.18, 0.22))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = gt
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	q.material = m
	_halo.mesh = q
	_halo.position.y = 1.2
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)


func _ready() -> void:
	var p := AudioKit.attach("fire", self, -4.0, 40.0)
	if p != null:
		p.play()


func _process(dt: float) -> void:
	_t += dt
	_glow.light_energy = 2.4 + sin(_t * 11.0) * 0.25 + sin(_t * 17.3) * 0.18
	var i := 0
	for m in _flames.get_children():
		(m as Node3D).scale = Vector3(1.0, 0.85 + sin(_t * (7.0 + i) + i * 2.0) * 0.28, 1.0)
		i += 1
	var h := Game.clock
	_halo.visible = h > 18.0 or h < 6.0
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		# Aus der Ferne wächst der Schein, damit er ein Lichtpunkt bleibt
		_halo.scale = Vector3.ONE * clampf(cam.global_position.distance_to(global_position) / 110.0, 0.35, 5.0)


## Asche, Glut und gekreuzte Scheite
static func sticks(k: MeshKit) -> void:
	k.cyl(Vector3(0, -0.05, 0), Vector3(0, 0.035, 0), 0.46, 0.38, Color(0.27, 0.25, 0.24), 9)
	for i in 5:
		k.blob(Vector3(cos(i * 1.4) * 0.17, 0.05, sin(i * 1.4) * 0.17), Vector3(0.07, 0.05, 0.06), Color(0.90, 0.34, 0.10) if i % 2 == 0 else Color(0.16, 0.13, 0.12), 5, 3, 0.1, i)
	for i in 5:
		var a := i * 1.257 + 0.3
		var c := Models.WOOD.darkened(0.15)
		k.cyl(Vector3(cos(a) * 0.46, 0.05, sin(a) * 0.46), Vector3(cos(a) * 0.17, 0.20, sin(a) * 0.17), 0.06, 0.055, c, 6, c.lightened(0.35))
		k.cyl(Vector3(cos(a) * 0.17, 0.20, sin(a) * 0.17), Vector3(-cos(a) * 0.06, 0.33, -sin(a) * 0.06), 0.055, 0.04, Color(0.13, 0.11, 0.10), 6)


## Dreibein mit Kessel
static func tripod(k: MeshKit) -> void:
	for i in 3:
		var a := i * 2.094 + 0.9
		k.cyl(Vector3(cos(a) * 0.62, -0.05, sin(a) * 0.62), Vector3(-cos(a) * 0.05, 1.32, -sin(a) * 0.05), 0.022, 0.018, Models.WOOD.darkened(0.1), 4)
	k.cyl(Vector3(0, 0.92, 0), Vector3(0, 1.24, 0), 0.008, 0.008, Models.STEEL.darkened(0.3), 3)
	k.blob(Vector3(0, 0.72, 0), Vector3(0.17, 0.14, 0.17), Color(0.15, 0.14, 0.14), 8, 4, 0.0)
	k.cyl(Vector3(0, 0.80, 0), Vector3(0, 0.84, 0), 0.15, 0.16, Color(0.20, 0.19, 0.18), 8)
