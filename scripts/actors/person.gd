class_name Person
extends Node3D
## Einzelne Figur mit einfachem Verhalten: steht, winkt dem Geländewagen, geht zu einem Punkt.

var always_wave := false
var hands_up := false
var grim := false             ## winkt niemandem
var figure := Figure.new()
var _goal := Vector3.INF


func setup(sd: int, role := "") -> void:
	grim = role == "poacher"
	figure.setup(sd, role)
	add_child(figure)


## Geht zu Fuß dorthin.
func walk_to(p: Vector3) -> void:
	_goal = p


func _process(dt: float) -> void:
	var v := 0.0
	if _goal != Vector3.INF:
		var d := _goal - global_position
		d.y = 0.0
		if d.length() < 0.3:
			_goal = Vector3.INF
		else:
			v = 1.9
			var q := global_position + d.normalized() * minf(v * dt, d.length())
			global_position = Game.world.ground(q.x, q.z)
			rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(dt * 6.0, 1.0))
	var tr := Game.truck
	var near := false
	var focus := Vector3.INF
	if tr != null and is_instance_valid(tr):
		var d := tr.global_position.distance_to(global_position)
		near = always_wave and d < 140.0 or d < 20.0 and tr.speed_kmh() < 30.0
		if d < 26.0:
			focus = tr.global_position + Vector3(0, 0.7, 0)
	figure.act = "surrender" if hands_up else ("wave" if near and not grim and v == 0.0 else "idle")
	figure.tick(minf(dt, 0.1), v, focus)
