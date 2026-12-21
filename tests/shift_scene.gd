extends "res://tests/workshop.gd"
## Accelerate only the 60 Hz simulation between operations. Actual input, tool and repair rules.
var shift: WorkShift


func _capture(label: String) -> void:
	if "--capture-shift" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://artifacts/shift-"+label+".png"))


func _run() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _ticks(8)
	await _capture("menu")
	game.ui._menu.get_child(1).pressed.emit()
	shop = game.workshop
	bay = shop.bay
	actor = game.workers[1]
	actor.set_process_unhandled_input(false)
	s = game.systems
	shift = game.shift
	shift.rng.seed = 770
	await _ticks(45)
	_check(shift.elapsed == 0 and game.shift_view.marker.visible, "prep waits for crew")
	await _capture("prep")
	await _front("valve_t")
	await _front("pump_a")
	_check(shift.phase == WorkShift.Phase.RUN and s.water.parts.valve_t.setting == 0, "real controls start clock")
	actor.position = Vector3(0,0.01,3)
	actor.set_look(Vector2.ZERO)
	await _ticks(42)
	await _capture("run")
	var fixes := 0
	var extra_steps := 0 if "--every-frame" in OS.get_cmdline_user_args() else 120
	var first := Engine.get_physics_frames()
	while shift.phase == WorkShift.Phase.RUN:
		for i in extra_steps:
			shift.tick(s, 1.0/60, 1)
			if true in s.failed or s.clogged or true in s.grid.tripped:
				break
		await _ticks(1)
		if true in s.failed or s.clogged or true in s.grid.tripped:
			fixes += 1
			if fixes > 14:
				_check(false,"stalled repair")
				break
			game.session.order(StationSystems.Order.STOP)
			await _ticks(3)
			if s.grid.tripped[1]:
				game.session.order(StationSystems.Order.TRANSFER)
				await _ticks(3)
			if true in s.grid.tripped:
				game.session.order(StationSystems.Order.RESET)
				await _ticks(3)
			if s.grid.source == 1:
				game.session.order(StationSystems.Order.TRANSFER)
				await _ticks(3)
			if true in s.failed or s.clogged:
				await _pickup(2)
				for i in 600:
					if s.service_ready():
						break
					await physics_frame
				if s.clogged:
					await _front("filter")
				for i in 2:
					if s.failed[i]:
						await _front(["pump_a","pump_b"][i])
				_check(not s.clogged and true not in s.failed, "driver serviced equipment")
				await _walk(Vector3(3.78,0,4.95),Vector3(3.78,1.4,7.2))
				await _tap("drop_item")
			await _front("pump_a")
	await _ticks(5)
	print("WORLD FRAMES ",Engine.get_physics_frames()-first)
	print("SOLO SHIFT ",shift.snapshot()," ",shift.verdict()," ",shift.score())
	_check(game.ui.report.visible and shift.elapsed == 900 and shift.orders == 15 and shift.score() >= shift.rules.pass, "full shift report")
	_check(shift.repairs > 0 and absf(s.balance_error()) < 0.00001,"recoveries and volume balance")
	await _capture("report")
	game.ui._again.pressed.emit()
	await _ticks(15)
	s = game.systems
	_check(game.shift.round_id == 2 and game.shift.elapsed == 0 and not game.ui.report.visible and not shop.held(1) and s.crack == 0 and not shop.gate and s.water.delivered < 1, "fresh restart")
	s.flood.litres = [8.0,6.5]
	actor.velocity = Vector3(3,0,0)
	await _ticks(5)
	_check(actor.velocity.x > 2.3,"shallow water slide")
	s.crack = 2
	s.adjust("pump_a",1.0)
	await _ticks(100)
	actor.position = Vector3(-3.64,0.02,-1.92)
	actor.velocity = Vector3.ZERO
	var wrench := shop.items[1]
	wrench.position = actor.position + Vector3(0.3,1.42,-0.89)
	wrench.take(1)
	await _ticks(4)
	_check(actor.jet_cooldown > 0 and actor.velocity.z > 3.5 and wrench.holder == 0,"jet knocks worker and releases held item")
	_check(game.shift_view.lamps[0].light_energy > 0 and game.shift_view.sound.stream != null,"warning light and audio source")
	s.flood.litres[0] = 40.0
	s.grid.tripped[1] = true
	await _ticks(3)
	_check(s.grid.wet_trip and "выберите резерв" in game.shift_view._guide(s,game.shift,shop),"wet mains directs to backup")
	game.session.order(StationSystems.Order.TRANSFER)
	await _ticks(4)
	_check("автомат резерва" in game.shift_view._guide(s,game.shift,shop),"reset selected backup only")
	game.session.order(StationSystems.Order.RESET)
	await _ticks(4)
	_check("Осушите зал" in game.shift_view._guide(s,game.shift,shop),"stay on backup while flooded")
	game.shift_view.sound.stop()
	await create_timer(0.15).timeout
	print("SHIFT SCENE checks=",checks," failed=",failed)
	quit(1 if failed else 0)
