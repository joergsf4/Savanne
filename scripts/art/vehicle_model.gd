class_name VehicleModel
extends Node3D
## Gemeinsame Bausteine aller Fahrzeuge: Lacke, Räder, Sitze, Armaturenbrett, Autoradio, Leuchten, Achsen.
## Vorne ist -Z, der Nullpunkt liegt auf Höhe der Radnaben in der Mitte des Radstands.

const CREAM := Color(0.95, 0.90, 0.77)
const BLACK := Color(0.075, 0.075, 0.08)
const TRIM := Color(0.14, 0.14, 0.15)
const STEEL := Color(0.62, 0.63, 0.64)
const CHROME := Color(0.88, 0.88, 0.86)
const ORANGE := Color(0.90, 0.42, 0.14)
const LEATHER := Color(0.52, 0.31, 0.18)
const WOOD := Color(0.50, 0.32, 0.18)
const RUST := Color(0.30, 0.20, 0.15)
const TAN := Color(0.80, 0.67, 0.48)
const RED := Color(0.80, 0.16, 0.12)
const BLUE := Color(0.16, 0.38, 0.52)
const LENS := Color(0.93, 0.95, 0.96)
const TAIL := Color(0.72, 0.05, 0.04)
const AMBER := Color(0.98, 0.52, 0.08)
const PLATE := "HA 060"

const GLYPHS := {
	"A": "010101111101101", "B": "110101110101110", "C": "111100100100111", "D": "110101101101110", "E": "111100110100111", "F": "111100110100100", "H": "101101111101101", "I": "111010010010111",
	"J": "001001001101111", "K": "101101110101101", "L": "100100100100111", "M": "101111111101101", "N": "110101101101101", "O": "111101101101111", "P": "111101111100100", "R": "110101110101101",
	"S": "111100111001111", "T": "111010010010010", "U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "Y": "101101010010010", "Z": "111001010100111",
	"6": "111100111101111", "0": "111101101101111", "4": "101101111001001", "-": "000000111000000", " ": "000000000000000",
}

static var _mats: Dictionary = {}

# Farben und Maße des einzelnen Fahrzeugs
var paint := Color(0.38, 0.54, 0.44)
var paint_d := Color(0.27, 0.39, 0.32)
var seat_col := LEATHER
var x_out := 0.86             ## halbe Breite an der Gürtellinie
var x_top := 0.765            ## halbe Breite an der Dachkante
var y_belt := 0.93
var y_roof := 1.47

var glass := MeshInstance3D.new()
var steering := Node3D.new()
var axles: Array[Node3D] = []
var _steer_tilt := -0.45
var _steer_turn := 7.0
var _xf := Transform3D.IDENTITY   ## Verschiebung für die nächsten Teile
var _dash_at := Vector3.ZERO      ## Armaturenbrett gegenüber dem Geländewagen
var _antenna: Node3D
var _liner: StandardMaterial3D
var _dangle: Array[Node3D] = []   ## Würfel am Spiegel
var _nod: Node3D                  ## Kopf der Wackelgiraffe
var _swing := Vector2.ZERO
var _swing_v := Vector2.ZERO
var _nod_a := Vector2.ZERO
var _nod_v := Vector2.ZERO
var _radio_lit: StandardMaterial3D
var _radio_txt: Array[Label3D] = []
var _needles: Dictionary = {}
var _kits: Dictionary = {}
var _lenses: Dictionary = {}      ## head, far, tail, rev, amber, dash: je ein Baukasten
var _glow: Dictionary = {}        ## dazu das leuchtende Material
var _panes := MeshKit.new()
var high := false                 ## Fernlicht an
var _inst: Dictionary = {}        ## Baukasten -> sichtbares Netz
var _shut: Dictionary = {}        ## Netze mit geschlossenen Türen
var _ajar: Dictionary = {}        ## Karosserie ohne Türblätter
var _leaves: Array[Node3D] = []   ## je Tür ein bewegliches Blatt
var _swing_k := PackedFloat32Array()
var _is_open := false
var _lamp_inst: Dictionary = {}   ## Lampengläser -> sichtbares Netz
var _pane_q: Array[Array] = []    ## Ecken jeder Scheibe
var _tags: Dictionary = {}        ## lösbare Teile: r = Dreiecke je Baukasten, at/size = Lage, hinge/turn = wie es hängt
var _from: Dictionary = {}
var _solids: Array[Vector4] = []  ## starre Teile: Stelle, an der sie sitzen, und Größe der Auflage
var _solid_from: Dictionary = {}
var _work: Bodywork


func _init() -> void:
	_panes.jitter = 0.0
	for q: Array in [["head", Color(1.0, 0.90, 0.68)], ["far", Color(1.0, 0.93, 0.76)], ["tail", Color(1.0, 0.06, 0.03)], ["rev", Color(1.0, 0.97, 0.90)], ["amber", Color(1, 0.5, 0.1)], ["dash", Color(1.0, 0.62, 0.28)]]:
		_glow[q[0]] = _emissive(Color.WHITE, q[1])
	_build()
	for kind: String in _kits:
		_inst[kind] = _mesh(_kits[kind], mat(kind))
		add_child(_inst[kind])
	for kind: String in _lenses:
		_lamp_inst[kind] = _mesh(_lenses[kind], _glow[kind])
		add_child(_lamp_inst[kind])
	_finish_glass()


## Hier setzt jedes Fahrzeug seine Teile zusammen.
func _build() -> void:
	pass


# --- Schäden ---------------------------------------------------------------

## Was zwischen _begin und _end gebaut wird, gehört zu einem Teil, das sich lösen kann
func _begin() -> void:
	_from.clear()
	for k: String in _kits:
		_from[k] = (_kits[k] as MeshKit).v.size()
	for k: String in _lenses:
		_from["lens:" + k] = (_lenses[k] as MeshKit).v.size()


func _end(part: String, at := Vector3.ZERO, size := Vector3.ZERO, hinge := Vector3.ZERO, turn := Vector3.ZERO) -> void:
	if not _tags.has(part):
		_tags[part] = {"r": {}, "at": at, "size": size, "hinge": hinge, "turn": turn}
	var r: Dictionary = _tags[part].r
	for pre: String in ["", "lens:"]:
		var src := _kits if pre == "" else _lenses
		for k: String in src:
			var a := int(_from.get(pre + k, 0))
			var b := (src[k] as MeshKit).v.size()
			if b > a:
				if not r.has(pre + k):
					r[pre + k] = []
				(r[pre + k] as Array).append(Vector2i(a, b))


## Was zwischen _solid und _solid_end gebaut wird, ist starr: Gummi und massiver Stahl
## verrücken bei einem Treffer als Ganzes, sie verbeulen nicht.
func _solid() -> void:
	_solid_from.clear()
	for k: String in _kits:
		_solid_from[k] = (_kits[k] as MeshKit).v.size()


## at = wo das Teil am Wagen sitzt, r = wie groß die Auflage ist. Mehr als acht Teile kennt der Shader nicht.
func _solid_end(at: Vector3, r: float) -> void:
	assert(_solids.size() < 8)
	at = _xf * at
	_solids.append(Vector4(at.x, at.y, at.z, r))
	var a := 1.0 - _solids.size() / 16.0
	for k: String in _kits:
		var c: PackedColorArray = (_kits[k] as MeshKit).c
		for i in range(int(_solid_from.get(k, 0)), c.size()):
			c[i].a = a
		(_kits[k] as MeshKit).c = c


## Schäden zeigen; heile Fahrzeuge kostet das nichts
func wear(d: Damage) -> void:
	if _work == null:
		if d.empty():
			return
		_work = Bodywork.new(self)
	_work.wear(d)


## Je Bild: Netze nachziehen, Loses klappern lassen
func wear_step(dt: float, jolt: float, speed: float) -> void:
	if _work != null:
		_work.step()
		_work.swing(dt, jolt, speed)


func tint(dirt: float, wet: float) -> void:
	set_dirt(dirt, wet)
	if _work != null:
		_work.set_dirt(dirt, wet)


## Scheiben im Umkreis eines Treffers
func panes_near(p: Vector3, r: float) -> Array[int]:
	var o: Array[int] = []
	for i in _pane_q.size():
		var q: Array = _pane_q[i]
		var best := INF
		for a: Vector3 in [Geometry3D.get_closest_point_to_segment(p, q[0], q[1]), Geometry3D.get_closest_point_to_segment(p, q[1], q[2]), Geometry3D.get_closest_point_to_segment(p, q[2], q[3]), Geometry3D.get_closest_point_to_segment(p, q[3], q[0]), (q[0] + q[2]) * 0.5]:
			best = minf(best, p.distance_to(a))
		if best < r:
			o.append(i)
	return o


## Die Frontscheibe, -1 wenn es keine gibt
func windscreen() -> int:
	var o := -1
	var z := INF
	for i in _pane_q.size():
		var q: Array = _pane_q[i]
		if absf((q[1] - q[0]).x) > 1.0 and (q[0] as Vector3).z < z:
			z = q[0].z
			o = i
	return o


## Scheiben, deren Rahmen sich stärker verzogen hat, als Glas mitmacht
func panes_strained(d: Damage) -> Array[int]:
	if _work == null:
		_work = Bodywork.new(self)
	_work.dmg = d
	var o: Array[int] = []
	for i in _pane_q.size():
		if _work.strain(i) > Bodywork.BRITTLE:
			o.append(i)
	return o


## Verbundglas hält gesprungen zusammen, die übrigen Scheiben zerspringen in Krümel.
## Die kleine Scheibe des Motorrads ist aus Kunststoff und reißt auch nur.
func laminated(i: int) -> bool:
	return i == windscreen() or self is BikeModel


func loose_near(p: Vector3, r: float) -> Array[String]:
	var o: Array[String] = []
	for n: String in _tags:
		var s: Vector3 = _tags[n].size
		if AABB((_tags[n].at as Vector3) - s * 0.5, s).grow(r).has_point(p):
			o.append(n)
	return o


## Das Teil als eigener Gegenstand, Nullpunkt in seiner Mitte
func scrap(n: String) -> Node3D:
	var root := Node3D.new()
	var x := _work.piece(n)
	x.position = -(_tags[n].at as Vector3)
	root.add_child(x)
	return root


## Teile, die das Modell selbst beweglich gebaut hat (Lenker des Motorrads)
func own_parts(_loose: Dictionary) -> void:
	pass


## Nach neuen Beulen passen die geschnittenen Türen nicht mehr
func recarve() -> void:
	if _leaves.is_empty():
		return
	var was := _swing_k.duplicate()
	for l in _leaves:
		l.queue_free()
	_leaves.clear()
	_shut.clear()
	_ajar.clear()
	_inst.erase("glass")
	_swing_k.clear()
	_is_open = false
	for i in was.size():
		if was[i] > 0.0:
			swing(i, was[i])


# --- Türen -----------------------------------------------------------------
# Geschlossen gehört jede Tür zum Blech und kostet nichts. Erst wenn jemand ein- oder aussteigt,
# wird sie aus denselben Dreiecken herausgeschnitten.

## Je Tür: cut = Umrisse in (z, y), an der Hecktür in (x, y); deep = Dicke quer dazu (Betrag von x, an der
## Hecktür z); whole = Kästen, deren Teile ganz mitgehen; hinge = Angel, turn = Winkel, slide = Weg einer Schiebetür
func _doors() -> Array[Dictionary]:
	return []


## Umriss des Fensterteils: Rahmen folgt der Neigung der Seitenscheibe
func _side_door(sx: float, low: PackedVector2Array, up: PackedVector2Array, x_in: float, turn: float) -> Dictionary:
	var z := INF
	for q in low:
		z = minf(z, q.x)
	return {"side": sx, "low": low, "up": up, "deep": Vector2(x_in, x_out + 0.045), "hinge": Vector3(sx * x_out, 0, z), "turn": sx * turn, "slide": Vector3.ZERO, "whole": [], "tail": false}


## Tür i öffnen: k = 0 zu, 1 offen
func swing(i: int, k: float) -> void:
	if _leaves.is_empty():
		_carve()
	if i < 0 or i >= _leaves.size():
		return
	_swing_k[i] = k
	var d: Dictionary = _leaves[i].get_meta("door")
	var e := k * k * (3.0 - 2.0 * k)
	var h: Vector3 = d.hinge
	var b := Basis(Vector3.UP, float(d.turn) * e)
	var o := h - b * h
	if d.slide != Vector3.ZERO:
		# Erst aus der Flucht heraus, dann nach hinten
		o = (d.slide as Vector3) * Vector3(smoothstep(0.0, 0.18, k), 0, smoothstep(0.10, 1.0, k))
	_leaves[i].transform = Transform3D(b, o)
	var any := false
	for v in _swing_k:
		any = any or v > 0.0
	for l in _leaves:
		l.visible = any
		if l.has_meta("glass"):
			(l.get_meta("glass") as Node3D).visible = glass.visible
	if any == _is_open:
		return
	_is_open = any
	if _work != null:
		_work.show_cracks(not any)
	for kind: String in _inst:
		(_inst[kind] as MeshInstance3D).mesh = (_ajar if any else _shut)[kind]


func door_count() -> int:
	return _doors().size()


func _carve() -> void:
	var ds := _doors()
	if ds.is_empty():
		return
	var kits := _kits.duplicate()
	kits["glass"] = _panes
	if _work != null:
		_work.finish()
		for kind: String in kits:
			kits[kind] = _work.current(kind)
	_inst["glass"] = glass
	var parts: Array[Dictionary] = []
	for d in ds:
		d["planes"] = [d.low, d.up].filter(func(q: PackedVector2Array) -> bool: return not q.is_empty()).map(func(q: PackedVector2Array) -> Array[Vector3]: return _planes(q))
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q: Vector2 in Array(d.low as PackedVector2Array) + Array(d.up as PackedVector2Array):
			lo = lo.min(q)
			hi = hi.max(q)
		d["lo"] = lo
		d["hi"] = hi
		parts.append({})
	for kind: String in kits:
		var src: MeshKit = kits[kind]
		var body := _kit()
		var out: Array[MeshKit] = []
		for d in ds:
			out.append(_kit())
		var from := 0
		var n := src.v.size()
		var i := 0
		while i < n:
			var a := src.v[i]
			var b := src.v[i + 1]
			var c := src.v[i + 2]
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			var rest: Array[PackedVector3Array] = []
			for j in ds.size():
				var d := ds[j]
				var took := false
				for w: AABB in d.whole:
					if w.has_point(lo) and w.has_point(hi):
						took = true
						break
				if took:
					_copy(body, src, from, i)
					from = i + 3
					_copy(out[j], src, i, i + 3)
					break
				if d.tail:
					if hi.z < d.deep.x or lo.z > d.deep.y or hi.x < d.lo.x or lo.x > d.hi.x or hi.y < d.lo.y or lo.y > d.hi.y:
						continue
				else:
					var near := lo.x if d.side > 0.0 else -hi.x
					var far := hi.x if d.side > 0.0 else -lo.x
					if far < d.deep.x or near > d.deep.y or hi.z < d.lo.x or lo.z > d.hi.x or hi.y < d.lo.y or lo.y > d.hi.y:
						continue
				if from <= i:
					_copy(body, src, from, i)
					from = i + 3
					rest = [PackedVector3Array([a, b, c])]
				# Große Bleche reichen über mehrere Türen: Was hier übrig bleibt, geht an die nächste
				rest = _slice(d, rest, src.n[i], src.c[i], out[j])
			for piece in rest:
				_fan(body, piece, src.n[i], src.c[i])
			i += 3
		_copy(body, src, from, n)
		if kind == "paint":
			for j in ds.size():
				_jamb(ds[j], body, out[j])
		_shut[kind] = (_inst[kind] as MeshInstance3D).mesh
		_ajar[kind] = body.commit()
		for j in ds.size():
			parts[j][kind] = out[j]
	for j in ds.size():
		var l := Node3D.new()
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		l.set_meta("door", ds[j])
		l.visible = false
		var tr: MeshKit = parts[j]["trim"]
		_sash(ds[j], tr)
		for kind: String in parts[j]:
			var k: MeshKit = parts[j][kind]
			if k.v.is_empty():
				continue
			var mi := _mesh(k, (_inst[kind] as MeshInstance3D).material_override)
			if kind == "glass":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				l.set_meta("glass", mi)
			l.add_child(mi)
		add_child(l)
		_leaves.append(l)
	_swing_k.resize(ds.size())


static func _copy(to: MeshKit, src: MeshKit, a: int, b: int) -> void:
	if b > a:
		to.v.append_array(src.v.slice(a, b))
		to.n.append_array(src.n.slice(a, b))
		to.c.append_array(src.c.slice(a, b))


## Halbebenen eines konvexen Umrisses, innen negativ
static func _planes(p: PackedVector2Array) -> Array[Vector3]:
	var o: Array[Vector3] = []
	var mid := Vector2.ZERO
	for q in p:
		mid += q / p.size()
	for i in p.size():
		var a := p[i]
		var m := (p[(i + 1) % p.size()] - a).normalized().orthogonal()
		if m.dot(mid - a) > 0.0:
			m = -m
		o.append(Vector3(m.x, m.y, -m.dot(a)))
	return o


## Flächenstücke am Türumriss teilen: innen kommt ans Türblatt, der Rest zurück
func _slice(d: Dictionary, from: Array[PackedVector3Array], n: Vector3, col: Color, leaf: MeshKit) -> Array[PackedVector3Array]:
	var side: float = d.side
	var tail: bool = d.tail
	var rest := from
	for pl: Array[Vector3] in d.planes:
		var next: Array[PackedVector3Array] = []
		for piece in rest:
			var cur := piece
			for i in pl.size() + 2:
				var f := PackedFloat32Array()
				var inside := 0
				for q in cur:
					var e := 0.0
					if i < pl.size():
						e = pl[i].x * (q.x if tail else q.z) + pl[i].y * q.y + pl[i].z
					else:
						var w := q.z if tail else q.x * side
						e = d.deep.x - w if i == pl.size() else w - d.deep.y
					f.append(e)
					inside += int(e <= 0.0001)
				if inside == cur.size():
					continue
				if inside == 0:
					next.append(cur)
					cur = PackedVector3Array()
					break
				var ins := PackedVector3Array()
				var outs := PackedVector3Array()
				for j in cur.size():
					var k := (j + 1) % cur.size()
					if f[j] <= 0.0:
						ins.append(cur[j])
					else:
						outs.append(cur[j])
					if (f[j] <= 0.0) != (f[k] <= 0.0):
						var m := cur[j].lerp(cur[k], f[j] / (f[j] - f[k]))
						ins.append(m)
						outs.append(m)
				if outs.size() >= 3:
					next.append(outs)
				cur = ins
				if cur.size() < 3:
					break
			if cur.size() >= 3:
				_fan(leaf, cur, n, col)
		rest = next
	return rest


static func _fan(k: MeshKit, p: PackedVector3Array, n: Vector3, col: Color) -> void:
	for i in range(1, p.size() - 1):
		for q: Vector3 in [p[0], p[i], p[i + 1]]:
			k.v.append(q)
			k.n.append(n)
			k.c.append(col)


## Schnittflächen schließen: Falz an Türblatt und Rahmen
func _jamb(d: Dictionary, body: MeshKit, leaf: MeshKit) -> void:
	var p: PackedVector2Array = d.low
	var mid := Vector2.ZERO
	for q in p:
		mid += q / p.size()
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var m := (b - a).normalized().orthogonal()
		if m.dot(mid - a) > 0.0:
			m = -m
		var pt := func(q: Vector2, w: float) -> Vector3: return Vector3(q.x, q.y, w) if d.tail else Vector3(float(d.side) * w, q.y, q.x)
		var o := Vector3(m.x, m.y, 0) if d.tail else Vector3(0, m.y, m.x)
		var w0: float = d.deep.x
		var w1: float = float(d.deep.y) - 0.045
		leaf.quad_n(pt.call(a, w0), pt.call(b, w0), pt.call(b, w1), pt.call(a, w1), paint.darkened(0.12), o)
		body.quad_n(pt.call(a, w0), pt.call(b, w0), pt.call(b, w1), pt.call(a, w1), paint.darkened(0.30), -o)


## Schmaler Rahmen um die Türscheibe
func _sash(d: Dictionary, k: MeshKit) -> void:
	var p: PackedVector2Array = d.up
	if p.is_empty() or d.get("bare", false):
		return
	var pts: Array[Vector3] = []
	for q in p:
		var x := lerpf(x_out - 0.030, x_top - 0.012, clampf((q.y - y_belt) / (y_roof - y_belt), 0.0, 1.0))
		pts.append(Vector3(q.x, q.y, float(d.deep.y) - 0.065) if d.tail else Vector3(float(d.side) * x, q.y, q.x))
	pts.append(pts[0])
	k.tube(pts, 0.013, TRIM, 6)


## Der Fahrer; nur das Motorrad bringt einen eigenen mit
func rider() -> Node3D:
	return Node3D.new()


## Lage eines Rades: Ruhelage, Einfederung, Einschlag
func wheel_pose(rest: Vector3, comp: float, steer: float, _front_wheel: bool) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -steer), rest + Vector3(0, comp, 0))


## Die nächsten Teile um o versetzt bauen
func _shift(o: Vector3) -> void:
	_xf = Transform3D(Basis.IDENTITY, o)


static func mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/paint.gdshader")
	var v: Array = {"paint": [0.30, 0.0, 0.85], "trim": [0.62, 0.0, 0.0], "metal": [0.36, 0.75, 0.0], "chrome": [0.14, 0.95, 0.0], "rubber": [0.90, 0.0, 0.0], "cloth": [0.85, 0.0, 0.0]}[kind]
	m.set_shader_parameter("rough", v[0])
	m.set_shader_parameter("metal", v[1])
	m.set_shader_parameter("coat", v[2])
	_mats[kind] = m
	return m


static func set_dirt(dirt: float, wet: float) -> void:
	for k: String in ["paint", "trim", "metal", "chrome", "rubber"]:
		(mat(k) as ShaderMaterial).set_shader_parameter("dirt", dirt)
		(mat(k) as ShaderMaterial).set_shader_parameter("wet", wet)


static func _kit() -> MeshKit:
	var k := MeshKit.new()
	k.jitter = 0.0
	return k


static func _mesh(k: MeshKit, m: Material) -> MeshInstance3D:
	var mi := k.instance()
	mi.material_override = m
	return mi


func _k(kind: String) -> MeshKit:
	if not _kits.has(kind):
		_kits[kind] = _kit()
	var k: MeshKit = _kits[kind]
	k.xf = _xf
	return k


func _lens(kind: String) -> MeshKit:
	if not _lenses.has(kind):
		_lenses[kind] = _kit()
	var k: MeshKit = _lenses[kind]
	k.xf = _xf
	return k


func _pane(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col := Color(0.20, 0.30, 0.30, 0.34)) -> void:
	_panes.xf = _xf
	_panes.quad(a, b, c, d, col, Vector3(0, 1.1, 0.7) - _xf.origin)
	_pane_q.append([_xf * a, _xf * b, _xf * c, _xf * d])


## Seitenfenster in einem Zug, an den Säulen in einzelne Scheiben geteilt. a, b unten von vorn nach hinten, d, c oben.
func _side_panes(a: Vector3, b: Vector3, c: Vector3, d: Vector3, posts: Array) -> void:
	var lo := a
	var hi := d
	for z: float in posts:
		var x := a.lerp(b, (z - a.z) / (b.z - a.z))
		var y := d.lerp(c, (z - d.z) / (c.z - d.z))
		_pane(lo, x, y, hi)
		lo = x
		hi = y
	_pane(lo, b, c, hi)


static func _emissive(col: Color, glow: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = col
	m.roughness = 0.12
	m.metallic = 0.1
	m.clearcoat_enabled = true
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 0.0
	return m


func _finish_glass() -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic = 0.25
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.mesh = _panes.commit()
	glass.material_override = m
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)


static func _arc(cz: float, r: float, y0: float, seg: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	var a0 := asin(y0 / r)
	for i in seg + 1:
		var a := PI - a0 - (PI - 2.0 * a0) * i / seg
		o.append(Vector2(cz + cos(a) * r, sin(a) * r))
	return o


## +1 oder -1, damit Kantennormalen des Profils nach außen zeigen
static func _winding(pr: PackedVector2Array) -> float:
	return 1.0 if not Geometry2D.is_polygon_clockwise(pr) else -1.0


## Profil einer Seitenwand: Unterkante mit ausgeschnittenen Radhäusern zwischen vorn und hinten
func _outline(front: Array, axes: Array, arch: float, y_sill: float, back: Array) -> PackedVector2Array:
	var pr := PackedVector2Array(front)
	for z: float in axes:
		pr.append_array(_arc(z, arch, y_sill, 12))
	pr.append_array(PackedVector2Array(back))
	return pr


## Seitenwand aus einem Stück samt Radhausschalen. In cabin (z von, bis) bleibt sie dünn.
func _flank(sx: float, pr: PackedVector2Array, axes: Array, arch: float, y_sill: float, col: Color, cabin: Vector2, x_in := 0.80, flare := true, flap := 0.0) -> void:
	var p := _k("paint")
	var t := _k("trim")
	p.extrude(pr, sx * x_in, sx * x_out, 0.022, col)
	# Vor und hinter der Kabine reicht die Wand weiter nach innen
	for i in pr.size():
		var e0 := pr[i]
		var e1 := pr[(i + 1) % pr.size()]
		var em := (e0 + e1) * 0.5
		if maxf(e0.x, e1.x) > cabin.x and minf(e0.x, e1.x) < cabin.y or axes.any(func(z: float) -> bool: return em.distance_to(Vector2(z, 0)) < arch + 0.01):
			continue
		var ed := e1 - e0
		p.quad_n(Vector3(sx * (x_in - 0.20), e0.y, e0.x), Vector3(sx * (x_in - 0.20), e1.y, e1.x), Vector3(sx * x_in, e1.y, e1.x), Vector3(sx * x_in, e0.y, e0.x), col, Vector3(0, -ed.x, ed.y) * _winding(pr))
	# Radhausschalen
	for cz: float in axes:
		var arc := _arc(cz, arch + 0.004, y_sill, 12)
		for i in arc.size() - 1:
			var a := arc[i]
			var b := arc[i + 1]
			var o := Vector3(0, - (a.y + b.y) * 0.5, cz - (a.x + b.x) * 0.5)
			t.quad_n(Vector3(sx * (x_in - 0.36), a.y, a.x), Vector3(sx * (x_in - 0.36), b.y, b.x), Vector3(sx * (x_in + 0.02), b.y, b.x), Vector3(sx * (x_in + 0.02), a.y, a.x), BLACK, o)
			if not flare:
				continue
			# Kotflügelverbreiterung
			var c := Vector2(cz, 0)
			var a2 := c + (a - c) * 1.115
			var b2 := c + (b - c) * 1.115
			var am := c + (a - c) * 1.03
			var bm := c + (b - c) * 1.03
			t.hexa([Vector3(sx * x_in, a.y, a.x), Vector3(sx * x_in, b.y, b.x), Vector3(sx * x_in, b2.y, b2.x), Vector3(sx * x_in, a2.y, a2.x),
				Vector3(sx * (x_out + 0.075), am.y, am.x), Vector3(sx * (x_out + 0.075), bm.y, bm.x), Vector3(sx * (x_out + 0.012), b2.y, b2.x), Vector3(sx * (x_out + 0.012), a2.y, a2.x)] as Array[Vector3], TRIM)
		var bolts: Array[Vector2] = [arc[3], arc[6], arc[9]]
		for q in bolts if flare else ([] as Array[Vector2]):
			var d := (q - Vector2(cz, 0)).normalized() * (arch + 0.039)
			_k("metal").cyl(Vector3(sx * (x_out + 0.035), d.y, cz + d.x), Vector3(sx * (x_out + 0.052), d.y, cz + d.x), 0.011, 0.011, STEEL, 6)
		# Schmutzfänger
		t.box(Vector3(sx * (x_in - 0.025), -0.02 + flap, cz + arch), Vector3(0.26, 0.34, 0.012), BLACK, Vector3(-0.08, 0, 0))


## Fensterpfosten zwischen Gürtellinie und Dach
func _pillar(sx: float, z0: float, z1: float, w0: float, w1: float) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for q: Array in [[y_belt - 0.01, z0, x_out - 0.012, w0], [y_roof, z1, x_top, w1]]:
		var y: float = q[0]
		var z: float = q[1]
		var x: float = q[2]
		var w: float = q[3]
		o.append_array([Vector3(sx * (x - 0.055), y, z - w * 0.5), Vector3(sx * x, y, z - w * 0.5), Vector3(sx * x, y, z + w * 0.5), Vector3(sx * (x - 0.055), y, z + w * 0.5)])
	return o


## Runde Motorhaube mit Kotflügelblechen
func _hood() -> void:
	var p := _k("paint")
	var t := _k("trim")
	_begin()
	# Haube: gewölbt, mit Mittelfeld
	var h0: Array[Vector3] = [Vector3(-0.66, 0.80, -1.975), Vector3(0.66, 0.80, -1.975), Vector3(0.70, 0.84, -0.84), Vector3(-0.70, 0.84, -0.84),
		Vector3(-0.585, 0.888, -1.90), Vector3(0.585, 0.888, -1.90), Vector3(0.63, 0.945, -0.84), Vector3(-0.63, 0.945, -0.84)]
	p.hexa(h0, paint)
	p.hexa([Vector3(-0.36, 0.885, -1.86), Vector3(0.36, 0.885, -1.86), Vector3(0.44, 0.940, -0.86), Vector3(-0.44, 0.940, -0.86),
		Vector3(-0.31, 0.915, -1.80), Vector3(0.31, 0.915, -1.80), Vector3(0.39, 0.972, -0.88), Vector3(-0.39, 0.972, -0.88)] as Array[Vector3], paint)
	# Lufthutze und Schlitze auf der Haube
	for i in 5:
		t.box(Vector3(0.0, 0.953 + i * 0.0045, -1.20 + i * 0.055), Vector3(0.34, 0.012, 0.022), BLACK, Vector3(-0.05, 0, 0))
	_end("hood", _xf * Vector3(0, 0.88, -1.41), Vector3(1.40, 0.18, 1.14), _xf * Vector3(0.60, 0.85, -0.84), Vector3(0.10, 0.03, 0.045))
	for sx: float in [-1.0, 1.0]:
		# Haubenscharniere, Halter und Fugen
		t.box(Vector3(sx * 0.50, 0.957, -0.85), Vector3(0.10, 0.018, 0.09), TRIM)
		_k("metal").box(Vector3(sx * 0.69, 0.850, -1.70), Vector3(0.05, 0.03, 0.10), STEEL)
		t.box(Vector3(sx * 0.665, 0.843, -1.40), Vector3(0.012, 0.012, 1.10), BLACK)
		# Riffelblech auf den Kotflügeln
		_k("metal").box(Vector3(sx * 0.765, 0.846, -1.38), Vector3(0.155, 0.010, 0.86), STEEL.darkened(0.25))
		for i in 9:
			_k("metal").box(Vector3(sx * 0.765, 0.854, -1.76 + i * 0.095), Vector3(0.11, 0.006, 0.018), STEEL, Vector3(0, 0.6 if i % 2 == 0 else -0.6, 0))
	# Windlauf
	t.box(Vector3(0, 0.935, -0.835), Vector3(1.40, 0.03, 0.10), BLACK)


## Bug mit Grill, runden Scheinwerfern, Rammschutz und Winde
func _front(brand: String) -> void:
	var p := _k("paint")
	var t := _k("trim")
	var c := _k("chrome")
	var m := _k("metal")
	# Bug mit eingelassenem Grill
	p.box(Vector3(0, 0.74, -1.945), Vector3(1.24, 0.13, 0.09), paint)
	p.box(Vector3(0, 0.315, -1.945), Vector3(1.24, 0.13, 0.09), paint)
	for sx: float in [-1.0, 1.0]:
		p.box(Vector3(sx * 0.545, 0.53, -1.945), Vector3(0.15, 0.32, 0.09), paint)
		p.box(Vector3(sx * 0.63, 0.53, -1.93), Vector3(0.06, 0.55, 0.10), paint)
	t.box(Vector3(0, 0.53, -1.92), Vector3(0.96, 0.32, 0.05), BLACK)
	for i in 5:
		t.box(Vector3(0, 0.410 + i * 0.060, -1.965), Vector3(0.62, 0.020, 0.045), TRIM.lightened(0.10), Vector3(0.45, 0, 0))
	for sx: float in [-1.0, 1.0]:
		t.box(Vector3(sx * 0.325, 0.53, -1.975), Vector3(0.026, 0.33, 0.05), TRIM)
	# Rahmen und Schriftzug
	c.box(Vector3(0, 0.700, -1.988), Vector3(0.66, 0.014, 0.016), CHROME)
	c.box(Vector3(0, 0.360, -1.988), Vector3(0.66, 0.014, 0.016), CHROME)
	_text(c, brand, Vector3(0, 0.545, -2.000), 0.030 if brand.length() < 5 else 0.0235, CHROME, true)
	for sx: float in [-1.0, 1.0]:
		var hp := Vector3(sx * 0.465, 0.545, -1.95)
		t.cyl(hp, hp + Vector3(0, 0, -0.045), 0.135, 0.135, BLACK, 18)
		c.ring(hp + Vector3(0, 0, -0.050), Vector3.BACK, 0.122, 0.013, CHROME, 20)
		# Blinker und Standlicht
		t.cyl(Vector3(sx * 0.735, 0.60, -1.98), Vector3(sx * 0.735, 0.60, -2.005), 0.052, 0.052, BLACK, 12)
		t.cyl(Vector3(sx * 0.735, 0.47, -1.98), Vector3(sx * 0.735, 0.47, -2.005), 0.040, 0.040, BLACK, 12)
	# Stoßstange aus Stahl mit Schrägen
	_begin()
	t.hexa([Vector3(-0.62, 0.075, -2.10), Vector3(0.62, 0.075, -2.10), Vector3(0.62, 0.075, -2.02), Vector3(-0.62, 0.075, -2.02),
		Vector3(-0.70, 0.27, -2.15), Vector3(0.70, 0.27, -2.15), Vector3(0.70, 0.27, -2.00), Vector3(-0.70, 0.27, -2.00)] as Array[Vector3], TRIM)
	for sx: float in [-1.0, 1.0]:
		t.hexa([Vector3(sx * 0.60, 0.12, -2.10), Vector3(sx * 0.86, 0.17, -2.00), Vector3(sx * 0.86, 0.17, -1.93), Vector3(sx * 0.60, 0.12, -2.00),
			Vector3(sx * 0.68, 0.27, -2.15), Vector3(sx * 0.93, 0.27, -2.02), Vector3(sx * 0.93, 0.27, -1.93), Vector3(sx * 0.68, 0.27, -2.00)] as Array[Vector3], TRIM)
		# Bergeösen mit Schäkel
		m.box(Vector3(sx * 0.44, 0.17, -2.16), Vector3(0.026, 0.09, 0.09), STEEL.darkened(0.3))
		m.ring(Vector3(sx * 0.44, 0.125, -2.205), Vector3.RIGHT, 0.042, 0.011, ORANGE, 12)
		# Zusatzscheinwerfer auf dem Bügel
		t.cyl(Vector3(sx * 0.25, 0.80, -2.115), Vector3(sx * 0.25, 0.80, -2.185), 0.080, 0.098, BLACK, 16)
		c.ring(Vector3(sx * 0.25, 0.80, -2.188), Vector3.BACK, 0.094, 0.009, CHROME, 18)
		t.tube([Vector3(sx * 0.33, 0.25, -2.10), Vector3(sx * 0.33, 0.60, -2.12), Vector3(sx * 0.27, 0.70, -2.12), Vector3(0, 0.70, -2.12)] as Array[Vector3], 0.024, BLACK, 8)
		t.tube([Vector3(sx * 0.33, 0.58, -2.12), Vector3(sx * 0.33, 0.50, -1.97)] as Array[Vector3], 0.016, BLACK, 6)
	_end("bumper", _xf * Vector3(0, 0.30, -2.10), Vector3(1.86, 0.45, 0.30), _xf * Vector3(-0.80, 0.24, -1.96), Vector3(0, 0.05, -0.13))
	# Winde: Trommel mit aufgewickeltem Seil, Motor, Seilfenster
	_solid()
	t.box(Vector3(0, 0.285, -2.14), Vector3(0.60, 0.022, 0.30), TRIM)
	for i in 9:
		m.cyl(Vector3(-0.128 + i * 0.032, 0.37, -2.15), Vector3(-0.098 + i * 0.032, 0.37, -2.15), 0.058 + 0.006 * (i % 2), 0.058 + 0.006 * (i % 2), ORANGE.darkened(0.12), 12)
	for sx: float in [-1.0, 1.0]:
		t.cyl(Vector3(sx * 0.150, 0.37, -2.15), Vector3(sx * 0.172, 0.37, -2.15), 0.085, 0.085, BLACK, 14)
		t.cyl(Vector3(sx * 0.172, 0.37, -2.15), Vector3(sx * 0.285, 0.37, -2.15), 0.066, 0.060, TRIM.lightened(0.06), 12)
	m.box(Vector3(0, 0.345, -2.300), Vector3(0.34, 0.020, 0.030), STEEL)
	m.box(Vector3(0, 0.425, -2.300), Vector3(0.34, 0.020, 0.030), STEEL)
	for sx: float in [-0.16, 0.16]:
		m.cyl(Vector3(sx, 0.345, -2.300), Vector3(sx, 0.425, -2.300), 0.017, 0.017, CHROME, 8)
		t.box(Vector3(sx, 0.33, -2.25), Vector3(0.02, 0.09, 0.10), TRIM)
	m.ring(Vector3(0.02, 0.33, -2.345), Vector3.RIGHT, 0.032, 0.010, ORANGE, 10)
	_solid_end(Vector3(0, 0.30, -2.10), 0.20)
	_begin()
	_plate(Vector3(0, 0.165, -2.135), true)
	_end("bumper")


func _front_lamps() -> void:
	var h := _lens("head")
	var am := _lens("amber")
	for sx: float in [-1.0, 1.0]:
		var hp := Vector3(sx * 0.465, 0.545, -1.995)
		h.cyl(hp, hp + Vector3(0, 0, -0.016), 0.117, 0.095, LENS, 18)
		h.cyl(hp + Vector3(0, 0, -0.016), hp + Vector3(0, 0, -0.027), 0.095, 0.045, LENS, 18)
		_begin()
		_lens("far").cyl(Vector3(sx * 0.25, 0.80, -2.185), Vector3(sx * 0.25, 0.80, -2.200), 0.088, 0.066, Color(1.0, 0.92, 0.66), 16)
		_end("bumper")
		h.cyl(Vector3(sx * 0.735, 0.47, -2.005), Vector3(sx * 0.735, 0.47, -2.015), 0.032, 0.026, LENS, 10)
		am.cyl(Vector3(sx * 0.735, 0.60, -2.005), Vector3(sx * 0.735, 0.60, -2.018), 0.044, 0.036, AMBER, 12)
		am.bevel(Vector3(sx * 0.866, 0.785, -0.94), Vector3(0.014, 0.034, 0.07), 0.004, AMBER)


## Rückleuchte: rot, gelb, weiß übereinander, samt Gehäuse
func _tail_lamp(c: Vector3) -> void:
	_k("trim").bevel(c + Vector3(0, 0, -0.022), Vector3(0.135, 0.42, 0.035), 0.012, BLACK)
	_lens("tail").bevel(c + Vector3(0, 0.115, 0), Vector3(0.108, 0.135, 0.018), 0.007, TAIL)
	_lens("amber").bevel(c + Vector3(0, -0.015, 0), Vector3(0.108, 0.100, 0.018), 0.007, Color(0.95, 0.48, 0.08))
	_lens("rev").bevel(c + Vector3(0, -0.125, 0), Vector3(0.108, 0.095, 0.018), 0.007, Color(0.90, 0.90, 0.88))


## Türverkleidung mit Holzleiste, Armlehne, Kurbel, Griff und Tasche
func _door_trim(sx: float, z: float, l: float, lo: float, handle := true) -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var h := _k("chrome")
	c.box(Vector3(sx * 0.792, (lo + 0.92) * 0.5, z), Vector3(0.016, 0.92 - lo, l), TAN)
	c.box(Vector3(sx * 0.780, 0.865, z), Vector3(0.012, 0.050, l - 0.02), WOOD)
	c.box(Vector3(sx * 0.786, 0.930, z), Vector3(0.050, 0.022, l), seat_col)
	if not handle:
		return
	if z < 0.0:
		z += 0.02
	c.bevel(Vector3(sx * 0.752, 0.735, z + 0.10), Vector3(0.062, 0.050, 0.34), 0.012, seat_col)
	c.box(Vector3(sx * 0.768, 0.46, z), Vector3(0.036, 0.18, 0.46), seat_col.darkened(0.12))
	h.cyl(Vector3(sx * 0.784, 0.665, z - 0.20), Vector3(sx * 0.760, 0.665, z - 0.20), 0.020, 0.016, CHROME, 12)
	h.cyl(Vector3(sx * 0.764, 0.665, z - 0.20), Vector3(sx * 0.758, 0.715, z - 0.25), 0.006, 0.006, CHROME, 6)
	t.blob(Vector3(sx * 0.748, 0.715, z - 0.25), Vector3.ONE * 0.013, BLACK, 8, 5, 0.0)
	h.box(Vector3(sx * 0.766, 0.800, z - 0.22), Vector3(0.012, 0.016, 0.11), CHROME)


## Armaturenbrett samt Holzleiste, Handschuhfach, Düsen, Instrumententräger und Pedalen
func _dashboard() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var h := _k("chrome")
	# Armaturenbrett mit Holzleiste
	t.hexa([Vector3(-0.785, 0.70, -0.79), Vector3(0.785, 0.70, -0.79), Vector3(0.785, 0.70, -0.56), Vector3(-0.785, 0.70, -0.56),
		Vector3(-0.785, 0.955, -0.79), Vector3(0.785, 0.955, -0.79), Vector3(0.785, 0.915, -0.60), Vector3(-0.785, 0.915, -0.60)] as Array[Vector3], TRIM.lightened(0.03))
	c.box(Vector3(0, 0.910, -0.596), Vector3(1.57, 0.022, 0.030), seat_col)
	c.box(Vector3(0, 0.845, -0.575), Vector3(1.57, 0.066, 0.014), WOOD)
	# Handschuhfach mit Aufkleber, Haltegriff, Lüftungsdüsen
	t.box(Vector3(0.50, 0.755, -0.560), Vector3(0.42, 0.090, 0.012), TRIM.lightened(0.09))
	h.box(Vector3(0.50, 0.787, -0.550), Vector3(0.07, 0.012, 0.012), CHROME)
	c.cyl(Vector3(0.635, 0.752, -0.554), Vector3(0.635, 0.752, -0.551), 0.034, 0.034, ORANGE, 16)
	c.box(Vector3(0.635, 0.760, -0.550), Vector3(0.040, 0.008, 0.003), CREAM)
	c.box(Vector3(0.635, 0.746, -0.550), Vector3(0.005, 0.026, 0.003), CREAM)
	h.tube([Vector3(0.38, 0.845, -0.568), Vector3(0.38, 0.852, -0.535), Vector3(0.58, 0.852, -0.535), Vector3(0.58, 0.845, -0.568)] as Array[Vector3], 0.008, CHROME, 6)
	for x: float in [-0.70, 0.70]:
		h.ring(Vector3(x, 0.845, -0.565), Vector3.BACK, 0.028, 0.004, CHROME, 14, 4)
		t.cyl(Vector3(x, 0.845, -0.570), Vector3(x, 0.845, -0.564), 0.026, 0.026, BLACK, 14)
		for i in 3:
			t.box(Vector3(x, 0.833 + i * 0.012, -0.562), Vector3(0.044, 0.003, 0.004), TRIM.lightened(0.15))
	# Instrumententräger mit Tacho und Drehzahlmesser
	t.bevel(Vector3(-0.40, 0.955, -0.640), Vector3(0.36, 0.155, 0.13), 0.025, BLACK)
	for x: float in [-0.480, -0.320]:
		h.ring(Vector3(x, 0.955, -0.572), Vector3.BACK, 0.064, 0.005, CHROME, 24, 4)
	for i in 3:
		h.ring(Vector3(-0.02 + i * 0.105, 0.845, -0.563), Vector3.BACK, 0.031, 0.004, CHROME, 16, 4)
	# Pedale
	for q: Array in [[-0.52, 0.055], [-0.41, 0.07], [-0.29, 0.045]]:
		t.box(Vector3(q[0], 0.43, -0.665), Vector3(q[1], 0.09, 0.014), BLACK.lightened(0.05), Vector3(-0.5, 0, 0))
		h.cyl(Vector3(q[0], 0.46, -0.68), Vector3(q[0], 0.62, -0.76), 0.007, 0.007, STEEL, 5)
	var d := _lens("dash")
	for x: float in [-0.480, -0.320]:
		d.cyl(Vector3(x, 0.955, -0.578), Vector3(x, 0.955, -0.567), 0.062, 0.062, Color(0.93, 0.88, 0.74), 24)
	for i in 3:
		d.cyl(Vector3(-0.02 + i * 0.105, 0.845, -0.568), Vector3(-0.02 + i * 0.105, 0.845, -0.562), 0.029, 0.029, Color(0.93, 0.88, 0.74), 16)
	_dash_at = _xf.origin
	_dials()
	_car_radio()


func _console() -> void:
	var t := _k("trim")
	var c := _k("cloth")
	var h := _k("chrome")
	# Mittelkonsole, zwei Hebel mit Knauf
	t.bevel(Vector3(0, 0.50, -0.20), Vector3(0.22, 0.38, 0.70), 0.02, TRIM.lightened(0.02))
	for q: Array in [[Vector3(-0.03, 0.68, -0.40), Vector3(-0.05, 0.88, -0.34)], [Vector3(0.06, 0.68, -0.33), Vector3(0.07, 0.82, -0.28)]]:
		c.cyl(q[0], (q[0] as Vector3).lerp(q[1], 0.28), 0.034, 0.012, LEATHER.darkened(0.2), 8)
		h.cyl(q[0], q[1], 0.008, 0.007, CHROME, 6)
		c.blob(q[1], Vector3.ONE * 0.025, WOOD, 10, 6, 0.0)


## Ledersitz mit Nähten und Kopfstütze, sx = Mitte
func _seat(sx: float) -> void:
	var c := _k("cloth")
	c.box(Vector3(sx, 0.45, 0.06), Vector3(0.42, 0.28, 0.42), TRIM)
	c.bevel(Vector3(sx, 0.655, 0.04), Vector3(0.50, 0.15, 0.50), 0.035, seat_col)
	for i in 4:
		c.bevel(Vector3(sx - 0.165 + i * 0.11, 0.735, 0.03), Vector3(0.100, 0.026, 0.42), 0.010, seat_col.lightened(0.06))
	c.box(Vector3(sx, 0.95, 0.315), Vector3(0.48, 0.52, 0.10), seat_col, Vector3(0.14, 0, 0))
	for i in 4:
		c.box(Vector3(sx - 0.165 + i * 0.11, 0.95, 0.262), Vector3(0.096, 0.44, 0.030), seat_col.lightened(0.06), Vector3(0.14, 0, 0))
	c.bevel(Vector3(sx, 1.275, 0.365), Vector3(0.24, 0.13, 0.08), 0.02, seat_col.darkened(0.08))


func _steering_wheel(at := Vector3(-0.4, 0.895, -0.43), tilt := -0.45) -> void:
	var w := _kit()
	w.ring(Vector3.ZERO, Vector3.BACK, 0.172, 0.0115, WOOD, 40, 8)
	var wm := _kit()
	for i in 3:
		var a := -PI * 0.5 + TAU * i / 3.0
		wm.cyl(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.166, 0.009, 0.007, CHROME, 6)
	wm.cyl(Vector3(0, 0, -0.16), Vector3(0, 0, 0.012), 0.030, 0.034, BLACK, 16)
	wm.cyl(Vector3(0, 0, 0.012), Vector3(0, 0, 0.017), 0.022, 0.020, ORANGE, 16)
	steering.add_child(_mesh(w, mat("paint")))
	steering.add_child(_mesh(wm, mat("chrome")))
	steering.position = at
	_steer_tilt = tilt
	steering.rotation.x = tilt
	add_child(steering)


## Wo linke und rechte Hand das Lenkrad halten, in Fahrzeugkoordinaten
func rim() -> Array[Vector3]:
	return Folk.grips(steering.position, _steer_tilt, 0.172 * steering.scale.x)


## Lenkrad oder Lenker nachführen
func turn(steer: float) -> void:
	steering.rotation = Vector3(_steer_tilt, 0, -steer * _steer_turn)


## Heller Stoffhimmel, leuchtet tagsüber ein wenig
func _headliner(l: MeshKit) -> void:
	_liner = StandardMaterial3D.new()
	_liner.vertex_color_use_as_albedo = true
	_liner.vertex_color_is_srgb = true
	_liner.roughness = 1.0
	_liner.emission_enabled = true
	_liner.emission = Color(0.95, 0.84, 0.66)
	_liner.emission_energy_multiplier = 0.2
	add_child(_mesh(l, _liner))


func _inner_mirror() -> void:
	var t := _k("trim")
	var h := _k("chrome")
	# Innenspiegel
	t.cyl(Vector3(0, 1.44, -0.53), Vector3(0, 1.395, -0.505), 0.008, 0.008, BLACK, 6)
	t.bevel(Vector3(0, 1.375, -0.50), Vector3(0.21, 0.060, 0.025), 0.008, BLACK)
	h.box(Vector3(0, 1.375, -0.486), Vector3(0.19, 0.044, 0.003), Color(0.7, 0.8, 0.88))


func _map_and_glasses() -> void:
	var c := _k("cloth")
	var h := _k("trim")
	# Landkarte und Sonnenbrille auf dem Armaturenbrett (Ablage fällt nach hinten ab)
	var tilt := Vector3(0.218, 0, 0)
	for i in 4:
		c.box(Vector3(0.345 + i * 0.075, 0.9415 + (0.003 if i % 2 == 0 else 0.0), -0.69), Vector3(0.076, 0.003, 0.155), CREAM if i % 2 == 0 else CREAM.darkened(0.07), tilt + Vector3(0, 0, 0.05 if i % 2 == 0 else -0.05))
	for q: Array in [[Vector3(0.40, 0.9475, -0.70), Vector3(0.012, 0.002, 0.13), BLUE, 0.4], [Vector3(0.50, 0.9475, -0.695), Vector3(0.16, 0.002, 0.007), ORANGE, 0.3], [Vector3(0.54, 0.947, -0.67), Vector3(0.02, 0.002, 0.02), RED, 0.0]]:
		c.box(q[0], q[1], q[2], tilt + Vector3(0, q[3], 0))
	for x: float in [-0.028, 0.028]:
		h.cyl(Vector3(-0.13 + x, 0.934, -0.66), Vector3(-0.13 + x, 0.940, -0.659), 0.024, 0.024, BLACK, 12)
		h.box(Vector3(-0.13 + x * 1.8, 0.938, -0.70), Vector3(0.005, 0.005, 0.08), RUST, tilt)
	h.box(Vector3(-0.13, 0.939, -0.655), Vector3(0.02, 0.005, 0.005), RUST)


func _mug() -> void:
	var c := _k("cloth")
	# Emaillebecher mit Kaffee
	c.cyl(Vector3(0, 0.690, -0.02), Vector3(0, 0.765, -0.02), 0.033, 0.036, CREAM, 14, Color(0.20, 0.11, 0.06))
	c.ring(Vector3(0, 0.766, -0.02), Vector3.UP, 0.036, 0.003, BLUE, 14, 4)
	c.ring(Vector3(0.046, 0.728, -0.02), Vector3.BACK, 0.020, 0.004, CREAM, 10, 4)


func _two_way() -> void:
	var h := _k("trim")
	# Funkgerät mit Hörer und Spiralkabel
	h.bevel(Vector3(0.17, 0.665, -0.60), Vector3(0.21, 0.065, 0.13), 0.008, BLACK.lightened(0.04))
	for x: float in [0.095, 0.245]:
		h.cyl(Vector3(x, 0.665, -0.535), Vector3(x, 0.665, -0.518), 0.014, 0.012, CHROME, 10)
	h.bevel(Vector3(0.315, 0.665, -0.565), Vector3(0.052, 0.085, 0.036), 0.008, BLACK.lightened(0.07))
	for i in 3:
		h.box(Vector3(0.315, 0.650 + i * 0.012, -0.546), Vector3(0.032, 0.004, 0.003), TRIM.lightened(0.25))
	for i in 16:
		var f := i / 15.0
		h.ring(Vector3(lerpf(0.315, 0.19, f), 0.615 - sin(f * PI) * 0.075, -0.555), Vector3(1, 0.3, 0), 0.010, 0.0025, BLACK, 8, 3)
	_lens("dash").box(Vector3(0.17, 0.668, -0.5340), Vector3(0.075, 0.026, 0.003), Color(0.98, 0.62, 0.22))


func _blanket() -> void:
	var c := _k("cloth")
	# Gewebte Decke über dem Beifahrersitz
	var cloth: Array[Color] = [RED, ORANGE, CREAM, BLUE, CREAM, ORANGE, RED]
	for i in 7:
		c.box(Vector3(0.40, 1.105 - i * 0.052, 0.262 - i * 0.0073), Vector3(0.36, 0.053, 0.022), cloth[i], Vector3(0.14, 0, 0))
	c.box(Vector3(0.40, 1.205, 0.345), Vector3(0.36, 0.014, 0.13), RED, Vector3(0.14, 0, 0))
	for i in 9:
		c.box(Vector3(0.24 + i * 0.04, 0.752, 0.200), Vector3(0.007, 0.012, 0.055), CREAM)


## Plüschwürfel an zwei Schnüren
func _dice(at := Vector3(0, 1.350, -0.478), col := RED) -> void:
	for i in 2:
		var n := Node3D.new()
		n.position = at + Vector3(-0.012 + i * 0.024, 0, 0)
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var d := _kit()
		var l := 0.075 + i * 0.045
		var s := 0.046
		var body: Color = [col, CREAM][i]
		var dot: Color = [CREAM, col][i]
		var m := Vector3(-0.012 + i * 0.024, -l - s * 0.5, 0)
		d.cyl(Vector3.ZERO, Vector3(m.x, -l, 0), 0.0018, 0.0018, CREAM, 4)
		d.bevel(m, Vector3(s, s, s), 0.007, body)
		for q: Vector2 in ([Vector2(-1, -1), Vector2(1, 1), Vector2(0, 0), Vector2(-1, 1), Vector2(1, -1)] if i == 0 else [Vector2(-1, -1), Vector2(1, 1), Vector2(0, 0)]):
			var u := q * 0.0125
			for sz: float in [-1.0, 1.0]:
				d.cyl(m + Vector3(u.x, u.y, sz * s * 0.48), m + Vector3(u.x, u.y, sz * s * 0.515), 0.0045, 0.0045, dot, 8)
				d.cyl(m + Vector3(sz * s * 0.48, u.y, u.x), m + Vector3(sz * s * 0.515, u.y, u.x), 0.0045, 0.0045, dot, 8)
		n.rotation.y = 0.35 - i * 0.8
		n.add_child(_mesh(d, mat("cloth")))
		add_child(n)
		_dangle.append(n)


## Wackelgiraffe auf dem Armaturenbrett
func _giraffe(o := Vector3(0.12, 0.940, -0.70)) -> void:
	var yel := Color(0.93, 0.70, 0.30)
	var spot := Color(0.55, 0.30, 0.14)
	var g := _kit()
	g.cyl(o - Vector3(0, 0.008, 0), o + Vector3(0, 0.004, 0), 0.036, 0.034, WOOD.darkened(0.2), 14)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		g.cyl(o + Vector3(q.x * 0.018, 0, q.y * 0.009), o + Vector3(q.x * 0.016, 0.042, q.y * 0.008), 0.0042, 0.005, yel, 6)
	g.bevel(o + Vector3(0, 0.054, 0), Vector3(0.050, 0.028, 0.026), 0.006, yel)
	for q: Vector2 in [Vector2(-0.014, 0.058), Vector2(0.004, 0.050), Vector2(0.015, 0.060)]:
		g.box(o + Vector3(q.x, q.y, 0.0130), Vector3(0.009, 0.008, 0.002), spot)
	add_child(_mesh(g, mat("cloth")))
	_nod = Node3D.new()
	_nod.position = o + Vector3(-0.020, 0.062, 0)
	_nod.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var k := _kit()
	k.cyl(Vector3.ZERO, Vector3(-0.014, 0.075, 0), 0.0085, 0.006, yel, 7)
	k.bevel(Vector3(-0.024, 0.080, 0), Vector3(0.034, 0.016, 0.016), 0.004, yel)
	k.box(Vector3(-0.041, 0.078, 0), Vector3(0.006, 0.010, 0.013), spot)
	for sz: float in [-1.0, 1.0]:
		k.cyl(Vector3(-0.014, 0.086, sz * 0.005), Vector3(-0.012, 0.100, sz * 0.006), 0.0018, 0.0025, spot, 5)
		k.box(Vector3(-0.026, 0.083, sz * 0.0082), Vector3(0.004, 0.004, 0.002), BLACK)
		for y: float in [0.022, 0.048]:
			k.box(Vector3(-0.006 - y * 0.1, y, sz * 0.0068), Vector3(0.007, 0.010, 0.002), spot)
	_nod.add_child(_mesh(k, mat("cloth")))
	add_child(_nod)


## Autoradio unter den Rundinstrumenten: Skala, zwei Drehknöpfe, Stationstasten
func _car_radio() -> void:
	var c := Vector3(0.09, 0.757, -0.556) + _dash_at
	var k := _kit()
	k.bevel(c, Vector3(0.262, 0.078, 0.020), 0.005, CHROME)
	k.box(c + Vector3(0, 0, 0.009), Vector3(0.250, 0.066, 0.006), BLACK)
	for sx: float in [-1.0, 1.0]:
		k.cyl(c + Vector3(sx * 0.106, 0.002, 0.012), c + Vector3(sx * 0.106, 0.002, 0.030), 0.0150, 0.0130, CHROME, 16)
		k.box(c + Vector3(sx * 0.106, 0.010, 0.0305), Vector3(0.002, 0.008, 0.001), BLACK)
	for i in 5:
		k.bevel(c + Vector3(-0.066 + i * 0.033, -0.0245, 0.014), Vector3(0.028, 0.0095, 0.008), 0.002, CREAM.darkened(0.08))
	add_child(_mesh(k, mat("chrome")))
	_radio_lit = StandardMaterial3D.new()
	_radio_lit.albedo_color = Color(0.10, 0.07, 0.04)
	_radio_lit.emission_enabled = true
	_radio_lit.emission = Color(1.0, 0.58, 0.20)
	_radio_lit.emission_energy_multiplier = 0.0
	var g := _kit()
	g.box(c + Vector3(0, 0.0075, 0.0125), Vector3(0.172, 0.042, 0.001), CREAM)
	add_child(_mesh(g, _radio_lit))
	for q: Array in [[Vector3(-0.082, 0.0205, 0.0135), 30, HORIZONTAL_ALIGNMENT_LEFT], [Vector3(-0.082, 0.0005, 0.0135), 20, HORIZONTAL_ALIGNMENT_LEFT]]:
		var l := Label3D.new()
		l.position = c + (q[0] as Vector3)
		l.pixel_size = 0.00042
		l.font_size = q[1]
		l.outline_size = 0
		l.horizontal_alignment = q[2]
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.modulate = Color(1.0, 0.86, 0.58)
		l.double_sided = false
		l.visibility_range_end = 5.0
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		add_child(l)
		_radio_txt.append(l)


## Anzeige des Autoradios; lange Titel laufen durch
func set_radio(on: bool, mhz: String, station: String, info: String, reception: float) -> void:
	if _radio_txt.is_empty():
		return
	var flick := 1.0 if reception > 0.6 else 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02)
	_radio_lit.emission_energy_multiplier = 0.22 * flick if on else 0.0
	var a := "%s  %s" % [mhz.strip_edges(), station] if on else ""
	var b := info if on else ""
	if b.length() > 34:
		var loop := b + "   ***   "
		var s := int(Time.get_ticks_msec() / 220.0) % loop.length()
		b = (loop + loop).substr(s, 34)
	if _radio_txt[0].text != a:
		_radio_txt[0].text = a
	if _radio_txt[1].text != b:
		_radio_txt[1].text = b


## Zifferblattstriche und bewegliche Zeiger im Armaturenbrett
func _dials() -> void:
	var m := _kit()
	for q: Array in [["speed", Vector3(-0.480, 0.955, -0.566), 0.058, 14], ["rev", Vector3(-0.320, 0.955, -0.566), 0.058, 10], ["fuel", Vector3(-0.02, 0.845, -0.5615), 0.027, 0], ["hour", Vector3(0.085, 0.845, -0.5615), 0.027, 12], ["state", Vector3(0.19, 0.845, -0.5615), 0.027, 0]]:
		var kind: String = q[0]
		var c: Vector3 = (q[1] as Vector3) + _dash_at
		var r: float = q[2]
		var n: int = q[3]
		for i in (n + 1 if n > 0 else 5):
			var f := float(i) / (n if n > 0 else 4)
			var a := (TAU * f if kind == "hour" else (deg_to_rad(-135) + deg_to_rad(270) * f if n > 0 else deg_to_rad(-70) + deg_to_rad(140) * f))
			var big := i % 2 == 0
			m.box(c + Vector3(sin(a), cos(a), 0) * r * 0.86, Vector3(r * 0.05, r * (0.22 if big else 0.13), 0.0015), BLACK if not (kind == "rev" and i >= 8 or (kind == "fuel" or kind == "state") and i == 0) else Color(0.80, 0.14, 0.08), Vector3(0, 0, -a))
		_needle(kind, c + Vector3(0, 0, 0.002), r * (0.52 if kind == "hour" else 0.78), Color(0.85, 0.24, 0.10) if kind != "hour" else BLACK)
		if kind == "hour":
			_needle("minute", c + Vector3(0, 0, 0.003), r * 0.76, BLACK)
	add_child(_mesh(m, mat("cloth")))


func _needle(kind: String, c: Vector3, l: float, col: Color) -> void:
	var k := _kit()
	k.box(Vector3(0, l * 0.42, 0), Vector3(l * 0.075, l * 1.16, 0.0015), col)
	k.cyl(Vector3(0, 0, -0.001), Vector3(0, 0, 0.002), l * 0.13, l * 0.13, BLACK, 10)
	var n := Node3D.new()
	n.position = c
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.add_child(_mesh(k, mat("cloth")))
	add_child(n)
	_needles[kind] = n


## Anteile 0 bis 1; clock in Stunden
func set_dials(speed: float, rev: float, fuel: float, state: float, clock: float) -> void:
	if _needles.is_empty():
		return
	for q: Array in [["speed", speed, 135.0], ["rev", rev, 135.0], ["fuel", fuel, 70.0], ["state", state, 70.0]]:
		if not _needles.has(q[0]):
			continue
		var n: Node3D = _needles[q[0]]
		var h: float = deg_to_rad(q[2])
		n.rotation.z = lerpf(n.rotation.z, h - 2.0 * h * clampf(q[1], 0.0, 1.0), 0.2)
	if not _needles.has("hour"):
		return
	(_needles["hour"] as Node3D).rotation.z = -TAU * fmod(clock, 12.0) / 12.0
	(_needles["minute"] as Node3D).rotation.z = -TAU * fmod(clock, 1.0)


func _plate(c: Vector3, front: bool) -> void:
	var z := -1.0 if front else 1.0
	_k("paint").box(c, Vector3(0.36, 0.085, 0.012), CREAM)
	_text(_k("trim"), PLATE, c + Vector3(0, 0, z * 0.0075), 0.0108, BLACK, front)


## Blockschrift aus 3x5-Punkten
static func _text(k: MeshKit, s: String, c: Vector3, px: float, col: Color, front: bool) -> void:
	var dir := -1.0 if front else 1.0
	var width := s.length() * 4 - 1
	for i in s.length():
		var g: String = GLYPHS.get(s[i], GLYPHS[" "])
		for n in 15:
			if g[n] == "1":
				var x := (i * 4 + n % 3 - (width - 1) * 0.5) * px * dir
				var y := (2 - n / 3) * px
				k.box(c + Vector3(x, y, 0), Vector3(px * 1.01, px * 1.01, px * 0.5), col)


## Starrachse mit Differenzial, Blattfedern und Stoßdämpfern
func _axle(z: float, front: bool) -> void:
	var t := _kit()
	var m := _kit()
	var dx := 0.16 if front else 0.0
	t.cyl(Vector3(-0.64, 0, 0), Vector3(0.64, 0, 0), 0.042, 0.042, BLACK.lightened(0.05), 9)
	t.blob(Vector3(dx, 0, 0), Vector3(0.15, 0.135, 0.15), BLACK.lightened(0.08), 10, 6, 0.0)
	m.cyl(Vector3(dx, 0, 0.10 if front else -0.10), Vector3(dx * 0.6, 0.03, 0.96 if front else -0.96), 0.026, 0.026, STEEL.darkened(0.35), 8)
	for sx: float in [-1.0, 1.0]:
		# Blattfedern und Stoßdämpfer
		for i in 4:
			t.box(Vector3(sx * 0.50, 0.055 + i * 0.012, 0), Vector3(0.065, 0.011, 1.02 - i * 0.20), BLACK.lightened(0.04 * (i % 2)))
		m.cyl(Vector3(sx * 0.58, -0.02, 0.09), Vector3(sx * 0.53, 0.20, 0.13), 0.026, 0.026, ORANGE, 8)
		m.cyl(Vector3(sx * 0.53, 0.20, 0.13), Vector3(sx * 0.49, 0.40, 0.17), 0.014, 0.014, CHROME, 6)
		m.cyl(Vector3(sx * 0.63, 0, 0), Vector3(sx * 0.66, 0, 0), 0.13, 0.13, RUST, 12)
	if front:
		m.cyl(Vector3(-0.62, -0.05, -0.15), Vector3(0.62, -0.05, -0.15), 0.016, 0.016, STEEL, 6)
	var n := Node3D.new()
	n.add_child(_mesh(t, mat("trim")))
	n.add_child(_mesh(m, mat("metal")))
	n.position.z = z
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	axles.append(n)


## Peitschenantenne mit Wimpel
func _antenna_node(at := Vector3(-0.77, 0.85, -0.98), col := ORANGE) -> void:
	_antenna = Node3D.new()
	_antenna.position = at
	_antenna.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var t := _kit()
	t.cyl(Vector3.ZERO, Vector3(0, 0.07, 0), 0.020, 0.012, BLACK, 8)
	t.cyl(Vector3(0, 0.07, 0), Vector3(0, 1.30, 0), 0.006, 0.003, BLACK, 5)
	for s: float in [-1.0, 1.0]:
		t.tri_n(Vector3(0, 1.29, 0), Vector3(0, 1.13, 0), Vector3(0, 1.21, 0.27), col, Vector3(s, 0, 0))
	_antenna.add_child(_mesh(t, mat("cloth")))
	add_child(_antenna)


## Pro Bild: Achsen folgen den Rädern, Leuchten, Antenne, Schmutz.
func animate(left_f: float, right_f: float, left_r: float, right_r: float, accel: Vector3, t: float) -> void:
	for i in axles.size():
		var l := left_f if i == 0 else left_r
		var r := right_f if i == 0 else right_r
		axles[i].position.y = (l + r) * 0.5
		axles[i].rotation.z = atan2(r - l, 1.56)
	if _antenna != null:
		_antenna.rotation.x = lerpf(_antenna.rotation.x, clampf(accel.z * 0.018, -0.25, 0.25) + sin(t * 11.0) * 0.012, 0.15)
		_antenna.rotation.z = lerpf(_antenna.rotation.z, clampf(-accel.x * 0.018, -0.25, 0.25) + sin(t * 7.3) * 0.010, 0.15)
	# Würfel pendeln, der Giraffenkopf nickt
	var dt := minf(get_process_delta_time(), 0.033)
	var push := Vector2(clampf(accel.z, -9.0, 9.0), clampf(-accel.x, -9.0, 9.0))
	_swing_v += (push * 3.6 - _swing * 42.0 - _swing_v * 1.6) * dt
	_swing = (_swing + _swing_v * dt).limit_length(0.75)
	for i in _dangle.size():
		_dangle[i].rotation.x = _swing.x * (1.0 - i * 0.22)
		_dangle[i].rotation.z = _swing.y * (1.0 - i * 0.22) + (0.05 - i * 0.10)
	if _nod == null:
		return
	_nod_v += (Vector2(-push.x, -push.y) * 5.0 + Vector2(0, clampf(accel.y, -9.0, 9.0) * 4.0) - _nod_a * 160.0 - _nod_v * 3.0) * dt
	_nod_a = (_nod_a + _nod_v * dt).limit_length(0.45)
	_nod.rotation = Vector3(_nod_a.x, 0, _nod_a.y)


func set_lamps(on: bool, brake: float, reverse: bool, dark: bool) -> void:
	(_glow.head as StandardMaterial3D).emission_energy_multiplier = (7.0 if high else 4.5) if on else 0.0
	(_glow.far as StandardMaterial3D).emission_energy_multiplier = 7.0 if on and high else 0.0
	(_glow.tail as StandardMaterial3D).emission_energy_multiplier = 4.0 if brake > 0.05 else (1.1 if on else 0.0)
	(_glow.rev as StandardMaterial3D).emission_energy_multiplier = 2.5 if reverse else 0.0
	(_glow.dash as StandardMaterial3D).emission_energy_multiplier = 0.55 if on or dark else 0.0
	if _liner != null:
		_liner.emission_energy_multiplier = 0.02 if dark else 0.22


static func wheel(r: float, style := "") -> Node3D:
	match style:
		"spoke":
			return _wheel_spoke(r)
		"road":
			return _wheel_road(r)
		"heavy":
			return _wheel_heavy(r)
	var root := Node3D.new()
	var t := _kit()
	var hw := 0.125
	# Reifen: runde Schulter, Flanke, Profilblöcke
	t.band(Vector3(-hw * 0.82, 0, 0), Vector3(hw * 0.82, 0, 0), r * 0.955, r * 0.955, BLACK, 28)
	for sx: float in [-1.0, 1.0]:
		t.band(Vector3(sx * hw * 0.82, 0, 0), Vector3(sx * hw * 1.04, 0, 0), r * 0.955, r * 0.86, BLACK, 28)
		t.band(Vector3(sx * hw * 1.04, 0, 0), Vector3(sx * hw * 1.05, 0, 0), r * 0.86, r * 0.64, BLACK.lightened(0.035), 28)
		t.band(Vector3(sx * hw * 1.05, 0, 0), Vector3(sx * 0.045, 0, 0), r * 0.64, r * 0.62, BLACK, 28, -1.0)
		t.ring(Vector3(sx * hw * 1.055, 0, 0), Vector3.RIGHT, r * 0.76, 0.0035, CREAM, 28, 4)
	for i in 28:
		var a := TAU * i / 28.0
		var rot := Vector3(-a, 0, 0)
		var y := cos(a) * r * 0.965
		var z := -sin(a) * r * 0.965
		var alt := i % 2 == 0
		t.box(Vector3(-0.088, y, z), Vector3(0.082, 0.034, 0.056 if alt else 0.044), BLACK.lightened(0.02), rot)
		t.box(Vector3(0.088, y, z), Vector3(0.082, 0.034, 0.044 if alt else 0.056), BLACK.lightened(0.02), rot)
		var a2 := a + TAU / 56.0
		t.box(Vector3(0.022 if alt else -0.022, cos(a2) * r * 0.965, -sin(a2) * r * 0.965), Vector3(0.070, 0.034, 0.042), BLACK.lightened(0.02), Vector3(-a2, 0.35 if alt else -0.35, 0))
	root.add_child(_mesh(t, mat("rubber")))
	# Stahlfelge mit Lochkranz
	var p := _kit()
	var d := _kit()
	var m := _kit()
	for sx: float in [-1.0, 1.0]:
		p.ring(Vector3(sx * 0.117, 0, 0), Vector3.RIGHT, r * 0.635, 0.014, CREAM, 24, 6)
		d.cyl(Vector3(sx * 0.050, 0, 0), Vector3(sx * 0.072, 0, 0), r * 0.63, r * 0.63, BLACK, 24)
		# Speichenscheibe: acht Stege lassen dunkle Löcher frei
		p.cyl(Vector3(sx * 0.070, 0, 0), Vector3(sx * 0.105, 0, 0), r * 0.40, r * 0.33, CREAM, 20)
		for i in 10:
			var a := TAU * i / 10.0
			p.box(Vector3(sx * 0.084, cos(a) * r * 0.49, -sin(a) * r * 0.49), Vector3(0.028, r * 0.30, 0.062), CREAM, Vector3(-a, 0, 0))
		m.cyl(Vector3(sx * 0.100, 0, 0), Vector3(sx * 0.150, 0, 0), 0.058, 0.046, STEEL, 14)
		d.cyl(Vector3(sx * 0.150, 0, 0), Vector3(sx * 0.158, 0, 0), 0.034, 0.028, ORANGE, 12)
		for i in 6:
			var a := TAU * i / 6.0
			m.cyl(Vector3(sx * 0.104, cos(a) * 0.090, sin(a) * 0.090), Vector3(sx * 0.122, cos(a) * 0.090, sin(a) * 0.090), 0.013, 0.012, CHROME, 6)
	root.add_child(_mesh(p, mat("paint")))
	root.add_child(_mesh(d, mat("trim")))
	root.add_child(_mesh(m, mat("chrome")))
	return root


## Speichenrad des Motorrads mit Stollenreifen
static func _wheel_spoke(r: float) -> Node3D:
	var root := Node3D.new()
	var t := _kit()
	var m := _kit()
	var hw := 0.050
	t.band(Vector3(-hw * 0.7, 0, 0), Vector3(hw * 0.7, 0, 0), r * 0.955, r * 0.955, BLACK, 32)
	for sx: float in [-1.0, 1.0]:
		t.band(Vector3(sx * hw * 0.7, 0, 0), Vector3(sx * hw, 0, 0), r * 0.955, r * 0.88, BLACK, 32)
		t.band(Vector3(sx * hw, 0, 0), Vector3(sx * 0.024, 0, 0), r * 0.88, r * 0.775, BLACK.lightened(0.035), 32)
		m.band(Vector3(sx * 0.026, 0, 0), Vector3(sx * 0.026, 0, 0), r * 0.79, r * 0.725, CHROME, 32, sx)
		m.cyl(Vector3(sx * 0.022, 0, 0), Vector3(sx * 0.052, 0, 0), 0.058, 0.040, STEEL, 16)
	m.band(Vector3(-0.026, 0, 0), Vector3(0.026, 0, 0), r * 0.725, r * 0.725, CHROME, 32, -1.0)
	m.cyl(Vector3(-0.07, 0, 0), Vector3(0.07, 0, 0), 0.017, 0.017, STEEL.darkened(0.3), 8)
	for i in 30:
		var a := TAU * i / 30.0
		var rot := Vector3(-a, 0, 0)
		var o := Vector3(0, cos(a), -sin(a)) * r * 0.965
		if i % 2 == 0:
			t.box(o, Vector3(0.046, 0.030, 0.036), BLACK.lightened(0.02), rot)
		else:
			for sx: float in [-1.0, 1.0]:
				t.box(o + Vector3(sx * 0.034, 0, 0), Vector3(0.028, 0.032, 0.036), BLACK.lightened(0.02), rot)
	for i in 28:
		var a := TAU * i / 28.0
		var sx := 1.0 if i % 2 == 0 else -1.0
		var b := a + (0.42 if i % 4 < 2 else -0.42)
		m.cyl(Vector3(sx * 0.036, cos(a) * 0.050, sin(a) * 0.050), Vector3(sx * 0.008, cos(b) * r * 0.73, sin(b) * r * 0.73), 0.0024, 0.0024, CHROME, 4)
	# Bremsscheibe mit Löchern links, Zahnkranz rechts
	m.cyl(Vector3(-0.060, 0, 0), Vector3(-0.056, 0, 0), 0.115, 0.115, STEEL, 24)
	for i in 10:
		var a := TAU * i / 10.0
		t.cyl(Vector3(-0.0615, cos(a) * 0.092, sin(a) * 0.092), Vector3(-0.0545, cos(a) * 0.092, sin(a) * 0.092), 0.008, 0.008, BLACK, 6)
	root.add_child(_mesh(t, mat("rubber")))
	root.add_child(_mesh(m, mat("chrome")))
	return root


## Straßenreifen des Kleinbusses: flaches Profil, verchromte Radkappe
static func _wheel_road(r: float) -> Node3D:
	var root := Node3D.new()
	var t := _kit()
	var hw := 0.098
	t.band(Vector3(-hw * 0.86, 0, 0), Vector3(hw * 0.86, 0, 0), r * 0.978, r * 0.978, BLACK, 32)
	for sx: float in [-1.0, 1.0]:
		t.band(Vector3(sx * hw * 0.86, 0, 0), Vector3(sx * hw * 1.03, 0, 0), r * 0.978, r * 0.89, BLACK, 32)
		t.band(Vector3(sx * hw * 1.03, 0, 0), Vector3(sx * hw * 1.05, 0, 0), r * 0.89, r * 0.66, BLACK.lightened(0.035), 32)
		t.band(Vector3(sx * hw * 1.05, 0, 0), Vector3(sx * 0.04, 0, 0), r * 0.66, r * 0.64, BLACK, 32, -1.0)
		t.band(Vector3(sx * hw * 1.054, 0, 0), Vector3(sx * hw * 1.054, 0, 0), r * 0.84, r * 0.73, CREAM, 32, sx)
	for i in 36:
		var a := TAU * i / 36.0
		for q: Array in [[-0.062, 0.030], [-0.021, 0.034], [0.021, 0.034], [0.062, 0.030]]:
			t.box(Vector3(q[0], cos(a) * r * 0.978, -sin(a) * r * 0.978), Vector3(q[1], 0.016, 0.042), BLACK.lightened(0.02), Vector3(-a, 0.25 if float(q[0]) > 0.0 else -0.25, 0))
	root.add_child(_mesh(t, mat("rubber")))
	var p := _kit()
	var d := _kit()
	var m := _kit()
	for sx: float in [-1.0, 1.0]:
		m.ring(Vector3(sx * 0.092, 0, 0), Vector3.RIGHT, r * 0.655, 0.010, CHROME, 26, 6)
		d.cyl(Vector3(sx * 0.040, 0, 0), Vector3(sx * 0.060, 0, 0), r * 0.65, r * 0.65, BLACK, 26)
		p.cyl(Vector3(sx * 0.058, 0, 0), Vector3(sx * 0.080, 0, 0), r * 0.60, r * 0.50, CREAM, 26)
		for i in 12:
			var a := TAU * i / 12.0
			d.box(Vector3(sx * 0.071, cos(a) * r * 0.55, -sin(a) * r * 0.55), Vector3(0.016, 0.022, 0.034), BLACK, Vector3(-a, 0, 0))
		m.cyl(Vector3(sx * 0.080, 0, 0), Vector3(sx * 0.098, 0, 0), r * 0.38, r * 0.30, CHROME, 22)
		m.cyl(Vector3(sx * 0.098, 0, 0), Vector3(sx * 0.108, 0, 0), r * 0.30, r * 0.10, CHROME, 22)
		p.cyl(Vector3(sx * 0.107, 0, 0), Vector3(sx * 0.112, 0, 0), r * 0.13, r * 0.12, RED, 16)
	root.add_child(_mesh(p, mat("paint")))
	root.add_child(_mesh(d, mat("trim")))
	root.add_child(_mesh(m, mat("chrome")))
	return root


## Lastwagenrad mit grobem Pfeilprofil und Planetennabe
static func _wheel_heavy(r: float) -> Node3D:
	var root := Node3D.new()
	var t := _kit()
	var hw := 0.170
	t.band(Vector3(-hw * 0.84, 0, 0), Vector3(hw * 0.84, 0, 0), r * 0.925, r * 0.925, BLACK, 32)
	for sx: float in [-1.0, 1.0]:
		t.band(Vector3(sx * hw * 0.84, 0, 0), Vector3(sx * hw * 1.03, 0, 0), r * 0.925, r * 0.83, BLACK, 32)
		t.band(Vector3(sx * hw * 1.03, 0, 0), Vector3(sx * hw * 1.05, 0, 0), r * 0.83, r * 0.60, BLACK.lightened(0.035), 32)
		t.band(Vector3(sx * hw * 1.05, 0, 0), Vector3(sx * 0.05, 0, 0), r * 0.60, r * 0.57, BLACK, 32, -1.0)
		t.ring(Vector3(sx * hw * 1.05, 0, 0), Vector3.RIGHT, r * 0.70, 0.006, BLACK.lightened(0.08), 28, 4)
		for i in 20:
			var a := TAU * (i + (0.0 if sx > 0.0 else 0.5)) / 20.0
			t.box(Vector3(sx * 0.080, cos(a) * r * 0.945, -sin(a) * r * 0.945), Vector3(0.180, 0.062, 0.062), BLACK.lightened(0.02), Vector3(-a, sx * 0.55, 0))
			t.box(Vector3(sx * hw * 0.99, cos(a + 0.09) * r * 0.90, -sin(a + 0.09) * r * 0.90), Vector3(0.030, 0.085, 0.060), BLACK.lightened(0.02), Vector3(-a - 0.09, 0, 0))
	root.add_child(_mesh(t, mat("rubber")))
	var p := _kit()
	var d := _kit()
	var m := _kit()
	for sx: float in [-1.0, 1.0]:
		p.ring(Vector3(sx * 0.158, 0, 0), Vector3.RIGHT, r * 0.595, 0.017, CREAM, 26, 6)
		d.cyl(Vector3(sx * 0.050, 0, 0), Vector3(sx * 0.080, 0, 0), r * 0.585, r * 0.585, BLACK, 24)
		p.cyl(Vector3(sx * 0.078, 0, 0), Vector3(sx * 0.108, 0, 0), r * 0.47, r * 0.42, CREAM, 24)
		for i in 10:
			var a := TAU * i / 10.0
			d.cyl(Vector3(sx * 0.090, cos(a) * r * 0.385, sin(a) * r * 0.385), Vector3(sx * 0.1105, cos(a) * r * 0.385, sin(a) * r * 0.385), 0.024, 0.024, BLACK, 10)
			m.cyl(Vector3(sx * 0.106, cos(a + 0.31) * r * 0.30, sin(a + 0.31) * r * 0.30), Vector3(sx * 0.134, cos(a + 0.31) * r * 0.30, sin(a + 0.31) * r * 0.30), 0.014, 0.012, CHROME, 6)
		m.cyl(Vector3(sx * 0.100, 0, 0), Vector3(sx * 0.185, 0, 0), r * 0.24, r * 0.20, STEEL, 18)
		d.cyl(Vector3(sx * 0.185, 0, 0), Vector3(sx * 0.205, 0, 0), r * 0.15, r * 0.12, ORANGE, 14)
		for i in 6:
			var a := TAU * i / 6.0
			m.cyl(Vector3(sx * 0.184, cos(a) * r * 0.175, sin(a) * r * 0.175), Vector3(sx * 0.192, cos(a) * r * 0.175, sin(a) * r * 0.175), 0.009, 0.009, CHROME, 6)
	root.add_child(_mesh(p, mat("paint")))
	root.add_child(_mesh(d, mat("trim")))
	root.add_child(_mesh(m, mat("chrome")))
	return root


## Außenspiegel mit Arm: Fuß und Mitte des Gehäuses
func _mirror(foot: Vector3, at: Vector3, size := Vector2(0.15, 0.22)) -> void:
	_begin()
	_k("trim").tube([foot, foot.lerp(at, 0.7) + Vector3(0, 0.01, 0)] as Array[Vector3], 0.012, BLACK, 6)
	_k("trim").bevel(at, Vector3(size.x, size.y, 0.07), 0.018, BLACK)
	_k("chrome").box(at + Vector3(0, 0, 0.038), Vector3(size.x - 0.03, size.y - 0.035, 0.006), Color(0.75, 0.85, 0.92))
	_end("mirror_l" if at.x < 0.0 else "mirror_r", _xf * at, Vector3(size.x, size.y, 0.10), _xf * foot, Vector3(0.25, 0, -signf(at.x) * 1.05))


func _handle(x: float, y: float, z: float) -> void:
	_k("trim").bevel(Vector3(x, y, z), Vector3(0.030, 0.034, 0.15), 0.008, BLACK)
	_k("chrome").box(Vector3(x + signf(x) * 0.012, y + 0.004, z), Vector3(0.008, 0.012, 0.11), CHROME)


## Türfuge als schmaler Rahmen: z von/bis, y von/bis
func _door_gap(x: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var t := _k("trim")
	for z: float in [z0, z1]:
		t.box(Vector3(x, (y0 + y1) * 0.5, z), Vector3(0.008, y1 - y0, 0.012), BLACK)
	t.box(Vector3(x, y0, (z0 + z1) * 0.5), Vector3(0.008, 0.012, z1 - z0), BLACK)


func _wipers(y: float, z: float, tilt: float, xs: Array) -> void:
	var t := _k("trim")
	for x: float in xs:
		var a := Vector3(x + 0.40, y, z)
		var b := Vector3(x + 0.06, y + 0.06, z + 0.06 * tilt)
		t.cyl(a, b, 0.007, 0.005, BLACK, 5)
		t.cyl(b + Vector3(-0.20, -0.052, -0.052 * tilt - 0.004), b + Vector3(0.22, 0.060, 0.060 * tilt - 0.004), 0.007, 0.007, BLACK, 4)
		t.cyl(a - Vector3(0, 0.03, 0), a + Vector3(0, 0.01, 0), 0.018, 0.014, BLACK, 8)


## Schrift auf der Seitenwand, von außen lesbar
func _side_text(s: String, c: Vector3, px: float, col: Color, sx: float) -> void:
	var k := _k("paint")
	k.xf = _xf * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), c)
	_text(k, s, Vector3.ZERO, px, col, false)
	k.xf = _xf


## Runder Scheinwerfer mit Chromring, Mitte der Vorderkante
func _round_lamp(c: Vector3, r: float) -> void:
	_k("trim").cyl(c + Vector3(0, 0, 0.06), c, r * 1.12, r * 1.12, BLACK, 20)
	_k("chrome").ring(c + Vector3(0, 0, -0.004), Vector3.BACK, r * 1.02, r * 0.10, CHROME, 22)
	_lens("head").cyl(c, c + Vector3(0, 0, -0.016), r * 0.95, r * 0.80, LENS, 20)
	_lens("head").cyl(c + Vector3(0, 0, -0.016), c + Vector3(0, 0, -0.028), r * 0.80, r * 0.40, LENS, 20)


## Eckiger Scheinwerfer
func _box_lamp(c: Vector3, size: Vector2) -> void:
	_k("chrome").bevel(c + Vector3(0, 0, 0.012), Vector3(size.x + 0.030, size.y + 0.030, 0.03), 0.008, CHROME)
	_lens("head").bevel(c + Vector3(0, 0, -0.008), Vector3(size.x, size.y, 0.022), 0.008, LENS)
	for i in 5:
		_lens("head").box(c + Vector3((i - 2) * size.x * 0.19, 0, -0.020), Vector3(0.006, size.y * 0.86, 0.004), LENS.darkened(0.12))


## Umbau Dachträger: Korb, Lichtleiste, Kanister, Zeltrolle, Sandbleche.
static func rack() -> Node3D:
	var root := Node3D.new()
	var t := _kit()
	var p := _kit()
	var c := _kit()
	for z in 9:
		t.box(Vector3(0, 1.585, -0.38 + z * 0.29), Vector3(1.40, 0.018, 0.045), BLACK)
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.72, 1.69, -0.42), Vector3(sx * 0.72, 1.69, 1.98)] as Array[Vector3], 0.015, BLACK, 7)
		t.tube([Vector3(sx * 0.72, 1.585, -0.42), Vector3(sx * 0.72, 1.585, 1.98)] as Array[Vector3], 0.015, BLACK, 7)
		for z in 5:
			t.cyl(Vector3(sx * 0.72, 1.585, -0.42 + z * 0.6), Vector3(sx * 0.72, 1.69, -0.42 + z * 0.6), 0.010, 0.010, BLACK, 6)
	for z: float in [-0.42, 1.98]:
		t.tube([Vector3(-0.72, 1.69, z), Vector3(0.72, 1.69, z)] as Array[Vector3], 0.015, BLACK, 7)
	t.bevel(Vector3(0, 1.655, -0.47), Vector3(1.10, 0.07, 0.06), 0.012, BLACK)
	for i in 9:
		p.box(Vector3(-0.48 + i * 0.12, 1.655, -0.502), Vector3(0.095, 0.045, 0.006), Color(0.95, 0.95, 0.90))
	for i in 2:
		p.bevel(Vector3(0.36 + i * 0.20, 1.76, 1.72), Vector3(0.16, 0.33, 0.34), 0.03, Color(0.30, 0.36, 0.22) if i == 0 else Color(0.70, 0.18, 0.12))
		t.cyl(Vector3(0.36 + i * 0.20, 1.925, 1.64), Vector3(0.36 + i * 0.20, 1.955, 1.64), 0.024, 0.024, BLACK, 8)
	c.cyl(Vector3(-0.60, 1.72, 1.72), Vector3(0.14, 1.72, 1.72), 0.125, 0.125, Color(0.76, 0.62, 0.40), 12, Color(0.62, 0.48, 0.30))
	for x: float in [-0.45, -0.02]:
		c.cyl(Vector3(x, 1.72, 1.72), Vector3(x + 0.035, 1.72, 1.72), 0.130, 0.130, LEATHER, 12)
	for i in 2:
		p.box(Vector3(-0.42, 1.615 + i * 0.030, 0.55), Vector3(0.32, 0.018, 1.25), ORANGE)
		for z in 7:
			t.box(Vector3(-0.42, 1.627 + i * 0.030, 0.02 + z * 0.175), Vector3(0.20, 0.008, 0.05), BLACK)
	root.add_child(_mesh(t, mat("trim")))
	root.add_child(_mesh(p, mat("paint")))
	root.add_child(_mesh(c, mat("cloth")))
	return root
