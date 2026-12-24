extends "res://tests/test_game.gd"
## Fluchtstrecken: lang genug, ohne Kehren und frei von Häusern.
## -- flucht [Seed]


func run() -> void:
	var a := OS.get_cmdline_user_args()
	await boot(a[1].to_int() if a.size() > 1 else 3)
	main.set_process(false)
	var f := Game.quests.factory
	var w := main.world
	var space := main.truck.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.7, 0.8, 4.0)
	q.shape = b
	q.exclude = [main.truck.get_rid()]
	var hits := {}
	var short := INF
	var sharp := 0.0
	var st := w.place_of_kind("ranger")
	for i in 10:
		var h := f._hideout(st.pos)
		for p: PackedVector2Array in [h.path, h.back]:
			short = minf(short, f._len(p))
			for k in range(3, p.size() - 3):
				var d := p[k + 1] - p[k]
				sharp = maxf(sharp, absf((p[k] - p[k - 3]).angle_to(p[k + 3] - p[k])))
				q.transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), w.ground(p[k].x, p[k].y) + Vector3(0, 1.3, 0))
				for r in space.intersect_shape(q, 4):
					var n := r.collider as Node
					hits["%s %s" % [n.get_parent().name, p[k].round()]] = w.surface_at(p[k].x, p[k].y)
	runner.check(short > 700.0, "kürzeste Fluchtstrecke %.0f m, schärfster Knick %.0f Grad" % [short, rad_to_deg(sharp)])
	runner.check(hits.is_empty(), "Strecke frei von Hindernissen %s" % hits)
	Game.playing = false
