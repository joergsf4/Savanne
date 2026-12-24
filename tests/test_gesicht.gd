extends Node
## Gesichter aus der Nähe: je Rolle ein Bogen, Spalten = Aussehen, Zeilen = vorn, schräg, Profil.
## Nicht headless starten. -- gesicht <Zielordner> [Rolle|hand|mimik|sitz|koerper]

const CELL := 360
var runner: Node
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[1] if a.size() > 1 else "res://out/shots"
	var only := a[2] if a.size() > 2 else ""
	DirAccess.make_dir_recursive_absolute(out)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.70, 0.80, 0.90)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.92, 0.88, 0.84)
	e.environment.ambient_light_energy = 0.6
	add_child(e)
	sun.rotation = Vector3(-0.8, 0.55 + PI, 0)
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	add_child(sun)
	add_child(cam)
	cam.make_current()
	var t0 := Time.get_ticks_usec()
	var cnt := 0
	for role: String in Folk.LOOKS:
		for i in int(Folk.LOOKS[role]):
			Folk.spec(i, role)
			cnt += 1
	print("  Aufbau %.1f ms je Aussehen" % ((Time.get_ticks_usec() - t0) / 1000.0 / cnt))
	for role: String in Folk.LOOKS:
		if only != "" and only != role:
			continue
		var n := int(Folk.LOOKS[role])
		var views: Array = []
		for i in n:
			for yaw: float in [0.0, 0.7, PI * .5]:
				views.append([role, i, yaw, "Head", 0.42, ""])
		await _sheet("%s/g_%s.png" % [out, role], views, 3)
	if only in ["", "mimik"]:
		var views: Array = []
		for r: Array in [["woman", 1], ["man", 5], ["elder", 0], ["girl", 0], ["boy", 0], ["tourist", 2]]:
			for m: String in ["auf", "zu", "blick"]:
				views.append([r[0], r[1], 0.35, "Head", 0.42, m])
		await _sheet("%s/g_mimik.png" % out, views, 3)
	if only in ["", "schatten"]:
		var views: Array = []
		for r: Array in [["woman", 2], ["man", 1], ["man", 2], ["elder", 2], ["girl", 4], ["boy", 2], ["doctor", 0], ["mechanic", 1]]:
			views.append([r[0], r[1], 0.0, "Head", 0.42, "schatten"])
			views.append([r[0], r[1], 0.7, "Head", 0.42, "schatten"])
		await _sheet("%s/g_schatten.png" % out, views, 2)
	if only in ["", "last"]:
		var views: Array = []
		for r: Array in [["woman", 0, "jug"], ["woman", 2, "basket"], ["woman", 3, "jug"], ["woman", 5, "wood"], ["girl", 0, "jug"], ["girl", 2, "basket"]]:
			for yaw: float in [0.3, PI * .5]:
				views.append([r[0], r[1], yaw, "Head", 0.75, r[2]])
		await _sheet("%s/g_last.png" % out, views, 2)
	if only in ["", "hand"]:
		var views: Array = []
		for r: Array in [["woman", 1], ["man", 0], ["tourist", 3], ["girl", 0], ["ranger", 0], ["doctor", 1]]:
			views.append([r[0], r[1], 0.6, "Hand1", 0.30, ""])
			views.append([r[0], r[1], -0.9, "Hand1", 0.30, ""])
			views.append([r[0], r[1], 0.6, "Foot1", 0.40, ""])
		await _sheet("%s/g_hand.png" % out, views, 3)
	if only in ["", "koerper"]:
		for role: String in Folk.LOOKS:
			var views: Array = []
			for i in int(Folk.LOOKS[role]):
				for yaw: float in [0.3, PI + .5]:
					views.append([role, i, yaw, "", 2.0 if not role in ["girl", "boy"] else 1.5, ""])
			await _sheet("%s/k_%s.png" % [out, role], views, 2)
	if only in ["", "sitz"]:
		var views: Array = []
		for r: Array in [["woman", 0], ["man", 1], ["elder", 0], ["girl", 1], ["doctor", 1], ["poacher", 0], ["tourist", 0], ["mechanic", 0]]:
			for yaw: float in [0.2, 1.2]:
				views.append([r[0], r[1], yaw, "bust", 0.75, ""])
		await _sheet("%s/g_sitz.png" % out, views, 2)
	var worst := 0
	var worst_far := 0
	for role: String in Folk.LOOKS:
		var line := ""
		for i in int(Folk.LOOKS[role]):
			var sp: Dictionary = Folk.spec(i, role)
			var t := 0
			for p: Dictionary in sp.parts:
				t += (p.mesh as Mesh).surface_get_array_len(0) / 3
			var f: int = (sp.far as Mesh).surface_get_array_len(0) / 3
			line += " %d/%d" % [t, f]
			worst = maxi(worst, t)
			worst_far = maxi(worst_far, f)
		print("  %-9s%s" % [role, line])
	runner.check(worst <= 6200, "höchstens %d Dreiecke je Person" % worst)
	runner.check(worst_far <= 3100, "höchstens %d Dreiecke in der Fernfigur" % worst_far)


## views: [Rolle, Aussehen, Drehung, Ziel, Bildhöhe in m, Mimik]
func _sheet(path: String, views: Array, rows: int) -> void:
	var img := Image.create(CELL * (views.size() / rows), CELL * rows, false, Image.FORMAT_RGB8)
	for j in views.size():
		var d: Array = views[j]
		var c := Vector3.ZERO
		var node: Node3D
		if d[3] == "bust":
			node = Folk.bust(d[1], d[0])
			add_child(node)
			c = Vector3(0, .30, 0)
		else:
			var f := Figure.new()
			node = f
			add_child(f)
			f.setup(d[1], d[0])
			if d[5] in ["jug", "basket", "wood"]:
				f.hold("", d[5])
			for k in 40:
				f.tick(1.0 / 60.0, 0.0)
			c = Vector3(0, .92 * f.scale.y, 0)
			if d[3] == "Head":
				c = (f.part.Head as Node3D).global_transform * Vector3(0, .150, 0)
			elif d[3] != "":
				c = (f.part[d[3]] as Node3D).global_transform * Vector3(0, -.03, -.02)
			if d[5] == "blick" and f.part.has("Gaze"):
				(f.part.Gaze as Node3D).position += Vector3(.006, .006, 0)
				(f.part.Brows as Node3D).position.y += .008
			elif d[5] == "auf" and f.part.has("Lids"):
				(f.part.Mouth as Node3D).visible = false
				(f.part.MouthOpen as Node3D).visible = true
			elif d[5] == "zu" and f.part.has("Lids"):
				(f.part.Lids as Node3D).visible = true
		var yaw: float = d[2]
		sun.rotation.y = 0.55 + (0.0 if d[5] == "schatten" else PI)
		var dir := Vector3(sin(yaw), 0.04, -cos(yaw))
		cam.fov = 20
		cam.position = c + dir * float(d[4]) * .5 / tan(deg_to_rad(10.0))
		cam.look_at(c)
		for k in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var s := get_viewport().get_texture().get_image()
		s.convert(Image.FORMAT_RGB8)
		var h := s.get_height()
		s = s.get_region(Rect2i((s.get_width() - h) / 2, 0, h, h))
		s.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
		img.blit_rect(s, Rect2i(0, 0, CELL, CELL), Vector2i(j / rows * CELL, j % rows * CELL))
		node.free()
	img.save_png(path)
