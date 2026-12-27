class_name Coach
extends Node
## Beifahrer für die Technik: nennt beim Feststecken Ursache und nächsten Schritt und warnt
## beim ersten Mal vor einer Schlüsselstelle. Abschaltbar in den Optionen.

var truck: Truck
var world: WorldGen
var hud: Hud
var last := ""                 ## zuletzt gegebener Tipp, auch für Tests
var _stuck := 0.0
var _quiet := 0.0
var _road := 0.0
var _look := 0.0


## Was jetzt hilft, "" wenn der Wagen nicht an der Technik scheitert
static func advice(t: Truck) -> String:
	if t.fuel <= 0.0 or t.flipped_t > 0.5:
		return ""
	var d := t.dt_train
	var where: String = {"mud": "im Morast", "sand": "im Tiefsand", "hill": "am Steilhang"}.get(t.trial, "")
	var gas := maxf(t.in_gas, t.in_brake)
	if t.winch.attached and t.winch.target_body != null:
		return ""                  # Bergung: Hinweise dazu gibt der Auftrag, Gas hilft hier nicht
	if t.winch.attached:
		return "Seil einziehen {reel_in} und ein wenig Gas dazu"
	if not t.has_winch():
		if gas > 0.75 and t.avg_slip > 1.5:
			return "Weniger Gas! Durchdrehende Räder graben sich nur tiefer ein"
		return "Festgefahren %s. " % where + "Hier hilft Schieben {interact}, mit Bremse rückwärts" if where != "" else "Der Wagen kommt nicht vom Fleck. Schieben {interact}, mit Bremse rückwärts"
	if d.mode != Drivetrain.Mode.L4:
		return ("Festgefahren %s. " % where if where != "" else "Der Wagen kommt nicht vom Fleck. ") + "Untersetzung 4L einlegen {drive_mode}"
	if int(t.spec.locks) == 0:
		return ""
	var need := 1 if t.trial == "sand" else 2
	if d.lock < need:
		return "Einzelne Räder drehen durch. Sperren schließen {locks}" + (", beide" if need == 2 else "")
	if gas > 0.75 and t.avg_slip > 1.0:
		return "Weniger Gas! Durchdrehende Räder graben sich nur tiefer ein"
	if t.trial == "hill":
		return "Zurückrollen, gerade ansetzen und mit halbem Gas hinauf. Sonst hilft die Winde {winch}"
	return "Winde an einen Baum oder rot-weißen Pfosten hängen {winch}, oder rückwärts in der eigenen Spur heraus"


## Der Wagen zieht sich selbst zur Last statt umgekehrt: [warum, was dagegen hilft]
static func slip_advice(t: Truck, load: Vector3) -> Array[String]:
	var here := t.global_position
	var far := maxf(WorldGen.flat_dist(here, load), 1.0)
	var fall := (here.y - load.y) / far
	var why := "Die Reifen halten hier nicht"
	var fix := "von einer anderen Seite ziehen"
	if t.trial == "mud" or t.world.surface_at(here.x, here.z) in [WorldGen.Surf.MUD, WorldGen.Surf.WATER]:
		why = "Schlamm gibt keinen Halt"
		fix = "20 m entfernt auf trockenem Boden neu ansetzen"
	elif fall > 0.07:
		why = "Die Last zieht dich bergab"
		fix = "von einer flacheren Seite ziehen"
	elif t.world.surface_at(here.x, here.z) == WorldGen.Surf.SAND:
		why = "Sand gibt wenig Halt"
		fix = "von Gras, Erde oder Piste aus ziehen"
	return ["Du rutschst! %s" % why, "%s. Haken lösen {winch} und %s" % [why, fix]]


func _process(dt: float) -> void:
	if not Game.playing or not is_instance_valid(truck) or not bool(Game.settings.get("tips", true)) or get_tree().paused:
		return
	_quiet -= dt
	watch(dt)


func watch(dt: float) -> void:
	var push := maxf(truck.in_gas, truck.in_brake if truck.dt_train.gear < 0 else 0.0)
	_stuck = _stuck + dt if push > 0.3 and truck.speed_kmh() < 2.5 and truck.in_hand < 0.5 else maxf(_stuck - dt * 2.0, 0.0)
	if _stuck > 1.8:
		var a := advice(truck)
		if a != "" and (_quiet <= 0.0 or a != last and _quiet < 9.0):
			_say(a, 12.0)
			_stuck = 0.6
		return
	# Verspannter Antrieb auf festem Boden
	var firm := truck.trial == "" and truck.speed_kmh() > 25.0 and world.road_dist(truck.global_position.x, truck.global_position.z) < 3.0
	_road = _road + dt if firm and (truck.dt_train.lock > 0 or truck.dt_train.mode == Drivetrain.Mode.L4) else 0.0
	if _road > 3.0 and _quiet <= 0.0:
		_road = -120.0
		_say("Auf der Piste Sperren öffnen {locks}, sonst lenkt der Wagen schwer" if truck.dt_train.lock > 0 else "Auf der Piste reicht 4H {drive_mode}, das spart Diesel", 8.0)
		return
	_look -= dt
	if _look > 0.0:
		return
	_look = 0.4
	var t := Trials.nearest(world, truck.global_position, 48.0)
	if t.is_empty() or Game.quests == null or WorldGen.flat_dist(t.pos, truck.global_position) > float(t.r) + 22.0:
		return
	var seen: Dictionary = Game.quests.salts.get_or_add("tips", {})
	if seen.has(t.kind) or _quiet > 0.0:
		return
	seen[t.kind] = true
	if not truck.has_winch():
		_say("%s voraus! Besser außen herum. Steckst du fest, hilft nur Schieben" % Trials.NAMES[t.kind], 8.0)
		return
	_say({"mud": "Morast voraus! Außen herum, oder 4L, beide Sperren und wenig Gas",
		"sand": "Tiefsand voraus! 4L und Mittelsperre, dann ruhig durchziehen",
		"hill": "Steilhang voraus! 4L, beide Sperren und mit halbem Gas gerade hinauf"}[t.kind], 8.0)


func _say(t: String, quiet: float) -> void:
	last = t
	_quiet = quiet
	if hud != null:
		hud.tip(Quest.say(t))
