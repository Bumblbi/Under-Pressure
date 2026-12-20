extends SceneTree

const Order := StationSystems.Order
var checks := 0
var failed := 0


func _initialize() -> void:
	_cascade()
	_grid()
	_faults()
	_flood()
	_portable_limit()
	_stress()
	print("SYSTEMS checks=", checks, " failed=", failed)
	quit(1 if failed else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", label)
	else:
		print("OK ", label)


func _plant() -> StationSystems:
	var water := WaterNetwork.new()
	var error := water.configure(preload("res://simulation/station.tres"))
	assert(error.is_empty())
	return StationSystems.new(water)


func _cascade() -> void:
	var s := _plant()
	s.start_exercise()
	s.adjust("valve_t", 1.0)
	_check(s.water.parts.valve_t.setting == 0.0, "stuck outlet rejects command")
	s.step(5.5)
	_check(s.crack == 1 and s.leak_rate > 0 and s.flood.litres[0] > 0, "overpressure causes leak")
	s.step(4.0)
	_check(s.crack == 2 and s.leak_rate > 4 and s.flood.litres[1] > 0, "rupture spreads to entrance")
	s.step(5.0)
	_check(s.grid.wet_trip and s.grid.tripped[0] and not s.grid.motors and s.pumps[0].flow == 0,
		"wet protection disconnects motors and mains")
	s.command(Order.STOP)
	s.command(Order.RESET)
	s.repair("main")
	s.command(Order.MOTORS)
	_check(s.grid.tripped[0] and s.crack == 2 and not s.grid.motors, "wet interlocks")
	s.command(Order.REAR)
	s.command(Order.FRONT)
	s.step(1.0)
	_check(s.flood.drained == 0.0, "unpowered drains cannot remove water")
	s.command(Order.TRANSFER)
	s.step(1.0)
	_check(s.grid.load_kw == 2.4 and absf(s.flood.drained - 7) < 0.00001, "generator runs both drains")
	var late := _plant()
	var data := s.snapshot()
	_check(late.apply_snapshot(data) and late.snapshot() == data and absf(late.balance_error()) < 1e-5,
		"full incident restored for late client")
	_check(not late.apply_snapshot(data.slice(0, -1)) and late.snapshot() == data, "truncated incident rejected")
	s.step(18.0)
	_check(s.service_ready() and s.flood.litres.max() < 0.01 and absf(s.balance_error()) < 1e-5, "zones dry and accounted")
	s.repair("main")
	s.repair("valve_t")
	s.command(Order.TRANSFER)
	s.command(Order.RESET)
	s.command(Order.MOTORS)
	s.adjust("valve_n", 1.0)
	s.adjust("pump_a", 1.0)
	s.step(2.0)
	_check(s.grid.motors and not s.grid.tripped[0] and not s.jammed[2] and s.crack == 0
		and s.water.parts.city_n.flow > 0, "service and manual restart restore city")
	var saved := _plant()
	saved.start_exercise()
	saved.step(2.0)
	saved.adjust("valve_n", 1.0)
	saved.adjust("valve_s", 1.0)
	saved.step(15.0)
	_check(saved.crack == 0 and saved.water.leaked == 0.0, "opening outlets averts rupture")


func _grid() -> void:
	var s := _plant()
	s.adjust("pump_a", 1)
	s.command(Order.TRANSFER)
	s.step(1.0)
	_check(s.grid.overload > 0 and s.grid.load_kw == 4.0 and s.grid.energy_kwh > 0, "overload warning before trip")
	s.step(1.1)
	_check(s.grid.tripped[1] and s.grid.load_kw == 0 and s.pumps[0].flow == 0, "reserve overload trips breaker")
	s.adjust("pump_a", 0.5)
	s.command(Order.RESET)
	s.step(3.0)
	_check(not s.grid.tripped[1] and s.pumps[0].flow > 0, "reduced speed fits reserve")
	s.command(Order.MOTORS)
	s.step(0.1)
	_check(s.pumps[0].flow == 0 and s.grid.load_kw == 0, "motor board isolates load")
	s = _plant()
	s.adjust("pump_a", 1.0)
	s.adjust("pump_b", 1.0)
	s.flood.litres[1] = 15.0
	s.command(Order.FRONT)
	s.step(2.2)
	_check(s.grid.tripped[0] and not s.grid.tripped[1] and not s.grid.wet_trip, "drain and motors overload normal supply")


func _faults() -> void:
	var s := _plant()
	s.adjust("pump_a", 1.0)
	s.water.parts.filter.wear = StationSystems.FILTER_LIMIT - 0.0001
	s.step(2)
	_check(s.clogged and s.water.parts.filter.flow == 0, "throughput clogs worn cartridge")
	s.step(8)
	_check(s.temperature[0] > 70 and not s.failed[0], "temperature warning precedes failure")
	s.step(6)
	_check(s.failed[0] and s.pumps[0].flow == 0 and not s.failed[1], "hot motor fails independently")
	s.command(Order.STOP)
	s.repair("pump_a")
	_check(s.failed[0], "hot service rejected")
	s.step(14)
	s.repair("pump_a")
	s.repair("filter")
	s.adjust("pump_a", 1.0)
	s.step(3)
	_check(not s.failed[0] and not s.clogged and s.water.parts.filter.flow > 0, "cooldown and service")
	s.adjust("pump_b", 1.0)
	s.step(5)
	for i in 3:
		s.step(0.25)
		s.adjust("valve_n", 0.0)
		s.adjust("valve_n", 1.0)
	_check(s.jammed[0] and s.water.parts.valve_n.setting == 0.0, "three abrupt loaded closures jam valve")
	for i in 4:
		for j in 4:
			s.adjust("valve_s", 0.75 - j * 0.25)
		s.adjust("valve_s", 1.0)
	_check(not s.jammed[1], "gradual closure avoids damage")


func _flood() -> void:
	for initial in [[0.19, 0.05], [0.05, 0.19]]:
		var zones := FloodZones.new()
		zones.litres = [160 * initial[0], 130 * initial[1]]
		var inventory: float = zones.litres[0] + zones.litres[1]
		var gap := zones.depth(0) - zones.depth(1)
		var frames := 0
		while absf(gap) > 0.01 and frames < 300:
			zones.step(1.0 / 60.0, 0, 0, [false, false])
			frames += 1
			var after := zones.depth(0) - zones.depth(1)
			if after * gap < 0 or absf(after) > absf(gap):
				break
			gap = after
		_check(absf(gap) <= 0.01 and absf(zones.litres[0] + zones.litres[1] - inventory) < 1e-8,
			"14 cm to 1 cm in %.2f s, no overshoot or loss" % (frames / 60.0))
	var s := _plant()
	s.adjust("pump_a", 1)
	s.adjust("valve_n", 0)
	s.adjust("valve_s", 0)
	s.step(20)
	_check(s.water.spilled > 0 and s.flood.litres[1] > s.flood.litres[0] and s.flood.transfer < 0,
		"tank overflow spreads from entrance back to pump room")
	_check(absf(s.balance_error()) < 1e-5, "spill enters rooms exactly once")


func _portable_limit() -> void:
	var flood := FloodZones.new()
	var fixed: Array[bool] = [false, false]
	flood.step(1.0, 0, 0, fixed, 1)
	_check(flood.portable_rate == 0 and flood.drained == 0 and flood.litres == [0.0, 0.0], "dry portable has no flow")
	# Equal depths prevent transfer. Both pumps run out of water within this tick.
	flood.step(1.0, 1.6, 1.3, [true, false], 1)
	_check(flood.litres == [0.0, 0.0] and is_equal_approx(flood.portable_drained, 1.3)
		and is_equal_approx(flood.drained, 2.9), "final partial draw is limited by real volume")
	flood.step(1.0, 0, 0, fixed, 1)
	_check(flood.outflow == [0.0, 0.0] and flood.portable_rate == 0 and is_equal_approx(flood.drained, 2.9),
		"no phantom flow after dry-out")
	flood.step(1.0, 1.6, 1.3, [true, true], 0)
	_check(flood.litres == [0.0, 0.0] and is_equal_approx(flood.drained, 5.8)
		and is_equal_approx(flood.portable_rate, 1.6 * 2.0 / 5.5), "joint draw capped once, no negative zone")


func _stress() -> void:
	var s := _plant()
	s.start_exercise()
	var peak := 0.0
	var valid := true
	for i in 1200:
		if i >= 60 and i % 9 == 0:
			s.command(1 + (floori(i / 9.0) % 7))
		if i >= 60 and i % 7 == 0:
			s.adjust("pump_a", (i % 5) * 0.25)
			s.adjust("valve_n", (i % 3) * 0.5)
		s.step(0.25)
		var total: float = s.water.stored() + s.flood.litres[0] + s.flood.litres[1] + s.water.delivered + s.flood.drained
		peak = maxf(peak, absf(total - s.water.initial_volume - s.water.supplied))
		valid = valid and is_finite(total) and s.flood.litres.min() >= 0 and s.temperature.max() < 96
	_check(valid and peak < 0.00001, "300 s integrated inventory error %.10f L" % peak)
