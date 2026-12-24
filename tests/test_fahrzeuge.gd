extends Node
## Fahrverhalten aller Fahrzeuge auf Testflächen. Aufruf: fahrzeuge <Art> misst eines, fahrzeuge regeln prüft die Tabelle.

var runner: Node
var truck: Truck
var ground: StaticBody3D
var kind := ""

## Erwartungen: Tempo nach 30 s (von, bis), Bremsweg aus 60, Neigung in voller Kurve
const WANT := {
	"gelaende": [105.0, 125.0], "motorrad": [115.0, 145.0], "safari": [85.0, 112.0], "pickup": [108.0, 132.0], "bus": [90.0, 118.0], "berge": [60.0, 82.0],
}


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func setup(surface: int, slope := 0.0) -> void:
	if truck != null:
		truck.queue_free()
		ground.queue_free()
		await ticks(2)
	ground = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(600, 2, 3000)
	cs.shape = b
	cs.position.y = -1
	ground.add_child(cs)
	add_child(ground)
	ground.rotation.x = deg_to_rad(slope)
	truck = Truck.new()
	truck.surface_override = surface
	add_child(truck)
	Game.truck = truck
	truck.become(kind)
	truck.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(slope)), Vector3(0, float(truck.spec.r) + 0.12, 0))
	PhysicsServer3D.body_set_state(truck.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, truck.global_transform)
	await ticks(1)


func input(g := 0.0, b := 0.0, s := 0.0, h := 0.0) -> void:
	truck.in_gas = g
	truck.in_brake = b
	truck.in_steer = s
	truck.in_hand = h


func lean() -> float:
	return rad_to_deg(acos(clampf(truck.global_basis.y.y, -1.0, 1.0)))


func to_speed(kmh: float, surface := WorldGen.Surf.ROAD) -> void:
	await setup(surface)
	input()
	await ticks(60)
	for i in 120 * 30:
		input(1.0 if truck.speed_kmh() < kmh else 0.0)
		await ticks(1)
		if truck.speed_kmh() >= kmh:
			break


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var which := a[1] if a.size() > 1 else "regeln"
	if which == "regeln":
		_rules()
		return
	kind = which
	for part: String in (a[2].split(",") if a.size() > 2 else ["stand", "tier", "tempo", "bremse", "kurve", "schlingern", "hang", "morast"]):
		await call("_" + part)
	if kind == "motorrad" and a.size() < 3:
		await _sturz()


## Harter Stoß: Das Motorrad fällt, bleibt liegen und lässt sich aufrichten
func _sturz() -> void:
	await to_speed(50.0)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(8, 3, 1)
	wall.add_child(cs)
	add_child(wall)
	wall.global_position = truck.global_position + Vector3(0, 1.5, -14)
	input(0.5)
	for i in 120 * 8:
		await ticks(1)
		if truck.flipped_t > 1.6:
			break
	runner.check(truck.fallen and truck.flipped_t > 1.5, "Sturz: liegt nach %.0f Grad Neigung" % lean())
	input()
	wall.queue_free()
	truck.set_upright()
	await ticks(240)
	runner.check(not truck.fallen and lean() < 4.0 and truck.flipped_t == 0.0, "aufgerichtet, Neigung %.1f Grad" % lean())


func _stand() -> void:
	await setup(WorldGen.Surf.ROAD)
	input()
	await ticks(300)
	var p := truck.global_position
	await ticks(360)
	runner.check(truck.global_position.distance_to(p) < 0.01 and lean() < 2.0, "%s steht ruhig: Höhe %.3f (Rad %.2f), Neigung %.1f Grad, Weg %.4f m" % [kind, truck.global_position.y, truck.spec.r, lean(), truck.global_position.distance_to(p)])
	var up := truck.wheels.map(func(w: TruckWheel) -> float: return snappedf(w.comp, 0.001))
	runner.check(absf(truck.global_position.y - float(truck.spec.r)) < 0.05, "Räder stehen auf dem Boden, Einfederung %s" % [up])


## Eine verladene Antilope liegt, und ihre Hörner bleiben im Geländewagen und Bus unter dem Himmel
func _tier() -> void:
	if truck.bike:
		return
	truck.show_load(["antelope"], [])
	var c: Critter = truck.load_node.get_child(truck.load_node.get_child_count() - 1)
	var top := 0.0
	var side := 0.0
	var back := 0.0
	for i in 900:
		c.tick(1.0 / 30.0, 0.0)
		for p: Vector3 in [Vector3(0.09, 0.56, 0.185), Vector3(-0.09, 0.56, 0.185), Vector3(0, 0, -0.27)]:
			var q := truck.global_transform.affine_inverse() * (c.part.Head as Node3D).to_global(p)
			top = maxf(top, q.y)
			side = maxf(side, absf(q.x))
			back = maxf(back, q.z)
	var roof: float = {"gelaende": 1.455, "bus": 1.58}.get(kind, INF)
	var tail: float = {"gelaende": 2.03, "safari": 2.31}.get(kind, INF)
	runner.check(c.lie > 0.99 and top < roof and side < 0.77 and back < tail, "%s: Antilope liegt, Hörner bis %.2f m, seitlich %.2f m, hinten %.2f m" % [kind, top, side, back])
	truck.show_load([], [])
	await ticks(1)


func _tempo() -> void:
	await setup(WorldGen.Surf.ROAD)
	input()
	await ticks(60)
	var t60 := 0.0
	var side := 0.0
	var low := 1.0
	var f0 := truck.fuel
	for i in 120 * 30:
		input(1.0)
		await ticks(1)
		if t60 == 0.0 and truck.speed_kmh() >= 60.0:
			t60 = i / 120.0
		side = maxf(side, absf(truck.global_position.x))
		low = minf(low, truck.global_basis.y.y)
	var v := truck.speed_kmh()
	var km := absf(truck.global_position.z) / 1000.0
	runner.check(v > WANT[kind][0] and v < WANT[kind][1], "%s: 0-60 in %.1f s, nach 30 s %.0f km/h, Gang %d, %.1f l/km" % [kind, t60, v, truck.dt_train.gear, (f0 - truck.fuel) / km])
	runner.check(low > 0.98 and side < 10.0, "fährt geradeaus, aufrecht %.3f, Abweichung %.1f m" % [low, side])


func _bremse() -> void:
	await to_speed(60.0)
	var p := truck.global_position
	var low := 1.0
	for i in 120 * 12:
		input(0, 1)
		await ticks(1)
		low = minf(low, truck.global_basis.y.y)
		if truck.speed_kmh() < 1.0:
			break
	var d := truck.global_position.distance_to(p)
	runner.check(d < 34.0 and low > 0.95, "%s: Bremsweg aus 60 %.1f m, aufrecht %.2f" % [kind, d, low])


func _kurve() -> void:
	for v: float in [20.0, 45.0, 70.0]:
		await to_speed(v)
		var y0 := truck.global_rotation.y
		var most := 0.0
		var turned := 0.0
		for i in 120 * 4:
			input(0.35, 0, 1.0)
			await ticks(1)
			most = maxf(most, lean())
			turned += wrapf(y0 - truck.global_rotation.y, -PI, PI)
			y0 = truck.global_rotation.y
		var ok := most < (48.0 if truck.bike else 25.0) and not truck.fallen
		runner.check(ok and rad_to_deg(turned) > 40.0, "%s: Volllenkung bei %d km/h dreht %.0f Grad in 4 s, Neigung %.1f Grad, danach %.0f km/h" % [kind, v, rad_to_deg(turned), most, truck.speed_kmh()])


func _schlingern() -> void:
	await to_speed(60.0, WorldGen.Surf.TRACK)
	var most := 0.0
	for i in 120 * 8:
		input(0.4, 0, 1.0 if (i / 90) % 2 == 0 else -1.0)
		await ticks(1)
		most = maxf(most, lean())
	for i in 120 * 2:
		input(0.2)
		await ticks(1)
	runner.check(lean() < 6.0 and not truck.fallen, "%s: Slalom bei 60 auf der Piste, größte Neigung %.1f Grad, danach %.1f Grad" % [kind, most, lean()])


func _hang() -> void:
	await setup(WorldGen.Surf.EARTH, 14.0)
	truck.dt_train.mode = (truck.spec.modes as Array).back() as Drivetrain.Mode
	truck.dt_train.lock = int(truck.spec.locks)
	input(0, 0, 0, 1)
	await ticks(120)
	var y := truck.global_position.y
	for i in 120 * 10:
		input(0.7)
		await ticks(1)
	runner.check(truck.global_position.y - y > 3.0, "%s: 14 Grad Steigung, %.1f m Höhe in 10 s" % [kind, truck.global_position.y - y])
	var p := truck.global_position
	input(0, 1)
	await ticks(200)
	p = truck.global_position
	input()
	await ticks(400)
	runner.check(truck.global_position.distance_to(p) < 0.3, "hält am Hang (%.3f m)" % truck.global_position.distance_to(p))


## Schlüsselstelle von 18 m: mit aller Technik; wer keine Winde hat, muss sich schieben können
func _morast() -> void:
	var line := "%s:" % kind
	for q: Array in [["mud", 0.8, WorldGen.Surf.MUD, 0.0], ["mud", 1.0, WorldGen.Surf.MUD, 0.0], ["sand", 1.0, WorldGen.Surf.SAND, 0.0], ["hill", 1.0, WorldGen.Surf.EARTH, 20.0]]:
		await setup(q[2], q[3])
		var dir := -ground.global_basis.z
		var from := truck.global_position
		var tr: String = q[0]
		var depth: float = q[1]
		truck.trial_override = func(p: Vector3) -> Array:
			var d := (p - from).dot(dir)
			return [tr, depth * smoothstep(3.0, 6.0, d) * (1.0 - smoothstep(20.0, 23.0, d))] if d > 3.0 and d < 23.0 else []
		truck.dt_train.mode = (truck.spec.modes as Array).back() as Drivetrain.Mode
		truck.dt_train.lock = int(truck.spec.locks)
		input(0, 0, 0, 1)
		await ticks(60)
		var best := 0.0
		var still := 0
		var t := 0
		var pushed := false
		for i in 120 * 40:
			input(0.45)
			truck.pushing = 1.0 if pushed and not truck.has_winch() else 0.0
			await ticks(1)
			t += 1
			var d := (truck.global_position - from).dot(dir)
			still = 0 if d > best + 0.004 else still + 1
			best = maxf(best, d)
			if best > 25.0 or pushed and still > 480:
				break
			if still > 300:
				pushed = true
				if truck.has_winch():
					break
		line += "  %s %.1f: %s %.0f m in %.0f s%s" % [q[0], depth, "durch" if best > 25.0 else "steckt", best, t / 120.0, " (geschoben)" if pushed and not truck.has_winch() else ""]
		if not truck.has_winch():
			runner.check(best > 25.0, "%s kommt immer heraus: %s" % [kind, q[0]])
	print("   ", line)


func _rules() -> void:
	for k in Garage.ORDER:
		var s := Garage.spec(k)
		runner.check((s.spring as Array).size() == 2 and (s.seats as Array).size() >= 1 and (s.beds as Array).size() == int(s.loads), "%s: Tabelle vollständig" % k)
	var t := Truck.new()
	t.surface_override = 0
	add_child(t)
	Game.truck = t
	for k in Garage.ORDER + Garage.ORDER:
		var t0 := Time.get_ticks_usec()
		t.become(k)
		runner.check(t.kind == k and t.model != null and (Time.get_ticks_usec() - t0) < 1500000, "Wechsel zu %s in %.0f ms" % [k, (Time.get_ticks_usec() - t0) / 1000.0])
	runner.check(t.find_children("*", "CollisionShape3D", false, false).size() == (t.spec.boxes as Array).size(), "keine alten Kollisionsformen übrig")
