extends CharacterBody3D

# Independent local controller for evaluating the scale of the hall.
const EYE := 1.74
const HEIGHT := 1.86
const LOW_HEIGHT := 1.14
const RADIUS := 0.31
const SENSITIVITY := 0.0022
const ACTIONS := {
	&"walk_left": KEY_A,
	&"walk_right": KEY_D,
	&"walk_ahead": KEY_W,
	&"walk_back": KEY_S,
	&"walk_run": KEY_SHIFT,
	&"walk_crouch": KEY_CTRL,
	&"walk_jump": KEY_SPACE,
}

var camera := Camera3D.new()
var captured := false
var finished := false
var traction := 1.
var drift := Vector3.ZERO
var _capture_frame := -10
var _capsule := CapsuleShape3D.new()
var _body := CollisionShape3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()
var _low := false


func _ready() -> void:
	for action: StringName in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = ACTIONS[action]
			InputMap.action_add_event(action, key)
	_capsule.radius = RADIUS
	_body.shape = _capsule
	add_child(_body)
	var upper := CapsuleShape3D.new()
	upper.radius = RADIUS
	upper.height = HEIGHT - LOW_HEIGHT + 2.0 * RADIUS
	_clearance.shape = upper
	_clearance.collision_mask = collision_mask
	_clearance.exclude = [get_rid()]
	camera.near = 0.035
	camera.far = 180.0
	camera.current = true
	add_child(camera)
	floor_snap_length = 0.25
	floor_constant_speed = true
	_stance(false)
	_hall_limits()
	_capture(true)


func _capture(active: bool) -> void:
	if active and not captured:
		_capture_frame = Engine.get_process_frames()
	captured = active
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and captured:
		_capture(false)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_capture(false)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_capture(true)
	elif event is InputEventMouseMotion and captured and not finished:
		# On Windows a cursor re-centering event may arrive just after capture.
		if Engine.get_process_frames() <= _capture_frame + 1:
			return
		var amount: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
		rotation.y = wrapf(rotation.y - amount.x * SENSITIVITY, -PI, PI)
		camera.rotation.x = clampf(camera.rotation.x - amount.y * SENSITIVITY, -1.52, 1.52)


func warp(eye: Vector3, target: Vector3) -> void:
	_stance(false)
	velocity = Vector3.ZERO
	global_position = eye - Vector3.UP * EYE
	var direction := (target - eye).normalized()
	rotation.y = atan2(-direction.x, -direction.z)
	camera.rotation.x = asin(clampf(direction.y, -1.0, 1.0))
	reset_physics_interpolation()


func _stance(low: bool) -> void:
	_low = low
	_capsule.height = LOW_HEIGHT if low else HEIGHT
	_body.position.y = _capsule.height * 0.5
	camera.position.y = 0.94 if low else EYE


func _can_stand() -> bool:
	var center := global_position + Vector3.UP * ((HEIGHT + LOW_HEIGHT) * 0.5 - RADIUS)
	_clearance.transform = Transform3D(Basis.IDENTITY, center)
	return get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty()


func _physics_process(delta: float) -> void:
	if finished:
		velocity = Vector3.ZERO
		return
	var move := Vector2.ZERO
	if captured:
		var low := Input.is_action_pressed(&"walk_crouch")
		if low != _low and (low or _can_stand()):
			_stance(low)
		move = Input.get_vector(&"walk_left", &"walk_right", &"walk_ahead", &"walk_back")
	var speed := 2.0 if _low else (6.4 if Input.is_action_pressed(&"walk_run") else 3.8)
	var wish := basis * Vector3(move.x, 0, move.y) * speed
	if captured: wish += drift
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.move_toward(wish, (34.0 * traction if is_on_floor() else 10.0) * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		var jump := captured and not _low and Input.is_action_just_pressed(&"walk_jump")
		velocity.y = 5.6 if jump else 0.0
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()


func _box(body: StaticBody3D, size: Vector3, center: Vector3, angle := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var part := CollisionShape3D.new()
	part.shape = shape
	part.position = center
	part.rotation.x = angle
	body.add_child(part)


func _hall_limits() -> void:
	# Continuous perimeter for the main block, enclosed passage, warehouse and shipping.
	var limits := StaticBody3D.new()
	limits.top_level = true
	add_child(limits)
	limits.global_transform = Transform3D.IDENTITY
	for side in [-1, 1]:
		_box(limits, Vector3(44.4, 10, 0.2), Vector3(0, 4.5, side * 16.10))
		_box(limits, Vector3(14.2, 7, .2), Vector3(-37, 3, 6 + side*9.1))
		_box(limits, Vector3(8.2, 5, .2), Vector3(-26, 2, 10.5 + side*2.35))
		_box(limits, Vector3(18.2, 6, .2), Vector3(31, 2.7, 4.5 + side*9.07))
	_box(limits, Vector3(.2, 7, 18.2), Vector3(-44.1, 3, 6))
	_box(limits, Vector3(.2, 6, 18.2), Vector3(40.1, 2.7, 4.5))
	# Keep the sides of the warehouse bridge open only along its actual width.
	for x in [-29.9, -22.1]:
		_box(limits, Vector3(.2, 10, 11.25), Vector3(x, 4.5, 2.625))
		_box(limits, Vector3(.2, 10, 3.25), Vector3(x, 4.5, 14.375))
	_box(limits, Vector3(.2, 10, 13.2), Vector3(-22.1,4.5,-9.6))
	_box(limits, Vector3(.2, 10, 11.53), Vector3(22.1,4.5,-10.235))
	_box(limits, Vector3(.2, 10, 2.53), Vector3(22.1,4.5,14.735))
	# Replace the stair treads by continuous ramps up to the gallery at 4.5 m.
	var run := 7.22 + 2.98
	var angle := atan2(4.5, run)
	var normal := Vector3.UP.rotated(Vector3.RIGHT, angle)
	for side in [-1, 1]:
		var center := Vector3(side * 10.48, 2.25, 2.12) - normal * 0.075
		_box(limits, Vector3(2.46, 0.15, Vector2(run, 4.5).length()), center, angle)
