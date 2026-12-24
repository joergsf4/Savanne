class_name Campaign
extends RefCounted
## Die Hauptgeschichte „Aufbau“: in jedem Ort ein fehlendes Gebäude, dazu zwei Brücken, verteilt auf Kapitel.
## Hier steht nur, was gebaut wird und wie weit es ist. Der Stand liegt im Spielstand unter salts["build"]:
##   Projekt-ID -> [fertige Schritte, noch nötige andere Aufträge], "chap" angesagtes Kapitel, "call" Funkruf, "end" gefeiert

const REST := 2               ## andere Aufträge zwischen zwei Bauschritten
const OPEN := 3               ## höchstens so viele Projekte zugleich
const TITLES := ["", "Aufbruch", "Ans andere Ufer", "Versorgung", "Zusammen"]
const INTRO := ["", "Werkstatt, Klinik und das erste Dorf brauchen dich.", "Eine Brücke erspart allen den Umweg zur Furt.", "Jetzt kommen Rangerstation, Raststätte und die abgelegenen Dörfer dran.", "Die zweite Brücke und die letzten Bauten. Dann wird gefeiert."]
const VILLAGE: Array[String] = ["school", "market", "brick", "mill", "radio", "solar", "hall"]
const STEPS := {"site": ["Ingenieurin hinbringen", "Baulager bringen", "Bauarbeiter bringen", "%s bringen"],
	"bridge": ["Ingenieurin hinbringen", "Beide Ufer vermessen", "Baulager bringen", "Bauarbeiter bringen", "Minibagger bringen", "Stahlträger bringen", "Bohlen bringen und einweihen"]}

## Name, mit Artikel (wer? wen?), Material [Name, Anhänger, Masse, Schwelle, Herkunft], Nutzen, Dank
const KINDS := {
	"shed": {"name": "Prüfhalle", "who": "die Prüfhalle", "what": ["Hebebühne", "steel", 760.0, 4.2, "fuel"], "perk": "Reparaturen kosten überall nur noch die Hälfte", "thanks": "Die Hebebühne läuft. Ab jetzt sehen wir jeden Wagen auch von unten."},
	"op": {"name": "OP-Trakt", "who": "der OP-Trakt", "what": ["Betonmischer", "mixer", 700.0, 4.4, "garage"], "perk": "Medizinische Aufträge haben 25 % mehr Zeit", "thanks": "Endlich operieren wir hier, statt stundenlang zu fahren."},
	"orphan": {"name": "Tierwaisenhaus", "who": "das Tierwaisenhaus", "what": ["Zaunholz", "planks", 620.0, 4.6, "garage"], "perk": "Tierrettung und Wildhüter zahlen 15 % mehr", "thanks": "Die ersten Waisen sind schon eingezogen und haben Hunger."},
	"rest": {"name": "Raststätte", "who": "die Raststätte", "what": ["Solarmodule", "panels", 420.0, 3.2, "garage"], "perk": "Diesel kostet hier 30 % weniger", "thanks": "Schatten, Kaffee und Strom vom Dach. Komm vorbei, wann du magst."},
	"school": {"name": "Schule", "who": "die Schule", "what": ["Ziegel", "bricks", 850.0, 4.0, "garage"], "perk": "Fahrgäste zahlen 15 % mehr", "thanks": "Die Schulglocke läutet zum ersten Mal!"},
	"market": {"name": "Markthalle", "who": "die Markthalle", "what": ["Dachholz", "planks", 620.0, 4.6, "ranger"], "perk": "Lieferungen bringen 15 % mehr", "thanks": "Unter dem neuen Dach handelt heute die ganze Gegend."},
	"brick": {"name": "Ziegelei", "who": "die Ziegelei", "what": ["Betonmischer", "mixer", 700.0, 4.4, "garage"], "perk": "Zwischen zwei Bauschritten genügt ein anderer Auftrag", "thanks": "Der Ofen brennt. Ziegel haben wir jetzt genug für alle Baustellen."},
	"mill": {"name": "Getreidemühle", "who": "die Getreidemühle", "what": ["Mühlstein", "millstone", 900.0, 4.0, "garage"], "perk": "Anhänger-Aufträge bringen 15 % mehr", "thanks": "Der Wind mahlt, wir backen. Das erste Brot ist für dich."},
	"radio": {"name": "Funkhaus", "who": "das Funkhaus", "what": ["Mastteile", "steel", 760.0, 4.2, "garage"], "perk": "Suchgebiete sind um ein Drittel kleiner", "thanks": "Hier ist Radio Savanne! Wer etwas sieht, meldet es jetzt sofort."},
	"solar": {"name": "Solarwerk", "who": "das Solarwerk", "what": ["Solarmodule", "panels", 420.0, 3.2, "fuel"], "perk": "Notrufe und Vermisstensuchen bringen 15 % mehr", "thanks": "Heute Abend bleibt es im Dorf zum ersten Mal hell."},
	"hall": {"name": "Gemeindehaus", "who": "das Gemeindehaus", "what": ["Dachstuhl", "planks", 620.0, 4.6, "ranger"], "perk": "Kombinierte Aufträge bringen 25 statt 15 % mehr", "thanks": "Unter diesem Dach haben alle Platz. Und du immer einen Stuhl."},
	"bridge": {"name": "Brücke", "who": "die Brücke", "perk": "Der Weg über den Fluss ist frei, ganz ohne Furt", "thanks": "Trockenen Fußes ans andere Ufer! Das werden wir nie vergessen."},
}

var projects: Array[Dictionary] = []     ## {id, kind, name, chapter, steps, place oder bridge}
var data := {}


func _init(w: WorldGen) -> void:
	var home: Vector3 = w.places[0].pos
	var by := {}
	for p in w.places:
		(by.get_or_add(p.kind, []) as Array).append(p)
	for k: String in by:
		(by[k] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return WorldGen.flat_dist(a.pos, home) < WorldGen.flat_dist(b.pos, home))
	var v: Array = by.get("village", [])
	var fuel: Array = by.get("fuel", [])
	_site(1, "shed", w.places[0])
	_site(1, "op", (by.get("clinic", [{}]) as Array)[0])
	_site(1, "", v[0] if v.size() > 0 else {}, 0)
	_bridge(2, w, 0)
	for i: int in [1, 2]:
		_site(2, "", v[i] if v.size() > i else {}, i)
	_site(3, "orphan", (by.get("ranger", [{}]) as Array)[0])
	for i: int in [3, 4]:
		_site(3, "", v[i] if v.size() > i else {}, i)
	_site(3, "rest", fuel[0] if fuel.size() > 0 else {})
	_bridge(4, w, 1)
	for i in range(5, v.size()):
		_site(4, "", v[i], i)
	for i in range(1, fuel.size()):
		_site(4, "rest", fuel[i])


func _site(chapter: int, kind: String, p: Dictionary, n := 0) -> void:
	if p.is_empty():
		return
	if kind == "":
		kind = VILLAGE[n % VILLAGE.size()]
	projects.append({"id": "p%d" % p.id, "kind": kind, "name": str(KINDS[kind].name) + (" in " + str(p.name) if p.kind == "village" else " " + str(p.name).trim_prefix("Tankstelle ") if p.kind == "fuel" else ""), "chapter": chapter, "steps": 4, "place": int(p.id)})


func _bridge(chapter: int, w: WorldGen, i: int) -> void:
	if i < w.bridges.size():
		projects.append({"id": "b%d" % i, "kind": "bridge", "name": str(w.bridges[i].name), "chapter": chapter, "steps": 7, "bridge": i})


# --- Stand --------------------------------------------------------------------

func stage(p: Dictionary) -> int:
	return clampi(int((data.get(p.id, [0, 0]) as Array)[0]), 0, int(p.steps))


## So viele andere Aufträge fehlen noch bis zum nächsten Schritt
func wait(p: Dictionary) -> int:
	return int((data.get(p.id, [0, 0]) as Array)[1])


func done(p: Dictionary) -> bool:
	return stage(p) >= int(p.steps)


## Das nächste Kapitel beginnt, sobald höchstens ein Projekt offen ist; eine Brücke muss stehen
func chapter() -> int:
	for c in range(1, TITLES.size()):
		var left := projects.filter(func(p: Dictionary) -> bool: return int(p.chapter) <= c and not done(p))
		if left.size() > 1 or left.any(func(p: Dictionary) -> bool: return p.kind == "bridge"):
			return c
	return TITLES.size() - 1


func open() -> Array[Dictionary]:
	var c := chapter()
	var l := projects.filter(func(p: Dictionary) -> bool: return int(p.chapter) <= c and not done(p))
	# Was begonnen ist, behält seinen Platz
	var out: Array[Dictionary] = []
	for begun: bool in [true, false]:
		for p: Dictionary in l:
			if (stage(p) > 0) == begun and out.size() < OPEN:
				out.append(p)
	return out


func ready() -> Array[Dictionary]:
	return open().filter(func(p: Dictionary) -> bool: return wait(p) <= 0)


func built() -> Array[Dictionary]:
	return projects.filter(done)


func finished() -> bool:
	return built().size() == projects.size()


func rest() -> int:
	return 1 if perk("brick") else REST


func perk(kind: String, place := -1) -> bool:
	return projects.any(func(p: Dictionary) -> bool: return p.kind == kind and done(p) and (place < 0 or int(p.get("place", -1)) == place))


func find(id: String) -> Dictionary:
	for p in projects:
		if p.id == id:
			return p
	return {}


func at_place(place: int) -> Dictionary:
	for p in projects:
		if int(p.get("place", -1)) == place:
			return p
	return {}


func step_name(p: Dictionary, i: int) -> String:
	var s: String = (STEPS["bridge" if p.kind == "bridge" else "site"] as Array)[i]
	return s % str((KINDS[p.kind].what as Array)[0]) if "%s" in s else s


## Ein Bauschritt ist geschafft
func advance(id: String, st: int) -> void:
	var p := find(id)
	if p.is_empty() or st <= stage(p):
		return
	data[id] = [st, 0 if st >= int(p.steps) else rest()]


## Ein anderer Auftrag ist erledigt: zählt für alle ruhenden Baustellen. Liefert, was jetzt weitergeht.
func count() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in projects:
		if wait(p) > 0:
			data[p.id] = [stage(p), wait(p) - 1]
			if wait(p) == 0:
				out.append(p)
	return out


## Kurz und knapp, wie es um ein Projekt steht
func state(p: Dictionary) -> String:
	if done(p):
		return "Fertig. %s." % KINDS[p.kind].perk
	var n := wait(p)
	if n > 0:
		return "Die Arbeit läuft. Weiter geht es nach %s." % ("einem anderen Auftrag" if n == 1 else "%d anderen Aufträgen" % n)
	return "Als Nächstes: %s." % step_name(p, stage(p))


## Zuschlag auf den Lohn durch fertige Bauten, 0 wenn keiner
func bonus(q: Quest) -> float:
	match q.kind:
		"passenger":
			return 0.15 if perk("school") else 0.0
		"delivery":
			return 0.15 if perk("market") else 0.0
		"trailer":
			return 0.15 if perk("mill") else 0.0
		"animal", "patrol":
			return 0.15 if perk("orphan") else 0.0
		"search":
			return 0.15 if perk("solar") else 0.0
	return 0.15 if q.extra == "radio" and perk("solar") else 0.0
