extends Node
## Lädt alle Skripte, damit Parserfehler sichtbar werden.

var runner: Node


func run() -> void:
	_dir("res://scripts")
	_dir("res://tests")


func _dir(p: String) -> void:
	for f in DirAccess.get_files_at(p):
		if f.ends_with(".gd"):
			var s := load(p + "/" + f) as GDScript
			runner.check(s != null and s.can_instantiate(), f)
	for d in DirAccess.get_directories_at(p):
		_dir(p + "/" + d)
