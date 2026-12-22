class_name Folk
extends RefCounted
## Baukasten für Menschen: Körper mit Gelenken, Kleidung, Frisuren und Handwerkszeug.

const HIP := 0.90
const THIGH := 0.42
const SHIN := 0.44
const UPPER := 0.27
const FORE := 0.26
const HAIR := Color(0.13, 0.10, 0.09)
## Verschiedene Aussehen je Rolle; mehr kostet Ladezeit
const LOOKS := {"woman": 8, "man": 7, "elder": 3, "girl": 5, "boy": 5, "tourist": 6, "guide": 1, "doctor": 3, "ranger": 4, "poacher": 5, "mechanic": 2}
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
	var fem := role in ["woman", "girl"] or tourist and i % 2 == 0 or role == "doctor" and i == 0 or role == "ranger" and i == 1
	var old := role == "elder"
	var skin: Color = Models.SKINS[(i * 3 + role.length()) % Models.SKINS.size()]
	if role == "poacher":
		skin = [Color(0.80, 0.60, 0.47), Color(0.45, 0.30, 0.20), Color(0.70, 0.49, 0.36)][i % 3]
	elif tourist:
		skin = [Color(0.93, 0.73, 0.62), Color(0.90, 0.62, 0.52), Color(0.86, 0.68, 0.52), Color(0.95, 0.76, 0.66), Color(0.62, 0.43, 0.31), Color(0.92, 0.70, 0.55)][i % 6]
	var a := BRIGHT[(i * 3 + role.length() * 2) % BRIGHT.size()]
	var b := BRIGHT[(i * 5 + 3 + role.length()) % BRIGHT.size()]
	if a == b:
		b = Color(0.95, 0.88, 0.70)
	var pants := [Color(0.30, 0.30, 0.36), Color(0.42, 0.34, 0.26), Color(0.24, 0.32, 0.42), Color(0.48, 0.44, 0.34)][i % 4] as Color
	var shorts := kid or tourist
	var shoe := Color(0.22, 0.17, 0.14)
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
			pants = Color(0.22, 0.20, 0.17)
		"mechanic":
			a = Color(0.22, 0.36, 0.52)
			b = a.darkened(0.15)
			pants = a
		"tourist":
			a = [Color(0.93, 0.89, 0.76), Color(0.90, 0.42, 0.30), Color(0.50, 0.74, 0.86), Color(0.96, 0.82, 0.40), Color(0.62, 0.78, 0.50), Color(0.94, 0.94, 0.96)][i]
			pants = [Color(0.72, 0.64, 0.46), Color(0.42, 0.50, 0.60), Color(0.80, 0.74, 0.60)][i % 3]
			shoe = Color(0.58, 0.42, 0.28)
	if shuka:
		a = [Color(0.80, 0.16, 0.14), Color(0.30, 0.22, 0.58)][i / 3 % 2]
		b = a.darkened(0.45)
	var parts: Array = []
	var mid := Vector3(0, HIP, 0)
	var body := Fauna.abs_part(parts, "Body", "", mid, Vector3.ZERO)
	var pat := i % 3
	var cloth := func(p: Vector3, _u: float, r: int, s: int) -> Color:
		if role in ["ranger", "guide"] and p.y < 0.95:
			return Color(0.26, 0.18, 0.12)
		if shuka:
			return b if (r + s) % 3 == 0 else a
		if dress and not kid:
			return b if [(r % 2 == 0 and s % 2 == 0), r % 3 == 0, (r + s) % 4 == 0][pat] else a
		if kid and role == "boy":
			return b if i % 2 == 0 and r % 2 == 0 else a
		if tourist and i == 1:
			return Color(0.98, 0.90, 0.60) if (r * 3 + s * 5) % 7 == 0 else a
		return a
	var belly := 0.035 if tourist and i in [1, 5] or role == "mechanic" else 0.0
	var tr: Array = [[0.0, .885, .150, .112], [0.0, .99, .124, .090], [-.008, 1.18, .146, .108], [0.0, 1.33, .150, .088], [0.0, 1.42, .070, .056]] if fem else [[0.0, .885, .138, .100], [-belly, 1.0, .138 + belly, .095 + belly], [-.005, 1.19, .162, .106], [0.0, 1.34, .172, .092], [0.0, 1.43, .075, .058]]
	Fauna.loft(body, tr, 10, 2, cloth)
	body.cyl(Vector3(0, 1.38, 0), Vector3(0, 1.50, -.005), .054, .048, skin, 8)
	if dress or shuka or role == "doctor":
		# Rock oder Tuch schwingt beim Gehen mit; im Sitzen verschwindet er, die Schenkel sind im selben Stoff
		var low := .30 if dress and not kid else (.52 if kid else .46)
		var wide := .215 if not kid else .235
		var sk := Fauna.part(parts, "Skirt", "Body", Vector3(0, .06, 0))
		Fauna.loft(sk, [[0.0, .0, .132, .098], [0.0, -.14, .172, .140], [0.0, lerpf(-.14, low - HIP, .6), lerpf(.172, wide, .7), lerpf(.14, wide * .9, .7)], [0.0, low - HIP, wide, wide * .92]], 12, 2, cloth)
	# Kopf
	var h := Fauna.abs_part(parts, "Head", "Body", Vector3(0, 1.47, 0), mid)
	h.jitter = 0.012
	h.blob(Vector3(0, 1.612, -.004), Vector3(.106, .122, .116), skin, 12, 8, 0.0)
	h.blob(Vector3(0, 1.545, -.030), Vector3(.076, .066, .082), skin, 10, 6, 0.0)
	h.blob(Vector3(0, 1.585, -.120), Vector3(.018, .020, .020), skin.darkened(0.08), 7, 4, 0.0)
	for sx: float in [-1.0, 1.0]:
		h.blob(Vector3(sx * .106, 1.595, .004), Vector3(.012, .026, .018), skin.darkened(0.06), 6, 4, 0.0)
		if tourist and i % 3 == 1:
			continue
		h.blob(Vector3(sx * .042, 1.618, -.104), Vector3(.0205, .021, .012), Color(0.97, 0.96, 0.94), 8, 5, 0.0)
		h.blob(Vector3(sx * .041, 1.617, -.1135), Vector3(.0125, .0145, .007), Color(0.16, 0.10, 0.07), 8, 4, 0.0)
		h.blob(Vector3(sx * .046, 1.623, -.1195), Vector3(.0042, .0042, .003), Color.WHITE, 5, 3, 0.0)
		h.box(Vector3(sx * .042, 1.648, -.108), Vector3(.036, .007, .010), HAIR if not old else Color(0.75, 0.73, 0.70), Vector3(0.2, 0, sx * -.12))
	if tourist and i % 3 == 1:
		h.box(Vector3(0, 1.620, -.114), Vector3(.150, .012, .012), Models.DARK)
		for sx: float in [-1.0, 1.0]:
			h.box(Vector3(sx * .042, 1.612, -.116), Vector3(.056, .040, .014), Color(0.10, 0.12, 0.16))
	# Lächeln
	var lip := skin.lerp(Color(0.52, 0.14, 0.13), 0.62)
	if role != "poacher":
		for m: Array in [[-.022, .006, .45], [0.0, .0, 0.0], [.022, .006, -.45]]:
			h.box(Vector3(m[0], 1.541 + float(m[1]), -.1085 + absf(m[0]) * .18), Vector3(.026, .0085, .008), lip, Vector3(0, 0, -float(m[2])))
	else:
		h.box(Vector3(0, 1.540, -.109), Vector3(.05, .008, .008), lip)
		if i % 2 == 0:
			h.blob(Vector3(0, 1.525, -.045), Vector3(.080, .055, .082), Color(0.26, 0.18, 0.12), 9, 5, 0.03)
	_hair(h, role, i, fem, old, a, b)
	# Arme
	var sleeve := .62 if role in ["woman", "girl", "boy", "tourist", "man", "elder"] else 2.0
	if shuka:
		sleeve = .30
	for s in 2:
		var sx := s * 2.0 - 1.0
		var arm := Fauna.abs_part(parts, "Arm%d" % s, "Body", Vector3(sx * (.166 if fem else .176), 1.355, 0), mid)
		arm.xf.origin = Vector3.ZERO
		var up := func(p: Vector3, _u: float, _r: int, _s: int) -> Color:
			return a if -p.y < UPPER * sleeve else skin
		Fauna._bone(arm, [[.026, .034, .040], [-.03, .050, .054], [-UPPER * .6, .043, .046], [-UPPER, .034, .036]], 8, 2, up, Color.TRANSPARENT)
		var f := Fauna.part(parts, "Fore%d" % s, "Arm%d" % s, Vector3(0, -UPPER, 0))
		var fc := a if sleeve > 1.0 else skin
		f.blob(Vector3.ZERO, Vector3(.034, .035, .036), fc, 7, 4, 0.0)
		Fauna._bone(f, [[.0, .034, .035], [-.09, .036, .037], [-FORE * .84, .024, .025]], 7, 2, Fauna.plain(fc), Color.TRANSPARENT)
		f.blob(Vector3(0, -FORE - .012, -.004), Vector3(.024, .044, .034), skin, 8, 5, 0.0)
		f.blob(Vector3(-sx * .012, -FORE + .004, -.030), Vector3(.012, .026, .014), skin, 6, 4, 0.0)
		if fem and not tourist:
			f.ring(Vector3(0, -FORE * .80, 0), Vector3.UP, .028, .007, BRIGHT[(i + 1) % 8], 10, 4)
	# Beine
	for s in 2:
		var sx := s * 2.0 - 1.0
		var leg := Fauna.part(parts, "Leg%d" % s, "Body", Vector3(sx * .078, 0, 0))
		var tc := pants
		if dress or shuka:
			tc = a
		var th := .074 if not (dress and not kid) else .082
		Fauna._bone(leg, [[.03, th * .8, th * .9], [-.06, th, th * 1.08], [-THIGH * .6, th * .82, th * .88], [-THIGH, .052, .055]], 8, 2, Fauna.plain(tc), Color.TRANSPARENT)
		var sh := Fauna.part(parts, "Shin%d" % s, "Leg%d" % s, Vector3(0, -THIGH, 0))
		var lc := skin if shorts or dress or shuka else pants
		sh.blob(Vector3.ZERO, Vector3(.050, .050, .052), lc if not shorts else tc, 8, 4, 0.0)
		Fauna._bone(sh, [[.0, .048, .050], [-.13, .050, .056], [-SHIN * .80, .032, .035], [-SHIN * 1.0, .032, .036]], 8, 2, Fauna.plain(lc), Color.TRANSPARENT)
		if tourist:
			sh.cyl(Vector3(0, -SHIN * .62, 0), Vector3(0, -SHIN * .9, 0), .044, .038, Color(0.95, 0.94, 0.90), 8)
		var bare := kid or shuka or role == "woman" and i % 2 == 0
		var ft := skin.lightened(0.05) if bare else shoe
		sh.blob(Vector3(0, -SHIN - .002, -.042), Vector3(.041, .040, .092), ft, 8, 5, 0.0)
		sh.box(Vector3(0, -SHIN - .033, -.042), Vector3(.074, .014, .172), ft.darkened(0.25) if not bare else ft)
	_wear(body, role, i, a, b, skin, fem)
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
		for v in k.v.size():
			far.v.append(t * k.v[v])
			far.n.append(k.n[v])
			far.c.append(k.c[v])
		p["mesh"] = k.commit()
		p.erase("k")
	return {"parts": parts, "far": far.commit(), "scale": scl, "kid": kid, "old": old, "role": role, "head": 1.32 if kid else 1.06}


static func _hair(h: MeshKit, role: String, i: int, fem: bool, old: bool, a: Color, b: Color) -> void:
	var hair := HAIR if not old else Color(0.80, 0.78, 0.75)
	var cap := func(c: Color, up: float) -> void:
		h.blob(Vector3(0, 1.650 + up, .018), Vector3(.114, .092, .116), c, 11, 6, 0.0)
	match role:
		"tourist":
			hair = [Color(0.85, 0.66, 0.36), Color(0.36, 0.22, 0.14), Color(0.62, 0.32, 0.16), Color(0.30, 0.22, 0.18), HAIR, Color(0.72, 0.70, 0.68)][i]
			cap.call(hair, 0.0)
			if fem:
				h.blob(Vector3(0, 1.57, .085), Vector3(.085, .11, .055), hair, 8, 5, 0.03)
				if i == 2:
					h.blob(Vector3(0, 1.62, .155), Vector3(.035, .09, .045), hair, 7, 5, 0.03)
			if i % 2 == 0 or i == 5:
				# Safarihut mit breiter Krempe
				var hc := Color(0.84, 0.76, 0.56)
				h.cyl(Vector3(0, 1.672, 0), Vector3(0, 1.684, 0), .215, .200, hc, 14)
				h.cyl(Vector3(0, 1.684, 0), Vector3(0, 1.775, 0), .122, .100, hc.lightened(0.06), 12)
				h.cyl(Vector3(0, 1.686, 0), Vector3(0, 1.706, 0), .125, .122, a.darkened(0.2), 12)
			else:
				h.blob(Vector3(0, 1.678, .006), Vector3(.119, .078, .121), b, 11, 6, 0.0)
				h.box(Vector3(0, 1.672, -.150), Vector3(.135, .012, .110), b.darkened(0.1), Vector3(-.12, 0, 0))
		"ranger", "guide":
			cap.call(hair, -.004)
			h.cyl(Vector3(0, 1.678, 0), Vector3(0, 1.690, 0), .205, .195, Color(0.44, 0.40, 0.24), 14)
			h.cyl(Vector3(0, 1.690, 0), Vector3(0, 1.785, 0), .122, .092, Color(0.48, 0.44, 0.27), 12)
			h.cyl(Vector3(0, 1.692, 0), Vector3(0, 1.712, 0), .125, .122, Color(0.24, 0.17, 0.11), 12)
		"poacher":
			h.blob(Vector3(0, 1.664, .012), Vector3(.118, .086, .120), a.darkened(0.3), 11, 6, 0.0)
			h.box(Vector3(0, 1.672, -.145), Vector3(.14, .012, .10), a.darkened(0.4), Vector3(-.10, 0, 0))
		"woman":
			if i % 2 == 0:
				# Kopftuch mit Knoten
				h.blob(Vector3(0, 1.672, .022), Vector3(.124, .096, .128), b, 11, 6, 0.0)
				h.cyl(Vector3(0, 1.640, .004), Vector3(0, 1.672, -.002), .117, .121, a.lightened(0.12), 12)
				h.blob(Vector3(.0, 1.765, .045), Vector3(.062, .045, .055), b.lightened(0.10), 8, 5, 0.06)
			else:
				cap.call(hair, 0.0)
				if i % 4 == 1:
					h.blob(Vector3(0, 1.755, .055), Vector3(.055, .050, .055), hair, 8, 5, 0.03)
				else:
					h.blob(Vector3(0, 1.665, .020), Vector3(.150, .125, .145), hair, 11, 7, 0.05)
			for sx: float in [-1.0, 1.0]:
				h.ring(Vector3(sx * .112, 1.552, .004), Vector3.RIGHT, .017, .004, Color(0.94, 0.76, 0.28), 9, 4)
		"girl":
			cap.call(hair, -.004)
			for sx: float in [-1.0, 1.0]:
				h.blob(Vector3(sx * .092, 1.715, .030), Vector3(.045, .045, .045), hair, 8, 5, 0.04)
				h.blob(Vector3(sx * .074, 1.692, .022), Vector3(.022, .022, .022), BRIGHT[(i * 2 + 1) % 8], 6, 4, 0.0)
		"boy":
			cap.call(hair, -.010)
		"elder":
			cap.call(hair, -.010)
			h.blob(Vector3(0, 1.510, -.062), Vector3(.052, .050, .048), hair, 8, 5, 0.05)
		_:
			cap.call(hair, -.008)
			if role == "man" and i % 3 == 1:
				h.cyl(Vector3(0, 1.676, 0), Vector3(0, 1.690, 0), .230, .215, Models.THATCH, 14)
				h.cyl(Vector3(0, 1.690, 0), Vector3(0, 1.785, 0), .125, .085, Models.THATCH.lightened(0.05), 11)
			elif role == "mechanic":
				h.blob(Vector3(0, 1.668, .010), Vector3(.119, .082, .121), Color(0.80, 0.28, 0.16), 11, 6, 0.0)
				h.box(Vector3(0, 1.670, -.148), Vector3(.13, .012, .10), Color(0.70, 0.22, 0.12))


static func _wear(k: MeshKit, role: String, i: int, a: Color, b: Color, skin: Color, _fem: bool) -> void:
	match role:
		"woman":
			for r in 3:
				k.ring(Vector3(0, 1.415 - r * .012, -.012 - r * .006), Vector3(0, 1, -.35), .066 + r * .014, .0065, BRIGHT[(i + r * 3) % 8], 14, 4)
			if i == 3 or i == 6:
				# Baby im Tragetuch
				k.blob(Vector3(0, 1.13, .135), Vector3(.125, .150, .095), b, 9, 6, 0.0)
				k.blob(Vector3(.02, 1.305, .150), Vector3(.072, .076, .074), skin, 10, 6, 0.0)
				k.blob(Vector3(.02, 1.330, .162), Vector3(.074, .064, .070), HAIR, 9, 5, 0.0)
				k.box(Vector3(0, 1.17, -.108), Vector3(.30, .05, .012), b, Vector3(0, 0, .35))
		"man", "elder":
			if a == Color(0.80, 0.16, 0.14) or a == Color(0.30, 0.22, 0.58):
				k.box(Vector3(.0, 1.20, -.112), Vector3(.12, .46, .014), a.lightened(0.12), Vector3(-.05, 0, .50))
				k.ring(Vector3(0, 1.41, -.010), Vector3(0, 1, -.35), .076, .010, Color(0.95, 0.90, 0.80), 14, 4)
		"doctor":
			k.ring(Vector3(0, 1.36, -.060), Vector3(0, .55, -1), .062, .006, Models.DARK, 14, 4)
			k.cyl(Vector3(.01, 1.30, -.104), Vector3(.03, 1.18, -.118), .006, .006, Models.DARK, 5)
			k.cyl(Vector3(.03, 1.18, -.114), Vector3(.03, 1.18, -.126), .017, .017, Models.STEEL, 9)
			k.box(Vector3(-.075, 1.25, -.104), Vector3(.045, .014, .006), Color(0.80, 0.16, 0.14))
			k.box(Vector3(-.075, 1.25, -.104), Vector3(.014, .045, .007), Color(0.80, 0.16, 0.14))
		"ranger", "guide":
			k.cyl(Vector3(0, .955, 0), Vector3(0, .985, 0), .150, .150, Color(0.24, 0.16, 0.10), 12)
			for sx: float in [-.075, .075]:
				k.box(Vector3(sx, 1.255, -.104), Vector3(.066, .062, .012), a.darkened(0.14))
			k.box(Vector3(.075, 1.305, -.104), Vector3(.030, .022, .008), Color(0.92, 0.76, 0.30))
		"poacher":
			k.box(Vector3(0, 1.17, -.112), Vector3(.24, .26, .020), a.darkened(0.28))
			for x: float in [-.07, 0.0, .07]:
				k.box(Vector3(x, 1.10, -.126), Vector3(.05, .07, .018), a.darkened(0.12))
		"tourist":
			# Rucksack, Kameragurt
			var bp := BRIGHT[(i * 3 + 2) % 8]
			k.bevel(Vector3(0, 1.18, .165), Vector3(.25, .33, .15), .03, bp)
			k.bevel(Vector3(0, 1.10, .250), Vector3(.18, .15, .05), .015, bp.darkened(0.15))
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(sx * .095, 1.24, -.104), Vector3(.030, .25, .010), bp.darkened(0.2))
				k.box(Vector3(sx * .045, 1.31, -.106), Vector3(.012, .20, .006), Models.DARK, Vector3(0, 0, sx * .42))
		"mechanic":
			k.box(Vector3(0, 1.12, -.140), Vector3(.10, .08, .008), a.lightened(0.15))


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


## Sitzender Oberkörper für Fahrer und Mitfahrer, Sitzfläche im Nullpunkt
static func bust(sd: int, role := "") -> MeshInstance3D:
	var sp := spec(sd, role)
	var k := MeshKit.new()
	var glob := {"": Transform3D(Basis.from_scale(Vector3.ONE * (0.72 if not sp.kid else 0.60)), Vector3(0, -HIP * (0.72 if not sp.kid else 0.60) + 0.02, 0))}
	for p: Dictionary in sp.parts:
		var n: String = p.n
		var r := Vector3.ZERO
		var s := 1.0
		if n.begins_with("Arm"):
			r = Vector3(0.65, 0, 0.10 if n == "Arm1" else -0.10)
		elif n.begins_with("Fore"):
			r = Vector3(0.95, 0, 0)
		elif n == "Head":
			s = 1.06
		var t: Transform3D = glob[p.p] * Transform3D(Basis.from_euler(r).scaled(Vector3.ONE * s), p.at)
		glob[n] = t
		if n.begins_with("Leg") or n.begins_with("Shin") or n == "Skirt":
			continue
		var a := (p.mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		k.c.append_array(a[Mesh.ARRAY_COLOR] as PackedColorArray)
		for i in v.size():
			k.v.append(t * v[i])
			k.n.append((t.basis * nn[i]).normalized())
	return k.instance()
