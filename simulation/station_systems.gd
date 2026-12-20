class_name StationSystems
extends RefCounted
## Station-specific couplings. No networking, scene nodes or frame time.
const VALVES := ["valve_n", "valve_s", "valve_t"]
const RATED_BAR := 4.8
const FILTER_LIMIT := 0.12
const VERSION := 4
enum Order { NONE, TRANSFER, RESET, MOTORS, REAR, FRONT, STOP, SERVICE }
var water: WaterNetwork
var grid := StationPower.new()
var flood := FloodZones.new()
var pumps: Array[WaterPart] = []
var temperature := [22.0, 22.0]
var failed: Array[bool] = [false, false]
var jammed := [false, false, false]
var impacts := [0, 0, 0]
var strain := 0.0
var crack := 0
var leak_rate := 0.0
var clogged := false
var exercise := false


func _init(network: WaterNetwork) -> void:
	water = network
	pumps.assign([water.parts.pump_a, water.parts.pump_b])


func start_exercise() -> void:
	# Two districts isolated for maintenance. The remaining outlet seized shut.
	exercise = true
	for id in VALVES:
		water.set_setting(id, 0.0)
	jammed[2] = true
	for pump in pumps:
		water.set_setting(pump.spec.id, 1.0)


func adjust(id: String, value: float) -> void:
	var index := VALVES.find(id)
	if index >= 0:
		if jammed[index]:
			return
		var valve := water.parts[id]
		if valve.setting - value >= 0.75 and valve.inlet.pressure > 1.0:
			impacts[index] += 1
			valve.wear = minf(1.0, valve.wear + 0.2)
			jammed[index] = impacts[index] >= 3
	water.set_setting(id, value)


func service_ready() -> bool:
	return pumps[0].setting == 0 and pumps[1].setting == 0 and temperature.max() <= 50.0 \
		and maxf(flood.depth(0), flood.depth(1)) < StationPower.RESET


func command(order: int) -> void:
	match order:
		Order.TRANSFER:
			grid.toggle_source()
		Order.RESET:
			grid.reset_breaker(flood.depth(0))
		Order.MOTORS:
			if flood.depth(0) < StationPower.RESET or grid.motors:
				grid.motors = not grid.motors
		Order.REAR, Order.FRONT:
			var zone := order - Order.REAR
			grid.drains[zone] = not grid.drains[zone]
		Order.STOP:
			for pump in pumps:
				water.set_setting(pump.spec.id, 0.0)
		Order.SERVICE:
			if not service_ready():
				return
			failed.fill(false)
			jammed.fill(false)
			impacts.fill(0)
			crack = 0
			strain = 0.0
			clogged = false
			water.parts.filter.wear = 0.0
			water.parts.main.wear = 0.0
			for id in VALVES:
				water.parts[id].wear = 0.0
			for pump in pumps:
				pump.wear = 0.0
			exercise = false


func step(dt: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	var steps := ceili(dt / WaterNetwork.MAX_STEP)
	for i in steps:
		_tick(dt / steps)


func _tick(dt: float) -> void:
	grid.distribute(dt, pumps, failed, flood)
	var p := water.parts
	p.filter.blocked = clogged
	p.clean.leak_conductance = [0.0, 0.09, 2.4][crack]
	var last_spill := water.spilled
	var last_leak := water.leaked
	water.step(dt)
	leak_rate = (water.leaked - last_leak) / dt
	flood.step(dt, water.leaked - last_leak, water.spilled - last_spill, grid.running)
	grid.protect(flood)
	for i in 2:
		var pump := pumps[i]
		var on := pump.setting > 0.0 and not pump.blocked
		var heat := 0.0
		if on:
			var starvation := maxf(0.0, 1.0 - pump.flow / (pump.spec.max_flow * pump.setting * 0.6))
			heat = pump.setting * (1.1 + 8.0 * starvation)
		temperature[i] += dt * (heat - (temperature[i] - 22.0) * (0.045 if on else 0.13))
		if temperature[i] >= 95.0 or pump.wear >= 1.0:
			failed[i] = true
	if p.filter.wear >= FILTER_LIMIT:
		clogged = true
	if p.clean.pressure > RATED_BAR:
		strain += dt
	elif crack == 0:
		strain = maxf(0.0, strain - dt)
	if strain >= 2.0:
		crack = maxi(crack, 1)
	if strain >= 5.0:
		crack = 2


func balance_error() -> float:
	return water.initial_volume + water.supplied - water.delivered - water.stored() \
		- flood.litres[0] - flood.litres[1] - flood.drained


func snapshot() -> PackedFloat64Array:
	var g := grid
	var data := PackedFloat64Array([VERSION, g.source, int(g.tripped[0]), int(g.tripped[1]),
		int(g.motors), int(g.drains[0]), int(g.drains[1]), int(g.running[0]), int(g.running[1]),
		g.overload, g.load_kw, g.energy_kwh, int(g.wet_trip), flood.litres[0], flood.litres[1],
		flood.drained, flood.transfer, temperature[0], temperature[1], int(failed[0]), int(failed[1]),
		int(jammed[0]), int(jammed[1]), int(jammed[2]), impacts[0], impacts[1], impacts[2],
		strain, crack, leak_rate, int(clogged), int(exercise), int(pumps[0].blocked),
		int(pumps[1].blocked), int(water.parts.filter.blocked)])
	data.append_array(water.snapshot())
	return data


func apply_snapshot(data: PackedFloat64Array) -> bool:
	if data.size() <= 35 or data[0] != VERSION or data[1] not in [0.0, 1.0]:
		return false
	if not water.apply_snapshot(data.slice(35)):
		return false
	grid.source = int(data[1])
	grid.motors = bool(data[4])
	grid.overload = data[9]
	grid.load_kw = data[10]
	grid.energy_kwh = data[11]
	grid.wet_trip = bool(data[12])
	flood.drained = data[15]
	flood.transfer = data[16]
	for i in 2:
		grid.tripped[i] = bool(data[i + 2])
		grid.drains[i] = bool(data[i + 5])
		grid.running[i] = bool(data[i + 7])
		flood.litres[i] = data[i + 13]
		temperature[i] = data[i + 17]
		failed[i] = bool(data[i + 19])
		pumps[i].blocked = bool(data[i + 32])
	for i in 3:
		jammed[i] = bool(data[i + 21])
		impacts[i] = int(data[i + 24])
	strain = data[27]
	crack = int(data[28])
	leak_rate = data[29]
	clogged = bool(data[30])
	exercise = bool(data[31])
	water.parts.filter.blocked = bool(data[34])
	return true
