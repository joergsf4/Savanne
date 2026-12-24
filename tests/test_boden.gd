extends "res://tests/test_shot.gd"
## Ansichten der Untergründe aus Fahrerhöhe und von nahem (nicht headless starten).
## -- boden <Zielordner> <Seed> [Name,Name...]


## Mitte einer möglichst großen Fläche des Untergrunds
func spot(w: WorldGen, s: int, rd := 30.0) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var best := Vector3.ZERO
	var most := -1
	for i in 6000:
		var x := rng.randf_range(-1500, 1500)
		var z := rng.randf_range(-1500, 1500)
		var k := w.idx(x, z)
		if w.surf[k] != s or w.road_dist(x, z) < minf(rd, 23.0) or w.slope_at(x, z) > (9.0 if s == WorldGen.Surf.ROCK else 0.15):
			continue
		var n := 0
		for y in range(-8, 9, 2):
			for q in range(-8, 9, 2):
				if w.surf[k + y * WorldGen.N + q] == s:
					n += 1
		if n > most:
			most = n
			best = w.ground(x, z)
	return best


func pair(n: String, p: Vector3, f := Vector3(0, 0, -1)) -> void:
	var w := main.world
	var a := p - f * 7.0
	free_cam(w.ground(a.x, a.z) + Vector3(0, 2.8, 0), p + f * 6.0)
	await grab(n)
	a = p - f * 1.4
	free_cam(w.ground(a.x, a.z) + Vector3(0, 1.4, 0), p + f * 0.6)
	await grab(n + "_nah")


func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1]
	var sd := a[2].to_int() if a.size() > 2 else 3
	if a.size() > 3:
		only = a[3].split(",")
	DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.new_game(sd)
	main.begin({})
	await main.world_ready
	add_child(view)
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var w := main.world
	(main.hud as Hud).visible = false
	Game.clock = 10.0
	if want("abendlicht"):
		Game.clock = 17.9
	if want("nachtlicht"):
		Game.clock = 22.0
	for k: Array in [["gras", WorldGen.Surf.GRASS], ["lehm", WorldGen.Surf.EARTH], ["sand", WorldGen.Surf.SAND]]:
		if want(k[0]):
			var p := spot(w, k[1])
			await at(p + Vector3(0, 0, -14))
			await pair(k[0], p)
	if want("schlamm"):
		var m: Dictionary = w.muds[-1]
		await at((m.pos as Vector3) + Vector3(25, 0, 0))
		await pair("schlamm", m.pos)
	if want("schlammspur"):
		await at((w.muds[0].pos as Vector3) + Vector3(25, 0, 0))
		await pair("schlammspur", w.muds[0].pos)
	for k in 2:
		var n: String = ["hauptpiste", "nebenpiste"][k]
		if want(n):
			var r: Dictionary = w.roads.filter(func(x: Dictionary) -> bool: return x.kind == k and (x.pts as PackedVector2Array).size() > 40)[0]
			var i: int = r.pts.size() / 2
			var q: Vector2 = r.pts[i]
			var d := ((r.pts[i + 1] as Vector2) - (r.pts[i - 1] as Vector2)).normalized()
			await at(w.ground(q.x + d.x * 30, q.y + d.y * 30))
			await pair(n, w.ground(q.x, q.y), Vector3(d.x, 0, d.y))
	if want("kreuzung"):
		var q: Vector2 = w.roads[1].pts[0]
		var p := w.ground(q.x, q.y)
		free_cam(p + Vector3(16, 16, 22), p)
		await at(p + Vector3(40, 0, 0))
		await grab("kreuzung")
	if want("fels"):
		var g: Dictionary = w.peaks[0]
		var p: Vector3 = g.pos
		var e := w.ground(p.x + 190, p.z + 60)
		free_cam(e + Vector3(0, 4, 0), w.ground(p.x + 60, p.z) + Vector3(0, 12, 0))
		await grab("fels")
		var q := spot(w, WorldGen.Surf.ROCK)
		var nn := w.normal_at(q.x, q.z)
		free_cam(q + Vector3(nn.x, 0.4, nn.z) * 16.0 + Vector3(0, 3, 0), q)
		await grab("fels_nah")
	if want("ufer"):
		var l: Dictionary = w.waters[0]
		var p: Vector3 = l.pos
		var e := w.ground(p.x + float(l.r) + 9.0, p.z)
		free_cam(e + Vector3(0, 2.5, 0), p + Vector3(float(l.r) * 0.6, 0, -8))
		await grab("ufer")
	if want("flussufer"):
		var z := 140.0
		var j := w.idx(0, z) / WorldGen.N
		var x := w._river_x[j] + w._river_w[j] / w._river_c[j]
		free_cam(w.ground(x + 9, z + 8) + Vector3(0, 2.5, 0), Vector3(x, w._river_h[j], z - 5))
		await grab("flussufer")
	if want("platz"):
		var p := w.place_of_kind("village")
		await at(w.ground(p.pos.x + 9, p.pos.z + 9))
		await pair("platz", w.ground(p.pos.x + 12, p.pos.z + 16))
	if want("spuren"):
		for k: Array in [["gras", WorldGen.Surf.GRASS], ["lehm", WorldGen.Surf.EARTH], ["sand", WorldGen.Surf.SAND], ["schlamm", -1]]:
			var p: Vector3 = w.muds[0].pos + Vector3(0, 0, 6) if k[1] == -1 else spot(w, k[1])
			await at(p)
			main.truck.in_gas = 0.5
			for i in (150 if k[1] == -1 else 330):
				main.truck.in_steer = sin(i * 0.015) * 0.3
				await get_tree().physics_frame
			main.truck.in_gas = 0.0
			main.truck.in_steer = 0.0
			var t := main.truck.global_transform
			free_cam(t * Vector3(1.6, 2.3, 7.5), t * Vector3(0, -0.5, 0))
			await grab("spur_" + str(k[0]))
	if want("scheinwerfer"):
		main.cam.make_current()
		main.truck.lights = true
		var r: Dictionary = w.roads[0]
		var i: int = r.pts.size() / 2
		var q: Vector2 = r.pts[i]
		var d: Vector2 = r.pts[i + 1] - r.pts[i - 1]
		for u: Array in [["daemmer", 19.1], ["nacht", 22.0]]:
			Game.clock = u[1]
			await at(w.ground(q.x, q.y), atan2(-d.x, -d.y))
			await grab("licht_" + str(u[0]))
		var m: Vector3 = w.muds[0].pos
		await at(m + Vector3(0, 0, 16))
		await grab("licht_schlamm")
	if want("messen"):
		await _measure(w)


## Bodenshader im selben Bild abwechselnd gegen einen anderen Stand messen (Umgebungsvariable BODEN_ALT = Datei)
func _measure(w: WorldGen) -> void:
	Engine.max_fps = 0
	var mats: Array[ShaderMaterial] = []
	var neu: ShaderMaterial = Game.terrain._chunks[0].n.material_override
	mats.append(neu)
	var alt := ShaderMaterial.new()
	alt.shader = Shader.new()
	alt.shader.code = FileAccess.get_file_as_string(OS.get_environment("BODEN_ALT"))
	for k: String in ["hmap", "cmap", "csoft", "rmap", "coarse", "fine"]:
		alt.set_shader_parameter(k, neu.get_shader_parameter(k))
	mats.append(alt)
	var q: Vector2 = w.roads[0].pts[w.roads[0].pts.size() / 2]
	var p := w.ground(q.x, q.y)
	await at(p)
	for k: String in ["Piste", "Boden", "Weit", "Schlamm"]:
		match k:
			"Piste": free_cam(p + Vector3(0, 3, 6), p + Vector3(0, 0, -8))
			"Boden": free_cam(p + Vector3(9, 3, 2), p + Vector3(9, 0, 0))
			"Weit": free_cam(p + Vector3(0, 60, 0), p + Vector3(-300, 0, -200))
			"Schlamm": free_cam((w.muds[-1].pos as Vector3) + Vector3(0, 3, 2), w.muds[-1].pos)
		var sum: Array[PackedFloat32Array] = [[], []]
		for r in 36:
			for c in Game.terrain._chunks:
				(c.n as MeshInstance3D).material_override = mats[r % 2]
			for i in 6:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for i in 16:
				await get_tree().process_frame
			sum[r % 2].append((Time.get_ticks_usec() - t0) / 16000.0)
		for a in sum:
			a.sort()
		print("   Messung %s: neu %.2f / %.2f ms, alt %.2f / %.2f ms (schnellstes Viertel / Median je Bild)" % [k, sum[0][4], sum[0][9], sum[1][4], sum[1][9]])
