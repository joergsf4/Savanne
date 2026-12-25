class_name QuestFactory
extends RefCounted
## Baut konkrete Aufträge aus Karte und Zufall. Jede Funktion liefert null, wenn kein Ort passt.

const KINDS: Array[String] = ["delivery", "winch", "medicine", "passenger", "breakdown", "animal", "trailer", "patrol", "search", "project", "safari", "offroad"]
const LABELS := {"delivery": "Lieferung", "winch": "Bergung", "medicine": "Medizin", "passenger": "Fahrgast", "breakdown": "Panne", "animal": "Tierrettung", "trailer": "Anhänger", "patrol": "Wildhüter", "search": "Vermisst", "project": "Dorfprojekt", "safari": "Fotosafari", "offroad": "Gelände", "school": "Fahrschule", "main": "Aufbau", "way": "Am Wegesrand"}
const NAMES: Array[String] = ["Amani", "Zuri", "Baraka", "Neema", "Juma", "Asha", "Kito", "Imani", "Tumaini", "Rehema", "Sefu", "Nia"]

var w: WorldGen
var yards: Dictionary       ## Orts-ID -> Position des Hofs
var rng := RandomNumberGenerator.new()
var tier := 4               ## schwerste Geländeaufträge, die schon frei sind
var near := false           ## nur kurze Wege, für die ersten Aufträge
var dest: Dictionary = {}   ## festes Ziel für Aufträge, die zu einem laufenden passen


func _init(world: WorldGen, y: Dictionary) -> void:
	w = world
	yards = y


func offers(place: Dictionary, salt: int, n := 3) -> Array[Quest]:
	rng.seed = hash([w.seed_value, place.id, salt])
	var pool: Array[String] = ["delivery", "delivery", "passenger", "winch", "breakdown", "animal", "medicine", "trailer", "trailer", "patrol", "safari", "safari", "offroad", "offroad"]
	match place.kind:
		"clinic":
			pool = ["medicine", "medicine", "delivery", "passenger"]
		"ranger":
			pool = ["patrol", "patrol", "patrol", "animal", "animal", "passenger", "winch", "safari", "safari", "offroad", "offroad", "offroad"]
		"garage":
			pool = ["delivery", "breakdown", "winch", "delivery", "passenger", "trailer", "trailer", "safari", "offroad", "offroad", "offroad"]
		"fuel":
			pool = ["breakdown", "breakdown", "delivery", "passenger", "winch", "trailer", "safari", "offroad"]
	var out: Array[Quest] = []
	var used: Array[String] = []
	for t in 24:
		if out.size() >= n:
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
		"search":
			q = _search(place)
		"project":
			q = _project(place, maxi(variant, 0))
		"safari":
			q = _safari(place, variant)
		"offroad":
			q = _offroad(place, variant)
		"school":
			q = _school(place, variant)
	if q != null:
		q.kind = k
		q.place = place.id
		if q.kind != "offroad":
			Stars.grade(q)
	return q


## Drei leichte Aufträge zum Kennenlernen: laden, Winde, Anhänger
func intro(place: Dictionary, n: int) -> Quest:
	rng.seed = hash([w.seed_value, place.id, "anfang", n])
	near = true
	var q: Quest = null
	match n:
		0:
			q = make("delivery", place, 0)
		1:
			q = make("winch", place, 0)
		_:
			q = make("trailer", place, 0)
	near = false
	return q


func radio(here: Vector3) -> Quest:
	rng.randomize()
	var ks: Array[String] = ["breakdown", "winch", "animal"]
	return make(ks[rng.randi() % 3], w.nearest_place(here))


func _pick(n: int, variant: int) -> int:
	return variant if variant >= 0 else rng.randi() % n


func _name() -> String:
	return NAMES[rng.randi() % NAMES.size()]


func _other(place: Dictionary, kind := "") -> Dictionary:
	if not dest.is_empty() and dest.id != place.id and (kind == "" or dest.kind == kind):
		return dest
	var c: Array[Dictionary] = []
	for p in w.places:
		if p.id != place.id and (kind == "" or p.kind == kind):
			c.append(p)
	c.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return WorldGen.flat_dist(a.pos, place.pos) < WorldGen.flat_dist(b.pos, place.pos))
	return c[rng.randi_range(0, 0 if near else mini(c.size() - 1, 4))]


func _km(a: Vector3, b: Vector3) -> float:
	return WorldGen.flat_dist(a, b) * 1.35 / 1000.0


func _pay(km: float, base: int) -> int:
	return int(roundf((base + km * 60.0) / 5.0)) * 5


func _time(km: float) -> float:
	return roundf(km * 1000.0 / 7.0 + 70.0)


func _load(place: Dictionary, prompt: String, text: String, cargo: Dictionary, extra: Array = []) -> Dictionary:
	return {"t": "act", "pos": yards[place.id], "r": 9.0, "prompt": prompt, "text": text, "do": [["load", cargo]] + extra}


## Mitte eines Suchgebiets mit Radius r, in dem p liegt, aber nie in der Mitte
func _around(p: Vector3, r: float) -> Vector3:
	var a := rng.randf() * TAU
	return p + Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.3, 0.72)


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


## Schlüsselstelle einer Art in der Nähe; level 0 = egal
func _trial(near_to: Vector3, kind: String, level := 0, skip: Array = []) -> Dictionary:
	var c: Array[Dictionary] = w.trials.filter(func(t: Dictionary) -> bool: return t.kind == kind and (level == 0 or t.level == level) and not t.id in skip)
	if c.is_empty():
		return {}
	c.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return WorldGen.flat_dist(x.pos, near_to) < WorldGen.flat_dist(y.pos, near_to))
	return c[rng.randi_range(0, 0 if near else mini(c.size() - 1, 3))]


## Aufträge an Schlüsselstellen. Varianten: 0 Funkmast, 1 Tiefsand, 2 Morast leicht, 3 Vermessung,
## 4 Funkmast schwer, 5 Bus, 6 Morast schwer, 7 Expedition
func _offroad(a: Dictionary, v: int) -> Quest:
	if v < 0:
		var can: Array[int] = [0, 1, 2]
		if tier >= 2:
			can = [0, 1, 2, 3, 4, 5]
		if tier >= 3:
			can = [1, 3, 4, 5, 6, 6]
		if tier >= 4:
			can = [3, 4, 5, 6, 7, 7]
		v = can[rng.randi() % can.size()]
	var q := Quest.new()
	q.kind = "offroad"
	q.rep = 8
	var part := {"name": "Funkgerät", "model": "crate", "mass": 60.0, "limit": 3.4, "q": 1.0, "people": false}
	match v:
		0, 4:
			var t := _trial(a.pos, "hill", 2 if v == 4 else 1)
			if t.is_empty():
				t = _trial(a.pos, "hill")
			if t.is_empty():
				return null
			q.level = 2 if v == 4 else 1
			q.title = "Funkmast am Steilhang" if v == 4 else "Funkmast auf der Anhöhe"
			q.text = "Oben ist der Funk ausgefallen. Der Hang hat %d Grad: 4L, Sperren und wenig Gas. Hinunter bremst der Motor." % int(t.deg)
			q.entities = [_mast(t)]
			q.steps = [_load(a, "Funkgerät einladen", "Funkgerät %s einladen" % WorldGen.in_yard(a), part)] + _up_down(t)
			q.reward = _pay(_km(a.pos, t.pos), 95 + 30 * int(t.level))
			q.thanks = "Der Funk steht wieder. Man hört dich bis ins letzte Dorf."
			Stars.grade(q, "car")
		1, 2, 6:
			var t := _trial(a.pos, "sand" if v == 1 else "mud", 0 if v == 1 else (2 if v == 6 else 1))
			if t.is_empty():
				t = _trial(a.pos, "mud")
			if t.is_empty():
				return null
			var where: String = "Tiefsand" if t.kind == "sand" else "Morast"
			q.level = {1: 1, 2: 2, 6: 3}[v]
			q.title = "Wetterballon im %s" % where
			q.text = "Ein Wetterballon ist mitten im %s gelandet. %s Bring das Messgerät zurück." % [where, "4L und Mittelsperre, dann ruhig durchziehen." if t.kind == "sand" else "Ohne 4L und beide Sperren gräbst du dich ein."]
			q.entities = [{"id": "gps", "kind": "balloon", "pos": t.pos, "yaw": rng.randf() * TAU, "label": "Messgerät"}]
			q.steps = [_grab(t, "gps", "Messgerät"), _drop(a, "Messgerät abgeben", "Messgerät %s zurückbringen" % WorldGen.to(a))]
			q.reward = _pay(_km(a.pos, t.pos) * 2.0, 60 + 40 * q.level)
			q.thanks = "Die Messwerte sind unversehrt. Endlich eine Vorhersage für den Regen."
			Stars.grade(q, "winch")
		3:
			var pts: Array = []
			var here: Vector3 = a.pos
			for k: String in ["sand", "hill", "mud"]:
				var t := _trial(here, k, 1)
				if t.is_empty():
					t = _trial(here, k)
				if t.is_empty():
					return null
				var p: Vector3 = t.top if k == "hill" else t.pos
				pts.append(p)
				here = p
			q.level = 2
			q.title = "Vermessung im Gelände"
			q.text = "Drei Messpunkte: im Tiefsand, oben am Steilhang und im Morast. Die Reihenfolge bestimmst du, plane den Weg gut."
			q.steps = [{"t": "tour", "pts": pts, "done": [], "r": 6.0, "dur": 2.0, "prompt": "Punkt vermessen", "text": "Drei Punkte vermessen, Reihenfolge frei"}]
			q.reward = _pay(_km(a.pos, pts[0]) + _km(pts[0], pts[1]) + _km(pts[1], pts[2]), 130)
			q.thanks = "Die neue Karte wird die genaueste weit und breit."
			Stars.grade(q, "time")
		5:
			var t := _trial(a.pos, "mud")
			if t.is_empty():
				return null
			q.level = 2
			q.title = "Safaribus steckt fest"
			q.text = "Ein vollbesetzter Bus steckt im Morast. Er ist schwer: Stell dich auf festen Boden, halte Abstand und zieh gerade heraus."
			q.entities = _mud_people(t, "bus", "Reiseleitung")
			q.entities[0]["label"] = "Safaribus"
			q.steps = [
				{"t": "search", "pos": _around(t.pos, 150.0), "area": 150.0, "real": t.pos, "r": 50.0, "text": "Safaribus im markierten Gebiet suchen"},
				{"t": "pull", "ent": "obj", "dist": float(t.r) * 0.7, "text": "Bus mit der Winde {winch} herausziehen. Rutschst du selbst, setz auf festen Boden zurück"},
				{"t": "act", "ent": "who", "r": 16.0, "prompt": "Mit der Reiseleitung sprechen", "text": "Nachsehen, ob es allen gut geht", "do": []},
			]
			q.reward = _pay(_km(a.pos, t.pos), 150)
			q.thanks = "Der Bus rollt wieder, die Gäste klatschen."
			Stars.grade(q, "car")
		_:
			var h := _trial(a.pos, "hill", 2)
			if h.is_empty():
				h = _trial(a.pos, "hill")
			if h.is_empty():
				return null
			var m := _trial(h.pos, "mud", 2)
			if m.is_empty():
				m = _trial(h.pos, "mud")
			var b := _trial(m.pos, "mud", 0, [m.id]) if not m.is_empty() else {}
			if b.is_empty():
				return null
			q.level = 3
			q.rep = 16
			q.title = "Expedition ins Hinterland"
			q.text = "Alles auf einmal: Funkgerät auf den Steilhang, ein Messgerät aus dem Morast, und ein Forschungswagen steckt fest. Volltanken lohnt sich."
			q.entities = [_mast(h), {"id": "gps", "kind": "balloon", "pos": m.pos, "yaw": 0.0, "label": "Messgerät"}] + _mud_people(b, "stuck", "Forscherteam")
			q.steps = [_load(a, "Funkgerät einladen", "Funkgerät %s einladen" % WorldGen.in_yard(a), part)] + _up_down(h) + [
				_grab(m, "gps", "Messgerät"),
				{"t": "pull", "ent": "obj", "dist": float(b.r) * 0.7, "text": "Forschungswagen mit der Winde {winch} aus dem Morast ziehen"},
				_drop(a, "Messgerät abgeben", "Messgerät %s zurückbringen" % WorldGen.to(a)),
			]
			q.reward = _pay(_km(a.pos, h.pos) + _km(h.pos, m.pos) + _km(m.pos, b.pos) + _km(b.pos, a.pos), 320)
			q.thanks = "Das schafft sonst niemand. Dein Name steht jetzt im Expeditionsbuch."
			Stars.grade(q, "time")
	return q


func _mast(t: Dictionary) -> Dictionary:
	var up := (t.top as Vector3) - (t.foot as Vector3)
	up.y = 0.0
	var p := (t.top as Vector3) + up.normalized() * 5.0
	return {"id": "mast", "kind": "mast", "pos": w.ground(p.x, p.z), "yaw": 0.0, "label": "Funkmast"}


func _up_down(t: Dictionary) -> Array:
	return [
		{"t": "act", "pos": t.top, "r": 8.0, "dur": 2.5, "prompt": "Funkmast reparieren", "text": "Den Hang hinauf zum Funkmast: 4L {drive_mode}, beide Sperren {locks}, wenig Gas", "do": [["unload"]]},
		{"t": "skill", "pos": t.foot, "r": 9.0, "text": "Heil wieder hinunter: 4L eingelegt lassen, Fuß vom Gas, der Motor bremst"},
	]


func _grab(t: Dictionary, id: String, n: String) -> Dictionary:
	return {"t": "act", "pos": t.pos, "r": 6.0, "dur": 1.5, "prompt": "%s einladen" % n, "text": "Mitten in den %s fahren und das %s bergen" % [Trials.NAMES[t.kind], n],
		"do": [["remove", id], ["load", {"name": n, "model": "crate", "mass": 40.0, "limit": 3.4, "q": 1.0, "people": false}]]}


const LESSONS := [
	["Steilhang", "4L, Sperren und Motorbremse: hinauf mit wenig Gas, hinunter fast ohne Bremse."],
	["Sperren im Morast", "Warum ein Rad durchdreht und wie die Sperren den anderen wieder Kraft geben."],
	["Selbst befreien", "Festgefahren? Die Winde zieht dich an jedem Baum oder rot-weißen Pfosten heraus."],
	["Lasten ziehen", "Ein Auto aus dem Morast holen, ohne selbst hineinzurutschen."],
]


## Freiwillige Übungen an echten Schlüsselstellen nahe der Werkstatt, ohne Sterne
func _school(a: Dictionary, n: int) -> Quest:
	near = true
	var t := _trial(a.pos, ["hill", "mud", "mud", "mud"][n], 1)
	if t.is_empty():
		t = _trial(a.pos, ["hill", "mud", "mud", "mud"][n])
	near = false
	if t.is_empty():
		return null
	var q := Quest.new()
	q.kind = "school"
	q.rep = 2
	q.reward = 40
	q.title = "Fahrschule: %s" % LESSONS[n][0]
	q.text = LESSONS[n][1]
	q.thanks = "Übung geschafft. Du kannst sie in der Werkstatt jederzeit wiederholen."
	# Anfahrt von der Werkstatt her, gegenüber geht es wieder hinaus
	var d := (a.pos as Vector3) - (t.pos as Vector3)
	d.y = 0.0
	d = d.normalized()
	var r := float(t.r)
	var here := w.ground(t.pos.x + d.x * (r + 5.0), t.pos.z + d.z * (r + 5.0))
	var over := w.ground(t.pos.x - d.x * (r + 4.0), t.pos.z - d.z * (r + 4.0))
	var ready := "4L einlegen {drive_mode} und beide Sperren schließen {locks}, zweimal drücken"
	match n:
		0:
			q.steps = [
				{"t": "skill", "pos": t.foot, "r": 9.0, "text": "Zum Fuß des Steilhangs fahren (rot-weiße Pfosten)"},
				{"t": "skill", "pos": t.foot, "r": 30.0, "mode": 2, "lock": 2, "text": ready + ". 4L geht nur fast im Stand"},
				{"t": "skill", "pos": t.top, "r": 8.0, "text": "Mit wenig Gas gerade hinauf. Drehen die Räder durch, geh vom Gas"},
				{"t": "skill", "pos": t.foot, "r": 10.0, "mode": 2, "text": "Wenden und hinunter: 4L bleibt drin, Fuß vom Gas, der Motor bremst"},
			]
		1:
			q.steps = [
				{"t": "skill", "pos": here, "r": 8.0, "text": "Zum Rand des Morasts fahren (rot-weiße Pfosten)"},
				{"t": "skill", "pos": here, "r": 30.0, "mode": 2, "lock": 2, "text": ready + ". Offen bekommt das Rad mit dem wenigsten Halt die Kraft"},
				{"t": "skill", "pos": over, "r": 8.0, "text": "Mit wenig, gleichmäßigem Gas hindurch auf die andere Seite. Vollgas gräbt dich ein"},
				{"t": "skill", "pos": over, "r": 60.0, "lock": 0, "text": "Auf festem Boden Sperren wieder öffnen {locks}, sonst lenkt der Wagen schwer"},
			]
		2:
			q.steps = [
				{"t": "skill", "pos": t.pos, "r": 6.0, "text": "Mitten in den Morast fahren und dort anhalten", "slow": 4.0},
				{"t": "skill", "pos": t.pos, "r": 40.0, "hook": true, "text": "Seil an einen rot-weißen Pfosten vor dem Wagen hängen {winch}"},
				{"t": "skill", "pos": t.pos, "far": r - 0.5, "text": "Einziehen {reel_in} und ein wenig Gas dazu, bis der Wagen draußen ist"},
				{"t": "skill", "pos": t.pos, "r": 80.0, "hook": false, "text": "Haken lösen {winch}"},
			]
		_:
			q.entities = _mud_people(t, "stuck", "Fahrlehrer")
			q.steps = [
				{"t": "skill", "pos": here, "r": 14.0, "text": "Zum Morast fahren und auf festem Boden davor anhalten", "slow": 4.0},
				{"t": "skill", "pos": t.pos, "r": 60.0, "tow": true, "text": "Nase zum Auto drehen und das Seil anhängen {winch}"},
				{"t": "pull", "ent": "obj", "dist": r * 0.7, "text": "Einziehen {reel_in}. Handbremse {handbrake} halten, damit nicht du hineingezogen wirst"},
			]
	return q


func _delivery(a: Dictionary, v: int) -> Quest:
	var b := _other(a)
	var km := _km(a.pos, b.pos)
	# Name, Modell, Masse, Schwelle (m/s²), Grundlohn, Text
	var goods: Array = [
		["Trinkwasser", "water", 420.0, 2.9, 45, "Der Brunnen %s ist trocken. Bring bitte Trinkwasser hin.", "ist"],
		["Saatgut", "seed", 300.0, 3.2, 40, "Saatgut wird %s dringend gebraucht, bald kommt der Regen.", "ist"],
		["Werkzeug", "crate", 360.0, 3.6, 40, "Ein Dach %s wird repariert, das Werkzeug fehlt noch.", "ist"],
		["Eier", "crate", 90.0, 1.5, 75, "Frische Eier werden %s erwartet. Fahr langsam, sonst gibt es Rührei.", "sind"],
		["Schulbücher", "crate", 200.0, 3.2, 45, "Die Kinder %s warten auf neue Bücher.", "sind"],
	]
	var g: Array = goods[_pick(goods.size(), v)]
	var q := Quest.new()
	if g[0] == "Schulbücher":
		b = _other(a, "village")
		km = _km(a.pos, b.pos)
	q.title = "%s %s" % [g[0], WorldGen.to(b)]
	q.text = str(g[5]) % WorldGen.at(b)
	q.reward = _pay(km, g[4])
	q.thanks = "%s %s angekommen. Danke!" % [g[0], g[6]]
	q.steps = [
		_load(a, "%s einladen" % g[0], "%s %s einladen" % [g[0], WorldGen.in_yard(a)], {"name": g[0], "model": g[1], "mass": g[2], "limit": g[3], "q": 1.0, "people": false}),
		_drop(b, "Ausladen", "%s %s bringen" % [g[0], WorldGen.to(b)]),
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
			{"t": "search", "pos": _around(m.pos, 150.0), "area": 150.0, "real": m.pos, "r": 45.0, "text": "%s im markierten Gebiet suchen, das Auto steckt in einem Schlammloch" % n},
			{"t": "pull", "ent": "obj", "dist": float(m.r) * 0.85, "text": "Auto mit der Winde aus dem Schlamm ziehen"},
			{"t": "act", "ent": "who", "r": 14.0, "prompt": "Mit %s sprechen" % n, "text": "Nachsehen, ob es %s gut geht" % n, "do": []},
		]
		q.reward = _pay(_km(a.pos, m.pos), 100)
		q.thanks = "%s ist überglücklich und macht den Wagen wieder flott." % n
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
	match _pick(4, v):
		3:
			return _round(a, clinic, n)
		0:
			q.reward = _pay(km + _km(a.pos, clinic.pos), 95)
			q.title = "Impfstoff für %s" % village.name
			q.text = "Die Kühlbox hält nicht ewig: Impfstoff von der Buschklinik nach %s bringen." % village.name
			q.steps = [
				_load(clinic, "Kühlbox einladen", "Impfstoff an der Buschklinik abholen", {"name": "Impfstoff", "model": "medbox", "mass": 40.0, "limit": 2.2, "q": 1.0, "people": false}, [["timer", _time(km)]]),
				_drop(village, "Impfstoff übergeben", "Impfstoff nach %s bringen" % village.name),
			]
			q.thanks = "Alle Kinder in %s sind geimpft." % village.name
		1:
			q.reward = _pay(km + _km(a.pos, clinic.pos), 95)
			q.title = "Arztbesuch in %s" % village.name
			q.text = "In %s kommt ein Kind zur Welt. Hol medizinische Hilfe aus der Buschklinik." % village.name
			q.steps = [
				_load(clinic, "Dr. %s einsteigen lassen" % n, "Dr. %s an der Buschklinik abholen" % n, {"name": "Dr. " + n, "model": "medbox", "mass": 90.0, "limit": 2.6, "q": 1.0, "people": true, "seed": rng.randi() % 900, "role": "doctor"}, [["timer", _time(km)]]),
				_drop(village, "Dr. %s aussteigen lassen" % n, "Dr. %s nach %s bringen" % [n, village.name]),
			]
			q.thanks = "Mutter und Kind sind wohlauf!"
		_:
			q.reward = _pay(km + _km(a.pos, village.pos), 95)
			q.title = "%s muss in die Klinik" % n
			q.text = "%s aus %s hat sich das Bein gebrochen. Schnell, aber sanft fahren." % [n, village.name]
			q.steps = [
				_load(village, "%s einsteigen lassen" % n, "%s in %s abholen" % [n, village.name], {"name": n, "model": "", "mass": 75.0, "limit": 1.8, "q": 1.0, "people": true, "seed": rng.randi() % 900}, [["timer", _time(km) + 30.0]]),
				_drop(clinic, "In die Klinik bringen", "%s zur Buschklinik fahren" % n),
			]
			q.thanks = "Das Bein ist geschient, %s lächelt wieder." % n
	return q


## Impfrunde: eine Ärztin mit Kühlbox, bis zu drei Dörfer, zurück zur Klinik
func _round(a: Dictionary, clinic: Dictionary, n: String) -> Quest:
	var left: Array[Dictionary] = w.places.filter(func(p: Dictionary) -> bool: return p.kind == "village")
	var tour: Array[Dictionary] = []
	var here: Vector3 = clinic.pos
	var km := 0.0
	while tour.size() < 3 and not left.is_empty():
		left.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return WorldGen.flat_dist(x.pos, here) < WorldGen.flat_dist(y.pos, here))
		var p: Dictionary = left.pop_at(rng.randi_range(0, mini(left.size() - 1, 1)))
		tour.append(p)
		km += _km(here, p.pos)
		here = p.pos
	km += _km(here, clinic.pos)
	var names := tour.map(func(p: Dictionary) -> String: return p.name)
	var q := Quest.new()
	q.rep = 14
	q.title = "Impfrunde durch %d Dörfer" % tour.size()
	q.text = "Dr. %s impft heute die Kinder in %s. Die Kühlbox darf nicht zu lange unterwegs sein." % [n, ", ".join(names.slice(0, -1)) + " und " + str(names[-1])]
	q.steps = [_load(clinic, "Dr. %s einsteigen lassen" % n, "Dr. %s mit der Kühlbox an der Buschklinik abholen" % n, {"name": "Dr. " + n, "model": "medbox", "mass": 120.0, "limit": 2.6, "q": 1.0, "people": true, "seed": rng.randi() % 900, "role": "doctor"}, [["timer", _time(km) + 90.0]])]
	for i in tour.size():
		var last := i == tour.size() - 1
		var rest := tour.size() - 1 - i
		q.steps.append({"t": "act", "yard": true, "pos": yards[tour[i].id], "r": 9.0, "dur": 3.0, "prompt": "Kinder impfen", "text": "Kinder in %s impfen (%d von %d)" % [tour[i].name, i + 1, tour.size()],
			"do": [["say", "Alle geimpft! Jetzt in Ruhe zurück zur Klinik." if last else "Geschafft, noch %d %s" % [rest, "Dorf" if rest == 1 else "Dörfer"]]] + ([["timer", -1.0]] if last else [])})
	q.steps.append(_drop(clinic, "Dr. %s aussteigen lassen" % n, "Dr. %s zur Buschklinik zurückbringen" % n))
	q.reward = _pay(km + _km(a.pos, clinic.pos), 120)
	q.thanks = "In %d Dörfern sind jetzt alle Kinder geimpft." % tour.size()
	return q


## Abends fehlt jemand im Dorf. Sein Feuer ist weit zu sehen.
func _search(v: Dictionary) -> Quest:
	if v.kind != "village":
		v = _other(v, "village")
	var s := w.random_spot(rng, v.pos, 450.0, 1000.0, 0.10)
	if s.is_empty():
		return null
	var p: Vector3 = s.pos
	var n := _name()
	var sd := rng.randi() % 900
	var a := rng.randf() * TAU
	var q := Quest.new()
	q.rep = 10
	q.title = "%s wird vermisst" % n
	q.text = "%s ist vom Viehhüten nicht nach %s zurückgekehrt. Such in der Steppe nach einem Lagerfeuer. Im Dunkeln leuchtet es weit, bei Tag siehst du den Rauch." % [n, v.name]
	q.entities = [
		{"id": "fire", "kind": "campfire", "pos": p, "yaw": 0.0, "label": "Lagerfeuer"},
		{"id": "who", "kind": "person", "pos": w.ground(p.x + cos(a) * 1.9, p.z + sin(a) * 1.9), "yaw": atan2(cos(a), sin(a)), "seed": sd, "label": n},
	]
	q.steps = [
		{"t": "search", "pos": _around(p, 230.0), "area": 230.0, "real": p, "r": 40.0, "text": "Nach dem Lagerfeuer Ausschau halten und %s finden" % n},
		{"t": "act", "ent": "who", "r": 13.0, "dur": 1.5, "prompt": "%s einsteigen lassen" % n, "text": "Bei %s anhalten" % n, "do": [["remove", "who"], ["load", {"name": n, "model": "", "mass": 70.0, "limit": 2.4, "q": 1.0, "people": true, "seed": sd}]]},
		_drop(v, "%s aussteigen lassen" % n, "%s nach Hause bringen, nach %s" % [n, v.name]),
	]
	q.reward = _pay(_km(v.pos, p) * 2.0, 105)
	q.thanks = "%s ist wieder daheim. Das ganze Dorf atmet auf." % n
	return q


## Material für den Dorfbrunnen, eine Lieferung je Baustufe
func _project(v: Dictionary, stage: int) -> Quest:
	if v.kind != "village":
		v = _other(v, "village")
	var q := Quest.new()
	var from: Dictionary = w.place_of_kind("garage")
	q.rep = 10
	q.title = "Brunnen für %s: %s" % [v.name, ["Ziegel", "Wasser für den Mörtel", "Holz für den Turm"][mini(stage, 2)]]
	match stage:
		0:
			q.text = "%s baut einen Tiefbrunnen mit Windrad. Zuerst werden Ziegel gebraucht, sie stehen %s bereit." % [v.name, WorldGen.at(from)]
			q.thanks = "Der Brunnenrand steht schon zur Hälfte. Als Nächstes wird Mörtel angerührt."
		1:
			near = true
			from = _other(v)
			near = false
			q.text = "Ohne Wasser kein Mörtel, ohne Mörtel kein Brunnen. Hol welches %s." % WorldGen.at(from)
			q.thanks = "Der Brunnen ist gemauert. Jetzt fehlt noch der Turm."
		_:
			from = w.place_of_kind("ranger")
			q.text = "Die Ranger geben Holz für den Turm des Windrads. Hol den Anhänger %s ab." % WorldGen.at(from)
			q.thanks = "Der Turm steht! Nur Pumpe und Windrad fehlen noch, dafür sammelt das Dorf Spenden."
	var up: Dictionary
	var down: Dictionary
	if stage == 1:
		up = _load(from, "Wasser einladen", "Wasser %s einladen" % WorldGen.in_yard(from), {"name": "Wasser", "model": "water", "mass": 420.0, "limit": 2.9, "q": 1.0, "people": false})
		down = _drop(v, "Wasser abladen", "Wasser zur Baustelle nach %s bringen" % v.name)
	else:
		var g: Array = ["Ziegel", "bricks", 850.0, 4.0] if stage == 0 else ["Bauholz", "planks", 620.0, 4.6]
		up = _load(from, "Anhänger ankuppeln", "Anhänger mit %s %s ankuppeln" % ["Ziegeln" if stage == 0 else "Bauholz", WorldGen.in_yard(from)], {"name": g[0], "model": "", "trailer": g[1], "mass": g[2], "limit": g[3], "q": 1.0, "people": false})
		up["dur"] = 1.5
		up["hitch"] = true
		down = _drop(v, "Anhänger abkuppeln", "Anhänger zur Baustelle nach %s bringen" % v.name)
		down["r"] = 12.0
		down["dur"] = 1.5
	(down["do"] as Array).append(["build", int(v.id), stage + 1])
	q.steps = [up, down]
	q.reward = _pay(_km(from.pos, v.pos), 80)
	return q


func _passenger(a: Dictionary, v: int) -> Quest:
	var q := Quest.new()
	var b := _other(a)
	var n := _name()
	var k := _pick(2, v)
	if k == 1:
		b = _other(a, "village")
	var km := _km(a.pos, b.pos)
	var c := {"name": n, "model": "", "mass": 75.0, "limit": 2.3, "q": 1.0, "people": true, "seed": rng.randi() % 900}
	match k:
		0:
			q.title = "%s möchte %s" % [n, WorldGen.to(b)]
			q.text = "%s wird %s erwartet und hat Gepäck dabei." % [n, WorldGen.at(b)]
			c.model = "crate"
			c.mass = 140.0
			q.thanks = "%s wird schon erwartet und winkt zum Abschied." % n
		1:
			q.title = "Unterricht in %s" % b.name
			q.text = "%s unterrichtet heute in %s. Die Kinder warten schon." % [n, b.name]
			c.name = "Lehrkraft " + n
			q.thanks = "Der Unterricht in %s kann beginnen." % b.name
	q.reward = _pay(km, 45)
	q.steps = [
		_load(a, "%s einsteigen lassen" % n, "%s %s abholen" % [n, WorldGen.at(a)], c),
		_drop(b, "%s aussteigen lassen" % n, "%s %s bringen" % [n, WorldGen.to(b)]),
	]
	return q


## Reisegruppe zu mehreren Herden fahren: leise heran, anhalten, fotografieren lassen
func _safari(a: Dictionary, v: int) -> Quest:
	var labels := {"zebra": "Zebras", "giraffe": "Giraffen", "elephant": "Elefanten", "antelope": "Antilopen", "buffalo": "Büffel", "lion": "Löwen", "rhino": "Nashörner", "wildebeest": "Gnus", "warthog": "Warzenschweine", "ostrich": "Strauße"}
	var k := _pick(3, v)
	var left: Array[Dictionary] = w.herd_spots.filter(func(h: Dictionary) -> bool: return w.reachable(h.pos) and (k != 2 or h.kind in ["lion", "rhino", "elephant", "buffalo", "giraffe"]))
	var tour: Array[Dictionary] = []
	var here: Vector3 = a.pos
	var km := 0.0
	while tour.size() < [2, 3, 1][k] and not left.is_empty():
		left.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return WorldGen.flat_dist(x.pos, here) < WorldGen.flat_dist(y.pos, here))
		var h: Dictionary = left[rng.randi_range(0, mini(left.size() - 1, 3))]
		tour.append(h)
		km += _km(here, h.pos)
		here = h.pos
		left = left.filter(func(x: Dictionary) -> bool: return x.kind != h.kind)
	if tour.is_empty():
		return null
	var b := _other(a)
	km += _km(here, b.pos)
	var names := tour.map(func(h: Dictionary) -> String: return labels[h.kind])
	var list: String = names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " und " + str(names[-1])
	var q := Quest.new()
	var close := k == 2
	var seeds: Array = []
	for i in (1 if close else 2 + rng.randi() % 2):
		seeds.append(rng.randi() % 900)
	q.rep = 9
	q.title = "Nahaufnahme: %s" % list if close else "Fotosafari: %s" % list
	q.text = ("Eine Tierfotografin braucht Nahaufnahmen: %s. Fahr ganz langsam heran, sie dürfen nicht weglaufen." if close else "Eine Reisegruppe möchte %s sehen. Leise heranfahren und anhalten. Laufen die Tiere weg, ist die Stimmung dahin.") % list
	q.steps = [_load(a, "Fotografin einsteigen lassen" if close else "Reisegruppe einsteigen lassen", ("Fotografin %s abholen" if close else "Reisegruppe %s abholen") % WorldGen.at(a),
		{"name": "Fotografin" if close else "Reisegruppe", "model": "", "mass": 80.0 * seeds.size(), "limit": 2.4, "q": 1.0, "people": true, "guests": seeds})]
	for i in tour.size():
		q.steps.append({"t": "shoot", "herd": int(tour[i].id), "r": 30.0 if close else 45.0, "tight": 20.0 if close else 27.0, "dur": 7.0 if close else 5.0,
			"pos": _around(tour[i].pos, 240.0), "area": 240.0, "see": 90.0, "look": "%s im markierten Gebiet suchen%s" % [names[i], "" if tour.size() == 1 else " (%d von %d)" % [i + 1, tour.size()]],
			"text": "Leise an die %s heranfahren und anhalten%s" % [names[i], "" if tour.size() == 1 else " (%d von %d)" % [i + 1, tour.size()]]})
	q.steps.append(_drop(b, "Aussteigen lassen", ("Fotografin %s bringen" if close else "Reisegruppe %s bringen") % WorldGen.to(b)))
	q.reward = _pay(km, 100 if close else 80 + 25 * tour.size())
	q.thanks = "Das Titelbild ist im Kasten!" if close else "Was für ein Tag! Die Gäste zeigen allen ihre Bilder."
	return q


func _breakdown(a: Dictionary, v: int) -> Quest:
	var s := w.random_spot(rng, a.pos, 350.0, 1100.0)
	if s.is_empty():
		return null
	var n := _name()
	# Manche bleiben im Tiefsand liegen, dorthin kommt man nur mit 4L
	if v < 0 and rng.randf() < 0.3:
		var t := _trial(a.pos, "sand")
		if not t.is_empty():
			s = {"pos": t.pos}
	var part: Array = [
		["Ersatzrad", "tire", "Reifen geplatzt", "Rad wechseln"],
		["Benzinkanister", "canister", "Tank leer", "Kanister einfüllen"],
		["Wasser", "water", "Kühler kocht", "Kühlwasser auffüllen"],
	][_pick(3, v)]
	var p: Vector3 = s.pos
	var q := Quest.new()
	q.title = "%s bei %s" % [part[2], n]
	q.text = "%s sitzt irgendwo in der Steppe fest: %s. Bring %s mit und such das Auto." % [n, part[2], part[0]]
	q.entities = [
		{"id": "car", "kind": "car", "pos": p, "yaw": rng.randf() * TAU, "label": "Pannenauto"},
		{"id": "who", "kind": "person", "pos": w.ground(p.x + 3.0, p.z + 1.0), "yaw": rng.randf() * TAU, "seed": rng.randi() % 900, "label": n},
	]
	q.steps = [
		_load(a, "%s einladen" % part[0], "%s %s holen" % [part[0], WorldGen.at(a)], {"name": part[0], "model": part[1], "mass": 60.0, "limit": 4.0, "q": 1.0, "people": false}),
		{"t": "search", "pos": _around(p, 160.0), "area": 160.0, "real": p, "r": 38.0, "text": "%s im markierten Gebiet suchen" % n},
		{"t": "act", "ent": "car", "r": 11.0, "dur": 4.0, "prompt": part[3], "text": "%s helfen: %s" % [n, part[3]], "do": [["unload"]]},
	]
	q.reward = _pay(_km(a.pos, p), 80)
	q.rep = 7
	q.thanks = "Das Auto läuft wieder. %s winkt zum Dank." % n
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
				{"t": "search", "pos": _around(s.pos, 140.0), "area": 140.0, "real": s.pos, "r": 50.0, "text": "Verletzte Antilope im markierten Gebiet suchen"},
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
				{"t": "search", "pos": _around(m.pos, 150.0), "area": 150.0, "real": m.pos, "r": 45.0, "text": "Elefantenkalb im markierten Gebiet suchen"},
				{"t": "pull", "ent": "obj", "dist": float(m.r) * 0.85, "text": "Kalb langsam mit der Winde herausziehen"},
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
				{"t": "search", "pos": _around(s.pos, 150.0), "area": 150.0, "real": s.pos, "of": "herd", "r": 60.0, "text": "Rinderherde im markierten Gebiet suchen"},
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
		["Bauholz", "planks", 620.0, 4.6, 95, "In %s wird ein Haus erweitert, es fehlt nur noch das Holz.", false],
		["Wassertank", "tank", 780.0, 3.8, 115, "Ein voller Wassertank für %s. Er schiebt beim Bremsen kräftig.", false],
		["Ziegel", "bricks", 850.0, 4.0, 115, "%s baut eine Krankenstation. Diese Ziegel sind schwer.", false],
		["Ziegen", "goats", 220.0, 3.3, 110, "Vier Ziegen ziehen nach %s um. Sie meckern bei jedem Schlagloch.", true],
	]
	var g: Array = goods[_pick(goods.size(), v)]
	var q := Quest.new()
	q.title = "%s nach %s" % [g[0], b.name]
	q.text = str(g[5]) % b.name + " Mit Anhänger früher bremsen und weit ausholen."
	q.reward = _pay(km, g[4])
	q.rep = 7
	q.thanks = "%s da, der Anhänger bleibt gleich hier." % ("Das Bauholz ist" if g[1] == "planks" else "Die %s sind" % g[0]) if g[1] != "tank" else "Der Wassertank ist da. Endlich wieder Wasser!"
	var up := _load(a, "Anhänger ankuppeln", "Anhänger mit %s %s ankuppeln" % [str({"bricks": "Ziegeln"}.get(g[1], g[0])), WorldGen.in_yard(a)], {"name": g[0], "model": "", "trailer": g[1], "mass": g[2], "limit": g[3], "q": 1.0, "people": g[6]})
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


## Fluchtstrecke über mehrere Pisten: am Ende einer Piste geht es auf der nächsten weiter.
func _escape(i: int, k: int, fwd: bool, need: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var used := {}
	var l := 0.0
	while l < need and not used.has(i):
		used[i] = true
		var pts: PackedVector2Array = w.roads[i].pts
		var j := k
		while j >= 0 and j < pts.size() and l < need:
			if out.is_empty() or out[-1].distance_to(pts[j]) > 1.5:
				l += out[-1].distance_to(pts[j]) if not out.is_empty() else 0.0
				out.append(pts[j])
			j += 1 if fwd else -1
		if l >= need:
			break
		# Anschluss suchen, bevorzugt ohne scharfe Kehre und mit langer Reststrecke
		var end := out[-1]
		var dir := (end - out[maxi(out.size() - 6, 0)]).normalized()
		var best := -INF
		var ni := -1
		for r in w.roads.size():
			if used.has(r):
				continue
			var q: PackedVector2Array = w.roads[r].pts
			for m in q.size():
				if q[m].distance_to(end) > 9.0:
					continue
				for f: bool in [true, false]:
					var rest := q.size() - m if f else m
					if rest < 25:
						continue
					var to := (q[m + 6 if f else m - 6] - end).normalized()
					var s := dir.dot(to) * 120.0 + minf(rest, 150.0)
					if dir.dot(to) > -0.5 and s > best:
						best = s
						ni = r
						k = m
						fwd = f
		if ni < 0:
			break
		i = ni
	return out


func _len(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	return l


## Startpunkt mit langen Fluchtstrecken in beide Richtungen
func _hideout(near: Vector3) -> Dictionary:
	var best := {}
	var bs := -INF
	for t in 40:
		var i := rng.randi() % w.roads.size()
		var pts: PackedVector2Array = w.roads[i].pts
		if pts.size() < 40:
			continue
		var k := rng.randi_range(8, pts.size() - 9)
		if w._blocked(pts[k].x, pts[k].y, 60.0):
			continue
		var a := _escape(i, k, true, 1500.0)
		var b := _escape(i, k, false, 1500.0)
		var s := minf(_len(a), _len(b)) - absf(Vector2(near.x, near.z).distance_to(pts[k]) - 700.0) * 0.5
		if s > bs:
			bs = s
			best = {"path": a, "back": b}
	return best


func _patrol(a: Dictionary, v: int) -> Quest:
	var st := w.place_of_kind("ranger")
	var q := Quest.new()
	var sd := rng.randi() % 900
	q.rep = 10
	var crew := {"name": "Zwei Wildhüter", "model": "", "crew": 2, "mass": 170.0, "limit": 2.9, "q": 1.0, "people": true}
	var pick := _load(st, "Wildhüter einsteigen lassen", "Zwei Wildhüter an der Rangerstation abholen", crew)
	var back := _drop(st, "Alle aussteigen lassen", "Wildhüter und Festgenommene zur Rangerstation bringen")
	var collect := func(ent: String) -> Dictionary:
		return {"t": "act", "ent": ent, "r": 24.0, "dur": 1.5, "prompt": "Wildhüter einsteigen lassen", "text": "In der Nähe stehen bleiben, bis alle eingestiegen sind", "do": [["crew_in"]]}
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
				{"t": "search", "pos": _around(p, 230.0), "area": 230.0, "real": p, "r": 100.0, "text": "Lager im markierten Gebiet suchen, auf Rauch achten"},
				{"t": "calm", "ent": "camp", "r": 20.0, "kmh": 14.0, "near": 80.0, "grace": 3.0, "word": "Lärm", "fail": "Sie haben euch gehört und das Lager verlegt!", "text": "Leise anfahren (unter 14 km/h) und beim Lager anhalten"},
				{"t": "act", "ent": "camp", "r": 24.0, "dur": 5.0, "crew": true, "prompt": "Wildhüter losschicken", "text": "Die Wildhüter nehmen die Jäger fest", "do": [["arrest", "camp"], ["say", "Die Jäger geben auf!"]]},
				collect.call("camp"),
				back,
			]
			q.reward = _pay(_km(a.pos, st.pos) + _km(st.pos, p) * 2.0, 120)
			q.thanks = "Die %s können wieder in Ruhe weiden." % an
		1:
			var way := _hideout(st.pos)
			if way.is_empty():
				return null
			var path: PackedVector2Array = way.path
			var p := w.ground(path[0].x, path[0].y)
			q.title = "Verfolgungsjagd"
			q.text = "Ein Wagen mit Großwildjägern steht an der Piste. Sobald sie dich sehen, geben sie Gas. Bleib dran, bis sie aufgeben! Heute darfst du rasen."
			q.entities = [{"id": "car", "kind": "pcar", "pos": p, "yaw": 0.0, "path": path, "back": way.back, "seed": sd, "label": "Fluchtwagen"}]
			q.steps = [
				pick,
				{"t": "search", "pos": p, "area": 0.0, "r": 130.0, "text": "Zur gemeldeten Stelle auf der Piste fahren"},
				{"t": "chase", "ent": "car", "dur": 24.0, "text": "Dranbleiben, bis die Jäger aufgeben! Schnell fahren ist erlaubt"},
				{"t": "act", "ent": "car", "r": 24.0, "dur": 4.0, "crew": true, "prompt": "Wildhüter losschicken", "text": "Beim Wagen anhalten, die Wildhüter nehmen die Jäger fest", "do": [["arrest", "car"], ["say", "Der Wagen ist beschlagnahmt"]]},
				collect.call("car"),
				back,
			]
			q.reward = _pay(_km(a.pos, st.pos) + _km(st.pos, p) * 2.0, 150)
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
			q.reward = _pay(_km(a.pos, st.pos) + _km(st.pos, b) * 2.0, 135)
			q.thanks = "Hier kommt so schnell kein Jäger mehr durch."
	return q


# --- Am Wegesrand -----------------------------------------------------------------

## Begegnung an der Piste, siehe Wayside. s = {pos, yaw, dir, side}, to = Ziel der Mitfahrer
func wayside(k: String, s: Dictionary, to: Dictionary) -> Quest:
	var q := Quest.new()
	var n := _name()
	var sd := rng.randi() % 900
	var p: Vector3 = s.pos
	var dir: Vector3 = s.dir
	var side: Vector3 = s.side
	q.kind = "way"
	q.extra = "way"
	q.place = int(w.nearest_place(p).id)
	q.rep = rng.randi_range(2, 3)
	q.reward = rng.randi_range(2, 5) * 5
	if rng.randf() < 0.3:
		q.run["diesel"] = float(rng.randi_range(3, 5))
	var person := {"id": "who", "kind": "person", "pos": p, "yaw": float(s.yaw) + PI, "seed": sd, "label": n}
	q.entities = [person]
	match k:
		"hitch", "jug":
			var jug := k == "jug"
			var c := {"name": n, "model": "jug" if jug else "", "mass": 85.0, "limit": 2.4, "q": 1.0, "people": true, "seed": sd}
			if jug:
				person["role"] = "woman"
				c["role"] = "woman"
				q.title = "%s mit dem Wasserkrug" % n
				q.text = "%s trägt einen vollen Krug %s, und der Weg ist noch weit." % [n, WorldGen.to(to)]
				q.thanks = "Kein Tropfen verschüttet, %s stellt den Krug in den Schatten." % n
				var o := p + dir * 12.0
				if Wayside.free_of(w, o, 1.2) and Wayside.free_of(w, p + dir * 6.0, 1.2):
					q.run["stroll"] = w.ground(o.x, o.z)
			else:
				q.title = "%s möchte %s" % [n, WorldGen.to(to)]
				q.text = "%s steht am Wegesrand und möchte %s mitfahren." % [n, WorldGen.to(to)]
				q.thanks = "%s ist angekommen und erzählt allen von der Fahrt." % n
			q.steps = [
				{"t": "act", "ent": "who", "r": 13.0, "prompt": "%s mitnehmen, %s" % [n, WorldGen.to(to)], "text": "%s einsteigen lassen" % n, "do": [["remove", "who"], ["load", c]]},
				_drop(to, "%s aussteigen lassen" % n, "%s %s mitnehmen" % [n, WorldGen.to(to)]),
			]
		"breakdown":
			var g: Array = [["Reifen geplatzt", "Rad wechseln"], ["Kühler kocht", "Kühlwasser nachfüllen"], ["Tank leer", "Mit etwas Diesel aushelfen"]][rng.randi() % 3]
			q.title = "%s bei %s" % [g[0], n]
			q.text = "%s ist an der Piste liegen geblieben: %s." % [n, g[0]]
			q.thanks = "Das Auto läuft wieder, %s strahlt." % n
			var o := p - dir * 3.6 - side * 0.4
			person["pos"] = w.ground(o.x, o.z)
			q.entities.append({"id": "car", "kind": "car", "pos": p, "yaw": s.yaw, "label": "Pannenauto"})
			q.steps = [{"t": "act", "ent": "car", "r": 13.0, "dur": 3.5, "prompt": g[1], "text": "%s helfen: %s" % [n, g[1]], "do": []}]
		"ditch":
			q.title = "%s ist von der Piste gerutscht" % n
			q.text = "Das Auto von %s hängt neben der Piste fest. Mit der Winde ist es schnell wieder draußen." % n
			q.thanks = "Alles heil geblieben, %s fährt ab jetzt langsamer." % n
			var o := p - dir * 4.2 - side * 3.0
			person["pos"] = w.ground(o.x, o.z)
			q.entities.append({"id": "obj", "kind": "stuck", "pos": p, "yaw": float(s.yaw) - 0.6, "hold": 2500.0, "label": "Auto"})
			q.steps = [
				{"t": "pull", "ent": "obj", "dist": 3.5, "offer": "%s helfen" % n, "text": "Auto mit der Winde {winch} zurück zur Piste ziehen"},
				{"t": "act", "ent": "who", "r": 16.0, "prompt": "Mit %s sprechen" % n, "text": "Nachsehen, ob es %s gut geht" % n, "do": []},
			]
		"goat":
			var g := _goat_spot(p)
			if g == Vector3.INF:
				return null
			person["role"] = "man"
			q.title = "%s sucht eine Ziege" % n
			q.text = "%s ist beim Hüten eine Ziege entlaufen. Weit kann sie nicht sein. Fahr leise heran, dann läuft sie von selbst zurück." % n
			q.thanks = "Die Ziege trabt meckernd zurück zu %s." % n
			q.entities.append({"id": "goat", "kind": "goat", "pos": g, "yaw": rng.randf() * TAU, "seed": sd, "label": "Ziege"})
			q.steps = [
				{"t": "search", "pos": _around(g, 90.0), "area": 90.0, "real": g, "of": "goat", "r": 40.0, "offer": "%s bei der Suche helfen" % n, "text": "Entlaufene Ziege im markierten Gebiet suchen"},
				{"t": "calm", "ent": "goat", "r": 11.0, "near": 32.0, "fail": "Sie ist erschrocken und ein Stück weitergelaufen", "text": "Langsam (unter 10 km/h) an die Ziege heranfahren und anhalten"},
			]
	return q


## Platz für die Ziege, von dem sie ohne Hindernis zurücklaufen kann; INF wenn keiner
func _goat_spot(from: Vector3) -> Vector3:
	for i in 40:
		var s := w.random_spot(rng, from, 90.0, 190.0, 0.12)
		if s.is_empty():
			break
		var g: Vector3 = s.pos
		var ok := true
		var n := ceili(WorldGen.flat_dist(from, g) / 1.5)
		for j in range(1, n + 1):
			var p := from.lerp(g, float(j) / n)
			if not Wayside.free_of(w, p, 0.6) or w.water_depth(p.x, p.z) > 0.05 or w.slope_at(p.x, p.z) > 0.25:
				ok = false
				break
		if ok:
			return g
	return Vector3.INF


# --- Hauptgeschichte ------------------------------------------------------------

## Nächster Bauschritt eines Projekts, siehe Campaign. site = Haltepunkt an der Baustelle
func build_step(p: Dictionary, st: int, site: Vector3) -> Quest:
	rng.seed = hash([w.seed_value, "aufbau", p.id, st])
	var k: Dictionary = Campaign.KINDS[p.kind]
	var bridge: bool = p.kind == "bridge"
	var target: Dictionary = w.places[p.place] if not bridge else w.nearest_place(site)
	var goal: String = "zur Baustelle: %s" % p.name
	var plan: Array = ["engineer", "survey", "camp", "crew", "digger", "steel", "deck"] if bridge else ["engineer", "camp", "crew", "what"]
	var q := Quest.new()
	q.kind = "main"
	q.extra = "main"
	q.rep = 10
	q.title = "%s: %s" % [p.name, Campaign.STEPS["bridge" if bridge else "site"][st] if plan[st] != "what" else "%s bringen" % k.what[0]]
	var km := 0.0
	var from: Dictionary = {}
	var up := {}
	var down := {"t": "act", "pos": site, "r": 9.0, "site": p.id, "do": [["unload"], ["site", p.id, st + 1]]}
	match plan[st]:
		"engineer":
			from = _source(["garage", "clinic"], target, site)
			q.text = "Bevor gebaut wird, sieht sich die Ingenieurin %s an und steckt alles ab." % ("das Ufer" if bridge else "den Platz")
			up = _load(from, "Ingenieurin einsteigen lassen", "Ingenieurin %s abholen" % WorldGen.at(from), {"name": "Ingenieurin", "model": "", "mass": 75.0, "limit": 2.6, "q": 1.0, "people": true, "seed": 0, "role": "engineer"})
			down.merge({"prompt": "Ingenieurin aussteigen lassen", "text": "Ingenieurin %s bringen" % goal})
			q.thanks = "Der Grund ist fest, hier können wir bauen. Als Nächstes brauchen wir %s." % ("die genauen Maße" if bridge else "ein Baulager")
		"survey":
			from = target
			q.text = "Für die Pläne müssen beide Ufer vermessen werden. Hinüber geht es noch einmal über die Furt."
			var b: Dictionary = w.bridges[p.bridge]
			up = {"t": "act", "pos": site, "r": 9.0, "prompt": "Ingenieurin einsteigen lassen", "text": "Ingenieurin an der Baustelle abholen", "crew_of": p.id,
				"do": [["load", {"name": "Ingenieurin", "model": "", "mass": 75.0, "limit": 2.6, "q": 1.0, "people": true, "seed": 0, "role": "engineer"}]]}
			down.merge({"prompt": "Ingenieurin aussteigen lassen", "text": "Ingenieurin zur Baustelle zurückbringen"})
			q.steps = [up, {"t": "tour", "pts": [b.sides[0].pos, b.sides[1].pos], "done": [], "r": 9.0, "dur": 3.0, "prompt": "Ufer vermessen", "text": "Beide Ufer vermessen, Reihenfolge frei"}, down]
			km = 2.6
			q.thanks = "Die Maße stimmen auf den Zentimeter. Jetzt kann das Lager kommen."
		"camp":
			from = _source(["garage", "fuel"], target, site)
			q.text = "Zelte, Werkzeug und Vorräte stehen %s bereit. Ohne Lager keine Baustelle." % WorldGen.at(from)
			up = _tow(from, "Baulager", "dem Baulager", "camp", 520.0, 4.2)
			q.thanks = "Die Zelte stehen, der Kessel hängt über dem Feuer. Fehlen nur noch die Leute."
		"crew":
			from = _source(["village"], target, site)
			q.text = "Drei Bauarbeiter aus %s wollen mit anpacken. Hol sie ab, sie bleiben bis zum Ende." % from.name
			up = _load(from, "Bauarbeiter einsteigen lassen", "Bauarbeiter %s abholen" % WorldGen.at(from), {"name": "Bauarbeiter", "model": "", "mass": 240.0, "limit": 2.8, "q": 1.0, "people": true, "guests": [0, 1, 2], "role": "builder"})
			down.merge({"prompt": "Bauarbeiter aussteigen lassen", "text": "Bauarbeiter %s bringen" % goal})
			q.thanks = "Kaum da, schon wird gehämmert. Bald ist etwas zu sehen."
		"digger":
			from = _source(["garage", "fuel"], target, site)
			q.text = "Für die Pfeiler muss tief gegraben werden. Der Minibagger ist schwer, früh bremsen!"
			up = _tow(from, "Minibagger", "dem Minibagger", "digger", 950.0, 4.0)
			q.thanks = "Die Pfeiler stehen fest im Flussbett. Jetzt kommt Stahl darauf."
		"steel":
			from = _source(["fuel", "garage"], target, site)
			q.text = "Lange Stahlträger tragen später die Fahrbahn. Sie ragen hinten heraus, also weit ausholen."
			up = _tow(from, "Stahlträger", "den Stahlträgern", "steel", 900.0, 4.0)
			q.thanks = "Die Träger liegen auf. Man kann schon hinübersehen, nur noch nicht hinüberfahren."
		"deck":
			from = _source(["ranger", "garage"], target, site)
			q.text = "Die letzte Fuhre: Bohlen für die Fahrbahn. Danach fährst du als Erster hinüber."
			up = _tow(from, "Bohlen", "den Bohlen", "planks", 700.0, 4.4)
			q.thanks = k.thanks
			q.rep = 20
		_:
			var g: Array = k.what
			from = _source([g[4], "garage", "fuel"], target, site)
			q.text = "Die letzte Fuhre für %s: %s. Danach wird eingeweiht." % [str(k.who).replace("der ", "den "), g[0]]
			up = _tow(from, g[0], {"Ziegel": "den Ziegeln", "Solarmodule": "den Solarmodulen", "Mastteile": "den Mastteilen", "Hebebühne": "der Hebebühne"}.get(g[0], "dem " + str(g[0])), g[1], g[2], g[3])
			q.thanks = k.thanks
			q.rep = 20
	if up.has("hitch"):
		var n: String = up.do[0][1].name
		down.merge({"prompt": "Anhänger abkuppeln", "text": "%s %s bringen" % [n, goal], "dur": 1.5})
	if q.steps.is_empty():
		q.steps = [up, down]
		km = _km(from.pos, site)
	if plan[st] == "deck":
		q.steps.append({"t": "skill", "pos": (w.bridges[p.bridge].sides as Array)[1].pos, "r": 9.0, "text": "Als Erster über die neue Brücke fahren"})
	q.place = int(from.id)
	q.reward = _pay(km, 150 if st == plan.size() - 1 else 100)
	Stars.grade(q)
	return q


## Woher etwas kommt: der nächste Ort der ersten passenden Art, nie der Bauort selbst
func _source(kinds: Array, target: Dictionary, site: Vector3) -> Dictionary:
	for k: String in kinds + ["village", "clinic"]:
		var best := {}
		for p in w.places:
			if p.kind == k and p.id != target.id and (best.is_empty() or WorldGen.flat_dist(p.pos, site) < WorldGen.flat_dist(best.pos, site)):
				best = p
		if not best.is_empty():
			return best
	return w.places[0]


func _tow(from: Dictionary, name: String, dative: String, load: String, kg: float, limit: float) -> Dictionary:
	var s := _load(from, "Anhänger ankuppeln", "Anhänger mit %s %s ankuppeln" % [dative, WorldGen.in_yard(from)], {"name": name, "model": "", "trailer": load, "mass": kg, "limit": limit, "q": 1.0, "people": false})
	s["dur"] = 1.5
	s["hitch"] = true
	return s


## Zum Schluss feiern alle zusammen
func feast(p: Dictionary) -> Quest:
	var from := _source(["garage"], p, p.pos)
	var q := Quest.new()
	q.kind = "main"
	q.extra = "main"
	q.rep = 30
	q.level = 1
	q.place = int(from.id)
	q.title = "Das große Fest in %s" % p.name
	q.text = "Alles steht: Häuser, Brücken, Wege. Heute Abend feiern alle zusammen in %s. Bring die Ingenieurin mit, ohne sie fängt niemand an." % p.name
	q.steps = [
		_load(from, "Ingenieurin einsteigen lassen", "Ingenieurin %s abholen" % WorldGen.at(from), {"name": "Ingenieurin", "model": "", "mass": 75.0, "limit": 2.6, "q": 1.0, "people": true, "seed": 0, "role": "engineer"}),
		_drop(p, "Zum Fest aussteigen", "Zum Fest nach %s fahren" % p.name),
	]
	(q.steps[1]["do"] as Array).append(["feast", int(p.id)])
	q.reward = _pay(_km(from.pos, p.pos), 300)
	q.thanks = "Auf dich! Ohne dich gäbe es das alles nicht."
	Stars.grade(q)
	return q
