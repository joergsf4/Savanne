extends "res://tests/test_game.gd"
## Gegenverkehr und Hupe. -- verkehr <begegnung|sperre|strecken|ablauf|hupe> [Seed]
## Mit Fenster: -- verkehr bilder <Ordner>

var tf: Traffic


func put(p: PackedVector2Array, i: int) -> void:
	var d := p[i + 1] - p[i - 1]
	main.truck.reset_to(main.world.ground(p[i].x, p[i].y), atan2(-d.x, -d.y))
	Game.terrain.update_colliders(main.truck.global_position)


## Bis zu n Stellen auf den Pisten, an denen ein Wagen entgegenkommen kann
func spots(n: int) -> Array:
	var out: Array = []
	for r in main.world.roads:
		var l: PackedVector2Array = r.pts
		for i in range(8, l.size() - 8, 40):
			put(l, i)
			var path := tf.route()
			if not path.is_empty():
				out.append([l, i, path])
				break
		if out.size() >= n:
			break
	return out


func send(path: PackedVector2Array, k: String) -> Oncoming:
	var c := Oncoming.new()
	main.root.add_child(c)
	c.setup(main.world, path, k, 5)
	tf.car = c
	return c


func gap(c: Oncoming) -> float:
	var best := INF
	var bodies: Array = [[main.truck, 0.86, 2.2]]
	if main.truck.trailer != null:
		bodies.append([main.truck.trailer, 0.85, 1.5])
	for b: Array in bodies:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 0.0, 1.0]:
				var l := c.global_transform.affine_inverse() * ((b[0] as Node3D).global_transform * Vector3(x * float(b[1]), 0.5, z * float(b[2])))
				best = minf(best, Vector2(maxf(absf(l.x) - c._hw, 0.0), maxf(absf(l.z) - c._half, 0.0)).length())
	return best


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var part := a[1] if a.size() > 1 else "begegnung"
	await boot(int(a[2]) if a.size() > 2 and a[2].is_valid_int() else 3)
	tf = main.traffic
	tf._rng.seed = 4
	runner.check(not tf.on and tf.car == null, "In Tests ist der Verkehr aus")
	await call("_" + part)
	Game.playing = false


## Fährt mittig auf der Piste entgegen, mit und ohne Anhänger
func _begegnung() -> void:
	var t := main.truck
	var n := 0
	for s: Array in spots(6):
		var k: String = TrafficModel.KINDS[n % 3]
		put(s[0], s[1])
		if n >= 3:
			t.attach_trailer("bricks", 850.0)
		n += 1
		pts = s[0]
		pi_ = s[1]
		var c := send(s[2], k)
		var d0 := WorldGen.flat_dist(c.global_position, t.global_position)
		var near := INF
		var top := 0.0
		var off := 0.0
		var cond := t.condition
		for i in 120 * 45:
			await get_tree().physics_frame
			var here := Vector2(t.global_position.x, t.global_position.z)
			while pi_ < pts.size() - 1 and pts[pi_].distance_to(here) < 9.0:
				pi_ += 1
			t.in_steer = steer_to(pts[pi_])
			t.in_gas = clampf((45.0 - t.speed_kmh()) * 0.12, 0.0, 1.0)
			t.in_brake = 0.4 if t.speed_kmh() > 55.0 else 0.0
			near = minf(near, gap(c))
			top = maxf(top, c.v * 3.6)
			off = maxf(off, main.world.road_dist(c.global_position.x, c.global_position.z))
			if c.met and WorldGen.flat_dist(c.global_position, t.global_position) > 40.0 or pi_ >= pts.size() - 1:
				break
		runner.check(d0 > 200.0 and c.met and near > 0.3 and off < 5.2 and cond - t.condition < 1.0, "%s%s: erscheint %.0f m voraus, fährt bis %.0f km/h, vorbei mit %.2f m Abstand, höchstens %.1f m neben der Mitte" % [k, " gegen Anhänger" if t.trailer != null else "", d0, top, near, off])
		if t.trailer != null:
			var tl := t.trailer
			t.detach_trailer()
			tl.queue_free()
		c.queue_free()
		await get_tree().physics_frame


## Der Spieler steht im Weg: anhalten, hupen, wenn Platz ist vorbei. Baumstamm: anhalten.
func _sperre() -> void:
	var t := main.truck
	var s: Array = spots(1)[0]
	for x: float in [0.0, 1.6, -1.8, 99.0]:
		var log_ := x > 50.0
		put(s[0], s[1])
		var d: Vector2 = ((s[0] as PackedVector2Array)[s[1] + 1] - (s[0] as PackedVector2Array)[s[1] - 1]).normalized()
		var p := t.global_position + Vector3(-d.y, 0, d.x) * (0.0 if log_ else x)
		t.reset_to(main.world.ground(p.x, p.z), atan2(-d.x, -d.y) + (PI * 0.5 if x == 0.0 else 0.0))
		t.in_hand = 1.0
		t.in_gas = 0.0
		t.in_brake = 0.0
		t.in_steer = 0.0
		var c := send(s[2], "taxi")
		var body: StaticBody3D
		if log_:
			body = StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = Vector3(9.0, 1.2, 1.0)
			body.add_child(cs)
			main.root.add_child(body)
			body.global_position = main.world.ground(c.point(120.0).x, c.point(120.0).y)
			body.rotation.y = atan2(-c._dir(120.0).x, -c._dir(120.0).y)
		var near := INF
		for i in 120 * 75:
			await get_tree().physics_frame
			near = minf(near, gap(c))
			if c.met and WorldGen.flat_dist(c.global_position, t.global_position) > 25.0 or c.blocked > 12.0:
				break
		if log_:
			runner.check(c.v < 0.1 and c.at > 100.0 and c.at < 119.0 and c.honks > 0, "Hindernis auf der Piste: hält davor (%.0f m) und hupt %d mal" % [c.at, c.honks])
			body.queue_free()
		elif x == 0.0:
			runner.check(near > 0.8 and (c.met or c.honks > 0), "Quer gestellt: Abstand %.2f m, %s, hupt %d mal" % [near, "fährt vorbei" if c.met else "wartet", c.honks])
		else:
			runner.check(c.met and near > 0.3, "Spieler steht %.1f m neben der Mitte: fährt mit %.2f m Abstand vorbei" % [x, near])
		c.queue_free()
		await get_tree().physics_frame


## Mehrere Karten: überall findet sich eine brauchbare Strecke
func _strecken() -> void:
	var ok := 0
	var all := 0
	var least := INF
	for r in main.world.roads:
		var l: PackedVector2Array = r.pts
		for i in range(6, l.size() - 6, 12):
			put(l, i)
			var path := tf.route()
			all += 1
			if path.is_empty():
				continue
			ok += 1
			least = minf(least, path[0].distance_to(l[i]))
			var jump := 0.0
			for j in range(1, path.size()):
				jump = maxf(jump, path[j].distance_to(path[j - 1]))
			if jump > 26.0:
				runner.check(false, "Lücke von %.0f m in der Strecke" % jump)
	runner.check(ok * 6 > all and least > 200.0, "Von %d Stellen passt es an %d, nächster Start %.0f m" % [all, ok, least])


## Bestellung je Auftrag, Abräumen, Verfolgungsjagd
func _ablauf() -> void:
	var t := main.truck
	tf.on = true
	runner.check(not tf.due, "Ohne Auftrag kommt keiner")
	var q := Game.quests.offers_for(main.world.places[0])[0]
	Game.quests.start(q)
	runner.check(tf.due, "Mit dem Auftrag ist einer bestellt")
	tf._from = t.odometer
	var s: Array = spots(1)[0]
	put(s[0], s[1])
	await get_tree().create_timer(1.0).timeout
	runner.check(tf.car == null, "Im Stand kommt keiner")
	pts = s[0]
	pi_ = s[1]
	var longest := 0.0
	for i in 120 * 60:
		await get_tree().physics_frame
		var here := Vector2(t.global_position.x, t.global_position.z)
		while pi_ < pts.size() - 1 and pts[pi_].distance_to(here) < 9.0:
			pi_ += 1
		t.in_steer = steer_to(pts[pi_])
		t.in_gas = clampf((45.0 - t.speed_kmh()) * 0.12, 0.0, 1.0)
		if tf.seen > 0:
			break
	runner.check(tf.seen == 1 and is_instance_valid(tf.car) and not tf.due, "Unterwegs kommt genau einer")
	var c := tf.car
	put(s[0], s[1])
	t.in_gas = 0.0
	t.in_steer = 0.0
	t.in_hand = 1.0
	for i in 120 * 70:
		await get_tree().physics_frame
		if not is_instance_valid(c):
			break
		longest = WorldGen.flat_dist(c.global_position, t.global_position)
	runner.check(not is_instance_valid(c) and tf.car == null and tf.seen == 1, "Danach verschwindet er in %.0f m Entfernung" % longest)


func _hupe() -> void:
	var t := main.truck
	var said := [0]
	Game.honked.connect(func(_p: Vector3) -> void: said[0] += 1)
	t.honk(true, 0.01)
	runner.check(t.horn and said[0] == 1, "Hupe ertönt beim Drücken")
	for i in 100:
		t.honk(true, 0.01)
	runner.check(said[0] == 2, "Beim Halten ruft sie alle 0,6 s")
	for i in 30:
		t.honk(false, 0.01)
	runner.check(not t.horn, "Danach ist Ruhe")
	# Freie Herde läuft weg, eine getriebene trabt nur an
	var free: Herd = null
	for h: Herd in Game.quests.herds:
		if h.kind in ["zebra", "antelope", "wildebeest"]:
			free = h
			break
	var far := 40.0
	while free.nearest(free.center() + Vector3(far, 0, 0)) < 45.0:
		far += 2.0
	t.reset_to(main.world.ground(free.center().x + far, free.center().z), 0.0)
	Game.terrain.update_colliders(t.global_position)
	t.in_hand = 1.0
	for i in 240:
		await get_tree().physics_frame
	runner.check(not free.fleeing(), "%s bleiben ruhig, solange der Wagen steht" % free.kind)
	Game.honked.emit(t.global_position)
	var ran := false
	for i in 120:
		await get_tree().physics_frame
		ran = ran or free.fleeing()
	runner.check(ran, "Hupen scheucht sie auf")
	for i in 120 * 14:
		await get_tree().physics_frame
	runner.check(not free.fleeing(), "Sie beruhigen sich wieder")
	free.goal = free.center() + Vector3(-80, 0, 0)
	var c0 := free.center()
	for i in 6:
		Game.honked.emit(free.center() + Vector3(20, 0, 0))
		for j in 72:
			await get_tree().physics_frame
	runner.check(not free.fleeing() and free.center().x < c0.x - 2.0, "Getriebene Tiere trotten weiter (%.1f m)" % (c0.x - free.center().x))
	free.goal = Vector3.INF
	# Gegenverkehr antwortet
	var s: Array = spots(1)[0]
	put(s[0], s[1])
	var c := send(s[2], "laster")
	c.at = 200.0
	for i in 60:
		await get_tree().physics_frame
	var n := c.honks
	Game.honked.emit(c.global_position + Vector3(30, 0, 0))
	for i in 120:
		await get_tree().physics_frame
	runner.check(c.honks == n + 1, "Gegenverkehr hupt zurück")
	# Leute: Kinder kommen, Wartende winken
	var life: VillageLife
	for l: VillageLife in get_tree().get_nodes_in_group("village_life"):
		if l.place.info.kind == "village":
			life = l
			break
	Game.clock = 10.0
	t.reset_to(main.world.floor_at(life.place.yard_pos.x, life.place.yard_pos.z), 0.0)
	Game.terrain.update_colliders(t.global_position)
	for i in 240:
		await get_tree().physics_frame
	for p in life.folk:
		p.cool = 99.0
		p.greet = 0.0
	Game.honked.emit(life.folk.filter(func(p: Dictionary) -> bool: return p.kid)[0].pos)
	runner.check(life.folk.any(func(p: Dictionary) -> bool: return p.kid and p.cool <= 0.0), "Kinder im Dorf hören die Hupe")


## Alle drei Wagen aus der Nähe, Tag und Nacht, dazu eine Begegnung
func _bilder() -> void:
	var dir := OS.get_cmdline_user_args()[2]
	DirAccess.make_dir_recursive_absolute(dir)
	main.hud.visible = false
	var cam := Camera3D.new()
	main.root.add_child(cam)
	var s: Array = spots(1)[0]
	for h: float in [10.0, 20.5]:
		Game.clock = h
		for k in TrafficModel.KINDS:
			put(s[0], s[1])
			var c := send(s[2], k)
			c.at = c.length() * 0.3
			for i in 90:
				await get_tree().physics_frame
			for v: Array in [["vorn", Vector3(-3.6, 2.0, -6.0)], ["hinten", Vector3(4.4, 2.6, 6.0)]]:
				cam.fov = 50.0
				cam.make_current()
				for i in 6:
					await get_tree().process_frame
					cam.look_at_from_position(c.global_transform * (v[1] as Vector3), c.global_position + Vector3(0, 1.0, 0))
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/%s_%s_%d.jpg" % [dir, k, v[0], int(h)])
			c.queue_free()
	Game.clock = 10.0
	main.cam.make_current()
	put(s[0], s[1])
	var c := send(s[2], "laster")
	for i in 120 * 60:
		await get_tree().physics_frame
		var d := WorldGen.flat_dist(c.global_position, main.truck.global_position)
		for x: float in [250.0, 90.0, 22.0]:
			if absf(d - x) < 0.06 and not c.met:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/fahrt_%d.jpg" % [dir, int(x)])
		if c.met:
			break
