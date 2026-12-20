class_name Technician
extends CharacterBody3D

const WALK_SPEED := 3.8
const RUN_SPEED := 6.4
const CROUCH_SPEED := 2.0
const JUMP_SPEED := 5.6
const GRAVITY := 20.0
const CROUCH_HEIGHT := 1.14
const PITCH_LIMIT := 1.52
const MOUSE_SENSITIVITY := 0.0022

@onready var camera: Camera3D = $Camera
@onready var _body: CollisionShape3D = $Body
@onready var _capsule: CapsuleShape3D = _body.shape
@onready var _full_height := _capsule.height
@onready var _eye_height := camera.position.y
@onready var _model := $Model

var crouched := false
var carrying := false
var jet_cooldown := 0.0
var _local := false
var _has_snapshot := false
var _target := Vector3.ZERO
var _clearance := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)


func configure(is_local: bool, slot: int) -> void:
	_local = is_local
	camera.current = is_local
	set_process(true)
	set_process_unhandled_input(is_local)
	if not is_local:
		_model.build(slot)

	# Sweep the upper hemisphere through the extra height, leaving the floor out.
	var upper := CapsuleShape3D.new()
	upper.radius = _capsule.radius
	upper.height = _full_height - CROUCH_HEIGHT + 2.0 * upper.radius
	_clearance.shape = upper
	_clearance.collision_mask = collision_mask
	_clearance.exclude = [get_rid()]


func get_look() -> Vector2:
	return Vector2(rotation.y, camera.rotation.x)


func set_look(value: Vector2) -> void:
	rotation.y = wrapf(value.x, -PI, PI)
	camera.rotation.x = clampf(value.y, -PITCH_LIMIT, PITCH_LIMIT)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		set_look(get_look() - event.screen_relative * MOUSE_SENSITIVITY)


# Called once per physics tick on the host, including offline play.
func simulate(delta: float, move: Vector2, look: Vector2, sprint: bool, crouch: bool, jump: bool, immersion := 0.0, slippery := false) -> void:
	set_look(look)
	if crouch or (crouched and _can_stand()):
		_set_stance(crouch)

	var speed := CROUCH_SPEED if crouched else (RUN_SPEED if sprint else WALK_SPEED)
	var wading := sqrt(clampf(immersion / 0.26, 0.0, 1.0))
	speed *= 1.0 - 0.65 * wading
	var wish := transform.basis * Vector3(move.x, 0.0, move.y).limit_length() * speed
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var traction := 4.0 if slippery and immersion >= 0.025 and immersion < 0.18 else 34.0
	flat = flat.move_toward(wish, (traction if is_on_floor() else 10.0) * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = JUMP_SPEED * (1.0 - 0.55 * wading) if jump and not crouched else 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _can_stand() -> bool:
	var center := global_position + Vector3.UP * ((_full_height + CROUCH_HEIGHT) * 0.5 - _capsule.radius)
	_clearance.transform = Transform3D(Basis.IDENTITY, center)
	return get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty()


func _set_stance(low: bool) -> void:
	if crouched == low:
		return
	crouched = low
	_capsule.height = CROUCH_HEIGHT if low else _full_height
	_body.position.y = _capsule.height * 0.5
	camera.position.y = 0.94 if low else _eye_height


func apply_snapshot(pos: Vector3, vel: Vector3, look: Vector2, low: bool) -> void:
	_target = pos
	if not _has_snapshot or global_position.distance_squared_to(pos) > 4.0:
		global_position = pos
	_has_snapshot = true
	velocity = vel
	_set_stance(low)
	if not _local:
		set_look(look)


func _process(delta: float) -> void:
	if _has_snapshot:
		global_position = global_position.lerp(_target, 1.0 - exp(-32.0 * delta))
	if not _local:
		_model.pose(delta, velocity, camera.rotation.x, crouched, carrying)
