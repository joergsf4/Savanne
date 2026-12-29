class_name Folk
extends RefCounted
## Baukasten für Menschen: Körper mit Gelenken, Kleidung, Frisuren und Handwerkszeug.

const HIP := 0.90
const KNEE := Vector3(0, 0.07, -0.33)       ## Füße im Sitzen: über dem Wagenboden und vor der Hüfte, damit die Oberschenkel auf dem Polster liegen
const THIGH := 0.42
const SHIN := 0.44
const UPPER := 0.27
const FORE := 0.26
const HAIR := Color(0.13, 0.10, 0.09)
const TONES: Array[Color] = [Color(0.42, 0.275, 0.19), Color(0.35, 0.225, 0.155), Color(0.52, 0.355, 0.245), Color(0.46, 0.30, 0.205), Color(0.385, 0.25, 0.18)]
## Verschiedene Aussehen je Rolle; mehr kostet Ladezeit
const LOOKS := {"woman": 8, "man": 7, "elder": 3, "girl": 5, "boy": 5, "tourist": 6, "guide": 1, "doctor": 3, "ranger": 4, "poacher": 5, "mechanic": 2, "engineer": 1, "builder": 3}
const BRIGHT: Array[Color] = [Color(0.88, 0.32, 0.20), Color(0.95, 0.70, 0.20), Color(0.16, 0.50, 0.58), Color(0.62, 0.24, 0.46), Color(0.24, 0.56, 0.36), Color(0.24, 0.36, 0.68), Color(0.92, 0.50, 0.30), Color(0.80, 0.24, 0.34)]

static var _cache := {}
static var _props := {}


static func spec(sd: int, role := "") -> Dictionary:
	if role == "":
		role = "woman" if sd % 2 == 0 else "man"
	var i: int = absi(sd) % int(LOOKS.get(role, 4))
	var key := "%s_%d" % [role, i]
	if not _cache.has(key):
		_cache[key] = _build(role, i)
	return _cache[key]


static func _build(role: String, i: int) -> Dictionary:
	var kid := role in ["girl", "boy"]
	var tourist := role == "tourist"
	var fem := role in ["woman", "girl"] or tourist and i % 2 == 0 or role == "doctor" and i == 0 or role == "ranger" and i == 1 or role == "engineer"
	var old := role == "elder"
	var skin := TONES[(i * 3 + role.length()) % TONES.size()]
	if role == "poacher":
		skin = [Color(0.80, 0.60, 0.47), Color(0.50, 0.34, 0.235), Color(0.70, 0.49, 0.36), Color(0.42, 0.275, 0.19), Color(0.86, 0.66, 0.54)][i % 5]
	elif tourist:
		skin = [Color(0.93, 0.73, 0.62), Color(0.90, 0.62, 0.52), Color(0.86, 0.68, 0.52), Color(0.95, 0.76, 0.66), Color(0.62, 0.43, 0.31), Color(0.92, 0.70, 0.55)][i % 6]
	var a := BRIGHT[(i * 3 + role.length() * 2) % BRIGHT.size()]
	var b := BRIGHT[(i * 5 + 3 + role.length()) % BRIGHT.size()]
	if a == b:
		b = Color(0.95, 0.88, 0.70)
	var pants := [Color(0.30, 0.30, 0.36), Color(0.42, 0.34, 0.26), Color(0.24, 0.32, 0.42), Color(0.48, 0.44, 0.34)][i % 4] as Color
	var shorts := kid or tourist
	var shoe := Color(0.27, 0.20, 0.16)
	var dress := fem and role in ["woman", "girl"]
	var shuka := role == "man" and i % 3 == 0 or old and i % 2 == 0
	match role:
		"doctor":
			a = Color(0.95, 0.95, 0.93)
			b = a
			pants = Color(0.36, 0.56, 0.58)
		"ranger", "guide":
			a = Color(0.50, 0.49, 0.30)
			b = a.darkened(0.12)
			pants = a.darkened(0.25)
		"poacher":
			a = [Color(0.30, 0.31, 0.22), Color(0.36, 0.28, 0.20), Color(0.24, 0.26, 0.28)][i % 3]
			b = a.darkened(0.2)
			pants = Color(0.25, 0.23, 0.19)
		"mechanic":
			a = Color(0.22, 0.36, 0.52)
			b = a.darkened(0.15)
			pants = a
		"engineer":
			a = Color(0.90, 0.88, 0.82)
			b = a.darkened(0.10)
			pants = Color(0.28, 0.34, 0.44)
		"builder":
			a = [Color(0.36, 0.46, 0.56), Color(0.62, 0.36, 0.24), Color(0.44, 0.44, 0.40)][i]
			b = a.darkened(0.15)
			pants = Color(0.30, 0.29, 0.30)
		"tourist":
			a = [Color(0.93, 0.89, 0.76), Color(0.90, 0.42, 0.30), Color(0.50, 0.74, 0.86), Color(0.96, 0.82, 0.40), Color(0.62, 0.78, 0.50), Color(0.94, 0.94, 0.96)][i]
			pants = [Color(0.72, 0.64, 0.46), Color(0.42, 0.50, 0.60), Color(0.80, 0.74, 0.60)][i % 3]
			shoe = Color(0.58, 0.42, 0.28)
	if shuka:
		a = [Color(0.80, 0.16, 0.14), Color(0.30, 0.22, 0.58)][i / 3 % 2]
		b = a.darkened(0.45)
	# Hemd mit Kragen oder runder Ausschnitt
	var collared := role in ["doctor", "ranger", "guide", "poacher", "mechanic", "engineer", "builder"] or tourist and i in [0, 3, 5] or role == "man" and i % 3 == 1 or old and not shuka
	var parts: Array = []
	var mid := Vector3(0, HIP, 0)
	var body := Fauna.abs_part(parts, "Body", "", mid, Vector3.ZERO)
	var pat := i % 4
	var kitenge := func(r: int, s: int) -> Color:
		match pat:
			0:
				return b if r % 2 == 0 and s % 2 == 0 else a
			1:
				return b if r % 3 == 0 else a
			2:
				return b if (r + s) % 4 == 0 else (a.lightened(.18) if (r + s) % 4 == 2 else a)
			_:
				return b if s % 4 == 0 else (b.lightened(.25) if s % 4 == 2 and r % 2 == 0 else a)
	var cloth := func(p: Vector3, _u: float, r: int, s: int) -> Color:
		if p.y > (1.405 if collared and p.z < -.045 and absf(p.x) < .045 else (1.47 if collared else 1.385)):
			return skin
		if p.y < 0.945 and not (dress or shuka or role == "doctor"):
			return pants
		if shuka:
			return b if (r + s) % 3 == 0 else a
		if dress and not kid:
			return kitenge.call(r, s)
		if role == "boy":
			return b if i % 2 == 0 and r % 2 == 0 else a
		if role == "man" and not collared:
			return b if r in [4, 5] else a
		if tourist and i == 1:
			return Color(0.98, 0.90, 0.60) if (r * 3 + s * 5) % 7 == 0 else a
		return a
	var belly := 0.032 if tourist and i in [1, 5] or role == "mechanic" else 0.0
	var tr: Array
	if kid:
		tr = [[0.0, .885, .142, .108], [-.006, .95, .140, .110], [-.008, 1.03, .134, .106], [-.005, 1.12, .138, .102], [-.002, 1.21, .145, .100], [0.0, 1.31, .150, .090], [.002, 1.362, .134, .078], [.003, 1.402, .090, .064], [.004, 1.432, .056, .053]]
	elif fem:
		tr = [[0.0, .885, .152, .114], [0.0, .94, .142, .106], [0.0, 1.01, .121, .090], [-.003, 1.09, .125, .093], [-.013, 1.18, .144, .110], [-.012, 1.25, .150, .106], [-.002, 1.330, .154, .088], [.002, 1.382, .130, .074], [.003, 1.418, .084, .062], [.004, 1.448, .054, .052]]
	else:
		tr = [[0.0, .885, .140, .104], [-belly * .8, .95, .139 + belly * .6, .100 + belly * .8], [-belly, 1.02, .138 + belly, .096 + belly], [-belly * .6, 1.10, .146 + belly * .6, .100 + belly * .6], [-.007, 1.19, .162, .108], [-.008, 1.27, .170, .106], [0.0, 1.345, .170, .092], [.002, 1.392, .140, .078], [.003, 1.426, .092, .066], [.004, 1.456, .060, .057]]
	if dress or shuka or role == "doctor":
		# Schmaler unter dem Rock, sonst stößt der Rumpf durch die Falten
		for q: int in [0, 1]:
			tr[q][2] = .126
			tr[q][3] = .092
	Fauna.loft(body, tr, 14, 1, cloth)
	Fauna.loft(body, [[.004, 1.375, .058, .055], [.002, 1.425, .049 if fem else .054, .050 if fem else .055], [.004, 1.48, .045 if fem else .051, .048 if fem else .053], [.006, 1.55, .046 if fem else .052, .050]], 10, 1, Fauna.plain(skin.darkened(.03)))
	if role in ["boy", "tourist"]:
		# Hemd hängt über der Hose
		var hem := _sect(tr, .96)
		var hx := maxf(hem.y, .152)
		var from := body.v.size()
		turn(body, [[.900, .130, .095, hem.x], [.884, hx + .010, hem.z + .012, hem.x], [.905, hx + .010, hem.z + .012, hem.x], [.972, hem.y + .002, hem.z + .002, hem.x]], 14, func(ro: int, _s: int) -> Color: return a.darkened([.4, .14, 0.0][ro]))
		fine(body, from)
	if dress or shuka or role == "doctor":
		# Rock oder Tuch schwingt beim Gehen mit; im Sitzen verschwindet er, die Schenkel sind im selben Stoff
		var low := .30 if dress and not kid else (.52 if kid else .46)
		var wide := .215 if not kid else .235
		var sk := Fauna.part(parts, "Skirt", "Body", Vector3(0, .06, 0))
		var l := low - HIP
		var rows: Array = [[l + .012, wide * .84, wide * .78, 0.0], [l, wide, wide * .92, 0.0], [l + .030, wide * .985, wide * .90, 0.0]]
		for t: float in [.70, .45, .22]:
			rows.append([l * t, lerpf(.150, wide, pow(t, .8)), lerpf(.116, wide * .92, pow(t, .8)), 0.0])
		var waist := _sect(tr, HIP + .06)
		rows.append([-.02, waist.y + .012, waist.z + .012, waist.x])
		rows.append([.004, waist.y + .003, waist.z + .003, waist.x])
		turn(sk, rows, 20, func(r: int, s: int) -> Color:
			if r == 0:
				return a.darkened(.45)
			if role == "doctor":
				return a.darkened(.14) if s in [14, 15] else a
			if r == 1:
				return b if dress else b.darkened(.1)
			if shuka:
				return b if (r + s / 2) % 3 == 0 else a
			if kid:
				return b if r == 2 and i % 2 == 0 else a
			return kitenge.call(r, s), .045 if role != "doctor" else .015)
		if dress:
			# Bund, bei Frauen geknotetes Tuch
			var sash := b if i % 2 == 0 else a.darkened(.25)
			var y := .985 if not kid else 1.02
			turn(body, _around(tr, y - .022, .004) + _around(tr, y - .018, .010) + _around(tr, y + .018, .010) + _around(tr, y + .022, .004), 14, func(_r: int, _s: int) -> Color: return sash)
			if not kid and i % 2 == 0:
				limb(body, [on_body(tr, .045, y, .012), on_body(tr, .060, y - .05, .022), on_body(tr, .066, y - .12, .030)], [.014, .018, .004], 5, sash.lightened(.06))
	# Kopf
	var opt := {"fem": fem, "old": old, "kid": kid, "fair": tourist and i != 4 or role == "poacher" and i % 5 in [0, 2, 4], "iris": Color(.24, .14, .09), "hair": HAIR, "cover": Faces.LINE}
	match role:
		"elder":
			opt.hair = Color(0.80, 0.78, 0.75) if i != 1 else Color(.62, .60, .58)
			opt.cover = Faces.LINE_OLD if i != 2 else Faces.LINE
			opt["beard"] = ["full", "goatee", "tache"][i]
			opt["glasses"] = i == 1
		"tourist":
			opt.hair = [Color(0.85, 0.66, 0.36), Color(0.36, 0.22, 0.14), Color(0.62, 0.32, 0.16), Color(0.30, 0.22, 0.18), HAIR, Color(0.72, 0.70, 0.68)][i]
			opt.iris = [Color(.26, .42, .52), Color(.3, .2, .12), Color(.28, .40, .24), Color(.34, .22, .13), Color(.2, .12, .08), Color(.34, .44, .50)][i]
			opt["brow"] = (opt.hair as Color).darkened(.30)
			opt["shades"] = i % 3 == 1
			opt["beard"] = ["", "tache", "", "full", "", ""][i]
			opt["lined"] = i == 5
		"poacher":
			opt.hair = [Color(.26, .18, .12), HAIR, Color(.16, .12, .10), HAIR, Color(.44, .30, .18)][i % 5]
			opt["beard"] = ["full", "", "tache", "goatee", ""][i % 5]
			opt["stubble"] = [0.0, .22, .22, 0.0, .24][i % 5]
			opt["lined"] = i % 2 == 0
		"man":
			opt["beard"] = ["", "tache", "", "goatee", "full", "", ""][i]
			opt["stubble"] = .20 if i == 5 else 0.0
			opt["lined"] = i in [4, 6]
		"woman":
			opt["lined"] = i == 6
			if i % 2 == 0:
				opt.cover = Faces.SCARF
		"doctor":
			opt["glasses"] = i == 1
			opt["beard"] = ["", "goatee", ""][i]
			opt.cover = Faces.LINE_OLD if i == 1 else Faces.LINE
			opt["lined"] = i == 1
		"ranger":
			opt["beard"] = ["tache", "", "", "goatee"][i]
		"guide":
			opt["lined"] = true
		"builder":
			opt["beard"] = ["", "tache", "goatee"][i]
			opt["stubble"] = [.2, .0, .0][i]
		"mechanic":
			opt["beard"] = ["tache", ""][i]
			opt["stubble"] = [.18, .0][i]
	var hd := Faces.build(parts, mid, role, i, skin, opt)
	Faces.hair(hd.k, hd.f, role, i, fem, opt.hair, skin, a, b)
	# Arme
	var long := role in ["doctor", "poacher"] or role == "ranger" and i % 2 == 0
	var bare_arm := shuka
	var cuff := a.darkened(.16) if not dress else b
	for s in 2:
		var sx := s * 2.0 - 1.0
		var arm := Fauna.abs_part(parts, "Arm%d" % s, "Body", Vector3(sx * (.166 if fem else .176), 1.355, 0), mid)
		arm.xf.origin = Vector3.ZERO
		var th := .92 if fem or kid else 1.05
		var up := func(p: Vector3, _u: float, r: int, sd: int) -> Color:
			if bare_arm or p.y < -.150 and not long:
				return skin
			return kitenge.call(r, sd) if dress and not kid else a
		Fauna._bone(arm, [[.026, .016, .024], [.014, .036 * th, .042], [-.018, .050 * th, .054 * th], [-.065, .050 * th, .054 * th], [-.150, .042 * th, .046 * th], [-.215, .037 * th, .040 * th], [-UPPER, .033 * th, .036]], 8, 1, up, Color.TRANSPARENT)
		if not long and not bare_arm:
			# Ärmelsaum steht etwas ab
			turn(arm, [[-.160, .040, .043, 0.0], [-.166, .050 * th, .054 * th, 0.0], [-.140, .050 * th, .054 * th, 0.0], [-.120, .044 * th, .048 * th, 0.0]], 8, func(r: int, _s: int) -> Color: return cuff.darkened(.3) if r == 0 else cuff)
		var f := Fauna.part(parts, "Fore%d" % s, "Arm%d" % s, Vector3(0, -UPPER, 0))
		var fc := a if long else skin
		f.blob(Vector3.ZERO, Vector3(.0335 * th, .035, .036), fc, 7, 4, 0.0)
		Fauna._bone(f, [[.0, .033 * th, .035], [-.055, .037 * th, .039 * th], [-.120, .033 * th, .035 * th], [-.200, .024, .026], [-FORE, .0195, .0235]], 8, 1, Fauna.plain(fc), Color.TRANSPARENT)
		if long:
			turn(f, [[-FORE + .004, .020, .023, 0.0], [-FORE + .002, .028, .031, 0.0], [-FORE + .034, .030, .033, 0.0], [-FORE + .038, .024, .026, 0.0]], 8, func(_r: int, _s: int) -> Color: return cuff)
		elif fem and not tourist:
			var from := f.v.size()
			for j in 2:
				torus(f, Vector3(0, -FORE * (.84 + j * .055), 0), Vector3.UP, .0275, .0055, BRIGHT[(i + 1 + j * 3) % 8], 9, 4)
			fine(f, from)
		elif (tourist or role in ["guide", "ranger", "mechanic", "man"]) and s == 0 and not shuka:
			# Armbanduhr
			turn(f, [[-FORE + .022, .025, .028, 0.0], [-FORE + .038, .026, .029, 0.0]], 8, func(_r: int, _s: int) -> Color: return Color(.24, .17, .12))
			f.cyl(Vector3(-.022, -FORE + .030, 0), Vector3(-.031, -FORE + .030, 0), .013, .012, Models.STEEL, 8, Color(.92, .92, .88))
		elif shuka:
			torus(f, Vector3(0, -FORE * .87, 0), Vector3.UP, .0275, .006, b.lightened(.3) if s == 0 else Color(.92, .90, .84), 9, 4)
		_hand(Fauna.part(parts, "Hand%d" % s, "Fore%d" % s, Vector3(0, -FORE, 0)), -sx, skin, kid)
		var mitt := MeshKit.new()
		mitt.box(Vector3(-sx * .012, -.082, 0), Vector3(.022, .060, .060), skin)
		parts[-1]["far"] = mitt
	# Beine
	for s in 2:
		var sx := s * 2.0 - 1.0
		var leg := Fauna.part(parts, "Leg%d" % s, "Body", Vector3(sx * .078, 0, 0))
		var tc := pants
		if dress or shuka:
			tc = a
		var th := .074 if not (dress and not kid) else .082
		Fauna._bone(leg, [[.03, th * .8, th * .9], [-.05, th, th * 1.08], [-.16, th * .94, th * 1.02], [-.30, th * .78, th * .84], [-THIGH, .053, .056]], 9, 1, Fauna.plain(tc), Color.TRANSPARENT)
		if shorts and not dress:
			# Hosensaum
			var from := leg.v.size()
			turn(leg, [[-THIGH * .90, .050, .052, 0.0], [-THIGH * .92, .068, .072, 0.0], [-THIGH * .84, .068, .072, 0.0], [-THIGH * .66, .062, .066, 0.0]], 9, func(r: int, _s: int) -> Color: return tc.darkened(.4 if r == 0 else (.10 if r == 1 else 0.0)))
			fine(leg, from)
		var sh := Fauna.part(parts, "Shin%d" % s, "Leg%d" % s, Vector3(0, -THIGH, 0))
		var skinny := shorts or dress or shuka
		var lc := skin if skinny else pants
		sh.blob(Vector3(0, 0, -.003), Vector3(.050, .050, .053), lc, 8, 4, 0.0)
		if skinny:
			Fauna._bone(sh, [[.0, .047, .049], [-.06, .046, .052], [-.13, .049, .057], [-.22, .042, .048], [-.33, .031, .034], [-SHIN + .01, .028, .033]], 8, 1, Fauna.plain(lc), Color.TRANSPARENT)
		else:
			# Hosenbein fällt gerade und staucht am Schuh
			Fauna._bone(sh, [[.0, .049, .051], [-.12, .050, .055], [-.26, .046, .050], [-.37, .043, .047], [-.40, .047, .053], [-SHIN + .012, .044, .050]], 8, 1, func(_p: Vector3, _u: float, r: int, _s: int) -> Color: return lc.darkened(.12) if r == 4 else lc, Color.TRANSPARENT)
		if tourist:
			var from := sh.v.size()
			turn(sh, [[-SHIN + .02, .036, .040, 0.0], [-SHIN + .11, .040, .044, 0.0], [-SHIN + .13, .043, .047, 0.0], [-SHIN + .135, .034, .036, 0.0]], 8, func(r: int, _s: int) -> Color: return Color(0.95, 0.94, 0.90) if r == 0 else Color(.80, .36, .28))
			fine(sh, from)
		var kind := "shoe"
		if kid and i % 2 == 0:
			kind = "bare"
		elif kid or shuka or role == "woman" or old:
			kind = "sandal"
		elif role in ["ranger", "guide", "poacher", "mechanic", "engineer", "builder"] or tourist:
			kind = "boot"
		_foot(Fauna.part(parts, "Foot%d" % s, "Shin%d" % s, Vector3(0, -SHIN, 0)), sx, kind, skin, shoe, tourist)
	_wear(body, tr, role, i, a, b, pants, skin, fem, collared, shuka)
	var scl: float = {"girl": .60, "boy": .62, "woman": .97, "elder": .94}.get(role, 1.0)
	if kid:
		scl *= 1.0 + (i % 3) * 0.10
	elif role != "elder":
		scl *= 0.97 + (i % 4) * 0.022
	var far := MeshKit.new()
	var glob := {"": Transform3D.IDENTITY}
	for p: Dictionary in parts:
		var t: Transform3D = glob[p.p] * Transform3D(Basis.IDENTITY, p.at)
		glob[p.n] = t
		var k: MeshKit = p.k
		if not p.get("hidden", false):
			# Kleinteile fehlen in der Fernfigur
			var skip: Array = k.get_meta("fine", [])
			var at := 0
			for g: Vector2i in skip + [Vector2i(k.v.size(), 0)]:
				for v in range(at, g.x):
					far.v.append(t * k.v[v])
					far.n.append(k.n[v])
					far.c.append(k.c[v])
				at = maxi(at, g.y)
			var e: MeshKit = p.get("far")
			if e != null:
				for v in e.v.size():
					far.v.append(t * e.v[v])
					far.n.append(e.n[v])
					far.c.append(e.c[v])
		p["mesh"] = k.commit()
		p.erase("k")
	return {"parts": parts, "far": far.commit(), "scale": scl, "kid": kid, "old": old, "role": role, "skin": skin, "head": 1.32 if kid else 1.06}


# --- Hilfsformen ------------------------------------------------------------------

## Alles seit Ecke `from` ist Kleinkram und fehlt in der Fernfigur
static func fine(k: MeshKit, from: int) -> void:
	if k.v.size() == from:
		return
	var l: Array = k.get_meta("fine", [])
	l.append(Vector2i(from, k.v.size()))
	k.set_meta("fine", l)


## Drehkörper mit elliptischem Querschnitt, Reihen von unten nach oben: y, rx, rz, Mitte z.
## fold = Faltentiefe, wächst zum weitesten Rand hin
static func turn(k: MeshKit, rows: Array, sides: int, paint: Callable, fold := 0.0) -> void:
	var big := 0.001
	for r: Array in rows:
		big = maxf(big, r[1])
	var g: Array = []
	for r: Array in rows:
		var row: Array[Vector3] = []
		var fo := fold * pow(float(r[1]) / big, 3.0)
		for s in sides:
			var an := TAU * (s + .5) / sides
			var m := 1.0 + (fo if s % 2 == 0 else -fo)
			row.append(Vector3(cos(an) * float(r[1]) * m, r[0], float(r[3]) + sin(an) * float(r[2]) * m))
		g.append(row)
	for r in rows.size() - 1:
		var dy := float(rows[r + 1][0]) - float(rows[r][0])
		var dr := float(rows[r + 1][1]) - float(rows[r][1])
		for s in sides:
			var n := (s + 1) % sides
			var an := TAU * (s + 1.0) / sides
			k.quad_n(g[r][s], g[r][n], g[r + 1][n], g[r + 1][s], paint.call(r, s), Vector3(cos(an) * dy, -dr, sin(an) * dy))


## Durchgehender Schlauch mit eigener Dicke je Punkt (Finger, Zopf, Band)
static func limb(k: MeshKit, p: Array[Vector3], r: Array[float], sides: int, col: Color) -> void:
	var g: Array = []
	var u := Vector3.ZERO
	for i in p.size():
		var t := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		if i == 0:
			u = t.cross(Vector3.BACK if absf(t.z) < .8 else Vector3.RIGHT)
		u = (u - t * u.dot(t)).normalized()
		var w := t.cross(u)
		var row: Array[Vector3] = []
		for s in sides:
			var a := TAU * (s + .5) / sides
			row.append(p[i] + (u * cos(a) + w * sin(a)) * r[i])
		g.append(row)
	for i in p.size() - 1:
		for s in sides:
			var n := (s + 1) % sides
			k.quad(g[i][s], g[i][n], g[i + 1][n], g[i + 1][s], col, (p[i] + p[i + 1]) * .5)
	var e := p.size() - 1
	var tip := p[e] + (p[e] - p[e - 1]).normalized() * r[e] * .6
	for s in sides:
		k.tri(tip, g[e][s], g[e][(s + 1) % sides], col, p[e - 1])


## Schlanker Reif ohne innere Deckel
static func torus(k: MeshKit, c: Vector3, axis: Vector3, rad: float, r: float, col: Color, seg := 12, sides := 4, squash := 1.0) -> void:
	axis = axis.normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized()
	var w := axis.cross(u)
	var g: Array = []
	for i in seg:
		var a := TAU * i / seg
		var d := u * cos(a) + w * sin(a)
		var m := c + (u * cos(a) * squash + w * sin(a)) * rad
		var row: Array[Vector3] = [m]
		for s in sides:
			var b := TAU * (s + .5) / sides
			row.append(m + (d * cos(b) + axis * sin(b)) * r)
		g.append(row)
	for i in seg:
		var j := (i + 1) % seg
		for s in sides:
			var n := (s + 1) % sides
			k.quad(g[i][s + 1], g[i][n + 1], g[j][n + 1], g[j][s + 1], col, (g[i][0] + g[j][0]) * .5)


## Rumpfquerschnitt auf Höhe y: Mitte z, rx, rz
static func _sect(tr: Array, y: float) -> Vector3:
	var i := 0
	while i < tr.size() - 2 and float(tr[i + 1][1]) < y:
		i += 1
	var p: Array = tr[i]
	var q: Array = tr[i + 1]
	var t := clampf((y - float(p[1])) / (float(q[1]) - float(p[1])), 0.0, 1.0)
	return Vector3(lerpf(p[0], q[0], t), lerpf(p[2], q[2], t), lerpf(p[3], q[3], t))


static func _around(tr: Array, y: float, lift: float) -> Array:
	var s := _sect(tr, y)
	return [[y, s.y + lift, s.z + lift, s.x]]


## Punkt vorn (oder hinten) auf der Kleidung
static func on_body(tr: Array, x: float, y: float, lift := 0.0, back := false) -> Vector3:
	var s := _sect(tr, y)
	var c := sqrt(maxf(1.0 - pow(x / s.y, 2.0), 0.02))
	var m := 1.0 if back else -1.0
	var p := Vector3(x, y, s.x + m * s.z * c)
	return p + Vector3(x / (s.y * s.y), 0, m * c / s.z).normalized() * lift


## Stoffstreifen auf dem Rumpf (Knopfleiste, Gurt, Schärpe); Punkte: x, y, halbe Breite
static func _strap(k: MeshKit, tr: Array, p: Array[Vector3], lift: float, col: Color, back := false) -> void:
	var l: Array[Vector3] = []
	var r: Array[Vector3] = []
	var l0: Array[Vector3] = []
	var r0: Array[Vector3] = []
	for i in p.size():
		var q := p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]
		var d := Vector2(-q.y, q.x).normalized() * p[i].z
		l.append(on_body(tr, p[i].x + d.x, p[i].y + d.y, lift, back))
		r.append(on_body(tr, p[i].x - d.x, p[i].y - d.y, lift, back))
		l0.append(on_body(tr, p[i].x + d.x, p[i].y + d.y, -.004, back))
		r0.append(on_body(tr, p[i].x - d.x, p[i].y - d.y, -.004, back))
	var o := Vector3(0, 0, 1.0 if back else -1.0)
	for i in p.size() - 1:
		k.quad_n(l[i], l[i + 1], r[i + 1], r[i], col, o + Vector3(l[i].x + r[i].x, 0, 0) * 4.0)
		k.quad_n(l[i], l[i + 1], l0[i + 1], l0[i], col, l[i] - r[i])
		k.quad_n(r[i], r[i + 1], r0[i + 1], r0[i], col, r[i] - l[i])
	for i: int in [0, p.size() - 1]:
		k.quad_n(l[i], r[i], r0[i], l0[i], col, l[i] - l[1 if i == 0 else i - 1])


## Aufgesetzte Tasche mit Klappe
static func _pocket(k: MeshKit, tr: Array, x: float, y: float, w: float, h: float, col: Color) -> void:
	_strap(k, tr, [Vector3(x, y - h * .5, w * .5), Vector3(x, y + h * .5, w * .5)], .006, col)
	_strap(k, tr, [Vector3(x, y + h * .22, w * .54), Vector3(x, y + h * .56, w * .54)], .010, col.darkened(.12))


static func _button(k: MeshKit, tr: Array, x: float, y: float, col: Color, r := .0062, lift := .006) -> void:
	var c := on_body(tr, x, y, lift + .002)
	for j in 5:
		var a := TAU * j / 5.0
		var b := TAU * (j + 1) / 5.0
		k.tri_n(c, c + Vector3(cos(a) * r, sin(a) * r, .002), c + Vector3(cos(b) * r, sin(b) * r, .002), col, Vector3(0, 0, -1))


## Entspannte, leicht gekrümmte Hand; m = Richtung zur Handfläche (zum Körper)
static func _hand(k: MeshKit, m: float, skin: Color, kid: bool) -> void:
	k.jitter = .015
	var palm := skin.lerp(Color(.84, .62, .50), .38) if skin.get_luminance() < .5 else skin.lerp(Color(.95, .62, .54), .18)
	var paint := func(p: Vector3, _u: float, _r: int, _s: int) -> Color: return palm if p.x * m > .008 and p.y < -.01 else skin
	Fauna._bone(k, [[.012, .0185, .0225], [-.012, .0165, .0245], [-.038, .0160, .0330], [-.062, .0125, .0320]], 8, 1, paint, Color.TRANSPARENT)
	var fat := 1.12 if kid else 1.0
	var from := k.v.size()
	for j in 4:
		var z := -.0245 + j * .0163
		var l: float = [.050, .056, .053, .042][j]
		var a := Vector3(0, -.056, z)
		var b := a + Vector3(m * .22, -1, z * .8).normalized() * l * .52
		var c := b + Vector3(m * .80, -1, -z * .6).normalized() * l * .48
		limb(k, [a, b, c], [.0088 * fat, .0082 * fat, .0062 * fat], 5, skin)
	limb(k, [Vector3(m * .004, -.010, -.018), Vector3(m * .011, -.036, -.039), Vector3(m * .016, -.062, -.043)], [.0120, .0105 * fat, .0070 * fat], 5, skin)
	fine(k, from)


## Faust mit gestrecktem Daumen (rechts). Handgelenk im Ursprung, Unterarm zeigt nach +X, Daumen nach +Y
static func thumb(skin: Color) -> Mesh:
	var key := "thumb" + skin.to_html()
	if not _props.has(key):
		var k := MeshKit.new()
		k.jitter = .015
		k.blob(Vector3(.040, 0, 0), Vector3(.046, .036, .030), skin, 8, 5, 0.0)
		for j in 4:
			var y := .024 - j * .016
			limb(k, [Vector3(.062, y, .020), Vector3(.080, y, -.004), Vector3(.060, y, -.030), Vector3(.034, y, -.026)], [.0092, .0095, .0090, .0080], 5, skin.darkened(.04 * (j % 2)))
		limb(k, [Vector3(.030, .018, -.014), Vector3(.044, .050, -.016), Vector3(.036, .088, -.012)], [.0135, .0120, .0085], 6, skin)
		_props[key] = k.commit()
	return _props[key]


## Fuß, Drehpunkt am Knöchel, Sohle bei y = -0.04
static func _foot(k: MeshKit, sx: float, kind: String, skin: Color, shoe: Color, bright: bool) -> void:
	k.jitter = .015
	var bare := kind in ["bare", "sandal"]
	var c := skin if bare else shoe
	if bare:
		Fauna.loft(k, [[.048, -.020, .018, .014], [.030, -.012, .028, .026], [-.004, -.004, .031, .032], [-.045, -.014, .035, .024], [-.088, -.023, .039, .014], [-.104, -.026, .034, .009]], 8, 1, Fauna.plain(c))
		k.blob(Vector3(0, .004, .002), Vector3(.034, .026, .034), c, 7, 4, 0.0)
		var from := k.v.size()
		for j in 5:
			# Großer Zeh innen
			var x := -sx * (.029 - j * .0145)
			var big := .0098 if j == 0 else .0076 - j * .0003
			k.blob(Vector3(x, -.030, -.108 - .004 * (1.0 if j == 0 else 1.6 - j * .9)), Vector3(big, .0085, .016), c.lightened(.03), 5, 3, 0.0)
		fine(k, from)
	else:
		Fauna.loft(k, [[.050, -.018, .022, .016], [.034, -.010, .034, .028], [-.004, -.004, .036, .034], [-.048, -.013, .038, .026], [-.092, -.020, .041, .019], [-.122, -.024, .031, .012]], 8, 1, func(p: Vector3, _u: float, r: int, _s: int) -> Color: return c.darkened(.10) if r == 4 or p.z > .03 else c)
		var top := .070 if kind == "boot" else .018
		turn(k, [[-.012, .037, .042, .003], [top - .012, .042, .047, .002], [top, .043, .048, .002], [top - .002, .030, .034, .002]], 8, func(r: int, _s: int) -> Color: return c.darkened(.18) if r > 0 else c)
	if kind == "bare":
		return
	# Sohle
	var sole := Color(.20, .15, .12) if not bright else Color(.90, .86, .76)
	var o: Array[Vector2] = [Vector2(-.018, .056), Vector2(.018, .056), Vector2(.035, .030), Vector2(.034, -.020), Vector2(.043, -.080), Vector2(.034, -.122), Vector2(.012, -.134), Vector2(-.016, -.132), Vector2(-.038, -.108), Vector2(-.042, -.070), Vector2(-.034, -.020), Vector2(-.035, .030)]
	for j in o.size():
		var p := Vector3(o[j].x, -.040, o[j].y)
		var q := Vector3(o[(j + 1) % o.size()].x, -.040, o[(j + 1) % o.size()].y)
		var u := Vector3(0, .010, 0)
		var m := Vector3(0, -.036, -.03)
		k.quad(p, q, q + u, p + u, sole, m)
		k.tri(m + Vector3(0, .006, 0), p + u, q + u, sole.lightened(.12), m)
	var from2 := k.v.size()
	if kind == "sandal":
		for z: Array in [[-.078, .040, .0165], [-.012, .036, .034]]:
			var arc: Array[Vector3] = []
			for j in 6:
				var a := PI * j / 5.0
				arc.append(Vector3(cos(a) * (float(z[1]) + .002), -.030 + sin(a) * (float(z[2]) + .015), float(z[0]) + .010 * absf(cos(a))))
			for j in 5:
				var w := Vector3(0, 0, .009)
				k.quad_n(arc[j] - w, arc[j + 1] - w, arc[j + 1] + w, arc[j] + w, shoe.lightened(.12), Vector3(arc[j].x + arc[j + 1].x, .03, 0))
	else:
		for j in 3:
			# Schnürung
			var z := -.066 + j * .017
			var y := .008 + j * .007
			k.quad_n(Vector3(-.014, y - .001, z), Vector3(.014, y - .001, z), Vector3(.012, y + .002, z + .006), Vector3(-.012, y + .002, z + .006), c.lightened(.45), Vector3(0, 1, -.5))
	fine(k, from2)


static func _wear(k: MeshKit, tr: Array, role: String, i: int, a: Color, b: Color, pants: Color, skin: Color, fem: bool, collared: bool, shuka: bool) -> void:
	var gold := Color(.92, .76, .30)
	var from := k.v.size()
	if collared:
		# Kragen mit Spitzen, Knopfleiste
		var c := a.darkened(.10) if role != "doctor" else Color(.62, .80, .84)
		var nk := (.067 if fem else .072) + (.005 if role == "doctor" else 0.0)
		turn(k, [[1.408, nk + .020, nk + .006, .002], [1.452, nk + .002, nk - .002, .006], [1.446, nk - .010, nk - .012, .006]], 12, func(_r: int, s: int) -> Color: return skin if s == 8 else c)
		for sx: float in [-1.0, 1.0]:
			var p: Array[Vector3] = [Vector3(sx * .010, 1.420, -.078), Vector3(sx * .042, 1.449, -.050), Vector3(sx * .072, 1.414, -.054), Vector3(sx * .044, 1.378, -.090)]
			k.quad_n(p[0], p[1], p[2], p[3], c.lightened(.05), Vector3(sx * .3, .4, -1))
			k.quad_n(p[0], p[3], p[3] + Vector3(0, .002, .012), p[0] + Vector3(0, 0, .012), c.darkened(.15), Vector3(-sx, -.5, -.2))
			k.quad_n(p[2], p[3], p[3] + Vector3(0, .002, .012), p[2] + Vector3(0, 0, .012), c.darkened(.15), Vector3(sx, -.6, -.2))
		var l: Array[Vector3] = []
		for y: float in [.965, 1.02, 1.10, 1.19, 1.27, 1.34, 1.385]:
			l.append(Vector3(0, y, .013))
		if role != "poacher":
			_strap(k, tr, l, .0035, a.lightened(.05) if role != "doctor" else a.darkened(.06))
			for y: float in [1.06, 1.14, 1.225, 1.305]:
				_button(k, tr, 0, y, a.darkened(.45) if role != "doctor" else Color(.55, .60, .62))
	elif not shuka:
		# Bündchen am runden Ausschnitt
		var y := 1.390
		turn(k, _around(tr, y - .012, .002) + _around(tr, y - .004, .008) + _around(tr, y + .008, .004) + _around(tr, y + .010, -.004), 14, func(_r: int, _s: int) -> Color: return b if b != a else a.darkened(.15))
	if role in ["ranger", "guide", "man", "mechanic", "poacher"] and not shuka or role == "elder" and not shuka:
		# Gürtel mit Schnalle
		var bc := Color(.24, .16, .10)
		turn(k, _around(tr, .934, .003) + _around(tr, .936, .009) + _around(tr, .966, .009) + _around(tr, .968, .003), 14, func(_r: int, _s: int) -> Color: return bc)
		_strap(k, tr, [Vector3(-.018, .951, .015), Vector3(.018, .951, .015)], .013, Models.STEEL.lightened(.25) if role != "ranger" else gold)
		_strap(k, tr, [Vector3(-.011, .951, .009), Vector3(.011, .951, .009)], .015, bc)
	match role:
		"woman":
			for r in 3:
				torus(k, Vector3(0, 1.430 - r * .012, -.004 - r * .007), Vector3(0, 1, -.35), .064 + r * .014, .0058, BRIGHT[(i + r * 3) % 8], 14, 4)
			if i == 3 or i == 6:
				_baby(k, tr, b, skin)
		"girl":
			for y: float in [1.20, 1.27, 1.335]:
				_button(k, tr, 0, y, b.lightened(.3), .008, .001)
		"boy":
			if i % 2 == 1:
				_strap(k, tr, [Vector3(-.045, 1.22, .001), Vector3(-.045, 1.22, .030), Vector3(.045, 1.22, .030), Vector3(.045, 1.22, .001)], .003, b)
		"man", "elder":
			if shuka:
				# Umhang über einer Schulter, vorn und hinten
				for back: bool in [false, true]:
					_strap(k, tr, [Vector3(-.098, 1.375, .030), Vector3(-.070, 1.31, .046), Vector3(-.030, 1.22, .056), Vector3(.020, 1.12, .060), Vector3(.070, 1.02, .056), Vector3(.098, .95, .044)], .010, a.lightened(.12), back)
				for r in 3:
					torus(k, Vector3(0, 1.432 - r * .011, -.003 - r * .007), Vector3(0, 1, -.35), .068 + r * .013, .0060, [Color(.95, .90, .80), gold, Color(.24, .42, .66)][r], 14, 4)
			elif collared:
				_pocket(k, tr, .080, 1.245, .060, .062, a.darkened(.08))
		"doctor":
			# Revers, Stethoskop, Taschen, Rotkreuz-Schild
			for sx: float in [-1.0, 1.0]:
				_strap(k, tr, [Vector3(sx * .052, 1.375, .012), Vector3(sx * .042, 1.29, .022), Vector3(sx * .016, 1.20, .004)], .008, a.darkened(.07))
				_pocket(k, tr, sx * .080, 1.015, .070, .070, a.darkened(.05))
			limb(k, [Vector3(-.050, 1.432, .030), Vector3(-.070, 1.405, -.030), on_body(tr, -.050, 1.31, .015), on_body(tr, 0, 1.225, .015), on_body(tr, .050, 1.31, .015), Vector3(.070, 1.405, -.030), Vector3(.050, 1.432, .030)], [.0055, .0055, .0055, .0055, .0055, .0055, .0055], 5, Color(.20, .24, .30))
			limb(k, [on_body(tr, 0, 1.225, .015), on_body(tr, .012, 1.17, .015), on_body(tr, .030, 1.13, .015)], [.0055, .0055, .0055], 5, Color(.20, .24, .30))
			var d := on_body(tr, .032, 1.118, .008)
			k.cyl(d, d + Vector3(0, 0, -.012), .017, .015, Models.STEEL, 9, Models.STEEL.lightened(.3))
			_strap(k, tr, [Vector3(-.085, 1.235, .021), Vector3(-.085, 1.277, .021)], .006, Color(.97, .97, .97))
			_strap(k, tr, [Vector3(-.085, 1.240, .005), Vector3(-.085, 1.272, .005)], .008, Color(.80, .16, .14))
			_strap(k, tr, [Vector3(-.101, 1.256, .005), Vector3(-.069, 1.256, .005)], .0085, Color(.80, .16, .14))
		"ranger", "guide":
			for sx: float in [-1.0, 1.0]:
				_pocket(k, tr, sx * .080, 1.235, .066, .066, a.darkened(.10))
				# Schulterklappe
				k.box(Vector3(sx * .118, 1.408, .002), Vector3(.070, .008, .036), a.darkened(.18), Vector3(0, 0, sx * -.42))
				k.box(Vector3(sx * .104, 1.418, .002), Vector3(.008, .008, .030), gold, Vector3(0, 0, sx * -.42))
			if role == "ranger":
				k.blob(on_body(tr, .080, 1.300, .004), Vector3(.014, .017, .006), gold, 6, 4, 0.0)
				# Funkgerät am Gürtel
				k.box(Vector3(-.150, .960, -.030), Vector3(.026, .080, .044), Models.DARK)
				k.cyl(Vector3(-.150, 1.0, -.040), Vector3(-.150, 1.06, -.040), .004, .003, Models.DARK, 5)
			else:
				_strap(k, tr, [Vector3(-.105, 1.36, .012), Vector3(-.040, 1.24, .012), Vector3(.040, 1.10, .012), Vector3(.115, .97, .012)], .012, Color(.36, .24, .14))
		"poacher":
			# Weste mit Patronentaschen
			var v := a.darkened(.26)
			for sx: float in [-1.0, 1.0]:
				_strap(k, tr, [Vector3(sx * .078, .985, .058), Vector3(sx * .078, 1.09, .058), Vector3(sx * .078, 1.19, .060), Vector3(sx * .080, 1.28, .056), Vector3(sx * .086, 1.36, .030)], .009, v)
				_pocket(k, tr, sx * .078, 1.06, .078, .070, a.darkened(.10))
				_pocket(k, tr, sx * .080, 1.215, .062, .056, a.darkened(.10))
		"tourist":
			# Rucksack mit Deckel und Gurten, Kameragurt
			var bp := BRIGHT[(i * 3 + 2) % 8]
			k.bevel(Vector3(0, 1.17, .175), Vector3(.25, .30, .15), .03, bp)
			k.bevel(Vector3(0, 1.335, .170), Vector3(.24, .060, .16), .022, bp.darkened(.12))
			k.bevel(Vector3(0, 1.10, .258), Vector3(.18, .15, .05), .015, bp.darkened(.15))
			k.cyl(Vector3(-.125, 1.385, .160), Vector3(.125, 1.385, .160), .034, .034, Color(.52, .60, .40), 8)
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(sx * .070, 1.29, .252), Vector3(.016, .13, .008), Color(.30, .22, .16))
				_strap(k, tr, [Vector3(sx * .112, 1.05, .010), Vector3(sx * .108, 1.15, .016), Vector3(sx * .100, 1.27, .017), Vector3(sx * .094, 1.365, .016)], .009, bp.darkened(.2))
				k.box(Vector3(sx * .094, 1.392, .035), Vector3(.032, .010, .130), bp.darkened(.2), Vector3(-.15, 0, sx * -.35))
				_strap(k, tr, [Vector3(sx * .008, 1.20, .005), Vector3(sx * .040, 1.30, .005), Vector3(sx * .060, 1.375, .005)], .013, Models.DARK)
			_pocket(k, tr, -.052, 1.215, .040, .040, a.darkened(.10))
		"engineer", "builder":
			# Warnweste mit hellen Streifen
			var vest := Color(0.98, 0.50, 0.10) if role == "engineer" else Color(0.90, 0.86, 0.16)
			for q: Array in [[1.02, .012, vest], [1.12, .013, vest], [1.23, .013, vest]]:
				turn(k, _around(tr, float(q[0]) - .056, .010) + _around(tr, float(q[0]) + .056, .011), 14, func(_r: int, _s: int) -> Color: return q[2])
			for y: float in [1.03, 1.15]:
				turn(k, _around(tr, y - .014, .016) + _around(tr, y + .014, .016), 14, func(_r: int, _s: int) -> Color: return Color(.93, .94, .90))
			for sx: float in [-1.0, 1.0]:
				_strap(k, tr, [Vector3(sx * .088, 1.27, .014), Vector3(sx * .088, 1.33, .014), Vector3(sx * .086, 1.375, .014)], .030, vest)
				_strap(k, tr, [Vector3(sx * .088, 1.27, .014), Vector3(sx * .088, 1.33, .014), Vector3(sx * .086, 1.375, .014)], .030, vest, true)
				# Träger über die Schulter
				k.box(Vector3(sx * .090, 1.396, .035), Vector3(.062, .014, .150), vest, Vector3(-.12, 0, sx * -.35))
		"mechanic":
			# Latzhose
			_strap(k, tr, [Vector3(0, .975, .095), Vector3(0, 1.10, .092), Vector3(0, 1.20, .080)], .009, pants.darkened(.16))
			_pocket(k, tr, 0, 1.135, .080, .060, pants.lightened(.10))
			for sx: float in [-1.0, 1.0]:
				_strap(k, tr, [Vector3(sx * .066, 1.19, .014), Vector3(sx * .080, 1.28, .014), Vector3(sx * .088, 1.37, .014)], .010, pants.darkened(.20))
				_button(k, tr, sx * .067, 1.195, gold, .009, .011)
			k.box(on_body(tr, .110, 1.0, .010), Vector3(.050, .10, .012), Color(.78, .30, .20), Vector3(0, .6, .1))
	fine(k, from)


## Schlafendes Kind im Tragetuch, Wange am Rücken der Mutter
static func _baby(k: MeshKit, tr: Array, b: Color, skin: Color) -> void:
	k.blob(Vector3(0, 1.13, .135), Vector3(.125, .150, .095), b, 10, 6, 0.0)
	var h := Vector3(.018, 1.300, .152)
	k.blob(h, Vector3(.068, .070, .068), skin, 10, 7, 0.0)
	k.blob(h + Vector3(-.012, .018, .014), Vector3(.066, .062, .064), HAIR, 10, 6, 0.0)
	k.blob(h + Vector3(.070, -.012, .010), Vector3(.010, .008, .009), skin.lightened(.04), 6, 4, 0.0)
	for z: float in [-.018, .036]:
		k.box(h + Vector3(.061, .008, z), Vector3(.008, .004, .018), skin.darkened(.6), Vector3(0, -.45 if z > 0.0 else .45, 0))
	k.blob(h + Vector3(.060, -.034, .010), Vector3(.007, .004, .010), Faces.lip_color(skin), 5, 3, 0.0)
	k.blob(h + Vector3(.0, -.006, .066), Vector3(.012, .015, .008), skin.darkened(.05), 6, 4, 0.0)
	_strap(k, tr, [Vector3(-.120, 1.24, .026), Vector3(-.060, 1.20, .030), Vector3(0, 1.17, .032), Vector3(.060, 1.14, .030), Vector3(.115, 1.10, .026)], .010, b.lightened(.08))
	k.blob(on_body(tr, .02, 1.16, .014), Vector3(.030, .024, .016), b.lightened(.14), 7, 4, 0.0)


# --- Gegenstände ----------------------------------------------------------------

## Gegenstand, Griff im Nullpunkt
static func prop(kind: String) -> Mesh:
	if _props.has(kind):
		return _props[kind]
	var k := MeshKit.new()
	var wood := Models.WOOD.lightened(0.15)
	match kind:
		"jug":
			var clay := Color(0.70, 0.38, 0.24)
			Fauna.loft(k, [[0.0, .0, .09, .09], [0.0, .10, .165, .165], [0.0, .22, .135, .135], [0.0, .29, .060, .060], [0.0, .33, .085, .085]], 12, 2, func(_p: Vector3, _u: float, r: int, _s: int) -> Color: return clay.lightened(0.25) if r == 4 else clay)
		"can":
			k.bevel(Vector3(0, .16, 0), Vector3(.18, .32, .26), .02, Color(0.94, 0.78, 0.22))
			k.box(Vector3(0, .35, 0), Vector3(.03, .04, .14), Color(0.80, 0.64, 0.16))
		"basket":
			k.cyl(Vector3.ZERO, Vector3(0, .15, 0), .14, .23, Color(0.80, 0.62, 0.34), 14)
			for i in 9:
				k.blob(Vector3(cos(i * 2.4) * .12, .17, sin(i * 2.4) * .12), Vector3.ONE * .055, [Color(0.95, 0.62, 0.16), Color(0.86, 0.26, 0.18), Color(0.56, 0.70, 0.24)][i % 3], 7, 4, 0.0)
		"wood":
			for i in 7:
				k.cyl(Vector3(-.55, .05 + .055 * (i % 3), -.10 + .045 * i), Vector3(.55, .05 + .055 * (i % 3), -.10 + .045 * ((i * 3) % 7)), .026, .022, wood.darkened(.06 * (i % 3)), 6)
		"hoe":
			k.cyl(Vector3(0, .55, 0), Vector3(0, -.75, 0), .015, .015, wood, 6)
			k.box(Vector3(0, -.74, -.10), Vector3(.13, .02, .20), Models.STEEL, Vector3(-.35, 0, 0))
		"pestle":
			k.cyl(Vector3(0, .65, 0), Vector3(0, -.65, 0), .024, .024, wood, 8)
			k.cyl(Vector3(0, -.45, 0), Vector3(0, -.70, 0), .038, .042, wood.darkened(0.1), 8)
		"broom":
			k.cyl(Vector3(0, .35, 0), Vector3(0, -.45, 0), .012, .012, wood, 6)
			k.cyl(Vector3(0, -.42, 0), Vector3(0, -.80, 0), .024, .085, Models.THATCH, 9)
		"ladle":
			k.cyl(Vector3(0, .20, 0), Vector3(0, -.50, 0), .012, .012, wood, 6)
			k.blob(Vector3(0, -.52, 0), Vector3(.042, .05, .03), wood, 7, 4, 0.0)
		"stick":
			k.cyl(Vector3(0, .35, 0), Vector3(0, -.88, 0), .014, .017, wood.darkened(0.15), 6)
		"camera":
			k.bevel(Vector3.ZERO, Vector3(.135, .090, .060), .010, Models.DARK)
			k.cyl(Vector3(0, -.004, -.025), Vector3(0, -.004, -.125), .036, .040, Color(0.16, 0.16, 0.18), 12, Color(0.30, 0.42, 0.56))
			k.box(Vector3(0, .055, 0), Vector3(.05, .025, .04), Models.DARK)
			k.box(Vector3(.045, .050, 0), Vector3(.020, .012, .020), Color(0.80, 0.2, 0.15))
		"phone":
			k.box(Vector3.ZERO, Vector3(.075, .150, .010), Models.DARK)
			k.box(Vector3(0, 0, .006), Vector3(.068, .138, .002), Color(0.50, 0.76, 0.90))
		"binocular":
			for sx: float in [-.032, .032]:
				k.cyl(Vector3(sx, 0, .035), Vector3(sx, 0, -.070), .020, .030, Models.DARK, 9)
			k.box(Vector3.ZERO, Vector3(.05, .02, .04), Models.DARK)
		"helmet":
			k.jitter = 0.0
			_helmet(k, VehicleModel.CREAM)
		"hardhat":
			var hy := Color(0.98, 0.80, 0.14)
			k.jitter = 0.0
			_hardhat(k, hy)
		"plan":
			k.box(Vector3(0, .02, -.02), Vector3(.40, .012, .29), Color(0.34, 0.52, 0.74), Vector3(.5, 0, 0))
			for i in 3:
				k.box(Vector3(-.12 + .12 * i, .028, -.018), Vector3(.008, .008, .24), Color(.95, .95, .92), Vector3(.5, 0, 0))
		"medbox":
			k.bevel(Vector3(0, -.02, -.10), Vector3(.30, .20, .20), .02, Color(0.93, 0.93, 0.90))
			k.bevel(Vector3(0, .095, -.10), Vector3(.31, .04, .21), .012, Color(0.78, 0.16, 0.13))
			for r: Vector3 in [Vector3(.10, .030, .006), Vector3(.030, .10, .006)]:
				k.box(Vector3(0, -.02, -.203), r, Color(0.78, 0.16, 0.13))
		"case":
			k.bevel(Vector3(0, -.24, 0), Vector3(.12, .30, .42), .03, Color(0.55, 0.32, 0.18))
			k.ring(Vector3(0, -.07, 0), Vector3.RIGHT, .055, .010, Models.DARK, 10)
			for z: float in [-.12, .12]:
				k.box(Vector3(0, -.24, z), Vector3(.128, .305, .025), Color(0.82, 0.68, 0.42))
		"hammer":
			k.cyl(Vector3(0, .05, 0), Vector3(0, -.24, 0), .012, .012, wood, 6)
			k.box(Vector3(0, -.24, -.02), Vector3(.035, .035, .12), Models.STEEL)
		"cloth":
			k.box(Vector3(0, -.22, 0), Vector3(.42, .44, .012), BRIGHT[2])
		"hay":
			k.blob(Vector3(0, .05, -.10), Vector3(.24, .15, .17), Color(0.88, 0.72, 0.34), 8, 5, 0.14, 3)
		"weave":
			k.cyl(Vector3(0, -.02, -.10), Vector3(0, .10, -.10), .10, .16, Color(0.84, 0.66, 0.38), 12)
		"ball":
			k.blob(Vector3.ZERO, Vector3.ONE * .13, Color(0.96, 0.95, 0.92), 9, 7, 0.0)
			for i in 6:
				var d := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i] as Vector3
				k.blob(d * .098, Vector3.ONE * .045, Models.DARK, 6, 4, 0.0)
		"hoop":
			k.ring(Vector3.ZERO, Vector3.RIGHT, .30, .022, Models.DARK, 18, 6)
		"rope":
			for i in 14:
				var t0 := PI * i / 14.0
				var t1 := PI * (i + 1) / 14.0
				k.cyl(Vector3(-cos(t0), -sin(t0), 0), Vector3(-cos(t1), -sin(t1), 0), .010, .010, Color(0.94, 0.80, 0.42), 5)
		"drum":
			k.cyl(Vector3.ZERO, Vector3(0, .50, 0), .13, .19, Color(0.55, 0.32, 0.18), 12)
			k.cyl(Vector3(0, .50, 0), Vector3(0, .53, 0), .20, .19, Color(0.93, 0.86, 0.72), 12)
			for i in 6:
				k.cyl(Vector3(cos(TAU * i / 6.0) * .135, .04, sin(TAU * i / 6.0) * .135), Vector3(cos(TAU * i / 6.0) * .195, .5, sin(TAU * i / 6.0) * .195), .008, .008, Models.CREAM, 4)
	_props[kind] = k.commit()
	return _props[kind]


## Wo linke und rechte Hand ein Lenkrad halten: at = Nabe, tilt = Neigung um die Querachse, r = Radius
static func grips(at: Vector3, tilt: float, r: float) -> Array[Vector3]:
	var b := Basis(Vector3.RIGHT, tilt)
	return [at + b * Vector3(-0.95, -0.31, 0) * r, at + b * Vector3(0.95, -0.31, 0) * r]


## Sitzend, für Fahrer und Mitfahrer, Sitzfläche im Nullpunkt.
## floor_y = Boden unter der Sitzfläche (0 = ohne Beine), rim = Lenkrad, wo linke und rechte Hand zufassen
static func bust(sd: int, role := "", floor_y := 0.0, rim: Array[Vector3] = []) -> MeshInstance3D:
	var sp := spec(sd, role)
	var k := MeshKit.new()
	var sc := 0.72 if not sp.kid else 0.60
	var root := Transform3D(Basis.from_scale(Vector3.ONE * sc), Vector3(0, -HIP * sc + 0.02, 0))
	var lean := 0.0
	var stretch := 1.0
	if not rim.is_empty():
		# Vorrutschen und vorbeugen, bis die Hände ans Lenkrad reichen
		var arm := (UPPER + FORE + 0.05) * sc
		var far := 0.0
		for i in 11:
			lean = i * 0.022
			root.origin.z = -i * 0.012
			var sh := Vector3(0.17 * sc, 0.02, root.origin.z) + Vector3(0, 0.50 * sc, 0).rotated(Vector3.RIGHT, -lean)
			far = sh.distance_to(rim[1])
			if far < arm * 0.95:
				break
		stretch = clampf(far / (arm * 0.97), 1.0, 1.14)
	var glob := {"": root}
	var hip := Vector3(0, 0.02, root.origin.z)
	for p: Dictionary in sp.parts:
		var n: String = p.n
		var i := n.right(1).to_int()
		var side := -1.0 if i == 0 else 1.0
		var t: Transform3D = glob[p.p] * Transform3D(Basis.IDENTITY, p.at)
		if n == "Body" and lean > 0.0:
			t = Transform3D(Basis(Vector3.RIGHT, -lean) * t.basis, hip + (t.origin - hip).rotated(Vector3.RIGHT, -lean))
		elif n == "Head":
			t.basis = Basis(Vector3.RIGHT, lean * 0.7) * t.basis * Basis.from_scale(Vector3.ONE * 1.06)
		elif n.begins_with("Arm"):
			if rim.is_empty():
				t.basis *= Basis.from_euler(Vector3(0.65, 0, 0.10 * side))
			else:
				var g := rim[i] + Vector3(side * 0.01, 0.0, 0.045 * sc)      # Handballen, nicht Handgelenk
				var u := sc * stretch
				var two := _two(t.origin, g, UPPER * u, (FORE + 0.05) * u, Vector3(side * 0.6, -1.0, 0.1), u)
				t.basis = two[0]
				glob["_fore%d" % i] = two[1]
		elif n.begins_with("Fore"):
			t.basis = glob["_fore%d" % i] if not rim.is_empty() else t.basis * Basis.from_euler(Vector3(0.95, 0, 0))
		elif n.begins_with("Leg") and floor_y < 0.0:
			# Fahrer und wer tief sitzt, streckt die Beine nach vorn
			var far := not rim.is_empty() or floor_y > -0.25
			var g := Vector3(side * (0.12 if far else 0.10), floor_y + (HIP - THIGH - SHIN) * sc + (0.0 if far else KNEE.y), -0.50 if far else KNEE.z)
			var two := _two(t.origin, g, THIGH * sc, SHIN * sc, Vector3(side * 0.12, 1.0, -0.6), sc)
			t.basis = two[0]
			glob["_shin%d" % i] = two[1]
		elif n.begins_with("Shin") and floor_y < 0.0:
			t.basis = glob["_shin%d" % i]
		elif n.begins_with("Foot"):
			t.basis = Basis.from_scale(Vector3.ONE * sc)
		glob[n] = t
		if floor_y >= 0.0 and (n.begins_with("Leg") or n.begins_with("Shin") or n.begins_with("Foot")) or n == "Skirt" or p.get("hidden", false):
			continue
		var a := (p.mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		k.c.append_array(a[Mesh.ARRAY_COLOR] as PackedColorArray)
		for j in v.size():
			k.v.append(t * v[j])
			k.n.append((t.basis * nn[j]).normalized())
	if role in ["engineer", "builder"]:
		var hat := (prop("hardhat") as ArrayMesh).surface_get_arrays(0)
		var t: Transform3D = glob["Head"]
		for i in (hat[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			k.v.append(t * (hat[Mesh.ARRAY_VERTEX][i] as Vector3))
			k.n.append((t.basis * (hat[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
		k.c.append_array(hat[Mesh.ARRAY_COLOR] as PackedColorArray)
	return k.instance()


## Zwei Knochen von o zum Ziel, das Gelenk dazwischen zeigt nach pole
static func _two(o: Vector3, goal: Vector3, a: float, b: float, pole: Vector3, s: float) -> Array[Basis]:
	var d := goal - o
	var l := clampf(d.length(), absf(a - b) + 0.02, (a + b) * 0.995)
	d = d.normalized()
	pole = (pole - d * pole.dot(d)).normalized()
	var ca := (a * a + l * l - b * b) / (2.0 * a * l)
	var mid := o + d * a * ca + pole * a * sqrt(maxf(1.0 - ca * ca, 0.0))
	return [_bone(o, mid, s), _bone(mid, o + d * l, s)]


## Sitzt rittlings auf dem Motorrad: Hüfte, Vorlage, Griffpunkte der Hände und Rasten der Füße, mit Helm
static func ride(sd: int, role: String, hip: Vector3, lean: float, hands: Array, feet: Array, helmet: Color) -> MeshInstance3D:
	var sp := spec(sd, role)
	var s := 0.84 if not sp.kid else 0.70
	var k := MeshKit.new()
	k.jitter = 0.0
	var root := Transform3D(Basis.from_scale(Vector3.ONE * s), hip - Vector3(0, HIP * s, 0))
	var glob := {"": root}
	# Reihenfolge der Teile: Eltern stehen immer vor den Kindern
	for p: Dictionary in sp.parts:
		var n: String = p.n
		var t: Transform3D = glob[p.p] * Transform3D(Basis.IDENTITY, p.at)
		if n == "Body":
			t = Transform3D(Basis(Vector3.RIGHT, -lean) * root.basis, hip + (t.origin - hip).rotated(Vector3.RIGHT, -lean))
		elif n == "Head":
			# Der Blick bleibt geradeaus
			t.basis = Basis(Vector3.RIGHT, -lean * 0.25) * Basis.from_scale(Vector3.ONE * s * 1.04)
		elif n.begins_with("Arm") or n.begins_with("Leg"):
			var arm := n.begins_with("Arm")
			var i := n.right(1).to_int()
			var goal: Vector3 = (hands if arm else feet)[i]
			var side := -1.0 if t.origin.x < 0.0 else 1.0
			if side < 0.0 and goal.x > 0.0 or side > 0.0 and goal.x < 0.0:
				goal.x = -goal.x
			var a := (UPPER if arm else THIGH) * s
			var b := (FORE if arm else SHIN) * s
			if not arm:
				goal.y += (HIP - THIGH - SHIN) * s
			var two := _two(t.origin, goal, a, b, Vector3(side * 0.8, -0.6, 0.5) if arm else Vector3(side * 0.35, 0.8, -1.0), s)
			t.basis = two[0]
			glob["%s%d" % ["_fore" if arm else "_shin", i]] = two[1]
		elif n.begins_with("Fore"):
			t.basis = glob["_fore" + n.right(1)]
		elif n.begins_with("Shin"):
			t.basis = glob["_shin" + n.right(1)]
		elif n.begins_with("Foot"):
			t.basis = Basis.from_scale(Vector3.ONE * s)
		glob[n] = t
		if n == "Skirt" or p.get("hidden", false):
			continue
		var m := (p.mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = m[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = m[Mesh.ARRAY_NORMAL]
		k.c.append_array(m[Mesh.ARRAY_COLOR] as PackedColorArray)
		for i in v.size():
			k.v.append(t * v[i])
			k.n.append((t.basis * nn[i]).normalized())
	k.xf = glob["Head"]
	_helmet(k, helmet)
	return k.instance()


## Bauhelm: glatte Kuppel dicht am Kopf, kurzer Schirm nur vorn, sonst bloß eine schmale Regenkante, drei Rippen
static func _hardhat(k: MeshKit, c: Color) -> void:
	const N := 24
	const UP := 7
	var mid := Vector3(0, .185, .010)
	var rim: Array[Vector3] = []          # Unterkante der Kuppel
	var lip: Array[Vector3] = []          # Regenkante und Schirm
	var g: Array = []
	for s in N:
		var an := TAU * s / N             # 0 = vorn
		var d := Vector3(sin(an), 0, -cos(an))
		var y := .189 - .024 * (1.0 - cos(an)) * .5      # Stirn frei, hinten etwas tiefer
		var col: Array[Vector3] = []
		for r in UP + 1:
			var t := float(r) / UP * PI * .5
			var w := pow(cos(t), .80) if r < UP else 0.0
			col.append(Vector3(d.x * .113 * w, y + (.302 - y) * sin(t), .010 + d.z * .133 * w))
		g.append(col)
		rim.append(col[0])
		var f := maxf(cos(an), 0.0)
		var out := .008 + .050 * smoothstep(.35, .95, f)
		lip.append(col[0] + d * out + Vector3(0, -.004 - .010 * smoothstep(.35, .95, f), 0))
	var th := Vector3(0, -.006, 0)
	for s in N:
		var n := (s + 1) % N
		for r in UP:
			if r == UP - 1:
				k.tri(g[s][r], g[n][r], g[s][UP], c, mid)
			else:
				k.quad(g[s][r], g[n][r], g[n][r + 1], g[s][r + 1], c, mid)
		var o := (lip[s] + lip[n]) * .5 - mid
		k.quad_n(rim[s], rim[n], lip[n], lip[s], c.darkened(.04), Vector3.UP)
		k.quad_n(lip[s], lip[n], lip[n] + th, lip[s] + th, c.darkened(.10), Vector3(o.x, 0, o.z))
		k.quad_n(rim[s] * Vector3(.86, 1, .86) + th, rim[n] * Vector3(.86, 1, .86) + th, lip[n] + th, lip[s] + th, c.darkened(.35), Vector3.DOWN)
	for x: float in [-.034, 0.0, .034]:
		# Rippen von der Stirn bis zum Nacken
		var p: Array[Vector3] = []
		var rr: Array[float] = []
		for i in 11:
			var t := lerpf(.42, PI - .42, i / 10.0)
			var w := pow(maxf(sin(t), .001), .80)
			p.append(Vector3(x, .178 + .123 * w * (1.0 - absf(x) * 1.1), .010 - cos(t) / maxf(absf(cos(t)), .001) * .133 * pow(absf(cos(t)), .80)))
			rr.append((.009 if x == 0.0 else .006) * (.4 if i in [0, 10] else 1.0))
		limb(k, p, rr, 6, c.lightened(.10))


static func _helmet(k: MeshKit, helmet: Color) -> void:
	# Offener Helm mit Schirm und hochgeschobener Brille
	k.blob(Vector3(0, 0.155, 0.018), Vector3(0.150, 0.155, 0.165), helmet, 16, 10, 0.0)
	for i in 14:
		# Heller Streifen, der sich um den Helm legt
		var a := lerpf(-0.35, PI + 0.55, i / 14.0)
		var b := lerpf(-0.35, PI + 0.55, (i + 1) / 14.0)
		var q: Array[Vector3] = []
		for e: Array in [[a, -1.0], [a, 1.0], [b, 1.0], [b, -1.0]]:
			q.append(Vector3(float(e[1]) * 0.020, 0.155 + sin(e[0]) * 0.160, 0.018 - cos(e[0]) * 0.170))
		k.quad_n(q[0], q[1], q[2], q[3], VehicleModel.CREAM, Vector3(0, sin((a + b) * 0.5), -cos((a + b) * 0.5)))
	k.frustum(Vector3(0, 0.225, -0.175), Vector2(0.21, 0.14), Vector2(0.19, 0.11), 0.014, VehicleModel.BLACK, Vector2.ZERO, Vector3(-0.15, 0, 0))
	k.bevel(Vector3(0, 0.185, -0.145), Vector3(0.20, 0.062, 0.045), 0.014, VehicleModel.BLACK)
	k.box(Vector3(0, 0.187, -0.169), Vector3(0.17, 0.040, 0.004), Color(0.95, 0.66, 0.25))


## Knochen von a nach b, der im Bauplan nach unten zeigt
static func _bone(a: Vector3, b: Vector3, s: float) -> Basis:
	var y := (a - b).normalized()
	var x := (Vector3.RIGHT - y * y.x).normalized()
	return Basis(x, y, x.cross(y)).scaled(Vector3.ONE * s)
