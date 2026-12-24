extends "res://tests/test_game.gd"
## Anhänger an vielen Stellen im Gelände ankuppeln: er darf weder springen noch Schaden nehmen.


func run() -> void:
	await boot(3)
	main.set_process(false)
	var w := main.world
	var qm := Game.quests
	qm._next_radio = 1e9
	var t := main.truck
	var bad := 0
	var n := 0
	var rng := RandomNumberGenerator.new()
	var arg := OS.get_cmdline_user_args()
	var part := arg[1].to_int() if arg.size() > 1 else -1      # 0 oder 1: nur die halbe Liste
	rng.seed = 5 + maxi(part, 0)
	for i in 80:
		if part >= 0 and (i / 4) % 2 != part:
			continue
		# Im Hof eines Dorfes, sonst irgendwo am Hang
		var pl: Dictionary = w.places[i % w.places.size()]
		var a := rng.randf() * TAU
		var c: Vector3 = qm.factory.yards.get(pl.id, pl.pos) if i < 60 else pl.pos
		var r := rng.randf_range(3.0, 14.0) if i < 60 else rng.randf_range(90.0, 260.0)
		var p := c + Vector3(cos(a), 0, sin(a)) * r
		if w.slope_at(p.x, p.z) > 0.35 or w.water_depth(p.x, p.z) > 0.0:
			continue
		t.reset_to(w.ground(p.x, p.z), rng.randf() * TAU)
		Game.terrain.update_colliders(p)
		t.in_gas = 0.0
		t.in_hand = 1.0
		for k in 150:
			await get_tree().physics_frame
		if not t.trailer_fits() or t.linear_velocity.length() > 0.1:
			continue
		n += 1
		var kind: Array = [["hay", 380.0, 4.2], ["tank", 780.0, 3.8], ["goats", 220.0, 3.3], ["bricks", 850.0, 4.0]][i % 4]
		var c0 := t.condition
		var at := t.global_position
		var q := Quest.new()
		q.title = "Test"
		q.place = 0
		q.steps = [{"t": "search", "pos": Vector3(9999, 0, 9999), "area": 0.0, "r": 1.0, "text": ""}]
		q.cargo = {"name": "Test", "model": "", "trailer": kind[0], "mass": kind[1], "limit": kind[2], "q": 1.0, "people": false}
		qm.active = q
		qm._apply_cargo()
		var tl := t.trailer
		var y0 := tl.global_position
		var v := 0.0
		var up := 0.0
		var spin := 0.0
		var sh := 0.0
		var ts := 0.0
		for k in 480:
			await get_tree().physics_frame
			v = maxf(v, tl.linear_velocity.length())
			spin = maxf(spin, tl.angular_velocity.length())
			up = maxf(up, tl.global_position.distance_to(y0))
			sh = maxf(sh, tl.shake)
			ts = maxf(ts, t.shake)
		var ok := v < 0.4 and up < 0.12 and float(q.cargo.q) == 1.0 and t.condition == c0
		bad += int(not ok)
		print("   %s %2d %s: v %.2f m/s, Weg %.2f m, Drehung %.2f, Rütteln %.2f/%.2f, Fracht %.3f, Auto %.2f m, Neigung %.0f°, Spiel %.3f" % ["ok " if ok else "BAD", i, kind[0], v, up, spin, sh, ts, q.cargo.q, at.distance_to(t.global_position), rad_to_deg(acos(t.global_basis.y.y)), tl.gap()])
		qm._clear()
		tl.queue_free()
		await get_tree().physics_frame
	runner.check(n >= (20 if part < 0 else 10) and bad == 0, "Ankuppeln an %d Stellen, davon %d unruhig" % [n, bad])
	Game.playing = false
