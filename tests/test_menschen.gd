extends Node
## Menschen im Studio: jede Rolle, jede Tätigkeit (nicht headless starten). -- menschen <Zielordner>

var runner: Node


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[1] if a.size() > 1 else "res://out/shots"
	DirAccess.make_dir_recursive_absolute(out)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.70, 0.80, 0.90)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.92, 0.88, 0.84)
	e.environment.ambient_light_energy = 0.6
	add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.55 + PI, 0)
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.80, 0.66, 0.44)
	pm.material = gm
	g.mesh = pm
	add_child(g)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 24
	cam.make_current()
	# Reihen: Name -> [Rolle, Seed, Tätigkeit, Hand, Kopf, Tempo]
	var rows := {
		"leute": [["woman", 0, "idle", "", "", 0.0], ["woman", 1, "idle", "", "", 0.0], ["woman", 3, "talk", "", "", 0.0], ["man", 0, "idle", "stick", "", 0.0], ["man", 1, "talk", "", "", 0.0], ["man", 2, "wave", "", "", 0.0], ["elder", 0, "idle", "stick", "", 0.0], ["doctor", 0, "idle", "", "", 0.0]],
		"mehr": [["girl", 0, "idle", "", "", 0.0], ["boy", 0, "wave", "", "", 0.0], ["girl", 2, "cheer", "", "", 0.0], ["tourist", 0, "photo", "camera", "", 0.0], ["tourist", 1, "idle", "camera", "", 0.0], ["tourist", 2, "selfie", "", "", 0.0], ["guide", 0, "point", "", "", 0.0], ["poacher", 0, "surrender", "", "", 0.0]],
		"arbeit": [["woman", 2, "carry", "", "jug", 1.1], ["woman", 4, "pound", "pestle", "", 0.0], ["woman", 5, "stir", "ladle", "", 0.0], ["man", 4, "hoe", "hoe", "", 0.0], ["woman", 6, "sweep", "broom", "", 0.0], ["elder", 1, "weave", "weave", "", 0.0], ["mechanic", 0, "hammer", "hammer", "", 0.0], ["tourist", 3, "kneel_photo", "camera", "", 0.0]],
		"lauf": [["man", 5, "", "", "", 1.3], ["woman", 7, "", "", "", 1.2], ["boy", 1, "", "", "", 3.4], ["girl", 1, "", "", "", 3.0], ["boy", 3, "kick", "", "", 0.0], ["girl", 3, "dance", "", "", 0.0], ["man", 3, "drum", "", "", 0.0], ["woman", 0, "clap", "", "", 0.0]],
	}
	for r: String in rows:
		var figs: Array[Figure] = []
		for i in 8:
			var d: Array = rows[r][i]
			var f := Figure.new()
			add_child(f)
			f.setup(d[1], d[0])
			f.position = Vector3((i - 3.5) * 1.05, 0, 0)
			f.rotation.y = PI + (0.5 if r != "lauf" else 1.1)
			f.act = d[2]
			f.hold(d[3], d[4])
			f.phase = 1.2
			for j in 50 + i * 7:
				f.tick(1.0 / 60.0, d[5])
			figs.append(f)
		for v in 2:
			var c := Vector3(-2.1 + v * 4.2, 0.92, 0)
			cam.position = c + Vector3(0, 0.45, 5.9)
			cam.look_at(c)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/m_%s_%d.png" % [out, r, v])
		for f in figs:
			f.free()
	await _winken(cam, out)
	var tris: int = (Folk.spec(0, "woman").far as Mesh).surface_get_array_len(0) / 3
	runner.check(true, "Studio fertig, %d Dreiecke je Person" % tris)


## Winken aus der Nähe: von vorn und von der Seite, je drei Augenblicke der Bewegung, dazu das Heben des Arms
func _winken(cam: Camera3D, out: String) -> void:
	var who := [["man", 2, ""], ["woman", 1, ""], ["elder", 0, "stick"], ["boy", 0, ""], ["woman", 2, "jug"]]
	for side: Array in [["vorn", PI], ["seite", PI * 0.5], ["heben", PI + 0.6]]:
		for step in 3:
			var figs: Array[Figure] = []
			for i in who.size():
				var f := Figure.new()
				add_child(f)
				f.setup(who[i][1], who[i][0])
				f.position = Vector3((i - 2.0) * 1.05, 0, 0)
				f.rotation.y = side[1]
				f.act = "idle" if side[0] == "heben" else "wave"
				f.hold(who[i][2] if who[i][2] == "stick" else "", "jug" if who[i][2] == "jug" else "")
				for j in 70 + (step * 14 if side[0] != "heben" else 0):
					f.tick(1.0 / 60.0, 0.0)
				if side[0] == "heben":
					f.act = "wave"
					for j in 6 + step * 6:
						f.tick(1.0 / 60.0, 0.0)
				figs.append(f)
			cam.position = Vector3(0, 1.25, 8.4)
			cam.look_at(Vector3(0, 1.1, 0))
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/winken_%s_%d.png" % [out, side[0], step])
			for f in figs:
				f.free()
