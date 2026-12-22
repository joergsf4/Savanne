extends Node
## Autopilot in der echten Welt: Rütteln, Verbrauch, Bildzeiten.
## -- game [Seed]   (mit Fenster statt --headless misst der Test auch die Bildrate)

var runner: Node
var main: Main
var pts := PackedVector2Array()
var pi_ := 0


func boot(sd: int) -> void:
	main = Main.new()
	main.skip_title = true
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	Game.new_game(sd)
	main.begin({})
	await main.world_ready


func steer_to(p: Vector2) -> float:
	var l := main.truck.to_local(Vector3(p.x, main.truck.global_position.y, p.y))
	return clampf(atan2(l.x, -l.z) * 2.2, -1.0, 1.0)


func drive(kmh: float, secs: float, offroad := false) -> Dictionary:
	var t := main.truck
	var sum := 0.0
	var mx := 0.0
	var over := {4.0: 0, 6.0: 0, 8.0: 0}
	var n := 0
	var off := 0.0
	var c0 := t.condition
	var f0 := t.fuel
	var o0 := t.odometer
	var worst := 0.0
	for i in int(secs * 120):
		await get_tree().physics_frame
		var p := Vector2(t.global_position.x, t.global_position.z)
		if not offroad:
			while pi_ < pts.size() - 1 and pts[pi_].distance_to(p) < 9.0:
				pi_ += 1
			t.in_steer = steer_to(pts[pi_])
			off = maxf(off, main.world.road_dist(p.x, p.y))
		var e := kmh - t.speed_kmh()
		t.in_gas = clampf(e * 0.12, 0.0, 1.0)
		t.in_brake = clampf(-e * 0.04 - 0.1, 0.0, 0.7) if t.forward_speed() > 2.0 else 0.0
		worst = maxf(worst, 1.0 - t.global_basis.y.y)
		if i > 600:
			sum += t.shake
			mx = maxf(mx, t.shake)
			for k: float in over:
				if t.shake > k:
					over[k] += 1
			n += 1
		if not offroad and pi_ >= pts.size() - 1:
			break
	return {"avg": sum / maxi(n, 1), "max": mx, "cond": c0 - t.condition, "fuel": f0 - t.fuel, "km": (t.odometer - o0) / 1000.0, "off": off, "tilt": worst, "over": over, "n": n}


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var windowed := DisplayServer.get_name() != "headless"
	await boot(a[1].to_int() if a.size() > 1 else 3)
	var t := main.truck
	var best: Dictionary = main.world.roads[0]
	for r in main.world.roads:
		if r.kind == 0 and (r.pts as PackedVector2Array).size() > (best.pts as PackedVector2Array).size():
			best = r
	pts = best.pts
	var speeds: Array[float] = [25.0, 45.0, 65.0]
	runner.check(Engine.max_fps == 60, "Bildrate im Spiel auf 60 begrenzt")
	if windowed:
		speeds = [50.0]
		if not "cap" in a:
			Engine.max_fps = 0
	for kmh in speeds:
		pi_ = 4
		var d := pts[5] - pts[3]
		t.reset_to(main.world.ground(pts[4].x, pts[4].y), atan2(-d.x, -d.y))
		Game.terrain.update_colliders(t.global_position)
		var f0 := Engine.get_process_frames()
		var t0 := Time.get_ticks_msec()
		var r := await drive(kmh, 14.0 if windowed else 35.0)
		print("   Piste %d km/h: Rütteln im Mittel %.2f, max. %.2f, >4/6/8 %s von %d, Schaden %.1f, %.2f l auf %.2f km, Abweichung %.1f m, Neigung %.2f" % [kmh, r.avg, r.max, r.over.values(), r.n, r.cond, r.fuel, r.km, r.off, r.tilt])
		runner.check(r.tilt < 0.25 and r.km > 0.1, "Piste bei %d km/h fahrbar" % kmh)
		if windowed:
			var fps := float(Engine.get_process_frames() - f0) * 1000.0 / float(Time.get_ticks_msec() - t0)
			print("   %.0f Bilder/s, %d Zeichenaufrufe, %d Dreiecke, GPU %.1f ms, CPU %.1f ms, Physik %.1f ms" % [fps, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
			return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var spot := main.world.random_spot(rng, Vector3.ZERO, 200.0, 900.0, 0.08)
	for kmh: float in [12.0, 25.0, 45.0]:
		t.reset_to(spot.pos, 0.4)
		t.in_steer = 0.0
		Game.terrain.update_colliders(t.global_position)
		var r := await drive(kmh, 14.0, true)
		print("   Gelände %d km/h: Rütteln im Mittel %.2f, max. %.2f, >4/6/8 %s von %d, Schaden %.1f, %.2f km" % [kmh, r.avg, r.max, r.over.values(), r.n, r.cond, r.km])
	main.tow()
	await get_tree().physics_frame
	runner.check(main.world.nearest_place(t.global_position).pos.distance_to(t.global_position) < 40.0, "Abschleppen bringt das Auto in den Ort")
	Game.playing = false
