extends "res://tests/test_game.gd"
## Schadensmodell: Treffer, Wirkung beim Fahren, Blech, Flicken, Speichern.
## -- schaden <Fahrzeug>  oder  -- schaden spiel  oder mit Fenster  -- schaden bilder <Ordner> [Fahrzeug]

var truck: Truck
var ground: StaticBody3D

const BLOWS := {
	"vorn": [Vector3(0.45, 0.35, 0), Vector3(0, 0, 1)], "hinten": [Vector3(-0.5, 0.4, 0), Vector3(0, 0, -1)],
	"rechts": [Vector3(0, 0.55, -0.1), Vector3(-1, 0, 0)], "dach": [Vector3(0.3, 0, 0.2), Vector3(0, -1, 0)],
}


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var k := a[1] if a.size() > 1 else "gelaende"
	if k == "spiel":
		await _spiel()
	elif k == "bilder":
		await _bilder(a[2], a[3] if a.size() > 3 else "")
	else:
		await _treffer(k)
		await _blech(k)
		await _stoffe(k)
		await _fahren(k)
		await _aufprall(k)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func setup(k: String, slope := 0.0) -> void:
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
	ground.rotation.x = atan(slope)
	truck = Truck.new()
	truck.surface_override = WorldGen.Surf.ROAD
	add_child(truck)
	Game.truck = truck
	if k != "gelaende":
		truck.become(k)
	truck.global_transform = Transform3D(Basis(Vector3.RIGHT, atan(slope)), Vector3(0, 0.6, 0))
	truck.reset_physics_interpolation()
	await ticks(260)


## Punkt auf der Außenhaut in Blickrichtung des Treffers
func spot(n: String) -> Vector3:
	var p: Vector3 = BLOWS[n][0]
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for q: Array in truck.spec.boxes:
		lo = lo.min((q[1] as Vector3) - (q[0] as Vector3) * 0.5)
		hi = hi.max((q[1] as Vector3) + (q[0] as Vector3) * 0.5)
	match n:
		"vorn":
			p.z = lo.z
		"hinten":
			p.z = hi.z
		"rechts":
			p.x = hi.x
		"dach":
			p.y = hi.y
	if truck.bike:
		p.x = clampf(p.x, lo.x, hi.x)
	return p


func wreck() -> void:
	var d := truck.damage
	for k: String in d.part:
		d.part[k] = 1.0
	d.strut.fill(1.0)
	for i in 4:
		d._wear_tyre(i, 1.0)
	truck.heat = 1.0
	truck.condition = 1.0


func _treffer(k: String) -> void:
	await setup(k)
	var d := truck.damage
	runner.check(d.empty() and truck.model._work == null, "%s: neu ist alles heil und kostet nichts" % k)
	truck.strike(spot("vorn"), BLOWS.vorn[1], 0.3)
	runner.check(d.empty(), "Ein Antippen hinterlässt nichts")
	truck.strike(spot("vorn"), BLOWS.vorn[1], 2.0)
	runner.check(d.dents.size() == 1 and d.list() == ["Blech"], "Leicht: nur eine Schramme (%s)" % ", ".join(d.list()))
	truck.condition = 100.0
	truck.strike(spot("vorn"), BLOWS.vorn[1], 25.0)
	var hood := int(d.loose.get("hood", 0)) + int(d.loose.get("bumper", 0))
	runner.check(d.part.cooler > 0.45 and d.part.engine > 0.3 and d.strut[2] == 0.0 and d.strut[3] == 0.0, "Vorn: Kühler %.2f, Motor %.2f, Lenkung %.2f" % [d.part.cooler, d.part.engine, d.part.steering])
	if not truck.bike:
		runner.check(d.lamp[1] and not d.lamp[2] and not d.lamp[3], "Scheinwerfer rechts kaputt, hinten heil")
	else:
		runner.check(d.loose.size() == 1, "Ein Spiegel hängt: %s" % d.loose)
	if truck.model._tags.has("bumper"):
		runner.check(hood >= 1, "Vorn löst sich etwas: %s" % d.loose)
		var sheds: Array[String] = []
		truck.shed.connect(func(n: String) -> void: sheds.append(n))
		for i in 2:
			await get_tree().process_frame
		truck.strike(spot("vorn"), BLOWS.vorn[1], 25.0)
		runner.check("bumper" in sheds and get_tree().get_nodes_in_group("leftover").size() == sheds.size(), "Noch ein Schlag: %s" % ", ".join(sheds))
		for x: RigidBody3D in get_tree().get_nodes_in_group("leftover"):
			for i in 60:           # der Drall ist zufällig, manches Teil kippt erst nach ein paar Sekunden um
				await ticks(20)
				if i > 8 and x.linear_velocity.length() < 0.02 and x.angular_velocity.length() < 0.02:
					break
			runner.check(x.global_position.y > -0.1 and x.global_position.y < 0.8, "Das Teil liegt auf dem Boden (%.2f m)" % x.global_position.y)
			x.free()
	truck.condition = 100.0
	runner.check(d.empty(), "Zustand 100 heißt heil")
	truck.strike(spot("rechts"), BLOWS.rechts[1], 25.0)
	runner.check(d.part.cooler == 0.0 and d.part.engine == 0.0 and (truck.bike or d.strut[0] == 0.0), "Seite: Motor und linke Räder bleiben heil")
	truck.condition = 100.0
	truck.strike(spot("dach"), BLOWS.dach[1], 25.0)
	runner.check(not true in d.lamp and d.tyre.max() < 1.0, "Dach: Lampen und Reifen bleiben heil, %s" % ", ".join(d.list()))
	truck.condition = 100.0
	for i in 30:
		d.jolt(1, 5.0)
	d.jolt(0, 60.0)
	runner.check(d.strut[1] == 1.0 and (d.flat(1) and not d.flat(0) if not truck.bike else not d.flat(1)), "Durchschlagen: Federung vorn rechts, höchstens ein Reifen platt %s" % str(d.tyre))
	truck.condition = 100.0


func _verts(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		var me: ArrayMesh = n.mesh
		for i in me.get_surface_count():
			out.append(me.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	for c in n.get_children():
		_verts(c, out)


func _count(kind: String) -> int:
	var me: ArrayMesh = (truck.model._inst[kind] as MeshInstance3D).mesh
	return 0 if me.get_surface_count() == 0 else (me.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


func _blech(k: String) -> void:
	await setup(k)
	var m := truck.model
	var before := {}
	for kind: String in m._inst:
		before[kind] = _count(kind)
	var worst := 0
	var cold := 0
	var steps: Array[int] = []
	var all := 0
	for round in 2:
		for n: String in BLOWS:
			truck.strike(spot(n), BLOWS[n][1], 22.0)
			var t0 := Time.get_ticks_usec()
			m.wear(truck.damage)
			var first := Time.get_ticks_usec() - t0
			worst = maxi(worst, first)
			while not m._work._todo.is_empty():
				t0 = Time.get_ticks_usec()
				var job: String = m._work._todo[0]
				m._work.step()
				var us := Time.get_ticks_usec() - t0
				all += us
				steps.append(us)
				if us > 8000 and round == 1:
					print("      %s braucht %.1f ms" % [job, us / 1000.0])
				if round == 1:
					worst = maxi(worst, us)
				else:
					cold = maxi(cold, us)
	print("   Beim ersten Treffer bis %.1f ms" % (cold / 1000.0))
	print("   Längster Schritt %.1f ms, im Mittel %.1f ms je Treffer, %d Beulen" % [worst / 1000.0, all / 8000.0, truck.damage.dents.size()])
	# Einzelne Ausreißer macht der Rechner, wenn alle Tests zugleich laufen
	steps.sort()
	var most := steps[int(steps.size() * 0.95)]
	runner.check(most < 25000, "Ein Treffer hält das Bild nicht lange auf (95 %% der Schritte unter %.1f ms)" % (most / 1000.0))
	var more := 0
	for kind: String in m._inst:
		more += _count(kind) - int(before[kind])
	runner.check(more < 150000, "Zusätzliche Ecken: %d" % more)
	var bad := 0
	var lists: Array = []
	_verts(m, lists)
	for l: PackedVector3Array in lists:
		for v in l:
			bad += int(not v.is_finite() or v.length() > 12.0)
	runner.check(bad == 0, "Keine ungültigen Ecken")
	# Verschiebung bleibt in den Grenzen, der Fahrer bleibt unberührt
	var far := Vector3.ZERO
	for i in 4000:
		var p := Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 2.1), randf_range(-2.8, 2.8))
		far = far.max((m._work.push(p) - p).abs())
	runner.check(far.x <= m._work.most.x + 0.001 and far.y <= m._work.most.y + 0.001 and far.z <= m._work.most.z + 0.001, "Tiefste Beulen %.2f / %.2f / %.2f m" % [far.x, far.y, far.z])
	var seat: Vector3 = truck.spec.driver
	runner.check((m._work.push(seat) - seat).length() < 0.09, "Am Fahrersitz %.0f mm" % ((m._work.push(seat) - seat).length() * 1000.0))
	if m.door_count() > 0:
		m.swing(0, 1.0)
		var some := 0
		var ls: Array = []
		_verts(m._leaves[0], ls)
		for l: PackedVector3Array in ls:
			some += l.size()
		runner.check(some > 100 and m._leaves[0].visible, "Verbeulte Tür geht auf (%d Ecken)" % some)
		truck.strike(spot("rechts"), BLOWS.rechts[1], 10.0)
		m.wear(truck.damage)
		m._work.finish()
		runner.check(m._leaves.size() == m.door_count() and m._leaves[0].visible, "Treffer bei offener Tür")
		m.swing(0, 0.0)
	# Halb bezahlt: Technik heil, Blech noch nicht
	truck.condition = 40.0
	truck.damage.part.engine = 0.8
	truck.mend(30.0)
	runner.check(truck.condition == 70.0 and truck.damage.part.engine == 0.0 and not truck.damage.dents.is_empty(), "Halbe Reparatur: Technik zuerst")
	truck.mend(30.0)
	runner.check(truck.damage.empty() and truck.condition == 100.0, "Ganze Reparatur")
	for i in 3:
		await get_tree().process_frame
	m._work.finish()
	var same := true
	for kind: String in before:
		same = same and _count(kind) == int(before[kind])
	runner.check(same and m._work._hang.is_empty() and m._work._bay == null, "Netze wieder wie neu")


## Starres verrückt, Glas bricht, nur Blech verbeult
func _stoffe(k: String) -> void:
	await setup(k)
	var m := truck.model
	runner.check(not m._solids.is_empty() or k == "bus", "%s: %d starre Teile" % [k, m._solids.size()])
	var stray := 0
	var marked := 0
	for kind: String in m._kits:
		for c: Color in (m._kits[kind] as MeshKit).c:
			var id := roundi((1.0 - c.a) * 16.0)
			stray += int(id > m._solids.size() or kind == "rubber" and id == 0)
			marked += int(id > 0)
	runner.check(stray == 0 and marked > 0, "Gummi ist immer starr (%d Ecken markiert)" % marked)
	var rigid := {}
	for kind: String in m._kits:
		rigid[kind] = _marked(kind)
	# Leichter Treffer an der Seite: kein Glasbruch
	truck.strike(spot("rechts"), BLOWS.rechts[1], 3.0)
	runner.check(truck.damage.glass.is_empty(), "Schramme an der Seite: Glas bleibt heil")
	truck.condition = 100.0
	for i in 2:
		for n: String in ["vorn", "hinten", "dach"]:
			truck.strike(spot(n), BLOWS[n][1], 26.0)
	m.wear(truck.damage)
	m._work.finish()
	var same := true
	for kind: String in rigid:
		same = same and _marked(kind) == rigid[kind]
	runner.check(same, "Starre Teile werden weder geteilt noch verändert")
	# Jedes starre Teil einmal genau treffen
	truck.condition = 100.0
	for s in m._solids:
		var at := Vector3(s.x, s.y, s.z)
		var into := Vector3(0, 0, -signf(s.z)) if absf(s.z) > 1.7 else Vector3.DOWN
		truck.strike(at, into, 26.0)
		m._work.dmg = truck.damage
		var by := m._work.shift(s)
		runner.check(by.dot(into) > 0.01 and by.length() < 0.35, "Starres Teil bei %s verrückt um %.0f mm" % [at, by.length() * 1000.0])
	# Lampengläser behalten ihre Form: alle Kanten so lang wie vorher
	truck.condition = 100.0
	truck.strike(spot("vorn"), BLOWS.vorn[1], 26.0)
	truck.strike(spot("hinten"), BLOWS.hinten[1], 26.0)
	m._work.dmg = truck.damage
	var bend := 0.0
	var moved := 0.0
	for kind: String in m._lenses:
		var src: MeshKit = m._lenses[kind]
		var x := VehicleModel._kit()
		VehicleModel._copy(x, src, 0, src.v.size())
		m._work._shifted(x)
		for i in range(0, x.v.size(), 3):
			moved = maxf(moved, x.v[i].distance_to(src.v[i]))
			for j in 3:
				bend = maxf(bend, absf(x.v[i + j].distance_to(x.v[i + (j + 1) % 3]) - src.v[i + j].distance_to(src.v[i + (j + 1) % 3])))
	runner.check(bend < 0.001 and moved > 0.01, "Lampengläser verrücken bis %.0f mm und bleiben in Form" % (moved * 1000.0))
	# Heile Scheiben sind glatt, die anderen gebrochen
	var worst := 0.0
	for i in m._pane_q.size():
		if not truck.damage.glass.has(i):
			worst = maxf(worst, m._work.strain(i))
	runner.check(worst <= Bodywork.BRITTLE, "Heiles Glas: Rahmen höchstens %.0f mm verzogen, gebrochen: %s" % [worst * 1000.0, truck.damage.glass])
	truck.condition = 100.0
	var f := m.windscreen()
	if f < 0:
		return
	truck.strike(spot("vorn"), BLOWS.vorn[1], 18.0)
	runner.check(int(truck.damage.glass.get(f, 0)) == 1, "Frontscheibe springt")
	var q: Array = m._pane_q[f]
	var at: Vector3 = (q[0] + q[1]) * 0.5
	truck.strike(at, Vector3(0, 0, 1), 10.0)
	runner.check(int(truck.damage.glass[f]) == 1, "Verbundglas hält zusammen")
	truck.strike(at, Vector3(0, 0, 1), 25.0)
	runner.check(int(truck.damage.glass[f]) == 2, "Schwerer Schlag auf die gesprungene Scheibe: sie ist weg")
	truck.condition = 100.0
	var side := -1
	for i in m._pane_q.size():
		if (m._pane_q[i][0] as Vector3).x > 0.7 and (m._pane_q[i][1] as Vector3).x > 0.7:
			side = i
			break
	if side >= 0:
		truck.strike((m._pane_q[side][0] + m._pane_q[side][1]) * 0.5, Vector3(-1, 0, 0), 12.0)
		runner.check(int(truck.damage.glass.get(side, 0)) == 2, "Seitenfenster zerspringt sofort: %s" % truck.damage.glass)
	truck.condition = 100.0


## Ecken der starren Teile, so wie sie an die Grafik gehen
func _marked(kind: String) -> PackedVector3Array:
	var o := PackedVector3Array()
	var me: ArrayMesh = (truck.model._inst[kind] as MeshInstance3D).mesh
	if me.get_surface_count() > 0:
		var a := me.surface_get_arrays(0)
		for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			if (a[Mesh.ARRAY_COLOR] as PackedColorArray)[i].a < 0.99:
				o.append(a[Mesh.ARRAY_VERTEX][i])
	return o


func _fahren(k: String) -> void:
	# Anfahren und Spur halten mit allem, was kaputt sein kann
	await setup(k)
	var p0 := truck.global_position
	var top := 0.0
	wreck()
	runner.check(truck.damage.power(1.0) >= 0.5 and truck.damage.tyre.count(1.0) <= 1, "Schlimmster Fall: %.0f %% Leistung" % (truck.damage.power(1.0) * 100.0))
	for i in 120 * 14:
		truck.in_gas = 0.7
		var off := truck.global_position.x
		truck.in_steer = clampf(-off * 0.12 - truck.linear_velocity.x * 0.25, -0.6, 0.6)
		truck.heat = 1.0
		await ticks(1)
		top = maxf(top, truck.speed_kmh())
	var gone := truck.global_position - p0
	runner.check(-gone.z > 60.0 and absf(gone.x) < 3.0 and not truck.fallen and truck.global_basis.y.y > 0.9, "Wrack fährt: %.0f m in 14 s, %.0f km/h, %.1f m neben der Spur" % [-gone.z, top, gone.x])
	await setup(k, 0.16)
	wreck()
	var s0 := truck.global_position
	if 2 in truck.spec.modes:
		truck.dt_train.mode = Drivetrain.Mode.L4
	for i in 120 * 14:
		truck.in_gas = 1.0
		truck.heat = 1.0
		truck.in_steer = clampf(-truck.global_position.x * 0.12 - truck.linear_velocity.x * 0.25, -0.6, 0.6)
		await ticks(1)
	runner.check(truck.global_position.distance_to(s0) > 25.0 and truck.global_position.y > s0.y and not truck.fallen, "Wrack kommt 16 %% Steigung hinauf: %.0f m" % truck.global_position.distance_to(s0))
	truck.damage.part.cooler = 0.0
	await ticks(1300)
	runner.check(truck.heat == 0.0, "Ohne Leck kühlt der Motor auch bei Vollgas ab")
	truck.patch()
	runner.check(not truck.damage.patchable() and truck.damage.tyre.max() == 0.0 and truck.damage.power(0.0) > 0.85, "Geflickt: %.0f %% Leistung" % (truck.damage.power(0.0) * 100.0))


## Echter Zusammenstoß mit einem Pfosten vorn rechts
func _aufprall(k: String) -> void:
	for kmh: float in [6.0, 30.0, 50.0]:
		await setup(k)
		var pole := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.height = 4.0
		cy.radius = 0.3
		cs.shape = cy
		pole.add_child(cs)
		add_child(pole)
		pole.position = Vector3(0.0 if truck.bike else 0.4, 1, -8)
		await ticks(4)
		truck.linear_velocity = -truck.global_basis.z * kmh / 3.6
		for w in truck.wheels:
			w.omega = kmh / 3.6 / w.r
		truck.in_gas = 0.0
		await ticks(400)
		for i in 3:
			await get_tree().process_frame
		var d := truck.damage
		var at := Vector3.ZERO if d.dents.is_empty() else d.dents[0].p as Vector3
		var into := Vector3.ZERO if d.dents.is_empty() else d.dents[0].d as Vector3
		print("   Pfosten mit %.0f km/h: Zustand %.0f, %s, Beule bei %s nach %s" % [kmh, truck.condition, ", ".join(d.list()), at, into])
		if kmh < 10.0:
			runner.check(truck.condition > 97.5 and not d.patchable(), "Rempler kostet fast nichts")
		else:
			runner.check(not d.dents.is_empty() and into.z > 0.7 and at.z < float(truck.spec.axles[0]) + 0.6 and absf(at.x) < 1.0, "Beule sitzt vorn, wo der Pfosten steht")
		pole.queue_free()


# --- im Spiel ---------------------------------------------------------------

func press(on: bool) -> void:
	if on:
		Input.action_press("interact")
	else:
		Input.action_release("interact")


func _start() -> void:
	await boot(3)
	truck = main.truck


func _spiel() -> void:
	await _start()
	var w: WorldGen = main.world
	# Weit weg von jedem Ort
	var at := Vector3.ZERO
	for i in 4000:
		var p := Vector3(randf_range(-1500, 1500), 0, randf_range(-1500, 1500))
		var n := w.nearest_place(p)
		if WorldGen.flat_dist(n.pos, p) > float(n.r) + 80.0 and w.road_dist(p.x, p.z) < 2.0:
			at = w.ground(p.x, p.z)
			break
	truck.reset_to(at, 0.0)
	Game.terrain.update_colliders(at)
	await ticks(200)
	truck.condition = 60.0
	truck.damage.tyre[1] = 1.0
	truck.damage.part.cooler = 0.9
	truck.damage.lamp[0] = true
	await ticks(6)
	runner.check(main.hud.fix_prompt.contains("flicken"), "Hinweis: %s" % main.hud.fix_prompt)
	press(true)
	await ticks(int(120 * Main.FIX * 0.5))
	press(false)
	runner.check(truck.damage.flat(1) and main.hud.fix > 0.2, "Zu früh losgelassen, noch platt")
	await ticks(400)
	Game.quests.radio = Game.quests.running[0] if not Game.quests.running.is_empty() else Quest.new()
	Game.quests.radio_t = 10.0
	await ticks(3)
	runner.check(main.hud.fix_prompt == "", "Funk geht vor")
	Game.quests.radio = null
	await ticks(3)
	press(true)
	await ticks(int(120 * Main.FIX) + 30)
	press(false)
	runner.check(not truck.damage.flat(1) and absf(float(truck.damage.part.cooler) - 0.3) < 0.01 and truck.damage.lamp[0] and absf(truck.condition - 60.0) < 0.5, "Geflickt: Reifen dicht, Lampe und Zustand bleiben")
	await ticks(4)
	runner.check(main.hud.fix_prompt == "", "Kein Hinweis mehr")

	# Speichern, Wechseln, Laden
	truck.strike(spot("vorn"), Vector3(0, 0, 1), 20.0)
	var was := str(truck.damage.to_dict())
	runner.check(Game.save_game(), "Gespeichert")
	var s := Game.read_save()
	var d2 := Damage.new()
	d2.from_dict(s.get("damage"), s.condition)
	runner.check(str(d2.to_dict()) == was, "Schaden übersteht den Spielstand")
	Game.cars["bus"] = {}
	runner.check(Game.switch_car("bus") and truck.damage.empty(), "Umsteigen: der Bus ist heil")
	await ticks(20)
	runner.check(Game.switch_car("gelaende") and str(truck.damage.to_dict()) == was, "Zurück im verbeulten Wagen")
	# Das Blech wird nach und nach verformt, je nach Last des Rechners über unterschiedlich viele Bilder
	for i in 60:
		await ticks(20)
		if truck.model._work != null and truck.model._work._todo.is_empty():
			break
	runner.check(truck.model._work != null and truck.model._work._todo.is_empty(), "Beulen sind wieder zu sehen")
	d2.from_dict(null, 40.0)
	runner.check(d2.dents.is_empty() and d2.part.engine > 0.2 and d2.tyre.max() == 0.0, "Alter Spielstand: Verschleiß ohne Beulen")

	# Werkstatt
	for half: bool in [true, false]:
		truck.condition = 40.0
		truck.strike(spot("vorn"), Vector3(0, 0, 1), 20.0)
		Game.money = 36 if half else 500
		var g := w.place_of_kind("garage")
		var menu := PlaceMenu.new()
		add_child(menu)
		menu.setup(g)
		await ticks(2)
		var b: Button = null
		for x: Button in menu.find_children("*", "Button", true, false):
			if x.text.begins_with("Reparieren"):
				b = x
		runner.check(b != null and not b.disabled, "Werkstatt: %s" % (b.text if b != null else "kein Knopf"))
		b.pressed.emit()
		if half:
			runner.check(truck.condition < 100.0 and not truck.damage.dents.is_empty(), "Wenig Geld: Zustand %.0f, %s" % [truck.condition, ", ".join(truck.damage.list())])
		else:
			runner.check(truck.condition == 100.0 and truck.damage.empty(), "Alles heil für %d Münzen" % (500 - Game.money))
		menu.queue_free()
		await ticks(2)
	truck.damage.tyre[0] = 1.0
	truck.condition = 20.0
	main.tow()
	runner.check(truck.condition == 35.0 and not truck.damage.patchable(), "Abschleppen flickt mit")


# --- Bilder ------------------------------------------------------------------

func _bilder(dir: String, only: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _start()
	var cam := Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	Game.clock = 9.5
	main.hud.visible = false
	var w: WorldGen = main.world
	var g := w.place_of_kind("garage")
	var st := main._start_pose(g)
	for k: String in Garage.ORDER:
		if only != "" and only != k:
			continue
		if k != truck.kind:
			truck.become(k)
		truck.reset_to(st.origin, st.basis.get_euler().y)
		Game.terrain.update_colliders(st.origin)
		await ticks(150)
		for level: Array in [["leicht", 3.0, 1], ["mittel", 10.0, 1], ["schwer", 24.0, 1], ["wrack", 26.0, 2]]:
			truck.condition = 100.0
			for i in int(level[2]):
				for n: String in BLOWS:
					if n != "dach" or level[0] == "wrack":
						truck.strike(spot(n), BLOWS[n][1], level[1])
				await ticks(20)
			await ticks(30)
			for v: Array in [["vorn", Vector3(3.6, 1.9, -5.2)], ["hinten", Vector3(-3.8, 1.8, 5.4)]]:
				if v[0] == "hinten" and level[0] in ["leicht", "mittel"]:
					continue
				var f := 1.25 if k == "berge" else 0.55 if truck.bike else 1.0
				cam.global_position = truck.global_transform * ((v[1] as Vector3) * f)
				cam.look_at(truck.global_transform * Vector3(0, 0.6 * f, 0))
				cam.make_current()
				await _grab("%s/%s_%s_%s.png" % [dir, k, level[0], v[0]])
			if level[0] == "mittel" and not truck.bike:
				truck.model.swing(0, 1.0)
				cam.global_position = truck.global_transform * Vector3(5.0, 1.8, -1.5)
				cam.look_at(truck.global_transform * Vector3(0, 0.7, 0))
				await _grab("%s/%s_tuer.png" % [dir, k])
				truck.model.swing(0, 0.0)
			if level[0] == "schwer" and not truck.bike:
				truck.glass.visible = false
				truck.driver.visible = false
				cam.global_transform = truck.global_transform * Transform3D(Basis.IDENTITY, truck.spec.eye)
				await _grab("%s/%s_cockpit.png" % [dir, k])
				truck.glass.visible = true
				truck.driver.visible = true
	truck.condition = 100.0


func _grab(p: String) -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
	print("   Bild ", p)
