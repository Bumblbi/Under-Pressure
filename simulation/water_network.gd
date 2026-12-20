class_name WaterNetwork
extends RefCounted
## Pressurised junctions and vented tanks hold all inventory. No scene dependencies.

const Kind := WaterSpec.Kind
const MAX_STEP := 1.0 / 60.0
const MIN_STEP := 1.0 / 1200.0

var parts: Dictionary[String, WaterPart] = {}
var elapsed := 0.0
var supplied := 0.0
var delivered := 0.0
var leaked := 0.0
var spilled := 0.0
var initial_volume := 0.0
var _nodes: Array[WaterPart] = []
var _links: Array[WaterPart] = []
var _gauges: Array[WaterPart] = []
var _step_limit := MAX_STEP
var _topology := 0
var _packet_size := 0


func configure(layout: WaterLayout) -> String:
	if layout == null or layout.components.is_empty():
		return "Empty water layout"
	var next: Dictionary[String, WaterPart] = {}
	for spec in layout.components:
		if spec == null or next.has(spec.id):
			return "Missing or duplicate component"
		var error := spec.validate()
		if not error.is_empty():
			return "%s: %s" % [spec.id, error]
		next[spec.id] = WaterPart.new(spec)

	# Canonical order keeps calculation and replication independent of editor order.
	next.sort()
	var limit := MAX_STEP
	for part in next.values():
		var spec: WaterSpec = part.spec
		for key in [spec.from_id, spec.to_id]:
			if key.is_empty():
				continue
			if not next.has(key) or not next[key].spec.is_storage():
				return "Invalid port %s on %s" % [key, spec.id]
			var node := next[key]
			if spec.kind != Kind.GAUGE:
				node.conductance_sum += 1.0 / spec.resistance
				limit = minf(limit, 0.8 * node.storage_per_bar() / node.conductance_sum)
		if not spec.from_id.is_empty():
			part.inlet = next[spec.from_id]
		if not spec.to_id.is_empty():
			part.outlet = next[spec.to_id]
	if limit < MIN_STEP:
		return "Layout too stiff: raise resistance or storage"

	parts = next
	_step_limit = limit
	_nodes.clear()
	_links.clear()
	_gauges.clear()
	_topology = 0
	elapsed = 0.0
	supplied = 0.0
	delivered = 0.0
	leaked = 0.0
	spilled = 0.0
	for part in parts.values():
		_topology = hash([_topology, part.spec.signature()])
		if part.spec.is_storage():
			_nodes.append(part)
		elif part.spec.kind == Kind.GAUGE:
			_gauges.append(part)
		else:
			_links.append(part)
	if _nodes.is_empty():
		return "No storage nodes"
	initial_volume = stored()
	_refresh()
	_packet_size = snapshot().size()
	return ""


func set_setting(id: String, value: float) -> bool:
	if not parts.has(id) or not parts[id].spec.adjustable() or not is_finite(value):
		return false
	parts[id].setting = clampf(value, 0.0, 1.0)
	parts[id].update_parameters(elapsed)
	return true


func stored() -> float:
	var total := 0.0
	for node in _nodes:
		total += node.volume
	return total


func balance_error() -> float:
	return initial_volume + supplied - delivered - spilled - leaked - stored()


func step(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var count := ceili(delta / _step_limit)
	var dt := delta / count
	for i in count:
		_tick(dt)


func _tick(dt: float) -> void:
	for node in _nodes:
		node.requested_out = 0.0
		node.incoming = 0.0
		node.outgoing = 0.0
	for link in _links:
		link.request()
	for link in _links:
		link.transfer(dt)
		if link.spec.kind == Kind.SOURCE:
			supplied += link.flow * dt
		elif link.spec.kind == Kind.CONSUMER:
			link.delivered += link.flow * dt
			delivered += link.flow * dt
	for node in _nodes:
		node.flow = node.outgoing
		node.volume = maxf(0.0, node.volume + (node.incoming - node.outgoing) * dt)
		if node.leak_conductance > 0.0:
			var loss := minf(node.volume, node.pressure * node.leak_conductance * dt)
			node.volume -= loss
			leaked += loss
		node.overflow = 0.0
		if node.spec.kind == Kind.TANK and node.volume > node.spec.capacity:
			var excess := node.volume - node.spec.capacity
			spilled += excess
			node.overflow = excess / dt
			node.volume = node.spec.capacity
	elapsed += dt
	_refresh()


func _refresh() -> void:
	for node in _nodes:
		node.pressure = node.volume / node.storage_per_bar()
	for link in _links:
		link.pressure = link.outlet.pressure if link.outlet else link.inlet.pressure
		link.update_parameters(elapsed)
	for meter in _gauges:
		meter.pressure = meter.inlet.pressure


## Only dynamic values travel. Same ordered IDs and configuration on every peer.
func snapshot() -> PackedFloat64Array:
	var data := PackedFloat64Array([_topology, elapsed, supplied, delivered, spilled, leaked])
	for node in _nodes:
		data.append(node.volume)
		data.append(node.flow)
		if node.spec.kind == Kind.TANK:
			data.append(node.overflow)
	for link in _links:
		data.append(link.flow)
		data.append(link.wear)
		if link.spec.adjustable():
			data.append(link.setting)
	return data


func apply_snapshot(data: PackedFloat64Array) -> bool:
	if data.is_empty() or data.size() != _packet_size or data[0] != _topology:
		return false
	elapsed = data[1]
	supplied = data[2]
	delivered = data[3]
	spilled = data[4]
	leaked = data[5]
	var i := 6
	for node in _nodes:
		node.volume = data[i]
		node.flow = data[i + 1]
		i += 2
		if node.spec.kind == Kind.TANK:
			node.overflow = data[i]
			i += 1
	for link in _links:
		link.flow = data[i]
		link.wear = data[i + 1]
		i += 2
		if link.spec.adjustable():
			link.setting = data[i]
			i += 1
	_refresh()
	return true
