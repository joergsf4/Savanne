extends Node
## Himmel allein, ohne Welt (nicht headless starten).
## -- himmel <Ordner> [Uhrzeit:Tag:Azimut:Höhe:Bildwinkel,...]   Azimut 0 = Norden, 90 = Osten

var runner: Node


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[1] if a.size() > 1 else "res://out/himmel"
	DirAccess.make_dir_recursive_absolute(out)
	var list := (a[2] if a.size() > 2 else "9:3:60:18:60,12.5:5:200:25:70,17.7:3:270:12:60,18.6:3:270:12:60,19.4:7:280:15:60,21:7:180:35:75,1:7:200:45:80").split(",")
	var t0 := Time.get_ticks_msec()
	var dc := DayCycle.new()
	var c := Camera3D.new()
	c.far = 4200.0
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8000, 8000)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.62, 0.50, 0.30)
	g.material_override = gm
	g.position.y = -3.0
	get_tree().root.add_child.call_deferred(dc)
	add_child(g)
	add_child(c)
	c.make_current()
	await get_tree().process_frame
	print("   Aufbau %d ms" % (Time.get_ticks_msec() - t0))
	if a.size() > 3:
		# Reine Rechenzeit je Bild, ohne Bildratengrenze
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in list.size():
		var p := list[i].split_floats(":")
		Game.clock = p[0]
		Game.day = int(p[1])
		dc.apply()
		c.fov = p[4]
		c.rotation = Vector3(deg_to_rad(p[3]), -deg_to_rad(p[2]), 0)
		var n0 := Time.get_ticks_usec()
		var worst := 0
		var gpu := 0.0
		var vps: Array[RID] = [get_viewport().get_viewport_rid()]
		for x: SubViewport in dc.find_children("*", "SubViewport", true, false):
			vps.append(x.get_viewport_rid())
		for x in vps:
			RenderingServer.viewport_set_measure_render_time(x, true)
		for f in 70:
			var q := Time.get_ticks_usec()
			await get_tree().process_frame
			if f > 40:
				for x in vps:
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(x) / 29.0
			worst = maxi(worst, Time.get_ticks_usec() - q)
		print("   %s: im Mittel %.1f ms, höchstens %.1f ms je Bild, GPU %.2f ms" % [list[i], (Time.get_ticks_usec() - n0) / 70000.0, worst / 1000.0, gpu])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%02d.png" % [out, i])
	dc.queue_free()
