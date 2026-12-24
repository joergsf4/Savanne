extends Node
## Fahrphysik auf ebenen und geneigten Testflächen.

var runner: Node
var truck: Truck
var ground: StaticBody3D


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func setup(surface: int, slope_deg := 0.0) -> void:
	if truck != null:
		truck.queue_free()
		ground.queue_free()
		await ticks(2)
	ground = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(400, 2, 1600)
	cs.shape = b
	cs.position.y = -1
	ground.add_child(cs)
	add_child(ground)
	ground.rotation.x = deg_to_rad(slope_deg)
	truck = Truck.new()
	truck.surface_override = surface
	add_child(truck)
	Game.truck = truck
	truck.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(slope_deg)), Vector3(0, 0.5, 0))
	await ticks(1)


func input(g := 0.0, b := 0.0, s := 0.0, h := 0.0) -> void:
	truck.in_gas = g
	truck.in_brake = b
	truck.in_steer = s
	truck.in_hand = h


## Teile: stand, shake, hill, turn. Ohne Angabe laufen alle nacheinander.
func run() -> void:
	var a := OS.get_cmdline_user_args()
	for part: String in ["stand", "shake", "hill", "turn", "trailer", "schlingern", "brems", "gelaende"]:
		if a.size() < 2 or a[1] == part:
			await call("_" + part)


## Eine Schlüsselstelle von 18 m Länge, quer versetzt, damit nicht ein Fleckenmuster allein zählt
func _through(kind: String, depth: float, deg: float, mode: int, lock: int, gas: float, kmh: float, lane: int) -> float:
	await setup({"mud": WorldGen.Surf.MUD, "sand": WorldGen.Surf.SAND, "hill": WorldGen.Surf.EARTH}[kind], deg)
	truck.global_position.x = lane * 6.0
	var dir := -ground.global_basis.z
	var from := truck.global_position
	truck.trial_override = func(p: Vector3) -> Array:
		var d := (p - from).dot(dir)
		return [kind, depth * smoothstep(3.0, 6.0, d) * (1.0 - smoothstep(20.0, 23.0, d))] if d > 3.0 and d < 23.0 else []
	truck.dt_train.mode = mode as Drivetrain.Mode
	truck.dt_train.lock = lock
	input(0, 0, 0, 1)
	await ticks(60)
	if kmh > 0.0:
		truck.linear_velocity = dir * kmh / 3.6
		for w in truck.wheels:
			w.omega = kmh / 3.6 / TruckWheel.R
	var best := 0.0
	var still := 0
	for i in 120 * 25:
		input(gas)
		await ticks(1)
		var d := (truck.global_position - from).dot(dir)
		still = 0 if d > best + 0.004 else still + 1
		best = maxf(best, d)
		if best > 25.0 or still > 480:
			break
	return best


func _gelaende() -> void:
	var a := OS.get_cmdline_user_args()
	for c: Array in [["mud", 0.8, 0.0], ["mud", 1.0, 0.0], ["sand", 0.75, 0.0], ["sand", 1.0, 0.0], ["hill", 1.0, 16.0], ["hill", 1.0, 20.0], ["hill", 1.0, 24.0]]:
		if a.size() > 2 and a[2] != "%s%d" % [c[0], int(c[2] if c[0] == "hill" else c[1] * 100)]:
			continue
		var hits := {}
		for m: Array in [["4H offen Vollgas", 1, 0, 1.0, 0.0], ["4H offen halb", 1, 0, 0.4, 0.0], ["4H Schwung 35", 1, 0, 0.8, 35.0], ["4H beide Sperren halb", 1, 2, 0.4, 0.0], ["4L offen halb", 2, 0, 0.45, 0.0], ["4L Mitte halb", 2, 1, 0.45, 0.0], ["4L beide halb", 2, 2, 0.45, 0.0], ["4L beide Vollgas", 2, 2, 1.0, 0.0]]:
			var got := PackedStringArray()
			var ok := 0
			for lane in 4:
				var d := await _through(c[0], c[1], c[2], m[1], m[2], m[3], m[4], lane)
				got.append("%.0f" % d)
				ok += 1 if d > 25.0 else 0
			hits[m[0]] = ok
			print("   %s %.2f %d Grad, %s: %d/4 (%s)" % [c[0], c[1], c[2], m[0], ok, " ".join(got)])
		# Höchstens so viele von vier Bahnen dürfen mit der falschen Technik gelingen
		var limit: Dictionary = {"mud80": {"4H offen Vollgas": 2, "4L offen halb": 2}, "mud100": {"4H offen Vollgas": 0, "4L offen halb": 0, "4L beide Vollgas": 1}, "sand100": {"4H offen Vollgas": 0, "4L offen halb": 1}, "hill24": {"4H offen Vollgas": 0, "4L offen halb": 0}}.get("%s%d" % [c[0], int(c[2] if c[0] == "hill" else c[1] * 100)], {})
		var wrong := PackedStringArray()
		for k: String in limit:
			if hits[k] > int(limit[k]):
				wrong.append("%s zu leicht" % k)
		runner.check(hits["4L beide halb"] == 4 and wrong.is_empty(), "%s %.2f %d Grad: 4L, beide Sperren, wenig Gas kommt immer durch %s" % [c[0], c[1], c[2], ", ".join(wrong)])


func _stand() -> void:
	await setup(WorldGen.Surf.ROAD)
	input()
	await ticks(480)
	var p := truck.global_position
	var vmax := 0.0
	for i in 600:
		await ticks(1)
		vmax = maxf(vmax, truck.linear_velocity.length())
	runner.check(vmax < 0.01 and p.distance_to(truck.global_position) < 0.005, "Stand ruhig: v %.4f m/s, Weg %.4f m, Höhe %.3f" % [vmax, p.distance_to(truck.global_position), truck.global_position.y])

	for s: int in [WorldGen.Surf.ROAD, WorldGen.Surf.GRASS, WorldGen.Surf.SAND, WorldGen.Surf.MUD]:
		await setup(s)
		input()
		await ticks(240)
		input(1.0)
		var t60 := -1.0
		var sh := 0.0
		for i in 120 * 30:
			await ticks(1)
			if i > 1200:
				sh = maxf(sh, truck.shake)
			if t60 < 0.0 and truck.speed_kmh() > 60.0:
				t60 = i / 120.0
		var v := truck.speed_kmh()
		var z := truck.global_position.z
		input(0.0, 1.0)
		var n := 0
		while truck.linear_velocity.length() > 0.3 and n < 2400:
			await ticks(1)
			n += 1
		print("   ", WorldGen.Surf.keys()[s], ": 0-60 in %.1f s, nach 30 s %.0f km/h, Gang %d, Bremsweg %.0f m, max. Rütteln %.1f, aufrecht %.2f, Diesel %.2f" % [t60, v, truck.dt_train.gear, absf(z - truck.global_position.z), sh, truck.global_basis.y.y, truck.fuel])
		if s == WorldGen.Surf.ROAD:
			runner.check(t60 > 4.0 and t60 < 16.0, "Beschleunigung glaubwürdig")
			runner.check(v > 85.0 and v < 160.0, "Tempo glaubwürdig")
		runner.check(truck.global_basis.y.y > 0.98, "bleibt aufrecht")


func _shake() -> void:
	# Rütteln bei gleichmäßigem Tempo: Grundlage für die Frachtgrenzen
	for s: int in [WorldGen.Surf.ROAD, WorldGen.Surf.TRACK, WorldGen.Surf.GRASS]:
		for kmh: float in [15.0, 30.0, 50.0, 70.0]:
			await setup(s)
			var sum := 0.0
			for i in 2400:
				input(clampf((kmh - truck.speed_kmh()) * 0.15, 0.0, 1.0))
				await ticks(1)
				if i >= 1200:
					sum += truck.shake / 1200.0
			print("   Rütteln %s bei %d km/h: %.2f m/s² (ist %d), Zustand %.0f" % [WorldGen.Surf.keys()[s], kmh, sum, truck.speed_kmh(), truck.condition])


func _hill() -> void:
	# Steigungen
	for m: Array in [[Drivetrain.Mode.H2, 0, 22.0, false], [Drivetrain.Mode.L4, 2, 22.0, true], [Drivetrain.Mode.L4, 2, 27.0, true], [Drivetrain.Mode.H4, 1, 15.0, true]]:
		await setup(WorldGen.Surf.EARTH, m[2])
		truck.dt_train.mode = m[0] as Drivetrain.Mode
		truck.dt_train.lock = m[1]
		input(0, 0, 0, 1)
		await ticks(240)
		var y := truck.global_position.y
		await ticks(360)
		var creep := absf(truck.global_position.y - y)
		y = truck.global_position.y
		# Am Haftlimit hilft wenig Gas mehr als viel
		input(0.5 if m[2] > 25.0 else 0.75)
		for i in 10:
			await ticks(120)
			if m[2] == 27.0:
				print("      t=%d v=%.1f Gang %d %d/min Schlupf %.1f" % [i + 1, truck.forward_speed(), truck.dt_train.gear, truck.dt_train.rpm(), truck.avg_slip])
		var up := truck.global_position.y - y
		runner.check((up > 6.0) == m[3], "%.0f Grad in %s: %.1f m Höhengewinn in 10 s, Halten %.3f m" % [m[2], truck.dt_train.mode_name(), up, creep])

	# Bergab mit Motorbremse in 4L
	await setup(WorldGen.Surf.EARTH, -18.0)
	truck.dt_train.mode = Drivetrain.Mode.L4
	truck.dt_train.auto = false
	input(0.2)
	await ticks(240)
	input()
	await ticks(1200)
	runner.check(truck.speed_kmh() < 22.0, "Motorbremse bergab in 4L: %.1f km/h" % truck.speed_kmh())


func _turn() -> void:
	# Kurven
	for kmh: float in [30.0, 60.0, 80.0]:
		await setup(WorldGen.Surf.ROAD)
		for i in 2400:
			input(clampf((kmh - truck.speed_kmh()) * 0.2, 0, 1))
			await ticks(1)
		var roll := 0.0
		var yaw := truck.global_basis.z
		var turned := 0.0
		for i in 480:
			input(clampf((kmh - truck.speed_kmh()) * 0.2, 0, 1), 0.0, 1.0)
			await ticks(1)
			roll = maxf(roll, rad_to_deg(acos(clampf(truck.global_basis.y.y, -1, 1))))
			turned += truck.angular_velocity.y / 120.0
		runner.check(roll < 14.0 and turned < -0.5, "Volllenkung bei %.0f km/h: Neigung %.1f Grad, Drehung %.0f Grad in 4 s" % [kmh, roll, rad_to_deg(turned)])

	# Rückwärts
	await setup(WorldGen.Surf.ROAD)
	await ticks(120)
	input(0, 0.6)
	await ticks(480)
	runner.check(truck.forward_speed() < -2.0, "Rückwärts: %.1f km/h" % (truck.forward_speed() * 3.6))

	# Winde: Baumstamm heranziehen
	await setup(WorldGen.Surf.EARTH)
	var qm := QuestManager.new()
	var log_b := qm._body({"kind": "log", "label": "Baumstamm"})
	add_child(log_b)
	log_b.global_position = Vector3(0, 0.6, -18)
	input(0, 0, 0, 1)
	await ticks(240)
	truck.winch.attach({"body": log_b, "pos": log_b.global_position, "name": "x"})
	truck.winch.in_reel = 1.0
	var st := log_b.global_position
	var tp := truck.global_position
	var mx := 0.0
	for i in 2400:
		await ticks(1)
		mx = maxf(mx, truck.winch.tension)
	runner.check(st.distance_to(log_b.global_position) > 5.0, "Winde zieht Stamm %.1f m, Auto rutscht %.2f m, Zug max %.0f N" % [st.distance_to(log_b.global_position), tp.distance_to(truck.global_position), mx])
	runner.check(mx <= truck.winch.max_force() + 1.0, "Zuglimit eingehalten")
	# Eigenbergung aus Schlamm
	log_b.queue_free()
	await setup(WorldGen.Surf.MUD)
	truck.dt_train.mode = Drivetrain.Mode.H2
	await ticks(240)
	truck.winch.attach({"body": null, "pos": Vector3(0, 0.6, -25), "name": "Baum"})
	truck.winch.in_reel = 1.0
	input(0.15)
	tp = truck.global_position
	await ticks(2400)
	runner.check(tp.distance_to(truck.global_position) > 6.0, "Eigenbergung: %.1f m" % tp.distance_to(truck.global_position))
	qm.free()


func _trailer() -> void:
	for m: Array in [["goats", 220.0], ["bricks", 850.0]]:
		await setup(WorldGen.Surf.ROAD)
		input()
		await ticks(200)
		truck.attach_trailer(m[0], m[1])
		var tl := truck.trailer
		await ticks(240)
		var p := tl.global_position
		await ticks(240)
		runner.check(p.distance_to(tl.global_position) < 0.02 and tl.linear_velocity.length() < 0.03, "%s: Gespann steht ruhig (%.4f m)" % [m[0], p.distance_to(tl.global_position)])
		var worst := 0.0
		var lean := 1.0
		for i in 1400:
			input(clampf((45.0 - truck.speed_kmh()) * 0.12, 0.0, 1.0))
			await ticks(1)
			worst = maxf(worst, tl.gap())
			lean = minf(lean, tl.global_basis.y.y)
		runner.check(truck.speed_kmh() > 40.0 and absf(tl.global_position.x - truck.global_position.x) < 1.0, "%s: läuft bei %.0f km/h gerade hinterher (Versatz %.2f m, Rütteln %.2f)" % [m[0], truck.speed_kmh(), tl.global_position.x - truck.global_position.x, tl.shake])
		for i in 480:
			input(clampf((32.0 - truck.speed_kmh()) * 0.12, 0.0, 1.0), 0.0, sin(i * 0.02) * 0.8)
			await ticks(1)
			worst = maxf(worst, tl.gap())
			lean = minf(lean, tl.global_basis.y.y)
		runner.check(lean > 0.93 and worst < 0.12, "%s: Slalom ohne Kippen (Neigung %.0f Grad, Spiel in der Kupplung %.3f m)" % [m[0], rad_to_deg(acos(lean)), worst])
		var z := truck.global_position
		var v := truck.speed_kmh()
		input(0.0, 1.0)
		for i in 900:
			await ticks(1)
			if truck.speed_kmh() < 0.5:
				break
		runner.check(z.distance_to(truck.global_position) < 22.0, "%s: Bremsweg aus %.0f km/h %.1f m" % [m[0], v, z.distance_to(truck.global_position)])
		input()
		await ticks(60)
		# Rückwärts mit Einschlag: darf nicht ins Auto drehen
		input(0.0, 0.6, 0.7)
		var yaw := 0.0
		for i in 900:
			await ticks(1)
			yaw = maxf(yaw, absf((-truck.global_basis.z).angle_to(-tl.global_basis.z)))
			worst = maxf(worst, tl.gap())
		runner.check(yaw < 1.45 and worst < 0.15 and tl.global_basis.y.y > 0.9, "%s: rückwärts eingeknickt bis %.0f Grad, Spiel %.3f m" % [m[0], rad_to_deg(yaw), worst])
		# Umsetzen: das Gelenk muss am neuen Ort sauber sitzen
		truck.reset_to(truck.global_position + Vector3(30, 0.3, 20), 1.2)
		await ticks(240)
		runner.check(tl.gap() < 0.02, "%s: nach dem Umsetzen Spiel %.3f m" % [m[0], tl.gap()])
		truck.detach_trailer()
		tl.queue_free()


## Schlingern anregen: Lenkstöße bei Tempo auf Gras. Der Anhänger muss sich beruhigen und unten bleiben.
func _schlingern() -> void:
	for m: Array in [["goats", 220.0, 90.0, 0.55], ["bricks", 850.0, 70.0, 0.55], ["steel", 900.0, 90.0, 0.55], ["goats", 220.0, 70.0, 1.0]]:
		await setup(WorldGen.Surf.GRASS)
		input()
		await ticks(60)
		truck.attach_trailer(m[0], m[1])
		var tl := truck.trailer
		await ticks(300)
		var y0 := tl.global_position.y
		_push(m[2])
		tl.linear_velocity = truck.linear_velocity
		tl._prev_v = tl.linear_velocity
		for w in tl.wheels:
			w.omega = float(m[2]) / 3.6 / TruckWheel.R
		await ticks(60)
		var hop := 0.0
		var lean := 1.0
		var early := 0.0
		var late := 0.0
		for i in 1080:
			input(clampf((float(m[2]) - truck.speed_kmh()) * 0.12, 0.0, 1.0), 0.0, sin(i * TAU / 110.0) * float(m[3]) if i < 330 else 0.0)
			await ticks(1)
			var yaw := absf((-truck.global_basis.z).signed_angle_to(-tl.global_basis.z, Vector3.UP))
			hop = maxf(hop, tl.global_position.y - y0)
			lean = minf(lean, tl.global_basis.y.y)
			if i < 400:
				early = maxf(early, yaw)
			elif i > 800:
				late = maxf(late, yaw)
		runner.check(hop < 0.35 and lean > 0.90 and late < maxf(early * 0.6, 0.14), "%s, %.0f km/h: schlingert bis %.0f Grad, danach %.0f, hüpft %.2f m, Neigung %.0f Grad" % [m[0], m[2], rad_to_deg(early), rad_to_deg(late), hop, rad_to_deg(acos(lean))])
		truck.detach_trailer()
		tl.queue_free()


func _push(kmh: float) -> void:
	truck.linear_velocity = -truck.global_basis.z * kmh / 3.6
	for w in truck.wheels:
		w.omega = kmh / 3.6 / TruckWheel.R
	truck._prev_v = truck.linear_velocity
	truck.dt_train.gear = 4
	truck.dt_train.we = 200.0


## Bremsen und lenken zugleich, gegenlenken, harte Landung, Rempler
func _brems() -> void:
	for q: Array in [[1.0, 0.5], [0.3, 0.5], [0.5, 0.0]]:
		await setup(WorldGen.Surf.ROAD)
		truck._rough.frequency = 0.0
		await ticks(130)
		_push(60.0)
		var p := truck.global_position
		var slide := 0.0
		var sh := 0.0
		for i in 900:
			input(0.0, q[0], q[1])
			await ticks(1)
			if truck.speed_kmh() > 8.0:
				slide = maxf(slide, absf(rad_to_deg(atan2(truck.linear_velocity.dot(truck.global_basis.x), truck.forward_speed()))))
				sh = maxf(sh, truck.shake)
			if truck.speed_kmh() < 1.0:
				break
		var d := truck.global_position - p
		print("   Bremse %.1f Lenkung %.1f aus 60: %.1f m weit, %.1f m zur Seite, Schwimmwinkel %.0f Grad, Rütteln %.1f" % [q[0], q[1], -d.z, d.x, slide, sh])
		if q[0] == 1.0:
			runner.check(d.x > 2.5 and -d.z < 26.0, "Vollbremsung bleibt lenkbar")
		elif q[1] > 0.0:
			runner.check(slide < 25.0, "Sanftes Bremsen in der Kurve dreht den Wagen nicht")
		else:
			runner.check(sh < 2.6, "Bremsen auf glattem Boden zählt kaum als Rütteln (%.1f)" % sh)
	for h: float in [0.6, 1.0]:
		await setup(WorldGen.Surf.GRASS)
		await ticks(200)
		truck.global_position.y += h
		_push(60.0)
		input(0.3)
		var top := 0.0
		var land := false
		for i in 480:
			await ticks(1)
			land = land or truck.wheels[0].contact and i > 10
			if land:
				top = maxf(top, truck.global_position.y)
		runner.check(truck.global_basis.y.y > 0.9 and top < 1.0, "Landung aus %.1f m: aufrecht, federt %.2f m hoch, Zustand %.0f" % [h, top - 0.4, truck.condition])
	for kmh: float in [6.0, 12.0, 30.0]:
		await setup(WorldGen.Surf.ROAD)
		var pole := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.height = 4.0
		cy.radius = 0.3
		cs.shape = cy
		pole.add_child(cs)
		add_child(pole)
		pole.position = Vector3(0, 1, -8)
		await ticks(260)
		_push(kmh)
		input()
		await ticks(500)
		print("   Aufprall mit %.0f km/h: Zustand %.0f" % [kmh, truck.condition])
		if kmh < 10.0:
			runner.check(truck.condition > 98.5, "Rempler beim Rangieren kostet fast nichts")
		pole.queue_free()
