extends "res://tests/workshop.gd"
## Seed damage only. Every restoration uses real controls, bodies and ray tests.
var shift: WorkShift


func _drop_at(x: float) -> void:
	await _walk(Vector3(x,0,3.8),Vector3(x,1.3,5))
	await _tap("drop_item")
	await _ticks(60)


func _pipe(index: int) -> void:
	if index == 7:
		await _pickup(1)
	else:
		var goal := shop.items[1].position
		await _walk(goal + Vector3(0,-goal.y,1.56),goal)
		await _tap()
	_check(shop.held(1) == shop.items[1],"recover wrench from aisle")
	await _at("section")
	_check(not s.pipe_fitted and shop.held(1) == shop.items[1],"removed broken section")
	await _drop_at(5)
	await _pickup(index)
	await _at("section")
	_check(shop.pipe == index and s.pipe_fitted and not s.crack,"installed pipe %d" % index)


func _fuse(index: int) -> void:
	_check("отвёрткой" in game.shift_view._guide(s,shift,shop),"guide requests driver with drives off")
	await _pickup(2)
	await _at("fuse")
	_check(shop.cover and "пустой рукой" in game.shift_view._guide(s,shift,shop),"cover open and guide updated")
	await _drop_at(2.5)
	await _at("fuse")
	_check(shop.fuse == 0 and shop.held(1) and shop.held(1).damaged,"removed failed F1")
	_check("Установите" in game.shift_view._guide(s,shift,shop),"empty socket accepts replacement")
	await _drop_at(-5.0)
	await _pickup(index)
	await _at("fuse")
	_check(shop.fuse == index and s.fuse_ok and not shop.cover,"installed F1 %d" % index)


func _run() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.start("solo","",0)
	shop = game.workshop
	bay = shop.bay
	actor = game.workers[1]
	actor.set_process_unhandled_input(false)
	s = game.systems
	shift = game.shift
	shift.rng.seed = 770
	await _ticks(45)
	await _front("valve_t")
	await _front("pump_a")
	await _at("cabinet")
	await _ticks(40)
	await _at("rear")
	await _at("front")
	s.crack = 1
	await _ticks(10)
	_check(s.leak_rate > 0,"live leak")
	await _at("stop")
	await _pickup(3)
	await _at("section")
	await _front("pump_a")
	await _ticks(60)
	_check(s.clamped and s.leak_rate == 0 and s.pumps[0].flow > 0,"clamp holds under pressure")
	_check("Остановите" not in game.shift_view._guide(s,shift,shop),"clamp does not request another stop")
	await _at("stop")
	await _at("section")
	await _drop_at(-6)
	for i in 2:
		await _front("pump_a")
		await _ticks(100)
		if i == 0:
			await _pickup(1)
			await _walk(Vector3(-3.66,0,-1.92),Vector3(-3.66,1,-3))
			_check(shop.held(1) == shop.items[1],"wrench in hand before jet")
		s.crack = 2
		if i == 1:
			s.fuse_ok = false
		await _ticks(8)
		if i == 0:
			_check(actor.jet_cooldown > 0 and not shop.held(1),"jet dropped wrench")
		await _at("stop")
		await _ticks(60)
		if i == 1:
			_check(s.crack == 2 and shop.items[shop.fuse].damaged,"simultaneous rupture and F1")
			await _fuse(4)
		await _pipe(6+i)
		await _at("motors")
		_check(s.grid.motors,"motors enabled")
	await _front("pump_a")
	await _ticks(70)
	s.fuse_ok = false
	await _ticks(5)
	await _at("stop")
	await _fuse(5)
	await _at("motors")
	await _front("pump_a")
	await _ticks(100)
	_check(not shop.available("pipe") and not shop.available("fuse"),"all spares spent")
	_check(s.water.parts.city_n.flow > 0 and s.grid.motors,"service restored after two of each")
	if "--recover" in OS.get_cmdline_user_args():
		await _finish_recovered()
	else:
		await _exhaust()
	game.shift_view.sound.stop()
	await create_timer(0.15).timeout
	print("SPARES checks=",checks," failed=",failed)
	quit(int(failed > 0))


func _exhaust() -> void:
	s.crack = 2
	await _ticks(6)
	await _at("stop")
	await _ticks(60)
	_check("Используйте хомут" in game.shift_view._guide(s,shift,shop),"no spare section, keep broken pipe fitted")
	await _pickup(3)
	await _at("section")
	await _front("pump_a")
	await _ticks(70)
	_check(s.clamped and s.leak_rate > 0 and s.water.parts.city_n.flow > 0,"clamp limits rupture but does not seal")
	s.fuse_ok = false
	await _ticks(10)
	_check(not s.grid.motors,"third failure cuts drives")
	await _at("stop")
	_check(not s.grid.motors and "Целых вставок" in game.shift_view._guide(s,shift,shop),"third failed fuse blocks motors")
	for tick in 54001:
		shift.tick(s,1.0/60,1)
	await _ticks(4)
	_check(game.ui.report.visible and shift.verdict() == "ПОРАЖЕНИЕ","timer still settles without power")


func _finish_recovered() -> void:
	# Fast-forward only between interventions, keeping the real tool inventory.
	var interventions := 0
	while shift.phase == WorkShift.Phase.RUN:
		for i in 120:
			shift.tick(s,1.0/60,1)
			if true in s.failed or s.clogged or true in s.grid.tripped:
				break
		await _ticks(1)
		if true not in s.failed and not s.clogged and true not in s.grid.tripped:
			continue
		interventions += 1
		if interventions > 14:
			_check(false,"stalled recovery")
			return
		await _at("stop")
		if s.grid.tripped[1]:
			await _at("source")
			await _at("reset")
			await _at("source")
		if s.grid.tripped[0]:
			await _at("reset")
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
			_check(not s.clogged and true not in s.failed,"service with recovered driver")
			await _drop_at(2.5)
		await _front("pump_a")
	await _ticks(5)
	print("RECOVERED ",shift.orders," ",shift.completed," ",shift.assessment(shift.score()))
	_check(game.ui.report.visible and shift.orders == 15 and shift.score() >= shift.rules.pass,"shift viable after using all parts")
