extends SceneTree
## Exercise the same keyboard/mouse path in the stock cascade, without moving bodies by script.
var checks := 0
var failed := 0
var game
var actor: Technician
var pump: CarryBody
var station: StationSystems
var graphics := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _key(code: Key, held := 3) -> void:
	if code == KEY_E and game.session.mode != "join":
		while Time.get_ticks_msec() - game.session.commands[1].last_action < 160:
			await process_frame
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await _wait_frames(held)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await _wait_frames(5)


func _aim(goal: Vector3) -> void:
	var v := (goal - actor.camera.global_position).normalized()
	var look := Vector2(atan2(-v.x, -v.z), asin(v.y))
	if graphics:
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(root.size) / 2.0
		motion.global_position = motion.position
		motion.screen_relative = (actor.get_look() - look) / Technician.MOUSE_SENSITIVITY
		motion.relative = motion.screen_relative
		Input.parse_input_event(motion)
	else:
		actor.set_look(look)
	await _wait_frames(12)


func _log_sample() -> void:
	print("actor=", actor.position, " drain=", pump.position, " speed=", pump.linear_velocity.length(),
		" holder=", pump.holder, " on=", pump.powered, " zone=", station.portable_zone,
		" breakers=", station.grid.tripped, " water=", station.flood.litres, " out=", station.flood.drained,
		" leak=", station.leak_rate, " balance=", station.balance_error())


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", label)
		_log_sample()
	else:
		print("OK ", label)


func _capture(label: String) -> void:
	var args := OS.get_cmdline_user_args()
	if graphics and "--capture" in args:
		await RenderingServer.frame_post_draw
		var path := args[args.find("--capture") + 1] + "/" + label + ".png"
		print("Capture ", label, " ", root.get_texture().get_image().save_png(path))


func _sample(zone: int, frames: int, expected: float) -> void:
	var f := station.flood
	var before := f.drained
	var portable := f.portable_drained
	var matches := true
	var peak := 0.0
	for tick in frames:
		var old: float = f.litres[zone]
		var leaked := station.water.leaked
		var spilled := station.water.spilled
		await physics_frame
		var incoming := station.water.leaked - leaked if zone == 0 else station.water.spilled - spilled
		var cross_flow := f.transfer * (-1 if zone == 0 else 1)
		var predicted := old + incoming + (cross_flow - expected) / 60.0
		peak = maxf(peak, absf(station.balance_error()))
		matches = matches and absf(f.litres[zone] - predicted) < 1e-7
		for i in 2:
			var surface: MeshInstance3D = game.get_node("FloodView")._surfaces[i]
			var top := surface.global_transform * Vector3(0, surface.get_aabb().end.y, 0)
			matches = matches and absf(top.y - f.depth(i)) < 1e-6 and surface.visible == (f.depth(i) > 0)
	_check(matches and peak < 1e-5, "real volume and both meshes, peak error %.10f L" % peak)
	_check(absf(f.drained - before - expected * frames / 60.0) < 1e-6 and is_equal_approx(f.outflow[zone], expected),
		"zone %d total %.3f L in %d ticks" % [zone, f.drained - before, frames])
	_check(absf(f.portable_drained - portable - 2.0 * frames / 60.0) < 1e-6 and is_equal_approx(f.portable_rate, 2.0),
		"portable %.3f L in %d ticks" % [f.portable_drained - portable, frames])
	_log_sample()


func _run() -> void:
	if "--join" in OS.get_cmdline_user_args():
		await _release_client()
		return
	game = load("res://game/cascade.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	actor = game.workers[1]
	pump = game.workshop.items[Workshop.DRAIN]
	station = game.systems
	await _wait_frames(15)
	_check(not game.ui._prompt.visible, "no orientation banner at spawn")
	await _key(KEY_F2)
	await _key(KEY_1)
	await _wait_frames(132)
	await _key(KEY_1)
	await _wait_frames(900)
	await _key(KEY_6)
	await _key(KEY_F2)
	_log_sample()
	_check(station.grid.tripped == [true, true] and station.grid.load_kw == 0, "blackout through real overload and wet trip")
	await _key(KEY_D, 53)
	await _key(KEY_S, 116)
	await _aim(pump.global_position)
	_log_sample()
	await _key(KEY_E)
	await _wait_frames(25)
	await _key(KEY_F)
	_log_sample()
	_check(pump.powered and pump.holder == 1 and station.portable_zone == -1, "E and F in hand")
	await _key(KEY_Q)
	await _wait_frames(60)
	_check(pump.powered and not pump.holder and pump.position.y > 1 and station.portable_zone == -1
		and station.flood.drained == 0 and "поставьте на пол" in game.ui.dispatch.portable_reading(),
		"Q beside bench leaves pump on top, clear placement feedback")
	await _aim(pump.global_position)
	await _key(KEY_E)
	await _key(KEY_S, 41)
	await _wait_frames(20)
	await _key(KEY_Q)
	await _wait_frames(70)
	_log_sample()
	_check(pump.powered and not pump.holder and station.portable_zone == 1 and pump.position.y < 0.31,
		"powered on entrance floor")
	await _key(KEY_F2)
	_check(game.ui.dispatch.visible and "Вход" in game.ui.dispatch.portable_reading()
		and "2.00" in game.ui.dispatch.portable_reading(), "F2 reports real portable flow without power")
	await _sample(1, 120, 2.0)
	await _capture("drain-051")
	await _key(KEY_F3)
	_check(game.ui.panel.visible and game.ui.panel._drain == game.ui.dispatch.portable_reading(), "F3 matches F2")
	await _capture("drain-f3")
	await _key(KEY_F3)
	await _aim(pump.global_position)
	await _key(KEY_E)
	await _wait_frames(18)
	_check(pump.holder == 1 and station.portable_zone < 0 and station.flood.portable_rate == 0, "lifting stops extraction")
	await _aim(actor.camera.global_position + Vector3.FORWARD)
	await _key(KEY_A, 34)
	await _key(KEY_W, 160)
	await _wait_frames(20)
	await _key(KEY_Q)
	await _wait_frames(70)
	_log_sample()
	_check(station.portable_zone == 0 and pump.position.z < 0 and pump.powered, "carried to hall under blackout")
	await _sample(0, 60, 2.0)
	await _key(KEY_F2)
	await _key(KEY_1)
	await _key(KEY_2)
	_check(station.grid.source == 1 and not station.grid.tripped[1], "reserve restored")
	await _sample(0, 30, 2.0)
	await _key(KEY_4)
	await _sample(0, 30, 5.5)
	await _key(KEY_4)
	await _key(KEY_F2)
	await _aim(pump.global_position)
	await _key(KEY_E)
	await _wait_frames(15)
	await _key(KEY_F)
	await _aim(actor.camera.global_position + Vector3.FORWARD)
	await _wait_frames(18)
	await _key(KEY_Q)
	await _wait_frames(65)
	var total := station.flood.drained
	await _wait_frames(60)
	_check(not pump.powered and not pump.holder and station.portable_zone == -1 and station.flood.drained == total
		and station.flood.litres[0] > 0 and station.flood.portable_rate == 0, "F off on wet floor")
	await _aim(pump.global_position)
	await _key(KEY_E)
	await _wait_frames(18)
	await _key(KEY_F)
	await _aim(actor.camera.global_position + Vector3.FORWARD)
	await _wait_frames(18)
	await _key(KEY_Q)
	await _wait_frames(70)
	await _key(KEY_F2)
	await _key(KEY_4)
	await _key(KEY_5)
	for i in 300:
		if station.flood.depth(0) < 0.039:
			break
		await physics_frame
	await _key(KEY_4)
	await _key(KEY_5)
	await _key(KEY_1)
	await _key(KEY_2)
	_check(not station.grid.tripped[0] and station.grid.source == 0 and not station.grid.running.has(true), "mains restored")
	await _sample(0, 30, 2.0)
	print("PORTABLE checks=", checks, " failed=", failed)
	quit(1 if failed else 0)


## Unmodified Windows EXE runs the world as --host --cascade. No test RPCs or test code in the EXE.
func _release_client() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.active:
		await physics_frame
	var id: int = game.session.local_id
	actor = game.workers[id]
	pump = game.workshop.items[Workshop.DRAIN]
	station = game.systems
	await _key(KEY_F2)
	await _key(KEY_1)
	while not station.grid.tripped[1]:
		await physics_frame
	await _key(KEY_1)
	while not station.grid.tripped[0]:
		await physics_frame
	await _key(KEY_6)
	await _key(KEY_F2)
	await _wait_frames(60)
	_check(station.grid.tripped == [true, true] and station.grid.load_kw == 0, "EXE both supplies tripped")
	await _key(KEY_S, 68)
	await _wait_frames(18)
	await _aim(pump.global_position)
	await _key(KEY_E)
	await _wait_frames(24)
	_check(pump.holder == id, "client picked up drain")
	await _key(KEY_F)
	await _wait_frames(15)
	_check(pump.powered and pump.holder == id, "client switched on drain")
	await _key(KEY_Q)
	await _wait_frames(90)
	await _key(KEY_F2)
	_log_sample()
	_check(pump.powered and not pump.holder and station.portable_zone == 1
		and station.grid.tripped == [true, true] and not station.grid.running.has(true), "EXE registered pump in blackout")
	var f := station.flood
	var before := f.portable_drained
	var volume: float = f.litres[0] + f.litres[1]
	var leaked := station.water.leaked
	var start := station.water.elapsed
	await _wait_frames(124)
	var delta := station.water.elapsed - start
	var drawn := f.portable_drained - before
	var measured: float = volume + station.water.leaked - leaked - f.litres[0] - f.litres[1]
	_log_sample()
	_check(delta > 1 and absf(measured - drawn) < 1e-5 and absf(drawn - 2.0 * delta) < 1e-5
		and absf(station.balance_error()) < 1e-5, "EXE removed %.4f L in %.4f simulation seconds" % [drawn, delta])
	_check("2.00" in game.ui.dispatch.portable_reading() and "Вход" in game.ui.dispatch.portable_reading(), "EXE rate on client")
	await _capture("drain-win")
	await _key(KEY_F2)
	await _aim(pump.global_position)
	await _key(KEY_E)
	await _wait_frames(18)
	await _key(KEY_F)
	await _wait_frames(16)
	await _key(KEY_Q)
	await _wait_frames(80)
	var stopped := f.drained
	await _wait_frames(35)
	_check(not pump.powered and not pump.holder and station.portable_zone == -1 and f.drained == stopped
		and f.portable_rate == 0.0, "EXE pumping stops after F and Q")
	print("WIN PORTABLE checks=", checks, " failed=", failed)
	quit(1 if failed else 0)
