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
##   photo  ruhig neben einer Wildherde halten                   herd, r
## step.do enthält Aktionen beim Abschluss: [["load", {...}], ["unload"], ["remove", id], ["say", text], ["timer", s]]

const FIELDS := ["kind", "title", "text", "place", "steps", "idx", "reward", "rep", "time_left", "late", "cargo", "entities", "thanks"]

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
		q.set(f, d[f])
	return q
