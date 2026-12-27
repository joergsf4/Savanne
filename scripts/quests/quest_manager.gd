class_name QuestManager
extends Node3D
## Verfolgt die laufenden Aufträge, erzeugt ihre Objekte und meldet Funksprüche.
## Mehrere gehen zugleich, solange sie verschiedene Plätze im Auto brauchen (Quest.slots).

signal finished(q: Quest, pay: int, quality: float)
signal started(q: Quest)
signal radio_call(q: Quest)
signal stepped
signal well_done(village: String)
signal built(p: Dictionary)            ## ein Bau der Hauptgeschichte ist fertig
signal chapter(n: int)                 ## ein neues Kapitel beginnt
signal finale(village: String)

const MAX_RUN := 3
const SLOT_FULL := {"seat": "Im Auto sitzen schon Fahrgäste", "bed": "Die Ladefläche ist schon voll", "hitch": "Es hängt schon ein Anhänger dran", "work": "Erst den anderen Einsatz beenden"}
const FIERCE := ["lion"]     ## hier steigt niemand aus
const WEAR := 0.014         ## Schaden je Sekunde und m/s² über der Schwelle

var world: WorldGen
var factory: QuestFactory
var running: Array[Quest] = []
## Der Auftrag, dessen Ziel gerade angezeigt wird
var active: Quest:
	set(q):
		active = q
		if q != null and not q in running:
			running.append(q)
var nodes: Dictionary:
	get:
		return active.nodes if active != null else {}
var herds: Array[Herd] = []
var prompt := ""
var prompt_action := ""     ## Aktion, die der Hinweis verlangt (zum Antippen)
var hold: float:
	get:
		if wayside != null and wayside.hold > 0.0:
			return wayside.hold
		var q := _speaker if _speaker != null else active
		return q.hold if q != null else 0.0
	set(v):
		if active != null:
			active.hold = v
var radio: Quest
var radio_t := 0.0
var salts: Dictionary = {}
var arrest: Arrest
var board := Boarding.new()    ## Ein- und Aussteigen
var _move := {}                ## wer gerade für einen Auftrag ein- oder aussteigt
var _tour := {}                ## Gäste, die zum Fotografieren draußen sind
var _still := 0.0              ## so lange steht der Wagen schon beim Fotostopp
var settlements: Array[Settlement] = []
var bridges: Array[BridgeWork] = []
var wayside: Wayside           ## Begegnungen am Wegesrand
var campaign: Campaign         ## Hauptgeschichte: was wo gebaut wird
var _slip_fix := ""             ## was dagegen hilft, steht bis zum nächsten Versuch in der Auftragstafel
var _slip := 0.0                ## wie lange der Wagen beim Bergen schon selbst rutscht (s)
var _crates := 0
var _lost := 0.0               ## Sekunden ohne Anschluss an den Fluchtwagen
var _speaker: Quest            ## wessen Hinweis gerade gilt; nur er hört auf die Taste
var _pinned: Quest             ## vom Spieler gewähltes Ziel
var _click := 0.0
var _next_radio := 170.0
var _cache: Dictionary = {}


func setup(w: WorldGen, yards: Dictionary) -> void:
	add_child(board)
	world = w
	factory = QuestFactory.new(w, yards)
	campaign = Campaign.new(w)
	campaign.data = salts.get_or_add("build", {})


# --- Hauptgeschichte ------------------------------------------------------------

## Bauschritte, die gerade dran sind, höchstens drei
func main_offers() -> Array[Quest]:
	var out: Array[Quest] = []
	if intro() < 3:
		return out
	if campaign.finished():
		var v := world.place_of_kind("village")
		if not campaign.data.get("end", false) and not running.any(func(q: Quest) -> bool: return q.kind == "main"):
			out.append(factory.feast(v))
		return out
	for p in campaign.ready():
		if running.any(func(q: Quest) -> bool: return site_of(q) == p.id):
			continue
		var at := site_pos(p)
		if at != Vector3.INF:
			out.append(factory.build_step(p, campaign.stage(p), at))
	return out


## Projekt, an dem ein laufender Auftrag baut, "" wenn keines
static func site_of(q: Quest) -> String:
	for s: Dictionary in q.steps:
		if s.has("site"):
			return s.site
	return ""


func work_of(p: Dictionary) -> Node3D:
	if p.has("bridge"):
		return bridges[p.bridge] if int(p.bridge) < bridges.size() else null
	for s in settlements:
		if int(s.info.id) == int(p.place):
			return s.site
	return null


## Haltepunkt an der Baustelle
func site_pos(p: Dictionary) -> Vector3:
	var n := work_of(p)
	if n is BridgeWork:
		return (n as BridgeWork).drop()
	return (n as BuildingSite).drop() if n != null else Vector3.INF


## Alle Baustellen so zeigen, wie sie stehen
func show_sites() -> void:
	campaign.data = salts.get_or_add("build", {})
	var on := campaign.open() if intro() >= 3 else ([] as Array[Dictionary])
	for p in campaign.projects:
		var n := work_of(p)
		if n is BridgeWork:
			(n as BridgeWork).build(campaign.stage(p))
			(n as BridgeWork).refresh()
		elif n != null:
			(n as BuildingSite).build(campaign.stage(p) if campaign.stage(p) > 0 or p in on else -1)
			(n as BuildingSite).refresh()


## Ein Bauschritt ist geschafft. Wer mitgefahren ist, bleibt auf der Baustelle.
func _site_done(q: Quest, id: String, st: int) -> void:
	var p := campaign.find(id)
	if p.is_empty():
		return
	campaign.advance(id, st)
	var who: Array = q.get_meta("arrived", [])
	q.remove_meta("arrived")
	work_of(p).call("build", campaign.stage(p), who)
	if campaign.done(p):
		q.set_meta("built", p)
		if p.has("place"):
			for s in settlements:
				if int(s.info.id) == int(p.place):
					s.life.celebrate(90.0)
		built.emit(p)
	show_sites()


## Kapitel ansagen, sobald ein neues begonnen hat
func _chapter_step() -> void:
	var c := campaign.chapter()
	if intro() >= 3 and campaign.data.get("call", false) and int(campaign.data.get("chap", 0)) < c and not campaign.finished():
		campaign.data["chap"] = c
		chapter.emit(c)


## Das Fest: Es wird Abend, das Dorf feiert, und alle Helfer sind da
func _feast(id: int) -> void:
	campaign.data["end"] = true
	for s in settlements:
		if int(s.info.id) == id:
			s.life.celebrate(300.0)
	if Game.clock < 17.8 or Game.clock > 21.0:
		if Game.clock > 21.0:
			Game.day += 1
		Game.clock = 18.2
	finale.emit(str(world.places[id].name))


## Laufende Aufträge ohne Begegnungen am Wegesrand; nur sie zählen als kombiniert
func jobs() -> Array[Quest]:
	return running.filter(func(q: Quest) -> bool: return q.extra != "way")


func combo() -> float:
	return 1.25 if campaign.perk("hall") else 1.15


## Aushang am Brett. Er wechselt täglich und sobald die Aufträge von dort erledigt sind.
func offers_for(place: Dictionary) -> Array[Quest]:
	var salt := int(salts.get(place.id, 0))
	var n := intro()
	var pr := project()
	var night: bool = place.kind == "village" and (Game.clock > 17.0 or Game.clock < 4.0) and int(salts.get("night", 0)) != _evening()
	var on := running.map(func(q: Quest) -> String: return q.kind + q.title)
	var gone := _taken(place.id, salt)
	factory.tier = Stars.tier()
	var key := [Game.day, salt, n, factory.tier, pr, night, on, gone.duplicate(), Game.truck.kind if Game.truck != null else ""]
	key.append(salts.get("build", {}).hash())
	var c: Array = _cache.get(place.id, [])
	if not c.is_empty() and c[0] == key:
		return c[1]
	var out: Array[Quest] = []
	if n < 3 and not running.any(func(q: Quest) -> bool: return q.extra == "intro"):
		_extra(out, factory.intro(place, n), "intro")
	elif n >= 3:
		if night:
			factory.rng.seed = hash([world.seed_value, place.id, _evening(), "vermisst"])
			_extra(out, factory.make("search", place), "night")
		if not pr.is_empty() and pr.stage < 3 and not running.any(func(q: Quest) -> bool: return q.kind == "project"):
			factory.rng.seed = hash([world.seed_value, "brunnen", pr.id, pr.stage])
			var q := factory.make("project", world.places[pr.id], pr.stage)
			var src: Vector3 = q.steps[0].pos
			if place.id == pr.id or WorldGen.flat_dist(src, place.pos) < float(place.r):
				q.place = place.id
				_extra(out, q, "project")
	var room := maxi(3, out.size())
	_mate(out, place)
	if not out.is_empty() and out[0].extra == "mate":
		room += 1
	for q in factory.offers(place, salt + Game.day * 131, 3 + gone.size()):
		if out.size() < room and not q.title in gone:
			q.extra = "board"
			out.append(q)
	# Obenan die Hauptgeschichte, soweit sie hier beginnt oder hier gebaut wird
	var top := main_offers().filter(func(q: Quest) -> bool:
		var p := campaign.find(site_of(q))
		return q.place == place.id or int(p.get("place", -1)) == place.id)
	for i in range(top.size() - 1, -1, -1):
		out.push_front(top[i])
	_cache[place.id] = [key, out]
	return out


## Titel, die heute schon vom Brett genommen wurden
func _taken(id: int, salt: int) -> Array:
	var all: Dictionary = salts.get_or_add("taken", {})
	var stamp := [Game.day, salt]
	var e: Array = all.get(id, [])
	if e.is_empty() or e[0] != stamp:
		e = [stamp, []]
		all[id] = e
	return e[1]


## Etwas, das noch ins Auto passt und zum selben Ziel will
func _mate(out: Array[Quest], place: Dictionary) -> void:
	if running.is_empty() or running.size() >= MAX_RUN or intro() < 3:
		return
	var full := used()
	for q in running:
		var goal := goal_of(q)
		if goal.is_empty() or goal.id == place.id:
			continue
		for k: Array in [["bed", "delivery", -1], ["hitch", "trailer", -1], ["seat", "passenger", 0]]:
			if k[0] in full or k[0] == "hitch" and goal.kind != "village":
				continue
			factory.rng.seed = hash([world.seed_value, place.id, goal.id, Game.day, Game.done_count, k[1]])
			factory.dest = goal
			var m := factory.make(k[1], place, k[2])
			factory.dest = {}
			if m != null and goal_of(m).get("id", -1) == goal.id and why_not(m) == "" and not running.any(func(x: Quest) -> bool: return x.title == m.title):
				m.extra = "mate"
				out.push_front(m)
				return


## Ort, an dem der Auftrag endet; {} wenn unterwegs
func goal_of(q: Quest) -> Dictionary:
	var s: Dictionary = q.steps[-1]
	if campaign.find(site_of(q)).has("bridge"):
		return {}
	if not s.has("yard") and not (s.get("do", []) as Array).any(func(a: Array) -> bool: return a[0] == "unload") or not s.has("pos") or s.has("ent"):
		return {}
	return world.nearest_place(s.pos)


## Volle Plätze im Fahrzeug: Platz -> Auftrag, null wenn es ihn gar nicht gibt.
## Pickup und Kleinbus nehmen zwei gleiche Aufträge mit, das Motorrad einen Fahrgast oder eine Ladung.
func used() -> Dictionary:
	var d := {}
	var s := Game.truck.spec
	var n := {"seat": 0, "bed": 0}
	for q in running:
		var l := q.slots()
		for k in l:
			if n.has(k):
				n[k] += 1
			if not n.has(k) or l.size() == 4 or n[k] >= int(s.rides if k == "seat" else s.loads):
				d[k] = q
			if s.share and n.has(k):
				d["seat"] = q
				d["bed"] = q
	if (s.hitch as Vector3) == Vector3.INF and not d.has("hitch"):
		d["hitch"] = null
	return d


## Laufende Aufträge, die einem neuen im Weg sind
func clashes(q: Quest) -> Array[Quest]:
	var out: Array[Quest] = []
	var want := q.slots()
	var on: Array[String] = ["seat", "bed"]
	var keep: Array[Quest] = [q]
	for o in running:
		var has := o.slots()
		if has.size() == 4 or want.size() == 4 or has.any(func(k: String) -> bool: return k in want and not k in on):
			out.append(o)
		else:
			keep.append(o)
	# Plätze und Gewicht: von hinten räumen, bis es passt
	for i in range(keep.size() - 1, 0, -1):
		if Garage.room(Game.truck.kind, keep):
			break
		var o := keep[i]
		if o.slots().any(func(k: String) -> bool: return k in on) and want.any(func(k: String) -> bool: return k in on):
			keep.remove_at(i)
			out.append(o)
	if out.is_empty() and running.size() >= MAX_RUN:
		out.append(active)
	return out


## Warum der Auftrag gerade nicht dazupasst, "" wenn er passt
func why_not(q: Quest) -> String:
	var no := Garage.cant(Game.truck.kind, q)
	if no != "":
		return no
	if clashes(q).is_empty():
		return ""
	if running.any(func(o: Quest) -> bool: return o.slots().size() == 4):
		return "Der Einsatz mit den Wildhütern geht vor"
	if q.slots().size() == 4:
		return "Dafür muss das Auto leer sein"
	var full := used()
	for k in q.slots():
		if full.has(k) and full[k] != null:
			if k in ["seat", "bed"] and bool(Game.truck.spec.share):
				return "Auf dem Motorrad ist schon alles besetzt"
			return SLOT_FULL[k]
	if running.size() < MAX_RUN:
		return "So viel passt nicht auf einmal hinein"
	return "Drei Aufträge auf einmal sind genug"


## Ziel von Hand wählen
func pin(q: Quest) -> void:
	_pinned = q
	active = q


func next_goal() -> void:
	if running.size() > 1:
		pin(running[(running.find(active) + 1) % running.size()])
		Game.sfx("click")


## Nach jedem Schritt: gewähltes Ziel behalten, sonst was eilt, sonst das nächste
func _refocus() -> void:
	if _pinned in running:
		active = _pinned
		return
	_pinned = null
	var best: Quest = null
	var bd := INF
	for q in running:
		var d := goal_dist(q) - (1e6 if q.time_left > 0.0 else 0.0)
		if d < bd:
			bd = d
			best = q
	active = best


func _extra(out: Array[Quest], q: Quest, what: String) -> void:
	if q != null:
		q.extra = what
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


## Lohn mit passendem Fahrzeug oder Dachträger (es zählt nur einer) und dem Dank von Dörfern mit neuem Brunnen
func pay_of(q: Quest) -> int:
	return int(q.reward * pay_factor(q, Game.truck.kind))


func pay_factor(q: Quest, car: String) -> float:
	var rack := q.kind == "delivery" and Game.has_upgrade("rack") and bool(Garage.spec(car).roof)
	return (Garage.BONUS if rack or Garage.fits_best(car, q) else 1.0) + (0.1 if has_well(q.place) else 0.0) + campaign.bonus(q)


## Warum gerade nicht in dieses Fahrzeug gewechselt werden kann, "" wenn es geht
func why_stay(car: String) -> String:
	if arrest != null or running.any(func(q: Quest) -> bool: return not q.cargo.is_empty()):
		return "Erst abliefern, was an Bord ist"
	for q in running:
		var no := Garage.cant(car, q)
		if no != "":
			return "%s. Laufender Auftrag: %s" % [no, q.title]
	if not Garage.room(car, running):
		return "Die laufenden Aufträge passen nicht zusammen hinein"
	return ""


## Nach dem Wechsel gelten Zuschlag und Zielzeit des neuen Fahrzeugs
func refit(old: String, car: String) -> void:
	for q in running:
		if q.kind == "school":
			continue
		q.reward = int(roundf(q.reward * pay_factor(q, car) / pay_factor(q, old)))
		if q.bonus.get("k", "") == "time":
			q.bonus["v"] = ceilf(float(q.bonus.v) * float(Garage.spec(old).pace) / float(Garage.spec(car).pace) / 10.0) * 10.0
	_apply_cargo()


func start(q: Quest) -> void:
	match q.extra:
		"intro":
			salts["intro"] = intro()
		"night":
			salts["night"] = _evening()
		"board":
			_taken(q.place, int(salts.get(q.place, 0))).append(q.title)
	var way := q.extra == "way"
	if not way:
		q.reward = pay_of(q)
		_pinned = null
	elif q.steps[0].t != "act":
		# Bis der Einsatz vorbei ist, gilt er als Ziel; danach wieder das vorher gewählte
		q.set_meta("pin", _pinned)
		_pinned = q
	active = q
	if not way and jobs().size() > 1:
		for o in jobs():
			o.combo = true
	radio = null
	_lost = 0.0
	if campaign.perk("radio"):
		_narrow(q)
	for e: Dictionary in q.entities:
		if not q.nodes.has(e.id):
			_spawn(q, e)
	if not way:
		Twists.plan(q)
		started.emit(q)
	Game.sfx("accept")


## Das Funkhaus weiß mehr: Suchgebiete um ein Drittel kleiner, das Ziel liegt weiter darin
func _narrow(q: Quest) -> void:
	for s: Dictionary in q.steps:
		if float(s.get("area", 0.0)) <= 0.0 or not s.has("pos"):
			continue
		var real: Vector3 = s.get("real", _herd(s.herd).center() if s.has("herd") else s.pos)
		s["area"] = float(s.area) * 0.67
		s["pos"] = real.lerp(s.pos, 0.67)


func abandon(q: Quest = null) -> void:
	if q == null:
		q = active
	if q != null:
		if q.extra != "way":
			Game.rep = maxi(Game.rep - 2, 0)
		_log(q, "aborted", 0, 0.0)
		_clear(q)
		Game.toast("Auftrag abgebrochen")


## Eintrag fürs Tagebuch
func _log(q: Quest, state: String, pay: int, quality: float) -> void:
	var tasks: Array = q.steps.map(func(s: Dictionary) -> String: return Quest.say(s.text))
	Game.journal.append({"state": state, "kind": q.kind, "title": q.title, "text": q.text, "place": world.places[q.place].name, "tasks": tasks, "idx": q.idx,
		"reward": q.reward, "pay": pay, "quality": quality, "thanks": q.thanks, "day": Game.day, "clock": Game.clock, "stars": q.get_meta("stars", [])})
	if Game.journal.size() > 200:
		Game.journal.pop_front()


func _clear(q: Quest = null) -> void:
	if q == null:
		q = active
	if q == null:
		return
	if q.step().get("t", "") == "shoot":
		_herd(q.step().herd).calm = 1.0
	_call_off(q)
	running.erase(q)
	if _speaker == q:
		_speaker = null
	prompt = ""
	prompt_action = ""
	Game.truck.rush = false
	if arrest != null and running.is_empty():
		_leave(arrest)
		arrest = null
	_slip_fix = ""
	if q.mark != null:
		q.mark.queue_free()
		q.mark = null
	for id: String in q.nodes:
		if is_instance_valid(q.nodes[id]):
			_leave(q.nodes[id])
	q.nodes.clear()
	# Sind alle Aufträge von diesem Brett erledigt, hängt dort Neues
	if q.extra == "board" and not running.any(func(o: Quest) -> bool: return o.extra == "board" and o.place == q.place):
		salts[q.place] = int(salts.get(q.place, 0)) + 1
	_apply_cargo()
	if _pinned == q:
		_pinned = q.get_meta("pin") if q.has_meta("pin") else null
	_refocus()
	if q.kind == "main":
		show_sites()


## Objekte erst entfernen, wenn der Spieler weit genug weg ist.
func _leave(n: Node3D) -> void:
	n.remove_from_group("winchable")
	n.add_to_group("leftover")


## Alles, was gerade an Bord ist, zeigen und wiegen
func _apply_cargo() -> void:
	var t := Game.truck
	var mass := 0.0
	var tow := {}
	var crew := {}
	var goods: Array = []
	var luggage: Array = []
	var people: Array = []
	var map := _seating()
	for q in running:
		var c := q.cargo
		if c.is_empty():
			continue
		if c.has("trailer"):
			tow = c
			continue
		if c.has("crew"):
			if not c.get("out", false):
				crew = c
				mass += float(c.mass)
			continue
		mass += float(c.mass)
		if c.get("people", false) and str(c.model) != "antelope":
			if str(c.model) != "":
				luggage.append(c.model)
			people.append_array(map[q])
		elif str(c.model) != "":
			goods.append(c.model)
	if tow.is_empty():
		t.detach_trailer()
	elif t.trailer == null:
		t.attach_trailer(tow.trailer, tow.mass)
	t.set_extra_mass(mass)
	t.show_load(goods + luggage, people)
	if not crew.is_empty():
		t.show_crew(crew.crew)
		var who: Array = crew.get("caught", [])
		for i in who.size():
			t.show_caught(i, who[i])


# --- Wer sitzt wo -----------------------------------------------------------

## Fahrgäste einer Ladung als [Seed, Rolle]
static func riders(c: Dictionary) -> Array:
	var l: Array = []
	if not c.get("people", false) or c.has("crew") or str(c.get("model", "")) == "antelope":
		return l
	if int(c.get("seed", -1)) >= 0:
		l.append([int(c.seed), str(c.get("role", ""))])
	for g: int in c.get("guests", []):
		l.append([g, str(c.get("role", "tourist"))])
	return l


## Wer zusteigt: Fahrgäste oder Wildhüter
static func party(c: Dictionary) -> Array:
	return range(int(c.crew)).map(func(i: int) -> Array: return [3 + i * 4, "ranger"]) if c.has("crew") else riders(c)


## Auftrag -> [Seed, Rolle, Platz] je Fahrgast an Bord. Wer sitzt, behält seinen Platz.
func _seating() -> Dictionary:
	var used := {}
	var map := {}
	for fixed: bool in [true, false]:
		for q in running:
			var at: Array = q.cargo.get("seats", [])
			if at.is_empty() == fixed:
				continue
			map[q] = []
			for x: Array in riders(q.cargo):
				var i: int = (map[q] as Array).size()
				var n: int = int(at[i]) if i < at.size() else -1
				if n < 0 or used.has(n):
					n = 0
					while used.has(n):
						n += 1
				used[n] = true
				(map[q] as Array).append([x[0], x[1], n])
	return map


## Fahrgäste füllen den Wagen von hinten, Wildhüter sitzen vorn
func _free_seats(n: int, front := false) -> Array:
	var used := {}
	for l: Array in _seating().values():
		for x: Array in l:
			used[x[2]] = true
	var o: Array = []
	var l := range((Game.truck.spec.seats as Array).size()) if front else Boarding.order()
	for i: int in l + range(l.size(), l.size() + n):
		if o.size() < n and not used.has(i):
			o.append(i)
	return o


# --- Ein- und Aussteigen ------------------------------------------------------

func boarding() -> bool:
	return not _move.is_empty()


## Der Schritt ist getan. Reisen Leute mit, steigen sie erst sichtbar ein oder aus.
func _act_done(q: Quest) -> void:
	if not _move.is_empty():
		return
	var s := q.step()
	var c := {}
	var ent := ""
	var out := false
	for a: Array in s.get("do", []):
		if a[0] == "load":
			c = a[1]
		elif a[0] == "remove":
			ent = a[1]
		elif a[0] == "unload":
			out = true
	if not party(c).is_empty():
		_get_in(q, c, ent)
	elif out and (q.cargo.has("crew") or not riders(q.cargo).is_empty()):
		_get_out(q, "out")
	elif s.has("yard") and not out and c.is_empty() and riders(q.cargo).size() == 1:
		_get_out(q, "visit")
	else:
		_advance(q)


func _new_move(q: Quest, k: String, n: int) -> void:
	_move = {"q": q, "k": k, "left": n, "n": maxi(n, 1), "t": 0.0, "people": [], "phase": 0}
	q.hold = 0.0


## Ruft jemand an, der sitzt oder steht. Gilt nur für den Ablauf, der ihn losgeschickt hat.
func _arrived(m: Dictionary, then := Callable()) -> Callable:
	return func() -> void:
		if then.is_valid():
			then.call()
		m.left = int(m.left) - 1


func _get_in(q: Quest, c: Dictionary, ent: String) -> void:
	var l := party(c)
	c["seats"] = _free_seats(l.size(), c.has("crew"))
	_new_move(q, "in", l.size())
	var who: Array = q.get_meta("waiting", [])
	q.remove_meta("waiting")
	who = who.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	if ent != "" and q.nodes.get(ent) is Person:
		who = [q.nodes[ent]]
		q.nodes.erase(ent)
	while who.size() < l.size():
		who.append(_waiting_person(q.step(), l, who.size(), true))
	var pack := {"medbox": "medbox", "crate": "case"}.get(str(c.model), "") as String
	for i in l.size():
		var p: Person = who[i]
		p.always_wave = false
		p.pose = ""
		if i == 0:
			p.figure.hold(pack)
		_move.people.append(p)
		var n: int = c.seats[i]
		var x: Array = l[i]
		board.enter(p, n, _arrived(_move, func() -> void:
			Game.truck.show_seat(n, x[0], x[1])
			p.queue_free()))


func _get_out(q: Quest, k: String) -> void:
	var t := Game.truck
	var l: Array = []
	if q.cargo.has("crew"):
		for i in int(q.cargo.crew):
			l.append([3 + i * 4, "ranger", i])
		var who: Array = q.cargo.get("caught", [])
		for i in who.size():
			l.append([int(who[i]), "poacher", t.caught_seat(i)])
	else:
		l = _seating()[q]
	_new_move(q, k, l.size())
	var pack := {"medbox": "medbox", "crate": "case"}.get(str(q.cargo.get("model", "")), "") as String
	for x: Array in l:
		var p := _step_down(x[0], x[1], x[2])
		if x[1] == "poacher":
			p.pose = "cuffed"
			p.pace = 1.5
		_move.people.append(p)
		board.leave(p, x[2], _arrived(_move, func() -> void:
			if x == l[0]:
				p.figure.hold(pack, "jug" if q.cargo.get("model", "") == "jug" else "")
			if k == "out" and q.step().has("site"):
				q.set_meta("arrived", q.get_meta("arrived", []) + [p])     # bleibt auf der Baustelle
			elif k == "out":
				_goodbye(p)))
	if k == "visit":
		_kid()


## Eine Person anstelle des Fahrgasts auf diesem Platz
func _step_down(sd: int, role: String, seat: int) -> Person:
	Game.truck.vacate(seat, true)
	var p := Person.new()
	board.add_child(p)
	p.setup(sd, role)
	return p


func _home_near(p: Vector3, far := 70.0) -> Settlement:
	var home: Settlement
	for h in settlements:
		if not h.doors.is_empty() and (home == null or WorldGen.flat_dist(h.info.pos, p) < WorldGen.flat_dist(home.info.pos, p)):
			home = h
	return home if home != null and WorldGen.flat_dist(_door_near(home, p), p) < far else null


static func _door_near(home: Settlement, p: Vector3) -> Vector3:
	var best := home.doors[0]
	for d in home.doors:
		if WorldGen.flat_dist(d, p) < WorldGen.flat_dist(best, p):
			best = d
	return best


func _goodbye(p: Person) -> void:
	var home := _home_near(p.global_position)
	var door := _door_near(home, p.global_position) if home != null else Vector3.ZERO
	if p.figure.sp.role in ["ranger", "poacher"]:
		if home != null:
			p.go_inside(door, home)
		else:
			_leave(p)
		return
	board.farewell(p, home, door)


## Ein Kind kommt zum Impfen
func _kid() -> void:
	var at := board.stand(0)
	var out := (at - Game.truck.global_position) * Vector3(1, 0, 1)
	var o := at + out.normalized() * 2.4
	var home := _home_near(at)
	var from := _door_near(home, at) if home != null else o + out.normalized() * 8.0
	if WorldGen.flat_dist(from, o) > 14.0:
		from = o + (from - o).normalized() * 14.0
	var k := Person.new()
	board.add_child(k)
	k.setup(int(at.x * 7.0) % 97 + 100, "girl" if randf() < 0.5 else "boy")
	k.global_position = world.ground(from.x, from.z)
	k.avoid = [Boarding.hull()]
	k.pace = 2.8
	k.walk_to(world.ground(o.x, o.z))
	k.watch = at
	_move["kid"] = k
	_move["spot"] = o


## Läuft, solange jemand ein- oder aussteigt; der Wagen steht dabei fest.
func _move_step(q: Quest, dt: float) -> void:
	_move.t = float(_move.t) + dt
	var k: String = _move.k
	var one: bool = int(_move.n) == 1
	var verb := "steigt" if one else "steigen"
	var who := str(q.cargo.get("name", ""))
	for a: Array in q.step().get("do", []):
		if a[0] == "load":
			who = str(a[1].name)
	if not one:
		who = "Alle"
	q.prompt = ("%s %s %s %s" % [Game.glyph("interact"), who, verb, "ein" if k == "in" else "aus"]).strip_edges()
	q.action = "interact"
	q.hold = maxf(1.0 - float(_move.left) / float(_move.n), 0.02)
	# Wer nicht zusehen mag, drückt noch einmal
	if float(_move.t) > 0.4 and Input.is_action_just_pressed("interact") or float(_move.t) > 20.0:
		_move.phase = 3
		board.hurry()
	if k == "visit":
		_visit(q, dt)
	if int(_move.left) > 0 or k == "visit" and int(_move.phase) < 3:
		return
	if k == "visit" and is_instance_valid(_move.get("kid")):
		_goodbye(_move.kid)
	_move = {}
	q.hold = 0.0
	Game.truck.vacant.clear()
	_advance(q)


## Arztbesuch: aussteigen, zum Kind gehen, impfen, wieder einsteigen
func _visit(q: Quest, dt: float) -> void:
	var p: Person = _move.people[0] if is_instance_valid(_move.people[0]) else null
	var kid: Person = _move.kid
	match int(_move.phase):
		0:
			q.hold = 0.1
			if int(_move.left) > 0:
				return
			_move.phase = 1
			_move["w"] = 0.0
			var o: Vector3 = _move.spot
			p.walk_to(world.ground(o.x, o.z) + (board.stand(0) - o).normalized() * 0.75)
		1:
			q.prompt = "Kinder impfen"
			q.hold = clampf(0.1 + float(_move.w) * 0.25, 0.0, 0.9)
			if p.walking():
				return
			p.watch = kid.global_position
			kid.watch = p.global_position
			_move.w = float(_move.w) + dt
			p.figure.hold()
			p.pose = "cuff" if float(_move.w) < 2.2 else "talk"
			if float(_move.w) > 2.2:
				kid.pose = "cheer"
			if float(_move.w) > 3.4:
				p.pose = ""
				kid.pose = ""
				_move.phase = 2
				_move.left = 1
				var x: Array = _seating()[q][0]
				board.enter(p, x[2], _arrived(_move, func() -> void:
					Game.truck.vacate(x[2], false)
					p.queue_free()))
		2:
			q.prompt = "%s steigt wieder ein" % q.cargo.get("name", "")
			if int(_move.left) <= 0:
				_move.phase = 3
		3:
			if is_instance_valid(p):
				p.queue_free()
			_move.left = 0


## Auftrag abgebrochen: Wer gerade unterwegs ist, bleibt zurück.
func _call_off(q: Quest) -> void:
	var l: Array = q.get_meta("waiting", [])
	q.remove_meta("waiting")
	for m: Dictionary in [_move, _tour]:
		if m.get("q") == q:
			l = l + (m.people as Array) + [m.get("kid")]
	if _move.get("q") == q:
		_move = {}
	if _tour.get("q") == q:
		_tour = {}
	Game.truck.vacant.clear()
	for p: Variant in l:
		if is_instance_valid(p) and not (p as Person).is_queued_for_deletion():
			board.release(p)
			(p as Person).pose = ""
			_goodbye(p)


## Fahrgäste warten sichtbar am Treffpunkt
func _await(q: Quest) -> void:
	if _move.get("q") == q:
		return
	var s := q.step()
	var l: Array = []
	if s.get("t", "") == "act" and s.has("pos") and not s.has("ent"):
		for a: Array in s.get("do", []):
			if a[0] == "load":
				l = party(a[1])
	var here: Array = q.get_meta("waiting", [])
	if s.has("crew_of"):
		# Wer auf der Baustelle steht, steigt dort selbst ein
		if here.is_empty() and WorldGen.flat_dist(s.pos, Game.truck.global_position) < 70.0:
			q.set_meta("waiting", (work_of(campaign.find(s.crew_of)).get("crew") as SiteCrew).lend("engineer"))
		return
	if l.is_empty():
		if not here.is_empty():
			for p: Variant in here:
				if is_instance_valid(p):
					(p as Node).queue_free()
			q.remove_meta("waiting")
		return
	var d := WorldGen.flat_dist(s.pos, Game.truck.global_position)
	if here.is_empty():
		if d < 170.0:
			var n: Array = []
			for i in l.size():
				n.append(_waiting_person(s, l, i, d < 60.0))
			q.set_meta("waiting", n)
		return
	if d > 230.0:
		for p: Variant in here:
			if is_instance_valid(p):
				(p as Node).queue_free()
		q.remove_meta("waiting")
		return
	for p: Variant in here:
		if not is_instance_valid(p):
			continue
		dodge(p)


## Vor dem heranrollenden Wagen Platz machen
func dodge(p: Person) -> void:
	var o := p.global_position - Game.truck.global_position
	o.y = 0.0
	if o.length() < 3.0 and Game.truck.speed_kmh() > 3.0 and not p.walking():
		var g := p.global_position + o.normalized() * 2.5
		p.walk_to(world.ground(g.x, g.z))


## Kommt aus dem Haus, wenn der Wagen schon da ist, sonst steht die Person bereits am Platz
func _waiting_person(s: Dictionary, l: Array, i: int, come: bool) -> Person:
	var at: Vector3 = s.pos if s.has("pos") else Game.truck.global_position
	var home := _home_near(at)
	var door := _door_near(home, at) if home != null else at + Vector3(0, 0, 14)
	var to := (door - at) * Vector3(1, 0, 1)
	var side := to.normalized().cross(Vector3.UP)
	var o := at + to.normalized() * minf(to.length() * 0.7, 6.0) + side * (i - (l.size() - 1) * 0.5) * 0.95
	if home != null:
		o += home.push(o, 0.4)
	var p := Person.new()
	board.add_child(p)
	p.setup(l[i][0], l[i][1])
	p.always_wave = true
	p.pace = 1.9
	p.watch = at
	o = world.ground(o.x, o.z)
	if come:
		# Höchstens zwölf Meter Weg, sonst wartet der Spieler zu lange
		var f := o + ((door - o) * Vector3(1, 0, 1)).limit_length(12.0) + side * i * 0.7
		if home != null:
			f += home.push(f, 0.3)
		p.global_position = world.ground(f.x, f.z)
		p.avoid = [Boarding.hull()]
		p.walk_to(o)
	else:
		p.global_position = o
		p.rotation.y = atan2(to.x, to.z)
	return p


# --- Ziele --------------------------------------------------------------------

func ent_pos(id: String, q: Quest = null) -> Vector3:
	if q == null:
		q = active
	var n: Node3D = q.nodes.get(id)
	if n == null or not is_instance_valid(n):
		for e: Dictionary in q.entities:
			if e.id == id:
				return e.pos
		return Vector3.ZERO
	return (n as Herd).center() if n is Herd else n.global_position


func target_pos(q: Quest = null) -> Vector3:
	if q == null:
		q = active
	if q == null:
		return Vector3.INF
	var s := q.step()
	if s.is_empty():
		return Vector3.INF
	if s.t == "tour":
		return s.pts[_next_stop(s)]
	if s.t in ["photo", "shoot"]:
		return _herd(s.herd).center()
	if s.t == "herd":
		return s.pos
	return ent_pos(s.ent, q) if s.has("ent") else s.pos


## Nächster offener Punkt einer Runde in freier Reihenfolge
func _next_stop(s: Dictionary) -> int:
	var best := 0
	var bd := INF
	for i in (s.pts as Array).size():
		var d := WorldGen.flat_dist(s.pts[i], Game.truck.global_position)
		if not i in s.done and d < bd:
			bd = d
			best = i
	return best


## Suchgebiet des laufenden Schritts: Radius um step().pos, 0 = der Ort ist bekannt
func area_of(q: Quest) -> float:
	var s := q.step()
	return 0.0 if s.get("found", false) else float(s.get("area", 0.0))


## Was der Spieler vom Ziel weiß: der Ort oder die Mitte des Suchgebiets
func goal_pos(q: Quest) -> Vector3:
	return q.step().pos if area_of(q) > 0.0 else target_pos(q)


## Entfernung bis zum Ziel oder bis zum Rand des Suchgebiets, 0 = mittendrin
func goal_dist(q: Quest) -> float:
	return maxf(WorldGen.flat_dist(goal_pos(q), Game.truck.global_position) - area_of(q), 0.0)


func inside(q: Quest) -> bool:
	return area_of(q) > 0.0 and goal_dist(q) <= 0.0


func step_text(q: Quest) -> String:
	var s := q.step()
	var t := str(s.look if area_of(q) > 0.0 and s.has("look") else s.get("text", ""))
	if s.get("t", "") == "tour":
		t += " (%d von %d)" % [(s.done as Array).size(), (s.pts as Array).size()]
	if s.get("t", "") == "pull" and _slip_fix != "" and q == active:
		t = _slip_fix
	return Quest.say(t)


## Wer lange vergeblich im Gebiet sucht, bekommt ein kleineres
func _seek(q: Quest, s: Dictionary, real: Vector3, dt: float) -> void:
	if float(s.area) < 110.0 or not inside(q):
		return
	s["seek"] = float(s.get("seek", 0.0)) + dt
	if float(s.seek) > 90.0:
		s["seek"] = 0.0
		s["pos"] = real.lerp(s.pos, 0.5)
		s["area"] = float(s.area) * 0.5
		Game.toast("Neuer Hinweis: Das Suchgebiet ist kleiner geworden")


## Einladen und Abgeben im Hof eines Ortes: großzügiger Umkreis, auch für alte Spielstände
func _in_yard(s: Dictionary) -> bool:
	if s.get("t", "") != "act" or not s.has("pos") or s.has("ent"):
		return false
	return s.has("yard") or not s.has("dur") or s.has("hitch") or (s.get("do", []) as Array).any(func(a: Array) -> bool: return a[0] == "unload")


func _reach(s: Dictionary) -> float:
	return maxf(float(s.r), 16.0) if _in_yard(s) and not s.has("site") and not s.has("crew_of") else float(s.r)


## Laufende Aufträge, die an diesem Ort etwas verlangen
func tasks_at(place: Dictionary) -> Array[Quest]:
	return running.filter(func(q: Quest) -> bool:
		var s := q.step()
		return not s.is_empty() and _in_yard(s) and not s.has("site") and not s.has("crew_of") and WorldGen.flat_dist(s.pos, place.pos) <= float(place.r))


## Was als Nächstes an diesem Ort zu tun ist, "" wenn nichts
func task_at(place: Dictionary) -> String:
	var l := tasks_at(place)
	return "" if l.is_empty() else str(l[0].step().prompt)


## Dasselbe wie [A] am Hof, aber aus dem Ortsmenü heraus
func do_task(q: Quest = null) -> bool:
	if q == null:
		q = active
	if q.step().get("hitch", false) and not Game.truck.trailer_fits():
		Game.toast("Hinter dem Auto ist kein Platz für den Anhänger, stell dich anders hin")
		return false
	_act_done(q)
	return true


## Zeigt die Stelle in der Landschaft, solange dort etwas zu tun ist.
func _show_mark(q: Quest) -> void:
	var s := q.step()
	var on: bool = s.get("t", "") in ["act", "skill", "tour"]
	var key := str(q.idx) if on else ""
	if s.get("t", "") == "tour":
		key += "/%d" % _next_stop(s)
	if key != q.mark_key:
		q.mark_key = key
		if q.mark != null:
			q.mark.queue_free()
			q.mark = null
		if on:
			_make_mark(q, s)
	if q.mark != null:
		var p := target_pos(q)
		if s.has("ent"):
			q.mark.global_position = p
		q.arrow.position.y = 4.6 + sin(Time.get_ticks_msec() * 0.003) * 0.25
		q.arrow.rotation.y = Time.get_ticks_msec() * 0.0012


func _make_mark(q: Quest, s: Dictionary) -> void:
	var p := target_pos(q)
	q.mark = Node3D.new()
	q.mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(q.mark)
	q.mark.global_position = p
	var gold := Color(1.0, 0.74, 0.22)
	var k := MeshKit.new()
	k.cyl(Vector3(0, 0, 0), Vector3(0, 0.75, 0), 0.0, 0.42, gold, 4, gold)
	q.arrow = k.instance()
	q.mark.add_child(q.arrow)
	var parts: Array[MeshInstance3D] = [q.arrow]
	if _in_yard(s):
		var r := _reach(s)
		var g := MeshKit.new()
		for i in 48:
			var a := TAU * i / 48.0
			var o := world.ground(p.x + cos(a) * r, p.z + sin(a) * r) - p
			g.box(o + Vector3(0, 0.10, 0), Vector3(0.22, 0.12, 1.1), gold, Vector3(0, -a, 0))
		var ring := g.instance()
		q.mark.add_child(ring)
		parts.append(ring)
		# Die Ware steht sichtbar neben dem, der sie übergibt
		var c: Dictionary = s["do"][0][1] if s["do"][0][0] == "load" else {}
		if not c.is_empty() and not c.has("trailer") and not c.has("crew") and not c.has("seed") and str(c.get("model", "")) != "":
			var m := Models.cargo(c.model)
			q.mark.add_child(m)
			m.global_position = world.ground(p.x + 1.5, p.z + 0.4 + 1.6 * running.find(q))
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
	var free := radio == null      # derselbe Tastendruck soll nicht zweimal gelten
	for n in get_tree().get_nodes_in_group("leftover"):
		if ((n as Herd).center() if n is Herd else (n as Node3D).global_position).distance_to(Game.truck.global_position) > 180.0:
			n.queue_free()
	board.latch = not _move.is_empty() or not _tour.is_empty()
	if running.is_empty():
		_speaker = null
		_radio(dt)
		if wayside != null:
			wayside.step(dt, free and radio == null)
		return
	if radio != null:
		_answer(dt)
	if Input.is_action_just_pressed("next_goal"):
		next_goal()
	Game.truck.rush = rush()
	# Das angezeigte Ziel hat Vorrang, wenn zwei Aufträge zugleich etwas wollen
	var order: Array[Quest] = [active]
	for q in running:
		if q != active:
			order.append(q)
	var say: Quest = null
	for q in order:
		if not q in running:
			continue
		_await(q)
		if q.time_left > 0.0 and _move.is_empty():
			q.time_left -= dt
			if q.time_left <= 0.0:
				q.late = true
				q.time_left = 0.0
				Game.toast("Die Zeit ist um. Hilfe wird trotzdem noch gebraucht!")
		_show_mark(q)
		_wear(q, dt)
		q.prompt = ""
		q.action = ""
		Stars.watch(q, dt, running.size() > 1)
		_step(q, dt)
		if q in running:
			Twists.step(self, q, dt)
		if q.prompt != "" and (say == null or say.action == "" and q.action != ""):
			say = q
	_speaker = say if say in running else null
	if say != null:
		# auch wenn er gerade fertig wurde, sonst öffnet derselbe Tastendruck das Ortsmenü
		prompt = say.prompt
		prompt_action = say.action
	if wayside != null:
		wayside.step(dt, free and radio == null and say == null and _move.is_empty())


func _answer(dt: float) -> void:
	radio_t -= dt
	if radio_t <= 0.0 or Input.is_action_just_pressed("decline"):
		radio = null
	elif Input.is_action_just_pressed("interact"):
		var r := radio
		radio = null
		if r.extra == "change":
			Twists.change(self, r)
		else:
			start(r)


func _radio(dt: float) -> void:
	if radio != null:
		_answer(dt)
		return
	_next_radio -= dt
	if _next_radio <= 0.0:
		_next_radio = randf_range(200.0, 340.0)
		if intro() >= 3 and not campaign.data.get("call", false):
			return _call_main()
		for i in 6:
			radio = factory.radio(Game.truck.global_position)
			if radio != null and Garage.cant(Game.truck.kind, radio) == "":
				radio.extra = "radio"
				break
			radio = null
		if radio != null:
			radio_t = 18.0
			radio_call.emit(radio)
			Game.sfx("radio")


## Die Ingenieurin meldet sich: So beginnt die Hauptgeschichte
func _call_main() -> void:
	campaign.data["call"] = true
	campaign.data["chap"] = 1
	var l := main_offers()
	if l.is_empty():
		return
	radio = l[0]
	radio.set_meta("say", "Hier spricht die Ingenieurin. Wir wollen Schulen, Brücken und mehr bauen, und du kennst jeden Weg. Holst du mich %s ab?" % WorldGen.at(world.places[radio.place]))
	radio_t = 40.0
	radio_call.emit(radio)
	chapter.emit(1)
	Game.sfx("radio")


## Auf der Jagd zählt nur das Tempo: Anfahrt, Verfolgung und Anhalten ohne Abzug
func rush() -> bool:
	if active == null or not active.cargo.has("crew"):
		return false
	for i in range(maxi(active.idx - 1, 0), active.steps.size()):
		if active.steps[i].t in ["chase", "wait"]:
			return true
	return false


func _rattle(q: Quest) -> float:
	var tl := Game.truck.trailer
	return (tl.shake if tl != null and q.cargo.has("trailer") else Game.truck.shake) - float(q.cargo.limit)


## Hinweis im Balken für Fracht und Fahrgäste
func cargo_note(q: Quest = null) -> String:
	if q == null:
		q = active
	if rush():
		return "Gib Gas!"
	if not q.cargo.get("out", false) and _rattle(q) > 0.0:
		return "sanfter fahren!"
	return "%d %%" % int(float(q.cargo.q) * 100.0)


func _wear(q: Quest, dt: float) -> void:
	var c := q.cargo
	if c.is_empty() or c.get("out", false) or Game.truck.rush:
		return
	var tl := Game.truck.trailer
	var over := _rattle(q)
	if c.has("trailer") and tl != null and tl.settled() and tl.tipped():
		over += 2.0
	if over > 0.0:
		c.q = maxf(float(c.q) - over * dt * WEAR, 0.0)


func _step(q: Quest, dt: float) -> void:
	var s := q.step()
	var t := Game.truck
	var d := WorldGen.flat_dist(t.global_position, target_pos(q))
	if not _move.is_empty():
		if _move.q == q:
			_move_step(q, dt)
		return
	match s.t:
		"act" when s.get("crew", false):
			_arrest_step(q, s, d)
		"act" when arrest != null:
			_board_step(q, s, d, dt)
		"act", "photo":
			if d > _reach(s):
				q.hold = 0.0
				return
			if t.speed_kmh() > 3.0:
				q.prompt = "Anhalten"
				q.hold = 0.0
				return
			if s.get("hitch", false) and not t.trailer_fits():
				q.prompt = "Hinter dem Auto ist kein Platz für den Anhänger, stell dich anders hin"
				q.hold = 0.0
				return
			q.prompt = ("%s %s" % [Game.glyph("interact"), s.prompt]).strip_edges()
			q.action = "interact"
			var need := float(s.get("dur", 0.0))
			if s.has("yard") and riders(q.cargo).size() == 1:
				need = minf(need, 0.6)     # die Zeit braucht der Besuch selbst
			if need > 0.0:
				q.prompt += " (halten)"
				if _speaker == q and Input.is_action_pressed("interact"):
					q.hold += dt / need
					if q.hold >= 1.0:
						_act_done(q)
				else:
					q.hold = maxf(q.hold - dt, 0.0)
			elif _speaker == q and Input.is_action_just_pressed("interact"):
				_act_done(q)
		"search":
			var real: Vector3 = ent_pos(s.of, q) if s.has("of") else s.get("real", s.pos)
			_seek(q, s, real, dt)
			if WorldGen.flat_dist(t.global_position, real) < float(s.r):
				_advance(q)
				if float(s.area) > 0.0:
					Game.toast("Gefunden! Jetzt ganz langsam" if q != null and q.step().get("t", "") == "calm" else "Gefunden!")
		"skill":
			_skill(q, s, d)
		"tour":
			if d > float(s.r):
				q.hold = 0.0
			elif t.speed_kmh() > 3.0:
				q.hold = 0.0
				q.prompt = "Anhalten"
			else:
				q.prompt = "%s, stehen bleiben" % s.prompt
				q.hold += dt / float(s.dur)
				if q.hold >= 1.0:
					q.hold = 0.0
					(s.done as Array).append(_next_stop(s))
					if (s.done as Array).size() == (s.pts as Array).size():
						_advance(q)
					else:
						Game.toast("Punkt %d von %d vermessen" % [(s.done as Array).size(), (s.pts as Array).size()])
						Game.sfx("step")
						Game.save_game()
		"pull":
			var p := ent_pos(s.ent, q)
			var done := false
			if s.has("road"):
				done = world.road_dist(p.x, p.z) > float(s.road)
			else:
				if not s.has("from"):
					s["from"] = p
				done = WorldGen.flat_dist(p, s.from) > float(s.dist)
			if not t.winch.attached and d < 28.0:
				q.prompt = Quest.say("Winde {winch} anhängen (langsam, Ziel vor dem Auto)")
				q.action = "winch"
			# Zieht sich der Wagen selbst heran statt der Last?
			var stuck := q.nodes.get(s.ent) as RigidBody3D
			var slides := stuck != null and t.winch.target_body == stuck and t.winch.tension > 1200.0 and t.linear_velocity.length() > 0.12 and stuck.linear_velocity.length() < t.linear_velocity.length() * 0.4
			_slip = clampf(_slip + (dt if slides else -dt * 0.5), 0.0, 3.0)
			if t.winch.attached and _slip > 1.0:
				var tip := Coach.slip_advice(t, p)
				q.prompt = tip[0]
				_slip_fix = tip[1]
			elif t.winch.attached and _slip == 0.0 and stuck != null and stuck.linear_velocity.length() > 0.2:
				_slip_fix = ""            # diesmal hält er
			if done:
				_slip = 0.0
				_slip_fix = ""
				t.winch.detach()
				_advance(q)
		"shoot":
			_shoot(q, s, dt)
		"calm":
			_calm(q, s, d, dt)
		"chase":
			var car := q.nodes[s.ent] as PoacherCar
			if not car.run:
				if d < 100.0:
					car.limit = 15.5
					_crates = 0
					_lost = 0.0
					_flee(q, car, s.ent)
				else:
					q.prompt = "Näher ran: %d m" % int(d)
				return
			if d < 30.0:
				q.hold += dt / float(s.dur) * (1.3 if d < 18.0 else 1.0)
				q.prompt = "Dranbleiben!"
			elif d < 80.0:
				q.prompt = "Aufholen! %d m Abstand" % int(d)
			else:
				q.hold = maxf(q.hold - dt * 0.03, 0.0)
				q.prompt = "Sie hängen dich ab! %d m Abstand" % int(d)
			if q.hold > 0.22 * (_crates + 1) and _crates < 3 and d < 45.0:
				if _crates == 0:
					Game.toast("Vorsicht, sie werfen Kisten ab!")
				_crates += 1
				car.drop_crate()
			_lost = _lost + dt if d > 130.0 else maxf(_lost - dt, 0.0)
			if _lost > 15.0 or car.at_end() and d > 80.0:
				# Kein Scheitern, aber weniger Lohn
				q.run["follow"] = true
				q.reward = int(q.reward * 0.6)
				Game.toast("Abgehängt! Aber weit kamen sie nicht, der Motor ist verreckt")
				car.surrender()
				_advance(q)
			elif q.hold >= 1.0 or car.at_end() or car.boxed > 2.0 and q.hold > 0.3:
				Game.toast("Eingekeilt, sie geben auf!" if car.boxed > 2.0 else "Der Motor kocht, sie halten an!")
				car.surrender()
				_advance(q)
		"wait":
			var car := q.nodes[s.ent] as PoacherCar
			if WorldGen.flat_dist(t.global_position, s.pos) > 22.0:
				q.prompt = "Zurück zur Sperre!"
				car.run = false
				return
			car.hide_away(false)
			car.stop_for_truck = true
			car.run = true
			q.prompt = "Da kommen sie. Stehen bleiben!"
			if car.v < 0.1 and d < 20.0 or car.at_end():
				car.surrender()
				_advance(q)
		"herd":
			var hd := WorldGen.flat_dist(ent_pos(s.ent, q), s.pos)
			q.prompt = "Herde ist noch %d m vom Wasser entfernt" % int(maxf(hd - float(s.r), 0.0))
			if hd < float(s.r):
				_advance(q)


func _flee(q: Quest, car: PoacherCar, id: String) -> void:
	for e: Dictionary in q.entities:
		if e.id != id:
			continue
		if car.flee(Game.truck.global_position, e.get("back", PackedVector2Array())):
			e["path"] = car.path
		e.erase("back")
	Game.toast("Sie haben euch gesehen! Hinterher!")
	Game.sfx("radio")


func _arrest_step(q: Quest, s: Dictionary, d: float) -> void:
	var t := Game.truck
	if arrest != null:
		q.prompt = "Die Wildhüter nehmen die Jäger fest"
		q.hold = arrest.progress()
		if arrest.secured:
			_advance(q)
		return
	q.hold = 0.0
	if d > _reach(s):
		return
	var n: Node3D = q.nodes[s.ent]
	if t.speed_kmh() > 3.0:
		q.prompt = "Anhalten"
	elif n is Camp or not (n as PoacherCar).people.is_empty():
		q.prompt = ("%s %s" % [Game.glyph("interact"), s.prompt]).strip_edges()
		q.action = "interact"
		if _speaker == q and Input.is_action_pressed("interact"):
			_crew_out(q, s.ent)


func _board_step(q: Quest, s: Dictionary, d: float, dt: float) -> void:
	var near := d < _reach(s) + 14.0
	var still := Game.truck.speed_kmh() < 3.0
	arrest.board(dt, near and still)
	q.prompt = "Zurück zu den Wildhütern" if not near else ("Alle steigen ein, kurz warten" if still else "Anhalten, damit alle einsteigen können")
	if arrest.done:
		_advance(q)


## Fotostopp: langsam heran, anhalten, die Gäste fotografieren von selbst.
## Wer die Tiere aufscheucht, muss warten und verdirbt den Gästen die Laune.
func _shoot(q: Quest, s: Dictionary, dt: float) -> void:
	var h := _herd(s.herd)
	var t := Game.truck
	var d := h.nearest(t.global_position)
	var v := t.speed_kmh()
	# Ein stehendes Auto gehört nach kurzer Zeit zur Landschaft
	var ease := float(t.spec.calm)
	h.calm = move_toward(h.calm, (0.5 if v < 2.0 else 1.0) * ease, dt * 0.25)
	if not _tour.is_empty():
		if _tour.q == q:
			_tour_step(q, s, h, d, dt)
		return
	if area_of(q) > 0.0:
		_seek(q, s, h.center(), dt)
		if d >= float(s.see):
			q.hold = 0.0
			q.upset = 0.0
			return
		s["found"] = true
		Game.toast("Da sind sie! Jetzt leise")
	if d > 160.0:
		q.hold = 0.0
		q.upset = 0.0
		return
	if h.fleeing():
		if q.upset <= 0.0:
			q.cargo.q = maxf(float(q.cargo.q) - 0.15, 0.0)
			q.hold = 0.0
			q.run["quiet"] = true
			Game.toast("Aufgescheucht! Die Gäste sind enttäuscht")
		q.upset = 4.0
	if q.upset > 0.0:
		q.upset -= dt
		q.prompt = "Die Tiere sind unruhig, kurz abwarten"
		return
	if d > float(s.r):
		q.hold = maxf(q.hold - dt * 0.2, 0.0)
		var top := h.top_speed(d)
		q.prompt = "Zu schnell, das vertreibt sie!" if v > top + 4.0 and v > 6.0 else "Leise heran: noch %d m, höchstens %d km/h" % [ceili(d - float(s.r)), clampi(int(top / 5.0) * 5, 5, 40)]
		return
	if v > 2.0:
		_still = 0.0
		q.prompt = "Anhalten, dann fotografieren die Gäste"
		return
	if not h.kind in FIERCE:
		_still = _still + dt if t.in_gas < 0.1 else 0.0
		q.prompt = "Hier steigen die Gäste aus" + ("" if d <= float(s.tight) else ", näher dran gibt bessere Bilder")
		if _still > 0.9:
			_tour_out(q, h)
		return
	q.prompt = "Bei Löwen bleiben alle im Wagen und fotografieren von dort"
	q.hold += dt / float(s.dur)
	_shutter(dt)
	if q.hold >= 1.0:
		_grade(q, s, h, d)
		_advance(q)


func _shutter(dt: float) -> void:
	_click -= dt
	if _click <= 0.0:
		_click = randf_range(0.35, 1.3)
		Game.sfx("shutter")


func _grade(q: Quest, s: Dictionary, h: Herd, d: float) -> void:
	var grade := 2 if d <= float(s.tight) else (1 if d <= lerpf(s.tight, s.r, 0.5) else 0)
	var plus := int(roundf(q.reward * [0.0, 0.05, 0.12][grade]))
	q.reward += plus
	h.calm = 1.0
	Game.toast(["Fotos im Kasten, die Tiere sind darauf recht klein", "Schöne Fotos! Die Gäste legen %d Münzen drauf" % plus, "Traumfotos! Die Gäste legen %d Münzen drauf" % plus][grade])


## Die Gäste steigen aus und verteilen sich auf der Seite der Tiere.
func _tour_out(q: Quest, h: Herd) -> void:
	_still = 0.0
	q.hold = 0.0
	var t := Game.truck
	var l: Array = _seating()[q]
	_tour = {"q": q, "st": "out", "people": [], "left": 0, "t": 0.0, "won": false}
	var to := (h.center() - t.global_position) * Vector3(1, 0, 1)
	to = to.normalized()
	var side := to.cross(Vector3.UP)
	# Vor dem Wagen freie Sicht: weit genug weg von der Karosserie
	var local := t.global_basis.inverse() * to
	var reach := 2.4 + 1.2 * absf(local.z)
	# Stehen die Tiere vor oder hinter dem Wagen, treten die Gäste zur Seite, sonst verdeckt er sie
	var shift := absf(local.z) * (1.7 + l.size() * 0.5) * (1.0 if side.dot(t.global_basis.x) >= 0.0 else -1.0)
	for i in l.size():
		var x: Array = l[i]
		var p := _step_down(x[0], x[1], x[2])
		var o := t.global_position + to * (reach + 0.5 * (i % 2)) + side * (shift + (i - (l.size() - 1) * 0.5) * 1.5)
		p.set_meta("spot", world.ground(o.x, o.z))
		p.set_meta("seat", x[2])
		_tour.people.append(p)
		board.leave(p, x[2], func() -> void:
			p.pace = 1.9
			p.watch = h.center()
			p.walk_to(p.get_meta("spot")))
	Game.toast("Die Gäste steigen aus. Leise sein!")


func _tour_step(q: Quest, s: Dictionary, h: Herd, d: float, dt: float) -> void:
	_tour.t = float(_tour.t) + dt
	var l: Array = _tour.people
	if h.fleeing() and _tour.st in ["out", "photo"]:
		q.cargo.q = maxf(float(q.cargo.q) - 0.15, 0.0)
		q.run["quiet"] = true
		Game.toast("Aufgescheucht! Die Gäste sind enttäuscht")
		_tour_in(q)
	match _tour.st:
		"out", "photo":
			var ready := 0
			for i in l.size():
				var p: Person = l[i]
				if p.has_meta("climb") or p.walking() or WorldGen.flat_dist(p.global_position, p.get_meta("spot")) > 1.2:
					continue
				ready += 1
				p.watch = h.center()
				# Erst Kamera, dann wechseln sie die Haltung
				var late: bool = q.hold > 0.35 + 0.12 * i
				var way: Array = [["photo", "camera"], ["kneel_photo", "camera"], ["spy", "binocular"], ["point", ""], ["selfie", "phone"], ["photo", "phone"]][(i * 2 + int(late) + (int(p.seed_) if i > 0 else 0)) % 6]
				if i == 0:
					way = ["kneel_photo" if late else "photo", "camera"]
				p.pose = way[0]
				p.figure.hold(way[1])
				if way[0] == "selfie":
					p.watch = p.global_position * 2.0 - h.center()
			if ready > 0:
				_tour.st = "photo"
				q.hold += dt / float(s.dur)
				_shutter(dt)
				q.prompt = "Die Gäste fotografieren"
			else:
				q.prompt = "Die Gäste steigen aus"
				if float(_tour.t) > 12.0:
					_tour.st = "photo"
					q.hold += dt / float(s.dur)
			if q.hold >= 1.0:
				_grade(q, s, h, d)
				_tour.won = true
				_tour.st = "cheer"
				_tour.t = 0.0
				for p: Person in l:
					p.watch = Game.truck.global_position
			elif Game.truck.in_gas > 0.3 and float(_tour.t) > 0.5:
				# Wer Gas gibt, ruft die Gäste zurück
				_tour_in(q)
		"cheer":
			q.prompt = "Fotos im Kasten!"
			q.hold = 1.0
			for p: Person in l:
				if not p.has_meta("climb") and not p.walking():
					p.figure.hold()
					p.pose = ["cheer", "laugh", "cheer"][p.seed_ % 3]
			if float(_tour.t) > 1.3:
				_tour_in(q)
		"in":
			q.prompt = ("%s Alle steigen wieder ein" % Game.glyph("interact")).strip_edges()
			q.action = "interact"
			q.hold = 1.0 - float(_tour.left) / l.size()
			if float(_tour.t) > 0.4 and Input.is_action_just_pressed("interact") or float(_tour.t) > 16.0:
				board.hurry()
			if int(_tour.left) > 0:
				return
			var won: bool = _tour.won
			_tour = {}
			Game.truck.vacant.clear()
			q.hold = 0.0
			if won:
				_advance(q)
			elif h.fleeing():
				q.upset = 4.0


func _tour_in(_q: Quest) -> void:
	_tour.st = "in"
	_tour.t = 0.0
	_tour.left = (_tour.people as Array).size()
	for p: Person in _tour.people:
		p.pose = ""
		p.figure.hold()
		p.pace = 2.7
		var n: int = p.get_meta("seat")
		board.enter(p, n, _arrived(_tour, func() -> void:
			Game.truck.vacate(n, false)
			p.queue_free()))


func _calm(q: Quest, s: Dictionary, d: float, dt: float) -> void:
	var v := Game.truck.speed_kmh()
	var top := float(s.get("kmh", 10.0))
	var near := float(s.get("near", 50.0))
	if area_of(q) > 0.0:
		_seek(q, s, target_pos(q), dt)
		if d >= near + 15.0:
			return
		s["found"] = true
		Game.toast("Da ist es wieder! Jetzt leise")
	if d < near and v > top and q.grace < float(s.get("grace", 2.0)):
		q.grace += dt        # erst einmal bremsen dürfen
	elif d < near and v > top:
		q.stress = minf(q.stress + (v - top) * dt * 0.06, 1.0)
	else:
		q.stress = maxf(q.stress - dt * 0.10, 0.0)
	if d < near:
		q.prompt = "%s %d %%" % [s.get("word", "Unruhe"), int(q.stress * 100.0)]
	if q.stress >= 1.0:
		q.stress = 0.0
		q.run["quiet"] = true
		var n: Node3D = q.nodes[s.ent]
		var away := n.global_position - Game.truck.global_position
		away.y = 0.0
		away = away.normalized().rotated(Vector3.UP, randf_range(-0.5, 0.5))
		for k: float in ([170.0, 130.0, 90.0] if n is Camp else []) + [70.0, 50.0, 30.0, 0.0]:
			var p := n.global_position + away * k
			if world.reachable(p) and world.surface_at(p.x, p.z) != WorldGen.Surf.WATER:
				if n is Camp:
					(n as Camp).place(world.ground(p.x, p.z))
					# Wohin, weiß niemand: neu suchen
					var a := randf() * TAU
					s["pos"] = p + Vector3(cos(a), 0, sin(a)) * randf_range(50.0, 110.0)
					s["area"] = 160.0
					s["found"] = false
					s["seek"] = 0.0
					s["look"] = "Das verlegte Lager im markierten Gebiet suchen, auf Rauch achten"
				else:
					n.global_position = world.ground(p.x, p.z) - Vector3(0, 0.25, 0)
				break
		Game.toast(s.get("fail", "Sie ist erschrocken und ein Stück weitergehumpelt"))
	elif d < float(s.r) and v < 5.0:
		_advance(q)


## Fahrtechnik: am richtigen Ort, richtig geschaltet
func _skill(q: Quest, s: Dictionary, d: float) -> void:
	var t := Game.truck
	if s.has("far"):
		if d >= float(s.far):
			_advance(q)
		return
	if d > float(s.r):
		return
	var miss := ""
	if s.has("mode") and t.dt_train.mode != int(s.mode):
		miss = "4L einlegen {drive_mode}"
	elif s.has("lock") and (t.dt_train.lock < int(s.lock) if int(s.lock) > 0 else t.dt_train.lock > 0):
		miss = "Beide Sperren schließen {locks}" if int(s.lock) > 0 else "Sperren öffnen {locks}"
	elif s.has("hook") and (t.winch.attached and t.winch.target_body == null) != bool(s.hook):
		miss = "Seil anhängen {winch}" if s.hook else "Haken lösen {winch}"
	elif s.has("tow") and not (t.winch.attached and t.winch.target_body != null):
		miss = "Zum Auto drehen, Seil anhängen {winch}"
	elif s.has("slow") and t.speed_kmh() > float(s.slow):
		miss = "Anhalten"
	if miss == "":
		_advance(q)
	else:
		q.prompt = Quest.say(miss)


func _advance(q: Quest = null) -> void:
	if q == null:
		q = active
	var s := q.step()
	q.hold = 0.0
	q.stress = 0.0
	q.grace = 0.0
	q.idx += 1
	stepped.emit()
	for a: Array in s.get("do", []):
		match a[0]:
			"load":
				q.cargo = (a[1] as Dictionary).duplicate()
				_apply_cargo()
				Game.toast(("%s: angekuppelt" if q.cargo.has("trailer") else "%s: an Bord") % q.cargo.get("name", "Ladung"))
			"unload":
				q.set_meta("q", q.cargo.get("q", 1.0))
				q.cargo = {}
				_apply_cargo()
			"remove":
				if q.nodes.has(a[1]):
					(q.nodes[a[1]] as Node).queue_free()
					q.nodes.erase(a[1])
				q.entities = q.entities.filter(func(e: Dictionary) -> bool: return e.id != a[1])
			"arrest":
				var n: Node = q.nodes.get(a[1])
				if n is Camp or n is PoacherCar:
					n.call("surrender")
			"crew_in":
				if arrest != null:
					q.cargo["caught"] = arrest.seeds
					q.cargo["mass"] = float(q.cargo.mass) + 75.0 * arrest.seeds.size()
					arrest.queue_free()
					arrest = null
				q.cargo.erase("out")
				_apply_cargo()
			"build":
				_set_stage(int(a[1]), int(a[2]))
			"say":
				Game.toast(a[1])
			"timer":
				q.time_left = float(a[1]) * (1.25 if q.kind == "medicine" and campaign.perk("op") else 1.0)
			"site":
				_site_done(q, a[1], int(a[2]))
			"feast":
				_feast(int(a[1]))
	if q.idx >= q.steps.size():
		_finish(q)
	else:
		_refocus()
		Game.sfx("step")
		Game.save_game()


## Die Wildhüter steigen aus und nehmen die Jäger fest.
func _crew_out(q: Quest, id: String, quick := false) -> void:
	q.cargo["out"] = true
	_apply_cargo()
	var n := q.nodes[id] as Node3D
	n.call("surrender")
	var who: Array[Person] = (n as Camp).people if n is Camp else (n as PoacherCar).people
	var at: Array[Vector3] = []
	for i in int(q.cargo.crew):
		at.append(board.stand(i))
	arrest = Arrest.new()
	add_child(arrest)
	arrest.global_position = n.global_position
	arrest.setup(who, n.call("obstacles"), int(q.cargo.crew), at)
	arrest.board_by = board
	who.clear()
	if not quick:
		for i in arrest.rangers.size():
			board.leave(arrest.rangers[i], i)


## Hilfe am Wegesrand: ein kleiner Dank, sonst zählt sie nirgends mit
func thank(q: Quest) -> void:
	Stars.total()        # alte Spielstände zählen Sterne aus dem Tagebuch, vor dem neuen Eintrag
	var t := Game.truck
	var quality: float = q.get_meta("q", 1.0)
	var pay := int(q.reward * (0.4 + 0.6 * quality))
	var gift := "%d Münzen" % pay
	var fuel := minf(float(q.run.get("diesel", 0.0)), t.tank_size() - t.fuel)
	if fuel >= 2.0:
		t.fuel += fuel
		pay = 0
		gift = "%d Liter Diesel" % roundi(fuel)
	Game.money += pay
	Game.rep += q.rep
	q.thanks += " Zum Dank gibt es %s." % gift
	_log(q, "done", pay, quality)
	var who: Variant = q.nodes.get("who")
	if is_instance_valid(who) and who is Person:
		(who as Person).figure.hold()
		(who as Person).pose = "cheer"
	var goat: Variant = q.nodes.get("goat")
	if is_instance_valid(goat) and is_instance_valid(who):
		var h: Vector3 = (who as Node3D).global_position
		(goat as Stray).go_home(h)
	_clear(q)
	Game.toast(q.thanks)
	Game.sfx("success")
	Game.save_game()


func _finish(q: Quest = null) -> void:
	if q == null:
		q = active
	if q.extra == "way":
		thank(q)
		return
	var quality: float = q.get_meta("q", 1.0)
	var intro_before := intro()
	if q.kind == "school":
		# Wiederholen darf man immer, bezahlt wird nur das erste Mal
		var done: Dictionary = salts.get_or_add("school", {})
		if done.has(q.title):
			q.reward = 0
		done[q.title] = true
	var won := Stars.result(q, quality)
	var n := won.filter(func(x: Array) -> bool: return x[0]).size()
	q.set_meta("stars", won)
	salts["stars"] = Stars.total() + n
	var pay := int(q.reward * (0.4 + 0.6 * quality) * (0.6 if q.late else 1.0) * (combo() if q.combo else 1.0) * (1.0 + Stars.EXTRA * maxi(n - 1, 0)))
	Game.money += pay
	Game.rep += q.rep if quality > 0.5 and not q.late else maxi(q.rep / 2, 1)
	Game.done_count += 1
	if q.extra == "intro":
		salts["intro"] = intro_before + 1
		if intro_before == 2:
			Game.toast("Tipp: Die Werkstatt hat eine kleine Fahrschule fürs Gelände")
			_next_radio = 9.0
			show_sites()
	if not q.kind in ["main", "school"]:
		var go := campaign.count()
		if not go.is_empty():
			Game.toast("Weiter geht es auf der Baustelle: %s" % ", ".join(go.map(func(p: Dictionary) -> String: return p.name)))
	_log(q, "late" if q.late else "done", pay, quality)
	_clear(q)
	finished.emit(q, pay, quality)
	_chapter_step()
	Game.sfx("success")
	Game.save_game()


# --- Objekte --------------------------------------------------------------

func _spawn(q: Quest, e: Dictionary) -> void:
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
			q.nodes[e.id] = c
			return
		"pcar":
			var c := PoacherCar.new()
			add_child(c)
			c.setup(world, e.path, p, int(e.seed))
			c.hide_away(e.get("hide", false) and q.idx <= 2)   # ab der Sperre sichtbar
			q.nodes[e.id] = c
			return
		"mast":
			n = _mast()
		"balloon":
			var k := MeshKit.new()
			k.bevel(Vector3(0, 0.28, 0), Vector3(0.62, 0.5, 0.62), 0.05, Color(0.92, 0.90, 0.84))
			k.blob(Vector3(1.0, 0.16, 0.4), Vector3(1.0, 0.22, 0.75), Color(0.93, 0.42, 0.12), 9, 5, 0.2, 3)
			k.cyl(Vector3(0, 0.5, 0), Vector3(0, 1.9, 0), 0.02, 0.015, Color(0.2, 0.2, 0.2), 4)
			k.box(Vector3(0.2, 1.75, 0), Vector3(0.4, 0.26, 0.02), Color(0.93, 0.42, 0.12))
			n = k.instance()
		"antelope":
			n = Models.animal("antelope")
			(n as Critter).run_alone(7, true)
		"goat":
			var g := Stray.new()
			g.setup(int(e.get("seed", 1)))
			n = g
		"cattle":
			var h := Herd.new()
			add_child(h)
			h.setup(world, "cattle", p, 7, 5)
			h.goal = e.get("goal", Vector3.INF)
			q.nodes[e.id] = h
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
	q.nodes[e.id] = n


## Gittermast mit Antennen, steht fest
func _mast() -> StaticBody3D:
	var b := StaticBody3D.new()
	var k := MeshKit.new()
	var red := Color(0.80, 0.20, 0.12)
	var white := Color(0.92, 0.90, 0.84)
	for i in 6:
		var c := red if i % 2 == 0 else white
		var y := i * 1.5 - 0.3
		var r := 0.55 - i * 0.07
		for j in 3:
			var a := TAU * j / 3.0
			var n := TAU * (j + 1) / 3.0
			var p := Vector3(cos(a) * r, y, sin(a) * r)
			k.cyl(p, Vector3(cos(a) * (r - 0.07), y + 1.5, sin(a) * (r - 0.07)), 0.045, 0.045, c, 5)
			k.cyl(p, Vector3(cos(n) * (r - 0.07), y + 1.5, sin(n) * (r - 0.07)), 0.022, 0.022, c, 4)
	k.cyl(Vector3(0, 8.6, 0), Vector3(0, 10.4, 0), 0.03, 0.015, white, 5)
	k.cyl(Vector3(0.25, 7.4, 0), Vector3(0.42, 7.4, 0), 0.42, 0.30, white, 12)
	k.bevel(Vector3(0.9, 0.55, 0), Vector3(0.6, 1.1, 0.5), 0.04, Color(0.55, 0.58, 0.55))
	b.add_child(k.instance())
	var cs := CollisionShape3D.new()
	var x := CylinderShape3D.new()
	x.radius = 0.5
	x.height = 6.0
	cs.shape = x
	cs.position.y = 3.0
	b.add_child(cs)
	return b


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
		"bus":
			# Haltekraft und Reibung zusammen gut 9 kN. Der Geländewagen steht auf Sand mit 10, auf Gras mit 12 kN:
			# Aus schlechter Lage rutscht er selbst, aber gute Plätze muss es rund um jedes Loch geben
			b.mass = 3000.0
			b.hold = 5000.0
			var x := BoxShape3D.new()
			x.size = Vector3(1.9, 1.5, 4.6)
			cs.shape = x
			cs.position.y = 1.0
			pm.friction = 0.15
			b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			b.center_of_mass = Vector3(0, 0.35, 0)
			b.angular_damp = 2.0
			var k := MeshKit.new()
			VillageLife._van(k)
			VillageLife._van_fine(k)
			b.add_child(k.instance())
		_:
			b.mass = 1250.0
			b.hold = float(e.get("hold", 4300.0 if e.kind == "stuck" else 0.0))
			var x := BoxShape3D.new()
			x.size = Vector3(1.55, 0.95, 3.7)
			cs.shape = x
			cs.position.y = 0.55
			pm.friction = 0.30 if e.kind == "stuck" else 1.0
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
	var d := {"salts": salts}
	var more: Array = []
	for q in running:
		for e: Dictionary in q.entities:
			var n: Node3D = q.nodes.get(e.id)
			if n == null or not is_instance_valid(n):
				continue
			if n is Herd:
				e.pos = (n as Herd).center()
			else:
				e.pos = n.global_position
				e["basis"] = n.global_basis
		if q == active:
			d["active"] = q.to_dict()
		else:
			more.append(q.to_dict())
	if not more.is_empty():
		d["more"] = more
	return d


func restore(d: Dictionary) -> void:
	salts = d.get("salts", {})
	_cache.clear()
	show_wells()
	show_sites()
	if not d.has("active"):
		return
	for x: Dictionary in [d.active] + (d.get("more", []) as Array):
		var q := Quest.from_dict(x)
		if not x.has("bonus"):
			Stars.grade(q)            # Spielstand von früher
		running.append(q)
		for e: Dictionary in q.entities:
			_spawn(q, e)
	var q := running[0]
	active = q
	if salts.get("intro_on", false):
		q.extra = "intro"         # Spielstände, die nur einen Auftrag kannten
	salts.erase("intro_on")
	_apply_cargo()
	if q.cargo.get("out", false):
		if q.step().get("crew", false):
			# Mitten in der Festnahme gespeichert: Die Wildhüter sitzen wieder im Auto
			q.cargo.erase("out")
			_apply_cargo()
		else:
			_crew_out(q, q.step().get("ent", q.entities[0].id), true)
			arrest.skip_to_secured()
	var s := q.step()
	if s.get("crew", false) and q.nodes.get(s.ent) is PoacherCar:
		(q.nodes[s.ent] as PoacherCar).surrender()
