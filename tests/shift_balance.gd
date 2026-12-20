extends SceneTree
## Deterministic operator for the model. Physical handling is covered in the scene suite.
var failures := 0


func _initialize() -> void:
	_settlement()
	for index in 5:
		_play(index, 1, 770+index)
	_play(0, 4, 7731)
	print("BALANCE failed=", failures)
	quit(1 if failures else 0)


func _settlement() -> void:
	var w := WaterNetwork.new()
	w.configure(preload("res://simulation/station.tres"))
	var s := StationSystems.new(w)
	var shift := WorkShift.new(0, 1, 333)
	shift.prepare(s)
	s.adjust("valve_t",0)
	s.adjust("pump_a",1)
	shift.tick(s,1.0/60,1)
	s.command(StationSystems.Order.STOP)
	for i in 54000:
		shift.tick(s,1.0/60,1)
	var final := shift.snapshot()
	shift.tick(s,1.0/60,1)
	print("NO SERVICE ",shift.verdict()," downtime=",shift.downtime)
	if shift.verdict() != "ПОРАЖЕНИЕ" or shift.completed or shift.orders != 15 or shift.downtime < 890 or shift.snapshot() != final:
		failures += 1


func _play(index: int, crew: int, fixed_seed: int) -> void:
	var w := WaterNetwork.new()
	w.configure(preload("res://simulation/station.tres"))
	var s := StationSystems.new(w)
	var shift := WorkShift.new(index, 1, fixed_seed)
	shift.prepare(s)
	s.adjust("valve_t",0)
	var wait := 0
	var events := []
	for second in int(shift.duration)+90:
		if shift.phase == WorkShift.Phase.DONE:
			break
		if true in s.grid.tripped:
			s.command(StationSystems.Order.STOP)
			if not s.grid.tripped[s.grid.source]:
				s.command(StationSystems.Order.TRANSFER)
			s.command(StationSystems.Order.RESET)
			if s.grid.source == 1 and not s.grid.wet_trip:
				s.command(StationSystems.Order.TRANSFER)
		if s.clogged or true in s.failed or s.crack or s.flood.depth(0) >= 0.04:
			s.command(StationSystems.Order.STOP)
			s.grid.drains.fill(true)
			wait += 1
			if wait >= (18 if crew == 1 else 10) and s.service_ready():
				for key in ["filter","pump_a","pump_b","main"]:
					if w.parts[key].blocked or (key == "main" and s.crack):
						s.repair(key)
				wait = 0
		else:
			if not s.grid.motors:
				s.command(StationSystems.Order.MOTORS)
			s.adjust("pump_a", 1.0)
			s.adjust("pump_b", 1.0 if shift.rates.x+shift.rates.y > 4.15 else 0.0)
		for frame in 60:
			shift.tick(s, 1.0/60, crew)
		if shift._last and (events.is_empty() or events.back() != shift._last):
			events.append(shift._last)
	print("SHIFT ",index," crew=",crew," seconds=",shift.elapsed," orders=",shift.completed,"/",shift.orders," litres=",snappedf(shift.litres,0.1)," incidents=",shift.incidents," repairs=",shift.repairs," score=",shift.score()," events=",events," balance=",s.balance_error())
	if shift.orders != int(shift.duration/60) or shift.phase != WorkShift.Phase.DONE or absf(s.balance_error()) > 0.00001 or shift.score() < shift.rules.pass or events.size() < 2:
		failures += 1
	if (index == 0 and shift.verdict() != "ПОБЕДА") or (index == 1 and shift.verdict() != "ЧАСТИЧНЫЙ УСПЕХ"):
		failures += 1
