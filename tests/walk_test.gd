# godot --headless --path game --fixed-fps 60 --script ../walk_test.gd
extends SceneTree

const Walker := preload("res://walk.gd")
const Collision := preload("res://collision.res")
var player := Walker.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred(&"_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL ", label, " at ", player.position)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _input_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse() -> void:
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(75, -24)
	motion.relative = motion.screen_relative
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _leg(key: Key, end: Vector3) -> void:
	var direction := {KEY_W: Vector3.FORWARD, KEY_S: Vector3.BACK, KEY_A: Vector3.LEFT, KEY_D: Vector3.RIGHT}
	_input_key(key, true)
	for i in 470:
		if (end - player.position).dot(direction[key]) < 0.19:
			break
		await physics_frame
	_input_key(key, false)
	await _ticks(14)
	print("LEG ", player.position, " expected ", end)
	_check(player.position.distance_to(end) < 0.18 and player.is_on_floor(), "walk circuit")


func _run() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = Collision
	body.add_child(shape)
	root.add_child(body)
	root.add_child(player)
	var spawn := Vector3(0, 1.74, 7.92)
	var target := Vector3(0, 3.34, -0.7)
	player.warp(spawn, target)
	_check(player.camera.global_position.is_equal_approx(spawn), "initial eye")
	_check((-player.camera.global_basis.z).dot((target - spawn).normalized()) > 0.99999, "aim")
	await _ticks(10)
	_check(player.is_on_floor(), "ground contact")
	var start_pitch := player.camera.rotation.x
	_mouse()
	_check(player.rotation.y < -0.1 and player.camera.rotation.x > start_pitch, "look")
	_input_key(KEY_ESCAPE, true)
	_input_key(KEY_ESCAPE, false)
	var old_yaw := player.rotation.y
	_mouse()
	_check(not player.captured and player.rotation.y == old_yaw, "escape")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	_mouse()
	_check(player.rotation.y == old_yaw, "ignore warp on recapture")
	await _ticks(4)
	_mouse()
	_check(player.captured and player.rotation.y < old_yaw, "recapture")
	player.warp(spawn, target)
	await _ticks(10)
	_input_key(KEY_W, true)
	await _ticks(60)
	_check(player.position.z > 4.0 and player.position.z < 4.8, "forward")
	_input_key(KEY_W, false)
	await _ticks(12)
	_input_key(KEY_CTRL, true)
	await _ticks(6)
	_check(player.camera.position.y < 1.0, "crouch")
	_input_key(KEY_CTRL, false)
	await _ticks(6)
	_check(player.camera.position.y > 1.7, "stand")
	_input_key(KEY_SPACE, true)
	await _ticks(16)
	_check(player.position.y > 0.55 and player.position.y < 1.0, "jump")
	_input_key(KEY_SPACE, false)
	await _ticks(45)
	_check(player.is_on_floor(), "land")
	_input_key(KEY_SHIFT, true)
	_input_key(KEY_W, true)
	await _ticks(60)
	_check(player.position.z < -1.0, "sprint")
	_input_key(KEY_SHIFT, false)
	_input_key(KEY_W, false)
	await _ticks(10)
	for side in [-1, 1]:
		var desk := Vector3(side * 4.74, 1.74, 6.50)
		player.warp(desk, desk + Vector3.FORWARD)
		await _ticks(6)
		_input_key(KEY_W, true)
		await _ticks(100)
		_check(player.position.z > 2.4 and player.position.z < 3.5, "reactor console")
		_input_key(KEY_W, false)
		var step := Vector3(side * 10.48, 1.74, 7.90)
		player.warp(step, step + Vector3.FORWARD)
		await _ticks(6)
		_input_key(KEY_W, true)
		await _ticks(245)
		_check(player.position.z < -5.0 and absf(player.position.y - 4.5) < 0.05, "stair up")
		_input_key(KEY_W, false)
		await _ticks(16)
		print("STAIR ", side, " top ", player.position)
		_input_key(KEY_S, true)
		await _ticks(300)
		_check(player.position.z > 7.45 and player.position.z < 8.6 and absf(player.position.y) < 0.05, "stair down")
		_input_key(KEY_S, false)
		print("STAIR ", side, " base ", player.position)
	# Start at the original spawn. Walk across the hall, through each doorway
	# and back. Crossing z=8.8 is essential even when a view hotkey exists.
	for x in [-8.1, 0., 8.1]:
		player.warp(spawn, target)
		await _ticks(8)
		if x != 0.:
			await _leg(KEY_A if x < 0 else KEY_D, Vector3(x, 0., 7.92))
		await _leg(KEY_S, Vector3(x, 0., 11.6))
		if x == 0.:
			_input_key(KEY_S, true)
			await _ticks(96)
			_input_key(KEY_S, false)
			_check(absf(player.position.z - 15.69) < .05, "exit by the bus")
		await _leg(KEY_W, Vector3(x, 0., 7.92))
	for side in [-1,1]:
		var entry := Vector3(side * 8.1, 1.74, 10.5)
		player.warp(entry, entry + Vector3.FORWARD)
		await _ticks(8)
		var outward := KEY_A if side < 0 else KEY_D
		_input_key(outward, true)
		await _ticks(95)
		_input_key(outward, false)
		_check(absf(player.position.x) > 13.4 and player.is_on_floor(), "side door")
	# Test actual contact with furnishings without placing the player inside them.
	for marker in [Vector3(-9.97, 1.74, 13.96), Vector3(1.38,1.74,11.58), Vector3(5.96,1.74,13.07)]:
		var start := Vector3(marker.x, marker.y, 10.36)
		player.warp(start, start + Vector3.FORWARD)
		await _ticks(8)
		_input_key(KEY_S, true)
		await _ticks(88)
		_input_key(KEY_S, false)
		print("FURNITURE ",player.position)
		_check(absf(player.position.z - marker.z) < .15, "kiosk, turnstile or bed")
	for side in [-1, 1]:
		var north := Vector3(side * 6.8, 1.74, -7.65)
		player.warp(north, north + Vector3.FORWARD)
		await _ticks(8)
		_input_key(KEY_W, true)
		await _ticks(60)
		_check(player.position.z < -10.99 and player.is_on_floor(), "service passage")
		_input_key(KEY_W, false)
		var upper := Vector3(side * 10.46, 6.24, -6.99)
		player.warp(upper, upper + side * Vector3.RIGHT)
		await _ticks(8)
		_input_key(KEY_W, true)
		await _ticks(60)
		_check(absf(player.position.x) > 13.2 and absf(player.position.y - 4.5) < .04, "upper door")
		_input_key(KEY_W, false)
	for side in [-1, 1]:
		player.warp(spawn, target)
		await _ticks(10)
		var outbound := KEY_A if side < 0 else KEY_D
		var inbound := KEY_D if side < 0 else KEY_A
		await _leg(outbound, Vector3(side * 10.48, 0, 7.92))
		await _leg(KEY_W, Vector3(side * 10.48, 4.5, -8.91))
		await _leg(inbound, Vector3(-side * 10.48, 4.5, -8.91))
		await _leg(KEY_S, Vector3(-side * 10.48, 0, 7.92))
		await _leg(outbound, Vector3(0, 0, 7.92))
	# Check all additional shortcuts against actual collision with physics only.
	for eye in [Vector3(.32,1.74,15.2),Vector3(5.02,1.74,10.32),
			Vector3(-5.4,1.74,10.38),Vector3(-10.49,6.24,-4.04)]:
		player.warp(eye, eye + Vector3.FORWARD)
		await _ticks(20)
		_check(player.camera.global_position.distance_to(eye) < .035 and player.is_on_floor(), "new viewpoint " + str(eye))
	print("WALK checks=", checks, " failed=", failed, " triangles=", Collision.get_faces().size() / 3)
	quit(1 if failed else 0)
