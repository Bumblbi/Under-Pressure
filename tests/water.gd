extends SceneTree
## Independent fixtures for flow direction, conservation and actuator behavior.

const STATION: WaterLayout = preload("res://simulation/station.tres")
const EPS := 0.00001
const VALVES := ["valve_n", "valve_s", "valve_t"]

var checks := 0
var failed := 0


func _initialize() -> void:
	_closed_loop()
	_branches()
	_station()
	_blockage()
	_snapshots()
	_stress()
	_invalid_layouts()
	print("WATER checks=", checks, " failed=", failed)
	quit(1 if failed else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL ", label)
	else:
		print("OK ", label)


func _network(layout: WaterLayout) -> WaterNetwork:
	var water := WaterNetwork.new()
	var error := water.configure(layout)
	if not error.is_empty():
		_check(false, "fixture configuration: " + error)
		return null
	return water


func _add(layout: WaterLayout, id: String, kind: WaterSpec.Kind,
		from_id := "", to_id := "") -> WaterSpec:
	var spec := WaterSpec.new()
	spec.id = id
	spec.kind = kind
	spec.from_id = from_id
	spec.to_id = to_id
	spec.compliance = 1.0
	spec.resistance = 1.0
	spec.max_flow = 10.0
	spec.setting = 1.0
	spec.wear_rate = 0.0
	layout.components.append(spec)
	return spec


func _closed_loop() -> void:
	var layout := WaterLayout.new()
	_add(layout, "a", WaterSpec.Kind.JUNCTION).initial_volume = 6.0
	_add(layout, "b", WaterSpec.Kind.JUNCTION)
	_add(layout, "c", WaterSpec.Kind.JUNCTION)
	_add(layout, "ab", WaterSpec.Kind.PIPE, "a", "b")
	_add(layout, "bc", WaterSpec.Kind.PIPE, "b", "c")
	_add(layout, "ca", WaterSpec.Kind.PIPE, "c", "a")
	var water := _network(layout)
	if not water:
		return
	water.step(1.0 / 60.0)
	_check(water.parts["ab"].flow > 0 and water.parts["ca"].flow < 0, "bidirectional pipe flow")
	for i in 12:
		water.step(1.0)
	var level := true
	for id in ["a", "b", "c"]:
		level = level and absf(water.parts[id].volume - 2.0) < EPS
	_check(level and absf(water.parts["bc"].flow) < EPS, "isolated loop equalizes")
	_check(absf(water.stored() - 6.0) < EPS and water.supplied == 0.0
		and water.delivered == 0.0 and water.spilled == 0.0, "loop retains all water")


func _branches() -> void:
	var layout := WaterLayout.new()
	_add(layout, "inlet", WaterSpec.Kind.SOURCE, "", "fork").head = 4.0
	_add(layout, "fork", WaterSpec.Kind.JUNCTION)
	for id in ["east", "west"]:
		_add(layout, id, WaterSpec.Kind.JUNCTION)
		_add(layout, "to_" + id, WaterSpec.Kind.VALVE, "fork", id)
		var sink := _add(layout, "load_" + id, WaterSpec.Kind.CONSUMER, id)
		sink.demand = 8.0
		sink.amplitude = 0.0
	var water := _network(layout)
	if not water:
		return
	for i in 18:
		water.step(1.0)
	var baseline := water.parts["to_east"].flow
	_check(baseline > 0.0 and absf(baseline - water.parts["to_west"].flow) < EPS,
		"identical branches split flow equally")
	water.set_setting("to_west", 0.0)
	for i in 18:
		water.step(1.0)
	_check(water.parts["to_west"].flow == 0 and water.parts["to_east"].flow > baseline,
		"closing one branch redistributes flow to the other")
	_check(absf(water.balance_error()) < EPS, "branch balance")
	layout.components.back().demand = 0.1
	var low := _network(layout)
	if not low:
		return
	for i in 18:
		low.step(1.0)
	_check(low.parts["load_west"].flow > 0.0 and low.parts["load_west"].flow <= 0.1 + EPS
		and low.parts["load_east"].flow > baseline, "low demand frees supply for the other branch")


func _station() -> void:
	var water := _network(STATION)
	var other := _network(STATION)
	if not water or not other:
		return
	var p := water.parts
	water.set_setting("pump_a", 1.0)
	other.set_setting("pump_a", 0.5)
	for i in 6:
		water.step(0.5)
		other.step(0.5)
	_check(p["header"].pressure > other.parts["header"].pressure, "pump speed affects pressure")
	_check(p["pump_a"].setting == 1.0 and p["pump_a"].spec.setting == 0.0
		and other.parts["pump_a"].setting == 0.5, "instances isolate state from shared resources")
	_check(p["filter"].flow > 0.0 and p["header"].pressure > p["clean"].pressure,
		"filter causes a pressure drop under load")
	_check(absf(p["g_header"].pressure - p["header"].pressure) < EPS
		and absf(p["g_n"].pressure - p["north"].pressure) < EPS, "gauges read their own nodes")
	water.set_setting("valve_n", 0.0)
	water.set_setting("valve_s", 0.0)
	water.set_setting("pump_b", 1.0)
	for i in 60:
		water.step(1.0)
	_check(water.spilled > 0 and p["tank"].overflow > 0
		and absf(p["tank"].volume - p["tank"].spec.capacity) < EPS, "full tank spills excess")
	_check(absf(water.balance_error()) < EPS, "overflow included in mass balance")
	var full := p["tank"].volume
	water.set_setting("pump_a", 0.0)
	water.set_setting("pump_b", 0.0)
	water.set_setting("valve_n", 1.0)
	water.set_setting("valve_s", 1.0)
	for i in 10:
		water.step(0.5)
	_check(p["pump_a"].flow == 0.0 and p["pump_b"].flow == 0.0, "stopped pumps block backflow")
	_check(p["tank"].volume < full and p["tank"].overflow == 0, "tank supplies city after shutdown")


func _blockage() -> void:
	var water := _network(STATION)
	if not water:
		return
	for id in VALVES:
		water.set_setting(id, 0.0)
	water.set_setting("pump_a", 1.0)
	water.step(15.0)
	var motor := water.parts["pump_a"]
	var before := motor.wear
	water.step(1.0)
	_check(water.parts["header"].pressure > 5.0 and motor.flow < EPS
		and water.delivered == 0.0, "closed outlets build pressure and stop delivery")
	_check(motor.wear - before > 2.9 * motor.spec.wear_rate,
		"blocked pump wears faster than rated load")
	var dry := WaterLayout.new()
	_add(dry, "in", WaterSpec.Kind.JUNCTION)
	_add(dry, "out", WaterSpec.Kind.JUNCTION)
	_add(dry, "pump", WaterSpec.Kind.PUMP, "in", "out")
	var empty := _network(dry)
	if empty:
		empty.step(2.0)
		_check(empty.stored() == 0.0 and empty.parts["pump"].flow == 0.0,
			"dry pump cannot create water")
	var filter_test := WaterLayout.new()
	_add(filter_test, "high", WaterSpec.Kind.JUNCTION).initial_volume = 2.0
	_add(filter_test, "low", WaterSpec.Kind.JUNCTION)
	var filter := _add(filter_test, "filter", WaterSpec.Kind.FILTER, "high", "low")
	var clean := _network(filter_test)
	if not clean:
		return
	clean.step(0.01)
	filter.initial_wear = 1.0
	var dirty := _network(filter_test)
	if dirty:
		dirty.step(0.01)
		_check(absf(dirty.parts["filter"].flow * 6.0 - clean.parts["filter"].flow) < EPS,
			"worn filter restricts flow at equal pressure drop")


func _snapshots() -> void:
	var reversed := WaterLayout.new()
	reversed.components.assign(STATION.components)
	reversed.components.reverse()
	var host := _network(STATION)
	var peer := _network(reversed)
	if not host or not peer:
		return
	host.set_setting("pump_a", 1.0)
	host.set_setting("valve_n", 0.0)
	host.set_setting("valve_s", 0.0)
	host.step(40.0)
	var packet := host.snapshot()
	_check(peer.apply_snapshot(packet) and packet == peer.snapshot()
		and peer.parts["g_header"].pressure == host.parts["g_header"].pressure
		and peer.parts["tank"].overflow > 0.0 and absf(peer.balance_error()) < EPS,
		"late snapshot restores gauges and overflow independent of config order")
	_check(not peer.apply_snapshot(packet.slice(0, -1)) and peer.snapshot() == packet,
		"truncated snapshot rejected without mutation")
	var changed := STATION.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as WaterLayout
	changed.components[0].compliance *= 2.0
	var different := _network(changed)
	if different:
		_check(not different.apply_snapshot(packet) and different.elapsed == 0.0,
			"same topology with different tuning rejected")


func _stress() -> void:
	var water := _network(STATION)
	if not water:
		return
	var initial := _inventory(water)
	var peak_error := 0.0
	var min_demand := INF
	var max_demand := 0.0
	var valid := true
	# All binary valve combinations, mixed pump speeds and large caller time steps.
	for i in 480:
		for bit in 3:
			water.set_setting(VALVES[bit], float((i >> bit) & 1))
		water.set_setting("pump_a", (i % 5) * 0.25)
		water.set_setting("pump_b", (i % 3) * 0.5)
		var supplied := water.supplied
		var delivered := water.delivered
		var spilled := water.spilled
		water.step(0.5)
		for bit in 3:
			if (i & (1 << bit)) == 0:
				valid = valid and water.parts[VALVES[bit]].flow == 0.0
		for part in water.parts.values():
			valid = valid and is_finite(part.flow) and part.pressure >= 0 and part.pressure < 20.0 \
				and part.wear >= 0 and part.wear <= 1 and part.volume >= 0 and is_finite(part.volume)
		var demand := water.parts["city_n"].demand
		min_demand = minf(min_demand, demand)
		max_demand = maxf(max_demand, demand)
		valid = valid and water.supplied >= supplied and water.delivered >= delivered \
			and water.spilled >= spilled and water.parts["tank"].volume <= water.parts["tank"].spec.capacity + EPS
		var expected := initial + water.supplied - water.delivered - water.spilled
		peak_error = maxf(peak_error, absf(_inventory(water) - expected))
	_check(valid and absf(water.elapsed - 240.0) < EPS, "bounded states and monotone totals over 240 s")
	_check(peak_error < EPS, "maximum independent inventory error %.10f L" % peak_error)
	_check(max_demand - min_demand > EPS, "city demand varies with time")
	_check(water.parts["filter"].wear > 0.0, "flow wears the filter")


func _inventory(water: WaterNetwork) -> float:
	var litres := 0.0
	for part in water.parts.values():
		if part.spec.kind in [WaterSpec.Kind.TANK, WaterSpec.Kind.JUNCTION]:
			litres += part.volume
	return litres


func _invalid_layouts() -> void:
	var layout := WaterLayout.new()
	_add(layout, "a", WaterSpec.Kind.JUNCTION)
	var pipe := _add(layout, "pipe", WaterSpec.Kind.PIPE, "a", "b")
	_check(not WaterNetwork.new().configure(layout).is_empty(), "missing endpoint rejected")
	_add(layout, "b", WaterSpec.Kind.JUNCTION)
	pipe.resistance = NAN
	_check(not WaterNetwork.new().configure(layout).is_empty(), "nonfinite resistance rejected")
	pipe.resistance = 0.00001
	_check(not WaterNetwork.new().configure(layout).is_empty(), "excessively stiff layout rejected")
	pipe.resistance = 1.0
	_add(layout, "a", WaterSpec.Kind.JUNCTION)
	_check(not WaterNetwork.new().configure(layout).is_empty(), "duplicate identifier rejected")
