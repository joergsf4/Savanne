class_name QuestManager
extends Node3D
## Verfolgt den aktiven Auftrag, erzeugt seine Objekte und meldet Funksprüche.

signal finished(q: Quest, pay: int, quality: float)
signal started(q: Quest)
signal radio_call(q: Quest)
signal stepped

var world: WorldGen
var factory: QuestFactory
var active: Quest
var nodes: Dictionary = {}
var herds: Array[Herd] = []
var prompt := ""
var prompt_action := ""     ## Aktion, die der Hinweis verlangt (zum Antippen)
var hold := 0.0
var radio: Quest
var radio_t := 0.0
var stress := 0.0
var salts: Dictionary = {}
var _crew: Array[Person] = []
var _next_radio := 170.0
var _cache: Dictionary = {}
var _mark: Node3D              ## Ring und Pfeil am Ziel
var _mark_key := ""
var _arrow: MeshInstance3D


func setup(w: WorldGen, yards: Dictionary) -> void:
	world = w
	factory = QuestFactory.new(w, yards)


func offers_for(place: Dictionary) -> Array[Quest]:
	if not _cache.has(place.id):
		_cache[place.id] = factory.offers(place, int(salts.get(place.id, 0)))
	return _cache[place.id]


func start(q: Quest) -> void:
	active = q
	radio = null
	_cache.erase(q.place)
	salts[q.place] = int(salts.get(q.place, 0)) + 1
	for e: Dictionary in q.entities:
		_spawn(e)
	started.emit(q)
	Game.sfx("accept")


func abandon() -> void:
	if active != null:
		Game.rep = maxi(Game.rep - 2, 0)
		_log(active, "aborted", 0, 0.0)
		_clear()
		Game.toast("Auftrag abgebrochen")


## Eintrag fürs Tagebuch
func _log(q: Quest, state: String, pay: int, quality: float) -> void:
	var tasks: Array = q.steps.map(func(s: Dictionary) -> String: return s.text)
	Game.journal.append({"state": state, "kind": q.kind, "title": q.title, "text": q.text, "place": world.places[q.place].name, "tasks": tasks, "idx": q.idx,
		"reward": q.reward, "pay": pay, "quality": quality, "thanks": q.thanks, "day": Game.day, "clock": Game.clock})
	if Game.journal.size() > 200:
		Game.journal.pop_front()


func _clear() -> void:
	active = null
	hold = 0.0
	stress = 0.0
	prompt = ""
	Game.truck.set_extra_mass(0.0)
	Game.truck.show_cargo("")
	Game.truck.detach_trailer()
	for p in _crew:
		_leave(p)
	_crew.clear()
	for id: String in nodes:
		if is_instance_valid(nodes[id]):
			_leave(nodes[id])
	nodes.clear()


## Objekte erst entfernen, wenn der Spieler weit genug weg ist.
func _leave(n: Node3D) -> void:
	n.remove_from_group("winchable")
	n.add_to_group("leftover")


func _apply_cargo() -> void:
	var c := active.cargo
	if not c.has("trailer"):
		Game.truck.detach_trailer()
	if c.is_empty():
		Game.truck.set_extra_mass(0.0)
		Game.truck.show_cargo("")
	elif c.has("trailer"):
		Game.truck.set_extra_mass(0.0)
		Game.truck.show_cargo("")
		if Game.truck.trailer == null:
			Game.truck.attach_trailer(c.trailer, c.mass)
	elif c.has("crew"):
		Game.truck.show_cargo("")
		Game.truck.set_extra_mass(0.0 if c.get("out", false) else float(c.mass))
		if not c.get("out", false):
			Game.truck.show_crew(c.crew)
	else:
		Game.truck.set_extra_mass(c.mass)
		Game.truck.show_cargo(c.model, int(c.get("seed", -1)), str(c.get("role", "")))


func ent_pos(id: String) -> Vector3:
	var n: Node3D = nodes.get(id)
	if n == null or not is_instance_valid(n):
		for e: Dictionary in active.entities:
			if e.id == id:
				return e.pos
		return Vector3.ZERO
	return (n as Herd).center() if n is Herd else n.global_position


func target_pos() -> Vector3:
	if active == null:
		return Vector3.INF
	var s := active.step()
	if s.is_empty():
		return Vector3.INF
	if s.t == "photo":
		return _herd(s.herd).center()
	if s.t == "herd":
		return s.pos
	return ent_pos(s.ent) if s.has("ent") else s.pos


## Einladen und Abgeben im Hof eines Ortes: großzügiger Umkreis, auch für alte Spielstände
func _in_yard(s: Dictionary) -> bool:
	return s.get("t", "") == "act" and s.has("pos") and not s.has("ent") and not s.has("dur")


func _reach(s: Dictionary) -> float:
	return maxf(float(s.r), 16.0) if _in_yard(s) else float(s.r)


## Was der laufende Auftrag an diesem Ort verlangt, "" wenn nichts
func task_at(place: Dictionary) -> String:
	if active == null:
		return ""
	var s := active.step()
	if s.is_empty() or not _in_yard(s) or WorldGen.flat_dist(s.pos, place.pos) > float(place.r):
		return ""
	return s.prompt


## Dasselbe wie [A] am Hof, aber aus dem Ortsmenü heraus
func do_task() -> bool:
	if active.step().get("hitch", false) and not Game.truck.trailer_fits():
		Game.toast("Hinter dem Auto ist kein Platz für den Anhänger, stell dich anders hin")
		return false
	_advance()
	return true


## Zeigt die Stelle in der Landschaft, solange dort etwas zu tun ist.
func _show_mark() -> void:
	var s := active.step() if active != null else {}
	var on: bool = s.get("t", "") == "act"
	var key := "%d/%s" % [active.idx, active.title] if on else ""
	if key != _mark_key:
		_mark_key = key
		if _mark != null:
			_mark.queue_free()
			_mark = null
		if on:
			_make_mark(s)
	if _mark != null:
		var p := target_pos()
		if s.has("ent"):
			_mark.global_position = p
		_arrow.position.y = 4.6 + sin(Time.get_ticks_msec() * 0.003) * 0.25
		_arrow.rotation.y = Time.get_ticks_msec() * 0.0012


func _make_mark(s: Dictionary) -> void:
	var p := target_pos()
	_mark = Node3D.new()
	_mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_mark)
	_mark.global_position = p
	var gold := Color(1.0, 0.74, 0.22)
	var k := MeshKit.new()
	k.cyl(Vector3(0, 0, 0), Vector3(0, 0.75, 0), 0.0, 0.42, gold, 4, gold)
	_arrow = k.instance()
	_mark.add_child(_arrow)
	var parts: Array[MeshInstance3D] = [_arrow]
	if _in_yard(s):
		var r := _reach(s)
		var g := MeshKit.new()
		for i in 48:
			var a := TAU * i / 48.0
			var q := world.ground(p.x + cos(a) * r, p.z + sin(a) * r) - p
			g.box(q + Vector3(0, 0.10, 0), Vector3(0.22, 0.12, 1.1), gold, Vector3(0, -a, 0))
		var ring := g.instance()
		_mark.add_child(ring)
		parts.append(ring)
		# Die Ware steht sichtbar neben dem, der sie übergibt
		var c: Dictionary = s["do"][0][1] if s["do"][0][0] == "load" else {}
		if not c.is_empty() and not c.has("trailer") and not c.has("crew") and not c.has("seed") and str(c.get("model", "")) != "":
			var m := Models.cargo(c.model)
			_mark.add_child(m)
			m.global_position = world.ground(p.x + 1.5, p.z + 0.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = gold
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in parts:
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 260.0


func _herd(id: int) -> Herd:
	return herds[clampi(id, 0, herds.size() - 1)]


func _process(dt: float) -> void:
	if not Game.playing or Game.truck == null:
		return
	prompt = ""
	prompt_action = ""
	_show_mark()
	for n in get_tree().get_nodes_in_group("leftover"):
		if (n as Node3D).global_position.distance_to(Game.truck.global_position) > 180.0:
			n.queue_free()
	if active == null:
		_radio(dt)
		return
	if active.time_left > 0.0:
		active.time_left -= dt
		if active.time_left <= 0.0:
			active.late = true
			active.time_left = 0.0
			Game.toast("Die Zeit ist um. Hilfe wird trotzdem noch gebraucht!")
	_wear(dt)
	_step(dt)


func _radio(dt: float) -> void:
	if radio != null:
		radio_t -= dt
		if radio_t <= 0.0:
			radio = null
		elif Input.is_action_just_pressed("interact"):
			start(radio)
		elif Input.is_action_just_pressed("decline"):
			radio = null
		return
	_next_radio -= dt
	if _next_radio <= 0.0:
		_next_radio = randf_range(200.0, 340.0)
		radio = factory.radio(Game.truck.global_position)
		if radio != null:
			radio_t = 18.0
			radio_call.emit(radio)
			Game.sfx("radio")


func _wear(dt: float) -> void:
	var c := active.cargo
	if c.is_empty():
		return
	if c.get("out", false):
		return
	var tl := Game.truck.trailer
	var over := (tl.shake if tl != null else Game.truck.shake) - float(c.limit)
	if tl != null and tl.tipped():
		over += 2.0
	if over > 0.0:
		c.q = maxf(float(c.q) - over * dt * 0.02, 0.0)


func _step(dt: float) -> void:
	var s := active.step()
	var t := Game.truck
	var d := WorldGen.flat_dist(t.global_position, target_pos())
	match s.t:
		"act", "photo":
			if d > _reach(s):
				hold = 0.0
				return
			if t.speed_kmh() > 3.0:
				prompt = "Anhalten"
				hold = 0.0
				return
			if s.get("hitch", false) and not t.trailer_fits():
				prompt = "Hinter dem Auto ist kein Platz für den Anhänger, stell dich anders hin"
				hold = 0.0
				return
			prompt = ("%s %s" % [Game.glyph("interact"), s.prompt]).strip_edges()
			prompt_action = "interact"
			var need := float(s.get("dur", 0.0))
			if need > 0.0:
				prompt += " (halten)"
				if Input.is_action_pressed("interact"):
					hold += dt / need
					if s.get("crew", false):
						_crew_out(s.ent)
					if hold >= 1.0:
						_advance()
				else:
					hold = maxf(hold - dt, 0.0)
			elif Input.is_action_just_pressed("interact"):
				_advance()
		"search":
			if WorldGen.flat_dist(t.global_position, s.get("real", s.pos)) < float(s.r):
				if float(s.area) > 0.0:
					Game.toast("Gefunden!")
				_advance()
		"pull":
			var p := ent_pos(s.ent)
			var done := false
			if s.has("road"):
				done = world.road_dist(p.x, p.z) > float(s.road)
			else:
				if not s.has("from"):
					s["from"] = p
				done = WorldGen.flat_dist(p, s.from) > float(s.dist)
			if not t.winch.attached and d < 28.0:
				prompt = "%s Winde anhängen (langsam, Ziel vor dem Auto)" % Game.glyph("winch")
				prompt_action = "winch"
			if done:
				t.winch.detach()
				_advance()
		"calm":
			_calm(s, d, dt)
		"chase":
			var car := nodes[s.ent] as PoacherCar
			car.run = car.run or d < 75.0
			if d < 24.0:
				hold += dt / float(s.dur)
			elif d > 60.0:
				hold = maxf(hold - dt * 0.05, 0.0)
			prompt = "Dranbleiben! %d %%" % int(hold * 100.0) if d < 24.0 else "Aufholen: %d m Abstand" % int(d)
			if hold >= 1.0 or car.at_end():
				car.surrender()
				_advance()
		"wait":
			var car := nodes[s.ent] as PoacherCar
			if WorldGen.flat_dist(t.global_position, s.pos) > 22.0:
				prompt = "Zurück zur Sperre!"
				car.run = false
				return
			car.hide_away(false)
			car.stop_for_truck = true
			car.run = true
			prompt = "Da kommen sie. Stehen bleiben!"
			if car.v < 0.1 and d < 20.0 or car.at_end():
				car.surrender()
				_advance()
		"herd":
			var hd := WorldGen.flat_dist(ent_pos(s.ent), s.pos)
			prompt = "Herde ist noch %d m vom Wasser entfernt" % int(maxf(hd - float(s.r), 0.0))
			if hd < float(s.r):
				_advance()


func _calm(s: Dictionary, d: float, dt: float) -> void:
	var v := Game.truck.speed_kmh()
	var top := float(s.get("kmh", 10.0))
	var near := float(s.get("near", 50.0))
	if d < near and v > top:
		stress = minf(stress + (v - top) * dt * 0.06, 1.0)
	else:
		stress = maxf(stress - dt * 0.10, 0.0)
	if d < near:
		prompt = "%s %d %%" % [s.get("word", "Unruhe"), int(stress * 100.0)]
	if stress >= 1.0:
		stress = 0.0
		var n: Node3D = nodes[s.ent]
		var away := n.global_position - Game.truck.global_position
		away.y = 0.0
		away = away.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
		for k: float in ([170.0, 130.0, 90.0] if n is Camp else []) + [70.0, 50.0, 30.0, 0.0]:
			var p := n.global_position + away * k
			if world.reachable(p) and world.surface_at(p.x, p.z) != WorldGen.Surf.WATER:
				if n is Camp:
					(n as Camp).place(world.ground(p.x, p.z))
				else:
					n.global_position = world.ground(p.x, p.z) - Vector3(0, 0.25, 0)
				break
		Game.toast(s.get("fail", "Sie ist erschrocken und ein Stück weitergehumpelt"))
	elif d < float(s.r) and v < 5.0:
		_advance()


func _advance() -> void:
	var s := active.step()
	hold = 0.0
	stress = 0.0
	active.idx += 1
	stepped.emit()
	for a: Array in s.get("do", []):
		match a[0]:
			"load":
				active.cargo = (a[1] as Dictionary).duplicate()
				_apply_cargo()
				Game.toast(("%s: angekuppelt" if active.cargo.has("trailer") else "%s: an Bord") % active.cargo.get("name", "Ladung"))
			"unload":
				active.set_meta("q", active.cargo.get("q", 1.0))
				active.cargo = {}
				_apply_cargo()
			"remove":
				if nodes.has(a[1]):
					(nodes[a[1]] as Node).queue_free()
					nodes.erase(a[1])
				active.entities = active.entities.filter(func(e: Dictionary) -> bool: return e.id != a[1])
			"arrest":
				var n: Node = nodes.get(a[1])
				if n is Camp or n is PoacherCar:
					n.call("surrender")
			"crew_in":
				for p in _crew:
					p.queue_free()
				_crew.clear()
				active.cargo.erase("out")
				_apply_cargo()
			"say":
				Game.toast(a[1])
			"timer":
				active.time_left = a[1]
	if active.idx >= active.steps.size():
		_finish()
	else:
		Game.sfx("step")
		Game.save_game()


## Die Wildhüter steigen aus und gehen auf die Wilderer zu.
func _crew_out(id: String) -> void:
	if active.cargo.get("out", false) and not _crew.is_empty():
		return
	active.cargo["out"] = true
	_apply_cargo()
	var t := Game.truck
	var goal := ent_pos(id)
	var dir := (goal - t.global_position)
	dir.y = 0.0
	dir = dir.normalized()
	for i in int(active.cargo.crew):
		var p := Person.new()
		add_child(p)
		p.setup(3 + i * 4, "ranger")
		var o := t.global_position + t.global_basis.x * (1.6 if i == 0 else -1.6)
		p.global_position = world.ground(o.x, o.z)
		var side := Vector3(-dir.z, 0, dir.x) * (1.3 if i == 0 else -1.3)
		p.walk_to(goal - dir * 2.6 + side)
		_crew.append(p)


func _finish() -> void:
	var q := active
	var quality: float = q.get_meta("q", 1.0)
	var pay := int(q.reward * (0.4 + 0.6 * quality) * (0.6 if q.late else 1.0))
	Game.money += pay
	Game.rep += q.rep if quality > 0.5 and not q.late else maxi(q.rep / 2, 1)
	Game.done_count += 1
	_log(q, "late" if q.late else "done", pay, quality)
	_clear()
	finished.emit(q, pay, quality)
	Game.sfx("success")
	Game.save_game()


# --- Objekte --------------------------------------------------------------

func _spawn(e: Dictionary) -> void:
	var n: Node3D
	var p: Vector3 = e.pos
	match e.kind:
		"person":
			var per := Person.new()
			per.setup(int(e.get("seed", 1)), str(e.get("role", "")))
			per.always_wave = true
			n = per
		"camp":
			var c := Camp.new()
			add_child(c)
			c.setup(world, int(e.seed))
			c.place(p)
			nodes[e.id] = c
			return
		"pcar":
			var c := PoacherCar.new()
			add_child(c)
			c.setup(world, e.path, p, int(e.seed))
			c.hide_away(e.get("hide", false) and active.idx <= 2)   # ab der Sperre sichtbar
			nodes[e.id] = c
			return
		"antelope":
			n = Models.animal("antelope")
			(n as Critter).run_alone(7, true)
		"cattle":
			var h := Herd.new()
			add_child(h)
			h.setup(world, "cattle", p, 7, 5)
			h.goal = e.goal
			nodes[e.id] = h
			return
		_:
			n = _body(e)
			p.y += 0.7
	add_child(n)
	if e.has("basis"):
		n.global_transform = Transform3D(e.basis as Basis, e.pos as Vector3)
	else:
		n.global_position = p
		n.rotation.y = e.yaw
	n.reset_physics_interpolation()
	nodes[e.id] = n


func _body(e: Dictionary) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs := CollisionShape3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	match e.kind:
		"log":
			b.mass = 700.0
			var c := CylinderShape3D.new()
			c.radius = 0.38
			c.height = 7.2
			cs.shape = c
			cs.rotation.z = PI * 0.5
			b.angular_damp = 3.0
			b.add_child(Models.log_trunk())
		"rock":
			b.mass = 1500.0
			var m := Models.boulder()
			cs.shape = m.mesh.create_convex_shape()
			b.angular_damp = 2.0
			b.add_child(m)
		"calf":
			b.mass = 450.0
			var x := BoxShape3D.new()
			x.size = Vector3(0.75, 1.15, 1.5)
			cs.shape = x
			cs.position.y = 0.6
			b.angular_damp = 6.0
			b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			b.center_of_mass = Vector3(0, 0.15, 0)
			var calf := Models.animal("calf")
			calf.run_alone(3)
			b.add_child(calf)
		_:
			b.mass = 1250.0
			var x := BoxShape3D.new()
			x.size = Vector3(1.55, 0.95, 3.7)
			cs.shape = x
			cs.position.y = 0.55
			pm.friction = 0.55 if e.kind == "stuck" else 1.0
			b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			b.center_of_mass = Vector3(0, 0.25, 0)
			b.angular_damp = 2.0
			b.add_child(Models.small_car(Color(0.75, 0.62, 0.30) if e.kind == "stuck" else Color(0.55, 0.30, 0.26)))
	b.physics_material_override = pm
	b.add_child(cs)
	b.set_meta("label", e.get("label", "Hindernis"))
	if e.kind != "car":
		b.add_to_group("winchable")
	return b


func to_dict() -> Dictionary:
	if active == null:
		return {"salts": salts}
	for e: Dictionary in active.entities:
		var n: Node3D = nodes.get(e.id)
		if n == null or not is_instance_valid(n):
			continue
		if n is Herd:
			e.pos = (n as Herd).center()
		else:
			e.pos = n.global_position
			e["basis"] = n.global_basis
	return {"salts": salts, "active": active.to_dict()}


func restore(d: Dictionary) -> void:
	salts = d.get("salts", {})
	if d.has("active"):
		active = Quest.from_dict(d.active)
		for e: Dictionary in active.entities:
			_spawn(e)
		_apply_cargo()
		# Zwischen Festnahme und Einsteigen gespeichert: Wildhüter stehen wieder draußen
		if active.cargo.get("out", false):
			for e: Dictionary in active.entities:
				if e.kind == "camp" or e.kind == "pcar":
					_crew_out(e.id)
					(nodes[e.id] as Node).call("surrender")
