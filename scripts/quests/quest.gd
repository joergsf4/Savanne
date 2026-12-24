class_name Quest
extends RefCounted
## Ein Auftrag als Datenobjekt: eine Liste von Schritten, die der QuestManager abarbeitet.
##
## Schritttypen (step.t):
##   act    hinfahren, anhalten, Taste drücken bzw. halten      pos|ent, r, prompt, dur
##   search Suchgebiet, bis das Ziel in Sichtweite ist           pos, area, r
##   pull   Objekt mit der Winde bewegen                         ent, road|dist
##   calm   sich einem Tier langsam nähern                       ent, r
##   herd   Herde zum Ziel treiben                               ent, pos, r
##   shoot  Gäste fotografieren, solange die Tiere ruhig bleiben  herd, r, tight, dur
##   skill  Fahrtechnik: Ort erreichen und Schalter richtig stellen  pos, r|far, mode, lock, hook, slow
##   tour   mehrere Punkte in freier Reihenfolge                  pts, done, r, dur, prompt
##   photo  wie act neben einer Wildherde (alte Spielstände)     herd, r
## step.do enthält Aktionen beim Abschluss: [["load", {...}], ["unload"], ["remove", id], ["say", text], ["timer", s]]

const FIELDS := ["kind", "title", "text", "place", "steps", "idx", "reward", "rep", "time_left", "late", "cargo", "entities", "thanks", "extra", "combo", "level", "bonus", "run", "twist"]

var kind := ""
var title := ""
var text := ""
var place := 0
var steps: Array = []
var idx := 0
var reward := 0
var rep := 5
var time_left := -1.0
var late := false
var cargo := {}
var entities: Array = []
var thanks := "Vielen Dank!"
var extra := ""                ## Herkunft: intro, night, project, mate (passt zum Ziel), board, radio, main
var level := 1                 ## 1 leicht, 2 mittel, 3 schwer
var bonus := {}                ## Bonusziel, siehe stars.gd
var run := {}                  ## was bisher geschah: Zeit, Schaden, Winde
var twist := {}                ## Wendung unterwegs, siehe twists.gd
var combo := false             ## war zusammen mit einem anderen Auftrag unterwegs

# Nur zur Laufzeit
var nodes: Dictionary = {}     ## Objekte dieses Auftrags
var hold := 0.0
var stress := 0.0
var grace := 0.0               ## Schonzeit beim Anschleichen
var upset := 0.0               ## so lange sind die Tiere noch unruhig
var prompt := ""
var action := ""
var mark: Node3D               ## Ring und Pfeil am Ziel
var mark_key := ""
var arrow: MeshInstance3D


## Platzhalter wie {locks} durch die Taste des aktuellen Geräts ersetzen
static func say(t: String) -> String:
	if not "{" in t:
		return t
	for a: String in ["drive_mode", "locks", "winch", "reel_in", "reel_out", "handbrake", "interact"]:
		t = t.replace("{%s}" % a, Game.glyph(a))
	# Auf dem Handy heißt der Knopf wie das Gerät, einmal nennen genügt
	return t.replace("Winde [Winde]", "[Winde]").replace("  ", " ").replace(" ,", ",").replace(" .", ".").strip_edges()


func step() -> Dictionary:
	return steps[idx] if idx < steps.size() else {}


func to_dict() -> Dictionary:
	var d := {}
	for f: String in FIELDS:
		d[f] = get(f)
	return d.duplicate(true)


static func from_dict(d: Dictionary) -> Quest:
	var q := Quest.new()
	for f: String in FIELDS:
		if d.has(f):
			q.set(f, d[f])
	return q


## Was der Auftrag im Auto belegt: seat, bed, hitch; work = Arbeit vor Ort.
## Die Jagd mit den Wildhütern verträgt nichts daneben.
func slots() -> Array[String]:
	var out: Array[String] = []
	var loads: Array = [] if cargo.is_empty() else [cargo]
	for s: Dictionary in steps:
		if s.t in ["pull", "herd", "tour"] and not "work" in out:
			out.append("work")
		for a: Array in s.get("do", []):
			if a[0] == "load":
				loads.append(a[1])
	for c: Dictionary in loads:
		if c.has("crew"):
			return ["seat", "bed", "hitch", "work"]
		var k := "hitch" if c.has("trailer") else ("seat" if c.get("people", false) and c.get("model", "") != "antelope" else "bed")
		if not k in out:
			out.append(k)
	# Durch Morast und über Steilhänge nie mit Anhänger
	if kind in ["offroad", "school"] and not "hitch" in out:
		out.append("hitch")
	return out


## Was der Auftrag höchstens zugleich verlangt: Personen, Gewicht, Technik
func demand() -> Dictionary:
	var d := {"people": 0, "kg": 0.0, "hitch": false, "crew": false, "animal": false, "winch": false, "mode": 0, "lock": 0}
	var loads: Array = [] if cargo.is_empty() else [cargo]
	for s: Dictionary in steps:
		if s.t == "pull" or s.get("hook", false) or s.get("tow", false):
			d.winch = true
		d.mode = maxi(d.mode, int(s.get("mode", 0)))
		d.lock = maxi(d.lock, int(s.get("lock", 0)))
		for a: Array in s.get("do", []):
			if a[0] == "load":
				loads.append(a[1])
	for c: Dictionary in loads:
		if c.has("crew"):
			d.crew = true
		elif c.has("trailer"):
			d.hitch = true
		elif c.get("model", "") == "antelope":
			d.animal = true
			d.kg = maxf(d.kg, float(c.mass))
		elif c.get("people", false):
			d.people = maxi(d.people, maxi((c.get("guests", []) as Array).size(), 1))
		else:
			d.kg = maxf(d.kg, float(c.mass))
	return d


## Stichworte, mit denen ein Fahrzeug als passend gilt (Garage: best)
func tags() -> Array[String]:
	var out: Array[String] = [kind]
	var d := demand()
	if kind == "project":
		out.append("trailer" if d.hitch else "delivery")
	if kind == "main":
		out.append("trailer" if d.hitch else "passenger")
	if kind in ["delivery", "breakdown"] and d.kg <= 100.0:
		out.append("light")
	if d.winch:
		out.append("winch")
	return out
