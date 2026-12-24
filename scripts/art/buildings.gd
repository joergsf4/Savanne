class_name Buildings
extends RefCounted
## Bauteile für Orte und Wegmarken: Strohdächer, Wellblech, Fenster, Türen und Kleinkram.
## Wiederkehrende Teile werden einmal gebaut und danach nur noch kopiert (stamp).

const STRAW := Color(0.74, 0.58, 0.33)
const OLD_STRAW := Color(0.60, 0.47, 0.30)
const LOG := Color(0.48, 0.34, 0.22)
const RUST := Color(0.52, 0.27, 0.15)
const RUBBER := Color(0.20, 0.19, 0.185)
const GLASS := Color(0.20, 0.29, 0.33)
const RED := Color(0.78, 0.22, 0.14)
const HUT_R := 2.3            ## Radius, für den die Hütten gezeichnet sind

static var _parts := {}
static var _glow: StandardMaterial3D


# --- Werkzeug -----------------------------------------------------------------

static func part(name: String) -> MeshKit:
	if not _parts.has(name):
		var k := MeshKit.new()
		_make(k, name)
		_parts[name] = k
	return _parts[name]


## Fertiges Teil an eine Stelle kopieren (gleichmäßige Skalierung)
static func stamp(k: MeshKit, name: String, xf := Transform3D.IDENTITY) -> void:
	var p := part(name)
	var t := k.xf * xf
	k.v.append_array(t * p.v)
	k.n.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * p.n)
	k.c.append_array(p.c)


static func at(x: float, y: float, z: float, yaw := 0.0, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, y, z))


## Glas und Laternen: abends leuchten sie warm, ganz ohne eigene Lichtquelle
static func glow_material() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.roughness = 0.25
		_glow.emission_enabled = true
		_glow.emission = Color(1.0, 0.60, 0.24)
		_glow.emission_energy_multiplier = 0.0
	return _glow


static func light_up(h: float) -> void:
	var dark := 1.0 - smoothstep(5.2, 6.3, h) if h < 12.0 else smoothstep(17.9, 19.0, h)
	# Tief in der Nacht brennt nur noch wenig Licht
	var late := smoothstep(22.0, 23.5, h) if h > 12.0 else 1.0 - smoothstep(4.6, 5.4, h)
	glow_material().emission_energy_multiplier = dark * lerpf(1.0, 0.35, late) * (0.8 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)


static func _straw(rng: RandomNumberGenerator, base: Color) -> Color:
	return base.lerp(OLD_STRAW, rng.randf() * 0.55).lightened(rng.randf() * 0.07)


# --- Dächer -------------------------------------------------------------------

## Rundes Strohdach aus Lagen: je [Radius, Höhe] der Unterkante, von unten nach oben, zuletzt die Spitze
static func round_thatch(k: MeshKit, lay: Array, sides: int, sd: int, col := STRAW) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for l in lay.size() - 1:
		var r0: float = lay[l][0]
		var y0: float = lay[l][1]
		var r1: float = lay[l + 1][0] * 0.90
		var y1: float = float(lay[l + 1][1]) + 0.08
		var top: Array[Vector3] = []
		var a_: Array[Vector3] = []
		var b_: Array[Vector3] = []
		for i in sides:
			var a := TAU * (i + 0.5 * (l % 2)) / sides
			var d := Vector3(cos(a), 0, sin(a))
			var q := r0 * rng.randf_range(0.965, 1.035)
			var y := y0 + rng.randf_range(-0.05, 0.05)
			top.append(d * r1 + Vector3(0, y1, 0))
			a_.append(d * q + Vector3(0, y + 0.10, 0))
			b_.append(d * (q - 0.05) + Vector3(0, y - 0.02, 0))
		var m := Vector3(0, y0 - 0.3, 0)
		for i in sides:
			var j := (i + 1) % sides
			var c := _straw(rng, col)
			k.quad(a_[i], a_[j], top[j], top[i], c, m)
			var o := (a_[i] + a_[j]) * Vector3(1, 0, 1)
			k.quad_n(a_[i], a_[j], b_[j], b_[i], c.darkened(0.20), o)
			# Ausgefranster Rand
			for f in 3:
				var u := (f + rng.randf_range(0.0, 0.4)) / 3.0
				var p := b_[i].lerp(b_[j], u) + Vector3(0, 0.03, 0)
				var e := b_[i].lerp(b_[j], minf(u + rng.randf_range(0.14, 0.26), 1.0)) + Vector3(0, 0.03, 0)
				k.tri_n(p, e, p.lerp(e, rng.randf()) - Vector3(0, rng.randf_range(0.07, 0.17), 0) + o.normalized() * 0.03, c.darkened(0.14), o)
			if l == 0:
				var inn := 0.80
				k.quad_n(b_[i], b_[j], b_[j] * Vector3(inn, 1, inn) + Vector3(0, 0.05, 0), b_[i] * Vector3(inn, 1, inn) + Vector3(0, 0.05, 0), col.darkened(0.62), Vector3.DOWN)


## Strohdach auf einer Schräge: Lagen von unten nach oben, Kanten ausgefranst
static func flat_thatch(k: MeshKit, bl: Vector3, br: Vector3, tl: Vector3, tr: Vector3, rows: int, cols: int, sd: int, col := STRAW) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var out := (br - bl).cross(tl - bl).normalized()
	if out.y < 0.0:
		out = -out
	for r in rows:
		var t0 := float(r) / rows
		var t1 := minf((r + 1.25) / rows, 1.0)
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for i in cols + 1:
			var u := float(i) / cols
			lo.append(bl.lerp(br, u).lerp(tl.lerp(tr, u), t0 + rng.randf_range(-0.018, 0.018)) + out * 0.13)
			hi.append(bl.lerp(br, u).lerp(tl.lerp(tr, u), t1) + out * 0.03)
		for i in cols:
			var c := _straw(rng, col)
			k.quad_n(lo[i], lo[i + 1], hi[i + 1], hi[i], c, out)
			var dn := (bl - tl).normalized()
			var q0 := lo[i] - out * 0.12
			var q1 := lo[i + 1] - out * 0.12
			k.quad_n(lo[i], lo[i + 1], q1, q0, c.darkened(0.30), dn)
			var u := rng.randf_range(0.1, 0.6)
			k.tri_n(lo[i].lerp(lo[i + 1], u) - out * 0.05, lo[i].lerp(lo[i + 1], u + 0.35) - out * 0.05, lo[i].lerp(lo[i + 1], u + 0.15) + dn * rng.randf_range(0.10, 0.2) - out * 0.08, c.darkened(0.12), (out + dn).normalized())


## Wellblech zwischen vier Ecken, mit Rostfahnen zur Unterkante hin
static func tin(k: MeshKit, bl: Vector3, br: Vector3, tl: Vector3, tr: Vector3, col: Color, rust: float, sd: int, pitch := 0.32, rows := 3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var out := (br - bl).cross(tl - bl).normalized()
	if out.y < 0.0:
		out = -out
	var n := maxi(int(bl.distance_to(br) / pitch) * 2, 2)
	var pts: Array = []
	for r in rows + 1:
		var row: Array[Vector3] = []
		for i in n + 1:
			var u := float(i) / n
			row.append(bl.lerp(br, u).lerp(tl.lerp(tr, u), float(r) / rows) + out * (0.02 + 0.045 * (i % 2)))
		pts.append(row)
	var sheet := col
	for i in n:
		if i % 8 == 0:
			sheet = col.lerp(RUST, rng.randf() * rust * 0.45).lightened(rng.randf() * 0.10)
		for r in rows:
			var w := clampf(rng.randf_range(-0.5, 0.75) + 0.35 * (1.0 - float(r) / rows), 0.0, 1.0) * rust
			k.quad_n(pts[r][i], pts[r][i + 1], pts[r + 1][i + 1], pts[r + 1][i], sheet.lerp(RUST, w), out)


## Die beiden Dachflächen eines Hauses, passend zum Grunddach aus Settlement._house
static func _slopes(size: Vector3) -> Array:
	var bx := size.x * 0.5 + 0.5
	var bz := size.z * 0.5 + 0.7
	var tx := size.x * 0.5 + 0.3
	var o: Array = []
	for s: float in [-1.0, 1.0]:
		o.append([Vector3(-bx * s, size.y, bz * s), Vector3(bx * s, size.y, bz * s), Vector3(-tx * s, size.y + 1.1, 0.15 * s), Vector3(tx * s, size.y + 1.1, 0.15 * s)])
	return o


static func tin_roof(k: MeshKit, size: Vector3, col: Color, rust: float, sd: int) -> void:
	for q: Array in _slopes(size):
		tin(k, q[0], q[1], q[2], q[3], col, rust, sd, 0.34)
	k.box(Vector3(0, size.y + 1.15, 0), Vector3(size.x + 0.7, 0.07, 0.42), col.darkened(0.18))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_beam(k, Vector3(sx * (size.x * 0.5 + 0.50), size.y + 0.02, sz * (size.z * 0.5 + 0.7)), Vector3(sx * (size.x * 0.5 + 0.32), size.y + 1.12, sz * 0.1), 0.07, Color(0.86, 0.80, 0.68))
	# Sparrenköpfe und Schatten unter der Traufe
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(0, size.y - 0.16, sz * (size.z * 0.5 + 0.012)), Vector3(size.x, 0.32, 0.02), Color(0.40, 0.33, 0.27))
		var n := int(size.x / 1.1)
		for i in n + 1:
			k.box(Vector3(lerpf(-size.x * 0.5, size.x * 0.5, float(i) / n), size.y - 0.07, sz * (size.z * 0.5 + 0.34)), Vector3(0.09, 0.12, 0.66), LOG)


static func _beam(k: MeshKit, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	k.cyl(a, b, w, w, col, 4)


# --- Fenster, Türen, Schilder ---------------------------------------------------

## Lokales Bauteil: der Ursprung liegt in der Wand, außen ist -Z
static func _in(k: MeshKit, xf: Transform3D) -> Transform3D:
	var was := k.xf
	k.xf = was * xf
	return was


static func window(k: MeshKit, g: MeshKit, xf: Transform3D, w: float, h: float, frame: Color, shutter := Color.TRANSPARENT) -> void:
	var a := _in(k, xf)
	var b := _in(g, xf)
	g.box(Vector3(0, 0, -0.035), Vector3(w, h, 0.03), GLASS)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * (w * 0.5 + 0.04), 0, -0.05), Vector3(0.09, h + 0.16, 0.12), frame)
		k.box(Vector3(0, s * (h * 0.5 + 0.04), -0.05), Vector3(w, 0.09, 0.12), frame)
		if shutter.a > 0.0:
			var x := s * (w * 0.75 + 0.12)
			k.box(Vector3(x, 0, -0.06), Vector3(w * 0.5, h + 0.10, 0.04), shutter, Vector3(0, s * 0.16, 0))
			for i in 4:
				k.box(Vector3(x, h * (-0.36 + 0.24 * i), -0.10), Vector3(w * 0.38, h * 0.10, 0.03), shutter.darkened(0.16), Vector3(0, s * 0.16, 0))
	k.box(Vector3(0, 0, -0.06), Vector3(0.045, h, 0.04), frame)
	k.box(Vector3(0, h * 0.12, -0.06), Vector3(w, 0.045, 0.04), frame)
	k.box(Vector3(0, -h * 0.5 - 0.10, -0.10), Vector3(w + 0.26, 0.06, 0.24), frame.darkened(0.12))
	k.xf = a
	g.xf = b


static func door(k: MeshKit, xf: Transform3D, w: float, h: float, col: Color, frame: Color, planks := 5) -> void:
	var a := _in(k, xf)
	for i in planks:
		var x := (i - (planks - 1) * 0.5) * w / planks
		k.box(Vector3(x, h * 0.5, -0.075), Vector3(w / planks * 0.92, h, 0.04), col.darkened(0.05 * ((i * 3) % 4)))
	for y: float in [0.22, 0.78]:
		k.box(Vector3(0, h * y, -0.105), Vector3(w * 0.94, 0.11, 0.03), col.darkened(0.22))
	k.box(Vector3(w * 0.36, h * 0.5, -0.12), Vector3(0.05, 0.13, 0.05), Color(0.75, 0.66, 0.42))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * (w * 0.5 + 0.06), h * 0.5 + 0.03, -0.07), Vector3(0.12, h + 0.10, 0.17), frame)
	k.box(Vector3(0, h + 0.07, -0.08), Vector3(w + 0.34, 0.14, 0.20), frame)
	k.box(Vector3(0, 0.02, -0.18), Vector3(w + 0.4, 0.10, 0.36), Color(0.62, 0.55, 0.47))
	k.xf = a


## Sockel, Eckpfosten und Farbstreifen rund um ein Haus
static func dress(k: MeshKit, size: Vector3, low: Color, band: Color, corner: Color) -> void:
	k.box(Vector3(0, 0.12, 0), Vector3(size.x + 0.16, 0.44, size.z + 0.16), low)
	k.box(Vector3(0, 0.66, 0), Vector3(size.x + 0.03, 0.64, size.z + 0.03), band)
	k.box(Vector3(0, 1.01, 0), Vector3(size.x + 0.05, 0.05, size.z + 0.05), band.darkened(0.25))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(sx * size.x * 0.5, size.y * 0.5, sz * size.z * 0.5), Vector3(0.24, size.y, 0.24), corner)


static func cross(k: MeshKit, p: Vector3, s: float, col: Color, z := 0.02) -> void:
	k.box(p, Vector3(s, s * 0.32, z), col)
	k.box(p, Vector3(s * 0.32, s, z * 1.1), col)


# --- Wiederkehrende Teile ---------------------------------------------------------

static func _make(k: MeshKit, name: String) -> void:
	if name.begins_with("hut"):
		_hut(k, name.substr(3).to_int())
		return
	if name.begins_with("barrel"):
		_barrel(k, [RED, Color(0.24, 0.40, 0.46), Color(0.80, 0.58, 0.20)][name.substr(6).to_int()])
		return
	var clay := Color(0.62, 0.35, 0.22)
	match name:
		"jug":
			for q: Array in [[0.0, 0.10, 0.12, 0.21], [0.12, 0.26, 0.21, 0.19], [0.26, 0.36, 0.19, 0.08], [0.36, 0.43, 0.08, 0.11]]:
				k.cyl(Vector3(0, q[0], 0), Vector3(0, q[1] if q[0] > 0.0 else 0.13, 0), q[2], q[3], clay if q[0] != 0.12 else clay.lightened(0.10), 8, clay.darkened(0.5))
		"jugs":
			stamp(k, "jug")
			stamp(k, "jug", at(0.40, 0, 0.10, 1.0, 0.78))
			stamp(k, "jug", at(0.14, 0, 0.38, 2.0, 0.62))
		"basket":
			var st := Color(0.72, 0.53, 0.30)
			k.cyl(Vector3(0, 0, 0), Vector3(0, 0.12, 0), 0.17, 0.22, st, 9)
			k.cyl(Vector3(0, 0.12, 0), Vector3(0, 0.18, 0), 0.23, 0.24, Color(0.58, 0.22, 0.16), 9)
			k.cyl(Vector3(0, 0.18, 0), Vector3(0, 0.28, 0), 0.24, 0.26, st, 9, st.darkened(0.55))
			for i in 6:
				k.blob(Vector3(cos(i * 2.4) * 0.12, 0.29 + 0.02 * (i % 2), sin(i * 2.4) * 0.12), Vector3.ONE * 0.075, [Color(0.93, 0.60, 0.18), Color(0.80, 0.70, 0.36)][i % 2], 5, 3, 0.05, i)
		"stool":
			k.cyl(Vector3(0, 0.30, 0), Vector3(0, 0.37, 0), 0.19, 0.20, LOG.lightened(0.12), 9)
			for i in 3:
				var d := Vector3(cos(i * 2.1), 0, sin(i * 2.1))
				k.cyl(d * 0.17, d * 0.10 + Vector3(0, 0.31, 0), 0.028, 0.034, LOG, 4)
		"wood":
			# Brennholz, zwischen Pflöcken gestapelt
			for x: float in [-0.62, 0.62]:
				k.cyl(Vector3(x, -0.1, 0), Vector3(x, 0.72, 0), 0.035, 0.03, LOG, 5)
			for r in 4:
				for i in 6 - r % 2:
					var x := -0.48 + 0.19 * i + 0.095 * (r % 2)
					var dz := 0.05 * ((i * 3 + r) % 3 - 1)
					k.cyl(Vector3(x, 0.09 + r * 0.155, -0.34 + dz), Vector3(x, 0.09 + r * 0.155, 0.34 + dz), 0.085, 0.078, LOG.lightened(0.05 * ((i + r) % 3)), 6, Color(0.76, 0.60, 0.40))
		"granary":
			_granary(k)
		"coop":
			_coop(k)
		"fence":
			_fence(k)
		"rack":
			# Trockengestell mit Maiskolben
			for x: float in [-0.85, 0.85]:
				k.cyl(Vector3(x, -0.15, -0.28), Vector3(x, 1.65, 0.05), 0.035, 0.03, LOG, 5)
				k.cyl(Vector3(x, -0.15, 0.32), Vector3(x, 1.65, -0.05), 0.035, 0.03, LOG.lightened(0.05), 5)
			for y: float in [1.55, 1.05]:
				k.cyl(Vector3(-1.0, y, 0), Vector3(1.0, y, 0), 0.025, 0.022, LOG.lightened(0.10), 5)
				for i in 9:
					k.cyl(Vector3(-0.80 + i * 0.20, y - 0.02, 0.0), Vector3(-0.80 + i * 0.20 + 0.02 * (i % 2), y - 0.27 - 0.03 * (i % 3), 0.0), 0.045, 0.025, [Color(0.92, 0.70, 0.22), Color(0.86, 0.60, 0.20), Color(0.72, 0.34, 0.18)][i % 3], 5)
		"bench":
			k.box(Vector3(0, 0.44, 0), Vector3(1.7, 0.06, 0.38), LOG.lightened(0.14))
			k.box(Vector3(0, 0.76, 0.20), Vector3(1.7, 0.18, 0.04), LOG.lightened(0.10), Vector3(0.12, 0, 0))
			for x: float in [-0.70, 0.70]:
				k.box(Vector3(x, 0.20, 0), Vector3(0.08, 0.46, 0.34), LOG)
				k.box(Vector3(x, 0.60, 0.18), Vector3(0.07, 0.44, 0.05), LOG)
		"tyres":
			for j in 4:
				tyre(k, Vector3(0.03 * (j % 2), j * 0.25 + 0.125, 0.04 * ((j * 2) % 3 - 1)), Vector3.UP, 0.42, 0.24)
		"tyre":
			tyre(k, Vector3(0, 0.40, 0), Vector3(0, 0.22, 1).normalized(), 0.42, 0.24)
		"crate":
			crate(k, Vector3(0.62, 0.46, 0.46), LOG.lightened(0.20))
		"medcross":
			k.box(Vector3.ZERO, Vector3(0.28, 0.02, 0.09), Color(0.15, 0.55, 0.35))
			k.box(Vector3.ZERO, Vector3(0.09, 0.022, 0.28), Color(0.15, 0.55, 0.35))
		"sacks":
			for i in 5:
				k.blob(Vector3(-0.36 + 0.36 * (i % 3) + 0.18 * (i / 3), 0.14 + 0.24 * (i / 3), 0.04 * (i % 2)), Vector3(0.24, 0.155, 0.34), Color(0.80, 0.70, 0.52).darkened(0.05 * (i % 3)), 7, 4, 0.06, i)
				k.box(Vector3(-0.36 + 0.36 * (i % 3) + 0.18 * (i / 3), 0.16 + 0.24 * (i / 3), -0.34 + 0.04 * (i % 2)), Vector3(0.12, 0.06, 0.08), Color(0.62, 0.50, 0.34))
		"gas":
			# Gasflaschen im Gitterkorb
			for i in 6:
				var p := Vector3(-0.36 + 0.36 * (i % 3), 0.05, -0.16 + 0.32 * (i / 3))
				var c: Color = [Color(0.20, 0.42, 0.62), Color(0.80, 0.34, 0.16)][i % 2]
				k.cyl(p, p + Vector3(0, 0.62, 0), 0.14, 0.14, c, 7)
				k.cyl(p + Vector3(0, 0.62, 0), p + Vector3(0, 0.72, 0), 0.14, 0.06, c.lightened(0.08), 7)
				k.cyl(p + Vector3(0, 0.72, 0), p + Vector3(0, 0.82, 0), 0.07, 0.07, Models.STEEL, 6)
			for y: float in [0.05, 0.48, 0.95]:
				for z: float in [-0.36, 0.36]:
					k.box(Vector3(0, y, z), Vector3(1.20, 0.035, 0.035), Models.CREAM)
				for x: float in [-0.60, 0.60]:
					k.box(Vector3(x, y, 0), Vector3(0.035, 0.035, 0.72), Models.CREAM)
			for x: float in [-0.60, -0.20, 0.20, 0.60]:
				for z: float in [-0.36, 0.36]:
					k.box(Vector3(x, 0.50, z), Vector3(0.03, 0.95, 0.03), Models.CREAM)
		"tank":
			_water_tank(k)
		"flag":
			_flag(k)
		"cart":
			_cart(k)
		"bike":
			_bike(k)
		"oven":
			# Lehmofen
			k.cyl(Vector3(0, -0.1, 0), Vector3(0, 0.28, 0), 0.78, 0.72, clay.lightened(0.06), 9)
			k.blob(Vector3(0, 0.30, 0), Vector3(0.62, 0.62, 0.62), clay.lightened(0.16), 9, 6, 0.04, 4)
			k.box(Vector3(0, 0.45, -0.57), Vector3(0.36, 0.34, 0.12), Color(0.12, 0.09, 0.08))
			k.box(Vector3(0, 0.27, -0.66), Vector3(0.52, 0.06, 0.22), Color(0.58, 0.52, 0.46))
			k.cyl(Vector3(0.12, 0.80, 0.18), Vector3(0.12, 1.12, 0.18), 0.09, 0.08, clay, 6, Color(0.12, 0.09, 0.08))
		"skull":
			skull(k)
		"sign_animals":
			_animal_sign(k)
		"map":
			_map_board(k)
		"trough":
			_trough(k)
		"wreck":
			_wreck(k)
		"trailer":
			_old_trailer(k)
		"bones":
			_bones(k)
		"cairn":
			for i in 7:
				var a := i * 2.3
				var w := 0.34 - 0.035 * i
				var y := 0.06 + 0.155 * i
				Stones.chunk(k, Vector3(cos(a) * 0.05, y, sin(a) * 0.05), Vector3(w, 0.115, w * 0.86), Stones.STONE.lerp(Color(0.55, 0.50, 0.46), 0.5 * (i % 2)), 300 + i, 6, 3, 4)
			for i in 5:
				var a := i * 1.26
				Stones.chunk(k, Vector3(cos(a) * 0.46, 0.03, sin(a) * 0.46), Vector3(0.17, 0.13, 0.15), Stones.STONE, 320 + i, 5, 3, 4)
		"ford":
			# Furtpfosten mit Pegelstrichen
			k.cyl(Vector3(0, -0.5, 0), Vector3(0, 1.5, 0), 0.085, 0.075, Color(0.90, 0.87, 0.78), 6)
			for i in 3:
				k.cyl(Vector3(0, 0.45 + i * 0.36, 0), Vector3(0, 0.61 + i * 0.36, 0), 0.092, 0.090, RED if i == 2 else Color(0.22, 0.20, 0.19), 6)
			for i in 3:
				Stones.chunk(k, Vector3(cos(i * 2.2) * 0.26, 0.02, sin(i * 2.2) * 0.26), Vector3(0.20, 0.15, 0.18), Stones.STONE, 340 + i, 5, 3, 4)
		"oldfence":
			# Alter Weidezaun: schiefe Pfosten, gerissener Draht, 9 m entlang X
			for i in 5:
				var x := -4.4 + i * 2.2
				var l := 0.14 * sin(i * 2.9)
				if i == 3:
					k.cyl(Vector3(x, 0.05, 0.1), Vector3(x + 1.2, 0.12, 0.5), 0.06, 0.05, Color(0.50, 0.43, 0.36), 5)
					continue
				k.cyl(Vector3(x, -0.25, 0), Vector3(x + l, 1.15 + 0.1 * (i % 2), l * 0.8), 0.07, 0.055, Color(0.52, 0.45, 0.38).darkened(0.06 * (i % 3)), 6)
			for y: float in [0.45, 0.80, 1.08]:
				k.cyl(Vector3(-4.4, y, 0), Vector3(-2.2 + 0.05, y - 0.04, 0.05), 0.010, 0.010, RUST, 3)
				k.cyl(Vector3(-2.15, y - 0.04, 0.05), Vector3(0.0, y - 0.09, -0.06), 0.010, 0.010, RUST, 3)
				k.cyl(Vector3(0.0, y - 0.09, -0.06), Vector3(1.5, 0.05, 0.4 - y * 0.3), 0.010, 0.010, RUST, 3)
		"flowers":
			k.box(Vector3(0, 0.16, 0), Vector3(1.1, 0.32, 0.34), Color(0.70, 0.40, 0.26))
			for i in 9:
				var p := Vector3(-0.46 + i * 0.115, 0.42 + 0.05 * (i % 3), 0.06 * (i % 2) - 0.03)
				k.blob(p - Vector3(0, 0.08, 0), Vector3(0.11, 0.09, 0.11), Color(0.32, 0.50, 0.22), 5, 3, 0.1, i)
				k.blob(p + Vector3(0, 0.02, 0), Vector3.ONE * 0.05, [Color(0.90, 0.32, 0.30), Color(0.96, 0.76, 0.26), Color(0.92, 0.52, 0.66)][i % 3], 5, 3, 0.0)


static func tyre(k: MeshKit, c: Vector3, ax: Vector3, r: float, w: float, rim := Color(0.62, 0.58, 0.50)) -> void:
	var h := ax * w * 0.5
	k.cyl(c - h, c - h * 0.45, r * 0.80, r, RUBBER.lightened(0.05), 11)
	k.cyl(c - h * 0.45, c + h * 0.45, r, r, RUBBER, 11)
	k.cyl(c + h * 0.45, c + h, r, r * 0.80, RUBBER.lightened(0.05), 11, RUBBER.darkened(0.35))
	k.cyl(c - h * 1.02, c + h * 1.02, r * 0.50, r * 0.50, rim, 8)


static func _barrel(k: MeshKit, c: Color) -> void:
	k.cyl(Vector3(0, -0.08, 0), Vector3(0, 0.88, 0), 0.29, 0.29, c, 10, c.darkened(0.25))
	for y: float in [0.02, 0.29, 0.58, 0.86]:
		k.cyl(Vector3(0, y, 0), Vector3(0, y + 0.045, 0), 0.31, 0.31, c.lightened(0.10), 10, c.darkened(0.1))
	k.cyl(Vector3(0.14, 0.90, 0), Vector3(0.14, 0.93, 0), 0.045, 0.045, Models.STEEL, 6)
	for i in 3:
		var a := 0.8 + i * 2.0
		var d := Vector3(cos(a), 0, sin(a))
		k.box(d * 0.285 + Vector3(0, 0.12 + 0.28 * (i % 2), 0), Vector3(0.02, 0.18, 0.14), RUST, Vector3(0, -a, 0))


## Holzkiste aus Latten mit Eckleisten
static func crate(k: MeshKit, s: Vector3, col: Color, o := Vector3.ZERO) -> void:
	k.box(o + Vector3(0, s.y * 0.5, 0), s * 0.94, col.darkened(0.45))
	for i in 3:
		var y := s.y * (0.17 + 0.33 * i)
		for sz: float in [-1.0, 1.0]:
			k.box(o + Vector3(0, y, sz * s.z * 0.48), Vector3(s.x, s.y * 0.27, 0.025), col.darkened(0.05 * i))
			k.box(o + Vector3(sz * s.x * 0.48, y, 0), Vector3(0.025, s.y * 0.27, s.z), col.darkened(0.04 * (2 - i)))
		k.box(o + Vector3((i - 1) * s.x * 0.33, s.y * 0.985, 0), Vector3(s.x * 0.29, 0.03, s.z), col.lightened(0.05 * i))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(o + Vector3(sx * s.x * 0.44, s.y * 0.5, sz * s.z * 0.515), Vector3(s.x * 0.10, s.y, 0.025), col.darkened(0.22))


## Punkt auf der vieleckigen Hüttenwand; die Mitte einer Fläche zeigt nach -Z
static func _wp(a: float, y: float, off := 0.0, n := 14) -> Vector3:
	var seg := TAU / n
	var l := fposmod(a + PI * 0.5 + seg * 0.5, seg) - seg * 0.5
	var r := HUT_R * cos(seg * 0.5) / cos(l) * (1.0 - 0.012 * y) + off
	return Vector3(cos(a) * r, y, sin(a) * r)


static func _hut(k: MeshKit, i: int) -> void:
	k.jitter = 0.04
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + i
	var wall := hut_wall(i)
	var paint: Color = (Models.CLOTHS[i % 6] as Color).lerp(wall, 0.18)
	var white := Color(0.92, 0.87, 0.76)
	var n := 14
	var seg := TAU / n
	# Wand: unten vom Regen dunkel, oben im Schatten des Dachs
	for s in n:
		var a := -PI * 0.5 + (s - 0.5) * seg
		var b := a + seg
		var ys: Array[float] = [-0.25, 0.42, 1.05, 1.66, 2.02]
		for q in 4:
			var c: Color = [wall.darkened(0.16), wall, wall.lightened(0.03), wall.darkened(0.34)][q]
			var y0a := ys[q] + (0.10 * sin(s * 2.3 + i) if q == 1 else 0.0)
			var y0b := ys[q] + (0.10 * sin((s + 1) * 2.3 + i) if q == 1 else 0.0)
			var y1a := ys[q + 1] + (0.10 * sin(s * 2.3 + i) if q == 0 else 0.0)
			var y1b := ys[q + 1] + (0.10 * sin((s + 1) * 2.3 + i) if q == 0 else 0.0)
			k.quad(_wp(a + 0.0001, y0a), _wp(b - 0.0001, y0b), _wp(b - 0.0001, y1b), _wp(a + 0.0001, y1a), c, Vector3(0, y0a, 0))
		# Sockel aus Stampflehm
		var o0 := 0.13 + 0.04 * sin(s * 1.7)
		var o1 := 0.13 + 0.04 * sin(((s + 1) % n) * 1.7)
		var pa := _wp(a + 0.0001, 0.20, o0)
		var pb := _wp(b - 0.0001, 0.20, o1)
		k.quad(Vector3(pa.x * 1.03, -0.2, pa.z * 1.03), Vector3(pb.x * 1.03, -0.2, pb.z * 1.03), pb, pa, wall.darkened(0.30), Vector3.ZERO)
		k.quad_n(pa, pb, _wp(b - 0.0001, 0.27), _wp(a + 0.0001, 0.27), wall.darkened(0.20), Vector3.UP)
	# Gemaltes Muster, die Tür bleibt frei
	var kind := (i * 5 + i / 6) % 4
	for h in n * 2:
		var a := -PI * 0.5 + h * seg * 0.5
		var b := a + seg * 0.5
		if absf(wrapf(a + seg * 0.25 + PI * 0.5, -PI, PI)) < 0.36:
			continue
		var m := (a + b) * 0.5
		var ff := 0.014
		var c2 := white if h % 2 == 0 else paint
		match kind:
			0:
				k.quad(_wp(a + 0.001, 0.62, ff), _wp(b - 0.001, 0.62, ff), _wp(b - 0.001, 0.70, ff), _wp(a + 0.001, 0.70, ff), paint, Vector3.ZERO)
				k.tri(_wp(a + 0.001, 0.72, ff), _wp(b - 0.001, 0.72, ff), _wp(m, 1.00, ff), paint, Vector3.ZERO)
				k.tri(_wp(a + 0.001, 1.06, ff), _wp(b - 0.001, 1.06, ff), _wp(a + 0.001, 0.80, ff), white, Vector3.ZERO)
			1:
				k.quad(_wp(m, 0.60, ff), _wp(b - 0.002, 0.86, ff), _wp(m, 1.12, ff), _wp(a + 0.002, 0.86, ff), c2, Vector3.ZERO)
				k.quad(_wp(m, 0.76, ff * 1.8), _wp(lerpf(m, b, 0.36), 0.86, ff * 1.8), _wp(m, 0.96, ff * 1.8), _wp(lerpf(m, a, 0.36), 0.86, ff * 1.8), wall.darkened(0.45), Vector3.ZERO)
			2:
				for t in 3:
					var y := 0.58 + t * 0.17
					var u := lerpf(a, b, 0.04)
					var w := lerpf(a, b, 0.96 if (h + t) % 2 == 0 else 0.5)
					k.quad(_wp(u, y, ff), _wp(w, y, ff), _wp(w, y + 0.12, ff), _wp(u, y + 0.12, ff), [paint, white, paint.darkened(0.35)][t], Vector3.ZERO)
			_:
				k.quad(_wp(a + 0.001, 0.56, ff), _wp(b - 0.001, 0.56, ff), _wp(b - 0.001, 0.64, ff), _wp(a + 0.001, 0.64, ff), paint, Vector3.ZERO)
				k.quad(_wp(a + 0.001, 1.10, ff), _wp(b - 0.001, 1.10, ff), _wp(b - 0.001, 1.18, ff), _wp(a + 0.001, 1.18, ff), paint, Vector3.ZERO)
				k.quad(_wp(m, 0.74, ff), _wp(lerpf(m, b, 0.55), 0.87, ff), _wp(m, 1.0, ff), _wp(lerpf(m, a, 0.55), 0.87, ff), white, Vector3.ZERO)
	# Sichtbare Pfosten und Sparren
	for s in 7:
		var a := -PI * 0.5 + (s + 0.5) * TAU / 7.0
		if i % 2 == 0:
			var p := _wp(a, 0.0, 0.015)
			k.cyl(p - Vector3(0, 0.1, 0), p + Vector3(0, 2.0, 0), 0.075, 0.06, LOG.lightened(0.05 * (s % 3)), 5)
	for s in 14:
		var a := -PI * 0.5 + (s + 0.5) * seg
		k.cyl(_wp(a, 1.95, -0.1), _wp(a, 1.86, 0.62 + 0.10 * (s % 2)), 0.04, 0.035, LOG, 4)
	# Fenster mit Holzrahmen und Klappe
	for sx: float in [-1.0, 1.0]:
		if (i + int(sx > 0.0)) % 3 == 2:
			continue
		var was := _in(k, hut_window(sx))
		for t: float in [-1.0, 1.0]:
			k.box(Vector3(t * 0.25, 0, -0.03), Vector3(0.07, 0.56, 0.12), LOG)
			k.box(Vector3(0, t * 0.25, -0.03), Vector3(0.56, 0.07, 0.12), LOG)
		k.box(Vector3(0, 0, -0.05), Vector3(0.04, 0.44, 0.03), LOG.lightened(0.1))
		k.box(Vector3(0.48, 0, -0.10), Vector3(0.40, 0.48, 0.035), paint.darkened(0.15), Vector3(0, 0.35, 0))
		k.xf = was
	_hut_door(k, i, wall, paint)
	var tone := STRAW.lerp(OLD_STRAW, 0.12 * (i % 5)).lightened(0.05 * (i % 3))
	round_thatch(k, [[3.24, 1.86], [2.62, 2.46], [1.92, 3.02], [1.12, 3.56], [0.12, 4.12]], 18, 40 + i, tone)
	# Gebundene Spitze
	k.cyl(Vector3(0, 3.95, 0), Vector3(0, 4.26, 0), 0.26, 0.13, tone.darkened(0.12), 7)
	k.cyl(Vector3(0, 4.22, 0), Vector3(0, 4.30, 0), 0.155, 0.155, LOG, 7)
	match i % 3:
		0:
			k.cyl(Vector3(0, 4.28, 0), Vector3(0, 4.62, 0), 0.10, 0.22, tone, 7)
		1:
			k.cyl(Vector3(0, 4.28, 0), Vector3(0, 4.58, 0), 0.20, 0.02, tone, 7)
		_:
			stamp(k, "jug", at(0, 4.24, 0, 0.0, 0.8))


static func hut_wall(i: int) -> Color:
	return Models.CLAY.lerp(Models.CREAM, 0.10 if i < 6 else 0.42)


static func hut_window(sx: float) -> Transform3D:
	var a := -PI * 0.5 + sx * TAU * 3.0 / 14.0
	return Transform3D(Basis(Vector3.UP, -a - PI * 0.5), _wp(a, 1.38))


static func _hut_door(k: MeshKit, i: int, wall: Color, paint: Color) -> void:
	var z := -HUT_R * cos(PI / 14.0) * 0.99
	var dark := Color(0.10, 0.075, 0.06)
	k.box(Vector3(0, 0.93, z), Vector3(0.90, 1.86, 0.10), dark)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.52, 0.93, z - 0.09), Vector3(0.14, 2.0, 0.26), LOG.lightened(0.08))
		k.box(Vector3(sx * 0.68, 0.98, z - 0.02), Vector3(0.18, 1.96, 0.10), wall.lerp(Color(0.92, 0.87, 0.76), 0.6))
	k.box(Vector3(0, 1.90, z - 0.10), Vector3(1.36, 0.14, 0.28), LOG.lightened(0.14))
	k.box(Vector3(0, 0.03, z - 0.24), Vector3(1.24, 0.14, 0.44), Color(0.56, 0.48, 0.41))
	match i % 3:
		0:
			# Brettertür
			for q in 5:
				k.box(Vector3(-0.36 + q * 0.18, 0.92, z - 0.09), Vector3(0.148, 1.78, 0.04), LOG.lightened(0.10 + 0.05 * (q % 3)))
			for y: float in [0.45, 1.40]:
				k.box(Vector3(0, y, z - 0.12), Vector3(0.84, 0.10, 0.03), LOG.darkened(0.15))
		1:
			# Tuch mit Falten, zur Seite gerafft
			for q in 6:
				var x := -0.42 + q * 0.105
				var c := paint if q % 3 != 1 else paint.lightened(0.18)
				k.hexa([Vector3(x, 0.20 + 0.03 * (q % 2), z - 0.07 - 0.05 * (q % 2)), Vector3(x + 0.105, 0.20 + 0.03 * (q % 2), z - 0.12 + 0.05 * (q % 2)), Vector3(x + 0.105, 0.20, z - 0.055), Vector3(x, 0.20, z - 0.055), Vector3(x * 1.08, 1.82, z - 0.08), Vector3(x + 0.115, 1.82, z - 0.08), Vector3(x + 0.115, 1.82, z - 0.055), Vector3(x * 1.08, 1.82, z - 0.055)] as Array[Vector3], c)
			k.cyl(Vector3(-0.5, 1.80, z - 0.10), Vector3(0.5, 1.80, z - 0.10), 0.025, 0.025, LOG, 5)
		_:
			# Halb offene Tür aus Rohr
			var was := _in(k, Transform3D(Basis(Vector3.UP, 0.75), Vector3(-0.45, 0, z - 0.14)))
			for q in 6:
				k.cyl(Vector3(0.07 + q * 0.135, 0.12, 0), Vector3(0.07 + q * 0.135, 1.74, 0), 0.06, 0.055, Color(0.68, 0.55, 0.32).darkened(0.06 * (q % 3)), 5)
			for y: float in [0.5, 1.35]:
				k.box(Vector3(0.41, y, -0.05), Vector3(0.82, 0.07, 0.05), LOG)
			k.xf = was


static func _granary(k: MeshKit) -> void:
	k.jitter = 0.06
	var weave := Color(0.70, 0.54, 0.33)
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.72
		k.cyl(p - Vector3(0, 0.2, 0), p + Vector3(0, 0.75, 0), 0.06, 0.05, LOG, 5)
		k.cyl(p + Vector3(0, 0.50, 0), p + Vector3(0, 0.54, 0), 0.15, 0.13, Color(0.58, 0.50, 0.42), 6)
	k.cyl(Vector3(0, 0.74, 0), Vector3(0, 0.84, 0), 0.98, 0.98, LOG.lightened(0.10), 10)
	for r in 5:
		var y := 0.84 + r * 0.24
		k.cyl(Vector3(0, y, 0), Vector3(0, y + 0.24, 0), 0.84 + 0.03 * r, 0.87 + 0.03 * r, weave.darkened(0.10 * (r % 2)), 10)
	round_thatch(k, [[1.35, 1.92], [0.92, 2.34], [0.10, 2.92]], 12, 77)
	k.box(Vector3(0, 1.62, -0.90), Vector3(0.40, 0.42, 0.10), LOG.darkened(0.25))
	# Leiter
	for sx: float in [-0.17, 0.17]:
		k.cyl(Vector3(sx, 0, -1.55), Vector3(sx, 1.45, -0.98), 0.028, 0.025, LOG.lightened(0.12), 4)
	for i in 5:
		var t := (i + 0.7) / 5.4
		k.cyl(Vector3(-0.19, 1.45 * t, lerpf(-1.55, -0.98, t)), Vector3(0.19, 1.45 * t, lerpf(-1.55, -0.98, t)), 0.02, 0.02, LOG, 4)


static func _coop(k: MeshKit) -> void:
	for sx: float in [-0.55, 0.55]:
		for sz: float in [-0.32, 0.32]:
			k.box(Vector3(sx, 0.35, sz), Vector3(0.07, 0.9, 0.07), LOG)
	k.box(Vector3(0, 0.36, 0), Vector3(1.2, 0.06, 0.74), LOG.lightened(0.08))
	k.box(Vector3(0, 0.66, 0.02), Vector3(1.06, 0.54, 0.58), Color(0.16, 0.12, 0.09))
	for i in 9:
		var x := -0.54 + i * 0.135
		for sz: float in [-0.34, 0.34]:
			k.box(Vector3(x, 0.66, sz), Vector3(0.05, 0.58, 0.03), LOG.lightened(0.16 if i % 2 == 0 else 0.06))
	for sx: float in [-0.58, 0.58]:
		for i in 4:
			k.box(Vector3(sx, 0.66, -0.24 + i * 0.16), Vector3(0.03, 0.58, 0.06), LOG.lightened(0.10))
	flat_thatch(k, Vector3(-0.78, 0.90, -0.58), Vector3(0.78, 0.90, -0.58), Vector3(-0.72, 1.28, 0.0), Vector3(0.72, 1.28, 0.0), 2, 7, 5)
	flat_thatch(k, Vector3(0.78, 0.90, 0.58), Vector3(-0.78, 0.90, 0.58), Vector3(0.72, 1.28, 0.0), Vector3(-0.72, 1.28, 0.0), 2, 7, 6)
	k.box(Vector3(0.30, 0.20, -0.62), Vector3(0.22, 0.03, 0.72), LOG.lightened(0.14), Vector3(-0.55, 0, 0))
	# Zwei Hennen davor
	for i in 2:
		var p := Vector3(-0.35 + i * 0.9, 0, -0.95 - 0.35 * i)
		var c := [Color(0.62, 0.30, 0.16), Color(0.90, 0.84, 0.74)][i] as Color
		k.blob(p + Vector3(0, 0.22, 0), Vector3(0.10, 0.10, 0.15), c, 6, 4, 0.04, i)
		k.cyl(p + Vector3(0, 0.26, -0.10), p + Vector3(0, 0.40, -0.15), 0.055, 0.035, c, 5)
		k.box(p + Vector3(0, 0.42, -0.17), Vector3(0.02, 0.06, 0.07), Color(0.80, 0.16, 0.12))
		k.cyl(p + Vector3(0, 0.27, 0.11), p + Vector3(0, 0.40, 0.21), 0.05, 0.02, c.darkened(0.3), 4)
		for sx: float in [-0.04, 0.04]:
			k.cyl(p + Vector3(sx, 0, 0), p + Vector3(sx, 0.15, 0), 0.012, 0.012, Color(0.86, 0.62, 0.22), 3)


## Zaunstück aus Ästen, 1,8 m entlang X
static func _fence(k: MeshKit) -> void:
	k.jitter = 0.08
	for i in 11:
		var x := -0.88 + i * 0.176
		var h := 0.85 + 0.30 * fposmod(i * 0.618, 1.0)
		var l := 0.10 * sin(i * 2.7)
		k.cyl(Vector3(x, -0.15, 0.03 * (i % 2)), Vector3(x + l, h, 0.03 * (i % 2) + 0.05 * sin(i * 1.3)), 0.032, 0.016, LOG.lightened(0.10 * fposmod(i * 0.37, 1.0)), 4)
	for y: float in [0.34, 0.74]:
		k.cyl(Vector3(-0.95, y, 0.0), Vector3(0.95, y + 0.05, 0.02), 0.026, 0.022, LOG.lightened(0.14), 4)
	k.cyl(Vector3(-0.92, -0.2, 0), Vector3(-0.92, 1.15, 0), 0.055, 0.045, LOG, 5, LOG.lightened(0.3))


static func _water_tank(k: MeshKit) -> void:
	var steel := Models.STEEL.darkened(0.1)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.cyl(Vector3(sx * 0.80, -0.2, sz * 0.80), Vector3(sx * 0.66, 2.2, sz * 0.66), 0.06, 0.055, steel, 5)
		_beam(k, Vector3(sx * 0.78, 0.2, -0.78), Vector3(sx * 0.67, 2.0, 0.67), 0.025, steel)
		_beam(k, Vector3(-0.78, 0.2, sx * 0.78), Vector3(0.67, 2.0, sx * 0.67), 0.025, steel)
	k.box(Vector3(0, 2.24, 0), Vector3(1.7, 0.10, 1.7), LOG.lightened(0.10))
	var tank := Color(0.22, 0.30, 0.34)
	for r in 5:
		k.cyl(Vector3(0, 2.30 + r * 0.26, 0), Vector3(0, 2.52 + r * 0.26, 0), 0.70, 0.70, tank.lightened(0.05 * (r % 2)), 11)
		k.cyl(Vector3(0, 2.51 + r * 0.26, 0), Vector3(0, 2.57 + r * 0.26, 0), 0.67, 0.67, tank.darkened(0.2), 11)
	k.cyl(Vector3(0, 3.58, 0), Vector3(0, 3.80, 0), 0.70, 0.24, tank.lightened(0.08), 11)
	k.cyl(Vector3(0, 3.78, 0), Vector3(0, 3.88, 0), 0.22, 0.22, tank.darkened(0.2), 8)
	k.cyl(Vector3(0.60, 0.65, -0.60), Vector3(0.60, 2.35, -0.60), 0.035, 0.035, Models.CREAM, 5)
	k.cyl(Vector3(0.60, 0.65, -0.60), Vector3(0.60, 0.62, -0.82), 0.03, 0.03, Color(0.70, 0.56, 0.24), 5)
	k.cyl(Vector3(0.60, 0.0, -0.92), Vector3(0.60, 0.30, -0.92), 0.15, 0.18, Color(0.28, 0.46, 0.62), 8, Color(0.16, 0.26, 0.34))


static func _flag(k: MeshKit) -> void:
	k.cyl(Vector3(0, -0.2, 0), Vector3(0, 0.22, 0), 0.42, 0.34, Color(0.66, 0.60, 0.53), 8)
	for i in 8:
		var a := TAU * i / 8.0
		k.blob(Vector3(cos(a) * 0.70, 0.06, sin(a) * 0.70), Vector3(0.13, 0.11, 0.13), Color(0.92, 0.89, 0.82), 5, 3, 0.1, i)
	k.cyl(Vector3(0, 0.2, 0), Vector3(0, 6.4, 0), 0.055, 0.035, Models.CREAM, 6)
	k.blob(Vector3(0, 6.45, 0), Vector3.ONE * 0.08, Color(0.88, 0.70, 0.26), 6, 4, 0.0)
	# Fahne im Wind: drei Bahnen mit Sonne
	var cols: Array[Color] = [Color(0.13, 0.38, 0.43), Color(0.93, 0.68, 0.24), Color(0.42, 0.25, 0.16)]
	var p := func(u: float, y: float, z: float) -> Vector3:
		return Vector3(0.04 + u * 1.75, 6.28 - y - 0.22 * u * u, 0.17 * sin(u * 5.2) * u + z)
	for i in 6:
		var u := i / 6.0
		var w := (i + 1) / 6.0
		for r in 3:
			for s: float in [-1.0, 1.0]:
				k.quad_n(p.call(u, r * 0.36, 0.0), p.call(w, r * 0.36, 0.0), p.call(w, (r + 1) * 0.36, 0.0), p.call(u, (r + 1) * 0.36, 0.0), cols[r], Vector3(0, 0, s))
	for s: float in [-1.0, 1.0]:
		for i in 8:
			var a := TAU * i / 8.0
			var b := TAU * (i + 1) / 8.0
			var c: Vector3 = p.call(0.42, 0.54, s * 0.03)
			k.tri_n(c, p.call(0.42 + cos(a) * 0.13, 0.54 + sin(a) * 0.23, s * 0.03), p.call(0.42 + cos(b) * 0.13, 0.54 + sin(b) * 0.23, s * 0.03), Color(0.96, 0.92, 0.78), Vector3(0, 0, s))


static func wheel(k: MeshKit, c: Vector3, ax: Vector3, r: float, spokes: int, col: Color, w := 0.05) -> void:
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u).normalized()
	k.ring(c, ax, r, w * 0.6, col, 14, 4)
	for i in spokes:
		var a := TAU * i / spokes
		k.cyl(c, c + (u * cos(a) + v * sin(a)) * r, w * 0.36, w * 0.36, col.lightened(0.08), 3)
	k.cyl(c - ax * w * 1.4, c + ax * w * 1.4, w * 1.5, w * 1.5, col.darkened(0.2), 6)


## Eselskarren, Deichsel am Boden
static func _cart(k: MeshKit) -> void:
	var t := _in(k, Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3(0, 0.62, 0)))
	k.box(Vector3(0, 0, 0.1), Vector3(1.15, 0.07, 2.0), LOG.lightened(0.10))
	for sx: float in [-1.0, 1.0]:
		for i in 2:
			k.box(Vector3(sx * 0.57, 0.16 + i * 0.17, 0.1), Vector3(0.04, 0.13, 2.0), LOG.lightened(0.16 - 0.06 * i))
		for z: float in [-0.8, 0.1, 1.0]:
			k.box(Vector3(sx * 0.60, 0.18, z), Vector3(0.05, 0.46, 0.06), LOG)
		k.cyl(Vector3(sx * 0.42, 0, -0.9), Vector3(sx * 0.34, -0.10, -2.7), 0.04, 0.03, LOG.lightened(0.05), 5)
	k.box(Vector3(0, 0.25, 1.09), Vector3(1.14, 0.32, 0.04), LOG.lightened(0.12))
	for i in 3:
		k.blob(Vector3(-0.28 + 0.28 * i, 0.17, 0.5 - 0.3 * (i % 2)), Vector3(0.22, 0.16, 0.32), Color(0.80, 0.70, 0.50), 6, 4, 0.07, i)
	k.xf = t
	for sx: float in [-1.0, 1.0]:
		wheel(k, Vector3(sx * 0.72, 0.52, 0.12), Vector3.RIGHT, 0.50, 8, LOG.darkened(0.1), 0.07)
	k.cyl(Vector3(-0.7, 0.52, 0.12), Vector3(0.7, 0.52, 0.12), 0.04, 0.04, Models.STEEL.darkened(0.2), 5)


## Fahrrad, leicht angelehnt
static func _bike(k: MeshKit) -> void:
	var t := _in(k, Transform3D(Basis(Vector3.BACK, 0.14), Vector3.ZERO))
	var c := Color(0.16, 0.34, 0.40)
	var a := Vector3(0, 0.34, -0.52)
	var b := Vector3(0, 0.34, 0.52)
	for p: Vector3 in [a, b]:
		wheel(k, p, Vector3.RIGHT, 0.32, 6, RUBBER, 0.03)
	var seat := Vector3(0, 0.84, 0.26)
	var head := Vector3(0, 0.84, -0.36)
	var ped := Vector3(0, 0.32, 0.04)
	for q: Array in [[head, a], [head, seat], [seat, ped], [head, ped], [ped, b], [seat, b]]:
		k.cyl(q[0], q[1], 0.018, 0.018, c, 4)
	k.box(seat + Vector3(0, 0.06, 0), Vector3(0.12, 0.05, 0.24), LOG)
	k.cyl(head + Vector3(-0.24, 0.10, 0.04), head + Vector3(0.24, 0.10, 0.04), 0.016, 0.016, Models.STEEL, 4)
	k.cyl(head, head + Vector3(0, 0.11, 0.02), 0.018, 0.018, c, 4)
	k.box(Vector3(0, 0.70, 0.60), Vector3(0.18, 0.025, 0.34), Models.STEEL)
	stamp(k, "basket", at(0, 0.71, 0.60, 0.0, 0.7))
	k.xf = t


## Büffelschädel, die Hörner zur Seite, Gesicht nach -Z
static func skull(k: MeshKit) -> void:
	var bone := Color(0.90, 0.85, 0.74)
	k.frustum(Vector3(0, -0.34, -0.06), Vector2(0.12, 0.12), Vector2(0.30, 0.18), 0.44, bone)
	k.box(Vector3(0, 0.13, -0.06), Vector3(0.34, 0.12, 0.20), bone.darkened(0.06))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.10, 0.0, -0.145), Vector3(0.08, 0.09, 0.04), Color(0.16, 0.12, 0.10))
		k.box(Vector3(sx * 0.03, -0.26, -0.125), Vector3(0.03, 0.09, 0.03), Color(0.22, 0.17, 0.14))
		var pts: Array[Vector3] = [Vector3(sx * 0.14, 0.15, -0.06), Vector3(sx * 0.36, 0.10, -0.06), Vector3(sx * 0.52, 0.18, -0.06), Vector3(sx * 0.54, 0.38, -0.08)]
		for i in 3:
			k.cyl(pts[i], pts[i + 1], 0.07 - 0.02 * i, 0.05 - 0.02 * i, Color(0.36, 0.31, 0.27).lightened(0.10 * i), 5)


## Schild am Pfosten: Tiere schützen, keine Trophäen
static func _animal_sign(k: MeshKit) -> void:
	for sx: float in [-0.80, 0.80]:
		k.cyl(Vector3(sx, -0.25, 0), Vector3(sx, 2.05, 0), 0.06, 0.05, LOG, 6)
	k.box(Vector3(0, 1.45, 0), Vector3(1.9, 1.05, 0.07), Color(0.16, 0.34, 0.22))
	k.box(Vector3(0, 1.45, -0.01), Vector3(1.78, 0.93, 0.07), Color(0.94, 0.89, 0.74))
	var t := _in(k, Transform3D(Basis.IDENTITY.scaled(Vector3(0.62, 0.62, 0.3)), Vector3(-0.52, 1.58, -0.05)))
	skull(k)
	k.xf = t
	# Verbotsring mit Balken
	var c := Vector3(-0.52, 1.56, -0.11)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		var p := Vector3(cos(a), sin(a), 0)
		var q := Vector3(cos(b), sin(b), 0)
		k.quad_n(c + p * 0.30, c + q * 0.30, c + q * 0.37, c + p * 0.37, RED, Vector3.FORWARD)
	k.box(c, Vector3(0.62, 0.065, 0.01), RED, Vector3(0, 0, 0.78))


## Übersichtskarte des Parks unter kleinem Dach
static func _map_board(k: MeshKit) -> void:
	for sx: float in [-0.95, 0.95]:
		k.cyl(Vector3(sx, -0.25, 0), Vector3(sx, 2.15, 0), 0.07, 0.06, LOG, 6)
	k.box(Vector3(0, 1.30, 0), Vector3(1.8, 1.25, 0.06), LOG.lightened(0.12))
	k.box(Vector3(0, 1.30, -0.02), Vector3(1.62, 1.08, 0.06), Color(0.88, 0.80, 0.58))
	var z := -0.056
	# Grünes Schutzgebiet, Fluss, Pisten, Orte
	k.quad_n(Vector3(-0.70, 0.86, z), Vector3(0.10, 0.84, z), Vector3(0.24, 1.40, z), Vector3(-0.62, 1.70, z), Color(0.56, 0.64, 0.34), Vector3.FORWARD)
	k.quad_n(Vector3(0.24, 1.30, z), Vector3(0.72, 1.18, z), Vector3(0.66, 1.72, z), Vector3(0.16, 1.66, z), Color(0.70, 0.66, 0.40), Vector3.FORWARD)
	var r := [Vector2(-0.10, 0.80), Vector2(0.02, 1.05), Vector2(-0.10, 1.28), Vector2(0.10, 1.50), Vector2(0.02, 1.80)]
	var way := [Vector2(-0.72, 1.10), Vector2(-0.34, 1.22), Vector2(0.02, 1.16), Vector2(0.40, 1.34), Vector2(0.74, 1.26)]
	for i in 4:
		for q: Array in [[r, Color(0.28, 0.52, 0.66), 0.030, 0.004], [way, Color(0.66, 0.34, 0.20), 0.016, 0.007]]:
			var a: Vector2 = q[0][i]
			var b: Vector2 = q[0][i + 1]
			var s := (b - a).orthogonal().normalized() * float(q[2])
			var zz := z - float(q[3])
			k.quad_n(Vector3(a.x - s.x, a.y - s.y, zz), Vector3(a.x + s.x, a.y + s.y, zz), Vector3(b.x + s.x, b.y + s.y, zz), Vector3(b.x - s.x, b.y - s.y, zz), q[1], Vector3.FORWARD)
	for p: Vector2 in [Vector2(-0.34, 1.22), Vector2(0.40, 1.34), Vector2(-0.46, 1.54), Vector2(0.52, 0.98)]:
		k.box(Vector3(p.x, p.y, z - 0.01), Vector3(0.07, 0.07, 0.012), RED, Vector3(0, 0, 0.78))
	flat_thatch(k, Vector3(-1.20, 2.02, -0.42), Vector3(1.20, 2.02, -0.42), Vector3(-1.12, 2.36, 0.0), Vector3(1.12, 2.36, 0.0), 2, 9, 15)
	flat_thatch(k, Vector3(1.20, 2.02, 0.42), Vector3(-1.20, 2.02, 0.42), Vector3(1.12, 2.36, 0.0), Vector3(-1.12, 2.36, 0.0), 2, 9, 16)


## Viehtränke mit Handpumpe
static func _trough(k: MeshKit) -> void:
	var con := Color(0.66, 0.60, 0.52)
	k.box(Vector3(0, 0.02, 0), Vector3(1.4, 0.12, 3.4), con.darkened(0.12))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.40, 0.33, 0), Vector3(0.12, 0.54, 2.6), con)
		k.box(Vector3(0, 0.33, sx * 1.24), Vector3(0.92, 0.54, 0.12), con.lightened(0.04))
	k.box(Vector3(0, 0.44, 0), Vector3(0.70, 0.04, 2.40), Color(0.22, 0.44, 0.50))
	k.box(Vector3(0, 0.16, 0), Vector3(0.80, 0.26, 2.56), con.darkened(0.2))
	k.cyl(Vector3(0, 0.0, 1.75), Vector3(0, 1.15, 1.75), 0.09, 0.08, Color(0.24, 0.42, 0.50), 7)
	k.cyl(Vector3(0, 1.0, 1.75), Vector3(0, 0.92, 1.20), 0.045, 0.045, Color(0.24, 0.42, 0.50), 5)
	k.cyl(Vector3(0, 1.18, 1.72), Vector3(0, 1.50, 2.45), 0.03, 0.025, Models.STEEL.darkened(0.2), 5)


## Ausgeschlachteter Kombi: Rost, keine Räder, auf Klötzen
static func _wreck(k: MeshKit) -> void:
	k.jitter = 0.10
	var paint := Color(0.42, 0.52, 0.54)
	var rust := RUST.lightened(0.06)
	var dark := Color(0.13, 0.11, 0.10)
	k.bevel(Vector3(0, 0.62, 0), Vector3(1.55, 0.42, 3.7), 0.07, paint.lerp(rust, 0.45))
	k.box(Vector3(0, 0.84, 0.35), Vector3(1.36, 0.03, 1.9), dark)
	# Motorraum offen, Haube steht hoch
	k.box(Vector3(0, 0.845, -1.25), Vector3(1.24, 0.03, 0.9), dark)
	k.box(Vector3(0.1, 0.90, -1.25), Vector3(0.5, 0.14, 0.5), Models.STEEL.darkened(0.35))
	k.box(Vector3(0, 1.20, -0.92), Vector3(1.32, 0.04, 0.95), rust, Vector3(1.05, 0, 0.03))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.70, 1.10, 0.35), Vector3(0.05, 0.55, 0.09), paint.lerp(rust, 0.2))
		k.box(Vector3(sx * 0.70, 1.10, 1.45), Vector3(0.05, 0.55, 0.09), rust)
		k.cyl(Vector3(sx * 0.72, 0.84, -0.72), Vector3(sx * 0.62, 1.36, -0.30), 0.04, 0.04, paint, 4)
		for z: float in [-1.15, 1.15]:
			k.cyl(Vector3(sx * 0.60, 0.42, z), Vector3(sx * 0.785, 0.42, z), 0.34, 0.34, dark, 9)
			k.box(Vector3(sx * 0.55, 0.12, z), Vector3(0.36, 0.34, 0.30), Color(0.60, 0.52, 0.45), Vector3(0, sx * 0.2 + z * 0.1, 0))
		k.cyl(Vector3(sx * 0.55, 0.66, -1.84), Vector3(sx * 0.55, 0.66, -1.88), 0.11, 0.11, dark, 8)
		k.box(Vector3(sx * 0.781, 0.70, 0.2 * sx), Vector3(0.012, 0.22, 0.9), rust.darkened(0.15))
	k.box(Vector3(0, 1.38, 0.55), Vector3(1.40, 0.05, 1.95), paint.lerp(rust, 0.6))
	k.box(Vector3(0, 0.46, -1.90), Vector3(1.40, 0.12, 0.08), Models.STEEL.darkened(0.2), Vector3(0, 0, 0.10))
	k.box(Vector3(0.3, 1.02, 0.25), Vector3(0.44, 0.40, 0.12), Color(0.34, 0.24, 0.18), Vector3(0.2, 0, 0))
	# Tür liegt daneben
	k.box(Vector3(1.35, 0.06, 0.4), Vector3(0.95, 0.05, 0.9), paint.lerp(rust, 0.3), Vector3(0, 0.4, 0.05))
	tyre(k, Vector3(-1.25, 0.12, -1.2), Vector3(0.1, 1, 0).normalized(), 0.34, 0.20)
	for i in 6:
		var p := Vector3(-0.9 + 0.36 * i, 0, 1.98 + 0.12 * (i % 2))
		k.tri_n(p - Vector3(0.05, 0, 0), p + Vector3(0.05, 0, 0), p + Vector3(0.05 * (i % 3 - 1), 0.5 + 0.1 * (i % 3), 0.05), Color(0.72, 0.60, 0.30), Vector3.BACK)


## Verlassener Anhänger, eine Seite eingesunken
static func _old_trailer(k: MeshKit) -> void:
	k.jitter = 0.10
	var w := Color(0.54, 0.46, 0.38)
	var t := _in(k, Transform3D(Basis.from_euler(Vector3(-0.12, 0, 0.10)), Vector3(0, 0.48, 0)))
	k.box(Vector3(0, -0.04, 0), Vector3(1.7, 0.10, 2.9), RUST.darkened(0.25))
	for i in 7:
		if i != 4:
			k.box(Vector3(-0.74 + i * 0.247, 0.04, 0.02 * (i % 3)), Vector3(0.22, 0.05, 2.9 - 0.2 * (i % 2)), w.darkened(0.06 * ((i * 3) % 4)))
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.35, 0.0, 1.35]:
			k.box(Vector3(sx * 0.86, 0.28, z), Vector3(0.06, 0.56, 0.07), RUST)
		k.box(Vector3(sx * 0.84, 0.22, 0), Vector3(0.04, 0.17, 2.8), w)
		if sx > 0.0:
			k.box(Vector3(sx * 0.84, 0.44, -0.3), Vector3(0.04, 0.16, 2.2), w.lightened(0.05))
	k.box(Vector3(0, 0.30, -1.42), Vector3(1.6, 0.42, 0.04), w.darkened(0.08))
	k.cyl(Vector3(-0.5, -0.05, -1.4), Vector3(0, -0.12, -2.6), 0.04, 0.04, RUST, 5)
	k.cyl(Vector3(0.5, -0.05, -1.4), Vector3(0, -0.12, -2.6), 0.04, 0.04, RUST, 5)
	k.xf = t
	tyre(k, Vector3(-1.02, 0.30, 0.15), Vector3(1, 0.10, 0).normalized(), 0.38, 0.22, RUST)
	tyre(k, Vector3(1.35, 0.10, 0.75), Vector3(0.1, 1, 0.1).normalized(), 0.38, 0.22, RUST)
	Stones.chunk(k, Vector3(0.8, 0.10, 0.1), Vector3(0.30, 0.26, 0.28), Stones.STONE, 71, 5, 3, 5)


## Ausgebleichte Knochen: Schädel, Rippenbogen, Wirbel
static func _bones(k: MeshKit) -> void:
	var bone := Color(0.90, 0.86, 0.76)
	var t := _in(k, Transform3D(Basis.from_euler(Vector3(-1.0, 0.5, 0)), Vector3(0.05, 0.26, -1.15)))
	skull(k)
	k.xf = t
	for i in 7:
		var z := -0.62 + i * 0.23
		k.blob(Vector3(0.02 * (i % 2), 0.10, z), Vector3(0.08, 0.08, 0.09), bone.darkened(0.05 * (i % 2)), 5, 3, 0.1, i)
		if i > 0 and i < 6:
			for sx: float in [-1.0, 1.0]:
				if i == 3 and sx > 0.0:
					continue
				var h := 0.44 - 0.05 * absf(i - 3.0)
				k.cyl(Vector3(sx * 0.05, 0.10, z), Vector3(sx * 0.34, h, z + 0.03), 0.026, 0.022, bone, 4)
				k.cyl(Vector3(sx * 0.34, h, z + 0.03), Vector3(sx * 0.30, h + 0.18, z + 0.04), 0.022, 0.010, bone, 4)
	k.cyl(Vector3(0.62, 0.04, 0.5), Vector3(0.95, 0.05, 0.1), 0.03, 0.035, bone, 5)
	k.cyl(Vector3(-0.72, 0.04, -0.4), Vector3(-0.50, 0.05, 0.1), 0.035, 0.03, bone.darkened(0.06), 5)
