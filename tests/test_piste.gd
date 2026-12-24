extends "res://tests/test_game.gd"
## Jedes Fahrzeug in der echten Welt: 40 s Piste mit Tempo, dann 25 s querfeldein. Aufruf: piste <Art>


func run() -> void:
	await boot(3)
	main.set_process(false)
	var a := OS.get_cmdline_user_args()
	var kind := a[1] if a.size() > 1 else "gelaende"
	var t := main.truck
	t.become(kind)
	t.fuel = t.tank_size()
	var pts := PackedVector2Array()
	for r in main.world.roads:
		if (r.pts as PackedVector2Array).size() > pts.size():
			pts = r.pts
	var i := 6
	var d := pts[i + 2] - pts[i]
	t.reset_to(main.world.ground(pts[i].x, pts[i].y), atan2(-d.x, -d.y))
	Game.terrain.update_colliders(t.global_position)
	for k in 60:
		await get_tree().physics_frame
	var way := 0.0
	var wide := 0.0
	var fell := 0
	var top := 0.0
	var lean := 0.0
	for phase in 2:
		var want := 65.0 if phase == 0 else 30.0
		way = t.odometer
		for k in 120 * (40 if phase == 0 else 25):
			var here := Vector2(t.global_position.x, t.global_position.z)
			while i < pts.size() - 2 and pts[i].distance_to(here) < 9.0 + t.speed_kmh() * 0.16:
				i += 1
			var goal := pts[i]
			if phase == 1:
				# Neben der Piste, wo nichts geebnet ist
				goal += (pts[mini(i + 1, pts.size() - 1)] - pts[i - 1]).normalized().orthogonal() * 22.0
			t.in_steer = steer_to(goal)
			var aim := want * (1.0 - 0.55 * absf(t.in_steer))
			t.in_gas = clampf((aim - t.speed_kmh()) * 0.15, 0.0, 1.0)
			t.in_brake = 0.5 if t.speed_kmh() > aim + 8.0 else 0.0
			t.in_hand = 0.0
			await get_tree().physics_frame
			top = maxf(top, t.speed_kmh())
			lean = maxf(lean, rad_to_deg(asin(clampf(absf(t.global_basis.x.y), 0.0, 1.0))))
			if phase == 0:
				wide = maxf(wide, main.world.road_dist(t.global_position.x, t.global_position.z))
			if t.flipped_t > 1.5:
				fell += 1
				t.set_upright()
			if i >= pts.size() - 3:
				break
		runner.check(t.odometer - way > (300.0 if phase == 0 else 90.0) and fell == 0 and lean < 46.0 and wide < 6.0, "%s, %s: %.0f m, Spitze %.0f km/h, größte Neigung %.0f Grad, %d Stürze%s, Zustand %.0f" % [kind, ["Piste", "querfeldein"][phase], t.odometer - way, top, lean, fell, ", bis %.1f m neben der Mitte" % wide if phase == 0 else "", t.condition])
		top = 0.0
		lean = 0.0
	Game.playing = false
