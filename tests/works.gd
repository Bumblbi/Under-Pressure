extends SceneTree
var game
var actor: Technician
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("OK " if ok else "FAIL ", label, " ", actor.position)
	if not ok:
		errors += 1


func _walk(action: String, axis: int, limit: float, sign_dir: int) -> void:
	actor.set_look(Vector2.ZERO)
	Input.action_press(action)
	for tick in 420:
		if sign_dir * (actor.position[axis] - limit) >= 0:
			break
		await physics_frame
	Input.action_release(action)
	for tick in 12:
		await physics_frame


func _run() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start("solo")
	actor = game.workers[1]
	for side in [-1, 1]:
		actor.position = Vector3(6 * side, 0.02, 4.5)
		await _walk("left" if side < 0 else "right", 0, 9.56 * side, side)
		_check(absf(actor.position.x) > 9, "lower landing")
		await _walk("forward", 2, -7.46, -1)
		_check(actor.position.y > 7.19 and actor.position.z < -7, "climb")
		await _walk("left" if side > 0 else "right", 0, 6 * side, -side)
		_check(absf(actor.position.x) < 7, "deck entrance")
		await _walk("left" if side < 0 else "right", 0, 9.56 * side, side)
		await _walk("back", 2, 4.36, 1)
		_check(actor.position.y < 0.02 and actor.position.z > 4, "descent")
	for side in [-1, 1]:
		actor.position = Vector3(4*side, 7.21, -2.0)
		await _walk("back", 2, 3.3, 1)
		_check(actor.position.z > 3, "room passage")
	actor.position = Vector3(-4, 7.21, -4.23)
	actor.set_look(Vector2(0,-0.35))
	game.systems.adjust("pump_a", 1.0)
	for i in 12:
		await physics_frame
	Input.action_press("use")
	await physics_frame
	await physics_frame
	Input.action_release("use")
	_check(game.systems.pumps[0].setting == 0, "dispatch uses common STOP")
	_check(FloodZones.zone_at(Vector3(9.7, 0, 4)) == -1 and FloodZones.zone_at(actor.position) == -1, "dry stair and office")
	actor.position = Vector3(2.1, 7.21, -4.23)
	for tick in 14:
		await physics_frame
	while Time.get_ticks_msec() - game.session.commands[1].last_action < 160:
		await process_frame
	Input.action_press("use")
	await physics_frame
	await physics_frame
	Input.action_release("use")
	_check(game.systems.grid.source == 1, "electrical room operates existing transfer switch")
	for id in range(2, 5):
		game.session.commands[id] = StationSession.Command.new()
		game._spawn_host_side(id)
	for id in range(1, 5):
		game.workers[id].position = Vector3([-10.35, -9.25, 9.25, 10.35][id-1], 0.01, 4.5)
	actor.set_look(Vector2.ZERO)
	Input.action_press("forward")
	for tick in 292:
		for id in range(2, 5):
			game.session._store_motion(id, Vector2.UP, Vector2.ZERO, false, false)
		await physics_frame
	Input.action_release("forward")
	for id in range(1, 5):
		var pos: Vector3 = game.workers[id].position
		_check(pos.y > 7.18 and pos.z < -6.6, "crew %d at landing %s" % [id, pos])
	print("WORKS failed=", errors)
	quit(1 if errors else 0)
