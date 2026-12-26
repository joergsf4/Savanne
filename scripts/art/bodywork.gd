class_name Bodywork
extends RefCounted
## Macht aus den Schäden eines Fahrzeugs verbeultes Blech, gesprungene Scheiben und lose Teile.
## Verschoben wird im Lackshader (paint.gdshader). Hier werden nur große Bleche rund um eine Beule feiner geteilt
## und Lampen und Glas nachgezogen. Grundlage sind immer die heilen Baukästen des Modells, nie das letzte Ergebnis.

const BUDGET := 3000           ## Mikrosekunden je Bild
const BRITTLE := 0.045         ## so weit (m) darf sich ein Fensterrahmen verziehen, bis das Glas bricht
const LENSES := ["head", "far", "amber", "tail", "rev"]

static var _wide: Dictionary = {}   ## Modell -> Baukasten -> große Dreiecke, für alle Wagen einer Art gleich

var m: VehicleModel
var dmg: Damage
var most := Vector3(0.10, 0.08, 0.28)      ## so weit darf Blech nach innen, damit es Sitze und Räder verfehlt
var edge := 0.17               ## längere Kanten werden in einer Beule geteilt
var _todo: Array[String] = []
var _job: Dictionary = {}                  ## Baukasten, der gerade über mehrere Bilder geteilt wird
var _mats: Dictionary = {}
var _dead: Dictionary = {}                 ## erloschene Lampengläser
var _cracks: Array[MeshInstance3D] = []    ## Frontscheibe, übrige Scheiben
var _hang: Dictionary = {}                 ## Teil -> Knoten, der lose hängt
var _bay: Node3D
var _t := 0.0


func _init(model: VehicleModel) -> void:
	m = model
	if Game.small:
		edge = 0.24
	if m is BikeModel:
		most = Vector3(0.04, 0.05, 0.08)


## Schäden zeigen. Beulen sind sofort da, das Feinere folgt in den nächsten Bildern.
func wear(d: Damage) -> void:
	dmg = d
	for kind: String in m._kits:
		if not _mats.has(kind):
			var x := VehicleModel.mat(kind).duplicate() as ShaderMaterial
			_mats[kind] = x
			(m._inst[kind] as MeshInstance3D).material_override = x
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	for q in d.dents:
		var p: Vector3 = q.p
		var v: Vector3 = (q.d as Vector3) * float(q.depth)
		a.append(Vector4(p.x, p.y, p.z, q.r))
		b.append(Vector4(v.x, v.y, v.z, 0))
	var by := PackedVector3Array()
	for s in m._solids:
		by.append(shift(s))
	by.resize(8)
	a.resize(Damage.DENTS)
	b.resize(Damage.DENTS)
	for kind: String in _mats:
		var x: ShaderMaterial = _mats[kind]
		x.set_shader_parameter("dents", d.dents.size())
		x.set_shader_parameter("dent_at", a)
		x.set_shader_parameter("dent_to", b)
		x.set_shader_parameter("dent_most", most)
		x.set_shader_parameter("solid_by", by)
		x.set_shader_parameter("crease", 0.0 if kind == "cloth" else 1.0)
		x.set_shader_parameter("bare", {"paint": 1.0, "trim": 0.35, "metal": 0.25, "chrome": 0.35}.get(kind, 0.0))
	_job = {}
	_todo.assign(["lamps", "glass", "parts"] + m._kits.keys())


## Ein Arbeitsschritt je Bild
func step() -> void:
	if _todo.is_empty():
		return
	var n: String = _todo[0]
	match n:
		"lamps":
			_lamps()
		"glass":
			_glass()
		"parts":
			_parts()
		_:
			if _job.is_empty():
				_job = {"k": _bare_kit(n), "i": 0}
			_job.i = _refine(_job.k, _big(n, m._kits[n]), _job.i, BUDGET)
			if _job.i >= 0:
				return
			(m._inst[n] as MeshInstance3D).mesh = (_job.k as MeshKit).commit()
			_job = {}
	_todo.pop_front()
	if _todo.is_empty():
		m.recarve()


func finish() -> void:
	while not _todo.is_empty():
		step()


func set_dirt(dirt: float, wet: float) -> void:
	for k: String in _mats:
		(_mats[k] as ShaderMaterial).set_shader_parameter("dirt", dirt)
		(_mats[k] as ShaderMaterial).set_shader_parameter("wet", wet)


## Baukasten ohne lose Teile, um die Beulen herum feiner geteilt, noch unverformt
func current(kind: String) -> MeshKit:
	if kind == "glass":
		return _panes_now(false)
	var o := _bare_kit(kind)
	if dmg != null:
		_refine(o, _big(kind, m._kits[kind]))
	return o


## Kopie ohne lose Teile
func _bare_kit(kind: String) -> MeshKit:
	var src: MeshKit = m._kits[kind]
	if dmg == null:
		return src
	var o := VehicleModel._kit()
	o.v = src.v.duplicate()
	o.n = src.n.duplicate()
	o.c = src.c.duplicate()
	for n: String in dmg.loose:
		if m._tags.has(n):
			for r: Vector2i in (m._tags[n].r as Dictionary).get(kind, []):
				for i in range(r.x, r.y):
					o.v[i] = Vector3.ZERO
	return o


## Große Dreiecke in der Nähe einer Beule teilen. Mit budget (µs) nur ein Stück weit:
## gibt zurück, wo es weitergeht, oder -1, wenn alles fertig ist.
func _refine(o: MeshKit, big: PackedInt32Array, from := 0, budget := 0) -> int:
	if dmg.dents.is_empty():
		return -1
	var end := Time.get_ticks_usec() + budget
	for at in range(from, big.size()):
		if budget > 0 and Time.get_ticks_usec() > end:
			return at
		var i := big[at]
		var a := o.v[i]
		var b := o.v[i + 1]
		var c := o.v[i + 2]
		if a == b or o.c[i].a < 0.99 or not _near(a, b, c):      # starre Teile bleiben, wie sie sind
			continue
		for j in 3:
			o.v[i + j] = Vector3.ZERO
		var nn := o.n[i]
		var col := o.c[i]
		var stack: Array[PackedVector3Array] = [PackedVector3Array([a, b, c])]
		while not stack.is_empty():
			var t: PackedVector3Array = stack.pop_back()
			var k := 0
			var far := 0.0
			for j in 3:
				var l := t[j].distance_squared_to(t[(j + 1) % 3])
				if l > far:
					far = l
					k = j
			if far > edge * edge and _near(t[0], t[1], t[2]):
				# Immer in der Mitte der längsten Kante: Nachbarn teilen genauso, es entsteht kein Riss
				var p := t[k]
				var q := t[(k + 1) % 3]
				var r := t[(k + 2) % 3]
				var h := (p + q) * 0.5
				stack.append(PackedVector3Array([p, h, r]))
				stack.append(PackedVector3Array([h, q, r]))
				continue
			o.v.append_array(t)
			for j in 3:
				o.n.append(nn)
				o.c.append(col)
	return -1


## Liegt das Dreieck im Bereich einer Beule? Tiefer als 55 cm unter der Oberfläche bewegt sich nichts mehr.
func _near(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
	for q in dmg.dents:
		if box.grow(q.r).has_point(q.p):
			var d: Vector3 = q.d
			var p: Vector3 = q.p
			if minf((a - p).dot(d), minf((b - p).dot(d), (c - p).dot(d))) < 0.55:
				return true
	return false


func _big(kind: String, src: MeshKit) -> PackedInt32Array:
	var key := "%s/%s" % [(m.get_script() as Script).resource_path, kind]
	if not _wide.has(key):
		var o := PackedInt32Array()
		var e := edge * edge
		var v := src.v
		for i in range(0, v.size(), 3):
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + 2]
			if kind == "cloth" and minf(absf(a.x), minf(absf(b.x), absf(c.x))) < m.x_out - 0.16:
				continue               # innen nur die Verkleidung direkt hinter dem Blech
			if a.distance_squared_to(b) > e or b.distance_squared_to(c) > e or c.distance_squared_to(a) > e:
				o.append(i)
		_wide[key] = o
	return _wide[key]


## Verschiebung eines Punktes, genau wie im Shader
func push(b: Vector3) -> Vector3:
	var o := Vector3.ZERO
	for q in dmg.dents:
		var dir: Vector3 = q.d
		var e: Vector3 = b - (q.p as Vector3)
		var a := e.dot(dir)
		var l := (e - dir * a).length()
		o += dir * float(q.depth) * (1.0 - smoothstep(0.0, float(q.r), l)) * (1.0 - smoothstep(0.05, 0.55, a)) * smoothstep(-1.0, -0.5, a)
	if o == Vector3.ZERO:
		return b
	o *= 1.0 + 0.30 * sin(b.x * 23.0 + b.y * 11.0) * sin(b.z * 19.0 - b.y * 17.0 + 1.3)
	var z := most.z * lerpf(1.0, 0.5, smoothstep(0.5, 0.7, absf(b.x)))
	return b + o.clamp(Vector3(-most.x, -most.y, -z), Vector3(most.x, most.y, z))


## Weg eines starren Teils: das Mittel über seine Auflage
func shift(s: Vector4) -> Vector3:
	var at := Vector3(s.x, s.y, s.z)
	var o := push(at) - at
	for e: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var p := at + e * s.w
		o += push(p) - p
	return o / 7.0


func _pushed(k: MeshKit) -> void:
	for i in range(0, k.v.size(), 3):
		var a := k.v[i]
		if a == k.v[i + 1] or not _near(a, k.v[i + 1], k.v[i + 2]):
			continue
		var b := push(k.v[i + 1])
		var c := push(k.v[i + 2])
		var old := (k.v[i + 1] - a).cross(k.v[i + 2] - a)
		var side := signf(old.dot(k.n[i]))
		a = push(a)
		k.v[i] = a
		k.v[i + 1] = b
		k.v[i + 2] = c
		var nn := (b - a).cross(c - a).normalized() * side
		if nn != Vector3.ZERO:
			for j in 3:
				k.n[i + j] = nn


# --- Licht -----------------------------------------------------------------

## Kaputte Lampen leuchten nicht mehr: Ihre Gläser wandern in ein dunkles Netz
func _lamps() -> void:
	for kind: String in LENSES:
		if not m._lenses.has(kind):
			continue
		var src: MeshKit = m._lenses[kind]
		var lit := VehicleModel._kit()
		var dark := VehicleModel._kit()
		var gone: Array[Vector2i] = []
		for n: String in dmg.loose:
			if m._tags.has(n):
				gone.assign(gone + ((m._tags[n].r as Dictionary).get("lens:" + kind, []) as Array))
		for i in range(0, src.v.size(), 3):
			if gone.any(func(r: Vector2i) -> bool: return i >= r.x and i < r.y):
				continue
			var mid := (src.v[i] + src.v[i + 1] + src.v[i + 2]) / 3.0
			# Das Bremslicht in der Mitte bleibt
			var out := absf(mid.x) > 0.16 and absf(mid.z) > 0.8 and mid.y < 1.3 and dmg.lamp[(0 if mid.z < 0.0 else 2) + int(mid.x > 0.0)]
			VehicleModel._copy(dark if out else lit, src, i, i + 3)
		for i in dark.c.size():
			dark.c[i] = dark.c[i].darkened(0.55)
		_shifted(lit)
		_shifted(dark)
		(m._lamp_inst[kind] as MeshInstance3D).mesh = lit.commit()
		if not _dead.has(kind):
			_dead[kind] = VehicleModel._mesh(dark, VehicleModel.mat("trim"))
			m.add_child(_dead[kind])
		else:
			(_dead[kind] as MeshInstance3D).mesh = dark.commit()


## Lampengläser biegen sich nicht: Was zusammenhängt, verrückt als Ganzes
func _shifted(k: MeshKit) -> void:
	var from := 0
	var n := k.v.size()
	while from < n:
		var box := AABB(k.v[from], Vector3.ZERO)
		var to := from
		while to < n:
			var t := AABB(k.v[to], Vector3.ZERO).expand(k.v[to + 1]).expand(k.v[to + 2])
			if to > from and not box.grow(0.03).intersects(t):
				break
			box = box.merge(t)
			to += 3
		var at := box.get_center()
		var by := push(at) - at
		for i in range(from, to):
			k.v[i] += by
		from = to


# --- Glas ------------------------------------------------------------------

func _glass() -> void:
	if m._panes.v.is_empty():
		return
	m.glass.mesh = _panes_now(true).commit()
	var front := m.windscreen()
	var kits: Array[MeshKit] = [VehicleModel._kit(), VehicleModel._kit()]
	for i: int in dmg.glass:
		if i >= m._pane_q.size():
			continue
		var c := kits[0 if i == front else 1]
		if int(dmg.glass[i]) == 1:
			_web(c, i)
		else:
			_shards(c, i)
	for i in 2:
		_pushed(kits[i])
	if _cracks.is_empty():
		var x := StandardMaterial3D.new()
		x.vertex_color_use_as_albedo = true
		x.vertex_color_is_srgb = true
		x.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		x.cull_mode = BaseMaterial3D.CULL_DISABLED
		x.roughness = 0.2
		for i in 2:
			_cracks.append(VehicleModel._mesh(kits[i], x))
			_cracks[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.add_child(_cracks[i])
	else:
		for i in 2:
			_cracks[i].mesh = kits[i].commit()


## Glas verbeult nicht: Eine heile Scheibe bleibt glatt und folgt nur den Ecken ihres Rahmens. Gesprungenes
## Verbundglas hängt an seiner Folie und gibt mit dem Rahmen nach, zersprungene Scheiben fehlen.
## Zum Ausschneiden der Türen (moved = false) wird nur die Frontscheibe verschoben, sie gehört zu keiner Tür.
func _panes_now(moved: bool) -> MeshKit:
	var o := VehicleModel._kit()
	var front := m.windscreen()
	for i in m._pane_q.size():
		var v := 0 if dmg == null else int(dmg.glass.get(i, 0))
		if v == 2:
			continue
		var k := VehicleModel._kit()
		VehicleModel._copy(k, m._panes, i * 6, i * 6 + 6)
		if dmg != null and (moved or i == front):
			if v == 1:
				_refine(k, PackedInt32Array([0, 3]))
				_pushed(k)
			else:
				for j in 6:
					k.v[j] = push(k.v[j])
		VehicleModel._copy(o, k, 0, k.v.size())
	return o


## Wie weit sich der Rahmen einer Scheibe verzogen hat (m). Verrückt er als Ganzes, macht das dem Glas nichts.
func strain(i: int) -> float:
	var q: Array = m._pane_q[i]
	var by: Array[Vector3] = []
	var mid := Vector3.ZERO
	for e in 4:
		for t: float in [0.0, 0.25, 0.5, 0.75]:
			var p := (q[e] as Vector3).lerp(q[(e + 1) % 4], t)
			by.append(push(p) - p)
			mid += by[-1] / 16.0
	var o := 0.0
	for v in by:
		o = maxf(o, v.distance_to(mid))
	return o


## Wo die Scheibe getroffen wurde, als Anteil ihrer Breite und Höhe
func _spot(q: Array) -> Vector2:
	var u: Vector3 = q[1] - q[0]
	var v: Vector3 = q[3] - q[0]
	var at := Vector2(0.5, 0.4)
	var best := INF
	for d in dmg.dents:
		var e: Vector3 = (d.p as Vector3) - (q[0] as Vector3)
		var l := (d.p as Vector3).distance_to((q[0] + q[2]) * 0.5)
		if l < best:
			best = l
			at = Vector2(e.dot(u) / u.length_squared(), e.dot(v) / v.length_squared())
	return at.clamp(Vector2(0.12, 0.10), Vector2(0.88, 0.85))


func _web(k: MeshKit, i: int) -> void:
	var q: Array = m._pane_q[i]
	var size := Vector2((q[1] as Vector3).distance_to(q[0]), (q[3] as Vector3).distance_to(q[0]))
	var o := _spot(q)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + i * 7
	var n := 11
	var rays: Array[PackedVector2Array] = []
	for r in n:
		var a := TAU * (r + rng.randf_range(-0.3, 0.3)) / n
		var p := o
		var line := PackedVector2Array([p])
		for s in 5:
			a += rng.randf_range(-0.28, 0.28)
			var to := p + Vector2(cos(a), sin(a)) * rng.randf_range(0.05, 0.16) / size
			line.append(to.clamp(Vector2.ZERO, Vector2.ONE))
			_line(k, q, p, line[-1], 0.0035 * (1.0 - s * 0.13))
			p = to
			if p.x < 0.0 or p.x > 1.0 or p.y < 0.0 or p.y > 1.0:
				break
		rays.append(line)
	for s: int in [1, 2]:
		for r in n:
			var a := rays[r]
			var b := rays[(r + 1) % n]
			if a.size() > s and b.size() > s and rng.randf() < 0.75:
				_line(k, q, a[s], b[s], 0.0025)


static func _on(q: Array, p: Vector2) -> Vector3:
	return (q[0] as Vector3).lerp(q[1], p.x).lerp((q[3] as Vector3).lerp(q[2], p.x), p.y)


func _line(k: MeshKit, q: Array, a: Vector2, b: Vector2, w: float) -> void:
	var p := _on(q, a)
	var r := _on(q, b)
	var nn: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized()
	if p.distance_to(r) < 0.004:
		return
	var s := (r - p).normalized().cross(nn) * w
	k.quad_n(p - s, r - s, r + s, p + s, Color(0.92, 0.96, 0.97, 0.80), nn)


## Von der Scheibe stehen nur noch Zacken im Rahmen
func _shards(k: MeshKit, i: int) -> void:
	var q: Array = m._pane_q[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + i
	var nn: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized()
	for e in 4:
		var a: Vector3 = q[e]
		var b: Vector3 = q[(e + 1) % 4]
		var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
		var t := 0.0
		while t < 0.98:
			var w := rng.randf_range(0.05, 0.14)
			if rng.randf() < 0.62:
				var p := a.lerp(b, t)
				var r := a.lerp(b, minf(t + w, 1.0))
				k.tri_n(p, r, p.lerp(r, rng.randf_range(0.2, 0.8)).lerp(mid, rng.randf_range(0.10, 0.34)), Color(0.70, 0.82, 0.82, 0.42), nn)
			t += w


## Bei offener Tür sind die Zacken in ihrem Rahmen nicht zu sehen, die Frontscheibe bleibt gesprungen
func show_cracks(on: bool) -> void:
	if not _cracks.is_empty():
		_cracks[1].visible = on


# --- Lose Teile ------------------------------------------------------------

## Netze eines Teils in den Maßen des Wagens
func piece(n: String) -> Node3D:
	var root := Node3D.new()
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ranges: Dictionary = m._tags[n].r
	for kind: String in ranges:
		var lens := kind.begins_with("lens:")
		var src: MeshKit = m._lenses[kind.trim_prefix("lens:")] if lens else m._kits[kind]
		var k := VehicleModel._kit()
		for r: Vector2i in ranges[kind]:
			VehicleModel._copy(k, src, r.x, r.y)
		if k.v.is_empty():
			continue
		if lens:
			_shifted(k)
		else:
			var all := PackedInt32Array()
			for i in range(0, k.v.size(), 3):
				all.append(i)
			_refine(k, all)
		root.add_child(VehicleModel._mesh(k, VehicleModel.mat("trim") if lens else _mats[kind]))
	return root


func _parts() -> void:
	for n: String in _hang.keys():
		(_hang[n] as Node3D).queue_free()
	_hang.clear()
	for n: String in m._tags:
		if int(dmg.loose.get(n, 0)) == 1:
			_hang[n] = piece(n)
			m.add_child(_hang[n])
	m.own_parts(dmg.loose)
	var open := int(dmg.loose.get("hood", 0)) == 2
	if open and _bay == null:
		_bay = _engine_bay(m._tags["hood"])
		m.add_child(_bay)
	elif not open and _bay != null:
		_bay.queue_free()
		_bay = null
	swing(0.0, 0.0, 0.0)


func hanging() -> bool:
	return not _hang.is_empty() or dmg != null and dmg.loose.values().has(1)


## Loses klappert mit Stößen und Fahrtwind
func swing(dt: float, jolt: float, speed: float) -> void:
	_t += dt
	var i := 0
	for n: String in _hang:
		i += 1
		var tag: Dictionary = m._tags[n]
		var w := clampf(jolt * 0.05 + speed * 0.004, 0.0, 0.5)
		var k := 1.0 + w * sin(_t * (17.0 + i * 3.1)) + w * 0.5 * sin(_t * (29.0 + i))
		var b := Basis.from_euler((tag.turn as Vector3) * k)
		(_hang[n] as Node3D).transform = Transform3D(b, (tag.hinge as Vector3) - b * (tag.hinge as Vector3))


## Was unter einer fehlenden Haube zum Vorschein kommt
func _engine_bay(tag: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = (tag.at as Vector3) * Vector3(1, 0, 1) + Vector3(0, 0.77, 0)
	var t := VehicleModel._kit()
	var s := VehicleModel._kit()
	s.box(Vector3(0, 0.02, 0.05), Vector3(0.30, 0.12, 0.62), VehicleModel.STEEL.darkened(0.35))
	s.box(Vector3(0, 0.095, 0.05), Vector3(0.19, 0.05, 0.56), VehicleModel.RUST.lightened(0.10))
	for i in 4:
		s.cyl(Vector3(0.0, 0.11, -0.16 + i * 0.14), Vector3(0.0, 0.135, -0.16 + i * 0.14), 0.022, 0.018, VehicleModel.CHROME, 8)
		t.tube([Vector3(0.0, 0.135, -0.16 + i * 0.14), Vector3(0.14, 0.13, -0.14 + i * 0.12), Vector3(0.30, 0.06, 0.02)] as Array[Vector3], 0.008, VehicleModel.BLACK, 5)
	t.cyl(Vector3(-0.38, -0.02, 0.18), Vector3(-0.38, 0.11, 0.18), 0.13, 0.13, VehicleModel.BLACK, 16)
	s.cyl(Vector3(-0.38, 0.11, 0.18), Vector3(-0.38, 0.12, 0.18), 0.12, 0.12, VehicleModel.ORANGE, 16)
	t.box(Vector3(0.42, 0.03, 0.26), Vector3(0.20, 0.15, 0.26), VehicleModel.TRIM)
	for z: float in [0.18, 0.34]:
		s.cyl(Vector3(0.42, 0.10, z), Vector3(0.42, 0.125, z), 0.016, 0.014, VehicleModel.CHROME, 8)
	# Kühler quer vor dem Motor
	t.box(Vector3(0, 0.02, -0.40), Vector3(0.92, 0.14, 0.07), VehicleModel.BLACK)
	s.box(Vector3(0, 0.095, -0.40), Vector3(0.94, 0.030, 0.09), VehicleModel.STEEL.darkened(0.2))
	s.cyl(Vector3(0.26, 0.11, -0.40), Vector3(0.26, 0.14, -0.40), 0.030, 0.030, VehicleModel.CHROME, 10)
	t.tube([Vector3(-0.26, 0.09, -0.36), Vector3(-0.22, 0.11, -0.28), Vector3(-0.08, 0.08, -0.24)] as Array[Vector3], 0.026, VehicleModel.BLACK, 8)
	root.add_child(VehicleModel._mesh(t, VehicleModel.mat("trim")))
	root.add_child(VehicleModel._mesh(s, VehicleModel.mat("metal")))
	return root
