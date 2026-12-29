extends Node
## -- ellbogen: jede Haltung, jede Geste, Gehen und Rennen
## In welche Richtung knickt der Unterarm, verglichen mit dem, was eine Schulter kann?
var runner: Node

func run() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var jobs := []
	for a: String in ["idle","talk","wave","hitch","laugh","jubel","cheer","surrender","kneel_up","kneel_down","cuffed","captive","cuff","cuff_low","lead","carry","draw","pound","hoe","sweep","stir","hammer","hang","feed","stoop","weave","read","plan","sit","drum","clap","tell","dance","skip","turn_rope","kick","photo","kneel_photo","selfie","point","spy","look_out","scroll","survey"]:
		jobs.append([a, 0.0])
	for g in [1, 2, 3, 4, 5, 6, 7, 8]:
		jobs.append(["#%d" % g, 0.0])
	for v in [1.25, 2.6, 4.0]:
		jobs.append(["idle", v])
	for j: Array in jobs:
		var r := [INF, -INF, INF, -INF]
		var out := 0.0
		var n := 0
		var bad := 0
		var ex := ""
		for sd in 3:
			for role: String in ["man", "woman", "boy"]:
				var f := Figure.new()
				add_child(f)
				f.setup(sd * 3 + 1, role)
				f.act = j[0]
				if j[0].begins_with("#"):
					f.act = "idle"
					f._gest = int(j[0].substr(1))
				f._wait = 1e9
				f.hold({"pound": "pestle", "hoe": "hoe", "sweep": "broom", "stir": "ladle", "hammer": "hammer", "photo": "camera", "kneel_photo": "camera", "selfie": "phone", "spy": "binocular", "scroll": "phone", "feed": "hay", "weave": "weave"}.get(j[0], ""), "jug" if j[0] == "carry" else "")
				for i in 160:
					cam.position = f.position + Vector3(0, 2, 5)
					f.position.z -= float(j[1]) / 20.0
					f.phase += 0.3
					f.tick(1.0 / 20.0, j[1])
					if i < 30: continue
					for s in 2:
						var side := -1.0 if s == 0 else 1.0
						var b := f._arm[s].basis
						var u := -b.y
						var w := (b * f._fore[s].basis) * Vector3(0, -1, 0)
						var el := rad_to_deg(u.angle_to(w))
						if el < 14.0: continue
						var bend := (w - u * w.dot(u)).normalized()
						# Bezug: Arm auf kürzestem Weg aus dem Hängen gehoben, Beugung nach vorn
						var ref := Quaternion(Vector3.DOWN, u) * Vector3(0, 0, -1) if u.y < 0.999 else Vector3(0, 0, -1)
						# + = nach außen gedreht (Unterarm hebt sich), - = nach innen
						var tw := rad_to_deg(ref.signed_angle_to(bend, u)) * side
						n += 1
						r[0] = minf(r[0], tw)
						r[1] = maxf(r[1], tw)
						r[2] = minf(r[2], rad_to_deg(u.angle_to(Vector3.DOWN)))
						r[3] = maxf(r[3], rad_to_deg(u.angle_to(Vector3.DOWN)))
						var up := rad_to_deg(u.angle_to(Vector3.DOWN))
						# Gehobener Arm mit Unterarm nach außen oder unten, oder Schulter über ihre Grenze verdreht
						if tw < -95.0 or tw > 112.0 or (up > 100.0 and (bend.y < -0.25 or bend.x * side > 0.35)):
							bad += 1
							if ex == "": ex = "%s %d Seite %d hoch %.0f dreh %.0f beug %.0f Knick (außen %.2f, oben %.2f, vorn %.2f)" % [role, sd * 3 + 1, s, up, tw, el, bend.x * side, bend.y, -bend.z]
				f.free()
		runner.check(bad == 0, "%-10s %.1f m/s: Oberarm %4.0f bis %4.0f Grad verdreht, falsch herum geknickt %.1f %%  %s" % [j[0], j[1], r[0] if n > 0 else 0.0, r[1] if n > 0 else 0.0, 100.0 * bad / maxf(n, 1), ex])
