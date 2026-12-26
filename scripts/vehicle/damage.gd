class_name Damage
extends RefCounted
## Schäden eines Fahrzeugs: was wo getroffen wurde und wie es sich beim Fahren auswirkt.
## Kennt keine Grafik; bodywork.gd macht daraus Beulen. Der Gesamtzustand (0 bis 100) bleibt im Truck.

signal broke(what: String, text: String)     ## engine, cooler, steering, tyre, lamp

const DENTS := 24
const PATCHED := 0.3           ## so weit hilft Flicken am Wegesrand
const NOTICE := 0.45           ## ab hier merkt der Fahrer den Schaden
const CORNER := ["vorn links", "vorn rechts", "hinten links", "hinten rechts"]
const PARTS := ["engine", "cooler", "steering"]

var part := {"engine": 0.0, "cooler": 0.0, "steering": 0.0}
var strut: Array[float] = [0.0, 0.0, 0.0, 0.0]
var tyre: Array[float] = [0.0, 0.0, 0.0, 0.0]        ## 1 = platt
var lamp: Array[bool] = [false, false, false, false]  ## kaputt: vorn links, rechts, hinten links, rechts
var veer := 1.0                ## Seite, zu der die Lenkung zieht
var dents: Array[Dictionary] = []                     ## {p, d, depth, r}
var glass: Dictionary = {}     ## Scheibe -> 1 gesprungen, 2 weg
var loose: Dictionary = {}     ## Teil -> 1 hängt, 2 ab
var rev := 0                   ## zählt jede sichtbare Änderung
var bike := false


func setup(is_bike: bool) -> void:
	bike = is_bike


func empty() -> bool:
	return dents.is_empty() and glass.is_empty() and loose.is_empty() and not true in lamp and part.values().max() <= 0.0 and strut.max() <= 0.0 and tyre.max() <= 0.0


func clear() -> void:
	if empty():
		return
	for k: String in part:
		part[k] = 0.0
	strut.fill(0.0)
	tyre.fill(0.0)
	lamp.fill(false)
	dents.clear()
	glass.clear()
	loose.clear()
	rev += 1


## Ein Aufprall. p = Stelle am Wagen, d = Richtung, in die sie gedrückt wird, loss = Verlust am Zustand in Punkten.
## spec liefert Achsen und Lampen.
func hit(p: Vector3, d: Vector3, loss: float, spec: Dictionary) -> void:
	if loss < 0.4:
		return
	var s := clampf(loss / 30.0, 0.0, 1.0)
	_dent(p, d, s)
	var was := _state()
	if d.z > 0.5:
		part.engine += s * 0.45
		part.cooler += s * 0.65
		part.steering += s * 0.35
	elif d.y < -0.6 and p.y > 0.7:
		part.engine += s * 0.25
	var track := float(spec.track)
	for i in 4:
		var at := Vector3(track * (-1.0 if i % 2 == 0 else 1.0), 0, spec.axles[i / 2])
		var near := 1.0 - smoothstep(0.55, 1.25, Vector2(at.x - p.x, at.z - p.z).length())
		strut[i] = minf(strut[i] + s * 0.7 * near, 1.0)
		_wear_tyre(i, s * 0.9 * near)
		if i < 2:
			part.steering += s * 0.4 * near
	for k: String in part:
		part[k] = minf(part[k], 1.0)
	if float(part.steering) > 0.0 and absf(p.x) > 0.1:
		veer = signf(p.x)
	# Lampen gehen kaputt, wenn es in ihrer Nähe kracht
	if loss > 4.0:
		var l: Vector3 = spec.lamps
		for i in 4:
			var front := i < 2
			if (d.z > 0.5) != front or not front and d.z > -0.5:
				continue
			var x := absf(l.x) * (-1.0 if i % 2 == 0 else 1.0)
			if absf(x - p.x) < 0.42 + 0.35 * s:
				lamp[i] = true
	_tell(was)


## Die Feder schlägt durch: loss wie oben, aber nur an diesem Rad
func jolt(i: int, loss: float) -> void:
	var was := _state()
	strut[i] = minf(strut[i] + loss * 0.035, 1.0)
	_wear_tyre(i, loss * 0.030)
	if i < 2:
		part.steering = minf(float(part.steering) + loss * 0.010, 1.0)
	_tell(was)


## Höchstens ein Reifen ist platt, das Motorrad verliert nie Luft
func _wear_tyre(i: int, v: float) -> void:
	var most := 0.95 if bike or tyre.max() >= 1.0 and tyre[i] < 1.0 else 1.0
	tyre[i] = minf(tyre[i] + v, most)


func _dent(p: Vector3, d: Vector3, s: float) -> void:
	var depth := lerpf(0.02, 0.30, sqrt(s))
	var r := lerpf(0.28, 0.75, sqrt(s))
	for q in dents:
		if (q.p as Vector3).distance_to(p) < 0.16 and (q.d as Vector3).dot(d) > 0.8:
			q.depth = minf(Vector2(q.depth, depth).length(), 0.34)
			q.r = maxf(q.r, r)
			rev += 1
			return
	if dents.size() >= DENTS:
		dents.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth > b.depth)
		dents.pop_back()
	dents.append({"p": p, "d": d, "depth": depth, "r": r})
	rev += 1


func crack(pane: int, hard: bool) -> bool:
	var v := 2 if hard else mini(int(glass.get(pane, 0)) + 1, 2)
	if v == int(glass.get(pane, 0)):
		return false
	glass[pane] = v
	rev += 1
	return true


## Ein Anbauteil löst sich, beim nächsten Schlag fällt es ab. Gibt den neuen Stand zurück, 0 = nichts passiert.
func loosen(n: String) -> int:
	if int(loose.get(n, 0)) >= 2:
		return 0
	loose[n] = int(loose.get(n, 0)) + 1
	rev += 1
	return loose[n]


# --- Wirkung beim Fahren -----------------------------------------------------

## Motorleistung; heat = wie heiß der Motor gerade ist
func power(heat: float) -> float:
	return maxf((1.0 - 0.45 * float(part.engine)) * (1.0 - 0.25 * heat), 0.5)


## So weit zieht die Lenkung zur Seite
func pull() -> float:
	return 0.0 if bike else deg_to_rad(3.0) * veer * smoothstep(0.1, 1.0, float(part.steering))


func turn_rate() -> float:
	return 1.0 - 0.35 * float(part.steering) * (0.0 if bike else 1.0)


func damping(i: int) -> float:
	return 1.0 - 0.45 * strut[i] * (0.4 if bike else 1.0)


## So viel tiefer hängt diese Ecke (m)
func sag(i: int) -> float:
	return 0.0 if bike else 0.05 * strut[i]


func flat(i: int) -> bool:
	return tyre[i] >= 1.0


# --- Reparieren --------------------------------------------------------------

## Lohnt sich Flicken?
func patchable() -> bool:
	return tyre.max() >= 1.0 or strut.max() > NOTICE or PARTS.any(func(k: String) -> bool: return part[k] > NOTICE)


## Am Wegesrand: Reifen dicht, der Rest so weit, dass man gut weiterkommt
func patch() -> void:
	for i in 4:
		tyre[i] = 0.0
		strut[i] = minf(strut[i], PATCHED)
	for k: String in part:
		part[k] = minf(part[k], PATCHED)


## Werkstatt: k = Anteil des Schadens, der bezahlt ist. Erst die Technik, dann das Blech.
func mend(k: float) -> void:
	if k >= 0.995:
		clear()
		return
	var tech := 1.0 - minf(k * 2.0, 1.0)
	for i in 4:
		tyre[i] = 0.0 if tech < 0.75 else tyre[i]
		strut[i] *= tech
	for n: String in part:
		part[n] *= tech
	if k > 0.25:
		lamp.fill(false)
	var body := maxf(k * 2.0 - 1.0, 0.0)
	if body > 0.0:
		glass.clear()
		loose.clear()
		dents.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth > b.depth)
		dents = dents.slice(ceili(dents.size() * body))
	rev += 1


# --- Anzeige, Speichern ------------------------------------------------------

func _state() -> Dictionary:
	return {"part": part.duplicate(), "flat": tyre.map(func(v: float) -> bool: return v >= 1.0), "lamp": lamp.duplicate(), "strut": strut.duplicate()}


func _tell(was: Dictionary) -> void:
	for q: Array in [["engine", "Der Motor hat etwas abbekommen"], ["cooler", "Der Kühler leckt"], ["steering", "Die Lenkung ist verzogen" if not bike else "Der Lenker ist verbogen"]]:
		if float(was.part[q[0]]) <= NOTICE and float(part[q[0]]) > NOTICE:
			broke.emit(q[0], q[1])
	for i in 4:
		if flat(i) and not was.flat[i]:
			broke.emit("tyre", "Reifen %s platt" % CORNER[i])
		if lamp[i] and not was.lamp[i]:
			rev += 1
			broke.emit("lamp", "" if bike else "%s %s kaputt" % ["Scheinwerfer" if i < 2 else "Rücklicht", "links" if i % 2 == 0 else "rechts"])


## Was kaputt ist, in Worten für Werkstatt und Tagebuch
func list() -> Array[String]:
	var o: Array[String] = []
	for q: Array in [["engine", "Motor"], ["cooler", "Kühler"], ["steering", "Lenkung"]]:
		if float(part[q[0]]) > 0.15:
			o.append(q[1])
	if strut.max() > 0.15:
		o.append("Federung")
	if tyre.max() >= 1.0:
		o.append("Reifen")
	if true in lamp:
		o.append("Licht")
	if not glass.is_empty():
		o.append("Scheiben")
	if not loose.is_empty():
		o.append("Anbauteile")
	if not dents.is_empty():
		o.append("Blech")
	return o


func to_dict() -> Dictionary:
	return {} if empty() else {"part": part.duplicate(), "strut": strut.duplicate(), "tyre": tyre.duplicate(), "lamp": lamp.duplicate(), "veer": veer, "dents": dents.duplicate(true), "glass": glass.duplicate(), "loose": loose.duplicate()}


## Spielstände von früher kennen nur den Zustand: Daraus wird Verschleiß ohne Beulen
func from_dict(d: Variant, condition: float) -> void:
	clear()
	if d is Dictionary:
		var s: Dictionary = d
		for k: String in part:
			part[k] = float((s.get("part", {}) as Dictionary).get(k, 0.0))
		for i in 4:
			strut[i] = float((s.get("strut", strut) as Array)[i])
			tyre[i] = float((s.get("tyre", tyre) as Array)[i])
			lamp[i] = bool((s.get("lamp", lamp) as Array)[i])
		veer = float(s.get("veer", 1.0))
		dents.assign((s.get("dents", []) as Array).duplicate(true))
		glass = (s.get("glass", {}) as Dictionary).duplicate()
		loose = (s.get("loose", {}) as Dictionary).duplicate()
	else:
		var k := clampf((100.0 - condition) / 100.0, 0.0, 1.0)
		part.engine = 0.6 * k
		part.cooler = 0.5 * k
		part.steering = 0.4 * k
		strut.fill(0.4 * k)
	rev += 1
