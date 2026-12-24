class_name Mired
extends RigidBody3D
## Steckt im Schlamm: hält mit fester Kraft fest, bis es ein Stück herausgezogen ist.

var hold := 0.0              ## Haltekraft in N am tiefsten Punkt
var _home := Vector3.INF


func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	var p := s.transform.origin
	if _home == Vector3.INF:
		_home = p
	var f := hold * lerpf(1.0, 0.3, clampf(WorldGen.flat_dist(p, _home) / 3.0, 0.0, 1.0))
	var v := Vector3(s.linear_velocity.x, 0, s.linear_velocity.z)
	var w := v.move_toward(Vector3.ZERO, f / mass * s.step)
	s.linear_velocity += w - v
