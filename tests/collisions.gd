extends SceneTree
## Measure the real production colliders, including empty space between solids.
var game
var actor: Technician
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("OK " if ok else "FAIL ", label)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _ray(a: Vector3, b: Vector3, expected: bool, label: String) -> void:
	var query := PhysicsRayQueryParameters3D.create(a, b, 1)
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
	_check(not hit.is_empty() == expected, label)


func _geometry() -> void:
	_ray(Vector3(-7.3,8.5,-5.85), Vector3(7.3,8.5,-5.85), false, "clear cross-room route")
	_ray(Vector3(2.27,8.3,7.9), Vector3(2.27,8.3,8.8), false, "gap between lockers")
	_ray(Vector3(1.65,8.3,7.9), Vector3(1.65,8.3,8.8), true, "locker door")
	_ray(Vector3(3,7.5,5), Vector3(3,7.5,6.2), false, "bench open below seat")
	_ray(Vector3(3,8,5.65), Vector3(3,7.5,5.65), true, "seat top")
	_ray(Vector3(-7.9,7.8,4.8), Vector3(-6.7,7.8,4.8), false, "under store workbench")
	_ray(Vector3(-4.5,7.88,7.7), Vector3(-4.5,7.88,8.83), false, "rack open shelf")
	_ray(Vector3(-4.06,8.35,7.7), Vector3(-4.06,8.35,8.6), true, "drum on rack")
	_ray(Vector3(-4.06,7.6,7.7), Vector3(-4.06,7.6,8.6), true, "box on rack")
	_ray(Vector3(-4,7.8,-7.80), Vector3(-4,7.8,-8.90), false, "below dispatch desk")
	_ray(Vector3(-4,9,-8.16), Vector3(-4,7.9,-8.16), true, "solid dispatch top")
	_ray(Vector3(-4,8.65,-8.00), Vector3(-4,8.65,-8.25), false, "free front of monitor")
	_ray(Vector3(2.1,8.6,-7.80), Vector3(2.1,8.6,-8.50), true, "electrical cabinet")
	_ray(Vector3(2.1,9.51,-7.80), Vector3(2.1,9.51,-8.50), true, "cabinet header")
	_ray(Vector3(4.2,0.66,-4.7), Vector3(3.91,0.66,-4.7), false, "outside pump barrel")
	_ray(Vector3(3.1,1.36,-3), Vector3(3.1,1.36,-4), true, "pump casing")
	for x in [-5.4,5.4]:
		_ray(Vector3(x+0.69,1.5,-2.33), Vector3(x+0.69,1.5,-2.82), false, "vessel outside rounded corner")
		_ray(Vector3(x,1.5,-2.33), Vector3(x,1.5,-3.3), true, "vessel solid")
	_ray(Vector3(0,10.1,1.24), Vector3(0,10.86,1.24), true, "upper pipe")
	_ray(Vector3(7.66,9.9,4), Vector3(7.66,10.6,4), true, "tee")
	_ray(Vector3(-2.99,1.19,6.63), Vector3(-2.99,1.19,6.96), true, "installed repair section")
	_ray(Vector3(-5.81,1.4,5.7), Vector3(-5.81,1.4,6.9), true, "closed sliding door")
	_ray(Vector3(10.88,4.66,-1.5), Vector3(11.28,4.66,-1.5), true, "handrail")
	_ray(Vector3(9.8,4,-1.5), Vector3(9.8,3,-1.5), true, "stair ramp")
	_ray(Vector3(4,8.3,-1), Vector3(4,8.3,1), false, "room opening")


func _place(pos: Vector3, yaw := 0.0) -> void:
	actor.position = pos
	actor.velocity = Vector3.ZERO
	actor.set_look(Vector2(yaw, 0))
	await _ticks(8)


func _press(action: String, frames := 2) -> void:
	if action in ["use", "drop_item", "throw_item"]:
		while Time.get_ticks_msec() - game.session.commands[1].last_action < 155:
			await process_frame
	Input.action_press(action)
	await _ticks(frames)
	Input.action_release(action)
	await _ticks(3)


func _movement() -> void:
	await _place(Vector3(1.65,7.21,6.6))
	await _press("back", 32)
	_check(absf(actor.position.z - 7.81) < 0.1, "locker blocks player")
	await _press("right", 30)
	_check(actor.position.x > 3 and actor.position.z < 7.95, "slide along lockers")
	await _place(Vector3(3,7.21,4.65))
	await _press("jump")
	await _ticks(2)
	await _press("back", 21)
	await _ticks(24)
	_check(actor.is_on_floor() and absf(actor.position.z - 5.65) < 0.25 and absf(actor.position.y - 7.71) < 0.04, "jump onto bench %s" % actor.position)
	await _place(Vector3(-4.5,7.21,6.55))
	await _press("back", 35)
	_check(absf(actor.position.z - 7.59) < 0.13, "shelf blocks player")
	for x in [-4.0,2.1]:
		await _place(Vector3(x,7.21,-6.85))
		await _press("forward", 35)
		_check(actor.position.z > -8.1 and actor.position.z < -7.45, "stop at panel %s" % x)
	for x in [-5.4,5.4]:
		await _place(Vector3(x,0.01,-1.52))
		await _press("forward", 35)
		_check(absf(actor.position.z + 2.2) < 0.21, "stop at vessel %s" % x)
	await _place(Vector3(-5.81,0.01,4.4), PI)
	var shop: Workshop = game.workshop
	var obstacle := shop.items[4]
	var start := obstacle.position
	_seed(obstacle, shop.bay.to_global(Vector3(7.2, 0.1, 1.48)))
	await _ticks(10)
	await _press("use")
	_check(not shop.gate and not shop._clear_door(), "tool blocks door pocket")
	_seed(obstacle, start)
	await _ticks(10)
	await _press("use")
	await _ticks(40)
	await _press("forward", 50)
	_check(game.workshop.gate and actor.position.z > 6.8, "open and cross threshold")


func _seed(body: CarryBody, pos: Vector3) -> void:
	body.global_transform = Transform3D(Basis.IDENTITY, pos)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false


func _objects() -> void:
	var fuse: CarryBody = game.workshop.items[4]
	for top: Vector3 in [Vector3(-7.36,8.14,4.8), Vector3(3,7.71,5.65),
			Vector3(-4.5,9.56,8.32), Vector3(-4,8.14,-8.19)]:
		_seed(fuse, top + Vector3.UP * 0.55)
		await _ticks(85)
		_check(fuse.position.y > top.y and fuse.position.y < top.y + 0.14,
			"fuse rests at %s on %s" % [fuse.position, top])
	var wrench: CarryBody = game.workshop.items[1]
	await _place(Vector3(1.94,7.21,5), PI)
	_seed(wrench, Vector3(1.63,8.6,5.89))
	wrench.take(1)
	await _ticks(45)
	await _press("throw_item")
	_check(wrench.holder == 0 and wrench.linear_velocity.z > 1, "throw towards lockers")
	var peak := wrench.position.z
	for tick in 60:
		await physics_frame
		peak = maxf(peak, wrench.position.z)
	_check(peak > 7.6 and peak < 8.15, "locker stops wrench at %s" % peak)
	await _place(Vector3(9.8,0.01,4.5))
	_seed(wrench, Vector3(10.11,1.4,3.61))
	wrench.take(1)
	await _press("forward", 268)
	_check(actor.position.y > 7.19 and wrench.position.y > 8 and wrench.holder == 1, "carry tool upstairs")
	await _press("drop_item")
	await _ticks(90)
	_check(wrench.holder == 0 and absf(wrench.position.y - 7.25) < 0.08, "drop on landing")


func _run() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start("solo")
	actor = game.workers[1]
	await _ticks(45)
	_geometry()
	if "--geometry-only" not in OS.get_cmdline_user_args():
		await _movement()
		await _objects()
	print("COLLISION checks=", checks, " failed=", failed)
	quit(1 if failed else 0)
