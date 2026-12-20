class_name WaterPart
extends RefCounted
## Mutable state belongs to one session. Ports always refer to storage nodes.

const Kind := WaterSpec.Kind

var spec: WaterSpec
var inlet: WaterPart
var outlet: WaterPart
var blocked := false
var leak_conductance := 0.0
var volume := 0.0
var pressure := 0.0
var flow := 0.0
var setting := 0.0
var wear := 0.0
var overflow := 0.0
var delivered := 0.0
var order_rate := -1.0
var demand := 0.0
var resistance := 0.0
var conductance_sum := 0.0
var requested_out := 0.0
var incoming := 0.0
var outgoing := 0.0


func _init(data: WaterSpec) -> void:
	spec = data
	volume = data.initial_volume
	setting = data.setting
	wear = data.initial_wear


func storage_per_bar() -> float:
	return spec.capacity / spec.head if spec.kind == Kind.TANK else spec.compliance


func update_parameters(time: float) -> void:
	if spec.kind == Kind.CONSUMER:
		demand = order_rate if order_rate >= 0 else spec.demand * (1.0 + spec.amplitude * sin(TAU * time / spec.period + spec.phase))
	resistance = spec.resistance * (1.0 + wear * (5.0 if spec.kind == Kind.FILTER else 0.75))
	if spec.kind == Kind.VALVE:
		resistance /= maxf(setting * setting, 0.0001)


func request() -> void:
	if blocked:
		flow = 0.0
		return
	var p_in := inlet.pressure if inlet else 0.0
	var p_out := outlet.pressure if outlet else 0.0
	var rate := spec.requested_flow(p_in, p_out, setting, wear, demand, resistance)
	var limit := spec.max_flow * (setting if spec.adjustable() else 1.0)
	flow = clampf(rate, -limit if inlet and outlet else 0.0, limit)
	if flow > 0.0 and inlet:
		inlet.requested_out += flow
	elif flow < 0.0 and outlet:
		outlet.requested_out -= flow


func transfer(dt: float) -> void:
	if blocked:
		return
	var donor := inlet if flow >= 0.0 else outlet
	if donor and donor.requested_out * dt > donor.volume:
		flow *= donor.volume / (donor.requested_out * dt)
	if flow >= 0:
		if inlet:
			inlet.outgoing += flow
		if outlet:
			outlet.incoming += flow
	else:
		outlet.outgoing -= flow
		inlet.incoming -= flow
	var load_ratio := absf(flow) / spec.max_flow
	if spec.kind == Kind.PUMP and setting > 0:
		# Deadheading or running dry strains the motor even at zero throughput.
		load_ratio += setting * maxf(0.0, 1.0 - 4.0 * load_ratio) * 3.0
	wear = minf(1.0, wear + dt * spec.wear_rate * load_ratio)
