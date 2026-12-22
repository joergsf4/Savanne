extends "res://tests/test_quests.gd"
## Tiere: Füße rutschen nicht, Herden fliehen vor dem Wagen, Vögel fliegen auf und landen wieder.


func run() -> void:
	await boot(3)
	main.set_process(false)
	Game.quests._next_radio = 1e9
	_feet()
	await _herds()
	await _birds()
	Game.playing = false


## Ein Fuß am Boden muss sich genau mit dem Lauftempo nach hinten bewegen.
func _feet() -> void:
	var cam := get_viewport().get_camera_3d()
	for k: String in ["zebra", "giraffe", "elephant", "antelope", "buffalo", "lioness", "warthog", "ostrich"]:
		var worst := 0.0
		var deep := 0.0
		for g: float in [0.4, 1.0, 2.4]:
			var c := Fauna.make(k)
			main.root.add_child(c)
			c.global_position = cam.global_position + Vector3(3, 0, 3)
			var v := g * sqrt(float(c.sp.leg) * 9.8)
			var n: int = c._legs.size()
			var old: Array[Vector3] = []
			for i in 160:
				c.tick(1.0 / 120.0, v)
				var now: Array[Vector3] = []
				for l in n:
					var s: Array = c.sp.feet[l]
					now.append(c.to_local(c._shins[l].to_global(Vector3(0, -(float(s[2]) * 1.02 - float(s[3])), 0))))
				if i > 40:
					# der tiefste Fuß trägt
					var lo := 0
					for l in n:
						if now[l].y < now[lo].y:
							lo = l
					deep = minf(deep, now[lo].y / float(c.sp.leg))
					if absf(now[lo].y - old[lo].y) < 0.0015 * float(c.sp.leg) and now[lo].y < 0.05 * float(c.sp.leg):
						worst = maxf(worst, absf((now[lo].z - old[lo].z) * 120.0 - v) / v)
				old = now
			c.free()
		runner.check(worst < 0.45 and deep > -0.10, "%s: Standfuß weicht höchstens %d %% vom Lauftempo ab, sinkt %.0f %% der Beinlänge ein" % [k, int(worst * 100.0), -deep * 100.0])


func _herds() -> void:
	var seen: Array[String] = []
	for h in Game.quests.herds:
		if h.kind in seen or not h.kind in ["zebra", "antelope", "elephant", "ostrich", "warthog", "lion"]:
			continue
		seen.append(h.kind)
		var c := h.center()
		await put(c + Vector3(75, 0, 0), PI * 0.5)
		c = h.center()
		var t := main.truck
		t.in_hand = 0.0
		var d0 := WorldGen.flat_dist(c, t.global_position)
		t.linear_velocity = (c - t.global_position).normalized() * 12.0
		var most := 0
		var top := 0.0
		for i in 120 * 8:
			c = h.center()
			t.in_steer = steer_to(Vector2(c.x, c.z))
			t.in_gas = 0.6 if t.speed_kmh() < 40.0 else 0.0
			await tick()
			var n := 0
			for a in h.animals:
				n += int(a.flee)
				top = maxf(top, a.v)
			most = maxi(most, n)
		t.in_gas = 0.0
		t.in_brake = 1.0
		await tick(120 * 9)
		t.in_brake = 0.0
		var still := 0
		for a in h.animals:
			still += int(a.flee)
		runner.check(most >= h.animals.size() - 1 and top > float(Herd.SPEED[h.kind]) * 0.6 and still == 0, "%s: %d von %d fliehen (bis %.0f km/h, Abstand war %.0f m), danach wieder ruhig" % [h.kind, most, h.animals.size(), top * 3.6, d0])


func _birds() -> void:
	var seen: Array[String] = []
	for n in main.root.get_children():
		var b := n as Birds
		if b == null or b.kind in seen or b.flock.is_empty():
			continue
		seen.append(b.kind)
		if b.flying:
			b._left = 0.0
		await put(b.home + Vector3(110, 0, 20))
		for i in 200:
			await tick(20)
			if b.flock.all(func(q: Dictionary) -> bool: return q.st == Birds.SIT):
				break
		var sat := b.flock.all(func(q: Dictionary) -> bool: return q.st == Birds.SIT)
		var s := b._site
		await put(s + Vector3(9, 0, 4))
		var up := 0.0
		for i in 60:
			await tick(10)
			for q in b.flock:
				up = maxf(up, (q.pos as Vector3).y - s.y)
		var all := b.flock.all(func(q: Dictionary) -> bool: return q.st != Birds.SIT)
		b._left = 0.0
		var secs := 0.0
		for i in 240:
			await tick(20)
			secs += 20.0 / 120.0
			if b.flock.all(func(q: Dictionary) -> bool: return q.st == Birds.SIT):
				break
		var down := b.flock.all(func(q: Dictionary) -> bool: return q.st == Birds.SIT)
		runner.check(sat and all and up > 2.0 and down, "%s: %d Vögel sitzen (%s), fliegen auf (%s, %.0f m hoch) und landen nach %.0f s (%s), %.0f m weiter" % [b.kind, b.flock.size(), sat, all, up, secs, down, WorldGen.flat_dist(s, b._site)])
	runner.check(seen.size() >= 6, "Vogelarten auf der Karte: %s" % ", ".join(seen))
