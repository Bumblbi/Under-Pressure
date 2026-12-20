class_name WaterSpec
extends Resource
## Authoring data only. Many station instances can share one layout.
enum Kind { JUNCTION, TANK, PIPE, VALVE, PUMP, FILTER, SOURCE, CONSUMER, GAUGE }

@export var id: String
@export var label: String
@export var kind := Kind.JUNCTION
@export var from_id: String
@export var to_id: String

@export_group("Storage")
@export var initial_volume := 0.0  # L
@export var compliance := 1.0  # L per bar at a junction
@export var capacity := 50.0  # L at the spill lip

@export_group("Performance")
@export var head := 2.0  # bar added by a pump, source pressure, or full tank head
@export var resistance := 0.25  # bar per L/s
@export var max_flow := 8.0  # L/s
@export_range(0, 1, 0.01) var setting := 1.0
@export_range(0, 1, 0.01) var initial_wear := 0.0
@export var wear_rate := 0.0  # per second at rated flow

@export_group("Demand")
@export var demand := 1.0  # L/s
@export_range(0, 1, 0.01) var amplitude := 0.0
@export var period := 60.0  # s
@export var phase := 0.0  # radians


func is_storage() -> bool:
	return kind == Kind.JUNCTION or kind == Kind.TANK


func adjustable() -> bool:
	return kind == Kind.PUMP or kind == Kind.VALVE


## Keep derived pressures and demand identical on clients. Extend for custom curves.
func signature() -> int:
	return hash([id, kind, from_id, to_id, initial_volume, compliance, capacity,
		head, resistance, max_flow, setting, initial_wear, wear_rate,
		demand, amplitude, period, phase])


func validate() -> String:
	if id.strip_edges().is_empty() or kind not in Kind.values():
		return "Missing id or invalid kind"
	for value: float in [initial_volume, compliance, capacity, head, resistance, max_flow,
			setting, initial_wear, wear_rate, demand, amplitude, period, phase]:
		if not is_finite(value) or absf(value) > 1e6:
			return "Non-finite or excessive value"
	if initial_volume < 0 or compliance <= 0 or capacity <= 0 or head < 0:
		return "Invalid storage or head"
	if kind == Kind.TANK and (initial_volume > capacity or head <= 0):
		return "Invalid tank level or head"
	if resistance <= 0 or max_flow <= 0 or wear_rate < 0 or demand < 0 or period < 0.001:
		return "Invalid rate, resistance or period"
	if minf(setting, minf(initial_wear, amplitude)) < 0 or maxf(setting, maxf(initial_wear, amplitude)) > 1:
		return "Expected fraction in [0, 1]"
	if (not from_id.is_empty()) != (not is_storage() and kind != Kind.SOURCE):
		return "Invalid inlet"
	if (not to_id.is_empty()) != (not is_storage() and kind not in [Kind.CONSUMER, Kind.GAUGE]):
		return "Invalid outlet"
	if from_id == to_id and not from_id.is_empty():
		return "Self connection"
	return ""


## Override for a specialised two-port characteristic with the same units.
## Keep the slope bounded by 1 / resistance. The solver enforces capacity and stock.
func requested_flow(inlet: float, outlet: float, opening: float, wear: float,
		load_rate: float, effective_r: float) -> float:
	var drop := inlet - outlet
	match kind:
		Kind.PUMP:
			if opening <= 0.0:
				return 0.0
			# Check valve and finite suction. A dry inlet cannot produce water.
			var lift := head * opening * opening * (1.0 - 0.35 * wear)
			return clampf((drop + lift) / effective_r, 0.0, inlet / effective_r)
		Kind.SOURCE:
			return maxf(0.0, (head - outlet) / effective_r)
		Kind.CONSUMER:
			return minf(load_rate, inlet / effective_r)
		Kind.VALVE:
			if opening <= 0.0:
				return 0.0
	return drop / effective_r
