# godot --headless --audio-driver Dummy --path game --fixed-fps 60 --script ../upper_test.gd
extends SceneTree

const Walker := preload("res://walk.gd")
const Collision := preload("res://collision.res")
const LEVEL := 4.5
const DIRECTION := {KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT}

var player := Walker.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _go(k: Key, x: float, z: float, label: String, contact := false) -> void:
	if failed:
		return
	var goal := Vector3(x, LEVEL, z)
	var direction: Vector3 = DIRECTION[k]
	var grounded := true
	var collision := false
	_key(k, true)
	for frame in 390:
		await physics_frame
		grounded = grounded and player.is_on_floor() and absf(player.position.y - LEVEL) < .06
		if contact:
			if player.is_on_wall() and player.get_wall_normal().dot(direction) < -.8:
				collision = true
			if collision and absf(player.velocity.dot(direction)) < .05:
				break
		elif (goal - player.position).dot(direction) < .19:
			break
	_key(k, false)
	for i in 12:
		await physics_frame
	var ok := grounded and player.is_on_floor() and player.position.distance_to(goal) < .15
	ok = ok and (not contact or collision)
	checks += 1
	print(label, " ", player.position, " contact=", collision, " pass=", ok)
	if not ok:
		failed += 1
		printerr("FAIL ", label, " goal=", goal, " grounded=", grounded)


func _run() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = Collision
	body.add_child(shape)
	root.add_child(body)
	root.add_child(player)
	# One spawn on the bridge. All subsequent travel, including returns, uses WASD.
	var eye := Vector3(0, LEVEL + Walker.EYE, -8.92)
	player.warp(eye, eye + Vector3.FORWARD)
	for i in 12:
		await physics_frame
	await _go(KEY_W, 0, -9.57, "control window from bridge", true)
	await _go(KEY_S, 0, -8.33, "bridge rail", true)
	await _go(KEY_W, 0, -8.92, "bridge centre")

	await _go(KEY_A, -10.48, -8.92, "west gallery")
	await _go(KEY_S, -10.48, -7, "lab approach")
	await _go(KEY_A, -18.60, -7, "inside laboratory")
	await _go(KEY_W, -18.60, -7.42, "sampling bench", true)
	await _go(KEY_S, -18.60, -5.58, "lab window", true)
	await _go(KEY_W, -18.60, -7, "lab aisle")
	await _go(KEY_D, -15.44, -7, "lab corner")
	await _go(KEY_W, -15.44, -9.86, "lab centre")
	await _go(KEY_A, -18.60, -9.86, "between benches")
	await _go(KEY_D, -15.44, -9.86, "lab return")
	await _go(KEY_S, -15.44, -7, "lab exit line")
	await _go(KEY_D, -10.48, -7, "lab exit")

	await _go(KEY_W, -10.48, -8.92, "west post approach")
	await _go(KEY_D, -9.70, -8.92, "west doorway")
	await _go(KEY_W, -9.70, -11.72, "west post entry")
	await _go(KEY_D, 2.28, -11.72, "past control chairs")
	await _go(KEY_W, 2.28, -13.65, "control console", true)
	await _go(KEY_S, 2.28, -11.72, "control aisle")
	await _go(KEY_D, 9.70, -11.72, "east post interior")
	await _go(KEY_S, 9.70, -8.92, "east post exit")
	await _go(KEY_D, 10.48, -8.92, "east gallery")
	await _go(KEY_S, 10.48, -7, "club approach")

	await _go(KEY_D, 14.60, -7, "inside club")
	await _go(KEY_W, 14.60, -8.18, "club sofa", true)
	await _go(KEY_S, 14.60, -7, "approach inner lane")
	await _go(KEY_D, 16.85, -7, "gap by miniature")
	await _go(KEY_W, 16.85, -13.40, "inner lane to machines")
	await _go(KEY_S, 16.85, -7, "inner lane return")
	await _go(KEY_A, 14.60, -7, "back to sofa")
	await _go(KEY_S, 14.60, -5.75, "club window aisle")
	await _go(KEY_D, 21.30, -5.75, "club outer corner")
	await _go(KEY_W, 21.30, -15.05, "along golf course")
	await _go(KEY_A, 16.23, -15.05, "behind golf course")
	await _go(KEY_S, 16.23, -13.40, "club rear aisle")
	await _go(KEY_A, 14.80, -13.40, "vending machines")
	await _go(KEY_D, 16.23, -13.40, "leaving machines")
	await _go(KEY_W, 16.23, -15.05, "club rear corner")
	await _go(KEY_D, 21.30, -15.05, "club return")
	await _go(KEY_S, 21.30, -5.75, "past golf course")
	await _go(KEY_A, 14.60, -5.75, "club front aisle")
	await _go(KEY_W, 14.60, -7, "club exit line")
	await _go(KEY_A, 10.48, -7, "club exit")
	await _go(KEY_W, 10.48, -8.92, "east gallery return")

	await _go(KEY_A, 9.70, -8.92, "east doorway")
	await _go(KEY_W, 9.70, -11.72, "east post entry")
	await _go(KEY_A, -9.70, -11.72, "post return")
	await _go(KEY_S, -9.70, -8.92, "west post exit")
	await _go(KEY_D, 0, -8.92, "back to bridge centre")
	print("UPPER checks=", checks, " failed=", failed, " triangles=", Collision.get_faces().size() / 3)
	quit(1 if failed else 0)
