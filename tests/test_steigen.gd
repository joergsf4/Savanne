extends "res://tests/test_gangart.gd"
## Ein- und Aussteigen aller Fahrzeuge und Plätze: Ellbogen, Hände, Füße, Drehung, Helm.
## -- steigen [Fahrzeug]  |  -- steigen film <Ordner> <Fahrzeug> <Platz> [raus]      (film nicht headless)

const FILM := 0.16


func _seat_list(k: String) -> Array:
	var l: Array = range((main.truck.spec.seats as Array).size())
	if k == "gelaende":
		l.append_array([-1, -2, -3])
	return l


func _spawn(k: String, n: int, dir: int, done: Callable) -> Person:
	var b := Game.quests.board
	var p := Person.new()
	b.add_child(p)
	p.setup(20 + n, ["man", "woman", "engineer", "boy"][absi(n) % 4] if n >= 0 else "poacher")
	p.figure._near = 1e4
	if n < 0:
		p.pose = "cuffed"
	if dir > 0:
		var o := b.stand(n) + (b.stand(n) - main.truck.global_position) * Vector3(1, 0, 1) * 0.6
		p.global_position = main.world.ground(o.x, o.z)
		b.enter(p, n, done)
	else:
		b.leave(p, n, done)
	return p


func run() -> void:
	var a := OS.get_cmdline_user_args()
	await boot(3)
	main.set_process(false)
	Game.quests._next_radio = 1e9
	var film := a.size() > 1 and a[1] == "film"
	var t := main.truck
	if a.size() > 1 and a[1] == "fahrer":
		await _seated(a[2])
		Game.playing = false
		return
	if a.size() > 1 and a[1] == "fremde":
		await _others(a[2])
		Game.playing = false
		return
	var st := main._start_pose(main.world.places[0])
	for k: String in ([a[3]] if film else (Garage.ORDER if a.size() < 2 else [a[1]])):
		t.become(k)
		var o := st.origin + st.basis * Vector3(0, 0, -60)
		t.reset_to(main.world.ground(o.x, o.z), 0.4)
		Game.terrain.update_colliders(o)
		t.in_hand = 1.0
		for i in 90:
			await get_tree().physics_frame
		if film:
			await _strip(a[2], k, int(a[4]), -1 if a.size() > 5 else 1)
		else:
			await _measure(k)
	Game.playing = false


func _measure(k: String) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.global_position = main.truck.global_position + Vector3(4, 3, 4)
	var bad := {}
	for n: int in _seat_list(k):
		for dir: int in [1, -1]:
			var over := [false]
			var p := _spawn(k, n, dir, func() -> void: over[0] = true)
			var f := p.figure
			var last := {}
			var slid := 0.0
			var i := 0
			while not over[0] and i < 60 * 12:
				await get_tree().process_frame
				i += 1
				if over[0] or f._palm.size() < 2 or not f.detail:
					continue
				var j: Dictionary = Game.quests.board.jobs[0] if not Game.quests.board.jobs.is_empty() else {}
				var stg: String = j.get("st", "")
				var tm: float = j.get("t", 0.0)
				var now := _look(f)
				now["local"] = [f.global_transform.affine_inverse() * (now.hands[0] as Vector3), f.global_transform.affine_inverse() * (now.hands[1] as Vector3)]
				now["st"] = stg
				if not last.is_empty() and i > 4:
					var r := {}
					for s in 2:
						r["Hand"] = maxf(r.get("Hand", 0.0), (now.local[s] - last.local[s]).length() / DT)
					r["Drehung"] = absf(wrapf(now.yaw - last.yaw, -PI, PI)) / DT
					r["Kopf"] = (now.head - last.head).length() / DT
					r["Ort"] = (now.base - last.base).length() / DT if stg == "open" else 0.0
					if stg in ["open", "helmet"]:
						r["Rutschen"] = _planted(last, now)
						slid += r["Rutschen"] * DT * 100.0
						r["Rutschweg"] = slid
					r["Ellbogen"] = _elbow(f)
					if stg == "climb" and j.has("tr"):
						# Scheitel über der Dachhöhe, solange die Hüfte im Wagen ist
						var c := main.truck.to_local(f._head.global_transform * Vector3(0, 0.27, 0))
						var hp := main.truck.to_local(f._body.global_position)
						if absf(hp.x) < 0.75 and absf(c.x) < 0.72 and (n >= 0 or hp.z < 2.1):
							r["Dach"] = c.y - float(j.tr.port.roof)
					r["Fußsprung"] = maxf((now.pts[1] - last.pts[1]).length(), (now.pts[4] - last.pts[4]).length()) / DT
					for w: String in r:
						if not bad.has(w) or r[w] > bad[w][0]:
							bad[w] = [r[w], "Platz %d %s %s t %.2f (%s) %s" % [n, "rein" if dir > 0 else "raus", stg, tm, f.act, _why(f) if w == "Ellbogen" and r[w] > 0.0 else ("" if w not in ["Kopf", "Fußsprung"] else str([snappedf(rad_to_deg(f.rig.get("lean", 0.0)), 1.0), snappedf(f.scale.x, .01), (now.pts as Array).slice(0, 6, 1).map(func(q: Vector3) -> Vector3: return main.truck.to_local(q).snappedf(.01)), (last.pts as Array).map(func(q: Vector3) -> Vector3: return main.truck.to_local(q).snappedf(.01))]))]]
				last = now
			p.queue_free()
		for w in 25:
			await get_tree().physics_frame
	var most := {"Hand": 10.0, "Drehung": 6.0, "Kopf": 4.5, "Ort": 1.6, "Ellbogen": 0.0, "Fußsprung": 8.5, "Rutschweg": 5.0, "Dach": 0.08}
	for w: String in most:
		if bad.has(w):
			runner.check(bad[w][0] <= most[w], "%s: %s %.2f, erlaubt %.2f  %s" % [k, w, bad[w][0], most[w], bad[w][1].left(70)])
	cam.free()


## Der ruhigste aufgesetzte Punkt, m/s
func _planted(a: Dictionary, b: Dictionary) -> float:
	var any := INF
	for j in 6:
		if b.pts[j].y - b.base.y < TOP and a.pts[j].y - a.base.y < TOP:
			any = minf(any, Vector2(b.pts[j].x - a.pts[j].x, b.pts[j].z - a.pts[j].z).length())
	return 0.0 if any == INF else any / DT


func _strip(out: String, k: String, n: int, dir: int) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Game.clock = 11.0
	var t := main.truck
	var cams: Array[SubViewport] = []
	var img := Image.create(12 * 260, 3 * 300 * 2, false, Image.FORMAT_RGB8)
	var port: Dictionary = Boarding.PORTS[k][Boarding.port_of(n)]
	var side: float = port.side
	var at: Vector3 = (port.stand as Vector3) * 0.75 + Vector3(0, 0.55, 0)
	var eyes: Array[Vector3] = [Vector3(side * 3.6, 1.3, -3.0), Vector3(side * 3.6, 1.6, 3.2)]
	if side == 0.0:
		eyes = [Vector3(3.0, 1.2, 3.4), Vector3(-3.0, 1.6, 3.4)]
	if k == "motorrad":
		at = Vector3(-0.2, 0.55, 0.4)
		eyes = [Vector3(-3.4, 1.0, -2.6), Vector3(-2.4, 1.2, 4.2)]
	for e in eyes:
		var vp := SubViewport.new()
		vp.size = Vector2i(260, 300)
		vp.world_3d = get_viewport().world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.msaa_3d = Viewport.MSAA_4X
		add_child(vp)
		var c := Camera3D.new()
		vp.add_child(c)
		c.fov = 32
		c.make_current()
		c.global_position = t.global_transform * (at + e)
		c.look_at(t.global_transform * at)
		cams.append(vp)
	var main_cam := Camera3D.new()
	add_child(main_cam)
	main_cam.global_position = t.global_transform * (at + eyes[0])
	main_cam.look_at(t.global_transform * at)
	main_cam.make_current()
	var over := [false]
	var p := _spawn(k, n, dir, func() -> void: over[0] = true)
	var shot := 0
	var i := 0
	var go := false
	var tick := 0
	while shot < 36 and i < 900:
		await RenderingServer.frame_post_draw
		i += 1
		var js := Game.quests.board.jobs
		if not go:
			go = not js.is_empty() and js[0].st != "walk" or over[0]
		if go:
			if tick % int(FILM * 60.0) == 0:
				for v in 2:
					var s := cams[v].get_texture().get_image()
					s.convert(Image.FORMAT_RGB8)
					img.blit_rect(s, Rect2i(0, 0, 260, 300), Vector2i(shot % 12 * 260, (shot / 12 * 2 + v) * 300))
				shot += 1
			tick += 1
		if over[0] and dir > 0:
			break
	img.save_png("%s/%s_%d_%s.png" % [out, k, n, "rein" if dir > 0 else "raus"])
	runner.check(true, "Film %s" % k)


func _why(f: Figure) -> String:
	var o := ""
	for s in 2:
		var b := f._arm[s].basis.orthonormalized()
		var g: Vector3 = ((f.rig.hands[s] as Vector3) - f._hip) * f._b - f._sh[s] if f.rig.has("hands") else Vector3.ZERO
		o += " [Oberarm %.2v Unterarm %.2v Ziel ab Schulter %.2v w %.2f]" % [-b.y, (b * f._fore[s].basis.orthonormalized()) * Vector3.DOWN, g, f.rig.grip[s] if f.rig.has("grip") else 0.0]
	return o


## -- steigen fahrer <Ordner>: Fahrer und Mitfahrer aller Fahrzeuge, von vorn, von der Seite, von oben hinten
func _seated(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Game.clock = 11.0
	var t := main.truck
	var img := Image.create(4 * 440, 6 * 330, false, Image.FORMAT_RGB8)
	var vp := SubViewport.new()
	vp.size = Vector2i(440, 330)
	vp.world_3d = get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var c := Camera3D.new()
	vp.add_child(c)
	c.near = 0.05
	c.make_current()
	var o := t.global_position
	var row := 0
	for k: String in Garage.ORDER:
		t.become(k)
		t.reset_to(main.world.ground(o.x, o.z), 0.4)
		for i in 60:
			await get_tree().physics_frame
		for i in (t.spec.seats as Array).size():
			t.show_seat(i, i, ["engineer", "woman", "builder", "elder", "tourist", "girl"][i])
		var d: Vector3 = t.spec.driver if k != "motorrad" else Vector3(0, 0.7, 0.2)
		var at := d + Vector3(0.35 if k != "motorrad" else 0.0, 0.42, 0)
		var x := 0
		for e: Vector3 in [Vector3(0.5, 0.25, -2.6), Vector3(-2.3, 0.3, -0.5), Vector3(-0.35, 0.35, 0.75), Vector3(1.9, 0.9, -0.9)]:
			if k == "motorrad" and x == 2:
				e = Vector3(-1.6, 1.0, 1.8)
			c.fov = 34 if x != 2 or k == "motorrad" else 70
			c.global_position = t.global_transform * (at + e)
			c.look_at(t.global_transform * (at if x != 2 else d + Vector3(0, 0.3, -0.35)))
			for w in 4:
				await RenderingServer.frame_post_draw
			var s := vp.get_texture().get_image()
			s.convert(Image.FORMAT_RGB8)
			img.blit_rect(s, Rect2i(0, 0, 440, 330), Vector2i(x * 440, row * 330))
			x += 1
		row += 1
	img.save_png(out + "/fahrer.png")
	runner.check(true, "Fahrer")


## -- steigen fremde <Ordner>: Fahrer im Gegenverkehr und im Wagen der Wilderer
func _others(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Game.clock = 11.0
	var img := Image.create(4 * 440, 4 * 330, false, Image.FORMAT_RGB8)
	var vp := SubViewport.new()
	vp.size = Vector2i(440, 330)
	vp.world_3d = get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var c := Camera3D.new()
	vp.add_child(c)
	c.near = 0.05
	c.fov = 40
	c.make_current()
	var o := main.truck.global_position
	var row := 0
	for k: String in TrafficModel.KINDS + ["wilderer"]:
		var car: Node3D
		var g := main.world.ground(o.x + 8.0 + (12.0 if row == 3 else 0.0), o.z - 14.0 * row)
		var at := Vector3(-0.1, 1.1, 0.0)
		if k == "wilderer":
			var pc := PoacherCar.new()
			add_child(pc)
			pc.setup(main.world, PackedVector2Array([Vector2(g.x, g.z), Vector2(g.x, g.z - 20.0), Vector2(g.x, g.z - 40.0)]), g, 2)
			pc.set_physics_process(false)
			car = pc
		else:
			var m := TrafficModel.new()
			add_child(m)
			m.setup(k, 3)
			m.global_position = g
			car = m
			at = m._hub
		var x := 0
		for e: Vector3 in [Vector3(-0.5, 0.35, -2.2), Vector3(-1.9, 0.35, 0.0), Vector3(-1.3, 0.75, -0.7), Vector3(-5.5, 1.2, -4.0)]:
			c.global_position = car.global_transform * (at + e)
			c.look_at(car.global_transform * (at + Vector3(0, 0, 0.15)))
			for w in 4:
				await RenderingServer.frame_post_draw
			var s := vp.get_texture().get_image()
			s.convert(Image.FORMAT_RGB8)
			img.blit_rect(s, Rect2i(0, 0, 440, 330), Vector2i(x * 440, row * 330))
			x += 1
		row += 1
	img.save_png(out + "/fremde.png")
	runner.check(true, "Fremde Fahrer")
