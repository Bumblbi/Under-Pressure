class_name CarryBody
extends RigidBody3D
## Hold with a damped spring so the body remains constrained by station geometry.

var kind := "case"
var title := "Ящик"
var stowed := false
var damaged := false
var powered := false
var holder := 0
var _carrier: Technician
@onready var target: InteractionTarget = $Target


func _ready() -> void:
	target.activated.connect(take)


func take(actor_id: int) -> void:
	if holder == 0 and not stowed:
		holder = actor_id
		target.enabled = false
		sleeping = false


func release() -> void:
	if is_instance_valid(_carrier):
		_carrier.remove_collision_exception_with(self)
		remove_collision_exception_with(_carrier)
	_carrier = null
	holder = 0
	if kind == "lamp":
		powered = false
	target.enabled = true


func store_part(value: bool, replica := false) -> void:
	if value and not replica:
		release()
	stowed = value
	freeze = value or replica
	visible = not value
	collision_layer = 0 if value else 4
	collision_mask = 0 if value or replica else 7
	target.enabled = not value and not holder
	if value:
		holder = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


func toss(actor: Technician) -> void:
	release()
	linear_velocity = actor.velocity - actor.camera.global_basis.z * (7.5 if kind == "case" else 10.0)
	angular_velocity = actor.camera.global_basis.x * 5.0


func follow(actor: Technician) -> void:
	if _carrier != actor:
		_carrier = actor
		add_collision_exception_with(actor)
		actor.add_collision_exception_with(self)
	var eye := actor.camera.global_transform
	var anchor := eye.origin + eye.basis * Vector3(0, -0.28, -1.08)
	if kind != "case":
		anchor = eye.origin + eye.basis * Vector3(0.31, -0.17, -0.89)
		var turn := (eye.basis * global_basis.inverse()).get_rotation_quaternion()
		angular_velocity = turn.get_euler() * 6.0
	var offset := anchor - global_position
	if global_position.distance_to(eye.origin) > 3.2 or offset.length() > 2.8:
		release()
		return
	var acceleration := offset * 115.0 - linear_velocity * 20.0
	apply_central_force(mass * acceleration.limit_length(65.0))
