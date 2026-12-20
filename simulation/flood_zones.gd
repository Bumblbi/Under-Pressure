class_name FloodZones
extends RefCounted
## Pump room z < 0 and entrance z >= 0. Effective sump areas compress game time.
const FLANGE := Vector3(-4.24, 4.12, -4.7)
const IMPACT := Vector3(-3.5, 0, -1.2)
const LITRES_PER_M := [160.0, 130.0]
const TRANSFER_PER_M := 48.0
const DRAIN_RATE := 3.5
const PORTABLE_RATE := 2.0
var outflow := [0.0, 0.0]
var portable_rate := 0.0
var portable_drained := 0.0
var litres := [0.0, 0.0]
var drained := 0.0
var transfer := 0.0


func depth(zone: int) -> float:
	return litres[zone] / LITRES_PER_M[zone]


## Only the main hall is inside the two visible water slabs.
static func zone_at(point: Vector3) -> int:
	if absf(point.x) > 8.0 or absf(point.z) > 9.0 or point.y >= 7.0:
		return -1
	return 0 if point.z < 0 else 1


## Both zones share a level floor at local Y = 0. The body origin is its feet.
func immersion(feet: Vector3) -> float:
	var zone := zone_at(feet)
	if zone < 0:
		return 0.0
	var level := depth(zone)
	return maxf(0.0, level - maxf(feet.y, 0.0))


func step(dt: float, leak: float, overflow: float, active: Array[bool], portable_zone := -1) -> void:
	litres[0] += leak
	litres[1] += overflow
	var difference := depth(0) - depth(1)
	# Never transfer more than would equalise both levels, even on a long tick.
	var amount := difference * minf(TRANSFER_PER_M * dt, 1.0 / (1.0 / LITRES_PER_M[0] + 1.0 / LITRES_PER_M[1]))
	transfer = amount / dt
	litres[0] -= amount
	litres[1] += amount
	portable_rate = 0.0
	for i in 2:
		outflow[i] = 0.0
		var rate := DRAIN_RATE if active[i] else 0.0
		if i == portable_zone:
			rate += PORTABLE_RATE
		if rate > 0.0:
			var pumped := minf(litres[i], dt * rate)
			litres[i] -= pumped
			drained += pumped
			outflow[i] = pumped / dt
			if i == portable_zone:
				# If the zone runs dry, share the last draw in proportion to capacity.
				portable_rate = outflow[i] * PORTABLE_RATE / rate
				portable_drained += portable_rate * dt
