class_name Terrain
extends Node3D
## Zeigt die Karte: Chunks mit LOD, Kollision, Vegetation, Gras und Wasser.

const CH := 64                 ## Rasterzellen je Chunk
const GT := 32.0               ## Kantenlänge einer Graskachel
const VIS := {"acacia": 1700.0, "baobab": 1900.0, "deadtree": 900.0, "termite": 550.0, "rock": 750.0, "bush": 520.0, "palm": 1100.0, "reed": 260.0}

var world: WorldGen
var water_mats: Array[ShaderMaterial] = []
var _leaf := ShaderMaterial.new()
var _blade := ShaderMaterial.new()
var _chunks: Array[Dictionary] = []
var _lods: Array[ArrayMesh] = []
var _cols: Dictionary = {}
var _grass: Dictionary = {}
var _grass_noise := FastNoiseLite.new()
var _t := 0.0
var _grass_r := 2 if Game.small else 3


func setup(w: WorldGen) -> void:
	world = w
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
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
			add_child(mi)
			_chunks.append({"n": mi, "c": mi.position + Vector3(size * 0.5, (lo + hi) * 0.5, size * 0.5), "l": 3})
	for m: ShaderMaterial in [_leaf, _blade]:
		m.shader = load("res://shaders/foliage.gdshader")
		m.set_shader_parameter("cmap", mat.get_shader_parameter("cmap"))
	_blade.set_shader_parameter("ground_tint", 0.62)
	_blade.set_shader_parameter("sway", 0.30)
	_blade.set_shader_parameter("fade_far", 104.0)
	_collision()
	_water()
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
	for tile: Vector2i in world.scatter:
		var origin := Vector3((tile.x + 0.5) * WorldGen.TILE, 0, (tile.y + 0.5) * WorldGen.TILE)
		origin.y = world.height_at(origin.x, origin.z)
		var kinds: Dictionary = world.scatter[tile]
		for kind: String in kinds:
			var list: Array = kinds[kind]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = Models.plant(kind)
			mm.instance_count = list.size()
			for i in list.size():
				var t: Transform3D = list[i]
				t.origin -= origin
				mm.set_instance_transform(i, t)
				var q := 0.86 + 0.28 * float(hash(i * 31 + tile.x) % 100) / 100.0
				mm.set_instance_color(i, Color(q, q * 0.99, q * 0.96))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = origin
			mi.visibility_range_end = VIS[kind]
			mi.material_override = _leaf
			if kind == "bush" or kind == "termite":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == "termite" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(mi)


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
	var c := Vector2i(floori(p.x / GT), floori(p.z / GT))
	for k: Vector2i in _grass.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > _grass_r + 1:
			(_grass[k] as Node).queue_free()
			_grass.erase(k)
	var made := 0
	for ring in _grass_r + 1:
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var k := c + Vector2i(x, y)
				if not _grass.has(k):
					_grass[k] = _grass_tile(k)
					made += 1
					if made >= 2:
						return


func _grass_tile(k: Vector2i) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([k, world.seed_value])
	var origin := Vector3(k.x * GT, 0, k.y * GT)
	var list: Array[Transform3D] = []
	for i in 620:
		var x := origin.x + rng.randf() * GT
		var z := origin.z + rng.randf() * GT
		var s := rng.randf_range(0.7, 1.7)
		var yaw := rng.randf() * TAU
		var sf := world.surf[world.idx(x, z)]
		var dens := _grass_noise.get_noise_2d(x, z)
		var th := -0.25 if sf == WorldGen.Surf.GRASS else (0.25 if sf == WorldGen.Surf.EARTH else 2.0)
		if dens < th or world.road_dist(x, z) < 3.6:
			continue
		list.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s * 1.3, s, s * 1.3)), Vector3(x - origin.x, world.height_at(x, z) - 0.03, z - origin.z)))
	var mi := MultiMeshInstance3D.new()
	mi.position = origin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _blade
	if not list.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.plant("grass")
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		mi.multimesh = mm
	add_child(mi)
	return mi
