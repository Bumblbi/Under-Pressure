class_name StationSystems
extends RefCounted
## Station-specific couplings. No networking, scene nodes or frame time.
const VALVES := ["valve_n", "valve_s", "valve_t"]
const RATED_BAR := 4.8
const FILTER_LIMIT := 0.12
const VERSION := 6
const HEADER_SIZE := 43
enum Order { NONE, TRANSFER, RESET, MOTORS, REAR, FRONT, STOP }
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
var portable_zone := -1
var pipe_fitted := true
var fuse_ok := true
var clamped := false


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
			if (flood.depth(0) < StationPower.RESET and fuse_ok and pipe_fitted) or grid.motors:
				grid.motors = not grid.motors
		Order.REAR, Order.FRONT:
			var zone := order - Order.REAR
			grid.drains[zone] = not grid.drains[zone]
		Order.STOP:
			for pump in pumps:
				water.set_setting(pump.spec.id, 0.0)


## Caller validates the tool and the physical installation, simulation owns the repair.
func repair(key: String) -> bool:
	if not service_ready():
		return false
	if key in VALVES:
		var i := VALVES.find(key)
		jammed[i] = false
		impacts[i] = 0
	elif key in ["pump_a", "pump_b"]:
		failed[0 if key == "pump_a" else 1] = false
	elif key == "filter":
		clogged = false
	elif key == "main":
		pipe_fitted = true
		crack = 0
		strain = 0.0
	else:
		return false
	water.parts[key].wear = 0.0
	if crack == 0 and true not in jammed and pipe_fitted:
		exercise = false
	return true


func step(dt: float) -> void:
	if not is_finite(dt) or dt <= 0.0:
		return
	var steps := ceili(dt / WaterNetwork.MAX_STEP)
	for i in steps:
		_tick(dt / steps)


func _tick(dt: float) -> void:
	if not pipe_fitted or not fuse_ok:
		grid.motors = false
	var mains_was_live: bool = not grid.tripped[0]
	grid.distribute(dt, pumps, failed, flood)
	if mains_was_live and grid.tripped[0] and not grid.wet_trip:
		fuse_ok = false
		grid.motors = false
	var p := water.parts
	p.filter.blocked = clogged
	p.main.blocked = not pipe_fitted
	p.clean.leak_conductance = [0.0, 0.09, 2.4][crack]
	if clamped:
		p.clean.leak_conductance = 0.09 if crack == 2 else 0.0
	var last_spill := water.spilled
	var last_leak := water.leaked
	water.step(dt)
	leak_rate = (water.leaked - last_leak) / dt
	flood.step(dt, water.leaked - last_leak, water.spilled - last_spill, grid.running, portable_zone)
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
	if p.clean.pressure > RATED_BAR and pipe_fitted and not clamped:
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
		int(pumps[1].blocked), int(water.parts.filter.blocked), portable_zone,
		int(pipe_fitted), int(fuse_ok), int(clamped),
		flood.outflow[0], flood.outflow[1], flood.portable_drained, flood.portable_rate])
	data.append_array(water.snapshot())
	return data


func apply_snapshot(data: PackedFloat64Array) -> bool:
	if data.size() <= HEADER_SIZE or data[0] != VERSION or data[1] not in [0.0, 1.0] \
			or data[35] not in [-1.0, 0.0, 1.0]:
		return false
	if not water.apply_snapshot(data.slice(HEADER_SIZE)):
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
	portable_zone = int(data[35])
	pipe_fitted = bool(data[36])
	fuse_ok = bool(data[37])
	clamped = bool(data[38])
	flood.outflow[0] = data[39]
	flood.outflow[1] = data[40]
	flood.portable_drained = data[41]
	flood.portable_rate = data[42]
	return true
