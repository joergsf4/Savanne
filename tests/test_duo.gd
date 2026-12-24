extends Node
## Die drei Freunde am Pistenrand: laufen hintereinander, bleiben am Rand, weichen aus.

var runner: Node


func run() -> void:
	for sd in range(1, 9):
		var w := WorldGen.new(sd)
		w.generate()
		var d := Duo.new()
		add_child(d)
		d.setup(w)
		Game.clock = 10.0
		var ok := not d.path.is_empty()
		var lo := INF
		var hi := 0.0
		var behind := 0
		var wet := 0
		var turns := 0
		var jump := 0.0
		var old := d.dir
		var far := Vector3(9999, 0, 9999)
		for i in 60 * 60 * 12 if ok else 0:
			var a := d.at.duplicate()
			d.step(1.0 / 30.0, far, 0.0)
			turns += 1 if d.dir != old else 0
			old = d.dir
			if i > 30:
				for k in 3:
					jump = maxf(jump, a[k].distance_to(d.at[k]) * 30.0)
					var r := w.road_dist(d.at[k].x, d.at[k].z)
					lo = minf(lo, r)
					hi = maxf(hi, r)
					wet += 1 if w.water_level(d.at[k].x, d.at[k].z) > d.at[k].y else 0
			behind += 1 if (d.s[0] - d.s[1]) * d.dir > 1.2 and (d.s[1] - d.s[2]) * d.dir > 1.0 else 0
		runner.check(ok and lo > 2.2 and hi < 6.2 and wet == 0 and behind > 60 * 60 * 12 * 0.95 and jump < 3.0, "Karte %d: Strecke %d m, %.1f bis %.1f m neben der Piste, %d Wenden, hintereinander %d %%, höchstens %.1f m/s" % [sd, d._len[-1] if ok else 0, lo, hi, turns, behind * 100 / (60 * 60 * 12), jump])
		if sd == 1:
			var p := d.at[0]
			d.step(1.0 / 30.0, p + Vector3(20, 0, 0), 50.0)
			for i in 60:
				d.step(1.0 / 30.0, p + Vector3(20, 0, 0), 50.0)
			runner.check(w.road_dist(d.at[0].x, d.at[0].z) > 6.0, "schneller Wagen: sie laufen ins Gras (%.1f m)" % w.road_dist(d.at[0].x, d.at[0].z))
			for i in 300:
				d.step(1.0 / 30.0, far, 0.0)
			var q := d.s[0]
			for i in 90:
				d.step(1.0 / 30.0, d.at[0] + Vector3(8, 0, 0), 0.0)
			q = d.s[0]
			for i in 30:
				d.step(1.0 / 30.0, d.at[0] + Vector3(8, 0, 0), 0.0)
			runner.check(absf(d.s[0] - q) < 0.01, "langsamer Wagen: sie bleiben stehen und schauen")
			for i in 300:
				d.step(1.0 / 30.0, d.at[0] + Vector3(8, 0, 0), 0.0)
			runner.check(absf(d.s[0] - q) > 1.0, "nach einer Weile gehen sie weiter")
		d.queue_free()
