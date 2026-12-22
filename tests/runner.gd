extends Node
## Aufruf: godot --headless --fixed-fps 60 --path . res://tests/runner.tscn -- <drive|world|quests|game>

const LIMIT_S := 75.0        ## echte Sekunden, danach gilt der Test als hängend

var fails := 0


func check(ok: bool, text: String) -> void:
	print(("  OK    " if ok else "  FEHLER ") + text)
	if not ok:
		fails += 1


func _ready() -> void:
	Game.auto_test = true
	Game.test_save = true
	var a := OS.get_cmdline_user_args()
	var which := a[0] if a.size() > 0 else "all"
	print("== Test: ", which)
	var gd := load("res://tests/test_%s.gd" % which) as GDScript
	if gd == null or not gd.can_instantiate():
		print("== FEHLER: Testskript lädt nicht")
		get_tree().quit(2)
		return
	var s: Node = gd.new()
	s.set("runner", self)
	add_child(s)
	await s.call("run")
	print("== ", "BESTANDEN" if fails == 0 else "%d FEHLER" % fails)
	DirAccess.remove_absolute(Game.save_path())
	get_tree().quit(1 if fails > 0 else 0)


func _process(_dt: float) -> void:
	if Time.get_ticks_msec() > LIMIT_S * 1000.0:
		print("== ZEITLIMIT nach %d s" % LIMIT_S)
		DirAccess.remove_absolute(Game.save_path())
		get_tree().quit(2)
		set_process(false)
