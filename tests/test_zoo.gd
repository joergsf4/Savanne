extends Node
## Tiere im Studio, jede Art in fünf Posen (nicht headless starten). -- zoo <Zielordner> [Art,Art...]

var runner: Node

const ALL := ["zebra", "giraffe", "elephant", "calf", "antelope", "buffalo", "cattle", "wildebeest", "lion", "lioness", "rhino", "hippo", "warthog", "goat",
	"croc", "meerkat", "ostrich", "flamingo", "vulture", "egret", "crane", "guinea", "roller"]


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[1] if a.size() > 1 else "res://out/shots"
	var kinds: Array = a[2].split(",") if a.size() > 2 else ALL
	DirAccess.make_dir_recursive_absolute(out)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.66, 0.78, 0.90)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.80, 0.84, 0.95)
	e.environment.ambient_light_energy = 0.55
	add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 0.65, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.80, 0.68, 0.42)
	pm.material = gm
	g.mesh = pm
	add_child(g)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 28
	cam.make_current()
	for k: String in kinds:
		var c := Fauna.make(k)
		add_child(c)
		c.set_seed(5)
		var bb := AABB((c.sp.far as Mesh).get_aabb())
		var sc := c.scale.y
		var size := maxf(bb.size.y, bb.size.z * (0.80 if k != "croc" else 0.5)) * sc
		var mid := Vector3(0, bb.get_center().y * sc, bb.get_center().z * sc)
		var bird: bool = c.sp.type == "bird"
		var tris: int = (c.sp.far as Mesh).surface_get_array_len(0) / 3
		for v in 5:
			c._mode_t = 1e9
			c._mode = 0
			c._aim = Vector2(-0.35, 0)
			c._one_leg = 0.0
			c.fear = 0.0
			c.air = 0.0
			var dir := Vector3(-1.0, 0.25, -0.75)
			var zoom := 1.0
			var sp := 0.0
			var n := 40
			var look := Vector3.INF
			match v:
				1:
					c._mode = 1
					n = 110
					dir = Vector3(-1, 0.12, -0.15)
					if k in ["lion", "lioness", "buffalo"]:
						c.want_lie = true
						n = 150
				2:
					sp = 0.45 * sqrt(float(c.sp.leg) * 9.8) * sc
					dir = Vector3(-1, 0.1, 0)
				3:
					sp = 2.6 * sqrt(float(c.sp.leg) * 9.8) * sc
					dir = Vector3(-1, 0.1, 0)
					c.fear = 1.0
					if bird and k != "ostrich":
						c.air = 1.0
						sp = 0.0
						dir = Vector3(-0.8, 0.45, -0.8)
						zoom = 1.5
				4:
					look = Vector3(-3, 1.2, -6)
					dir = Vector3(-0.35, 0.10, -1)
					zoom = 0.62
			for i in n:
				c.tick(1.0 / 60.0, sp, look)
			var head := mid
			if v == 4 and c.part.has("Head"):
				head = (c.part.Head as Node3D).global_position
			cam.position = head + dir.normalized() * size * 2.7 * zoom
			cam.look_at(head)
			c.want_lie = false
			for i in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/z_%s_%d.png" % [out, k, v])
			c.lie = 0.0
		print("   ", k, ": ", tris, " Dreiecke, ", c.part.size(), " Teile")
		c.free()
	runner.check(true, "Studio fertig")
