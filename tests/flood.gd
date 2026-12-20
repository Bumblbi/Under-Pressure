extends SceneTree
## Measure the real CharacterBody, water mesh and commands in the playable hall.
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
		printerr("FAIL ", label)
	else:
		print("OK ", label)


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _open(path: String) -> void:
	if game:
		game.queue_free()
		await _ticks(3)
	game = load(path).instantiate()
	root.add_child(game)
	current_scene = game
	if not game.active:
		game.start("solo")
	actor = game.workers[1]
	await _ticks(5)


func _run() -> void:
	await _open("res://game/cascade.tscn")
	var s: StationSystems = game.systems
	var f := s.flood
	var rises := 0
	var falls := 0
	var matches := true
	var conserved := true
	var peak := 0.0
	for tick in 1500:
		if tick == 930:
			for order in [6, 1, 4, 5]:
				game.ui.dispatch.ordered.emit(order)
				await physics_frame
		var before := f.depth(0)
		var loss := s.water.leaked
		var drained := f.drained
		await physics_frame
		var net := s.water.leaked - loss - f.transfer / 60.0
		if f.drained == drained and net > 1e-8:
			rises += 1
			conserved = conserved and f.depth(0) > before and absf((f.depth(0) - before) * 160 - net) < 1e-7
		if s.grid.running[0] and before > 0.002 and net < 3.5 / 60:
			falls += 1
			conserved = conserved and f.depth(0) < before
		peak = maxf(peak, absf(s.balance_error()))
		for i in 2:
			var surface: MeshInstance3D = game.get_node("FloodView")._surfaces[i]
			var top := surface.global_transform * Vector3(0, surface.get_aabb().end.y, 0)
			matches = matches and surface.visible == (f.depth(i) > 0) and absf(top.y - f.depth(i)) < 1e-6
	_check(matches, "both visible mesh bounds match depths over 1500 frames")
	_check(rises > 400 and falls > 200 and conserved, "positive net %d rising, drainage %d falling" % [rises, falls])
	_check(peak < 1e-5 and f.depth(0) < 0.001 and f.depth(1) < 0.001, "cascade drained with balance %.10f L" % peak)
	await _open("res://game/station_test.tscn")
	s = game.systems
	f = s.flood
	var dry := await _motion()
	var prev := dry
	for h in [0.001, 0.01, 0.04, 0.15]:
		f.litres = [160 * h, 130 * h]
		var measured := await _motion()
		for i in 4:
			_check(measured[i] < prev[i] and measured[i] > 0, "depth %.3f %s" % [h, ["walk", "run", "crouch", "jump"][i]])
		prev = measured
	for order in [4, 5]:
		game.ui.dispatch.ordered.emit(order)
		await _ticks(2)
	await _ticks(460)
	var restored := await _motion()
	_check(restored.is_equal_approx(dry), "full dry movement and jump recovered")
	for order in [4, 5]:
		game.ui.dispatch.ordered.emit(order)
		await _ticks(2)
	f.litres = [25.6, 0.0]
	actor.position = Vector3(0, 0, 1.15)
	actor.set_look(Vector2.ZERO)
	Input.action_press("forward")
	await _ticks(10)
	var start := actor.position.z
	await _ticks(6)
	var mid := actor.position.z
	await _ticks(17)
	var end := actor.position.z
	await _ticks(6)
	Input.action_release("forward")
	_check(mid > 0 and end < 0 and start - mid > end - actor.position.z + 0.06, "walk across real zone boundary")
	await _open("res://game/station_test.tscn")
	await _use("pump_a")
	game.ui.dispatch.ordered.emit(1)
	await _ticks(135)
	_check(game.systems.grid.tripped[1] and game.water.parts.pump_a.flow == 0, "overloaded generator trips in hall")
	game.ui.dispatch.ordered.emit(1)
	await _ticks(3)
	await _use("pump_b")
	await _ticks(300)
	for i in 5:
		await _use("valve_n")
	_check(game.systems.jammed[0] and game.water.parts.valve_n.setting == 0, "three abrupt loaded closures jam real valve")
	print("FLOOD checks=", checks, " failed=", failed)
	quit(1 if failed else 0)


func _use(id: String) -> void:
	var target: InteractionTarget = game.controls[id]
	actor.position = Vector3(target.get_parent().position.x, 0.01, 0.1)
	actor.set_look(Vector2(0, -0.22))
	await _ticks(4)
	while Time.get_ticks_msec() - game.session.commands[1].last_action < 155:
		await process_frame
	Input.action_press("use")
	await _ticks(2)
	Input.action_release("use")


func _motion() -> Vector4:
	var result := Vector4.ZERO
	for mode in 3:
		actor.position = Vector3(-2, 0, 3)
		await _ticks(5)
		Input.action_press("right")
		if mode == 1:
			Input.action_press("sprint")
		if mode == 2:
			Input.action_press("crouch")
		await _ticks(16)
		var x := actor.position.x
		await _ticks(12)
		result[mode] = (actor.position.x - x) * 5
		for action in ["right", "sprint", "crouch"]:
			Input.action_release(action)
		await _ticks(14)
	var y := actor.position.y
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	for i in 50:
		result.w = maxf(result.w, actor.position.y - y)
		await physics_frame
	print("depth %.5f walk/run/crouch/apex " % game.systems.flood.depth(1), result)
	return result
