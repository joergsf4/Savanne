class_name QuestFactory
extends RefCounted
## Baut konkrete Aufträge aus Karte und Zufall. Jede Funktion liefert null, wenn kein Ort passt.

const KINDS: Array[String] = ["delivery", "winch", "medicine", "passenger", "breakdown", "animal", "trailer", "patrol"]
const LABELS := {"delivery": "Lieferung", "winch": "Bergung", "medicine": "Medizin", "passenger": "Fahrgast", "breakdown": "Panne", "animal": "Tierrettung", "trailer": "Anhänger", "patrol": "Wildhüter"}
const NAMES: Array[String] = ["Amani", "Zuri", "Baraka", "Neema", "Juma", "Asha", "Kito", "Imani", "Tumaini", "Rehema", "Sefu", "Nia"]

var w: WorldGen
var yards: Dictionary       ## Orts-ID -> Position des Hofs
var rng := RandomNumberGenerator.new()


func _init(world: WorldGen, y: Dictionary) -> void:
	w = world
	yards = y


func offers(place: Dictionary, salt: int) -> Array[Quest]:
	rng.seed = hash([w.seed_value, place.id, salt])
	var pool: Array[String] = ["delivery", "delivery", "passenger", "winch", "breakdown", "animal", "medicine", "trailer", "trailer", "patrol"]
	match place.kind:
		"clinic":
			pool = ["medicine", "medicine", "delivery", "passenger"]
		"ranger":
			pool = ["patrol", "patrol", "patrol", "animal", "animal", "passenger", "winch"]
		"garage":
			pool = ["delivery", "breakdown", "winch", "delivery", "passenger", "trailer", "trailer"]
		"fuel":
			pool = ["breakdown", "breakdown", "delivery", "passenger", "winch", "trailer"]
	var out: Array[Quest] = []
	var used: Array[String] = []
	for t in 24:
		if out.size() >= 3:
			break
		var k := pool[rng.randi() % pool.size()]
		if k in used:
			continue
		var q := make(k, place)
		if q != null:
			out.append(q)
			used.append(k)
	return out


func make(k: String, place: Dictionary, variant := -1) -> Quest:
	var q: Quest = null
	match k:
		"delivery":
			q = _delivery(place, variant)
		"winch":
			q = _winch(place, variant)
		"medicine":
			q = _medicine(place, variant)
		"passenger":
			q = _passenger(place, variant)
		"breakdown":
			q = _breakdown(place, variant)
		"animal":
			q = _animal(place, variant)
		"trailer":
			q = _trailer(place, variant)
		"patrol":
			q = _patrol(place, variant)
	if q != null:
		q.kind = k
		q.place = place.id
	return q


func radio(near: Vector3) -> Quest:
	rng.randomize()
	var ks: Array[String] = ["breakdown", "winch", "animal"]
	return make(ks[rng.randi() % 3], w.nearest_place(near))


func _pick(n: int, variant: int) -> int:
	return variant if variant >= 0 else rng.randi() % n


func _name() -> String:
	return NAMES[rng.randi() % NAMES.size()]


func _other(place: Dictionary, kind := "") -> Dictionary:
	var c: Array[Dictionary] = []
	for p in w.places:
		if p.id != place.id and (kind == "" or p.kind == kind):
			c.append(p)
	c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return WorldGen.flat_dist(a.pos, place.pos) < WorldGen.flat_dist(b.pos, place.pos))
	return c[rng.randi_range(0, mini(c.size() - 1, 4))]


func _km(a: Vector3, b: Vector3) -> float:
	return WorldGen.flat_dist(a, b) * 1.35 / 1000.0


func _pay(km: float, base: int) -> int:
	return int(roundf((base + km * 60.0) / 5.0)) * 5


func _time(km: float) -> float:
	return roundf(km * 1000.0 / 7.0 + 70.0)


func _load(place: Dictionary, prompt: String, text: String, cargo: Dictionary, extra: Array = []) -> Dictionary:
	return {"t": "act", "pos": yards[place.id], "r": 9.0, "prompt": prompt, "text": text, "do": [["load", cargo]] + extra}


func _drop(place: Dictionary, prompt: String, text: String) -> Dictionary:
	return {"t": "act", "pos": yards[place.id], "r": 9.0, "prompt": prompt, "text": text, "do": [["unload"]]}


## Stelle auf einer Piste mit Abstand zu allen Orten.
func _road_spot(near: Vector3) -> Dictionary:
	var best := {}
	var bs := INF
	for t in 60:
		var r: Dictionary = w.roads[rng.randi() % w.roads.size()]
		var pts: PackedVector2Array = r.pts
		if pts.size() < 30:
			continue
		var i := rng.randi_range(8, pts.size() - 9)
		var p := w.ground(pts[i].x, pts[i].y)
		if w._blocked(p.x, p.z, 60.0) or w.slope_at(p.x, p.z) > 0.13 or w.river_dist(p.x, p.z) < 50.0 or w.surface_at(p.x, p.z) == WorldGen.Surf.MUD:
			continue
		var d := absf(WorldGen.flat_dist(p, near) - 550.0) + rng.randf() * 350.0
		if d < bs:
			bs = d
			var dir := pts[i + 1] - pts[i - 1]
			best = {"pos": p, "yaw": atan2(-dir.x, -dir.y)}
	return best


func _mud_spot(near: Vector3) -> Dictionary:
	var c: Array[Dictionary] = []
	for m in w.muds:
		if w.reachable(m.pos):
			c.append(m)
	if c.is_empty():
		return {}
	c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return WorldGen.flat_dist(a.pos, near) < WorldGen.flat_dist(b.pos, near))
	return c[rng.randi_range(0, mini(c.size() - 1, 4))]


func _delivery(a: Dictionary, v: int) -> Quest:
	var b := _other(a)
	var km := _km(a.pos, b.pos)
	# Name, Modell, Masse, Schwelle (m/s²), Grundlohn, Text
	var goods: Array = [
		["Trinkwasser", "water", 420.0, 2.9, 45, "Der Brunnen in %s ist trocken. Bring bitte Trinkwasser hin."],
		["Saatgut", "seed", 300.0, 3.2, 40, "Vor dem Regen muss das Saatgut nach %s."],
		["Werkzeug", "crate", 360.0, 3.6, 40, "In %s wird ein Dach repariert, das Werkzeug fehlt noch."],
		["Eier", "crate", 90.0, 1.5, 75, "Frische Eier für %s. Fahr langsam, sonst gibt es Rührei."],
		["Schulbücher", "crate", 200.0, 3.2, 45, "Die Schule in %s wartet auf neue Bücher."],
	]
	var g: Array = goods[_pick(goods.size(), v)]
	var q := Quest.new()
	if g[0] == "Schulbücher":
		b = _other(a, "village")
		km = _km(a.pos, b.pos)
	q.title = "%s nach %s" % [g[0], b.name]
	q.text = str(g[5]) % b.name
	q.reward = _pay(km, g[4])
	if Game.has_upgrade("rack"):
		q.reward = int(q.reward * 1.25)
	q.thanks = "%s ist angekommen. Danke!" % g[0]
	q.steps = [
		_load(a, "%s einladen" % g[0], "%s im Hof von %s einladen" % [g[0], a.name], {"name": g[0], "model": g[1], "mass": g[2], "limit": g[3], "q": 1.0, "people": false}),
		_drop(b, "Ausladen", "%s nach %s bringen" % [g[0], b.name]),
	]
	return q


func _winch(a: Dictionary, v: int) -> Quest:
	var q := Quest.new()
	var k := _pick(3, v)
	if k < 2:
		var s := _road_spot(a.pos)
		if s.is_empty():
			return null
		var what := "Baumstamm" if k == 0 else "Felsbrocken"
		q.title = "%s blockiert die Piste" % what
		q.text = "Ein %s liegt quer auf der Piste. Haken dran, Winde an und zieh ihn zur Seite." % what
		q.entities = [{"id": "obj", "kind": "log" if k == 0 else "rock", "pos": s.pos, "yaw": float(s.yaw), "label": what}]
		q.steps = [
			{"t": "search", "pos": s.pos, "area": 0.0, "r": 28.0, "text": "Zum blockierten Pistenstück fahren"},
			{"t": "pull", "ent": "obj", "road": 6.0, "text": "%s mit der Winde von der Piste ziehen" % what},
		]
		q.reward = _pay(_km(a.pos, s.pos), 85)
		q.thanks = "Die Piste ist wieder frei!"
	else:
		var m := _mud_spot(a.pos)
		if m.is_empty():
			return null
		var n := _name()
		q.title = "%s steckt im Schlamm" % n
		q.text = "%s ist mit dem Auto im Schlamm versunken. Nimm die Winde, aber fahr selbst nicht hinein." % n
		q.entities = _mud_people(m, "stuck", n)
		q.steps = [
			{"t": "search", "pos": m.pos, "area": 0.0, "r": 32.0, "text": "Zum Schlammloch fahren"},
			{"t": "pull", "ent": "obj", "dist": float(m.r) + 5.0, "text": "Auto mit der Winde aus dem Schlamm ziehen"},
			{"t": "act", "ent": "who", "r": 14.0, "prompt": "Mit %s sprechen" % n, "text": "Nachsehen, ob es %s gut geht" % n, "do": []},
		]
		q.reward = _pay(_km(a.pos, m.pos), 100)
		q.thanks = "%s ist überglücklich und fährt weiter." % n
	return q


func _mud_people(m: Dictionary, kind: String, n: String) -> Array:
	var a := rng.randf() * TAU
	var p: Vector3 = m.pos + Vector3(cos(a), 0, sin(a)) * (float(m.r) + 3.5)
	return [
		{"id": "obj", "kind": kind, "pos": m.pos, "yaw": rng.randf() * TAU, "label": "Auto" if kind == "stuck" else "Elefantenkalb"},
		{"id": "who", "kind": "person", "pos": w.ground(p.x, p.z), "yaw": 0.0, "seed": rng.randi() % 900, "label": n},
	]


func _medicine(a: Dictionary, v: int) -> Quest:
	var q := Quest.new()
	var clinic := w.place_of_kind("clinic")
	var village: Dictionary = a if a.kind == "village" else _other(clinic, "village")
	var km := _km(clinic.pos, village.pos)
	var n := _name()
	q.rep = 9
	q.reward = _pay(km, 95)
	match _pick(3, v):
		0:
			q.title = "Impfstoff für %s" % village.name
			q.text = "Die Kühlbox hält nicht ewig: Impfstoff von der Buschklinik nach %s bringen." % village.name
			q.steps = [
				_load(clinic, "Kühlbox einladen", "Impfstoff an der Buschklinik abholen", {"name": "Impfstoff", "model": "medbox", "mass": 40.0, "limit": 2.2, "q": 1.0, "people": false}, [["timer", _time(km)]]),
				_drop(village, "Impfstoff übergeben", "Impfstoff nach %s bringen" % village.name),
			]
			q.thanks = "Alle Kinder in %s sind geimpft." % village.name
		1:
			q.title = "Arztbesuch in %s" % village.name
			q.text = "In %s kommt ein Kind zur Welt. Hol medizinische Hilfe aus der Buschklinik." % village.name
			q.steps = [
				_load(clinic, "Dr. %s einsteigen lassen" % n, "Dr. %s an der Buschklinik abholen" % n, {"name": "Dr. " + n, "model": "medbox", "mass": 90.0, "limit": 2.6, "q": 1.0, "people": true, "seed": rng.randi() % 900, "role": "doctor"}, [["timer", _time(km)]]),
				_drop(village, "Dr. %s aussteigen lassen" % n, "Dr. %s nach %s bringen" % [n, village.name]),
			]
			q.thanks = "Mutter und Kind sind wohlauf!"
		_:
			q.title = "%s muss in die Klinik" % n
			q.text = "%s aus %s hat sich das Bein gebrochen. Schnell, aber sanft fahren." % [n, village.name]
			q.steps = [
				_load(village, "%s einsteigen lassen" % n, "%s in %s abholen" % [n, village.name], {"name": n, "model": "", "mass": 75.0, "limit": 1.8, "q": 1.0, "people": true, "seed": rng.randi() % 900}, [["timer", _time(km) + 30.0]]),
				_drop(clinic, "In die Klinik bringen", "%s zur Buschklinik fahren" % n),
			]
			q.thanks = "Das Bein ist geschient, %s lächelt wieder." % n
	return q


func _passenger(a: Dictionary, v: int) -> Quest:
	var q := Quest.new()
	var b := _other(a)
	var n := _name()
	var k := _pick(3, v)
	if k == 2 and w.herd_spots.is_empty():
		k = 0
	if k == 1:
		b = _other(a, "village")
	var km := _km(a.pos, b.pos)
	var c := {"name": n, "model": "", "mass": 75.0, "limit": 2.3, "q": 1.0, "people": true, "seed": rng.randi() % 900}
	match k:
		0:
			q.title = "%s will nach %s" % [n, b.name]
			q.text = "%s möchte die Familie in %s besuchen und hat Gepäck dabei." % [n, b.name]
			c.model = "crate"
			c.mass = 140.0
			q.thanks = "%s wird schon erwartet und winkt zum Abschied." % n
		1:
			q.title = "Unterricht in %s" % b.name
			q.text = "%s unterrichtet heute in %s. Die Kinder warten schon." % [n, b.name]
			c.name = "Lehrkraft " + n
			q.thanks = "Der Unterricht in %s kann beginnen." % b.name
		_:
			var labels := {"zebra": "Zebras", "giraffe": "Giraffen", "elephant": "Elefanten", "antelope": "Antilopen", "buffalo": "Büffel", "lion": "Löwen", "rhino": "Nashörner", "wildebeest": "Gnus", "warthog": "Warzenschweine", "ostrich": "Strauße"}
			var h: Dictionary = w.herd_spots[rng.randi() % w.herd_spots.size()]
			var an: String = labels[h.kind]
			q.title = "Fotosafari: %s" % an
			q.text = "Ein Gast möchte %s fotografieren. Langsam nähern, sonst laufen sie weg." % an
			c.name = "Safarigast"
			c.limit = 2.2
			q.steps = [
				_load(a, "Gast einsteigen lassen", "Gast in %s abholen" % a.name, c),
				{"t": "photo", "herd": int(h.id), "r": 60.0, "dur": 3.0, "prompt": "Foto machen", "text": "%s finden und in Sichtweite anhalten" % an, "do": [["say", "Klick! Ein wunderbares Bild."]]},
				_drop(b, "Gast aussteigen lassen", "Gast nach %s bringen" % b.name),
			]
			q.reward = _pay(_km(a.pos, h.pos) + _km(h.pos, b.pos), 70)
			q.thanks = "Die Fotos sind großartig geworden."
			return q
	q.reward = _pay(km, 45)
	q.steps = [
		_load(a, "%s einsteigen lassen" % n, "%s in %s abholen" % [n, a.name], c),
		_drop(b, "%s aussteigen lassen" % n, "%s nach %s bringen" % [n, b.name]),
	]
	return q


func _breakdown(a: Dictionary, v: int) -> Quest:
	var s := w.random_spot(rng, a.pos, 350.0, 1100.0)
	if s.is_empty():
		return null
	var n := _name()
	var part: Array = [
		["Ersatzrad", "tire", "Reifen geplatzt", "Rad wechseln"],
		["Benzinkanister", "canister", "Tank leer", "Kanister einfüllen"],
		["Wasser", "water", "Kühler kocht", "Kühlwasser auffüllen"],
	][_pick(3, v)]
	var off := Vector3(rng.randf_range(-75, 75), 0, rng.randf_range(-75, 75))
	var p: Vector3 = s.pos
	var q := Quest.new()
	q.title = "%s bei %s" % [part[2], n]
	q.text = "%s sitzt irgendwo in der Steppe fest: %s. Bring %s mit und such das Auto." % [n, part[2], part[0]]
	q.entities = [
		{"id": "car", "kind": "car", "pos": p, "yaw": rng.randf() * TAU, "label": "Pannenauto"},
		{"id": "who", "kind": "person", "pos": w.ground(p.x + 3.0, p.z + 1.0), "yaw": rng.randf() * TAU, "seed": rng.randi() % 900, "label": n},
	]
	q.steps = [
		_load(a, "%s einladen" % part[0], "%s in %s holen" % [part[0], a.name], {"name": part[0], "model": part[1], "mass": 60.0, "limit": 4.0, "q": 1.0, "people": false}),
		{"t": "search", "pos": p + off, "area": 120.0, "real": p, "r": 38.0, "text": "%s im markierten Gebiet suchen" % n},
		{"t": "act", "ent": "car", "r": 11.0, "dur": 4.0, "prompt": part[3], "text": "%s helfen: %s" % [n, part[3]], "do": [["unload"]]},
	]
	q.reward = _pay(_km(a.pos, p), 80)
	q.rep = 7
	q.thanks = "%s kann weiterfahren und hupt zum Dank." % n
	return q


func _animal(a: Dictionary, v: int) -> Quest:
	var q := Quest.new()
	var ranger := w.place_of_kind("ranger")
	q.rep = 8
	match _pick(3, v):
		0:
			var s := w.random_spot(rng, a.pos, 300.0, 900.0)
			if s.is_empty():
				return null
			q.title = "Verletzte Antilope"
			q.text = "Eine junge Antilope hat sich verletzt. Nähere dich im Schritttempo und bring sie zur Rangerstation."
			q.entities = [{"id": "ani", "kind": "antelope", "pos": s.pos, "yaw": rng.randf() * TAU, "label": "Antilope"}]
			q.steps = [
				{"t": "search", "pos": s.pos + Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40)), "area": 80.0, "real": s.pos, "r": 55.0, "text": "Verletzte Antilope suchen"},
				{"t": "calm", "ent": "ani", "r": 10.0, "text": "Im Schritttempo (unter 10 km/h) nähern"},
				{"t": "act", "ent": "ani", "r": 11.0, "dur": 2.5, "prompt": "Antilope verladen", "text": "Antilope behutsam verladen", "do": [["remove", "ani"], ["load", {"name": "Antilope", "model": "antelope", "mass": 45.0, "limit": 1.9, "q": 1.0, "people": true}]]},
				_drop(ranger, "Den Rangern übergeben", "Antilope zur Rangerstation bringen"),
			]
			q.reward = _pay(_km(a.pos, s.pos) + _km(s.pos, ranger.pos), 80)
			q.thanks = "Die Antilope wird gepflegt und bald wieder ausgewildert."
		1:
			var m := _mud_spot(a.pos)
			if m.is_empty():
				return null
			q.title = "Elefantenkalb im Schlamm"
			q.text = "Ein Elefantenkalb kommt nicht mehr aus dem Schlammloch. Die Ranger haben schon einen Gurt angelegt."
			q.entities = _mud_people(m, "calf", "Ranger")
			q.entities[1]["role"] = "ranger"
			q.steps = [
				{"t": "search", "pos": m.pos, "area": 0.0, "r": 32.0, "text": "Zum Schlammloch fahren"},
				{"t": "pull", "ent": "obj", "dist": float(m.r) + 3.0, "text": "Kalb langsam mit der Winde herausziehen"},
				{"t": "act", "ent": "obj", "r": 14.0, "dur": 2.0, "prompt": "Gurt lösen", "text": "Beim Kalb anhalten und den Gurt lösen", "do": []},
			]
			q.reward = _pay(_km(a.pos, m.pos), 110)
			q.thanks = "Das Kalb trottet zurück zu seiner Herde."
		_:
			if w.waters.is_empty():
				return null
			var wa: Dictionary = w.waters[0]
			for x in w.waters:
				if WorldGen.flat_dist(x.pos, a.pos) < WorldGen.flat_dist(wa.pos, a.pos):
					wa = x
			var s := w.random_spot(rng, wa.pos, 120.0, 190.0, 0.13)
			if s.is_empty():
				return null
			q.title = "Durstige Rinder"
			q.text = "Eine Rinderherde findet das Wasser nicht. Fahr langsam hinter ihr her und treib sie zur Wasserstelle."
			q.entities = [{"id": "herd", "kind": "cattle", "pos": s.pos, "yaw": 0.0, "goal": wa.pos, "label": "Rinder"}]
			q.steps = [
				{"t": "search", "pos": s.pos, "area": 0.0, "r": 45.0, "text": "Zur Rinderherde fahren"},
				{"t": "herd", "ent": "herd", "pos": wa.pos, "r": float(wa.r) + 24.0, "text": "Herde langsam zur Wasserstelle treiben"},
			]
			q.reward = _pay(_km(a.pos, s.pos), 95)
			q.thanks = "Die Rinder trinken sich satt."
	return q


func _trailer(a: Dictionary, v: int) -> Quest:
	var b := _other(a, "village")
	var km := _km(a.pos, b.pos)
	# Name, Ladung, Masse, Schwelle, Grundlohn, Text, lebendig
	var goods: Array = [
		["Heuballen", "hay", 380.0, 4.2, 85, "Das Gras in %s ist abgefressen. Das Vieh braucht Heu.", false],
		["Bauholz", "planks", 620.0, 4.6, 95, "In %s wird die Schule erweitert, es fehlt nur noch das Holz.", false],
		["Wassertank", "tank", 780.0, 3.8, 115, "Ein voller Wassertank für %s. Er schiebt beim Bremsen kräftig.", false],
		["Ziegel", "bricks", 850.0, 4.0, 115, "%s baut eine Krankenstation. Diese Ziegel sind schwer.", false],
		["Ziegen", "goats", 220.0, 3.3, 110, "Vier Ziegen ziehen nach %s um. Sie meckern bei jedem Schlagloch.", true],
	]
	var g: Array = goods[_pick(goods.size(), v)]
	var q := Quest.new()
	q.title = "Anhänger: %s nach %s" % [g[0], b.name]
	q.text = str(g[5]) % b.name + " Mit Anhänger früher bremsen und weit ausholen."
	q.reward = _pay(km, g[4])
	q.rep = 7
	q.thanks = "%s sind da, der Anhänger bleibt gleich hier." % g[0] if g[1] != "tank" else "Der Wassertank ist da. Endlich wieder Wasser!"
	var up := _load(a, "Anhänger ankuppeln", "Anhänger mit %s im Hof von %s ankuppeln" % [g[0], a.name], {"name": g[0], "model": "", "trailer": g[1], "mass": g[2], "limit": g[3], "q": 1.0, "people": g[6]})
	up["dur"] = 1.5
	up["hitch"] = true
	var down := _drop(b, "Anhänger abkuppeln", "Anhänger nach %s bringen" % b.name)
	down["r"] = 12.0
	down["dur"] = 1.5
	q.steps = [up, down]
	return q


## Längeres freies Pistenstück ab einem Punkt, der nicht in einem Ort liegt.
func _road_path(near: Vector3, need: float) -> PackedVector2Array:
	var best := PackedVector2Array()
	var bs := INF
	for t in 80:
		var r: Dictionary = w.roads[rng.randi() % w.roads.size()]
		var pts: PackedVector2Array = (r.pts as PackedVector2Array).duplicate()
		if pts.size() < 30:
			continue
		if rng.randf() < 0.5:
			pts.reverse()
		var i := rng.randi_range(4, pts.size() - 10)
		if w._blocked(pts[i].x, pts[i].y, 45.0):
			continue
		var l := 0.0
		for k in range(i, pts.size() - 1):
			l += pts[k].distance_to(pts[k + 1])
		if l < need:
			continue
		var s := absf(WorldGen.flat_dist(w.ground(pts[i].x, pts[i].y), near) - 700.0) + rng.randf() * 300.0
		if s < bs:
			bs = s
			best = pts.slice(i)
	return best


func _patrol(a: Dictionary, v: int) -> Quest:
	var st := w.place_of_kind("ranger")
	var q := Quest.new()
	var sd := rng.randi() % 900
	q.rep = 10
	var crew := {"name": "Zwei Wildhüter", "model": "", "crew": 2, "mass": 170.0, "limit": 2.9, "q": 1.0, "people": true}
	var pick := _load(st, "Wildhüter einsteigen lassen", "Zwei Wildhüter an der Rangerstation abholen", crew)
	var back := _drop(st, "Wildhüter aussteigen lassen", "Wildhüter und Beweise zur Rangerstation bringen")
	var collect := func(ent: String) -> Dictionary:
		return {"t": "act", "ent": ent, "r": 24.0, "dur": 1.5, "prompt": "Wildhüter einsteigen lassen", "text": "Wildhüter und beschlagnahmte Fallen aufnehmen", "do": [["crew_in"]]}
	match _pick(3, v):
		0:
			# Lager in der Nähe einer bedrohten Herde
			var hs := w.herd_spots.filter(func(h: Dictionary) -> bool: return h.kind in ["elephant", "rhino", "lion", "giraffe"])
			if hs.is_empty():
				return null
			hs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return WorldGen.flat_dist(x.pos, st.pos) < WorldGen.flat_dist(y.pos, st.pos))
			var h: Dictionary = hs[rng.randi_range(0, mini(hs.size() - 1, 3))]
			var s := w.random_spot(rng, h.pos, 60.0, 260.0, 0.10)
			if s.is_empty():
				return null
			var p: Vector3 = s.pos
			var an: String = {"elephant": "Elefanten", "rhino": "Nashörner", "lion": "Löwen", "giraffe": "Giraffen"}[h.kind]
			q.title = "Lager der Großwildjäger"
			q.text = "Großwildjäger haben es auf die %s abgesehen. Bring zwei Wildhüter hin. Rauch verrät das Lager, die letzten Meter leise fahren." % an
			q.entities = [{"id": "camp", "kind": "camp", "pos": p, "yaw": 0.0, "seed": sd, "label": "Lager"}]
			q.steps = [
				pick,
				{"t": "search", "pos": p + Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-80, 80)), "area": 140.0, "real": p, "r": 85.0, "text": "Lager im markierten Gebiet suchen, auf Rauch achten"},
				{"t": "calm", "ent": "camp", "r": 20.0, "kmh": 14.0, "near": 80.0, "word": "Lärm", "fail": "Sie haben euch gehört und das Lager verlegt!", "text": "Leise anfahren (unter 14 km/h) und beim Lager anhalten"},
				{"t": "act", "ent": "camp", "r": 24.0, "dur": 5.0, "crew": true, "prompt": "Wildhüter losschicken", "text": "Stehen bleiben, die Wildhüter nehmen die Jäger fest", "do": [["arrest", "camp"], ["say", "Die Jäger geben auf!"]]},
				collect.call("camp"),
				back,
			]
			q.reward = _pay(_km(st.pos, p) * 2.0, 120)
			q.thanks = "Die %s können wieder in Ruhe weiden." % an
		1:
			var path := _road_path(st.pos, 520.0)
			if path.is_empty():
				return null
			var p := w.ground(path[0].x, path[0].y)
			q.title = "Großwildjäger auf der Flucht"
			q.text = "Ein Wagen mit Großwildjägern ist auf der Piste gesehen worden. Bleib mit den Wildhütern dran, bis sie aufgeben. Nicht rammen."
			q.entities = [{"id": "car", "kind": "pcar", "pos": p, "yaw": 0.0, "path": path, "seed": sd, "label": "Fluchtwagen"}]
			q.steps = [
				pick,
				{"t": "search", "pos": p, "area": 0.0, "r": 75.0, "text": "Zur gemeldeten Stelle auf der Piste fahren"},
				{"t": "chase", "ent": "car", "dur": 14.0, "text": "Dem Wagen folgen, bis die Jäger aufgeben"},
				{"t": "act", "ent": "car", "r": 24.0, "dur": 4.0, "crew": true, "prompt": "Wildhüter losschicken", "text": "Beim Wagen anhalten, die Wildhüter nehmen die Jäger fest", "do": [["arrest", "car"], ["say", "Der Wagen ist beschlagnahmt"]]},
				collect.call("car"),
				back,
			]
			q.reward = _pay(_km(st.pos, p) * 2.0, 150)
			q.thanks = "Der Wagen steckte voller Fallen. Gut gefahren!"
		_:
			var path := _road_path(st.pos, 330.0)
			if path.is_empty():
				return null
			var l := 0.0
			var k := 0
			while l < 190.0:
				l += path[k].distance_to(path[k + 1])
				k += 1
			var p := w.ground(path[0].x, path[0].y)
			var b := w.ground(path[k].x, path[k].y)
			q.title = "Straßensperre für Großwildjäger"
			q.text = "Großwildjäger wollen über die Piste verschwinden. Fahr mit den Wildhütern voraus und stell das Auto quer."
			q.entities = [{"id": "car", "kind": "pcar", "pos": p, "yaw": 0.0, "path": path, "seed": sd, "hide": true, "label": "Wagen der Jäger"}]
			pick["do"].append(["timer", _time(_km(st.pos, b)) + 25.0])
			q.steps = [
				pick,
				{"t": "act", "pos": b, "r": 7.0, "dur": 1.0, "prompt": "Piste sperren", "text": "Die markierte Stelle erreichen und das Auto auf die Piste stellen", "do": [["timer", -1.0]]},
				{"t": "wait", "ent": "car", "pos": b, "text": "An der Sperre warten"},
				{"t": "act", "ent": "car", "r": 26.0, "dur": 4.0, "crew": true, "prompt": "Wildhüter losschicken", "text": "Die Wildhüter nehmen die Jäger fest", "do": [["arrest", "car"], ["say", "Ende der Fahrt!"]]},
				collect.call("car"),
				back,
			]
			q.reward = _pay(_km(st.pos, b) * 2.0, 135)
			q.thanks = "Hier kommt so schnell kein Jäger mehr durch."
	return q
