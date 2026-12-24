class_name Terrain
extends Node3D
## Zeigt die Karte: Chunks mit LOD, Kollision, Vegetation, Gras und Wasser.

const CH := 64                 ## Rasterzellen je Chunk
const FLAT := 22.0            ## Kacheln mit weniger Höhenunterschied werfen keinen Schatten
const GT := 32.0               ## Kantenlänge einer Graskachel
const VIS := {"acacia": 1700.0, "baobab": 1900.0, "deadtree": 900.0, "termite": 550.0, "rock": 750.0, "bush": 640.0, "palm": 1100.0, "reed": 460.0}
## Bis zu diesen Abständen (zur Mitte der Gruppe) gilt die nahe und die mittlere Fernstufe
const LOD_NEAR := {"acacia": 240.0, "baobab": 260.0, "deadtree": 220.0, "bush": 210.0, "palm": 230.0, "reed": 190.0}
const LOD_MID := {"acacia": 620.0, "baobab": 700.0, "palm": 520.0}
const GRASS_TRIES := 1320       ## mögliche Büschel je Graskachel
const GRASS_NEAR := 30.0        ## bis hier stehen feine Halme, Samenstände und Blumen

var world: WorldGen
var water_mats: Array[ShaderMaterial] = []
var _leaf := ShaderMaterial.new()
var _shrub := ShaderMaterial.new()     ## Büsche: wachsen am Rand der Sichtweite weich ein
var _reeds := ShaderMaterial.new()
var _blade := ShaderMaterial.new()
var _chunks: Array[Dictionary] = []
var _lods: Array[ArrayMesh] = []
var _cols: Dictionary = {}
var _grass: Dictionary = {}
var _grass_noise := FastNoiseLite.new()
var _grass_job: Dictionary = {}        ## Kachel, die gerade über mehrere Bilder entsteht
var _grass_at := Vector2i(1 << 20, 0)  ## hier ist rundum alles fertig
var _t := 0.0
var _grass_r := 2 if Game.small else 3


func setup(w: WorldGen) -> void:
	world = w
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	if Game.small:
		# Handy: Pfützen ohne Himmelsspiegelung, einfachere Filterung, halb so feine Struktur
		var lean := Shader.new()
		lean.code = mat.shader.code.replace("//LEAN", "#define LEAN")
		mat.shader = lean
	mat.set_shader_parameter("coarse", GroundTexture.coarse(256 if Game.small else 512))
	mat.set_shader_parameter("fine", GroundTexture.fine(256 if Game.small else 512))
	mat.set_shader_parameter("hmap", w.height_texture())
	mat.set_shader_parameter("cmap", w.color_texture())
	mat.set_shader_parameter("csoft", mat.get_shader_parameter("cmap"))
	mat.set_shader_parameter("rmap", w.road_texture())
	for s: int in [1, 2, 4, 8]:
		_lods.append(_grid_mesh(s))
	var size := CH * WorldGen.CELL
	for cj in 16:
		for ci in 16:
			var mi := MeshInstance3D.new()
			mi.position = Vector3(ci * size - WorldGen.HALF, 0, cj * size - WorldGen.HALF)
			mi.mesh = _lods[3]
			mi.material_override = mat
			var lo := INF
			var hi := -INF
			for j in range(0, CH + 1, 2):
				for i in range(0, CH + 1, 2):
					var h := w.heights[(cj * CH + j) * WorldGen.N + ci * CH + i]
					lo = minf(lo, h)
					hi = maxf(hi, h)
			mi.custom_aabb = AABB(Vector3(0, lo - 8, 0), Vector3(size, hi - lo + 12, size))
			if hi - lo < FLAT:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_chunks.append({"n": mi, "c": mi.position + Vector3(size * 0.5, (lo + hi) * 0.5, size * 0.5), "l": 3})
	for m: ShaderMaterial in [_leaf, _shrub, _reeds]:
		m.shader = load("res://shaders/foliage.gdshader")
	_shrub.set_shader_parameter("fade_far", 460.0)
	_reeds.set_shader_parameter("fade_far", 290.0)
	_blade.shader = load("res://shaders/grass.gdshader")
	_blade.set_shader_parameter("cmap", mat.get_shader_parameter("cmap"))
	_blade.set_shader_parameter("fade_far", GT * _grass_r)
	_blade.set_shader_parameter("fade_near", GRASS_NEAR * (0.75 if Game.small else 1.0))
	_collision()
	_water()
	water_mats.append(mat)      # der Boden braucht den Sonnenstand auch
	_vegetation()
	_grass_noise.seed = w.seed_value
	_grass_noise.frequency = 0.03


func _grid_mesh(step: int) -> ArrayMesh:
	var q := CH / step
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in q + 1:
		for i in q + 1:
			v.append(Vector3(i * step * 4.0, 0, j * step * 4.0))
	for j in q:
		for i in q:
			var a := j * (q + 1) + i
			var c := a + q + 1
			ix.append_array(PackedInt32Array([a, a + 1, c, a + 1, c + 1, c]))
	# Schürze gegen Lücken zwischen LOD-Stufen
	var ring := PackedInt32Array()
	for i in q:
		ring.append(i)
	for j in q:
		ring.append(j * (q + 1) + q)
	for i in q:
		ring.append(q * (q + 1) + q - i)
	for j in q:
		ring.append((q - j) * (q + 1))
	var base := v.size()
	for r in ring:
		v.append(v[r] - Vector3(0, 1.0 + step, 0))
	for r in ring.size():
		var s := (r + 1) % ring.size()
		ix.append_array(PackedInt32Array([ring[r], base + r, ring[s], ring[s], base + r, base + s]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var nn := PackedVector3Array()
	nn.resize(v.size())
	nn.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.add_to_group("ground")
	var sh := HeightMapShape3D.new()
	sh.map_width = WorldGen.N
	sh.map_depth = WorldGen.N
	var d := PackedFloat32Array(world.heights)
	for i in d.size():
		d[i] /= WorldGen.CELL
	sh.map_data = d
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.scale = Vector3.ONE * WorldGen.CELL
	body.add_child(cs)
	for q: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var wp := WorldBoundaryShape3D.new()
		wp.plane = Plane(q, -(WorldGen.HALF - 60.0))
		var wc := CollisionShape3D.new()
		wc.shape = wp
		body.add_child(wc)
	add_child(body)


func _water_mat(flow: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("flow", flow)
	water_mats.append(m)
	return m


func _add_surface(v: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array, m: Material) -> void:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _water() -> void:
	var still := _water_mat(0.0)
	for w in world.waters:
		var p := Vector3(w.pos.x, w.level, w.pos.z)
		var v := PackedVector3Array([p])
		var uv := PackedVector2Array([Vector2(p.x, p.z)])
		var ix := PackedInt32Array()
		for i in 40:
			var q := p + Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0)) * (float(w.r) + 8.0)
			v.append(q)
			uv.append(Vector2(q.x, q.z))
			ix.append_array(PackedInt32Array([0, 1 + i, 1 + (i + 1) % 40]))
		_add_surface(v, uv, ix, still)
	# Fluss als Band, in Abschnitten zum Ausblenden
	var river := _water_mat(0.85 * world.river_flow)
	var arc := 0.0
	var j0 := 42
	while j0 < WorldGen.N - 43:
		var j1 := mini(j0 + 64, WorldGen.N - 43)
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for j in range(j0, j1 + 1):
			var c := world._river_c[j]
			var hw := (world._river_w[j] + 7.5) / c
			for k in 5:
				var o := -hw + hw * 0.5 * k
				v.append(Vector3(world._river_x[j] + o, world._river_h[j], WorldGen.z_of(j)))
				uv.append(Vector2(o * c, arc))
			if j < j1:
				arc += WorldGen.CELL / c
				var b := (j - j0) * 5
				for k in 4:
					ix.append_array(PackedInt32Array([b + k, b + k + 1, b + k + 5, b + k + 1, b + k + 6, b + k + 5]))
		_add_surface(v, uv, ix, river)
		j0 = j1


func _vegetation() -> void:
	var fine := 0.75 if Game.small else 1.0
	for tile: Vector2i in world.scatter:
		var origin := Vector3((tile.x + 0.5) * WorldGen.TILE, 0, (tile.y + 0.5) * WorldGen.TILE)
		origin.y = world.height_at(origin.x, origin.z)
		var kinds: Dictionary = world.scatter[tile]
		for kind: String in kinds:
			var all: Array[Transform3D] = []
			all.assign(kinds[kind])
			var far: float = VIS[kind]
			if not Flora.VARIANTS.has(kind):
				# Felsen und Termitenhügel: je Kachel mischen sich zwei Formen
				var forms: Dictionary = {}
				for t in all:
					var n := Stones.variant(kind, t.origin, tile) if kind == "rock" or kind == "termite" else kind
					if not forms.has(n):
						forms[n] = [] as Array[Transform3D]
					(forms[n] as Array[Transform3D]).append(t)
				for n: String in forms:
					_plants(Models.plant(n), forms[n], kind, tile, origin, 0.0, far)
				continue
			# Nah jede Variante für sich, fern teilen sich alle ein Modell
			var near: float = LOD_NEAR[kind] * fine
			var mid: float = LOD_MID.get(kind, 0.0) * fine
			var box := _bounds(all, origin)
			var groups: Dictionary = {}
			for t in all:
				var q := _variant(kind, t, tile)
				if not groups.has(q):
					groups[q] = [] as Array[Transform3D]
				(groups[q] as Array[Transform3D]).append(t)
			for q: int in groups:
				var part: Array[Transform3D] = groups[q]
				var mi := _plants(Flora.mesh(kind, q, 0), part, kind, tile, origin, 0.0, near, box)
				if mid > 0.0:
					# Den Schatten naher Bäume wirft die einfachere Stufe
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi = _plants(Flora.mesh(kind, q, 1), part, kind, tile, origin, 0.0, near, box)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					_plants(Flora.mesh(kind, q, 1), part, kind, tile, origin, near, mid, box)
				if kind == "acacia" and q == 1:
					var nests := part.filter(func(t: Transform3D) -> bool: return _hash(t.origin, 5) % 4 == 0)
					if not nests.is_empty():
						_plants(Flora.mesh("nest"), nests, "nest", tile, origin, 0.0, near * 0.7, box)
			_plants(Flora.mesh(kind, 0, 2 if mid > 0.0 else 1), all, kind, tile, origin, maxf(near, mid), far, box)


## Fester Zufall je Standort, unabhängig von der Welt-Zufallsfolge
static func _hash(p: Vector3, salt: int) -> int:
	return absi(hash(Vector3i(roundi(p.x * 10.0), salt, roundi(p.z * 10.0))))


func _variant(kind: String, t: Transform3D, tile: Vector2i) -> int:
	var h := _hash(t.origin, 1)
	var grove := absi(hash(tile))
	match kind:
		"acacia":
			# Junge Bäume sind die kleinen; sonst zwei Wuchsformen je Kachel
			if t.basis.y.length() < 0.95 and h % 3 > 0:
				return 3
			return (grove + (1 if h % 10 < 4 else 0)) % 3
		"bush":
			var s := world.surface_at(t.origin.x, t.origin.z)
			var wet := world.river_dist(t.origin.x, t.origin.z) < 60.0
			if wet:
				return 1 if h % 10 < 6 else 0
			if s == WorldGen.Surf.GRASS:
				return [0, 0, 0, 0, 1, 1, 3, 3, 3, 2][h % 10]
			return [0, 0, 0, 3, 3, 3, 3, 2, 2, 2][h % 10]
		"reed":
			return 1 if _grass_noise.get_noise_2d(t.origin.x * 0.7, t.origin.z * 0.7) > 0.12 else 0
	return h % int(Flora.VARIANTS[kind])


func _tint(kind: String, t: Transform3D, q: int) -> Color:
	var h := _hash(t.origin, 2)
	var a := float(h % 101) / 100.0
	var b := float((h / 101) % 101) / 100.0
	var k := 0.88 + 0.24 * a
	if kind == "bush" and q < 0:
		return [Color(0.92, 1.0, 0.88), Color(0.86, 1.02, 0.86), Color(0.86, 0.98, 1.10), Color(1.10, 0.94, 0.98)][_variant(kind, t, Vector2i.ZERO)] * k
	if kind == "acacia" or kind == "bush":
		return Color(k * lerpf(0.93, 1.12, b), k, k * lerpf(1.02, 0.88, b))
	return Color(k, k * 0.99, k * 0.96)


func _bounds(list: Array[Transform3D], origin: Vector3) -> AABB:
	var b := AABB(list[0].origin - origin, Vector3.ZERO)
	var s := 0.0
	for t in list:
		b = b.expand(t.origin - origin)
		s = maxf(s, t.basis.y.length())
	b = b.grow(5.0 * s)
	b.size.y += 6.0 * s
	return b


func _plants(m: Mesh, list: Array, kind: String, tile: Vector2i, origin: Vector3, from: float, to: float, box := AABB()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = list.size()
	for i in list.size():
		var t: Transform3D = list[i]
		if kind == "rock" or kind == "termite":
			var q := 0.86 + 0.28 * float(hash(i * 31 + tile.x) % 100) / 100.0
			mm.set_instance_color(i, Color(q, q * 0.99, q * 0.96))
		else:
			mm.set_instance_color(i, _tint(kind, t, -1 if from > 0.0 else 0))
		t.origin -= origin
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = origin
	if box.has_volume():
		# Alle Stufen brauchen dieselbe Mitte, sonst klafft oder doppelt sich der Wechsel
		mi.custom_aabb = box
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	mi.material_override = {"bush": _shrub, "reed": _reeds}.get(kind, _leaf)
	if kind == "termite" or kind == "nest" or kind == "reed" and from > 0.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_t -= dt
	var p := cam.global_position
	if _t <= 0.0:
		_t = 0.25
		for c in _chunks:
			var d := WorldGen.flat_dist(c.c, p)
			var l := 0 if d < 420.0 else (1 if d < 800.0 else (2 if d < 1500.0 else 3))
			if l != int(c.l):
				c.l = l
				(c.n as MeshInstance3D).mesh = _lods[l]
	_update_grass(p)
	var tr := Game.truck
	if tr != null and is_instance_valid(tr):
		for m in water_mats:
			m.set_shader_parameter("truck", tr.global_position)
			m.set_shader_parameter("truck_v", tr.linear_velocity.length() if tr.wade > 0.05 else 0.0)


func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 12 == 0 and Game.truck != null and is_instance_valid(Game.truck):
		update_colliders(Game.truck.global_position)


func update_colliders(p: Vector3) -> void:
	var c := Vector2i(floori(p.x / WorldGen.COL_TILE), floori(p.z / WorldGen.COL_TILE))
	for k: Vector2i in _cols.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > 2:
			(_cols[k] as Node).queue_free()
			_cols.erase(k)
	for y in range(-1, 2):
		for x in range(-1, 2):
			var k := c + Vector2i(x, y)
			if _cols.has(k) or not world.colliders.has(k):
				continue
			var b := StaticBody3D.new()
			for o: Dictionary in world.colliders[k]:
				var cs := CollisionShape3D.new()
				if o.kind == "rock":
					var s := SphereShape3D.new()
					s.radius = o.r
					cs.shape = s
					cs.position = (o.pos as Vector3) + Vector3(0, 0.25 * float(o.r), 0)
				else:
					var s := CylinderShape3D.new()
					s.radius = o.r
					s.height = o.h
					cs.shape = s
					cs.position = (o.pos as Vector3) + Vector3(0, float(o.h) * 0.5, 0)
				b.add_child(cs)
			add_child(b)
			_cols[k] = b


## Bäume und Felsen in der Nähe als Ankerpunkte für die Winde.
func anchors_near(p: Vector3, r: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var c := Vector2i(floori(p.x / WorldGen.COL_TILE), floori(p.z / WorldGen.COL_TILE))
	for y in range(-1, 2):
		for x in range(-1, 2):
			for o: Dictionary in world.colliders.get(c + Vector2i(x, y), []):
				if o.kind == "termite":
					continue
				var q: Vector3 = o.pos + Vector3(0, 0.6, 0)
				if q.distance_to(p) < r:
					out.append(q)
	return out


func _update_grass(p: Vector3) -> void:
	var tr := Game.truck
	if tr != null and is_instance_valid(tr):
		var o := tr.global_position
		var f := tr.global_basis.z
		_blade.set_shader_parameter("truck", Vector4(o.x, o.y - 0.6, o.z, 0.0))
		_blade.set_shader_parameter("truck_dir", Vector2(f.x, f.z).normalized())
	var c := Vector2i(floori(p.x / GT), floori(p.z / GT))
	if c == _grass_at:
		return
	for k: Vector2i in _grass.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > _grass_r + 1:
			(_grass[k] as Node).queue_free()
			_grass.erase(k)
	# Wenig Zeit je Bild; nach einem Sprung (Start, Abschleppen) darf es mehr sein
	var t0 := Time.get_ticks_usec()
	var limit := 1300 if _grass.has(c) else 5000
	while Time.get_ticks_usec() - t0 < limit:
		if _grass_job.is_empty():
			var k := _grass_missing(c)
			if k == Vector2i.MAX:
				_grass_at = c
				return
			_grass_job = _grass_begin(k)
		if _grass_fill(_grass_job, 50):
			_grass[_grass_job.k] = _grass_tile(_grass_job)
			_grass_job = {}


## Nächste fehlende Kachel, von innen nach außen
func _grass_missing(c: Vector2i) -> Vector2i:
	for ring in _grass_r + 1:
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) == ring and not _grass.has(c + Vector2i(x, y)):
					return c + Vector2i(x, y)
	return Vector2i.MAX


func _grass_begin(k: Vector2i) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([k, world.seed_value])
	var origin := Vector3(k.x * GT, 0, k.y * GT)
	var near: Array[Dictionary] = []
	for pl in world.places:
		if Vector2(pl.pos.x, pl.pos.z).distance_to(Vector2(origin.x + GT * 0.5, origin.z + GT * 0.5)) < float(pl.r) + 6.0 + GT:
			near.append(pl)
	return {"k": k, "rng": rng, "origin": origin, "near": near, "left": GRASS_TRIES * 6 / 10 if Game.small else GRASS_TRIES, "buf": PackedFloat32Array(), "herbs": PackedFloat32Array()}


## Streut bis zu n Büschel; wahr, wenn die Kachel fertig ist.
func _grass_fill(job: Dictionary, n: int) -> bool:
	var rng: RandomNumberGenerator = job.rng
	var origin: Vector3 = job.origin
	var near: Array[Dictionary] = job.near
	var buf: PackedFloat32Array = job.buf
	var herbs: PackedFloat32Array = job.herbs
	var left: int = job.left
	for i in mini(n, left):
		var x := origin.x + rng.randf() * GT
		var z := origin.z + rng.randf() * GT
		var r1 := rng.randf()
		var r2 := rng.randf()
		var yaw := rng.randf() * TAU
		var sf := world.surf[world.idx(x, z)]
		if sf != WorldGen.Surf.GRASS and sf != WorldGen.Surf.EARTH:
			continue
		var more := _grass_noise.get_noise_2d(x, z) - (-0.25 if sf == WorldGen.Surf.GRASS else 0.25)
		# Zum Rand der Wiese hin lichter
		if more < 0.0 or r2 > 0.22 + more * 5.0:
			continue
		var rd := world.road_dist(x, z)
		if rd < 3.3:
			continue
		var bare := 0.0
		for pl in near:
			bare = maxf(bare, world.trodden(pl, x, z, Vector2(x - pl.pos.x, z - pl.pos.z).length()))
		if bare > 0.12 + 0.5 * absf(more - 0.25):
			continue
		var kind := _grass_noise.get_noise_2d(x * 2.1 + 900.0, z * 2.1)
		var s := 0.62 + 0.55 * r1
		# Hohe Inseln und ein hoher Saum neben der Piste, zur Fahrspur hin niedrig
		s *= 1.0 + 0.75 * smoothstep(0.10, 0.36, kind)
		s *= 1.0 + 0.35 * smoothstep(5.0, 7.5, rd) * (1.0 - smoothstep(9.0, 15.0, rd))
		s *= 0.42 + 0.58 * smoothstep(3.3, 6.5, rd)
		s *= 1.0 - 0.45 * smoothstep(0.0, 0.3, bare)
		var tint := Color(0.88, 0.72, 0.38).lerp(Color(0.95, 0.84, 0.54), r2)
		if kind < -0.12:
			tint = tint.lerp(Color(0.60, 0.65, 0.30), smoothstep(-0.12, -0.34, kind) * 0.8)
		elif r1 > 0.72:
			tint = tint.lerp(Color(0.74, 0.53, 0.29), 0.7)
		var w := lerpf(1.0, s, 0.55) * 1.12
		var cs := cos(yaw) * w
		var sn := sin(yaw) * w
		var y := world.height_at(x, z) - 0.03
		buf.append_array([cs, 0.0, sn, x - origin.x, 0.0, s, 0.0, y, -sn, 0.0, cs, z - origin.z, tint.r, tint.g, tint.b, 1.0])
		if kind < -0.05 and r1 < 0.16 and rd > 4.2:
			var o := Vector2(r2 - 0.5, r1 * 6.0 - 0.5)
			var hs := 0.85 + r2 * 0.5
			herbs.append_array([hs, 0.0, 0.0, x + o.x - origin.x, 0.0, hs, 0.0, world.height_at(x + o.x, z + o.y) - 0.02, 0.0, 0.0, hs, z + o.y - origin.z])
	job.buf = buf
	job.herbs = herbs
	job.left = left - n
	return left - n <= 0


## Fertige Kachel: ferne Lage am Stück, feine Lage in Vierteln (nur nahe gezeichnet). Der Shader blendet.
func _grass_tile(job: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = job.origin
	var near := GRASS_NEAR * (0.75 if Game.small else 1.0)
	var buf: PackedFloat32Array = job.buf
	if not buf.is_empty():
		var lo := INF
		var hi := -INF
		var part: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
		for i in range(0, buf.size(), 16):
			lo = minf(lo, buf[i + 7])
			hi = maxf(hi, buf[i + 7])
			part[(1 if buf[i + 3] > GT * 0.5 else 0) + (2 if buf[i + 11] > GT * 0.5 else 0)].append_array(buf.slice(i, i + 16))
		var box := AABB(Vector3(-1, lo - 0.5, -1), Vector3(GT + 2, hi - lo + 2.5, GT + 2))
		root.add_child(_grass_part(Flora.mesh("grass", 0, 1), buf, true, box, 0.0))
		for q in 4:
			if not part[q].is_empty():
				var b := AABB(Vector3((q % 2) * GT * 0.5, lo - 0.5, (q / 2) * GT * 0.5), Vector3(GT * 0.5, hi - lo + 2.5, GT * 0.5)).grow(0.8)
				root.add_child(_grass_part(Flora.mesh("grass", 0, 0), part[q], true, b, near + b.size.length() * 0.5))
		var herbs: PackedFloat32Array = job.herbs
		if not herbs.is_empty():
			root.add_child(_grass_part(Flora.mesh("herb", _hash(root.position, 3) % 3), herbs, false, box, near + box.size.length() * 0.5))
	add_child(root)
	return root


func _grass_part(m: Mesh, buf: PackedFloat32Array, tinted: bool, box: AABB, to: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = m
	mm.instance_count = buf.size() / (16 if tinted else 12)
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = box
	mi.visibility_range_end = to
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _blade
	return mi
