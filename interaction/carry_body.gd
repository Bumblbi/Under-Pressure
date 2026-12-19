class_name CarryBody
extends RigidBody3D
## Hold with a damped spring so the body remains constrained by station geometry.

var holder := 0
@onready var target: InteractionTarget = $Target


func _ready() -> void:
	target.activated.connect(take)


func take(actor_id: int) -> void:
	if holder == 0:
		holder = actor_id
		target.enabled = false
		sleeping = false


func release() -> void:
	holder = 0
	target.enabled = true


func follow(actor: Technician) -> void:
	var eye := actor.camera.global_transform
	var anchor := eye.origin + eye.basis * Vector3(0, -0.28, -1.08)
	var offset := anchor - global_position
	if global_position.distance_to(eye.origin) > 3.2 or offset.length() > 2.8:
		release()
		return
	var acceleration := offset * 115.0 - linear_velocity * 20.0
	apply_central_force(mass * acceleration.limit_length(65.0))
