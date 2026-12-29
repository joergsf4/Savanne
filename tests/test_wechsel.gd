extends "res://tests/test_gangart.gd"
## -- wechsel: Ellbogen in den Übergängen zwischen allen Haltungen

func run() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var acts := ["idle", "talk", "wave", "cheer", "jubel", "surrender", "hitch", "photo", "spy", "clap", "dance", "laugh", "carry", "point", "selfie", "look_out", "scroll", "pound", "hoe", "hammer", "sit", "drum", "cuffed", "survey", "turn_rope", "skip", "hang", "stir", "sweep", "draw", "feed", "weave", "read", "tell", "kick", "@gehen"]
	var bad := []
	var fast := []
	for a: String in acts:
		for b: String in acts:
			# Vom Boden geht niemand ohne ein paar Schritte ans Brunnenseil
			if a == b or b == "draw" and a in ["sit", "tell", "drum", "read", "weave"]:
				continue
			var worst := 0.0
			var long := 0
			var hand := 0.0
			for sd in (2 if "survey" in [a, b] else 3):      # am Vermessungsgerät stehen nur Erwachsene
				var f := Figure.new()
				add_child(f)
				f.setup(sd * 2 + 1, ["man", "woman", "boy"][sd])
				f._wait = 1e9
				var last := [Vector3.ZERO, Vector3.ZERO]
				var n := 0
				for i in 110:
					var c := a if i < 50 else b
					var v := 1.25 if c == "@gehen" else 0.0
					f.act = "idle" if v > 0.0 else c
					f.position.z -= v / 60.0
					cam.position = f.position + Vector3(0, 2, 5)
					f.phase += 0.09
					f.tick(1.0 / 60.0, v)
					if i >= 50:
						var e := _elbow(f)
						worst = maxf(worst, e)
						n += int(e > 15.0)
						for s in 2:
							hand = maxf(hand, (f._palm[s].global_position - last[s] + Vector3(0, 0, v / 60.0)).length() * 60.0)
					for s in 2:
						last[s] = f._palm[s].global_position
				long = maxi(long, n)
				f.free()
			bad.append([long, worst, a, b])
			fast.append([hand, a, b])
	bad.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	fast.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("%d von %d Übergängen mit mehr als 4 falschen Bildern" % [bad.filter(func(x: Array) -> bool: return x[0] > 4).size(), bad.size()])
	for x: Array in bad.slice(0, 25):
		print("  %d Bilder, bis %.0f Grad: %s -> %s" % x)
	print("schnellste Hand: ", fast.slice(0, 5))
	runner.check(bad[0][0] <= 4, "Ellbogen in Übergängen")
	runner.check(fast[0][0] < 16.0, "Hände")
