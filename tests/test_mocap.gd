extends Node
## Rechnet Bewegungsaufnahmen (Rokoko, FBX) auf die Gelenke von Figure um -> assets/moves.res
## Die Aufnahmen selbst liegen nur lokal (siehe .gitignore), das Spiel braucht nur moves.res.
## godot --headless --path . res://tests/runner.tscn -- mocap                          alles aus TAKES
## godot --headless --path . res://tests/runner.tscn -- mocap gang                     nur die Gangarten (GAITS) neu
## godot --headless --path . res://tests/runner.tscn -- mocap <Datei.res> a.fbx ...    ganze Aufnahmen zum Ansehen
## Danach ansehen mit: -- bewegung aufnahmen <Datei.res> <Ordner>

const N := "Rokoko Studio (Mocap)/"
const T := N + "RokokoTVContest_MocapAssets/"
const L := "Rokoko Studio Legacy Mocap (older)/"
## Name -> [Datei, Beginn, Länge in Sekunden]; beides wird für einen weichen Übergang etwas verschoben
const TAKES := {
	"steh_a": [N + "IdlesMocapPack_noFACE/Regular_Light_mixamo.fbx", 6.0, 16.0],
	"steh_b": [N + "IdlesMocapPack_noFACE/Regular_Light_mixamo.fbx", 32.0, 18.0],
	"steh_c": [L + "Movement/Idle_WatchingSomething_HUMANIK_769.fbx", 10.0, 16.0],
	"arme": [N + "IdlesMocapPack_noFACE/Light_mixamo.fbx", 26.0, 12.0],
	"huefte": [N + "IdlesMocapPack_noFACE/Light_mixamo.fbx", 48.0, 13.0],
	"schau": [L + "Movement/Idle_LookingAround_HUMANIK_769.fbx", 6.0, 14.0],
	"warte": [N + "IdlesMocapPack_noFACE/Regular_HeavyCHECK_mixamo.fbx", 36.0, 16.0],
	"red_a": [L + "Movement/Idle_Conversation_HUMANIK_769.fbx", 12.0, 14.0],
	"red_b": [T + "HOMESHOPPING/MIXAMO/HomeShopping_TwoHosts_mixamo.fbx", 11.0, 9.0],
	"red_c": [T + "HOMESHOPPING/MIXAMO/HomeShopping_TwoHosts_mixamo.fbx", 34.0, 14.0],
	"hoer": [T + "COOKING/MIXAMO/Judges_mixamo.fbx", 30.0, 12.0],
	"lach_a": [T + "ClassicTV_Shots/Mixamo/Laughs_mixamo.fbx", 9.0, 9.0],
	"lach_b": [T + "ClassicTV_Shots/Mixamo/Laughs_mixamo.fbx", 24.0, 9.0],
	"lach_c": [T + "ClassicTV_Shots/Mixamo/Laughs_mixamo.fbx", 39.0, 8.0],
	"tanz_a": [N + "Dancing/DancingMedium_mixamo.fbx", 4.0, 10.0],
	"tanz_b": [N + "Dancing/GentleSwayingDancing_mixamo.fbx", 32.0, 12.0],
	"tanz_c": [N + "Dancing/DoTheTwist_mixamo.fbx", 4.0, 9.0],
	"tanz_d": [T + "ClassicTV_Shots/Mixamo/HappyDance_mixamo.fbx", 6.0, 10.0],
	"spaeh": [L + "Movement/Idle_LookingAround02_HUMANIK_769.fbx", 14.0, 8.0],
	"handy": [L + "Movement/ScrollingPhone_HUMANIK_769.fbx", 7.0, 14.0],
	"jubel_a": [L + "Sports/SportsFan_Celebrating_HUMANIK_769.fbx", 2.0, 8.0],
	"jubel_b": [L + "Sports/SportsFan_Celebrating_HUMANIK_769.fbx", 17.0, 8.0],
}
## Gangarten: Name -> Stil im Datensatz; alle Dateien werden zu einem Doppelschritt gemittelt
const B := "Bandai Namco (Mocap)/"
const GAITS := {"geh_a": "normal", "geh_alt": "elderly", "geh_jung": "youthful", "geh_frau": "feminine"}
const TAKE_N := 12                             ## so viele Dateien je Stil
const STEPS := 32                              ## Bilder je Doppelschritt
const BONES := ["Hips", "Spine2", "Head", "LeftArm", "LeftForeArm", "LeftHand", "LeftHandMiddle1", "RightArm", "RightForeArm", "RightHand", "RightHandMiddle1",
	"LeftUpLeg", "LeftFoot", "RightUpLeg", "RightFoot"]
const HIPS := 0.86                            ## Hüfte über dem Knöchel
const BLEND := 0.7                            ## Sekunden Überblendung am Ende

var runner: Node


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var out := Moves.new()
	if a.size() > 2:
		for p in a.slice(2):
			var w := load_take(p)
			if not w.is_empty():
				out.clips[StringName(p.get_file().get_basename().replace("_mixamo", ""))] = pack(convert_range(w, 0, w.n))
		ResourceSaver.save(out, a[1])
		runner.check(true, "%d Aufnahmen" % out.clips.size())
		return
	if a.size() > 1:
		# nur die Gangarten neu, der Rest bleibt
		out.clips = (load("res://assets/moves.res") as Moves).clips.duplicate()
		gaits(out)
		ResourceSaver.save(out, "res://assets/moves.res", ResourceSaver.FLAG_COMPRESS)
		runner.check(out.clips.size() == TAKES.size() + GAITS.size(), "%d Bewegungen" % out.clips.size())
		return
	var cache := {}
	for k: String in TAKES:
		var d: Array = TAKES[k]
		if not cache.has(d[0]):
			cache[d[0]] = load_take(d[0])
		out.clips[StringName(k)] = pack(loop(cache[d[0]], d[1], d[2], k))
	gaits(out)
	ResourceSaver.save(out, "res://assets/moves.res", ResourceSaver.FLAG_COMPRESS)
	runner.check(out.clips.size() == TAKES.size() + GAITS.size(), "assets/moves.res: %d kB, %d Bewegungen" % [FileAccess.get_file_as_bytes("res://assets/moves.res").size() / 1024, out.clips.size()])


## Alle Bilder einer Aufnahme als Lagen der wichtigen Knochen, Blick nach -Z, links = -X
func load_take(path: String) -> Dictionary:
	var doc := FBXDocument.new()
	var st := FBXState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("nicht lesbar: " + path)
		return {}
	var root := doc.generate_scene(st, 30.0)
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var an := ap.get_animation(ap.get_animation_list()[0])
	var bones := sk.get_bone_count()
	var tp := PackedInt32Array()
	var tr := PackedInt32Array()
	tp.resize(bones)
	tr.resize(bones)
	tp.fill(-1)
	tr.fill(-1)
	var ids := {}
	for b in bones:
		ids[String(sk.get_bone_name(b)).get_slice("_", 1)] = b
	for i in an.get_track_count():
		var b := sk.find_bone(an.track_get_path(i).get_concatenated_subnames())
		if b < 0:
			continue
		if an.track_get_type(i) == Animation.TYPE_POSITION_3D:
			tp[b] = i
		elif an.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			tr[b] = i
	var want := BONES
	var n := int(an.length * Moves.RATE)
	var rest: Array[Transform3D] = []
	for b in bones:
		rest.append(sk.get_bone_global_rest(b))
	var f180 := Basis(Vector3.UP, PI)
	var res := {"n": n, "leg": rest[ids.LeftUpLeg].origin.y - rest[ids.LeftFoot].origin.y, "ankle": rest[ids.LeftFoot].origin.y,
		"reach": rest[ids.LeftArm].origin.distance_to(rest[ids.LeftHand].origin) + 0.8 * rest[ids.LeftHand].origin.distance_to(rest[ids.LeftHandMiddle1].origin)}
	for w: String in want:
		res[w] = []
	var g: Array[Transform3D] = []
	g.resize(bones)
	for i in n:
		var t := i / Moves.RATE
		for b in bones:
			var r := sk.get_bone_rest(b)
			if tr[b] >= 0:
				r.basis = Basis(an.rotation_track_interpolate(tr[b], t))
			if tp[b] >= 0:
				r.origin = an.position_track_interpolate(tp[b], t)
			var p := sk.get_bone_parent(b)
			g[b] = g[p] * r if p >= 0 else r
		for w: String in want:
			var b: int = ids[w]
			# Drehung gegenüber der T-Haltung, im gedrehten Raum
			var d := g[b].basis.orthonormalized() * rest[b].basis.orthonormalized().inverse()
			(res[w] as Array).append(Transform3D(f180 * d * f180.inverse(), f180 * g[b].origin))
	root.free()
	return res


## Bilder a bis b (ohne b) in Gelenkwerte umrechnen
func convert_range(w: Dictionary, a: int, b: int) -> Array[PackedFloat32Array]:
	# Bezug: mittlere Blickrichtung und mittlerer Stand
	var dir := Vector3.ZERO
	var mid := Vector3.ZERO
	var low := INF
	for i in range(a, b):
		dir += (w.Hips[i] as Transform3D).basis.z + (w.Spine2[i] as Transform3D).basis.z
		mid += w.LeftFoot[i].origin + w.RightFoot[i].origin
		low = minf(low, minf(w.LeftFoot[i].origin.y, w.RightFoot[i].origin.y))
	mid /= (b - a) * 2.0
	var ref := Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), Vector3(mid.x, 0, mid.z)).affine_inverse()
	var out: Array[PackedFloat32Array] = []
	var k: float = HIPS / w.leg
	var h: float = (Folk.UPPER + Figure.ARM) / w.reach
	var last := PackedFloat32Array()
	for i in range(a, b):
		var q := PackedFloat32Array()
		q.resize(Figure.COUNT)
		var at := func(n: String) -> Transform3D: return ref * (w[n][i] as Transform3D)
		var hip: Vector3 = (at.call("LeftUpLeg").origin + at.call("RightUpLeg").origin) * 0.5
		var la: Transform3D = at.call("LeftArm")
		var ra: Transform3D = at.call("RightArm")
		var sc := (la.origin + ra.origin) * 0.5
		var y := (sc - hip).normalized()
		var x: Vector3 = at.call("Spine2").basis.x
		x = (x - y * x.dot(y)).normalized()
		var body := Basis(x, y, x.cross(y))
		var e := body.get_euler()
		q[Figure.LEAN] = -e.x
		q[Figure.TWIST] = e.y
		q[Figure.ROLL] = e.z
		q[Figure.DROP] = HIPS - (hip.y - float(w.ankle)) * k
		q[Figure.SX] = hip.x * k
		q[Figure.SZ] = hip.z * k
		e = (body.inverse() * (at.call("Head") as Transform3D).basis).get_euler()
		q[Figure.HX] = e.x + body.get_euler().x * 0.55
		q[Figure.HY] = e.y
		q[Figure.HZ] = e.z + q[Figure.ROLL] * 0.7
		for s in 2:
			var side := "Left" if s == 0 else "Right"
			var m := -1.0 if s == 0 else 1.0
			var foot: Transform3D = at.call(side + "Foot")
			var o := s * 4
			q[Figure.X0 + o] = foot.origin.x * k
			q[Figure.Z0 + o] = foot.origin.z * k
			q[Figure.Y0 + o] = maxf((foot.origin.y - minf(low, float(w.ankle))) * k, 0.0)
			q[Figure.F0 + o] = asin(clampf((foot.basis * Vector3(0, 0, -1)).y, -1.0, 1.0))
			# Arm in den Raum des Rumpfes, rechts gerechnet (links gespiegelt)
			var flip := Vector3(m, 1, 1)
			var sh: Vector3 = (la if s == 0 else ra).origin
			var hand: Transform3D = at.call(side + "Hand")
			var palm := hand.origin.lerp((at.call(side + "HandMiddle1") as Transform3D).origin, 0.8)
			var mine := Vector3(0.172, 0.455, 0)
			var goal := body.inverse() * (palm - sc) * h * flip + Vector3(0, mine.y, 0) - mine
			# Unsere Leute haben mehr Bauch als das Skelett: Hände davor bleiben davor
			var hx := goal.x + mine.x
			var hy := goal.y + mine.y
			if goal.z < 0.06 and hy > -0.05:
				goal.z = minf(goal.z, -0.165 * (1.0 - smoothstep(0.12, 0.19, absf(hx))) * (1.0 - smoothstep(0.42, 0.52, hy)))
			var pole := body.inverse() * ((at.call(side + "ForeArm") as Transform3D).origin - sh) * flip
			var far := clampf(goal.length(), 0.10, (Folk.UPPER + Figure.ARM) * 0.995)
			var u := goal.normalized()
			pole = (pole - u * pole.dot(u)).normalized()
			var c := (Folk.UPPER * Folk.UPPER + far * far - Figure.ARM * Figure.ARM) / (2.0 * Folk.UPPER * far)
			var up := u * c + pole * sqrt(maxf(1.0 - c * c, 0.0))
			var fo := (u * far - up * Folk.UPPER).normalized()
			var ay := -up.normalized()
			var az := -(fo - ay * fo.dot(ay)).normalized()
			var ab := Basis(ay.cross(az), ay, az)
			e = ab.get_euler(EULER_ORDER_XZY)
			var j := s * 3
			if not last.is_empty():
				e = _near(e, Vector3(last[Figure.AL + j], last[Figure.S0 + s], last[Figure.ALZ + j]))
			var el := acos(clampf(-ay.dot(fo), -1.0, 1.0))
			if absf(e.z) < 1.3:
				# Bei fast gestrecktem Arm ist die Drehung des Oberarms nur Messrauschen und der Ellbogen knickt falsch herum
				var lim := lerpf(0.75, 2.2, smoothstep(0.6, 1.3, el))
				e.y = clampf(e.y, -lim, lim)
			q[Figure.AL + j] = e.x
			q[Figure.S0 + s] = e.y
			q[Figure.ALZ + j] = e.z
			q[Figure.EL + j] = el
			# Handfläche: in der T-Haltung unten, Daumen vorn
			var t0 := Basis(Vector3(0, m, 0), Vector3(-m, 0, 0), Vector3(0, 0, 1))
			var hb := body.inverse() * hand.basis * t0
			var fb := ab * Basis(Vector3.RIGHT, el)
			if s == 0:
				fb = Basis(Vector3(fb.x.x, -fb.x.y, -fb.x.z), Vector3(-fb.y.x, fb.y.y, fb.y.z), Vector3(-fb.z.x, fb.z.y, fb.z.z))
			e = (fb.inverse() * hb).get_euler()
			q[Figure.W0 + s] = clampf(e.x, -1.0, 1.0)
			q[Figure.P0 + s] = clampf(e.y, -1.7, 1.7)
			q[Figure.V0 + s] = clampf(e.z, -0.5, 0.5)
		out.append(q)
		last = q
	_plant(out)
	_stretch(out)
	return out


## Der Mensch in der Aufnahme steht nie mit gestreckten Knien, weil sein Skelett etwas zu lang ist.
## Körper so weit anheben, dass das Standbein ab und zu durchgedrückt ist.
func _stretch(f: Array[PackedFloat32Array]) -> void:
	var need := PackedFloat32Array()
	for q in f:
		var b := Basis.from_euler(Vector3(-q[Figure.LEAN], q[Figure.TWIST], q[Figure.ROLL]))
		var r := INF
		for s in 2:
			var o := s * 4
			var hip := Vector3(q[Figure.SX], HIPS - q[Figure.DROP], q[Figure.SZ]) + b * Vector3(0.078 * (s * 2 - 1), 0, 0)
			var a := Vector3(q[Figure.X0 + o], q[Figure.Y0 + o], q[Figure.Z0 + o])
			# So hoch dürfte die Hüfte über diesem Fuß höchstens sein
			var flat := Vector2(hip.x - a.x, hip.z - a.z).length_squared()
			r = minf(r, a.y + sqrt(maxf(0.8575 * 0.8575 - flat, 0.0)) - hip.y)
		need.append(r)
	need.sort()
	var up := clampf(need[need.size() / 20], -0.05, 0.07)
	for q in f:
		q[Figure.DROP] -= up


## Dieselbe Drehung lässt sich auf zwei Arten schreiben; die nehmen, die an das Bild davor anschließt
func _near(e: Vector3, l: Vector3) -> Vector3:
	var o := Vector3(e.x + PI, e.y + PI, PI - e.z)
	var r := [e, o]
	for i in 2:
		for c in 3:
			r[i][c] = l[c] + wrapf(r[i][c] - l[c], -PI, PI)
	return r[0] if (r[0] as Vector3).distance_squared_to(l) <= (r[1] as Vector3).distance_squared_to(l) else r[1]


## Füße am Boden festhalten: Rutschen aus der Aufnahme entfernen
func _plant(f: Array[PackedFloat32Array]) -> void:
	var n := f.size()
	for s in 2:
		var o := s * 4
		var on := PackedByteArray()
		on.resize(n)
		for i in n:
			var a := f[maxi(i - 2, 0)]
			var b := f[mini(i + 2, n - 1)]
			var v := Vector2(b[Figure.X0 + o] - a[Figure.X0 + o], b[Figure.Z0 + o] - a[Figure.Z0 + o]).length() * Moves.RATE / 4.0
			on[i] = 1 if v < 0.12 and f[i][Figure.Y0 + o] < 0.05 else 0
		var fix := PackedVector2Array()
		fix.resize(n)
		var i0 := 0
		while i0 < n:
			var i1 := i0
			var sum := Vector2.ZERO
			while i1 < n and on[i1] == on[i0]:
				sum += Vector2(f[i1][Figure.X0 + o], f[i1][Figure.Z0 + o])
				i1 += 1
			for i in range(i0, i1):
				var p := Vector2(f[i][Figure.X0 + o], f[i][Figure.Z0 + o])
				fix[i] = sum / (i1 - i0) - p if on[i0] == 1 else Vector2.ZERO
			i0 = i1
		for i in n:
			if on[i] == 1:
				f[i][Figure.X0 + o] += fix[i].x
				f[i][Figure.Z0 + o] += fix[i].y
				f[i][Figure.Y0 + o] = 0.0 if absf(f[i][Figure.F0 + o]) < 0.12 else f[i][Figure.Y0 + o]
				if absf(f[i][Figure.F0 + o]) < 0.12:
					f[i][Figure.F0 + o] = 0.0
			else:
				# In der Luft zwischen den beiden Standpunkten vermitteln
				var p := i
				while p >= 0 and on[p] == 0:
					p -= 1
				var e := i
				while e < n and on[e] == 0:
					e += 1
				var d0 := fix[p] if p >= 0 else (fix[e] if e < n else Vector2.ZERO)
				var d1 := fix[e] if e < n else d0
				var d := d0.lerp(d1, float(i - p) / maxf(e - p, 1.0))
				f[i][Figure.X0 + o] += d.x
				f[i][Figure.Z0 + o] += d.y


## Abschnitt suchen, dessen Ende zum Anfang passt, und die Naht überblenden
func loop(w: Dictionary, start: float, secs: float, what: String) -> Array[PackedFloat32Array]:
	var b := int(BLEND * Moves.RATE)
	var a0 := clampi(int((start - 1.5) * Moves.RATE), 0, w.n)
	var a1 := mini(int((start + secs + 2.0) * Moves.RATE) + b, w.n)
	var f := convert_range(w, a0, a1)
	var best := INF
	var at := Vector2i.ZERO
	for i in range(0, mini(int(3.0 * Moves.RATE), f.size()), 2):
		for e in range(i + int(maxf(secs - 1.5, 1.0) * Moves.RATE), f.size() - b, 2):
			var d := 0.0
			for m in [0, b / 2, b]:
				d += _dist(f[i + m], f[e + m])
			if d < best:
				best = d
				at = Vector2i(i, e)
	var out: Array[PackedFloat32Array] = []
	for i in range(at.x, at.y):
		var q := f[i].duplicate()
		var m := i - at.x
		if m < b:
			# Anfang aus der Fortsetzung des Endes herüberblenden
			var t := smoothstep(0.0, 1.0, float(m) / b)
			for c in Figure.COUNT:
				q[c] = lerpf(f[at.y + m][c], q[c], t)
		out.append(q)
	print("%-12s %.1f bis %.1f s, Naht %.2f" % [what, (a0 + at.x) / Moves.RATE, (a0 + at.y) / Moves.RATE, best])
	return out


func _dist(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var d := 0.0
	for c: int in Moves.KEYS:
		var g := 9.0 if c in [Figure.X0, Figure.Z0, Figure.X1, Figure.Z1, Figure.SX, Figure.SZ, Figure.DROP] else 1.0
		d += absf(a[c] - b[c]) * g
	return d


func pack(f: Array[PackedFloat32Array]) -> Dictionary:
	var a := PackedFloat32Array()
	var s := PackedFloat32Array()
	var d := PackedInt32Array()
	d.resize(f.size() * Moves.C)
	for c in Moves.C:
		var lo := INF
		var hi := -INF
		for q in f:
			lo = minf(lo, q[Moves.KEYS[c]])
			hi = maxf(hi, q[Moves.KEYS[c]])
		a.append(lo)
		s.append(maxf(hi - lo, 1e-6) / 4095.0)
		for i in f.size():
			d[i * Moves.C + c] = roundi((f[i][Moves.KEYS[c]] - lo) / s[c])
	return {"n": f.size(), "a": a, "s": s, "d": d}


# --- Gangarten (Bandai Namco Research Motiondataset 2, BVH) -----------------------------

## Je Stil einen gemittelten Doppelschritt ablegen. Bild 0: linker Fuß setzt auf, Mitte: rechter.
## Gemittelt werden die Gelenkpunkte (alle Aufnahmen haben dasselbe Skelett), auch gespiegelt um einen Schritt versetzt:
## so bleibt der Gang des Stils übrig, nicht die Schiefhaltung einer einzelnen Aufnahme.
func gaits(out: Moves) -> void:
	for style: String in GAITS:
		var sum := {}
		var cycles := 0
		var metres := 0.0
		var secs := 0.0
		var w := {}
		for no in range(1, TAKE_N + 1):
			var r := load_gait(B + "dataset-2_walk_%s_%03d.bvh" % [GAITS[style], no])
			if r.is_empty():
				continue
			w = r.w
			var l: Array = r.left
			for c in l.size() - 1:
				var mid := -1
				for m: int in r.right:
					if m > l[c] and m < l[c + 1]:
						mid = m
				var dur: int = l[c + 1] - l[c]
				# Anlaufen, Bremsen und Stolperer weglassen
				if mid < 0 or absf(dur - r.stride) > r.stride * 0.15 or absf(float(mid - l[c]) / dur - 0.5) > 0.08:
					continue
				cycles += 1
				secs += dur / 30.0
				metres += (r.path[l[c + 1]] - r.path[l[c]]).length() * HIPS / w.leg
				for k: String in BONES:
					if not sum.has(k):
						sum[k] = []
						for i in STEPS:
							sum[k].append(Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))
					for i in STEPS:
						var p := float(i) / STEPS
						var at := lerpf(l[c], mid, p * 2.0) if p < 0.5 else lerpf(mid, l[c + 1], p * 2.0 - 1.0)
						var a := int(at)
						var t0: Transform3D = w[k][a]
						var t1: Transform3D = w[k][mini(a + 1, w.n - 1)]
						_add(sum[k], i, t0, 1.0 - at + a)
						_add(sum[k], i, t1, at - a)
		if cycles == 0:
			# Ohne die Rohdaten bleibt der bisherige Stand
			runner.check(false, "%s: keine Aufnahmen in %s" % [style, B])
			if Figure.MOVES.clips.has(StringName(style)):
				out.clips[StringName(style)] = Figure.MOVES.clips[StringName(style)]
			continue
		# Zwei Runden, damit die zweite nahtlos an sich selbst anschließt
		var m := {"n": STEPS * 2, "leg": w.leg, "ankle": w.ankle, "reach": w.reach}
		var flip := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
		for k: String in BONES:
			var twin := k.replace("Left", "Right") if k.begins_with("Left") else k.replace("Right", "Left")
			m[k] = []
			for i in STEPS * 2:
				var a: Transform3D = sum[k][i % STEPS]
				var b: Transform3D = sum[twin][(i + STEPS / 2) % STEPS]
				var bb := flip * b.basis * flip
				m[k].append(Transform3D(Basis(a.basis.x + bb.x, a.basis.y + bb.y, a.basis.z + bb.z).orthonormalized(), (a.origin + flip * b.origin) / (cycles * 2.0)))
		var f := convert_range(m, 0, STEPS * 2).slice(STEPS)
		var clip := pack(f)
		# Mittelwerte: Rumpf und Kopf nutzt Figure nur als Abweichung davon
		var mean := PackedFloat32Array()
		for k: int in Moves.KEYS:
			var v := 0.0
			for q in f:
				v += q[k]
			mean.append(v / STEPS)
		clip["m"] = mean
		clip["v"] = metres / secs
		out.clips[StringName(style)] = clip
		print("%-10s %d Doppelschritte, %.2f m/s, Schrittlänge %.2f m (unsere Rechnung %.2f)" % [style, cycles, metres / secs, metres / cycles, sqrt(metres / secs) * 1.17])
		for k: String in ["LEAN", "TWIST", "ROLL", "HX", "HY", "HZ", "SX", "SZ", "DROP", "AL", "ALZ", "EL", "S0", "AR", "Z0", "Y0"]:
			var o := "   %-6s" % k
			for i in range(0, STEPS, STEPS / 8):
				o += " %6.2f" % f[i][(Figure as Script).get_script_constant_map()[k]]
			print(o)


func _add(l: Array, i: int, t: Transform3D, k: float) -> void:
	var s: Transform3D = l[i]
	l[i] = Transform3D(Basis(s.basis.x + t.basis.x * k, s.basis.y + t.basis.y * k, s.basis.z + t.basis.z * k), s.origin + t.origin * k)


## Eine BVH-Datei als Lagen der Knochen wie bei load_take, aber auf der Stelle gehend, dazu die Momente des Aufsetzens
func load_gait(path: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(path)
	if txt == "":
		return {}
	var cut := txt.find("MOTION")
	var names: Array[String] = []
	var up := PackedInt32Array()
	var stack := []
	var cur := -1
	for line in txt.substr(0, cut).split("\n"):
		var w := line.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"ROOT", "JOINT":
				names.append(w[1])
				up.append(stack.back() if not stack.is_empty() else -1)
				cur = names.size() - 1
			"End":
				cur = -1
			"{":
				stack.append(cur)
			"}":
				stack.pop_back()
	var rows := txt.substr(cut).strip_edges().split("\n")
	var n := rows.size() - 3
	var pos := {}
	var head: Array[Basis] = []
	for k in names:
		pos[k] = []
	var g: Array[Transform3D] = []
	g.resize(names.size())
	for i in n:
		# Je Knochen: Ort X Y Z, dann Drehung Z X Y in Grad
		var v := rows[i + 3].strip_edges().split_floats(" ", false)
		for j in names.size():
			var o := j * 6
			var b := Basis(Vector3.BACK, deg_to_rad(v[o + 3])) * Basis(Vector3.RIGHT, deg_to_rad(v[o + 4])) * Basis(Vector3.UP, deg_to_rad(v[o + 5]))
			var t := Transform3D(b, Vector3(v[o], v[o + 1], v[o + 2]))
			g[j] = g[up[j]] * t if up[j] >= 0 else t
			(pos[names[j]] as Array).append(g[j].origin)
		# Kopfknochen: X nach oben, Z nach links, Y nach vorn
		var h := g[names.find("Head")].basis
		head.append(Basis(-h.z, h.x, -h.y))
	var hips: Array = pos.Hips
	var dir: Vector3 = hips[n - 1] - hips[0]
	var turn := Basis(Vector3.UP, -atan2(-dir.x, -dir.z))
	# Aufsetzen: der Fuß ist am weitesten vor der Hüfte
	var strike := [[], []]
	for s in 2:
		var foot: Array = pos["Foot_L" if s == 0 else "Foot_R"]
		var ahead := PackedFloat32Array()
		for i in n:
			ahead.append(-(turn * (foot[i] - hips[i])).z)
		for i in range(8, n - 8):
			var top := ahead[i] > 12.0
			for d in range(1, 9):
				top = top and ahead[i] >= ahead[i - d] and ahead[i] > ahead[i + d]
			if top:
				strike[s].append(i)
	var gaps := []
	for i in strike[0].size() - 1:
		gaps.append(strike[0][i + 1] - strike[0][i])
	if gaps.size() < 3:
		return {}
	gaps.sort()
	var stride: int = gaps[gaps.size() / 2]
	# Weg der Hüfte über einen Doppelschritt gemittelt; was übrig bleibt, ist Wiegen
	var walk := PackedVector3Array()
	for i in n:
		var r := mini(mini(i, n - 1 - i), stride / 2)
		var c := Vector3.ZERO
		for d in range(-r, r + 1):
			c += hips[i + d] as Vector3
		c /= r * 2 + 1
		c.y = 0.0
		walk.append(c)
	var w := {"n": n, "leg": 80.07}
	for k: String in BONES:
		w[k] = []
	var low := INF
	for i in n:
		var at := func(k: String) -> Vector3: return turn * (pos[k][i] - walk[i])
		w.Hips.append(Transform3D(Basis.IDENTITY, at.call("Hips")))
		# Brustkorb aus der Linie zwischen den Schultergelenken
		var y: Vector3 = (at.call("Neck") - at.call("Hips")).normalized()
		var x: Vector3 = at.call("UpperArm_R") - at.call("UpperArm_L")
		x = (x - y * x.dot(y)).normalized()
		w.Spine2.append(Transform3D(Basis(x, y, x.cross(y)), at.call("Chest")))
		w.Head.append(Transform3D(turn * head[i], at.call("Head")))
		for s: String in ["Left", "Right"]:
			var e := s.left(1)
			var el: Vector3 = at.call("LowerArm_" + e)
			var ha: Vector3 = at.call("Hand_" + e)
			w[s + "Arm"].append(Transform3D(Basis.IDENTITY, at.call("UpperArm_" + e)))
			w[s + "ForeArm"].append(Transform3D(Basis.IDENTITY, el))
			w[s + "Hand"].append(Transform3D(Basis.IDENTITY, ha))
			w[s + "HandMiddle1"].append(Transform3D(Basis.IDENTITY, ha + (ha - el).normalized() * 9.0))
			w[s + "UpLeg"].append(Transform3D(Basis.IDENTITY, at.call("UpperLeg_" + e)))
			w[s + "Foot"].append(Transform3D(Basis.IDENTITY, at.call("Foot_" + e)))
			low = minf(low, at.call("Foot_" + e).y)
	w.ankle = low
	w.reach = 24.33 + 22.29 + 0.8 * 9.0
	return {"w": w, "left": strike[0], "right": strike[1], "stride": stride, "path": walk}
