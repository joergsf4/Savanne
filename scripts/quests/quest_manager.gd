class_name QuestManager
extends Node3D
## Verfolgt den aktiven Auftrag, erzeugt seine Objekte und meldet Funksprüche.

signal finished(q: Quest, pay: int, quality: float)
signal started(q: Quest)
signal radio_call(q: Quest)
signal stepped
signal well_done(village: String)

const WEAR := 0.014         ## Schaden je Sekunde und m/s² über der Schwelle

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
var arrest: Arrest
var settlements: Array[Settlement] = []
var _crates := 0
var _lost := 0.0               ## Sekunden ohne Anschluss an den Fluchtwagen
var _grace := 0.0              ## Schonzeit beim Anschleichen
var _next_radio := 170.0
var _cache: Dictionary = {}
var _mark: Node3D              ## Ring und Pfeil am Ziel
var _mark_key := ""
var _arrow: MeshInstance3D


func setup(w: WorldGen, yards: Dictionary) -> void:
	world = w
	factory = QuestFactory.new(w, yards)


## Aushang am Brett. Er wechselt täglich und nach jedem angenommenen Auftrag.
func offers_for(place: Dictionary) -> Array[Quest]:
	var salt := int(salts.get(place.id, 0))
	var n := intro()
	var pr := project()
	var night: bool = place.kind == "village" and (Game.clock > 17.0 or Game.clock < 4.0) and int(salts.get("night", 0)) != _evening()
	# Was gerade läuft, hängt nicht noch einmal am Brett
	var busy: String = active.get_meta("extra", active.kind) if active != null else ""
	if active != null and salts.get("intro_on", false):
		busy = "intro"
	var key := [Game.day, salt, n, pr, night, busy]
	var c: Array = _cache.get(place.id, [])
	if not c.is_empty() and c[0] == key:
		return c[1]
	var out: Array[Quest] = []
	if n < 3 and busy != "intro":
		_extra(out, factory.intro(place, n), "intro")
	elif n >= 3:
		if night:
			factory.rng.seed = hash([world.seed_value, place.id, _evening(), "vermisst"])
			_extra(out, factory.make("search", place), "night")
		if not pr.is_empty() and pr.stage < 3 and busy != "project":
			factory.rng.seed = hash([world.seed_value, "brunnen", pr.id, pr.stage])
			var q := factory.make("project", world.places[pr.id], pr.stage)
			var src: Vector3 = q.steps[0].pos
			if place.id == pr.id or WorldGen.flat_dist(src, place.pos) < float(place.r):
				q.place = place.id
				_extra(out, q, "project")
	for q in factory.offers(place, salt + Game.day * 131):
		if out.size() < 3:
			out.append(q)
	_cache[place.id] = [key, out]
	return out


func _extra(out: Array[Quest], q: Quest, what: String) -> void:
	if q != null:
		q.set_meta("extra", what)
		out.append(q)


## Nach Mitternacht gehört die Nacht noch zum Vortag.
func _evening() -> int:
	return Game.day if Game.clock > 12.0 else Game.day - 1


## Wie viele der drei Einstiegsaufträge erledigt sind
func intro() -> int:
	return int(salts.get("intro", 0 if Game.done_count == 0 else 3))


## Dorf, das gerade seinen Brunnen baut: {id, name, stage}; {} wenn alle fertig sind
func project() -> Dictionary:
	var wells: Dictionary = salts.get("wells", {})
	var best := {}
	var bd := INF
	for p in world.places:
		var st := int(wells.get(p.id, 0))
		if p.kind != "village" or st >= WindPump.STAGES:
			continue
		var d := WorldGen.flat_dist(p.pos, world.places[0].pos) - st * 1e5
		if d < bd:
			bd = d
			best = {"id": int(p.id), "name": str(p.name), "stage": st}
	return best


func has_well(id: int) -> bool:
	return int((salts.get("wells", {}) as Dictionary).get(id, 0)) >= WindPump.STAGES


func _set_stage(id: int, stage: int) -> void:
	var wells: Dictionary = salts.get_or_add("wells", {})
	wells[id] = maxi(int(wells.get(id, 0)), stage)
	show_wells()


## Spende für Pumpe und Windrad: Damit ist der Brunnen fertig, und das Dorf feiert.
func donate() -> void:
	var pr := project()
	if pr.is_empty() or pr.stage != 3 or Game.money < WindPump.COST:
		return
	Game.money -= WindPump.COST
	Game.rep += 20
	_set_stage(pr.id, WindPump.STAGES)
	for s in settlements:
		if int(s.info.id) == pr.id:
			s.life.celebrate(150.0)
	Game.sfx("success")
	Game.journal.append({"state": "done", "kind": "project", "title": "Brunnen für %s" % pr.name, "text": "Ein Tiefbrunnen mit Windrad, gebaut aus deinen Lieferungen.", "place": pr.name, "tasks": ["Ziegel bringen", "Wasser für den Mörtel bringen", "Holz für den Turm bringen", "%d Münzen für Pumpe und Windrad spenden" % WindPump.COST], "idx": 4,
		"reward": 0, "pay": -WindPump.COST, "quality": 1.0, "thanks": "Das Windrad dreht sich, das Wasser läuft! %s zahlt dir ab jetzt 10 %% mehr." % pr.name, "day": Game.day, "clock": Game.clock})
	well_done.emit(str(pr.name))
	Game.save_game()


## Baustand aller Brunnen in den Dörfern zeigen
func show_wells() -> void:
	var pr := project()
	var wells: Dictionary = salts.get("wells", {})
	for s in settlements:
		var id := int(s.info.id)
		if int(wells.get(id, 0)) > 0 or id == pr.get("id", -1):
			s.set_pump(int(wells.get(id, 0)))


## Lohn mit Dachträger und dem Dank von Dörfern mit neuem Brunnen
func pay_of(q: Quest) -> int:
	var k := 1.25 if q.kind == "delivery" and Game.has_upgrade("rack") else 1.0
	return int(q.reward * (k + (0.1 if has_well(q.place) else 0.0)))


func start(q: Quest) -> void:
	var what: String = q.get_meta("extra", "")
	if what == "intro":
		salts["intro"] = intro()
	salts["intro_on"] = what == "intro"
	if what == "night":
		salts["night"] = _evening()
	elif what == "" and q in (_cache.get(q.place, [[], []])[1] as Array):
		# Nur Aufträge vom Brett machen dort Platz für neue, Funksprüche nicht
		salts[q.place] = int(salts.get(q.place, 0)) + 1
	q.reward = pay_of(q)
	active = q
	radio = null
	_lost = 0.0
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
	Game.truck.rush = false
	if arrest != null:
		_leave(arrest)
		arrest = null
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
			var who: Array = c.get("caught", [])
			for i in who.size():
				Game.truck.show_caught(i, who[i])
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
	if s.get("t", "") != "act" or not s.has("pos") or s.has("ent"):
		return false
	return s.has("yard") or not s.has("dur") or s.has("hitch") or (s.get("do", []) as Array).any(func(a: Array) -> bool: return a[0] == "unload")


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
		if ((n as Herd).center() if n is Herd else (n as Node3D).global_position).distance_to(Game.truck.global_position) > 180.0:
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


## Auf der Jagd zählt nur das Tempo: Anfahrt, Verfolgung und Anhalten ohne Abzug
func rush() -> bool:
	if active == null or not active.cargo.has("crew"):
		return false
	for i in range(maxi(active.idx - 1, 0), active.steps.size()):
		if active.steps[i].t in ["chase", "wait"]:
			return true
	return false


func _rattle() -> float:
	var tl := Game.truck.trailer
	return (tl.shake if tl != null else Game.truck.shake) - float(active.cargo.limit)


## Hinweis im Balken für Fracht und Fahrgäste
func cargo_note() -> String:
	if rush():
		return "Gib Gas!"
	if not active.cargo.get("out", false) and _rattle() > 0.0:
		return "sanfter fahren!"
	return "%d %%" % int(float(active.cargo.q) * 100.0)


func _wear(dt: float) -> void:
	Game.truck.rush = rush()
	var c := active.cargo
	if c.is_empty():
		return
	if c.get("out", false) or Game.truck.rush:
		return
	var tl := Game.truck.trailer
	var over := _rattle()
	if tl != null and tl.settled() and tl.tipped():
		over += 2.0
	if over > 0.0:
		c.q = maxf(float(c.q) - over * dt * WEAR, 0.0)


func _step(dt: float) -> void:
	var s := active.step()
	var t := Game.truck
	var d := WorldGen.flat_dist(t.global_position, target_pos())
	match s.t:
		"act" when s.get("crew", false):
			_arrest_step(s, d)
		"act" when arrest != null:
			_board_step(s, d, dt)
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
					if hold >= 1.0:
						_advance()
				else:
					hold = maxf(hold - dt, 0.0)
			elif Input.is_action_just_pressed("interact"):
				_advance()
		"search":
			if WorldGen.flat_dist(t.global_position, s.get("real", s.pos)) < float(s.r):
				_advance()
				if float(s.area) > 0.0:
					Game.toast("Gefunden! Jetzt ganz langsam" if active != null and active.step().get("t", "") == "calm" else "Gefunden!")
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
			if not car.run:
				if d < 100.0:
					car.limit = 15.5
					_crates = 0
					_lost = 0.0
					_flee(car, s.ent)
				else:
					prompt = "Näher ran: %d m" % int(d)
				return
			if d < 30.0:
				hold += dt / float(s.dur) * (1.3 if d < 18.0 else 1.0)
				prompt = "Dranbleiben!"
			elif d < 80.0:
				prompt = "Aufholen! %d m Abstand" % int(d)
			else:
				hold = maxf(hold - dt * 0.03, 0.0)
				prompt = "Sie hängen dich ab! %d m Abstand" % int(d)
			if hold > 0.22 * (_crates + 1) and _crates < 3 and d < 45.0:
				if _crates == 0:
					Game.toast("Vorsicht, sie werfen Kisten ab!")
				_crates += 1
				car.drop_crate()
			_lost = _lost + dt if d > 130.0 else maxf(_lost - dt, 0.0)
			if _lost > 15.0 or car.at_end() and d > 80.0:
				# Kein Scheitern, aber weniger Lohn
				active.reward = int(active.reward * 0.6)
				Game.toast("Abgehängt! Aber weit kamen sie nicht, der Motor ist verreckt")
				car.surrender()
				_advance()
			elif hold >= 1.0 or car.at_end() or car.boxed > 2.0 and hold > 0.3:
				Game.toast("Eingekeilt, sie geben auf!" if car.boxed > 2.0 else "Der Motor kocht, sie halten an!")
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


func _flee(car: PoacherCar, id: String) -> void:
	for e: Dictionary in active.entities:
		if e.id != id:
			continue
		if car.flee(Game.truck.global_position, e.get("back", PackedVector2Array())):
			e["path"] = car.path
		e.erase("back")
	Game.toast("Sie haben euch gesehen! Hinterher!")
	Game.sfx("radio")


func _arrest_step(s: Dictionary, d: float) -> void:
	var t := Game.truck
	if arrest != null:
		prompt = "Die Wildhüter nehmen die Jäger fest"
		hold = arrest.progress()
		if arrest.secured:
			_advance()
		return
	hold = 0.0
	if d > _reach(s):
		return
	var n: Node3D = nodes[s.ent]
	if t.speed_kmh() > 3.0:
		prompt = "Anhalten"
	elif n is Camp or not (n as PoacherCar).people.is_empty():
		prompt = ("%s %s" % [Game.glyph("interact"), s.prompt]).strip_edges()
		prompt_action = "interact"
		if Input.is_action_pressed("interact"):
			_crew_out(s.ent)


func _board_step(s: Dictionary, d: float, dt: float) -> void:
	var near := d < _reach(s) + 14.0
	var still := Game.truck.speed_kmh() < 3.0
	arrest.board(dt, near and still)
	prompt = "Zurück zu den Wildhütern" if not near else ("Alle steigen ein, kurz warten" if still else "Anhalten, damit alle einsteigen können")
	if arrest.done:
		_advance()


func _calm(s: Dictionary, d: float, dt: float) -> void:
	var v := Game.truck.speed_kmh()
	var top := float(s.get("kmh", 10.0))
	var near := float(s.get("near", 50.0))
	if d < near and v > top and _grace < float(s.get("grace", 2.0)):
		_grace += dt        # erst einmal bremsen dürfen
	elif d < near and v > top:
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
	_grace = 0.0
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
				if active.cargo.has("crew"):
					_hand_over(active.cargo)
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
				if arrest != null:
					active.cargo["caught"] = arrest.seeds
					active.cargo["mass"] = float(active.cargo.mass) + 75.0 * arrest.seeds.size()
					arrest.queue_free()
					arrest = null
				active.cargo.erase("out")
				_apply_cargo()
			"build":
				_set_stage(int(a[1]), int(a[2]))
			"say":
				Game.toast(a[1])
			"timer":
				active.time_left = a[1]
	if active.idx >= active.steps.size():
		_finish()
	else:
		Game.sfx("step")
		Game.save_game()


## Die Wildhüter steigen aus und nehmen die Jäger fest.
func _crew_out(id: String) -> void:
	active.cargo["out"] = true
	_apply_cargo()
	Game.sfx("door")
	var n := nodes[id] as Node3D
	n.call("surrender")
	var who: Array[Person] = (n as Camp).people if n is Camp else (n as PoacherCar).people
	var at: Array[Vector3] = []
	for i in int(active.cargo.crew):
		var o := Game.truck.global_transform * Vector3(1.5, 0, 0.1 + 0.9 * i)
		at.append(world.ground(o.x, o.z))
	arrest = Arrest.new()
	add_child(arrest)
	arrest.global_position = n.global_position
	arrest.setup(who, n.call("obstacles"), int(active.cargo.crew), at)
	who.clear()


## An der Rangerstation: Die Wildhüter bringen die Festgenommenen ins Haus.
func _hand_over(c: Dictionary) -> void:
	var t := Game.truck
	var home: Settlement
	for s in settlements:
		if home == null or WorldGen.flat_dist(s.info.pos, t.global_position) < WorldGen.flat_dist(home.info.pos, t.global_position):
			home = s
	if home == null or home.doors.is_empty():
		return
	var door := home.doors[0]
	for q in home.doors:
		if WorldGen.flat_dist(q, t.global_position) < WorldGen.flat_dist(door, t.global_position):
			door = q
	var who: Array = c.get("caught", [])
	for i in who.size() + int(c.crew):
		var ranger := i >= who.size()
		var p := Person.new()
		add_child(p)
		p.setup(3 + (i - who.size()) * 4 if ranger else int(who[i]), "ranger" if ranger else "poacher")
		p.pose = "" if ranger else "cuffed"
		p.pace = 1.5
		var o := t.global_transform * (Vector3(1.6, 0, 0.1 + 0.9 * (i - who.size())) if ranger else Vector3(-0.8 + 0.8 * i, 0, 2.8 + 0.5 * (i % 2)))
		o += home.push(o, 0.3)
		p.global_position = world.ground(o.x, o.z)
		p.go_inside(door, home)


func _finish() -> void:
	var q := active
	var quality: float = q.get_meta("q", 1.0)
	var intro_before := intro()
	var pay := int(q.reward * (0.4 + 0.6 * quality) * (0.6 if q.late else 1.0))
	Game.money += pay
	Game.rep += q.rep if quality > 0.5 and not q.late else maxi(q.rep / 2, 1)
	Game.done_count += 1
	if salts.get("intro_on", false):
		salts["intro_on"] = false
		salts["intro"] = intro_before + 1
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
		"campfire":
			n = Campfire.new()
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
	var b := Mired.new()
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs := CollisionShape3D.new()
	var pm := PhysicsMaterial.new()
	pm.friction = 0.6
	match e.kind:
		"log":
			b.mass = 700.0
			# Achtkant statt Zylinder, sonst rollt er am kleinsten Gefälle davon
			var c := ConvexPolygonShape3D.new()
			var pts := PackedVector3Array()
			for i in 8:
				var a := TAU * (i + 0.5) / 8.0
				for x: float in [-3.6, 3.6]:
					pts.append(Vector3(x, sin(a) * 0.38, cos(a) * 0.38))
			c.points = pts
			cs.shape = c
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
			b.hold = 5000.0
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
			b.hold = 5500.0 if e.kind == "stuck" else 0.0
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
	_cache.clear()
	show_wells()
	if d.has("active"):
		active = Quest.from_dict(d.active)
		for e: Dictionary in active.entities:
			_spawn(e)
		_apply_cargo()
		if active.cargo.get("out", false):
			if active.step().get("crew", false):
				# Mitten in der Festnahme gespeichert: Die Wildhüter sitzen wieder im Auto
				active.cargo.erase("out")
				_apply_cargo()
			else:
				_crew_out(active.step().get("ent", active.entities[0].id))
				arrest.skip_to_secured()
		var s := active.step()
		if s.get("crew", false) and nodes.get(s.ent) is PoacherCar:
			(nodes[s.ent] as PoacherCar).surrender()
