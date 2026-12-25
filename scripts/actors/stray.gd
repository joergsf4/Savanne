class_name Stray
extends Node3D
## Entlaufene Ziege: grast, bis man leise herankommt, und trabt dann von selbst nach Hause.

const PACE := 2.6

var home := Vector3.INF        ## Ziel, sobald sie heimläuft
var _goat := Models.animal("goat")
var _v := 0.0
var _bleat := 3.0


func setup(sd: int) -> void:
	add_child(_goat)
	_goat.set_seed(sd)


func go_home(p: Vector3) -> void:
	home = p
	Game.sfx_at("goat", global_position, 2.0, 60.0)


func walking() -> bool:
	return home != Vector3.INF


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var t := Game.truck
	var focus := Vector3.INF
	if is_instance_valid(t) and global_position.distance_to(t.global_position) < 40.0:
		focus = t.global_position + Vector3(0, 0.8, 0)
		_bleat -= dt
		if _bleat < 0.0:
			_bleat = randf_range(5.0, 11.0)
			Game.sfx_at("goat", global_position, 0.0, 60.0)
	if walking():
		var d := (home - global_position) * Vector3(1, 0, 1)
		if d.length() < 1.6:
			home = Vector3.INF
		else:
			_v = move_toward(_v, minf(PACE, d.length()), dt * 3.0)
			var q := global_position + d.normalized() * _v * dt
			# Um den Wagen herum statt hindurch
			var h := Boarding.hull()
			var at := Vector2(q.x, q.z)
			var n := at - Geometry2D.get_closest_point_to_segment(at, h[0], h[1])
			var r := float(h[2]) + 0.45
			if n.length() < r and n.length() > 0.01:
				var out := n.normalized()
				var along := out.orthogonal()
				if along.dot(Vector2(d.x, d.z)) < 0.0:
					along = -along
				at += out * (r - n.length()) + along * _v * dt
			rotation.y = lerp_angle(rotation.y, atan2(-(at.x - global_position.x), -(at.y - global_position.z)), minf(dt * 6.0, 1.0))
			global_position = Vector3(at.x, 0, at.y)
	if not walking():
		_v = move_toward(_v, 0.0, dt * 5.0)
	global_position = Game.world.ground(global_position.x, global_position.z)
	_goat.tick(dt, _v, focus if not walking() else Vector3.INF)
