class_name Scrap
extends RigidBody3D
## Abgefallenes Anbauteil. Bleibt liegen, bis man weit weg ist, und behindert den Wagen nicht.


static func drop(t: Truck, n: String) -> void:
	var tag: Dictionary = t.model._tags[n]
	var b := Scrap.new()
	b.mass = 9.0
	b.angular_damp = 1.2
	b.collision_layer = 8          # wie die Kisten: Räder und Karosserie sehen nur Ebene 1
	b.collision_mask = 1
	b.add_collision_exception_with(t)
	var x := BoxShape3D.new()
	x.size = (tag.size as Vector3).max(Vector3.ONE * 0.08)
	var cs := CollisionShape3D.new()
	cs.shape = x
	b.add_child(cs)
	b.add_child(t.model.scrap(n))
	b.add_to_group("leftover")
	t.get_parent().add_child(b)
	b.global_transform = t.global_transform * Transform3D(Basis.IDENTITY, tag.at as Vector3)
	var out := (t.global_basis * ((tag.at as Vector3) * Vector3(1, 0, 1))).normalized()
	b.linear_velocity = t.linear_velocity * 0.6 + out * 1.6 + Vector3(0, 2.2, 0)
	b.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	b.reset_physics_interpolation()
