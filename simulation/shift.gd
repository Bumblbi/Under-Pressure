class_name WorkShift
extends RefCounted
## Only the authority chooses orders, advances time and settles the ledger.
const RULES = preload("res://simulation/shifts.json")
enum Phase { PREP, RUN, DONE }
var rules: Dictionary = RULES.data
var rng := RandomNumberGenerator.new()
var profile: Dictionary
var index: int
var round_id: int
var phase := Phase.PREP
var elapsed := 0.0
var duration := 0.0
var downtime := 0.0
var litres := 0.0
var requested := 0.0
var incidents := 0
var repairs := 0
var completed := 0
var orders := 0
var title := ""
var radio := ""
var notice := 0.0
var rates := Vector2.ZERO
var due := 0.0
var target := Vector2.ZERO
var served := Vector2.ZERO
var _faults := 0
var _next := 0.0
var _last := ""
var _base := Vector2.ZERO
var _surge_end := 0.0
var _breaks := 0
var _had_crack := false
var _district_start := Vector2.ZERO
var _start_volume := 0.0


func _init(scenario: int, serial: int, seed_value := 0) -> void:
	index = scenario
	round_id = serial
	profile = rules.profiles[index]
	duration = profile.minutes * 60.0
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()


func prepare(s: StationSystems) -> void:
	for pump in s.pumps:
		pump.wear = profile.get("wear", 0.0)
	s.water.parts.filter.wear = profile.get("dirt", 0.0)
	if profile.get("recovery", false):
		s.crack = 2
		s.flood.litres[0] = 24.0
		s.water.initial_volume += 24.0
		s.grid.tripped[0] = true
		s.grid.motors = false
		_track(s)


func _ticket(crew: int) -> void:
	var total: float = lerpf(profile.start, profile.end, elapsed/duration) * (1.0 + (crew-1)*rules.crew_load)
	var north := rng.randf_range(0.42, 0.58)
	_base = Vector2(north, 1.0-north) * total
	var choices: Array = rules.orders.duplicate()
	choices.erase(title)
	title = choices[rng.randi_range(0, choices.size()-1)]
	due = minf(duration, due + rules.ticket_seconds)
	target = Vector2.ZERO
	served = Vector2.ZERO


func _track(s: StationSystems) -> void:
	if s.crack and not _had_crack:
		_breaks += 1
	_had_crack = s.crack > 0
	var mask := 0
	for flag in [s.failed[0], s.failed[1], s.clogged, s.crack > 0, not s.fuse_ok,
			s.grid.tripped[0], s.grid.tripped[1], s.jammed[0], s.jammed[1], s.jammed[2]]:
		mask = (mask << 1) | int(flag)
	if mask != _faults:
		for i in 10:
			var bit := 1 << i
			if (mask & bit) and not (_faults & bit):
				incidents += 1
			if (_faults & bit) and not (mask & bit):
				repairs += 1
		_faults = mask
		_next = maxf(_next, elapsed + rules.recovery_seconds)


func _event(s: StationSystems, crew: int) -> void:
	_next = elapsed + 10.0
	var weights := PackedFloat32Array(profile.weights)
	var live := s.pumps[0].flow + s.pumps[1].flow > 0.5
	for i in weights.size():
		var key: String = rules.events[i]
		if key == _last or (key in ["clog","motor","rupture"] and not live) \
				or (key == "rupture" and (_breaks >= 2 or not s.pipe_fitted or s.clamped)) \
				or (key == "backup" and s.grid.source == 1) or (key == "blackout" and s.grid.source != 0):
			weights[i] = 0
		elif key == "clog":
			weights[i] *= 1.0 + s.water.parts.filter.wear / StationSystems.FILTER_LIMIT
	if weights.count(0.0) == weights.size():
		return
	_last = rules.events[rng.rand_weighted(weights)]
	match _last:
		"surge":
			_surge_end = elapsed + rules.surge_seconds
			radio = "Скачок спроса! Пожарные заполняют каток в июле."
		"motor":
			var i := 0 if s.pumps[0].flow >= s.pumps[1].flow else 1
			s.failed[i] = true
			radio = "Насос %s ушёл на обед. Верните отвёрткой." % ["А","Б"][i]
		"blackout":
			s.grid.tripped[0] = true
			radio = "Город погасил свет. Проверьте автомат сети."
		"backup":
			s.grid.tripped[1] = true
			radio = "Резерв забыл, что он резерв. Взведите его автомат."
		"clog":
			s.clogged = true
			radio = "В фильтре найден носок. Второй пока ищем."
		"rupture":
			s.crack = 2
			radio = "В зале открылся аквапарк! Стоп и дренаж."
	notice = 9.0
	_next = elapsed + profile.interval * rng.randf_range(0.8,1.18) * (rules.solo_interval if crew == 1 else 1.0) * (1.0 - 0.25*elapsed/duration)


func apply_rates(s: StationSystems) -> void:
	s.water.parts.city_n.order_rate = rates.x
	s.water.parts.city_s.order_rate = rates.y
	s.water.parts.city_n.demand = rates.x
	s.water.parts.city_s.demand = rates.y


func tick(s: StationSystems, dt: float, crew: int) -> void:
	if phase == Phase.DONE:
		return
	_track(s)
	if phase == Phase.PREP:
		if not s.grid.motors or s.grid.tripped[s.grid.source] or (s.pumps[0].setting + s.pumps[1].setting == 0):
			s.step(dt)
			return
		phase = Phase.RUN
		_start_volume = s.water.delivered
		_ticket(crew)
		_next = rules.grace * (rules.solo_interval if crew == 1 else 1.0)
	notice = maxf(0, notice-dt)
	if elapsed >= _next and duration-elapsed > rules.recovery_seconds:
		if _faults or s.pumps[0].setting + s.pumps[1].setting == 0 or not s.grid.motors or s.temperature.max() > 75 or s.flood.depth(0) > 0.04:
			_next = elapsed + 10.0
		else:
			_event(s, crew)
	rates = _base
	if elapsed < _surge_end:
		rates.x += rules.surge
	apply_rates(s)
	var before := s.water.delivered
	s.step(dt)
	elapsed += dt
	var volume := s.water.delivered - before
	litres = s.water.delivered - _start_volume
	if volume < (rates.x + rates.y) * 0.1 * dt:
		downtime += dt
	target += rates * dt
	requested += (rates.x+rates.y) * dt
	served = Vector2(s.water.parts.city_n.delivered, s.water.parts.city_s.delivered) - _district_start
	_track(s)
	if elapsed + 0.00001 >= due:
		orders += 1
		if served.x >= target.x*rules.quota and served.y >= target.y*rules.quota:
			completed += 1
		if due >= duration:
			phase = Phase.DONE
			elapsed = duration
		else:
			_district_start += served
			_ticket(crew)


func district_percent() -> Vector2i:
	return Vector2i(clampi(roundi(100*served.x/maxf(0.001,target.x)),0,100),
		clampi(roundi(100*served.y/maxf(0.001,target.y)),0,100))


func fulfilment() -> float:
	return float(completed)/maxi(1, orders)


const ORDER_POINTS := 60
const WATER_POINTS := 30
const UPTIME_POINTS := 10


func score() -> float:
	return clampf((ORDER_POINTS/100.0)*fulfilment() + (WATER_POINTS/100.0)*litres/maxf(1,requested) + (UPTIME_POINTS/100.0)*(1.0-downtime/duration),0,1)


func assessment(value: float) -> Dictionary:
	var win: bool = value >= rules.win
	var passed: bool = value >= rules.pass
	var label := "ПОБЕДА" if win else ("ЧАСТИЧНЫЙ УСПЕХ" if passed else "ПОРАЖЕНИЕ")
	var tenths := roundi(value * 1000)
	# Compare the raw fraction first, even when scaling rounds up to the threshold.
	if not win:
		tenths = mini(tenths, ceili(1000 * (rules.win if passed else rules.pass)) - 1)
	return {"verdict": label, "points": ("%d,%d" % [tenths/10, tenths%10])}


func verdict() -> String:
	return assessment(score()).verdict


func briefing() -> String:
	return ("Снабжайте оба района  •  Заявка за %d с — от %d %% объёма каждому\n" +
		"Баллы за заявки %d  ·  объём воды %d  ·  работу без простоя %d\n" +
		"Победа от %d  ·  частичный успех от %d  ·  ниже %d — поражение") % [
		rules.ticket_seconds, roundi(rules.quota*100), ORDER_POINTS, WATER_POINTS, UPTIME_POINTS,
		roundi(rules.win*100), roundi(rules.pass*100), roundi(rules.pass*100)]


func snapshot() -> Array:
	return [index, round_id, phase, elapsed, downtime, litres, requested, incidents, repairs,
		completed, orders, title, radio, notice, rates, due, target, served]


func receive(data: Array) -> void:
	phase = data[2]
	elapsed = data[3]
	downtime = data[4]
	litres = data[5]
	requested = data[6]
	incidents = data[7]
	repairs = data[8]
	completed = data[9]
	orders = data[10]
	title = data[11]
	radio = data[12]
	notice = data[13]
	rates = data[14]
	due = data[15]
	target = data[16]
	served = data[17]
