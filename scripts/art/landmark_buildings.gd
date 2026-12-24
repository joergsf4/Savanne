class_name LandmarkBuildings
extends RefCounted
## Die besonderen Gebäude der Hauptgeschichte. Vorne ist -Z, Platz für etwa zehn mal acht Meter.
## make() zeichnet in drei Netze: k = von weitem sichtbar, n = Feinheiten, g = leuchtet abends.

const SIZE := {"shed": Vector3(8.6, 3.8, 6.4), "op": Vector3(8.8, 3.2, 5.6), "orphan": Vector3(6.0, 2.6, 3.2), "rest": Vector3(8.4, 3.0, 5.4), "school": Vector3(9.0, 3.0, 5.0),
	"market": Vector3(9.0, 3.0, 6.6), "brick": Vector3(8.0, 3.0, 5.0), "mill": Vector3(5.2, 6.0, 5.2), "radio": Vector3(5.0, 2.7, 3.8), "solar": Vector3(9.0, 2.0, 6.4), "hall": Vector3(8.4, 3.0, 8.4)}

## Wer sich dort aufhält: Rolle, Platz, Blick, Haltung, Hand
const VISIT := {
	"shed": [["mechanic", Vector3(0.1, 0, -1.2), Vector3(-1.6, 0, 0.2), "hammer", "hammer"]],
	"op": [["doctor", Vector3(1.6, 0, -4.6), Vector3(2.6, 0, -5.2), "talk"], ["woman", Vector3(2.6, 0, -5.2), Vector3(1.6, 0, -4.6), "talk"]],
	"orphan": [["ranger", Vector3(-1.1, 0, -4.85), Vector3(-1.0, 0, -2.4), "feed", "hay"]],
	"rest": [["man", Vector3(-1.05, 0, -2.1), Vector3(-0.9, 0, -3.6), "talk"], ["elder", Vector3(-0.9, 0, -3.6), Vector3(-1.05, 0, -2.1), "talk"], ["woman", Vector3(1.4, 0, 0.0), Vector3(1.4, 0, 1.6), "idle"]],
	"school": [["woman", Vector3(-1.2, 0, -4.4), Vector3(0.8, 0, -6.2), "talk"], ["girl", Vector3(0.2, 0, -5.9), Vector3(-1.2, 0, -4.4), "sit"], ["boy", Vector3(1.2, 0, -5.6), Vector3(-1.2, 0, -4.4), "sit"], ["boy", Vector3(0.9, 0, -6.8), Vector3(-1.2, 0, -4.4), "cheer"], ["girl", Vector3(2.1, 0, -6.4), Vector3(-1.2, 0, -4.4), "sit"]],
	"market": [["woman", Vector3(-2.4, 0, 0.9), Vector3(-2.4, 0, -0.6), "talk"], ["man", Vector3(2.4, 0, 0.9), Vector3(2.4, 0, -0.6), "talk"], ["woman", Vector3(-1.6, 0, -1.9), Vector3(-2.2, 0, -0.6), "idle", ""], ["elder", Vector3(1.4, 0, -1.9), Vector3(2.2, 0, -0.6), "talk"]],
	"brick": [["man", Vector3(1.0, 0, -2.1), Vector3(2.4, 0, -2.2), "stoop"], ["man", Vector3(-1.6, 0, -2.8), Vector3(-2.2, 0, -0.4), "stir", "ladle"]],
	"mill": [["man", Vector3(1.2, 0, -3.4), Vector3(2.4, 0, -3.0), "stoop"], ["woman", Vector3(2.8, 0, -4.2), Vector3(1.2, 0, -3.4), "talk"]],
	"radio": [["man", Vector3(1.8, 0, -3.2), Vector3(0.6, 0, -4.4), "talk"], ["girl", Vector3(0.6, 0, -4.4), Vector3(1.8, 0, -3.2), "dance"]],
	"solar": [["mechanic", Vector3(-0.2, 0, -3.4), Vector3(-1.4, 0, -1.8), "sweep", "broom"]],
	"hall": [["elder", Vector3(-1.6, 0, -5.4), Vector3(0.0, 0, -6.4), "talk", "stick"], ["man", Vector3(0.0, 0, -6.4), Vector3(-1.6, 0, -5.4), "laugh"], ["woman", Vector3(1.6, 0, -5.4), Vector3(0.0, 0, -6.4), "clap"]],
}


static func make(kind: String, k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	match kind:
		"shed":
			return _shed(k, n, g, site)
		"op":
			return _op(k, n, g, site)
		"orphan":
			return _orphan(k, n, g, site)
		"rest":
			return _rest(k, n, g, site)
		"school":
			return _school(k, n, g, site)
		"market":
			return _market(k, n, g, site)
		"brick":
			return _brick(k, n, g, site)
		"mill":
			return _mill(k, n, g, site)
		"radio":
			return _radio(k, n, g, site)
		"solar":
			return _solar(k, n, g, site)
	return _hall(k, n, g, site)


# --- Bausteine ------------------------------------------------------------------

static func _sign(site: BuildingSite, text: String, p: Vector3, h: float, col: Color, back := false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = h / 64.0
	l.outline_size = 0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.transform = Transform3D(Basis(Vector3.UP, 0.0 if back else PI), p)
	l.visibility_range_end = 130.0
	site._show(l)


## Haus mit Satteldach aus Blech, Sockel und Farbstreifen
static func _house(k: MeshKit, n: MeshKit, size: Vector3, wall: Color, low: Color, band: Color, roof: Color, sd: int) -> void:
	k.box(Vector3(0, size.y * 0.5 - 0.2, 0), size + Vector3(0, 0.4, 0), wall)
	k.frustum(Vector3(0, size.y, 0), Vector2(size.x + 1.0, size.z + 1.4), Vector2(size.x + 0.6, 0.3), 1.1, roof)
	Buildings.dress(n, size, low, band, wall.lightened(0.2))
	Buildings.tin_roof(n, size, roof, 0.25, sd)


## Schräg gestellte Solarmodule, Unterkante vorn
static func panel(k: MeshKit, n: MeshKit, o: Vector3, w: float, d: float, tilt := 0.35) -> void:
	var was := k.xf
	k.xf = was * Transform3D(Basis(Vector3.RIGHT, tilt), o)
	k.box(Vector3.ZERO, Vector3(w, 0.05, d), Color(0.78, 0.80, 0.82))
	k.box(Vector3(0, 0.035, 0), Vector3(w - 0.08, 0.02, d - 0.08), Color(0.10, 0.17, 0.36))
	var wn := n.xf
	n.xf = wn * Transform3D(Basis(Vector3.RIGHT, tilt), o)
	var c := maxi(int(w / 0.42), 2)
	for i in range(1, c):
		n.box(Vector3(-w * 0.5 + i * w / c, 0.048, 0), Vector3(0.018, 0.006, d - 0.1), Color(0.62, 0.68, 0.76))
	for i in range(1, 4):
		n.box(Vector3(0, 0.048, -d * 0.5 + i * d / 4.0), Vector3(w - 0.1, 0.006, 0.018), Color(0.62, 0.68, 0.76))
	k.xf = was
	n.xf = wn


static func _post(k: MeshKit, p: Vector3, h: float, r := 0.11, col := Models.WOOD) -> void:
	k.cyl(p - Vector3(0, 0.3, 0), p + Vector3(0, h, 0), r, r * 0.88, col, 7)


## Bogenlampe, leuchtet abends auch wirklich
static func _lamp(k: MeshKit, g: MeshKit, site: BuildingSite, p: Vector3, light := true) -> void:
	k.cyl(p - Vector3(0, 0.2, 0), p + Vector3(0, 3.6, 0), 0.06, 0.045, Models.STEEL.darkened(0.15), 6)
	k.box(p + Vector3(0, 3.62, -0.35), Vector3(0.08, 0.06, 0.85), Models.STEEL.darkened(0.15))
	k.box(p + Vector3(0, 3.80, 0.05), Vector3(0.62, 0.04, 0.42), Color(0.10, 0.17, 0.36), Vector3(0.3, 0, 0))
	g.box(p + Vector3(0, 3.56, -0.62), Vector3(0.30, 0.07, 0.30), Color(1.0, 0.90, 0.66))
	if light:
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 3.4, -0.62)
		l.light_color = Color(1.0, 0.80, 0.52)
		l.omni_range = 20.0
		l.light_energy = 0.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 180.0
		l.add_to_group("night_light")
		site._show(l)


## Tisch mit zwei Bänken
static func _table(k: MeshKit, n: MeshKit, p: Vector3, cloth: Color) -> void:
	k.box(p + Vector3(0, 0.76, 0), Vector3(1.5, 0.06, 0.75), Models.WOOD.lightened(0.18))
	n.box(p + Vector3(0, 0.80, 0), Vector3(0.55, 0.012, 0.78), cloth)
	for sx: float in [-0.6, 0.6]:
		k.box(p + Vector3(sx, 0.37, 0), Vector3(0.08, 0.74, 0.6), Models.WOOD)
	for sz: float in [-0.75, 0.75]:
		k.box(p + Vector3(0, 0.44, sz), Vector3(1.5, 0.06, 0.28), Models.WOOD.lightened(0.12))
		for sx: float in [-0.6, 0.6]:
			n.box(p + Vector3(sx, 0.21, sz), Vector3(0.07, 0.42, 0.24), Models.WOOD)
	n.cyl(p + Vector3(0.3, 0.80, 0.1), p + Vector3(0.3, 0.92, 0.1), 0.045, 0.05, Models.CREAM, 8)
	n.cyl(p + Vector3(-0.35, 0.80, -0.15), p + Vector3(-0.35, 0.92, -0.15), 0.045, 0.05, Models.CREAM, 8)


# --- Gebäude --------------------------------------------------------------------

## Prüfhalle: offenes Tonnendach, Hebebühne mit einem Wagen darauf
static func _shed(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var s: Vector3 = SIZE.shed
	var wall := Color(0.84, 0.72, 0.52)
	var teal := Color(0.24, 0.44, 0.46)
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	k.box(Vector3(0, -0.12, 0), Vector3(s.x + 0.3, 0.5, s.z + 0.3), Color(0.62, 0.58, 0.53))
	k.box(Vector3(0, 1.5, hz - 0.1), Vector3(s.x, 3.0, 0.2), wall)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * (hx - 0.1), 1.5, 0.3), Vector3(0.2, 3.0, s.z - 0.6), wall)
		k.box(Vector3(sx * (hx - 0.12), 1.5, -hz + 0.15), Vector3(0.3, 3.1, 0.3), teal)
		n.box(Vector3(sx * (hx - 0.1), 0.55, 0.3), Vector3(0.24, 0.7, s.z - 0.58), teal)
		Buildings.window(n, g, Buildings.at(sx * hx, 1.95, 0.8, -sx * PI * 0.5), 1.4, 0.7, Models.CREAM)
	n.box(Vector3(0, 0.55, hz - 0.1), Vector3(s.x, 0.7, 0.24), teal)
	# Tonnendach aus Wellblech
	var tin := Color(0.66, 0.62, 0.58)
	var a := 10
	for i in a:
		var u := PI * i / a
		var v := PI * (i + 1) / a
		var p := func(t: float, z: float, r: float) -> Vector3: return Vector3(-cos(t) * (hx + 0.35 + r), 2.95 + sin(t) * (1.75 + r), z)
		for o: float in [1.0, -1.0]:
			var r := 0.0 if o > 0.0 else -0.05
			var m := (u + v) * 0.5
			k.quad_n(p.call(u, -hz - 0.7, r), p.call(v, -hz - 0.7, r), p.call(v, hz + 0.4, r), p.call(u, hz + 0.4, r), tin.darkened(0.05 * (i % 2)) if o > 0.0 else tin.darkened(0.45), Vector3(-cos(m), sin(m), 0) * o)
		for z: float in [-hz - 0.7, -hz * 0.3, hz * 0.35, hz + 0.4]:
			n.cyl(p.call(u, z, 0.03), p.call(v, z, 0.03), 0.05, 0.05, teal.darkened(0.1), 5)
		k.tri_n(p.call(u, hz - 0.1, -0.05), p.call(v, hz - 0.1, -0.05), Vector3(0, 2.95, hz - 0.1), wall.darkened(0.06), Vector3.FORWARD)
		k.tri_n(p.call(u, hz, -0.05), p.call(v, hz, -0.05), Vector3(0, 2.95, hz), wall, Vector3.BACK)
	k.box(Vector3(0, 3.35, -hz - 0.62), Vector3(4.6, 0.7, 0.10), teal)
	_sign(site, "PRÜFHALLE", Vector3(0, 3.35, -hz - 0.68), 0.48, Models.CREAM)
	# Hebebühne
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(-1.7 + sx * 1.25, 1.35, 0.3), Vector3(0.26, 2.7, 0.34), Buildings.RED)
		n.box(Vector3(-1.7 + sx * 0.75, 1.18, -0.35), Vector3(0.9, 0.09, 0.14), Models.STEEL)
		n.box(Vector3(-1.7 + sx * 0.75, 1.18, 0.95), Vector3(0.9, 0.09, 0.14), Models.STEEL)
	k.box(Vector3(-1.7, 2.72, 0.3), Vector3(2.9, 0.16, 0.3), Buildings.RED)
	var car := Models.small_car(Color(0.30, 0.48, 0.58))
	car.position = Vector3(-1.7, 1.12, 0.3)
	car.visibility_range_end = 260.0
	site._show(car)
	# Werkbank, Regal, Reifen, Fass
	n.box(Vector3(2.6, 0.92, hz - 0.65), Vector3(2.6, 0.08, 0.7), Models.WOOD.lightened(0.16))
	for x: float in [1.5, 3.7]:
		n.box(Vector3(x, 0.50, hz - 0.65), Vector3(0.10, 0.86, 0.6), Models.WOOD)
	n.box(Vector3(2.6, 1.75, hz - 0.24), Vector3(2.4, 1.0, 0.05), Models.WOOD.lightened(0.05))
	for i in 8:
		n.box(Vector3(1.65 + i * 0.27, 1.75 + 0.12 * (i % 3), hz - 0.29), Vector3(0.05, 0.36, 0.03), Models.STEEL.lightened(0.05 * (i % 3)))
	Buildings.stamp(n, "tyres", Buildings.at(3.4, 0.12, -0.6))
	Buildings.stamp(n, "barrel0", Buildings.at(3.5, 0.12, 0.7))
	g.box(Vector3(0.4, 4.2, 0), Vector3(0.14, 0.06, 2.4), Color(1.0, 0.95, 0.80))
	return [[Vector3(s.x, 3.0, 0.4), Vector3(0, 1.5, hz - 0.1)], [Vector3(0.4, 3.0, s.z), Vector3(-hx + 0.1, 1.5, 0)], [Vector3(0.4, 3.0, s.z), Vector3(hx - 0.1, 1.5, 0)], [Vector3(2.9, 2.6, 3.9), Vector3(-1.7, 1.3, 0.3)], [Vector3(1.2, 1.2, 2.0), Vector3(3.5, 0.6, 0.1)]]


## OP-Trakt: weißer Flachbau mit Vordach, grünem Band und Solarmodulen
static func _op(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var s: Vector3 = SIZE.op
	var white := Color(0.94, 0.93, 0.89)
	var green := Color(0.18, 0.54, 0.42)
	var hz := s.z * 0.5
	k.box(Vector3(0, s.y * 0.5 - 0.2, 0.3), Vector3(s.x, s.y + 0.4, s.z - 0.6), white)
	k.box(Vector3(0, s.y + 0.08, 0.3), Vector3(s.x + 0.5, 0.36, s.z - 0.1), white.darkened(0.08))
	k.box(Vector3(0, s.y + 0.27, 0.3), Vector3(s.x + 0.1, 0.05, s.z - 0.5), Color(0.62, 0.60, 0.56))
	n.box(Vector3(0, 0.15, 0.3), Vector3(s.x + 0.14, 0.5, s.z - 0.46), Color(0.60, 0.58, 0.54))
	n.box(Vector3(0, 2.62, 0.3), Vector3(s.x + 0.04, 0.26, s.z - 0.56), green)
	# Vordach mit zwei Stützen: hier hält der Krankenwagen
	k.box(Vector3(0.8, 2.82, -hz - 0.5), Vector3(4.2, 0.40, 2.4), green)
	for sx: float in [-1.0, 2.6]:
		k.cyl(Vector3(sx, -0.2, -hz - 1.45), Vector3(sx, 2.66, -hz - 1.45), 0.10, 0.10, white, 9)
	n.box(Vector3(0.8, 0.03, -hz - 0.5), Vector3(4.4, 0.14, 2.4), Color(0.68, 0.65, 0.60))
	# Doppeltür aus Glas
	var z := -hz + 0.6
	for sx: float in [-0.55, 0.55]:
		g.box(Vector3(0.8 + sx, 1.12, z - 0.03), Vector3(1.0, 2.05, 0.04), Buildings.GLASS)
		n.box(Vector3(0.8 + sx, 1.12, z - 0.06), Vector3(0.06, 2.1, 0.05), Models.CREAM)
	n.box(Vector3(0.8, 2.22, z - 0.05), Vector3(2.3, 0.10, 0.08), Models.CREAM)
	for x: float in [-3.4, -1.7, 3.4]:
		Buildings.window(n, g, Buildings.at(x, 1.65, z), 1.0, 0.95, green.darkened(0.1))
	for sx: float in [-1.0, 1.0]:
		for q: float in [-0.7, 1.3]:
			Buildings.window(n, g, Buildings.at(sx * s.x * 0.5, 1.65, q, -sx * PI * 0.5), 1.0, 0.95, green.darkened(0.1))
	k.box(Vector3(-2.55, 3.95, -hz + 0.7), Vector3(1.7, 1.25, 0.12), white)
	Buildings.cross(k, Vector3(-2.55, 3.95, -hz + 0.62), 0.95, green, 0.05)
	_sign(site, "OP-TRAKT", Vector3(0.8, 2.82, -hz - 1.72), 0.34, white)
	for i in 3:
		panel(k, n, Vector3(0.2 + i * 1.45, s.y + 0.65, 0.9), 1.35, 1.9, -0.35)
	n.box(Vector3(-3.2, s.y + 0.62, 1.4), Vector3(1.1, 0.65, 0.7), Color(0.76, 0.76, 0.74))
	n.cyl(Vector3(-3.2, s.y + 0.95, 1.4), Vector3(-3.2, s.y + 0.98, 1.4), 0.26, 0.26, Models.DARK, 12)
	Buildings.stamp(n, "bench", Buildings.at(-2.6, 0, -hz - 0.1))
	return [[Vector3(s.x, 3.2, s.z - 0.6), Vector3(0, 1.6, 0.3)], [Vector3(0.3, 2.6, 0.3), Vector3(-1.0, 1.3, -hz - 1.45)], [Vector3(0.3, 2.6, 0.3), Vector3(2.6, 1.3, -hz - 1.45)]]


## Tierwaisenhaus: Stall mit Strohdach, davor ein Gehege mit Jungtieren
static func _orphan(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var wood := Models.WOOD.lightened(0.05)
	var cz := 2.4
	k.box(Vector3(0, 1.25, cz + 1.3), Vector3(7.0, 2.5, 0.2), wood.darkened(0.05))
	for sx: float in [-3.4, -1.15, 1.15, 3.4]:
		k.box(Vector3(sx, 1.1, cz), Vector3(0.16, 2.2, 2.6), wood)
		_post(k, Vector3(sx, 0, cz - 1.45), 2.5)
	for i in 3:
		var x := -2.27 + i * 2.27
		n.box(Vector3(x, 0.62, cz - 1.38), Vector3(2.0, 1.1, 0.08), wood.lightened(0.10 + 0.04 * i))
		n.box(Vector3(x, 0.62, cz - 1.44), Vector3(2.0, 0.10, 0.05), wood.darkened(0.2), Vector3(0, 0, 0.5))
		n.blob(Vector3(x, 0.10, cz + 0.4), Vector3(0.9, 0.22, 0.7), Color(0.86, 0.72, 0.36), 9, 4, 0.12, i)
	k.frustum(Vector3(0, 2.45, cz), Vector2(8.4, 4.4), Vector2(6.8, 0.3), 1.9, Buildings.STRAW.darkened(0.08))
	for sz: float in [-1.0, 1.0]:
		Buildings.flat_thatch(n, Vector3(-4.3 * sz, 2.40, cz + 2.35 * sz), Vector3(4.3 * sz, 2.40, cz + 2.35 * sz), Vector3(-3.5 * sz, 4.45, cz), Vector3(3.5 * sz, 4.45, cz), 5, 16, 7 + int(sz))
	k.box(Vector3(0, 2.72, cz - 2.62), Vector3(3.6, 0.52, 0.08), Color(0.40, 0.46, 0.24))
	_sign(site, "TIERWAISENHAUS", Vector3(0, 2.72, cz - 2.67), 0.30, Models.CREAM)
	# Gehege; vorn bleibt rechts das Tor offen
	var ring: Array[Vector3] = []
	for q: Vector2 in [Vector2(-4.4, 0.6), Vector2(-4.7, -1.4), Vector2(-4.2, -3.4), Vector2(-2.2, -4.0), Vector2(0.2, -4.1), Vector2(2.4, -3.9), Vector2(4.3, -3.2), Vector2(4.7, -1.3), Vector2(4.4, 0.6)]:
		ring.append(Vector3(q.x, 0, q.y))
	for i in ring.size():
		_post(k, ring[i], 1.25, 0.09, wood)
		if i > 0:
			for y: float in [0.45, 0.95]:
				k.cyl(ring[i - 1] + Vector3(0, y, 0), ring[i] + Vector3(0, y + 0.03, 0), 0.045, 0.04, wood.lightened(0.10), 5)
	Buildings.stamp(n, "trough", Buildings.at(2.6, 0, -0.5, 0.2, 0.55))
	Buildings.stamp(n, "sacks", Buildings.at(-3.9, 0, 0.0, 0.4, 0.8))
	var i := 0
	for q: Array in [["calf", Vector3(0.2, 0, -2.4), 0.8, 0.95, false], ["zebra", Vector3(-2.9, 0, -2.3), 2.6, 0.62, false], ["antelope", Vector3(2.9, 0, -2.4), -1.4, 0.62, true], ["calf", Vector3(1.6, 0, -1.2), 3.9, 0.78, false]]:
		var c := Models.animal(q[0])
		c.position = q[1]
		c.rotation.y = q[2]
		c.scale *= float(q[3])
		c.run_alone(11 + i * 5, q[4])
		site._show(c)
		i += 1
	return [[Vector3(7.0, 2.5, 2.9), Vector3(0, 1.25, cz)], [Vector3(9.4, 1.2, 4.8), Vector3(0, 0.6, -1.7)]]


## Raststätte: Terrasse unter einem Solardach, hinten die Küche
static func _rest(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var s: Vector3 = SIZE.rest
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var red := Color(0.78, 0.30, 0.18)
	k.box(Vector3(0, -0.08, 0), Vector3(s.x + 0.4, 0.42, s.z + 0.4), Color(0.70, 0.60, 0.48))
	k.box(Vector3(0.4, 1.35, hz - 0.9), Vector3(s.x - 1.4, 2.7, 1.8), Color(0.92, 0.84, 0.68))
	n.box(Vector3(0.4, 0.62, hz - 0.9), Vector3(s.x - 1.34, 0.85, 1.86), red)
	# Tresen mit Klappe
	g.box(Vector3(1.2, 1.62, hz - 1.83), Vector3(3.2, 1.0, 0.04), Color(0.30, 0.22, 0.16))
	k.box(Vector3(1.2, 1.08, hz - 2.05), Vector3(3.5, 0.08, 0.55), Models.WOOD.lightened(0.2))
	k.box(Vector3(1.2, 2.30, hz - 2.15), Vector3(3.5, 0.06, 0.75), red, Vector3(-0.35, 0, 0))
	for i in 5:
		n.cyl(Vector3(0.1 + i * 0.5, 1.12, hz - 2.0), Vector3(0.1 + i * 0.5, 1.30, hz - 2.0), 0.05, 0.06, [Models.CREAM, red, Color(0.24, 0.46, 0.50)][i % 3], 8)
	Buildings.door(n, Buildings.at(-1.9, 0.12, hz - 1.8), 0.9, 1.95, Color(0.24, 0.46, 0.50), Models.CREAM)
	# Dach
	for sx: float in [-1.0, 1.0]:
		for z: float in [-hz + 0.2, 0.2]:
			_post(k, Vector3(sx * (hx - 0.2), 0, z), 2.9 + (0.0 if z < 0.0 else 0.3), 0.12)
	k.box(Vector3(0, 3.18, -0.1), Vector3(s.x + 0.7, 0.10, s.z + 0.8), Models.WOOD.lightened(0.05), Vector3(-0.09, 0, 0))
	for i in 7:
		n.box(Vector3(-hx + i * s.x / 6.0, 3.08, -0.1), Vector3(0.10, 0.14, s.z + 0.8), Models.WOOD.darkened(0.08), Vector3(-0.09, 0, 0))
	for r in 2:
		for i in 5:
			panel(k, n, Vector3(-3.3 + i * 1.65, 3.40 + 0.18 * (r - 0.5), -1.3 + r * 2.4), 1.55, 2.1, -0.09)
	for q: Array in [[Vector3(-2.4, 0.13, -1.7), Color(0.90, 0.72, 0.30)], [Vector3(0.6, 0.13, -1.7), red], [Vector3(3.0, 0.13, -1.2), Color(0.30, 0.52, 0.56)]]:
		_table(k, n, q[0], q[1])
	for i in 6:
		# Lichterkette an der Traufe
		g.blob(Vector3(-hx + 0.6 + i * 1.44, 2.62 - 0.10 * (i % 2), -hz - 0.15), Vector3.ONE * 0.075, Color(1.0, 0.84, 0.50), 6, 4, 0.0)
	n.cyl(Vector3(-hx, 2.72, -hz - 0.15), Vector3(hx, 2.72, -hz - 0.15), 0.012, 0.012, Models.DARK, 3)
	k.box(Vector3(0, 3.55, -hz - 0.35), Vector3(4.4, 0.72, 0.10), red)
	_sign(site, "RASTSTÄTTE", Vector3(0, 3.55, -hz - 0.41), 0.46, Models.CREAM)
	return [[Vector3(s.x - 1.2, 2.7, 2.2), Vector3(0.4, 1.35, hz - 1.0)], [Vector3(1.6, 1.0, 1.9), Vector3(-2.4, 0.5, -1.7)], [Vector3(1.6, 1.0, 1.9), Vector3(0.6, 0.5, -1.7)], [Vector3(1.6, 1.0, 1.9), Vector3(3.0, 0.5, -1.2)],
		[Vector3(0.3, 2.8, 3.0), Vector3(-hx + 0.2, 1.4, -1.1)], [Vector3(0.3, 2.8, 3.0), Vector3(hx - 0.2, 1.4, -1.1)]]


## Schule: langes Haus mit Glockenturm und Tafel im Freien
static func _school(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var s: Vector3 = SIZE.school
	var hz := s.z * 0.5
	var blue := Color(0.20, 0.42, 0.62)
	_house(k, n, s, Color(0.95, 0.86, 0.62), Color(0.58, 0.47, 0.36), blue, Color(0.68, 0.32, 0.22), 31)
	# Glockenturm
	var bz := -hz + 0.9
	k.box(Vector3(0, s.y + 0.9, bz), Vector3(1.5, 1.6, 1.5), Color(0.95, 0.86, 0.62))
	for sx: float in [-0.62, 0.62]:
		for q: float in [-0.62, 0.62]:
			k.box(Vector3(sx, s.y + 2.25, bz + q), Vector3(0.18, 1.2, 0.18), Models.CREAM)
	k.box(Vector3(0, s.y + 1.70, bz), Vector3(1.7, 0.12, 1.7), blue)
	k.frustum(Vector3(0, s.y + 2.82, bz), Vector2(2.0, 2.0), Vector2(0.12, 0.12), 1.15, Color(0.68, 0.32, 0.22))
	k.cyl(Vector3(0, s.y + 2.05, bz), Vector3(0, s.y + 2.50, bz), 0.30, 0.14, Color(0.86, 0.66, 0.22), 10)
	n.blob(Vector3(0, s.y + 2.03, bz), Vector3.ONE * 0.08, Models.DARK, 6, 4, 0.0)
	n.cyl(Vector3(0, s.y + 2.50, bz), Vector3(0, s.y + 2.80, bz), 0.03, 0.03, Models.DARK, 5)
	Buildings.door(n, Buildings.at(0, 0, -hz), 1.3, 2.1, blue, Models.CREAM)
	for x: float in [-3.4, -1.9, 1.9, 3.4]:
		Buildings.window(n, g, Buildings.at(x, 1.75, -hz), 1.0, 0.95, Models.CREAM, blue)
		Buildings.window(n, g, Buildings.at(x, 1.75, hz, PI), 1.0, 0.95, Models.CREAM)
	n.box(Vector3(0, 2.62, -hz - 0.06), Vector3(2.7, 0.46, 0.06), Models.CREAM)
	_sign(site, "SCHULE", Vector3(0, 2.62, -hz - 0.10), 0.34, blue.darkened(0.2))
	Buildings.stamp(n, "flag", Buildings.at(4.3, 0, -hz - 1.6))
	# Unterricht im Freien: Tafel auf zwei Beinen
	var o := Vector3(-2.3, 0, -hz - 1.6)
	for sx: float in [-0.75, 0.75]:
		k.box(o + Vector3(sx, 0.9, 0.05), Vector3(0.09, 1.9, 0.09), Models.WOOD)
	k.box(o + Vector3(0, 1.30, 0), Vector3(1.6, 0.95, 0.06), Color(0.14, 0.26, 0.20))
	n.box(o + Vector3(0, 1.80, 0), Vector3(1.75, 0.07, 0.09), Models.WOOD.lightened(0.1))
	n.box(o + Vector3(0, 0.80, 0), Vector3(1.75, 0.07, 0.14), Models.WOOD.lightened(0.1))
	_sign(site, "A  B  C\n1 + 2 = 3", o + Vector3(0, 1.30, -0.035), 0.27, Color(0.95, 0.95, 0.92))
	for c: Vector3 in [Vector3(0.2, 0.2, -5.9), Vector3(1.2, -0.1, -5.6), Vector3(2.1, 0.4, -6.4)]:
		# Sitzmatten
		n.box(Vector3(c.x, 0.03, c.z), Vector3(0.9, 0.03, 0.9), Models.CLOTHS[int(c.x)], Vector3(0, c.y, 0))
	return [[s, Vector3(0, s.y * 0.5, 0)], [Vector3(1.8, 1.8, 0.3), o + Vector3(0, 0.9, 0)]]


## Markthalle: großes Strohdach auf Pfosten, darunter Stände
static func _market(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var s: Vector3 = SIZE.market
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	k.box(Vector3(0, -0.10, 0), Vector3(s.x + 0.6, 0.40, s.z + 0.6), Color(0.68, 0.50, 0.36))
	for i in 4:
		var x := lerpf(-hx + 0.2, hx - 0.2, i / 3.0)
		for z: float in [-hz + 0.2, hz - 0.2]:
			_post(k, Vector3(x, 0, z), 2.9, 0.14)
			n.cyl(Vector3(x, 2.2, z), Vector3(x, 2.85, z - signf(z) * 0.7), 0.05, 0.05, Models.WOOD, 5)
	for z: float in [-hz + 0.2, hz - 0.2]:
		k.box(Vector3(0, 2.92, z), Vector3(s.x + 0.4, 0.18, 0.18), Models.WOOD.lightened(0.08))
	k.frustum(Vector3(0, 2.85, 0), Vector2(s.x + 1.8, s.z + 1.8), Vector2(4.4, 0.4), 2.9, Buildings.STRAW.darkened(0.08))
	for q: float in [-1.0, 1.0]:
		Buildings.flat_thatch(n, Vector3(-(hx + 1.0) * q, 2.82, (hz + 1.0) * q), Vector3((hx + 1.0) * q, 2.82, (hz + 1.0) * q), Vector3(-2.3 * q, 5.8, 0.15 * q), Vector3(2.3 * q, 5.8, 0.15 * q), 6, 18, 40 + int(q))
		Buildings.flat_thatch(n, Vector3((hx + 1.0) * q, 2.82, (hz + 1.0) * q), Vector3((hx + 1.0) * q, 2.82, -(hz + 1.0) * q), Vector3(2.3 * q, 5.8, 0.15 * q), Vector3(2.3 * q, 5.8, -0.15 * q), 6, 12, 50 + int(q))
	k.box(Vector3(0, 2.62, -hz - 0.75), Vector3(3.4, 0.55, 0.08), Color(0.24, 0.46, 0.34))
	_sign(site, "MARKTHALLE", Vector3(0, 2.62, -hz - 0.80), 0.34, Models.CREAM)
	var fruit: Array = [Color(0.93, 0.58, 0.16), Color(0.82, 0.22, 0.16), Color(0.94, 0.82, 0.30), Color(0.44, 0.62, 0.22), Color(0.52, 0.28, 0.44)]
	for sx: float in [-1.0, 1.0]:
		var o := Vector3(sx * 2.4, 0.08, 0)
		k.box(o + Vector3(0, 0.80, 0), Vector3(3.4, 0.08, 1.1), Models.WOOD.lightened(0.14))
		k.box(o + Vector3(0, 0.40, -0.46), Vector3(3.4, 0.74, 0.05), Models.CLOTHS[1 if sx > 0.0 else 2])
		for i in 5:
			var c := o + Vector3(-1.35 + i * 0.68, 0.84, -0.05)
			k.cyl(c, c + Vector3(0, 0.14, 0), 0.20, 0.29, Color(0.78, 0.60, 0.34), 9)
			for j in 7:
				n.blob(c + Vector3(cos(j * 2.4) * 0.14, 0.18 + 0.03 * (j % 3), sin(j * 2.4) * 0.14), Vector3.ONE * 0.075, fruit[(i + int(sx > 0.0) * 2) % 5], 6, 4, 0.05)
	Buildings.stamp(n, "sacks", Buildings.at(-3.4, 0.1, 2.2, 0.3))
	Buildings.stamp(n, "crate", Buildings.at(3.4, 0.1, 2.3, 0.2))
	Buildings.stamp(n, "jugs", Buildings.at(0.2, 0.1, 2.4))
	Buildings.stamp(n, "basket", Buildings.at(0.0, 0.1, -0.2, 0.0, 1.2))
	for x: float in [-2.2, 2.2]:
		g.cyl(Vector3(x, 2.30, 0), Vector3(x, 2.55, 0), 0.10, 0.12, Color(1.0, 0.84, 0.52), 7)
	var out: Array = [[Vector3(3.6, 1.2, 1.3), Vector3(-2.4, 0.6, 0)], [Vector3(3.6, 1.2, 1.3), Vector3(2.4, 0.6, 0)]]
	for i in 4:
		for z: float in [-hz + 0.2, hz - 0.2]:
			out.append([Vector3(0.35, 2.8, 0.35), Vector3(lerpf(-hx + 0.2, hx - 0.2, i / 3.0), 1.4, z)])
	return out


## Ziegelei: Kuppelofen mit Schornstein und Trockenschuppen
static func _brick(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var brick := Color(0.70, 0.38, 0.26)
	var o := Vector3(-2.4, 0, 0.6)
	k.blob(o + Vector3(0, 0.6, 0), Vector3(2.15, 2.5, 2.15), brick, 16, 9, 0.0)
	k.cyl(o - Vector3(0, 0.3, 0), o + Vector3(0, 0.75, 0), 2.25, 2.15, brick.darkened(0.08), 16)
	for r in 5:
		var y := 0.95 + r * 0.42
		var rad := 2.17 * sqrt(maxf(1.0 - pow((y - 0.6) / 2.5, 2.0), 0.0))
		n.ring(o + Vector3(0, y, 0), Vector3.UP, rad, 0.025, brick.darkened(0.25), 18, 4)
	# Ofenmund
	g.cyl(o + Vector3(0, 0.75, -2.0), o + Vector3(0, 0.75, -2.24), 0.62, 0.62, Color(1.0, 0.44, 0.12), 12)
	for i in 9:
		var a := PI * i / 8.0
		k.box(o + Vector3(cos(a) * 0.76, 0.75 + sin(a) * 0.76, -2.22), Vector3(0.24, 0.30, 0.34), brick.lightened(0.08 * (i % 2)), Vector3(0, 0, a))
	k.frustum(Vector3(-2.4, 0, 3.4), Vector2(1.3, 1.3), Vector2(0.8, 0.8), 6.4, brick.darkened(0.05))
	n.box(Vector3(-2.4, 6.35, 3.4), Vector3(1.0, 0.22, 1.0), brick.lightened(0.10))
	for i in 7:
		n.box(Vector3(-2.4, 0.8 + i * 0.8, 3.4), Vector3(1.28 - i * 0.055, 0.05, 1.28 - i * 0.055), brick.darkened(0.2))
	var sm := Camp._smoke()
	sm.amount = 30
	sm.position = Vector3(-2.4, 6.5, 3.4)
	sm.scale = Vector3.ONE * 0.8
	sm.visibility_range_end = 700.0
	site._show(sm)
	# Trockenschuppen mit Regalen voller Ziegel
	for sx: float in [0.7, 4.5]:
		for z: float in [-1.2, 2.0]:
			_post(k, Vector3(sx, 0, z), 2.3 + (0.4 if z > 0.0 else 0.0))
	Buildings.tin(k, Vector3(0.3, 2.28, -1.7), Vector3(4.9, 2.28, -1.7), Vector3(0.3, 2.85, 2.5), Vector3(4.9, 2.85, 2.5), Color(0.62, 0.56, 0.50), 0.6, 61, 0.4, 3)
	k.quad_n(Vector3(0.3, 2.25, -1.7), Vector3(4.9, 2.25, -1.7), Vector3(4.9, 2.82, 2.5), Vector3(0.3, 2.82, 2.5), Color(0.28, 0.22, 0.18), Vector3.DOWN)
	for r in 3:
		k.box(Vector3(2.6, 0.35 + r * 0.62, 0.9), Vector3(3.6, 0.06, 0.9), Models.WOOD)
		for i in 11:
			for q in 2:
				n.box(Vector3(0.98 + i * 0.32, 0.50 + r * 0.62, 0.70 + q * 0.40), Vector3(0.24, 0.20, 0.34), brick.lightened(0.10 + 0.04 * ((i * 3 + r + q) % 4)))
	for i in 24:
		k.box(Vector3(1.9 + 0.36 * (i % 4), 0.12 + 0.22 * (i / 8), -2.5 + 0.55 * ((i / 4) % 2)), Vector3(0.34, 0.20, 0.5), brick.darkened(0.04 * ((i * 5) % 4)))
	Buildings.stamp(n, "wood", Buildings.at(-4.6, 0, -1.6, 1.3))
	_sign(site, "ZIEGELEI", Vector3(2.6, 2.10, -1.74), 0.34, Color(0.96, 0.88, 0.72))
	k.box(Vector3(2.6, 2.10, -1.70), Vector3(2.4, 0.46, 0.05), Color(0.36, 0.20, 0.14))
	return [[Vector3(4.3, 3.0, 4.4), Vector3(-2.4, 1.5, 0.6)], [Vector3(1.4, 5.0, 1.4), Vector3(-2.4, 2.5, 3.4)], [Vector3(4.2, 2.4, 3.6), Vector3(2.6, 1.2, 0.4)], [Vector3(1.6, 0.9, 1.2), Vector3(2.45, 0.45, -2.25)]]


## Getreidemühle: runder Turm mit vier Flügeln
static func _mill(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var wall := Color(0.92, 0.84, 0.70)
	var stone := Color(0.62, 0.54, 0.46)
	k.cyl(Vector3(0, -0.3, 0), Vector3(0, 0.9, 0), 2.65, 2.5, stone, 16)
	k.cyl(Vector3(0, 0.9, 0), Vector3(0, 6.2, 0), 2.45, 1.75, wall, 16)
	for i in 16:
		for r in 3:
			var a := TAU * (i + 0.5 * (r % 2)) / 16.0
			n.box(Vector3(cos(a) * 2.58, 0.15 + r * 0.30, sin(a) * 2.58), Vector3(0.12, 0.26, 0.88), stone.darkened(0.05 * ((i * 3 + r) % 4)), Vector3(0, -a, 0))
	for y: float in [3.2, 5.95]:
		n.band(Vector3(0, y, 0), Vector3(0, y + 0.20, 0), lerpf(2.45, 1.75, (y - 0.9) / 5.3) + 0.03, lerpf(2.45, 1.75, (y - 0.7) / 5.3) + 0.03, Color(0.72, 0.34, 0.20), 20)
	k.cyl(Vector3(0, 6.1, 0), Vector3(0, 8.3, 0), 2.15, 0.10, Buildings.STRAW.darkened(0.06), 14)
	Buildings.round_thatch(n, [[2.35, 6.0], [1.75, 6.75], [1.05, 7.55], [0.0, 8.4]], 14, 71)
	Buildings.door(n, Buildings.at(0, 0, -2.42), 1.1, 2.0, Color(0.42, 0.28, 0.16), Models.CREAM)
	Buildings.window(n, g, Buildings.at(0, 3.0, -2.16), 0.7, 0.8, Models.CREAM)
	for sx: float in [-1.0, 1.0]:
		Buildings.window(n, g, Buildings.at(sx * 2.05, 4.3, 0, -sx * PI * 0.5), 0.6, 0.7, Models.CREAM)
	# Nabe und Flügel mit Segeltuch
	k.cyl(Vector3(0, 5.35, -1.4), Vector3(0, 5.35, -2.65), 0.16, 0.13, Models.WOOD, 8)
	var f := MeshKit.new()
	f.cyl(Vector3(0, 0, 0.10), Vector3(0, 0, -0.18), 0.26, 0.20, Models.WOOD.darkened(0.1), 9)
	for i in 4:
		var bs := Basis(Vector3.BACK, PI * 0.5 * i)
		f.cyl(bs * Vector3(0, 0, -0.05), bs * Vector3(0, 4.1, -0.05), 0.07, 0.045, Models.WOOD, 5)
		for s: float in [1.0, -1.0]:
			f.quad_n(bs * Vector3(0.05, 0.9, -0.08), bs * Vector3(0.95, 0.9, 0.12), bs * Vector3(0.95, 4.0, 0.12), bs * Vector3(0.05, 4.0, -0.08), Color(0.95, 0.90, 0.78).darkened(0.0 if s > 0.0 else 0.1), bs * Vector3(0.2, 0, -1) * s)
		for j in 6:
			f.cyl(bs * Vector3(0.03, 0.9 + j * 0.62, -0.10), bs * Vector3(0.97, 0.9 + j * 0.62, 0.10), 0.022, 0.022, Models.WOOD.lightened(0.1), 4)
	var fan := f.instance()
	fan.position = Vector3(0, 5.35, -2.72)
	fan.visibility_range_end = 1500.0
	site.spin(fan)
	k.cyl(Vector3(-2.3, 0.62, -2.45), Vector3(-2.5, 0.68, -2.70), 0.66, 0.66, stone.lightened(0.10), 16)
	Buildings.stamp(n, "sacks", Buildings.at(2.5, 0, -2.7, 0.3))
	Buildings.stamp(n, "sacks", Buildings.at(2.7, 0, -1.7, 1.2, 0.8))
	_sign(site, "MÜHLE", Vector3(0, 2.36, -2.56), 0.26, Color(0.42, 0.24, 0.12))
	return [[Vector3(4.6, 5.0, 4.6), Vector3(0, 2.5, 0)], [Vector3(1.4, 1.0, 1.8), Vector3(2.6, 0.5, -2.2)], [Vector3(1.0, 1.4, 0.7), Vector3(-2.4, 0.7, -2.6)]]


## Funkhaus: kleines Studio mit hohem Gittermast
static func _radio(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var s: Vector3 = SIZE.radio
	var hz := s.z * 0.5
	var was := k.xf
	var red := Color(0.80, 0.20, 0.12)
	_house(k, n, s, Color(0.90, 0.60, 0.40), Color(0.50, 0.40, 0.34), Color(0.24, 0.36, 0.54), Color(0.58, 0.55, 0.52), 81)
	Buildings.door(n, Buildings.at(-1.3, 0, -hz), 1.0, 2.0, Color(0.24, 0.36, 0.54), Models.CREAM)
	Buildings.window(n, g, Buildings.at(1.0, 1.6, -hz), 1.7, 1.0, Models.CREAM)
	for sx: float in [-1.0, 1.0]:
		Buildings.window(n, g, Buildings.at(sx * s.x * 0.5, 1.6, 0.3, -sx * PI * 0.5), 1.0, 0.8, Models.CREAM)
	g.box(Vector3(-1.3, 2.42, -hz - 0.08), Vector3(0.9, 0.26, 0.08), Color(0.86, 0.16, 0.10))
	_sign(site, "AUF SENDUNG", Vector3(-1.3, 2.42, -hz - 0.13), 0.13, Models.CREAM)
	k.box(Vector3(0, 4.35, -0.5), Vector3(4.2, 0.75, 0.10), Color(0.24, 0.36, 0.54))
	_sign(site, "RADIO SAVANNE", Vector3(0, 4.35, -0.56), 0.46, Color(0.98, 0.84, 0.40))
	for sx: float in [-1.6, 1.6]:
		n.box(Vector3(sx, 3.95, -0.45), Vector3(0.08, 0.9, 0.08), Models.WOOD)
	# Mast
	var o := Vector3(3.9, 0, 1.6)
	k.box(o + Vector3(0, -0.05, 0), Vector3(1.7, 0.5, 1.7), Color(0.62, 0.58, 0.53))
	var top := 15.0
	for i in 10:
		var y := i * 1.5
		var r := lerpf(0.72, 0.16, y / top)
		var r2 := lerpf(0.72, 0.16, (y + 1.5) / top)
		var c := red if i % 2 == 0 else Models.CREAM
		for j in 3:
			var a := TAU * j / 3.0
			var b := TAU * (j + 1) / 3.0
			k.cyl(o + Vector3(cos(a) * r, y, sin(a) * r), o + Vector3(cos(a) * r2, y + 1.5, sin(a) * r2), 0.05, 0.05, c, 5)
			n.cyl(o + Vector3(cos(a) * r, y, sin(a) * r), o + Vector3(cos(b) * r2, y + 1.5, sin(b) * r2), 0.024, 0.024, c, 4)
	k.cyl(o + Vector3(0, top, 0), o + Vector3(0, top + 2.2, 0), 0.04, 0.02, Models.CREAM, 5)
	for y: float in [8.6, 11.4]:
		k.cyl(o + Vector3(-0.35, y, -0.35), o + Vector3(-0.62, y + 0.05, -0.62), 0.12, 0.55, Models.CREAM, 12)
	g.blob(o + Vector3(0, top + 2.3, 0), Vector3.ONE * 0.16, Color(1.0, 0.20, 0.12), 8, 5, 0.0)
	Buildings.stamp(n, "bench", Buildings.at(1.2, 0, -hz - 0.7))
	k.xf = was
	return [[s, Vector3(0, s.y * 0.5, 0)], [Vector3(1.7, 5.0, 1.7), o + Vector3(0, 2.5, 0)]]


## Solarwerk: zwei Reihen Module, Batteriehaus und Straßenlampen
static func _solar(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	k.box(Vector3(0, -0.13, 0.4), Vector3(9.6, 0.36, 6.4), Color(0.74, 0.66, 0.54))
	var out: Array = []
	for r in 2:
		var z := -1.4 + r * 2.5
		for i in 3:
			panel(k, n, Vector3(-3.35 + i * 2.35, 1.15, z), 2.2, 1.75, -0.45)
		for i in 4:
			var x := -4.4 + i * 2.35
			k.cyl(Vector3(x, 0, z - 0.6), Vector3(x, 0.85, z - 0.6), 0.05, 0.05, Models.STEEL, 6)
			k.cyl(Vector3(x, 0, z + 0.6), Vector3(x, 1.42, z + 0.6), 0.05, 0.05, Models.STEEL, 6)
			n.cyl(Vector3(x, 0.05, z + 0.6), Vector3(x, 0.8, z - 0.6), 0.03, 0.03, Models.STEEL.darkened(0.1), 4)
		out.append([Vector3(7.4, 1.6, 1.9), Vector3(-1.0, 0.8, z)])
	# Batteriehaus
	var o := Vector3(3.9, 0, 1.4)
	k.box(o + Vector3(0, 1.1, 0), Vector3(1.9, 2.6, 2.6), Color(0.94, 0.90, 0.80))
	k.box(o + Vector3(0, 2.48, 0), Vector3(2.3, 0.14, 3.0), Color(0.24, 0.52, 0.42), Vector3(0.05, 0, 0))
	n.box(o + Vector3(0, 0.4, 0), Vector3(1.94, 0.7, 2.64), Color(0.24, 0.52, 0.42))
	Buildings.door(n, Transform3D(Basis.IDENTITY, o + Vector3(0, 0, -1.3)), 0.95, 1.95, Color(0.24, 0.52, 0.42), Models.CREAM)
	for i in 4:
		n.box(o + Vector3(-0.98, 1.4 + i * 0.13, 0.2), Vector3(0.04, 0.05, 1.1), Models.STEEL.darkened(0.2))
	n.box(o + Vector3(0, 2.16, -1.36), Vector3(1.0, 0.26, 0.04), Color(0.98, 0.78, 0.20))
	_sign(site, "SOLARWERK", o + Vector3(0, 2.16, -1.39), 0.15, Models.DARK)
	out.append([Vector3(1.9, 2.6, 2.6), o + Vector3(0, 1.3, 0)])
	for q: Vector2 in [Vector2(-5.2, -3.4), Vector2(4.6, -3.6)]:
		_lamp(k, g, site, Vector3(q.x, 0, q.y))
		out.append([Vector3(0.25, 3.0, 0.25), Vector3(q.x, 1.5, q.y)])
	return out


## Gemeindehaus: große runde Halle unter einem doppelten Strohdach
static func _hall(k: MeshKit, n: MeshKit, g: MeshKit, site: BuildingSite) -> Array:
	var wall := Color(0.82, 0.56, 0.36)
	var paint := Color(0.94, 0.88, 0.74)
	k.cyl(Vector3(0, -0.3, 0), Vector3(0, 0.16, 0), 4.7, 4.6, Color(0.62, 0.52, 0.42), 20)
	k.cyl(Vector3(0, 0.1, 0), Vector3(0, 2.7, 0), 3.5, 3.45, wall, 20)
	# Muster rundherum
	n.band(Vector3(0, 0.75, 0), Vector3(0, 1.0, 0), 3.53, 3.53, paint, 28)
	n.band(Vector3(0, 1.75, 0), Vector3(0, 1.9, 0), 3.53, 3.53, Color(0.24, 0.30, 0.40), 28)
	for i in 28:
		var a := TAU * i / 28.0
		if absf(wrapf(a + PI * 0.5, -PI, PI)) < 0.34:
			continue
		n.box(Vector3(cos(a) * 3.53, 1.38, sin(a) * 3.53), Vector3(0.05, 0.34, 0.34), [paint, Color(0.24, 0.30, 0.40), Color(0.74, 0.28, 0.16)][i % 3], Vector3(PI * 0.25, -a, 0))
	for i in 14:
		var a := TAU * (i + 0.5) / 14.0
		if absf(wrapf(a + PI * 0.5, -PI, PI)) > 0.2:
			_post(k, Vector3(cos(a) * 4.3, 0.1, sin(a) * 4.3), 2.65, 0.10, Models.WOOD.darkened(0.05 * (i % 2)))
	k.cyl(Vector3(0, 2.45, 0), Vector3(0, 4.7, 0), 5.1, 2.0, Buildings.STRAW.darkened(0.08), 18, Buildings.STRAW.darkened(0.6))
	k.cyl(Vector3(0, 4.7, 0), Vector3(0, 5.3, 0), 1.7, 1.7, wall.darkened(0.15), 14)
	k.cyl(Vector3(0, 5.2, 0), Vector3(0, 7.0, 0), 2.4, 0.10, Buildings.STRAW.darkened(0.04), 14)
	Buildings.round_thatch(n, [[5.35, 2.42], [4.3, 3.15], [3.3, 3.9], [2.2, 4.7]], 22, 91)
	Buildings.round_thatch(n, [[2.65, 5.15], [1.7, 5.85], [0.0, 7.15]], 14, 92)
	n.cyl(Vector3(0, 7.0, 0), Vector3(0, 7.9, 0), 0.06, 0.03, Models.WOOD, 5)
	n.blob(Vector3(0, 7.5, 0), Vector3(0.18, 0.18, 0.18), Color(0.86, 0.62, 0.20), 8, 5, 0.0)
	# Offener Eingang, innen warm
	g.box(Vector3(0, 1.15, -3.50), Vector3(1.78, 2.1, 0.16), Color(0.20, 0.13, 0.09))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(sx * 1.0, 1.25, -3.55), Vector3(0.22, 2.4, 0.30), Models.WOOD.lightened(0.12))
		for y: float in [0.6, 1.2, 1.8]:
			n.box(Vector3(sx * 1.0, y, -3.72), Vector3(0.18, 0.22, 0.05), [paint, Color(0.74, 0.28, 0.16), Color(0.24, 0.30, 0.40)][int(y * 1.7) % 3])
		g.cyl(Vector3(sx * 1.22, 1.85, -3.62), Vector3(sx * 1.22, 2.08, -3.62), 0.08, 0.10, Color(1.0, 0.86, 0.56), 7)
		Buildings.stamp(n, "bench", Buildings.at(sx * 2.7, 0.1, -3.55, -sx * 0.6))
	k.box(Vector3(0, 2.52, -3.55), Vector3(2.5, 0.24, 0.34), Models.WOOD.lightened(0.06))
	n.box(Vector3(0, 2.05, -5.02), Vector3(2.9, 0.44, 0.07), paint)
	for sx: float in [-1.3, 1.3]:
		n.cyl(Vector3(sx, 2.2, -5.0), Vector3(sx, 2.46, -4.96), 0.02, 0.02, Models.DARK, 4)
	_sign(site, "GEMEINDEHAUS", Vector3(0, 2.05, -5.07), 0.29, Color(0.46, 0.20, 0.10))
	return [[Vector3(6.4, 3.0, 6.4), Vector3(0, 1.5, 0)], [Vector3(8.6, 3.0, 3.4), Vector3(0, 1.5, 0)], [Vector3(3.4, 3.0, 8.0), Vector3(0, 1.5, 0.3)]]
