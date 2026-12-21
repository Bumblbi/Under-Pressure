extends SceneTree
## Two real peers. Only the server fast-forwards intervening 60 Hz simulation ticks.
var game
var deadline: int
var every_frame := "--every-frame" in OS.get_cmdline_user_args()


func _initialize() -> void:
	deadline = Time.get_ticks_msec()+(360000 if every_frame else 60000)
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > deadline:
		printerr("FAIL shift timeout")
		quit(1)
	return false


func _run() -> void:
	game = load("res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.active:
		await physics_frame
	var host: bool = game.session.mode == "host"
	var s: StationSystems = game.systems
	var shift: WorkShift = game.shift
	if host:
		shift.rng.seed = 7731
		s.adjust("valve_t",0)
		s.adjust("pump_a",1)
		for frame in 600:
			if every_frame:
				await physics_frame
			else:
				shift.tick(s,1.0/60,1)
		print("SHIFT READY")
		while not s.grid.drains[0]:
			await physics_frame
		print("CLIENT ORDER ACCEPTED")
		while shift.phase == WorkShift.Phase.RUN:
			if true in s.grid.tripped:
				s.command(StationSystems.Order.STOP)
				if not s.grid.tripped[s.grid.source]:
					s.command(StationSystems.Order.TRANSFER)
				s.command(StationSystems.Order.RESET)
				if s.grid.source and not s.grid.wet_trip:
					s.command(StationSystems.Order.TRANSFER)
			if s.crack or true in s.failed or s.clogged:
				s.command(StationSystems.Order.STOP)
				s.grid.drains.fill(true)
				for i in 600:
					if every_frame:
						await physics_frame
					else:
						shift.tick(s,1.0/60,2)
				if s.service_ready():
					for key in ["filter","pump_a","pump_b","main"]:
						if s.water.parts[key].blocked or (s.crack and key == "main"):
							s.repair(key)
			else:
				if not s.grid.motors:
					s.command(StationSystems.Order.MOTORS)
				s.adjust("pump_a",1)
				s.adjust("pump_b",1 if shift.rates.x+shift.rates.y > 4.15 else 0)
			for i in (0 if every_frame else 120):
				shift.tick(s,1.0/60,2)
			await physics_frame
	else:
		if shift == null or shift.elapsed < 10 or shift.title.is_empty():
			printerr("FAIL late join")
			quit(1)
			return
		print("JOINED AT ", shift.elapsed, " ",shift.title)
		game.session.order(StationSystems.Order.REAR)
		while shift.phase != WorkShift.Phase.DONE:
			await physics_frame
	while not game.ui.report.visible:
		await physics_frame
	print("RESULT ",shift.elapsed," ",shift.completed," ",shift.orders," ",shift.incidents," ",shift.repairs," ",shift.litres," ",shift.downtime," ",shift.score()," ",game.ui._result.text.get_slice("\n",0))
	if shift.orders != 15 or shift.elapsed != 900 or shift.score() < shift.rules.pass or game.ui._again.visible != host:
		printerr("FAIL settlement")
		quit(1)
		return
	if host:
		await create_timer(2.0 if every_frame else 0.65).timeout
		game.ui._again.pressed.emit()
	else:
		game._restart_shift()
		if game.shift.round_id != 1:
			printerr("FAIL client restarted")
			quit(1)
			return
		while game.shift.round_id == 1:
			await physics_frame
		game.session.order(StationSystems.Order.FRONT)
	if host:
		while not game.systems.grid.drains[1]:
			await physics_frame
	if game.shift.orders or game.ui.report.visible or game.shift.elapsed or game.shift.round_id != 2:
		printerr("FAIL network restart")
		quit(1)
		return
	if not await _boundary_reports(host):
		printerr("FAIL network grade")
		quit(1)
		return
	print("SHIFT NET PASS ",game.session.mode)
	quit()


# Only the host creates synthetic ledgers. The client must render each via normal snapshots.
func _boundary_reports(host: bool) -> bool:
	var serial := 2
	for high in [false, true]:
		for offset in [-1, 0, 1]:
			if host:
				if serial > 2:
					game._restart_shift()
				var ledger: WorkShift = game.shift
				ledger.phase = WorkShift.Phase.DONE
				ledger.elapsed = ledger.duration
				ledger.orders = 15
				ledger.completed = 12 if high else 7
				ledger.requested = 1000.0
				ledger.litres = (800.0 if high else 400.0) + offset * 0.000001
				ledger.downtime = 180.0
			while game.shift.round_id < serial or not game.ui.report.visible:
				await physics_frame
			var threshold := 0.80 if high else 0.48
			var line: String = game.ui._result.text.get_slice("\n", 0)
			var expected := "ПОБЕДА   /   80,0" if high else "ЧАСТИЧНЫЙ УСПЕХ   /   48,0"
			if offset < 0:
				expected = "ЧАСТИЧНЫЙ УСПЕХ   /   79,9" if high else "ПОРАЖЕНИЕ   /   47,9"
			print("BOUNDARY ", serial, " ", game.shift.score(), " ", line)
			if game.shift.round_id != serial or signf(game.shift.score() - threshold) != offset or line != expected + " из 100":
				return false
			serial += 1
			if host:
				await create_timer(0.65).timeout
	return true
