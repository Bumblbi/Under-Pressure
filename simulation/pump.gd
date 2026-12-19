class_name Pump
extends RefCounted
## Small bench model. Pressure is in arbitrary bar for the test dial.

const WORKING_PRESSURE := 4.5
var running := false
var pressure := 0.0


func toggle() -> void:
	running = not running


func step(delta: float) -> void:
	var target := WORKING_PRESSURE if running else 0.0
	pressure = move_toward(pressure, target, (1.5 if running else 0.9) * delta)
