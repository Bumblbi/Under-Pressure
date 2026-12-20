class_name Solid
extends RefCounted
## Local-space primitives. Keep the physics body unscaled when resizing a visual module.


static func box(body: CollisionObject3D, at: Vector3, size: Vector3, rotation := Vector3.ZERO) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _attach(body, shape, at, rotation)


static func cylinder(body: CollisionObject3D, at: Vector3, radius: float, length: float, axis := Vector3.UP) -> CollisionShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = length
	return _attach(body, shape, at, Basis(Quaternion(Vector3.UP, axis.normalized())).get_euler())


static func _attach(body: CollisionObject3D, shape: Shape3D, at: Vector3, rotation: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	collider.rotation = rotation
	body.add_child(collider)
	return collider
