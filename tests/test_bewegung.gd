extends Node
## Bewegung der Menschen: Bildfolgen, Fußrutschen, Rechenzeit.
## -- bewegung film <Ordner> [Name] | -- bewegung rutsch | -- bewegung kosten
## -- bewegung aufnahmen <moves.res> <Ordner>   umgerechnete Aufnahmen, 16 Bilder je Zeile   (film und aufnahmen nicht headless)

const W := 230
const H := 330
## Name -> [Rolle, Seed, Tätigkeit, Hand, Kopf, Tempo, Zeitschritt zwischen den Bildern, Seite (0 vorn, 1 Seite, 2 Gesicht, 3 hinten, 4 einmal um den Kopf)]
const STRIPS := {
	"gang": [["man", 5, "", "", "", 1.3, 0.0, 1], ["woman", 7, "", "", "", 1.25, 0.0, 1], ["elder", 1, "", "stick", "", 1.25, 0.0, 1], ["woman", 2, "", "", "jug", 1.25, 0.0, 1], ["man", 5, "", "", "", 1.3, 0.0, 0]],
	"gangarten": [["man", 5, "@geh_a", "", "", 1.25, 0.0, 1], ["man", 5, "@geh_a", "", "", 1.25, 0.0, 0], ["elder", 1, "@geh_alt", "", "", 1.0, 0.0, 1], ["elder", 1, "@geh_alt", "", "", 1.0, 0.0, 0], ["man", 2, "@geh_jung", "", "", 1.4, 0.0, 1], ["man", 2, "@geh_jung", "", "", 1.4, 0.0, 0], ["boy", 1, "@geh_jung", "", "", 1.6, 0.0, 1], ["woman", 7, "@geh_frau", "", "", 1.25, 0.0, 1], ["woman", 7, "@geh_frau", "", "", 1.25, 0.0, 0], ["woman", 7, "@geh_frau", "", "", 1.25, 0.0, 3], ["woman", 4, "@geh_frau", "", "", 0.6, 0.0, 0]],
	"rennen": [["man", 5, "", "", "", 4.6, 0.0, 1], ["boy", 1, "", "", "", 3.6, 0.0, 1], ["girl", 1, "", "", "", 1.6, 0.0, 1], ["ranger", 0, "", "", "", 1.9, 0.0, 1], ["woman", 7, "", "", "", 4.6, 0.0, 0]],
	"arbeit": [["woman", 4, "pound", "pestle", "", 0.0, 0.151, 1], ["man", 4, "hoe", "hoe", "", 0.0, 0.2, 1], ["woman", 6, "sweep", "broom", "", 0.0, 0.302, 0], ["woman", 5, "stir", "ladle", "", 0.0, 0.302, 1], ["mechanic", 0, "hammer", "hammer", "", 0.0, 0.083, 1]],
	"arbeit2": [["woman", 1, "draw", "", "", 0.0, 0.23, 1], ["woman", 5, "hang", "", "", 0.0, 0.6, 1], ["boy", 2, "feed", "hay", "", 0.0, 0.5, 1], ["woman", 3, "stoop", "", "", 0.0, 0.4, 1], ["elder", 1, "weave", "weave", "", 0.0, 0.2, 0]],
	"abend": [["man", 3, "drum", "", "", 0.0, 0.0714, 0], ["man", 4, "drum", "", "", 0.0, 0.0714, 1], ["woman", 0, "clap", "", "", 0.0, 0.0714, 0], ["elder", 2, "tell", "", "", 0.0, 0.5, 0], ["man", 1, "sit", "", "", 0.0, 1.0, 1], ["girl", 3, "dance", "", "", 0.0, 0.143, 0], ["woman", 7, "dance", "", "", 0.0, 0.143, 1]],
	"spiel": [["boy", 0, "wave", "", "", 0.0, 0.1, 0], ["man", 2, "wave", "", "", 0.0, 0.1, 0], ["girl", 2, "cheer", "", "", 0.0, 0.08, 0], ["boy", 3, "kick", "", "", 0.0, 0.08, 1], ["girl", 4, "skip", "", "", 0.0, 0.08, 1], ["girl", 0, "turn_rope", "", "", 0.0, 0.15, 0], ["man", 1, "laugh", "", "", 0.0, 0.1, 0]],
	"reise": [["tourist", 0, "photo", "camera", "", 0.0, 0.6, 0], ["tourist", 3, "kneel_photo", "camera", "", 0.0, 0.6, 1], ["tourist", 2, "selfie", "phone", "", 0.0, 0.6, 0], ["guide", 0, "point", "", "", 0.0, 0.6, 0], ["tourist", 1, "idle", "camera", "", 0.0, 1.0, 0], ["ranger", 1, "spy", "binocular", "", 0.0, 1.0, 1], ["elder", 0, "read", "", "", 0.0, 1.0, 1]],
	"arme": [["poacher", 1, "surrender", "", "", 0.0, 0.8, 0], ["poacher", 1, "surrender", "", "", 0.0, 0.8, 1], ["poacher", 1, "kneel_up", "", "", 0.0, 0.3, 0], ["poacher", 1, "kneel_up", "", "", 0.0, 0.3, 1], ["girl", 2, "cheer", "", "", 0.0, 0.08, 0], ["man", 6, "#4", "", "", 0.0, 0.1, 0], ["woman", 1, "#5", "", "", 0.0, 0.4, 0], ["man", 5, "#6", "", "", 0.0, 0.3, 0]],
	"einsatz": [["poacher", 1, "kneel_down", "", "", 0.0, 0.3, 1], ["ranger", 0, "cuff_low", "", "", 0.0, 0.2, 1], ["poacher", 1, "surrender", "", "", 0.0, 0.8, 0], ["tourist", 1, "look_out", "", "", 0.0, 0.8, 0], ["tourist", 2, "scroll", "phone", "", 0.0, 1.2, 0], ["tourist", 0, "photo", "camera", "", 0.0, 1.2, 0], ["tourist", 2, "selfie", "phone", "", 0.0, 1.0, 0], ["guide", 0, "point", "", "", 0.0, 0.8, 0], ["ranger", 1, "spy", "binocular", "", 0.0, 1.5, 0]],
	"festnahme": [["poacher", 0, "surrender", "", "", 0.0, 0.3, 0], ["poacher", 1, "kneel_up", "", "", 0.0, 0.3, 1], ["ranger", 0, "cuff", "", "", 0.0, 0.2, 1], ["poacher", 2, "cuffed", "", "", 0.0, 0.5, 1], ["poacher", 2, "captive", "", "", 0.0, 0.5, 1], ["ranger", 1, "lead", "", "", 1.5, 0.0, 1], ["poacher", 0, "cuffed", "", "", 1.5, 0.0, 1]],
	"stehen": [["man", 1, "idle", "", "", 0.0, 2.2, 0], ["woman", 1, "idle", "", "", 0.0, 2.2, 0], ["woman", 3, "talk", "", "", 0.0, 0.5, 0], ["elder", 0, "talk", "stick", "", 0.0, 0.5, 0], ["girl", 0, "idle", "", "", 0.0, 2.2, 0], ["woman", 2, "carry", "", "jug", 0.0, 1.0, 0], ["man", 4, "idle", "hoe", "", 0.0, 1.5, 0]],
	"wechsel": [["man", 1, ">sit", "", "", 0.0, 0.14, 1], ["poacher", 1, ">kneel_up", "", "", 0.0, 0.12, 1], ["man", 5, ">go", "", "", 1.3, 0.08, 1], ["man", 5, ">stop", "", "", 1.3, 0.06, 1], ["woman", 4, ">run", "", "", 4.0, 0.08, 1]],
	"gesten": [["man", 5, "#1", "", "", 0.0, 0.3, 0], ["woman", 3, "#2", "", "", 0.0, 0.3, 0], ["man", 2, "#3", "", "", 0.0, 0.3, 0], ["man", 6, "#4", "", "", 0.0, 0.1, 0], ["woman", 1, "#5", "", "", 0.0, 0.4, 0], ["man", 5, "#6", "", "", 0.0, 0.3, 0], ["boy", 1, "#8", "", "", 0.0, 0.15, 0]],
	"aufgenommen": [["woman", 3, "talk", "", "", 0.0, 0.5, 0], ["man", 1, "laugh", "", "", 0.0, 0.4, 0], ["elder", 2, "laugh", "", "", 0.0, 0.4, 0], ["man", 4, "jubel", "", "", 0.0, 0.4, 0], ["woman", 5, "dance", "", "", 0.0, 0.3, 0], ["man", 6, "dance", "", "", 0.0, 0.3, 1], ["elder", 1, "idle", "", "", 0.0, 1.5, 1]],
	"baustelle": [["engineer", 0, "survey", "tripod", "", 0.0, 1.2, 1], ["engineer", 0, "survey", "tripod", "", 0.0, 1.2, 0], ["engineer", 0, "plan", "plan", "", 0.0, 1.0, 1], ["builder", 0, "hammer", "hammer", "", 0.0, 0.083, 1], ["builder", 1, "hoe", "hoe", "", 0.0, 0.2, 1], ["builder", 1, "hoe", "hoe", "", 0.0, 0.2, 0], ["builder", 2, "stoop", "", "", 0.0, 0.4, 1], ["builder", 2, "talk", "", "", 0.0, 0.5, 0]],
	"wegesrand": [["man", 2, "hitch", "", "", 0.0, 0.3, 0], ["man", 2, "hitch", "", "", 0.0, 0.3, 1], ["woman", 5, "hitch", "", "", 0.0, 0.3, 0], ["woman", 2, "carry", "", "jug", 0.0, 1.0, 1], ["doctor", 0, "cuff", "", "", 0.0, 0.2, 1], ["doctor", 0, "cuff", "", "", 0.0, 0.2, 0], ["elder", 0, "read", "", "", 0.0, 1.0, 0]],
	"bauhelm": [["engineer", 0, "idle", "", "", 0.0, 0.3, 4], ["builder", 0, "idle", "", "", 0.0, 0.3, 4], ["builder", 1, "idle", "", "", 0.0, 0.3, 4], ["builder", 2, "idle", "", "", 0.0, 0.3, 4], ["engineer", 0, "spy", "", "", 0.0, 1.0, 1], ["engineer", 0, "plan", "plan", "", 0.0, 1.0, 0], ["engineer", 0, "plan", "plan", "", 0.0, 1.0, 1]],
	"gesicht": [["woman", 3, "talk", "", "", 0.0, 0.13, 2], ["man", 1, "laugh", "", "", 0.0, 0.13, 2], ["poacher", 0, "idle", "", "", 0.0, 0.9, 2], ["girl", 2, "cheer", "", "", 0.0, 0.2, 2], ["poacher", 1, "surrender", "", "", 0.0, 0.5, 2], ["woman", 1, "idle", "", "", 0.0, 0.06, 2]],
}

var runner: Node


func run() -> void:
	var a := OS.get_cmdline_user_args()
	match a[1] if a.size() > 1 else "rutsch":
		"film":
			await _film(a[2], a[3] if a.size() > 3 else "")
		"aufnahmen":
			await _takes(a[2], a[3])
		"kosten":
			_cost()
		_:
			_slip()


func _make(at: Node, d: Array) -> Figure:
	var f := Figure.new()
	at.add_child(f)
	f.setup(d[1], d[0])
	f.act = d[2]
	if d[3] == "tripod":
		var m := MeshInstance3D.new()
		var k := MeshKit.new()
		SiteCrew.tripod(k)
		m.mesh = k.commit()
		f.add_child(m)
		m.scale = Vector3.ONE / f.scale
		m.position = Vector3(0, 0, -SiteCrew.STAND) / f.scale.x
	else:
		f.hold(d[3], d[4])
	return f


## Zeit fortschreiben, wie es das Dorf tut
func _run(f: Figure, secs: float, v: float) -> void:
	var n := maxi(roundi(secs * 60.0), 1)
	for i in n:
		var dt := secs / n
		f.phase += dt * 5.2
		if f.act == "skip" or f.act == "cheer":
			var x := wrapf(f.phase, -PI, PI) / 1.25
			f.jump = maxf(1.0 - x * x, 0.0) * 0.34
		f.position -= f.basis.z.normalized() * v * dt
		f.tick(dt, v)


## Dauer eines Doppelschritts messen
func _cycle(d: Array) -> float:
	var f := _make(self, d)
	_run(f, 2.0, d[5])
	var last := f._step
	var sum := 0.0
	for i in 60:
		_run(f, 1.0 / 60.0, d[5])
		sum += fposmod(f._step - last, TAU)
		last = f._step
	f.free()
	return TAU / sum


func _film(out: String, only: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.70, 0.80, 0.90)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.92, 0.88, 0.84)
	e.environment.ambient_light_energy = 0.7
	vp.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.55 + PI, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	# Boden mit Streifen alle 0,5 m, damit man Rutschen sieht
	for i in 60:
		var g := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(6, 0.1, 0.25)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.80, 0.66, 0.44) if i % 2 == 0 else Color(0.66, 0.52, 0.33)
		bm.material = gm
		g.mesh = bm
		g.position = Vector3(0, -0.05, 2.0 - i * 0.25)
		vp.add_child(g)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 20
	cam.make_current()
	for n: String in STRIPS:
		if only != "" and n != only:
			continue
		var rows: Array = STRIPS[n]
		var img := Image.create(W * 8, H * rows.size(), false, Image.FORMAT_RGB8)
		for r in rows.size():
			var d: Array = (rows[r] as Array).duplicate()
			var v: float = d[5]
			var act: String = d[2]
			var trans := act.begins_with(">")
			if trans:
				d[2] = "idle"
			if act.begins_with("#") or act.begins_with("@"):
				d[2] = "idle"
			var step: float = d[6] if d[6] > 0.0 else _cycle(d) / 8.0
			var f := _make(vp, d)
			if act.begins_with("#"):
				f._gest = int(act.substr(1))
				f._wait = 1e9
			if act.begins_with("@"):
				f._gait = act.substr(1)
			if trans:
				_run(f, 1.0, v if act in [">stop", ">run"] else 0.0)
				if act == ">run":
					v = 1.25
				_run(f, 1.0, v if act in [">stop", ">run"] else 0.0)
				v = {">stop": 0.0, ">go": d[5], ">run": d[5]}.get(act, 0.0)
				if act not in [">stop", ">go", ">run"]:
					f.act = act.substr(1)
			else:
				_run(f, 1.6 if act != "kick" else 0.02, v)
			for i in 8:
				if i > 0:
					_run(f, step, v)
				var tall := maxf(f.scale.y, 0.72)
				if d[7] == 4:
					var c := f.position + Vector3(0, 1.64 * f.scale.y, 0)
					cam.position = c + Vector3(0, 0.45, -1.9).rotated(Vector3.UP, TAU * i / 8.0) * tall
					cam.look_at(c)
				elif d[7] == 2:
					var c := f.position + Vector3(0, 1.60 * f.scale.y, 0)
					cam.position = c + Vector3(0.35, 0.0, -1.7) * tall
					cam.look_at(c)
				else:
					var c := Vector3(f.position.x, 0.93 * tall, f.position.z)
					cam.position = c + (Vector3(6.4, 0.5, 0) if d[7] == 1 else Vector3(1.6, 0.9, 6.2 if d[7] == 3 else -6.2)) * tall
					cam.look_at(c)
				for w in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var s := vp.get_texture().get_image()
				s.convert(Image.FORMAT_RGB8)
				img.blit_rect(s, Rect2i(0, 0, W, H), Vector2i(i * W, r * H))
			f.free()
		img.save_png("%s/%s.png" % [out, n])
		runner.check(true, "Bildfolge %s" % n)


## Wie weit rutscht der tiefste Punkt der Sohle, während er am Boden ist?
func _slip() -> void:
	for d: Array in [["man", 5, 1.3], ["woman", 7, 1.25], ["elder", 1, 1.25], ["ranger", 0, 1.9], ["poacher", 0, 1.5], ["ranger", 0, 3.1], ["man", 5, 4.6], ["girl", 1, 1.6], ["boy", 1, 3.6]]:
		var f := _make(self, [d[0], d[1], "", "", ""])
		_run(f, 2.0, d[2])
		var last := {}
		var slip := 0.0
		var peak := 0.0
		var way := 0.0
		var deep := 0.0
		var air := 0
		for i in 240:
			_run(f, 1.0 / 120.0, d[2])
			var pts := _soles(f)
			var low := 0
			for j in pts.size():
				if pts[j].y < pts[low].y:
					low = j
			deep = minf(deep, pts[low].y)
			if pts[low].y > 0.01:
				air += 1
			elif not last.is_empty():
				var m: Vector3 = pts[low] - (last.p as PackedVector3Array)[low]
				m.y = 0.0
				slip += m.length()
				peak = maxf(peak, m.length() * 120.0)
				way += float(d[2]) / 120.0
			last = {"p": pts}
		print("   %-8s %.2f m/s: rutscht %4.1f %% des Wegs am Boden, höchstens %.2f m/s, Sohle bis %.1f cm im Boden, %2.0f %% in der Luft" % [d[0], d[2], slip / maxf(way, 0.01) * 100.0, peak, -deep * 100.0, air / 2.4])
		f.free()


func _soles(f: Figure) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in 2:
		var x := (f.part["Shin%d" % s] as Node3D).global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -Folk.SHIN, 0))
		if f.part.has("Foot%d" % s) and f.get("_foot") != null:
			x = (f.part["Foot%d" % s] as Node3D).global_transform
		for z: float in [0.044, -0.03, -0.108]:
			out.append(x * Vector3(0, -0.04, z))
	return out


func _cost() -> void:
	var all := 0.0
	var n := 0
	for d: Array in [["man", 5, "idle", "", "", 0.0], ["man", 5, "", "", "", 1.3], ["boy", 1, "", "", "", 3.6], ["woman", 2, "", "", "jug", 1.2], ["woman", 1, "talk", "", "", 0.0], ["woman", 4, "pound", "pestle", "", 0.0], ["man", 4, "hoe", "hoe", "", 0.0], ["woman", 6, "sweep", "broom", "", 0.0], ["man", 3, "sit", "", "", 0.0], ["man", 3, "drum", "", "", 0.0], ["girl", 3, "dance", "", "", 0.0], ["tourist", 0, "photo", "camera", "", 0.0], ["boy", 0, "wave", "", "", 0.0]]:
		var figs: Array[Figure] = []
		for i in 20:
			var f := _make(self, d)
			f.position.x = i
			figs.append(f)
		var best := INF
		for rep in 7:
			var t := Time.get_ticks_usec()
			for j in 60:
				for f in figs:
					f.tick(1.0 / 60.0, d[5], Vector3(3, 1, -9))
			best = minf(best, (Time.get_ticks_usec() - t) / 1200.0)
		print("   %-6s %-6s %4.1f m/s: %.1f µs" % [d[0], d[2], d[5], best])
		all += best
		n += 1
		for f in figs:
			f.free()
	print("   Mittel: %.2f µs je tick" % (all / n))
	runner.check(true, "gemessen")


func _takes(file: String, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var mv: Moves = load(file)
	var vp := SubViewport.new()
	vp.size = Vector2i(16 * 118, 6 * 236)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.70, 0.80, 0.90)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.92, 0.88, 0.84)
	e.environment.ambient_light_energy = 0.7
	vp.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.55 + PI, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 12.0
	cam.position = Vector3(0, 6.0, 30)
	cam.make_current()
	var names := mv.clips.keys()
	for from in range(0, names.size(), 6):
		var made: Array[Node] = []
		for r in 6:
			if from + r >= names.size():
				break
			var n: StringName = names[from + r]
			var l := mv.length(n)
			var tag := Label3D.new()
			vp.add_child(tag)
			made.append(tag)
			tag.text = "%s  %.0f s, je Bild %.1f s" % [n, l, l / 16.0]
			tag.font_size = 40
			tag.pixel_size = 0.005
			tag.modulate = Color.BLACK
			tag.outline_size = 0
			tag.position = Vector3(-5.5, 11.9 - r * 2.0, 2)
			for i in 16:
				var f := _make(vp, ["man", 2 + r % 2 * 3, "take", "", ""])
				made.append(f)
				f.position = Vector3((i - 7.5) * 1.0, 10.02 - r * 2.0, 0)
				f.rotation.y = PI + 0.45
				f.rig = {"moves": mv, "clip": n, "t": l * i / 16.0}
				f.tick(0.016, 0.0)
		for w in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/takes_%02d.png" % [out, from / 6])
		for m in made:
			m.free()
	runner.check(true, "%d Aufnahmen" % names.size())
