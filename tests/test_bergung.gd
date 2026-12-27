extends "res://tests/test_quests.gd"
## Festgefahrenes mit der Winde bergen, mit dem Geländewagen und aus acht Richtungen. Schwer darf es sein,
## aber es muss gehen, und wer selbst rutscht, erfährt den Grund. -- bergung bus | auto | bild <Datei>


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var what := a[1] if a.size() > 1 else "bus"
	await boot(3)
	main.set_process(false)
	var qm := Game.quests
	qm._next_radio = 1e9
	var base := main.world.place_of_kind("village")
	var q := qm.factory.make("winch", base, 2) if what == "auto" else qm.factory.make("offroad", base, 5)
	qm.start(q)
	q.idx = 1
	var s := q.step()
	var t := main.truck
	var load: RigidBody3D = qm.nodes[s.ent]
	var home := load.global_transform
	var need := float(s.dist)
	s.dist = 1e9                 # der Auftrag soll zwischendurch nicht fertig werden
	var line := ""
	var tips := {}
	var dumb := 0
	for i in ([8] if what == "bild" else range(9)):
		load.global_transform = home
		load.linear_velocity = Vector3.ZERO
		load.angular_velocity = Vector3.ZERO
		load.set("_home", Vector3.INF)
		qm._slip = 0.0
		if i == 8:
			(load as Mired).hold = 60000.0      # mehr, als die Winde schafft
		var dir := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		await put(home.origin + dir * 24.0, atan2(dir.x, dir.z))
		var from := t.global_position
		t.winch.attach({"body": load, "pos": load.global_position + Vector3(0, 0.2, 0), "name": ""})
		t.winch.in_reel = 1.0
		var good := false
		var tip := ""
		for j in 60 * 45:
			await tick()
			if q.prompt.begins_with("Du rutschst"):
				tip = qm.step_text(q)
			good = WorldGen.flat_dist(home.origin, load.global_position) > need
			if what == "bild" and i == 8 and tip != "":
				main.set_process(true)
				await tick(40)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a[2])
				return
			if good or WorldGen.flat_dist(from, t.global_position) > 5.0:
				break
		if i < 8:
			line += "x" if good else "."
		else:
			runner.check(not good and tip.contains("Haken lösen"), "Zu schwer: der Hinweis erscheint im Auftrag (%s)" % tip)
		if tip != "":
			tips[tip] = true
		dumb += int(not good and tip == "")
		t.winch.detach()
		t.winch.in_reel = 0.0
	runner.check(line.count("x") >= 4, "%s: aus %d von 8 Richtungen machbar (%s)" % [q.title, line.count("x"), line])
	runner.check(dumb == 0, "Wer selbst rutscht, erfährt warum: %s" % ", ".join(tips.keys()))
	# Hinweise zu Untergrund und Gefälle
	t.winch.attach({"body": load, "pos": load.global_position, "name": ""})
	runner.check(Coach.advice(t) == "", "Beim Bergen rät niemand zum Gasgeben")
	t.winch.detach()
	var up := Coach.slip_advice(t, t.global_position + Vector3(20, -3, 0))
	runner.check(up[0].contains("bergab") or up[0].contains("Schlamm"), " / ".join(up))
