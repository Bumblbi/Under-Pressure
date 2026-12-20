extends SceneTree
## Exercise the same InputMap, UI, movement and scene as a regular session.

var failed := 0
var checks := 0
var game


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL ", description)
	else:
		print("OK ", description)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _tap(action: StringName) -> void:
	# Cooldown is wall-clock based, whereas --fixed-fps can run faster than realtime.
	if action == "use":
		while Time.get_ticks_msec() - game.session.commands[1].last_action < 160:
			await process_frame
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _move_mouse(delta: Vector2) -> void:
	# Captured Windows mouse events arrive at the window centre, over the reticle.
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(root.size) * 0.5
	motion.global_position = motion.position
	motion.relative = delta
	motion.screen_relative = delta
	Input.parse_input_event(motion)
	await _ticks(2)


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(root.size) * 0.5
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)
	await _ticks(3)


func _run() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _ticks(5)
	var ui: StationUI = game.ui
	for extent in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(1920, 1080)]:
		root.size = extent
		await process_frame
		var focused := root.gui_get_focus_owner()
		_check(focused is Button and ui.overlay.get_global_rect().encloses(focused.get_global_rect())
			and ui.overlay.get_global_rect().encloses(ui.message.get_global_rect()), "menu %s" % extent)
	_check(InputMap.action_get_events("sprint")[0].physical_keycode == KEY_SHIFT
		and InputMap.action_get_events("crouch")[0].physical_keycode == KEY_CTRL, "physical bindings")
	ui.scenario.select(ui.scenario.item_count-1)
	await _key(KEY_ENTER)
	await _ticks(6)
	_check(game.active and game.session.mode == "solo" and ui.hud.visible, "enter solo from menu")
	if not game.active:
		quit(1)
		return
	var actor: Technician = game.workers[1]
	_check(actor.camera.current and actor.is_on_floor(), "active FPS camera and grounded")
	if DisplayServer.get_name() == "headless":
		actor.set_look(Vector2(-0.2, 20.0))
		_check(is_equal_approx(actor.get_look().y, 1.52), "camera pitch clamp")
	else:
		await _move_mouse(Vector2(26, -1000))
		_check(actor.get_look().x < 0 and is_equal_approx(actor.get_look().y, 1.52), "mouse yaw and pitch clamp")
	actor.set_look(Vector2.ZERO)
	var p: Dictionary[String, WaterPart] = game.water.parts
	await _tap("use")
	_check(p.pump_a.setting == 0, "too far to toggle")
	Input.action_press("forward")
	await _ticks(20)
	_check(is_equal_approx(actor.velocity.z, -3.8), "walk")
	Input.action_press("sprint")
	await _ticks(10)
	_check(is_equal_approx(actor.velocity.z, -6.4), "sprint")
	Input.action_release("forward")
	Input.action_release("sprint")
	await _ticks(15)
	_check(InteractionTarget.in_sight(actor) == game.switch_target, "pump inside ray")
	await _tap("use")
	await _ticks(190)
	_check(p.pump_a.setting == 1 and p.g_header.pressure > 1 and p.city_n.flow > 0
		and p.tank.volume > 0, "pump feeds tank and city")
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(p.pump_a.setting == 0.75, "wheel reduces pump speed")
	await _key(KEY_TAB)
	_check(ui.panel.visible, "TAB opens flow diagram")
	await _key(KEY_F3)
	_check(ui.panel.visible and ui._diagnostics, "F3 opens live diagnostics")
	await _tap("use")
	_check(p.pump_a.setting == 0.75, "diagram blocks equipment input")
	await _key(KEY_ESCAPE)
	_check(not ui.panel.visible and not ui.overlay.visible, "ESC closes board")
	var prior_pressure: float = p.g_header.pressure
	await _tap("use")
	await _ticks(305)
	_check(p.pump_a.setting == 0 and p.g_header.pressure < prior_pressure and p.valve_t.flow < 0,
		"stopped pump, reserve reverses")
	for key in ["valve_n", "valve_s", "valve_t", "pump_b"]:
		var target: InteractionTarget = game.controls[key]
		actor.position = Vector3(target.get_parent().position.x, 0.01, 0.1)
		actor.set_look(Vector2(0, -0.22))
		await _ticks(3)
		var old: float = p[key].setting
		await _tap("use")
		_check(p[key].setting == 1.0 - old, "operate " + key)
	actor.set_look(Vector2.ZERO)

	actor.position = Vector3(-5.3, 0.01, 3)
	Input.action_press("crouch")
	Input.action_press("forward")
	await _ticks(56)
	Input.action_release("forward")
	Input.action_release("crouch")
	await _ticks(10)
	_check(actor.crouched and absf(actor.position.z - 1.2) < 0.2, "cannot stand under service pipe")
	Input.action_press("forward")
	await _ticks(42)
	Input.action_release("forward")
	_check(not actor.crouched and actor.position.z < 0, "stands after clearing pipe")
	actor.position = Vector3(5.3, 0.01, 3)
	await _ticks(12)
	Input.action_press("forward")
	await _ticks(13)
	await _tap("jump")
	await _ticks(15)
	_check(actor.position.y > 0.7, "jump apex")
	await _ticks(38)
	Input.action_release("forward")
	_check(actor.position.z < 0.6 and actor.is_on_floor(), "jump over barrier and land")

	actor.position = Vector3(1.35, 0.01, 3)
	await _ticks(10)
	actor.set_look(Vector2(0, -0.61))
	await _tap("use")
	_check(game.item.holder == 1, "pick up")
	game.item.take(2)
	_check(game.item.holder == 1, "no double grab")
	actor.set_look(Vector2.ZERO)
	await _ticks(55)
	_check(game.item.position.y > 1.1, "body follows the camera")
	await _tap("use")
	await _ticks(90)
	_check(game.item.holder == 0 and game.item.position.y < 0.45, "release and fall")

	var net: StationSession = game.session
	net._store_motion(1, Vector2(99, 50), Vector2(0, 30), false, false)
	_check(net.commands[1].move.length() <= 1.00001 and is_equal_approx(net.commands[1].look.y, 1.52),
		"host bounds input")
	net._store_motion(1, Vector2(NAN, 1), Vector2.ZERO, false, false)
	net._store_action(777, true, true, Vector2.ZERO)
	net._store_action(1, false, false, Vector2.ZERO, 15)
	_check(net.commands[1].adjust == 0, "reject invalid adjustment")
	_check(net.commands[1].move.is_finite() and not net.commands.has(777), "reject invalid input and unknown peer")
	await _key(KEY_ESCAPE)
	_check(ui.overlay.visible and not ui.hud.visible, "ESC opens menu")
	var before := actor.get_look()
	await _move_mouse(Vector2(-35, 40))
	_check(actor.get_look().is_equal_approx(before), "menu blocks mouse look")
	await _key(KEY_ESCAPE)
	_check(ui.hud.visible, "ESC resumes")
	await _move_mouse(Vector2(-35, 40))
	_check(root.gui_get_hovered_control() == null, "reticle passes mouse motion through HUD")
	if DisplayServer.get_name() != "headless":
		_check(actor.get_look().x > before.x and actor.get_look().y < before.y, "look resumes after ESC")
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _ticks(5)
	_check(current_scene != null and not current_scene.active and current_scene.ui.overlay.visible,
		"leave and reload menu")
	await _exercise()
	print("SOLO checks=", checks, " failed=", failed)
	quit(1 if failed else 0)


func _exercise() -> void:
	current_scene.ui._menu.get_child(4).pressed.emit()
	await _ticks(8)
	game = current_scene
	var s: StationSystems = game.systems
	_check(game.active and s.exercise and s.jammed[2], "exercise menu opens inherited scene")
	s.step(14.5)
	var actor: Technician = game.workers[1]
	actor.position = Vector3(0, 0, -0.5)
	actor.set_look(Vector2.ZERO)
	Input.action_press("right")
	await _ticks(11)
	Input.action_release("right")
	_check(actor.velocity.x < 2.5 and actor.velocity.x > 0.5, "wading slows actual character")
	await _key(KEY_F2)
	_check(game.ui.dispatch.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "open dispatch")
	await _key(KEY_7)
	_check(s.crack == 2, "unsafe service blocked from panel")
	game.session._store_order(1, 999)
	game.session._store_order(404, 2)
	_check(game.session.commands[1].order == 0 and not game.session.commands.has(404), "host rejects invalid panel command")
	for key in [KEY_6, KEY_1, KEY_4, KEY_5]:
		await _key(key)
		await _ticks(2)
	_check(s.grid.source == 1 and s.grid.running[0] and s.grid.running[1] and s.pumps[0].setting == 0,
		"keyboard stops motors and powers both drains")
	s.step(16.0)
	game.session.order(7)
	await _ticks(2)
	_check(s.crack == 2 and s.jammed[2] and s.flood.depth(0) < 0.001, "remote repair rejected even after drainage")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	game.ui._pause.get_child(1).pressed.emit()
	await _ticks(6)
	_check(not current_scene.exercise and not current_scene.active and current_scene.systems.flood.litres[0] == 0,
		"exercise leaves to fresh station")
