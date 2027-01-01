# Run in isolation with --headless --audio-driver Dummy --fixed-fps 60.
extends SceneTree

const Walker := preload("res://walk.gd")
const Collision := preload("res://collision.res")
const START := Vector2(0, 7.92)
var player := Walker.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _key(k: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.keycode = k
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _go(point: Vector2) -> bool:
	var goal := Vector3(point.x, 0, point.y)
	var delta := goal - player.position
	var across := absf(delta.x) > absf(delta.z)
	var positive := delta.x > 0.0 if across else delta.z > 0.0
	var key := (KEY_D if positive else KEY_A) if across else (KEY_S if positive else KEY_W)
	var direction := Vector3.RIGHT if across else Vector3.BACK
	if not positive:
		direction = -direction
	_key(key, true)
	var grounded := true
	for frame in 490:
		if (goal - player.position).dot(direction) < .19:
			break
		await physics_frame
		grounded = grounded and player.is_on_floor() and absf(player.position.y) < .06
	_key(key, false)
	for frame in 12:
		await physics_frame
	checks += 1
	var ok := grounded and player.is_on_floor() and player.position.distance_to(goal) < .14
	if not ok:
		failed += 1
		printerr("FAIL goal=", goal, " reached=", player.position, " grounded=", grounded)
	return ok


func _route(side: int) -> Array[Vector2]:
	# Traverse the lounge or infirmary, then walk into the adjoining annex.
	var path: Array[Vector2] = [START, Vector2(side*8.1, 7.92),
		Vector2(side*8.1, 10.5), Vector2(side*15.1, 10.5)]
	if side < 0:
		# Glass link, warehouse A, both ends of a rack aisle.
		path.append_array([Vector2(-41,10.5), Vector2(-36.05,10.5),
			Vector2(-36.05,4.2), Vector2(-42,4.2), Vector2(-36.05,4.2),
			Vector2(-36.05,10.5), Vector2(-15.1,10.5)])
	else:
		var eye: Vector3 = preload("res://main.gd").VIEWS[9][0]
		var line := Vector2(eye.x,eye.z)
		print("CAMERA KEY 0 ", eye)
		# Hall B. Walk past the crimper and round the end of the belt to the feed desk.
		path.append_array([Vector2(15.1,11.46), Vector2(24,11.46),
			Vector2(24,10.4), line, Vector2(37.8,10.4), Vector2(37.8,.1),
			Vector2(24.8,.1), Vector2(37.8,.1), Vector2(37.8,10.4),
			line, Vector2(24,10.4), Vector2(24,11.46), Vector2(15.1,11.46)])
	# Dosing or filling, doorway under the stairs, then workshop or settling tanks.
	path.append_array([Vector2(side*15.1,-.6), Vector2(side*8.8,-.6),
		Vector2(side*15.1,-.6), Vector2(side*15.1,-12.1),
		Vector2(side*15.1,-7.65), Vector2(side*6.8,-7.65)])
	# Freezer or switchboard, back through the main hall to the original spawn.
	path.append_array([Vector2(side*6.8,-12.1), Vector2(side*6.8,-7.65),
		Vector2(0,-7.65), START])
	return path


# Approach from a clear point on the correct side. Measure the final stop
# and make sure the capsule did not cross the visible surface at speed.
func _contact(label: String, start: Vector2, edge: Vector2) -> void:
	var eye := Vector3(start.x, Walker.EYE, start.y)
	var surface := Vector3(edge.x, 0, edge.y)
	var direction := (surface - Vector3(start.x,0,start.y)).normalized()
	player.warp(eye, eye + direction)
	for i in 12:
		await physics_frame
	var minimum := INF
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	for i in 60:
		await physics_frame
		minimum = minf(minimum, (surface - player.position).dot(direction))
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	var gap := (surface - player.position).dot(direction)
	checks += 1
	print("CONTACT ",label, " gap=", snappedf(gap,.001), " min=", snappedf(minimum,.001))
	if absf(gap - Walker.RADIUS) > .12 or minimum < Walker.RADIUS - .12 or not player.is_on_floor():
		failed += 1
		printerr("FAIL contact ",label," at ",player.position)


# A ray from the actual eye must first meet the intended control surface.
# Using only the unobstructed line segment would miss detached / absent controls.
func _sight(label: String, front: Vector3) -> void:
	var eye := player.camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye, front + (front-eye).normalized() * .28)
	ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	var err := front.distance_to(hit.position) if not hit.is_empty() else INF
	checks += 1
	print("SIGHT ",label," error=",err," eye=",eye)
	if err > .045:
		failed += 1
		printerr("FAIL sight ", label," expected=",front," found=",hit.get("position"))


# A standing player must fit directly in front of every call point.
# Reference points are handset centres and the horizontal offsets to the operator.
func _phone_access(handset: Vector3, offset: Vector2) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = Walker.RADIUS
	shape.height = Walker.HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.exclude = [player.get_rid()]
	var floor_y := handset.y - 1.42
	var centre := handset + Vector3(offset.x, 0, offset.y)
	centre.y = floor_y + Walker.HEIGHT * .5 + .025
	query.transform = Transform3D(Basis.IDENTITY, centre)
	var space := player.get_world_3d().direct_space_state
	var clear := space.intersect_shape(query, 1).is_empty()
	var eye := Vector3(centre.x, floor_y + Walker.EYE, centre.z)
	var ray := PhysicsRayQueryParameters3D.create(eye,handset)
	ray.exclude = [player.get_rid()]
	var hit := space.intersect_ray(ray)
	var visible := not hit.is_empty() and handset.distance_to(hit.position) < .10
	checks += 1
	print("PHONE ",handset," standing=",clear," visible=",visible)
	if not clear or not visible:
		failed += 1
		printerr("FAIL phone access ",centre," hit=",hit.get("position"))


func _gate_volume() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.65, 2.75, 5.80)
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = shape
	sweep.exclude = [player.get_rid()]
	sweep.transform = Transform3D(Basis.IDENTITY, Vector3(-37,1.425,11.8))
	var hits := player.get_world_3d().direct_space_state.intersect_shape(sweep, 1)
	checks += 1
	print("LOADING BAY ", shape.size," obstructions=",hits.size())
	if not hits.is_empty():
		failed += 1
		printerr("FAIL loading bay")


func _inspect() -> void:
	_gate_volume()
	_phone_access(Vector3(1.47,1.42,1.30),Vector2(-.95,.32))
	_phone_access(Vector3(2.29,1.42,-11.38),Vector2(.95,.32))
	_phone_access(Vector3(-13.76,1.42,7.33),Vector2(.32,.95))
	_phone_access(Vector3(-4.22,5.92,-10.79),Vector2(.32,-.95))
	_phone_access(Vector3(-11.12,5.92,-11.93),Vector2(.95,-.32))
	_phone_access(Vector3(-12.88,5.92,-12.57),Vector2(-.95,.32))
	_phone_access(Vector3(-31.55,1.42,13.35),Vector2(.32,-.95))
	_phone_access(Vector3(23.42,1.42,2.02),Vector2(.32,.95))
	# Start each inspection on a point reached by the existing continuous wing routes.
	var eye := Vector3(24.8,Walker.EYE,.1)
	player.warp(eye, eye + Vector3.FORWARD)
	for i in 12:
		await physics_frame
	await _go(Vector2(22.74,.1))
	await _go(Vector2(22.74,3.22))
	var post: Array = preload("res://main.gd").VIEWS[KEY_9 - KEY_1]
	var post_eye: Vector3 = post[0]
	assert(post[3] == "09" and is_equal_approx(post_eye.y, Walker.EYE))
	print("CAMERA KEY 9 ", post_eye, " target ", post[1])
	await _go(Vector2(post_eye.x,post_eye.z))
	await _go(Vector2(22.74,3.22))
	await _go(Vector2(23.74,3.22))
	_sight("09 earpiece",Vector3(23.42,1.69,2.11))
	_sight("09 keypad",Vector3(23.74,1.55,1.965))
	_sight("09 keypad right",Vector3(23.835,1.26,1.965))
	await _go(Vector2(20.80,3.22))
	_sight("filling gauge",Vector3(21.14,1.42,1.63))
	_sight("filling screen",Vector3(20.42,1.44,1.60))
	await _go(Vector2(22.74,3.22))
	await _go(Vector2(22.74,.1))
	await _go(Vector2(24.8,.1))

	eye = Vector3(-36.05,Walker.EYE,10.5)
	player.warp(eye, eye + Vector3.FORWARD)
	for i in 12:
		await physics_frame
	for point in [Vector2(-36.05,13.50),Vector2(-39.36,13.50),Vector2(-34.64,13.50),
			Vector2(-34.64,9.40),Vector2(-39.36,9.40),Vector2(-39.36,10.5),Vector2(-41,10.5)]:
		await _go(point)
	await _contact("west rack A01",Vector2(-40,10.5),Vector2(-41.96,10.5))
	await _contact("roller shutter",Vector2(-37,12),Vector2(-37,14.93))
	await _contact("phone 09",Vector2(23.74,3.25),Vector2(23.74,1.965))
	await _contact("operator desk",Vector2(20.80,3.25),Vector2(20.80,2.11))


func _run() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = Collision
	body.add_child(shape)
	root.add_child(body)
	root.add_child(player)
	for side in [-1,1]:
		var path := _route(side)
		for reverse in [false,true]:
			if reverse:
				path.reverse()
			var eye := Vector3(START.x, Walker.EYE, START.y)
			player.warp(eye, eye + Vector3.FORWARD)
			for i in 12:
				await physics_frame
			var complete := true
			for i in range(1,path.size()):
				if not await _go(path[i]):
					print("Previous ",path[i-1])
					complete = false
					break
			print("WING side=", side, " reverse=", reverse, " complete=",complete)
	await _contact("warehouse rack",Vector2(-40,10.5),Vector2(-40,6.96))
	await _contact("dosing pump",Vector2(-14,.48),Vector2(-15.98,.48))
	await _contact("bench",Vector2(-16,-11.6),Vector2(-16,-13.91))
	await _contact("freezer",Vector2(-7.9,-11),Vector2(-7.9,-13.35))
	await _contact("power panel",Vector2(5.95,-11.5),Vector2(5.95,-14.15))
	await _contact("clarifier drive",Vector2(15,-8.1),Vector2(17.03,-8.1))
	await _contact("filling",Vector2(15,1.8),Vector2(17.62,1.8))
	await _contact("shipping conveyor",Vector2(32.8,5.8),Vector2(32.8,7.63))
	await _contact("warehouse exit",Vector2(-33,-.8),Vector2(-33,-3))
	await _contact("shipping exit",Vector2(35,11),Vector2(35,13.47))
	await _inspect()
	print("WINGS checks=", checks, " failed=", failed)
	quit(1 if failed else 0)
