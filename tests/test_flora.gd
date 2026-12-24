extends "res://tests/test_shot.gd"
## Ansichten der Pflanzenwelt (nicht headless): -- flora <Ordner> <Seed> [Namen]
## Namen: schau, akazie, unter, hain, baobab, tot, busch, palme, schilf, wiese, rand, gegenlicht, nachtlicht


func stats(n: String) -> void:
	await grab(n)
	print("      %d Zeichenaufrufe, %d Dreiecke" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if not "zahlen" in OS.get_cmdline_user_args():
		return
	# Dreiecke je Modell in Sichtweite und Bildausschnitt (ohne Schattenläufe)
	var cam := get_viewport().get_camera_3d()
	var names := {}
	for k: String in Flora._cache:
		names[Flora._cache[k]] = k
	var sum := {}
	for mi: MultiMeshInstance3D in Game.terrain.find_children("*", "MultiMeshInstance3D", true, false):
		var b := mi.global_transform * mi.get_aabb()
		var dd := b.get_center().distance_to(cam.global_position)
		if dd < mi.visibility_range_begin or mi.visibility_range_end > 0.0 and dd > mi.visibility_range_end:
			continue
		var inside := true
		for pl in cam.get_frustum():
			var all := true
			for i in 8:
				all = all and pl.is_point_over(b.get_endpoint(i))
			inside = inside and not all
		if inside:
			var nm: String = names.get(mi.multimesh.mesh, "fels")
			sum[nm] = int(sum.get(nm, 0)) + mi.multimesh.instance_count * (mi.multimesh.mesh.get_faces().size() / 3)
	print("      ", sum)


## Standort mit den meisten Nachbarn derselben Art im Umkreis r
func dense(kind: String, r: float, want_n := 99) -> Vector3:
	var best := Vector3.ZERO
	var bn := -1
	for tile: Vector2i in main.world.scatter:
		if maxi(absi(tile.x), absi(tile.y)) > 4:
			continue
		var l: Array = (main.world.scatter[tile] as Dictionary).get(kind, [])
		for i in range(0, l.size(), 3):
			var p: Vector3 = (l[i] as Transform3D).origin
			var n := 0
			for t: Transform3D in l:
				if t.origin.distance_to(p) < r:
					n += 1
			if n > bn and n <= want_n:
				bn = n
				best = p
	return best


func eye(p: Vector3, off: Vector3, up: float) -> Vector3:
	var e := p + off
	e.y = maxf(main.world.height_at(e.x, e.z), main.world.water_level(e.x, e.z)) + up
	return e


func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1]
	only = a[3].split(",") if a.size() > 3 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(out)
	if "klein" in a:
		Game.small = true      # sparsames Bild wie auf dem Handy
	main = Main.new()
	main.skip_title = true
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	Game.new_game(a[2].to_int())
	main.begin({})
	await main.world_ready
	add_child(view)
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var w := main.world
	main.hud.visible = false
	Game.clock = 9.5
	if want("tempo"):
		# Rechenzeit für Gras: ganze Kachel und längstes Bild beim Überfahren
		var te := Game.terrain
		var t0 := Time.get_ticks_usec()
		for i in 20:
			var job := te._grass_begin(Vector2i(i % 5, i / 5))
			while not te._grass_fill(job, 50):
				pass
			te._grass_tile(job).queue_free()
		var one := (Time.get_ticks_usec() - t0) / 20000.0
		te.set_process(false)
		var worst := 0
		for i in 600:
			t0 = Time.get_ticks_usec()
			te._update_grass(Vector3(i * 0.4, 0, 40))
			if i > 60:
				worst = maxi(worst, Time.get_ticks_usec() - t0)
		te.set_process(true)
		var full := true
		var c := Vector2i(floori(599 * 0.4 / Terrain.GT), 1)
		for y in range(-te._grass_r, te._grass_r + 1):
			for x in range(-te._grass_r, te._grass_r + 1):
				full = full and te._grass.has(c + Vector2i(x, y))
		print("      Graskachel %.2f ms, längstes Bild %.2f ms, vollständig %s" % [one, worst / 1000.0, full])
	if want("schau") and ResourceLoader.exists("res://scripts/art/flora.gd"):
		var fl: GDScript = load("res://scripts/art/flora.gd")
		var o := Vector3(w.places[0].pos) + Vector3(0, 40, 0)
		var floor_m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(160, 160)
		floor_m.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.72, 0.62, 0.42)
		floor_m.material_override = sm
		floor_m.position = o
		add_child(floor_m)
		for lod in 2:
			for kind: String in fl.VARIANTS:
				var row := Node3D.new()
				add_child(row)
				var x := 0.0
				var gap: float = {"acacia": 11.0, "baobab": 13.0, "deadtree": 8.0, "palm": 8.0}.get(kind, 3.4)
				var n: int = fl.VARIANTS[kind]
				for i in n:
					var mi := MeshInstance3D.new()
					mi.mesh = fl.mesh(kind, i, lod)
					mi.material_override = Game.terrain._leaf
					row.add_child(mi)
					mi.position = o + Vector3((i - (n - 1) * 0.5) * gap, 0, 0)
					print("      %s %d Stufe %d: %d Dreiecke" % [kind, i, lod, mi.mesh.get_faces().size() / 3])
				free_cam(o + Vector3(0, gap * 0.35, gap * (0.55 + 0.45 * n)), o + Vector3(0, gap * 0.24, 0))
				await grab("schau_%s_%d" % [kind, lod])
				row.queue_free()
		floor_m.queue_free()
	for v: Array in [["akazie", "acacia", 40.0, 5, Vector3(9, 0, 10), 2.4, 3.6], ["unter", "acacia", 40.0, 5, Vector3(2.4, 0, 2.6), 1.5, 5.0], ["hain", "acacia", 60.0, 99, Vector3(34, 0, 30), 3.0, 3.0], ["baobab", "baobab", 90.0, 99, Vector3(-11, 0, 13), 2.4, 4.6], ["tot", "deadtree", 90.0, 99, Vector3(6, 0, 7), 2.2, 2.6], ["busch", "bush", 26.0, 99, Vector3(5, 0, 6), 1.9, 0.5], ["palme", "palm", 24.0, 99, Vector3(8, 0, 9), 2.4, 3.2], ["schilf", "reed", 9.0, 99, Vector3(5, 0, 6), 1.8, 0.6]]:
		if want(v[0]):
			var p := dense(v[1], v[2], v[3])
			await at(w.ground(p.x + 60, p.z + 60))
			free_cam(eye(p, v[4], v[5]), p + Vector3(0, v[6], 0))
			for i in 60:
				await get_tree().process_frame
			await stats(v[0])
	var r: PackedVector2Array = w.roads[0].pts
	var rb := r.size() / 2
	var bs := -INF
	for i in range(20, r.size() - 20, 6):
		var s := w._veg.get_noise_2d(r[i].x, r[i].y) + (1.0 if w.surf[w.idx(r[i].x + 7, r[i].y + 7)] == WorldGen.Surf.GRASS else 0.0)
		if s > bs:
			bs = s
			rb = i
	var q := r[rb]
	var d := (r[rb + 2] - r[rb - 2]).normalized()
	var sd := Vector2(-d.y, d.x)
	if want("wiese") or want("rand") or want("gegenlicht") or want("nachtlicht"):
		await at(w.ground(q.x, q.y), atan2(-d.x, -d.y))
		for i in 60:
			await get_tree().process_frame
	if want("wiese"):
		var g := q + sd * 16.0
		free_cam(w.ground(g.x, g.y) + Vector3(0, 1.3, 0), w.ground(g.x + sd.x * 9.0 + d.x * 4.0, g.y + sd.y * 9.0 + d.y * 4.0))
		await stats("wiese")
	if want("rand"):
		main.cam.make_current()
		await stats("rand")
	if want("gegenlicht"):
		Game.clock = 17.3
		var dc := main.find_children("*", "DirectionalLight3D", true, false)
		for i in 10:
			await get_tree().process_frame
		var b := (dc[0] as DirectionalLight3D).global_basis.z if not dc.is_empty() else Vector3.RIGHT
		b.y = 0.0
		var e := w.ground(q.x, q.y) + Vector3(0, 2.4, 0)
		free_cam(e, e + b.normalized() * 20.0 + Vector3(0, -2.0, 0))
		await stats("gegenlicht")
	if want("nachtlicht"):
		Game.clock = 21.5
		main.truck.lights = true
		main.cam.make_current()
		await stats("nachtlicht")
	Game.playing = false
