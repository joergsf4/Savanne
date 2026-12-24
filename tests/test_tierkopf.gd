extends Node
## Tierköpfe, Gangarten und Verhalten im Studio (nicht headless), Rechenzeit auch headless.
## -- tierkopf <Zielordner> [kopf|gang|tun|kosten] [Art,Art...]

var runner: Node
var cam := Camera3D.new()
var out := "res://out/shots"

const ALL := ["zebra", "giraffe", "elephant", "calf", "antelope", "buffalo", "cattle", "wildebeest", "lion", "lioness", "rhino", "hippo", "warthog", "goat",
	"croc", "meerkat", "ostrich", "flamingo", "vulture", "egret", "crane", "guinea", "roller"]


func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1] if a.size() > 1 else out
	var what := a[2] if a.size() > 2 else "kopf"
	var kinds: Array = a[3].split(",") if a.size() > 3 else ALL
	DirAccess.make_dir_recursive_absolute(out)
	_studio()
	for k: String in kinds:
		match what:
			"kopf":
				await _heads(k)
			"gang":
				await _gaits(k)
			"mimik":
				await _face(k)
			"tun":
				await _acts(k)
			"kosten":
				_cost(k)
	runner.check(true, "Studio fertig")


func _studio() -> void:
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.66, 0.78, 0.90)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.80, 0.84, 0.95)
	e.environment.ambient_light_energy = 0.55
	add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, -0.75, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.80, 0.68, 0.42)
	pm.material = gm
	g.mesh = pm
	add_child(g)
	add_child(cam)
	cam.fov = 28
	cam.make_current()


func _make(k: String) -> Critter:
	var c := Fauna.make(k)
	add_child(c)
	c.set_seed(5)
	return c


func _hold(c: Critter, mode := 0) -> void:
	c._mode_t = 1e9
	c._mode = mode
	c._aim = Vector2.ZERO
	c._one_leg = 0.0


func _snap(n: String) -> void:
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])


func _heads(k: String) -> void:
	var c := _make(k)
	var h: MeshInstance3D = c.part.Head
	var hb := h.mesh.get_aabb()
	var size := hb.size.length() * c.scale.y * (0.8 if k not in ["antelope", "cattle"] else 0.62)
	var i := 0
	for dir: Vector3 in [Vector3(-0.12, 0.08, -1), Vector3(-0.75, 0.18, -0.8), Vector3(-1, 0.05, 0.0), Vector3(-0.5, 0.75, -0.8)]:
		cam.position = Vector3(0, 1, -6)
		_hold(c)
		for j in 60:
			c.tick(1.0 / 60.0, 0.0)
		var at := h.to_global(hb.get_center())
		cam.position = at + dir.normalized() * size * 2.6
		cam.look_at(at)
		c.tick(1.0 / 60.0, 0.0)
		await _snap("k_%s_%d" % [k, i])
		i += 1
	c.free()


## Offen, Lidschlag, Kauen, Gähnen, Hinschauen, Liegen
func _face(k: String) -> void:
	var c := _make(k)
	var h: MeshInstance3D = c.part.Head
	var hb := h.mesh.get_aabb()
	var size := hb.size.length() * c.scale.y * (0.8 if k not in ["antelope", "cattle"] else 0.62)
	for i in 6:
		_hold(c, 1 if i == 2 or i == 5 else 0)
		c.want_lie = i == 5
		c.yawn = 0.0
		c._blink = 9.0
		cam.position = Vector3(0, 1, -6)
		for j in (170 if i != 5 else 420):
			if i == 3 and j == 100:
				c.yawn = 1.0
			if i == 1 and j == 164:
				c._blink = 0.0
			c._ev_t = 9.0
			c.tick(1.0 / 60.0, 0.0, c.to_global(Vector3(-4, c._mid * 1.2, -4)) if i == 4 else Vector3.INF)
		var at := h.to_global(hb.get_center())
		cam.position = at + Vector3(-0.75, 0.18, -0.8).normalized() * size * 2.6
		cam.look_at(at)
		await _snap("m_%s_%d" % [k, i])
	c.free()


## Ein voller Takt je Gangart in acht Bildern
func _gaits(k: String) -> void:
	var c := _make(k)
	var bb := AABB((c.sp.far as Mesh).get_aabb())
	var sc := c.scale.y
	var size := maxf(bb.size.y, bb.size.z) * sc
	var bird: bool = c.sp.type == "bird"
	var u := sqrt(float(c.sp.leg) * 9.8) * sc
	var gs := {"schritt": 0.40 * u, "trab": 1.15 * u, "galopp": 2.6 * u}
	if k in ["elephant", "calf"]:
		gs = {"schritt": 0.40 * u, "eile": 1.3 * u}
	elif c.sp.type == "croc":
		gs = {"schritt": 0.5, "eile": 4.0}
	elif bird and k != "ostrich":
		gs = {"schritt": 0.40 * u, "flug": 0.0}
	for n: String in gs:
		var v: float = gs[n]
		_hold(c)
		c.air = 1.0 if n == "flug" else 0.0
		c.fear = 1.0 if n in ["galopp", "eile"] else 0.0
		cam.position = Vector3(0, 1, -6)
		for j in 150:
			c.tick(1.0 / 60.0, v)
		var got := 0
		var old: float = -1.0
		for j in 2000:
			var ph: float = fposmod(c._wing / TAU, 1.0) if n == "flug" else fposmod(c._ph / (TAU if c.sp.type == "croc" else 1.0), 1.0)
			var slot := int(ph * 8.0)
			if slot == got and slot != int(old):
				cam.position = Vector3(-1 if n != "flug" else -0.8, 0.08 if n != "flug" else 0.3, 0 if n != "flug" else -0.8).normalized() * size * 2.3 + Vector3(0, bb.get_center().y * sc, bb.get_center().z * sc)
				cam.look_at(Vector3(0, bb.get_center().y * sc, bb.get_center().z * sc))
				await _snap("g_%s_%s_%d" % [k, n, got])
				got += 1
				if got == 8:
					break
			old = slot
			c.tick(1.0 / 240.0, v)
	c.free()


## Hinlegen, Aufstehen, Fressen, Gähnen, Hinschauen
func _acts(k: String) -> void:
	var c := _make(k)
	var bb := AABB((c.sp.far as Mesh).get_aabb())
	var sc := c.scale.y
	var size := maxf(bb.size.y, bb.size.z) * sc
	var mid := Vector3(0, bb.get_center().y * sc, bb.get_center().z * sc)
	_hold(c)
	cam.position = mid + Vector3(-1, 0.15, -0.35).normalized() * size * 2.3
	cam.look_at(mid)
	var i := 0
	for lie: bool in [true, false]:
		for j in 6:
			c.want_lie = lie
			for f in (26 if j > 0 else 1):
				c.tick(1.0 / 60.0, 0.0)
			await _snap("t_%s_%02d" % [k, i])
			i += 1
	c.want_lie = false
	c.lie = 0.0
	_hold(c, 1)
	for j in 120:
		c.tick(1.0 / 60.0, 0.0)
	for j in 4:
		for f in 14:
			c.tick(1.0 / 60.0, 0.0)
		await _snap("t_%s_%02d" % [k, i])
		i += 1
	_hold(c)
	for j in 120:
		c.tick(1.0 / 60.0, 0.0)
	c.yawn = 1.0
	for j in 4:
		for f in 28:
			c.tick(1.0 / 60.0, 0.0, Vector3(-3, 1.4, -3) if j == 3 else Vector3.INF)
		await _snap("t_%s_%02d" % [k, i])
		i += 1
	c.free()


## Rechenzeit je tick in Mikrosekunden, Dreiecke nah und fern
func _cost(k: String) -> void:
	var t0 := Time.get_ticks_usec()
	var c := _make(k)
	var built := (Time.get_ticks_usec() - t0) / 1000.0
	cam.position = Vector3(0, 1, -8)
	var best := [INF, INF, INF]
	var i := 0
	for v: float in [0.0, 1.0, 8.0]:
		for r in 5:
			var t := Time.get_ticks_usec()
			for j in 2000:
				c.tick(1.0 / 60.0, v)
			best[i] = minf(best[i], (Time.get_ticks_usec() - t) / 2000.0)
		i += 1
	var near := 0
	for p: MeshInstance3D in c.part.values():
		near += p.mesh.get_faces().size() / 3
	print("KOSTEN %s nah %d fern %d teile %d steht %.1f geht %.1f rennt %.1f us bau %.1f ms" % [k, near, (c.sp.far as Mesh).get_faces().size() / 3, c.part.size(), best[0], best[1], best[2], built])
	c.free()
