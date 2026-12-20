class_name StationPower
extends RefCounted
## Mutually exclusive incomers feed two switchboards. The drain board is elevated.
const CAPACITY := [9.0, 3.0]
const TRIP_TIME := 2.0
const WET := 0.18
const RESET := 0.04

var source := 0
var tripped := [false, false]
var motors := true
var drains := [false, false]
var running: Array[bool] = [false, false]
var overload := 0.0
var load_kw := 0.0
var energy_kwh := 0.0
var wet_trip := false


func motor_kw(pump: WaterPart) -> float:
	if pump.blocked or pump.setting <= 0.0:
		return 0.0
	return 0.6 + 3.4 * pump.setting * pump.setting


func toggle_source() -> void:
	source = 1 - source
	overload = 0.0


func reset_breaker(floor_depth: float) -> void:
	if source == 0:
		if floor_depth >= RESET and wet_trip:
			return
		wet_trip = false
	tripped[source] = false


func protect(flood: FloodZones) -> void:
	if flood.depth(0) >= WET:
		motors = false
		tripped[0] = true
		wet_trip = true


func distribute(dt: float, pumps: Array[WaterPart], failed: Array[bool], flood: FloodZones) -> void:
	protect(flood)
	var live: bool = not tripped[source]
	load_kw = 0.0
	for i in 2:
		var pump := pumps[i]
		pump.blocked = not live or not motors or failed[i]
		load_kw += motor_kw(pump)
		running[i] = live and drains[i] and flood.litres[i] > 0.001
		if running[i]:
			load_kw += 1.2
	overload = maxf(0.0, overload + dt * (1.0 if load_kw > CAPACITY[source] else -1.0))
	if overload >= TRIP_TIME:
		tripped[source] = true
		overload = 0.0
		load_kw = 0.0
		for i in 2:
			pumps[i].blocked = true
			running[i] = false
	energy_kwh += load_kw * dt / 3600.0
