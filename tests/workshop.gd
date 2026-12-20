extends SceneTree
## Use the production colliders, items, camera and InputMap, with deterministic starting poses.
var game
var actor: Technician
var shop: Workshop
var bay: ServiceBay
var s: StationSystems
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("OK ", label)
	else:
		failed += 1
		printerr("FAIL ", label, " actor ", actor.position, " holding ", shop.held(1))


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _tap(action := "use") -> void:
	while Time.get_ticks_msec() - game.session.commands[1].last_action < 155:
		await process_frame
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(2)


func _walk(at: Vector3, focus: Vector3) -> void:
	# Leave the held body dynamic as the test moves between stations.
	var start := actor.position
	var steps := maxi(1, ceili(start.distance_to(at) / 0.075))
	for i in steps:
		var ratio := float(i + 1) / steps
		actor.position = start.lerp(at, ratio)
		var d := focus - actor.camera.global_position
		var goal := atan2(-d.x, -d.z)
		actor.set_look(Vector2(lerp_angle(actor.rotation.y, goal, 0.17), 0.0))
		await physics_frame
	await _ticks(6)
	var delta := focus - actor.camera.global_position
	actor.set_look(Vector2(atan2(-delta.x, -delta.z), asin(delta.normalized().y)))
	await _ticks(16)


func _pickup(index: int) -> void:
	var body := shop.items[index]
	var goal := body.global_position
	await _walk(Vector3(goal.x, 0, goal.z - 1.86), goal)
	var sight := InteractionTarget.in_sight(actor, shop.held(1))
	print("AIM expected=", body.name," target=",sight.get_parent().name if sight else "none"," at=",body.global_position)
	await _tap()
	_check(shop.held(1) == body, "pick up %s %d" % [body.kind, index])


func _at(key: String) -> void:
	var goal: Vector3 = bay.targets[key].get_parent().global_position
	await _walk(Vector3(goal.x, 0, 5.18 if key != "door" else 4.12), goal)
	await _tap()


func _front(key: String) -> void:
	var goal: Vector3 = game.controls[key].get_parent().global_position
	goal.y = 1.24
	await _walk(Vector3(goal.x, 0, -0.02 if key != "filter" else -1.32), goal)
	await _tap()


func _run() -> void:
	game = load("res://game/cascade.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	shop = game.workshop
	bay = shop.bay
	actor = game.workers[1]
	# The test sets its own look. Ignore physical mouse input during graphical replay.
	actor.set_process_unhandled_input(false)
	s = game.systems
	await _ticks(45)
	s.step(15)
	await _at("cabinet")
	await _ticks(28)
	_check(shop.cabinet and bay.shutter.position.y > 2.92, "open cabinet")
	await _at("stop")
	_check(s.pumps[0].setting == 0 and s.pumps[1].setting == 0, "red stop button")
	await _at("source")
	_check(s.grid.source == 1, "transfer lever")
	await _at("rear")
	await _at("front")
	_check(s.grid.running[0] and s.grid.running[1], "dual drain levers")
	s.step(16.0)
	_check(s.service_ready(), "dry and cool")
	await _at("source")
	await _at("reset")
	_check(not s.grid.tripped[0], "breaker button")
	await _pickup(1)
	await _front("valve_t")
	_check(not s.jammed[2] and s.crack == 2, "wrench frees only targeted valve")
	await _at("section")
	_check(not s.pipe_fitted and bay.section_shape.disabled and shop.items[10].damaged and not shop.items[10].stowed, "damaged pipe removed")
	await _tap("drop_item")
	await _pickup(6)
	await _at("section")
	_check(s.pipe_fitted and not bay.section_shape.disabled and s.crack == 0 and shop.pipe == 6 and not shop.held(1), "replacement installed")
	await _at("motors")
	_check(s.grid.motors, "motor lever")
	await _front("valve_n")
	await _front("pump_a")
	await _ticks(100)
	_check(s.water.parts.city_n.flow > 0.1 and not s.exercise, "solo city supply restored")
	s.adjust("pump_b", 1.0)
	s.adjust("pump_a", 1.0)
	s.flood.litres[1] = 15.0
	s.step(2.2)
	await _ticks(2)
	_check(s.grid.tripped[0] and not s.fuse_ok and shop.items[11].damaged, "mains overload blows installed fuse")
	await _at("stop")
	await _at("reset")
	s.step(5)
	_check(not s.grid.tripped[0] and not s.grid.motors and not s.fuse_ok, "reset does not repair fuse")
	s.clogged = true
	s.failed[1] = true
	await _pickup(2)
	await _front("filter")
	_check(not s.clogged and s.failed[1], "driver clears filter only")
	await _front("pump_b")
	_check(not s.failed[1], "driver repairs failed drive")
	await _at("fuse")
	_check(shop.cover, "driver removes cover")
	await _tap("drop_item")
	await _at("fuse")
	_check(not shop.fuse and not s.fuse_ok and shop.held(1) == shop.items[11], "extract fuse")
	await _ticks(20)
	await _at("fuse")
	_check(not shop.fuse and not s.fuse_ok and shop.cover and shop.held(1) == shop.items[11]
		and shop.items[11].damaged and "Нужна целая вставка" in game.ui._prompt.text,
		"damaged F1 rejected by socket and stays in hand")
	await _tap("throw_item")
	await _ticks(4)
	_check(shop.items[11].holder == 0 and shop.items[11].linear_velocity.length() > 0.5, "throw released body")
	await _at("motors")
	_check(not s.grid.motors, "open circuit blocks start")
	await _pickup(4)
	await _at("fuse")
	_check(s.fuse_ok and shop.fuse == 4, "spare fuse in socket")
	s.crack = 1
	await _pickup(3)
	await _at("section")
	_check(s.clamped and s.leak_rate == 0 and shop.items[3].stowed, "clamp attached")
	await _at("section")
	_check(not s.clamped and shop.held(1) == shop.items[3], "clamp extracted")
	await _tap("drop_item")
	await _pickup(9)
	await _tap("tool_power")
	_check(shop._power_light.visible, "flashlight follows user")
	await _tap("drop_item")
	_check(not shop._power_light.visible, "lamp off on release")
	await _pickup(8)
	await _tap("tool_power")
	await _tap("drop_item")
	await _ticks(100)
	s.flood.litres[1] = 8.0
	s.grid.drains.fill(false)
	var before := s.flood.drained
	await _ticks(30)
	_check(s.portable_zone == 1 and absf(s.flood.drained - before - 1.0) < 0.02, "portable drain accounts for one litre")
	await _at("door")
	await _ticks(38)
	_check(shop.gate and bay.door.position.x > 7.3, "service door opens")
	actor.position = Vector3(-5.81, 0, 6.1)
	await _ticks(2)
	_check(not shop._clear_door(), "occupied threshold blocks closing")
	_check(not shop.receive(PackedFloat32Array(), shop.pack_state()), "short packet rejected")
	var count := shop.items.size()
	_check(count == 12 and shop._claim("test", 1) and not shop._claim("test", 2), "single winner per component")
	print("WORKSHOP checks=", checks, " failed=", failed)
	quit(1 if failed else 0)
