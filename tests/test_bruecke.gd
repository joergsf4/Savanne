extends "res://tests/test_quests.gd"
## Brücken: Absperrung vor dem Bau, Überfahrt danach. Aufruf: bruecke [Seed] [Fahrzeug] [Brücke 0|1]


## Geradeaus von einem Ufer zum anderen, liefert was unterwegs geschah
func cross(bw: BridgeWork, from: int, kmh: float) -> Dictionary:
	var t := main.truck
	var s: Vector3 = (bw.info.sides[from] as Dictionary).pos
	var e: Vector3 = (bw.info.sides[1 - from] as Dictionary).pos
	var d := ((e - s) * Vector3(1, 0, 1)).normalized()
	var st := s - d * 7.0
	var yaw := atan2(-d.x, -d.z)
	await put(main.world.ground(st.x, st.z), yaw)
	t.in_hand = 0.0
	var stuck := 0.0
	var r := {"low": INF, "jolt": 0.0, "side": 0.0, "wade": 0.0, "t": 0.0, "there": false, "tilt": 1.0}
	var was := t.linear_velocity
	var goal := s.distance_to(e) + 14.0
	for i in 120 * 30:
		var p := t.global_position
		var along := (p - st).dot(d)
		var off := (p - st).dot(d.cross(Vector3.UP))
		var h := (-t.global_basis.z).signed_angle_to(d, Vector3.UP)
		t.in_steer = clampf(-h * 2.0 - off * 0.12, -1, 1)
		t.in_gas = 0.8 if t.speed_kmh() < kmh else 0.0
		t.in_brake = 0.0
		if absf((p - bw.position).dot(d)) < float(bw.info.len) * 0.5 - 1.0:
			r.low = minf(r.low, p.y - bw.position.y)
			r.side = maxf(r.side, absf((p - bw.position).dot(d.cross(Vector3.UP))))
		r.wade = maxf(r.wade, t.wade)
		r.tilt = minf(r.tilt, t.global_basis.y.y)
		if i > 60:
			r.jolt = maxf(r.jolt, absf(t.linear_velocity.y - was.y) * 120.0)
		was = t.linear_velocity
		r.t = i / 120.0
		if along > goal:
			r.there = true
			break
		stuck = stuck + 1.0 / 120.0 if i > 240 and t.speed_kmh() < 1.0 else 0.0
		if stuck > 2.0:
			break
		await get_tree().physics_frame
	t.in_gas = 0.0
	t.in_brake = 1.0
	for i in 200:
		await get_tree().physics_frame
	t.in_brake = 0.0
	return r


func run() -> void:
	var a := OS.get_cmdline_user_args()
	await boot(a[1].to_int() if a.size() > 1 else 3)
	var w := main.world
	if a.size() > 2 and a[2] == "laden":
		await _load_there(a[1].to_int())
		return
	if a.size() > 3 and a[3] == "bilder":
		await _pics(a)
		return
	var car := a[2] if a.size() > 2 else "gelaende"
	if car != "gelaende":
		main.truck.become(car)
	var qm := Game.quests
	qm._next_radio = 1e9
	runner.check(qm.bridges.size() == 2, "zwei Brückenstellen")
	for bw: BridgeWork in ([qm.bridges[a[3].to_int()]] if a.size() > 3 else qm.bridges):
		var r := await cross(bw, 0, 30.0)
		runner.check(not r.there and r.wade < 0.05, "%s: Absperrung hält (nach %.0f s, Wasser %.2f m, Zustand danach %.0f %%)" % [bw.info.name, r.t, r.wade, main.truck.condition])
		main.truck.condition = 100.0
		for st in range(1, 8):
			bw.build(st)
		await tick(3)
		for tow: bool in ([true] if a.size() > 4 else [false, true] if car in ["gelaende", "pickup", "berge", "safari"] else [false]):
			if a.size() > 4 and not tow:
				continue
			for kmh: float in ([60.0] if a.size() > 4 else [18.0, 60.0]):
				for from in 2:
					if tow:
						main.truck.detach_trailer()
						for n in get_tree().get_nodes_in_group("leftover"):
							n.queue_free()
					var side: Dictionary = bw.info.sides[from]
					await put(side.pos, 0.0)
					r = {}
					if tow:
						r = await _towed(bw, from, kmh)
					else:
						r = await cross(bw, from, kmh)
					runner.check(r.there and r.wade < 0.01 and r.low > -0.2 and r.tilt > 0.9, "%s%s %d km/h Richtung %d: %.1f s, tiefster Punkt %.2f, seitlich %.2f, Stoß %.0f m/s²" % [bw.info.name, " mit Anhänger" if tow else "", int(kmh), from, r.t, r.low, r.side, r.jolt])
		main.truck.detach_trailer()
		# Mitten auf der Brücke umkippen und aufrichten, Fahrzeug wechseln
		var c := bw.position + Vector3(0, 1.0, 0)
		var yaw := atan2(-bw.info.dir.x, -bw.info.dir.z) as float
		main.truck.reset_to(c, yaw)
		await tick(60)
		main.truck.set_upright()
		await tick(90)
		runner.check(absf(main.truck.global_position.y - bw.position.y) < 1.2 and main.truck.wade == 0.0, "Aufrichten auf der Brücke: Höhe %.2f" % (main.truck.global_position.y - bw.position.y))
		main.truck.become("pickup" if car != "pickup" else "gelaende")
		await tick(90)
		runner.check(absf(main.truck.global_position.y - bw.position.y) < 1.2, "Fahrzeugwechsel auf der Brücke: Höhe %.2f" % (main.truck.global_position.y - bw.position.y))
		main.truck.become(car)


func _towed(bw: BridgeWork, from: int, kmh: float) -> Dictionary:
	var s: Vector3 = (bw.info.sides[from] as Dictionary).pos
	var e: Vector3 = (bw.info.sides[1 - from] as Dictionary).pos
	var d := ((e - s) * Vector3(1, 0, 1)).normalized()
	var p := s - d * 7.0
	await put(main.world.ground(p.x, p.z), atan2(-d.x, -d.z))
	main.truck.attach_trailer("bricks", 900.0)
	await tick(30)
	return await cross(bw, from, kmh)


## Bilder aller Baustufen: bruecke <Seed> <Ordner> bilder [Uhrzeit]
func _pics(a: PackedStringArray) -> void:
	Game.clock = float(a[4]) if a.size() > 4 else 10.0
	main.hud.visible = false
	var v := Camera3D.new()
	v.far = 4000.0
	v.fov = 55.0
	main.root.add_child(v)
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for bw: BridgeWork in Game.quests.bridges:
		var s: Vector3 = bw.drop()
		var out: Vector3 = ((s - bw.position) * Vector3(1, 0, 1)).normalized()
		var side := out.cross(Vector3.UP)
		if (bw.camp - s).dot(side) < 0.0:
			side = -side
		await put(s + out * 6.0, atan2(out.x, out.z))
		print("   Lager ", (bw.camp - s).dot(out), " / ", (bw.camp - s).dot(side), " Höhe ", bw.camp.y - s.y)
		for st: int in ([4, 7] if a.size() > 5 else [0, 2, 4, 5, 6, 7]):
			bw.build(st)
			v.look_at_from_position(bw.position + out * 34.0 + side * 24.0 + Vector3(0, 13, 0), bw.position + out * 10.0)
			v.make_current()
			await tick(40)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/b%d_%d.jpg" % [a[2], bw.info.id, st])
			if st == 4:
				v.look_at_from_position(bw.camp + side * -9.0 - out * 7.0 + Vector3(0, 4.0, 0), bw.camp + Vector3(0, 0.7, 0))
				await tick(400)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/b%d_4c.jpg" % [a[2], bw.info.id])
		main.truck.reset_to(bw.position + Vector3(0, 0.4, 0), atan2(out.x, out.z))
		v.look_at_from_position(bw.position + out * 9.0 + side * 15.0 + Vector3(0, 1.0, 0), bw.position + Vector3(0, 0.4, 0))
		await tick(60)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/b%d_8.jpg" % [a[2], bw.info.id])


## Auf der Brücke speichern und neu laden, danach unter ihr hindurchfahren
func _load_there(sd: int) -> void:
	var qm := Game.quests
	for n in 2:
		var id := "b%d" % n
		qm.salts["intro"] = 3
		qm.campaign.advance(id, 7)
	qm.show_sites()
	await tick(5)
	for n in 2:
		var bw := qm.bridges[n]
		var yaw := atan2(-bw.info.dir.x, -bw.info.dir.z) as float
		var mid := bw.position
		main.truck.reset_to(mid + Vector3(0, 0.6, 0), yaw)
		var hs: Array = []
		for i in 6:
			await tick(80)
			hs.append(snappedf(main.truck.global_position.y - mid.y, 0.01))
		print("   Höhe setzt sich: ", hs, " Lage ", main.truck.global_basis.y)
		var h := main.truck.global_position.y - mid.y
		var path := "user://test_%d.dat" % OS.get_process_id()
		Game.save_game(path)
		var d := Game.read_save(path)
		DirAccess.remove_absolute(path)
		main.leave()
		await tick(5)
		Game.new_game(sd)
		main.begin(d)
		await main.world_ready
		hs = []
		for i in 6:
			await tick(80)
			hs.append(snappedf(main.truck.global_position.y - mid.y, 0.01))
		print("   nach dem Laden: ", hs, " Lage ", main.truck.global_basis.y)
		var h2 := main.truck.global_position.y - mid.y
		runner.check(absf(h2 - h) < 0.15 and WorldGen.flat_dist(main.truck.global_position, mid) < 1.0 and main.truck.wade == 0.0, "%s: nach dem Laden wieder auf der Fahrbahn (%.2f, vorher %.2f)" % [bw.info.name if is_instance_valid(bw) else str(n), h2, h])
		qm = Game.quests
		bw = qm.bridges[n]
		# Unter der Brücke gilt der Fluss
		var side: Vector3 = (bw.info.dir as Vector3).cross(Vector3.UP).normalized()
		var bed := main.world.height_at(mid.x, mid.z)
		var zs := bw._pier_z()
		zs.sort()
		var gap := (zs[0] + zs[1]) * 0.5
		var p := mid + bw.global_basis.z * gap + side * 9.0
		runner.check(main.world.deck_at(p.x, p.z) == -INF or main.world.deck_at(p.x, p.z) < bed + 0.1, "Neben der Fahrbahn gilt das Flussbett")
		main.truck.reset_to(main.world.ground(p.x, p.z), atan2(side.x, side.z))
		main.truck.in_hand = 0.0
		main.truck.dt_train.mode = Drivetrain.Mode.L4
		var top := -INF
		var wet := 0.0
		for i in 120 * 14:
			main.truck.in_gas = 0.8
			await get_tree().physics_frame
			var o := main.truck.global_position - mid
			if absf(o.dot(side)) < 1.5:
				top = maxf(top, o.y)
				wet = maxf(wet, main.truck.wade)
			if o.dot(side) < -7.0:
				break
		main.truck.in_gas = 0.0
		print("   unten durch: Höhe %.2f unter der Fahrbahn, Wasser %.2f m, noch %.1f m" % [top, wet, (main.truck.global_position - mid).dot(side)])
		runner.check(top > -INF and top < -0.9, "Unter der Brücke hebt die Fahrbahn den Wagen nicht an")
