class_name InteractionTarget
extends Node
## Place directly under a CollisionObject3D. Bind the signal on the authority.

signal activated(actor_id: int)
signal adjusted(actor_id: int, direction: int)

@export var prompt := "Использовать"
@export var enabled := true


var key := ""


static func in_sight(actor: Technician, held: RigidBody3D = null) -> InteractionTarget:
	var view := actor.camera.global_transform
	var ray := PhysicsRayQueryParameters3D.create(
		view.origin, view.origin - view.basis.z * 2.8, 7, [actor.get_rid()]
	)
	if held:
		ray.exclude = [actor.get_rid(), held.get_rid()]
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return null
	for child in hit.collider.get_children():
		if child is InteractionTarget and child.enabled:
			return child
	return null
