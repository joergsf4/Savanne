extends Node
## Mehrere Seeds: gleiche Karte bei gleichem Seed, Orte erreichbar und eben, Kollision passt zum Raster.

var runner: Node


func run() -> void:
	var n := 20
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		n = a[1].to_int()
	for s in range(1, n + 1):
		var t0 := Time.get_ticks_msec()
		var w := WorldGen.new(s)
		w.generate()
		var ms := Time.get_ticks_msec() - t0
		var bad: Array[String] = []
		for p in w.places:
			if not w.reachable(p.pos):
				bad.append("%s nicht erreichbar" % p.name)
			var nx := w._spread(Vector2(p.pos.x, p.pos.z), float(p.r) * 0.8)
			if nx > 6.0:
				bad.append("%s uneben (%.1f m)" % [p.name, nx])
			if w.river_dist(p.pos.x, p.pos.z) < 100.0:
				bad.append("%s im Fluss" % p.name)
			var road := INF
			for r in w.roads:
				for q: Vector2 in r.pts:
					road = minf(road, q.distance_to(Vector2(p.pos.x, p.pos.z)))
			if road > 30.0:
				bad.append("%s ohne Straße (%.0f m)" % [p.name, road])
		var steep := 0.0
		var length := 0.0
		for r in w.roads:
			var pts: PackedVector2Array = r.pts
			for i in range(0, pts.size() - 4, 4):
				var l := pts[i].distance_to(pts[i + 4])
				length += l
				if l > 6.0:
					steep = maxf(steep, absf(w.height_at(pts[i].x, pts[i].y) - w.height_at(pts[i + 4].x, pts[i + 4].y)) / l)
		if steep > 0.40:
			bad.append("Piste zu steil: %.0f %%" % (steep * 100))
		if w.places.filter(func(p: Dictionary) -> bool: return p.kind == "fuel").size() != 2:
			bad.append("Tankstellen fehlen")
		if w.waters.is_empty() or w.muds.size() < 6 or w.herd_spots.size() < 6:
			bad.append("zu wenig Wasser/Schlamm/Herden")
		runner.check(bad.is_empty(), "Seed %d: %d ms, %d Orte, %.1f km Pisten, max. %.0f %%, %d Wasser, %d Schlamm, %d Herden, %d Gipfel %s" % [s, ms, w.places.size(), length / 1000.0, steep * 100, w.waters.size(), w.muds.size(), w.herd_spots.size(), w.peaks.size(), ", ".join(bad)])
		if s == 1:
			var w2 := WorldGen.new(1)
			w2.generate()
			runner.check(w2.heights == w.heights and w2.surf == w.surf and str(w2.places) == str(w.places), "gleicher Seed, gleiche Karte")
			await _collision(w)


func _collision(w: WorldGen) -> void:
	Game.world = w
	var t := Terrain.new()
	add_child(t)
	t.world = w
	t._collision()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sp := (get_tree().root as Window).world_3d.direct_space_state
	var worst := 0.0
	var rng := RandomNumberGenerator.new()
	for i in 3000:
		var x := rng.randf_range(-1900, 1900)
		var z := rng.randf_range(-1900, 1900)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 600, z), Vector3(x, -300, z)))
		if h.is_empty():
			worst = INF
		else:
			worst = maxf(worst, absf((h.position as Vector3).y - w.height_at(x, z)))
	runner.check(worst < 0.06, "Kollision passt zur Höhenfunktion (größte Abweichung %.3f m)" % worst)
	t.queue_free()
