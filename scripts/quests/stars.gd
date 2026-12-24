class_name Stars
extends RefCounted
## Sterne für Aufträge: geschafft, gut behandelt, Bonusziel. Scheitern gibt es nicht.
##
## Bonusziele (quest.bonus): {k, v}
##   time    in v Sekunden fertig        car     höchstens v % Schaden am Auto
##   winch   ohne Winde                  load    Ladung oder Gäste mindestens zu v % zufrieden
##   quiet   niemanden aufscheuchen      follow  nie abhängen lassen

const LEVELS := ["", "leicht", "mittel", "schwer"]
const LEVEL := {"trailer": 2, "medicine": 2, "safari": 2, "animal": 2, "search": 2, "patrol": 3}
const MIDDLE := 5             ## ab so vielen Sternen gibt es mittlere Geländeaufträge
const HARD := 12
const EXPEDITION := 25
const PACE := 7.0             ## m/s Luftlinie, die ein zügiger, sauberer Fahrer schafft
const EXTRA := 0.10


static func total() -> int:
	if Game.quests == null:
		return 0
	var s := Game.quests.salts
	if not s.has("stars"):
		# Spielstände von früher: je erledigtem Auftrag ein Stern
		s["stars"] = Game.journal.filter(func(e: Dictionary) -> bool: return e.state != "aborted").size()
	return int(s.stars)


static func tier() -> int:
	var n := total()
	return 4 if n >= EXPEDITION else (3 if n >= HARD else (2 if n >= MIDDLE else 1))


## Schwierigkeit und Bonusziel eines neuen Auftrags
static func grade(q: Quest, variant_kind := "") -> void:
	if q.kind == "school":
		return
	if q.kind != "offroad":
		q.level = int(LEVEL.get(q.kind, 1))
	var types := q.steps.map(func(s: Dictionary) -> String: return s.t)
	var k := variant_kind
	if k == "":
		if "chase" in types:
			k = "follow"
		elif "shoot" in types or "calm" in types:
			k = "quiet"
		elif q.steps.any(func(s: Dictionary) -> bool: return s.t == "act" and (s.get("do", []) as Array).any(func(a: Array) -> bool: return a[0] == "timer")):
			k = "load"
		elif q.kind == "trailer":
			k = "car"
		elif q.kind == "delivery" and hash(q.title) % 2 == 0:
			k = "load"
		else:
			k = "time"
	match k:
		"time":
			q.bonus = {"k": k, "v": _time(q)}
		"car":
			q.bonus = {"k": k, "v": 4.0}
		"load":
			q.bonus = {"k": k, "v": 0.95}
		_:
			q.bonus = {"k": k}


static func _time(q: Quest) -> float:
	var sum := 40.0
	var at := Vector3.INF
	var pace := PACE * (float(Game.truck.spec.pace) if is_instance_valid(Game.truck) else 1.0)
	for s: Dictionary in q.steps:
		if s.t == "tour":
			for p: Vector3 in s.pts:
				sum += (WorldGen.flat_dist(at, p) if at != Vector3.INF else 0.0) / pace + 30.0
				at = p
			continue
		var p := at
		if s.has("real"):
			p = s.real
		elif s.has("ent"):
			for e: Dictionary in q.entities:
				if e.id == s.ent:
					p = e.pos
		elif s.has("pos"):
			p = s.pos
		if at != Vector3.INF:
			sum += WorldGen.flat_dist(at, p) / pace
		at = p
		sum += {"search": 60.0, "pull": 60.0, "herd": 120.0}.get(s.t, 12.0) as float
	return ceilf(sum / 10.0) * 10.0


## Läuft mit: Zeit, Schaden, Winde
static func watch(q: Quest, dt: float, together: bool) -> void:
	var t := Game.truck
	var r := q.run
	# Die Uhr startet nach dem Einladen; wer kombiniert, bekommt doppelt so viel Zeit
	if q.idx > 0 or (q.steps[0] as Dictionary).t != "act":
		r["t"] = float(r.get("t", 0.0)) + dt * (0.5 if together else 1.0)
	r["hurt"] = float(r.get("hurt", 0.0)) + maxf(float(r.get("c", t.condition)) - t.condition, 0.0)
	r["c"] = t.condition
	if t.winch.attached:
		r["winch"] = true


static func text(q: Quest) -> String:
	match q.bonus.get("k", ""):
		"time":
			return "in %s fertig werden" % clock(q.bonus.v)
		"car":
			return "höchstens %d %% Schaden am Auto" % int(q.bonus.v)
		"load":
			return "Ladung zu %d %% heil abliefern" % int(float(q.bonus.v) * 100.0) if not _people(q) else "Mitfahrer zu %d %% zufrieden halten" % int(float(q.bonus.v) * 100.0)
		"winch":
			return "ohne Winde schaffen"
		"quiet":
			return "niemanden aufscheuchen"
		"follow":
			return "dich nie abhängen lassen"
	return ""


static func clock(s: float) -> String:
	return "%d:%02d min" % [int(s) / 60, int(s) % 60]


static func _people(q: Quest) -> bool:
	for s: Dictionary in q.steps:
		for a: Array in s.get("do", []):
			if a[0] == "load":
				return a[1].get("people", false)
	return false


## Ist das Bonusziel noch zu schaffen?
static func still(q: Quest) -> bool:
	var r := q.run
	match q.bonus.get("k", ""):
		"time":
			return float(r.get("t", 0.0)) <= float(q.bonus.v)
		"car":
			return float(r.get("hurt", 0.0)) <= float(q.bonus.v)
		"load":
			return float(q.cargo.get("q", q.get_meta("q", 1.0))) >= float(q.bonus.v) - 0.0001
		"winch", "quiet", "follow":
			return not r.get(q.bonus.k, false)
	return false


## Kurz fürs HUD
static func note(q: Quest) -> String:
	if q.bonus.is_empty():
		return ""
	if not still(q):
		return "Bonusstern verpasst"
	if q.bonus.k == "time":
		return "Bonusstern: noch %s" % clock(float(q.bonus.v) - float(q.run.get("t", 0.0)))
	return "Bonusstern: " + text(q)


## Ergebnis: [[geschafft, Text], ...], leer für Übungen
static func result(q: Quest, quality: float) -> Array:
	if q.bonus.is_empty():
		return []
	var had := q.steps.any(func(s: Dictionary) -> bool: return (s.get("do", []) as Array).any(func(a: Array) -> bool: return a[0] == "unload"))
	var hurt := float(q.run.get("hurt", 0.0))
	return [
		[true, "Auftrag erledigt"],
		[quality >= 0.85 and hurt < 10.0 and not q.late, ("Alles gut angekommen" if had else "Auto geschont")],
		[still(q), "Bonus: " + text(q)],
	]
