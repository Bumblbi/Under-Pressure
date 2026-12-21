class_name ShiftView
extends Node3D
## Read-only dispatch boards, on-site training and temporary PA tones.
const Art = preload("res://presentation/workshop_art.gd")
var boards: Array[Label3D] = []
var lamps: Array[OmniLight3D] = []
var marker: Label3D
var sound := AudioStreamPlayer.new()
var chime: AudioStreamWAV
var warning: AudioStreamWAV
var previous := ""
var last_alarm := false


func _ready() -> void:
	for side in [1,-1]:
		var station := Node3D.new()
		add_child(station)
		station.position = Vector3(0, 3.03, -1.86 if side == 1 else 7.24)
		station.rotation.y = 0 if side == 1 else PI
		Art.box(station, Vector3.ZERO, Vector3(5.4,0.8,0.09), Art.DARK)
		for x in [-2.42,2.42]:
			Art.box(station, Vector3(x,2,0), Vector3(0.045,4,0.045), Art.STEEL)
			Art.box(station, Vector3(x,0,0.05), Vector3(0.065,0.55,0.02), Art.GOLD)
		boards.append(Art.label(station, Vector3(0,0,0.06), "", 0.145, Art.MINT))
		var lamp := OmniLight3D.new()
		station.add_child(lamp)
		lamps.append(lamp)
		lamp.position = Vector3(0,0.3,1)
		lamp.light_color = Color("ff4624")
		lamp.omni_range = 6.5
	marker = Art.label(self, Vector3.ZERO, "", 0.117, Art.GOLD)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.outline_size = 12
	add_child(sound)
	sound.volume_db = -15
	chime = _tone(554, 831)
	warning = _tone(392, 262)


func _tone(a: float, b: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(22050)
	for i in 11025:
		var t := float(i)/22050.0
		var envelope := sin(PI*fmod(t,0.25)*4.0)
		bytes.encode_s16(i*2, int(25000*envelope*sin(TAU*t*(a if t < 0.25 else b))))
	wav.data = bytes
	return wav


func _guide(s: StationSystems, shift: WorkShift, shop: Workshop) -> String:
	var p := s.water.parts
	var g := s.grid
	if g.wet_trip and s.flood.depth(0) >= StationPower.RESET:
		if g.source == 0:
			return "panel|F2   Стоп → выберите резерв"
		if g.tripped[1]:
			return "panel|F2   Стоп → взведите автомат резерва"
		return "panel|F2   Осушите зал ниже 4 см • Дренаж зала"
	if g.tripped[g.source]:
		return "panel|F2   Стоп → взвести автомат"
	var needs_pipe := s.crack > 0 and (not s.clamped or (s.crack == 2 and shop.available("pipe")))
	if needs_pipe or s.clogged or true in s.failed or not s.fuse_ok or true in s.jammed or not s.pipe_fitted:
		if s.pumps[0].setting + s.pumps[1].setting > 0:
			return "panel|F2   Остановите оба насоса"
		if s.temperature.max() > 50:
			return "pump_a|Дождитесь охлаждения до 50 °C"
		if not s.service_ready():
			return "panel|F2   Оба дренажа до уровня ниже 4 см"
		if not s.fuse_ok:
			if not shop.available("fuse"):
				return "panel|F1 • Целых вставок больше нет"
			if g.motors:
				return "panel|F2   Отключите приводы"
			if not shop.cabinet:
				return "panel|E   Откройте шкаф 02"
			if not shop.cover:
				return "panel|Откройте крышку F1 отвёрткой"
			return "panel|Извлеките F1 пустой рукой" if shop.fuse else "panel|Установите целую вставку F1"
		if not s.pipe_fitted:
			return "section|Установите целую трубу" if shop.available("pipe") else "section|Целых труб больше нет"
		if needs_pipe:
			if not shop.available("pipe"):
				return "section|Труб нет • Используйте хомут"
			return "section|Снимите хомут пустой рукой" if s.clamped else "section|Ключом снимите секцию 03"
		if s.clogged:
			return "filter|Очистите фильтр отвёрткой • E"
		if true in s.failed:
			return ("pump_a" if s.failed[0] else "pump_b") + "|Восстановите привод отвёрткой • E"
		return StationSystems.VALVES[s.jammed.find(true)] + "|Освободите клапан ключом • E"
	if shop.cover:
		if g.motors:
			return "panel|F2   Отключите приводы"
		if not s.service_ready():
			return "panel|Стоп • До 50 °C и ниже 4 см"
		if not shop.cabinet:
			return "panel|E   Откройте шкаф 02"
		return "panel|Закройте крышку F1 отвёрткой"
	if g.source != 0:
		return "panel|F2   Верните основной ввод"
	if g.tripped[1]:
		return "panel|Стоп → резерв → автомат → сеть"
	if not g.motors:
		if s.flood.depth(0) >= StationPower.RESET:
			return "panel|F2   Осушите зал ниже 4 см • Дренаж зала"
		return "panel|F2   Включите приводы"
	if p.valve_t.setting > 0:
		return "valve_t|БАК • Колесо вниз до 0 %"
	if p.valve_n.setting < 1:
		return "valve_n|Откройте Север колесом"
	if p.valve_s.setting < 1:
		return "valve_s|Откройте Юг колесом"
	if p.pump_a.setting + p.pump_b.setting == 0:
		return "pump_a|E   Пуск А • Подойдите к центру"
	if p.filter.wear >= 0.09:
		return "filter|Скоро засор • Стоп и чистка отвёрткой"
	if shift.rates.x + shift.rates.y > 4.2 and p.pump_a.setting == 0:
		return "pump_a|Пиковый спрос • E   Пуск А"
	if shift.rates.x + shift.rates.y > 4.2 and p.pump_b.setting == 0:
		return "pump_b|Пиковый спрос • E   Пуск Б"
	return ""


func refresh(shift: WorkShift, s: StationSystems, controls: Dictionary, shop: Workshop) -> String:
	var bay := shop.bay
	var hint := _guide(s, shift, shop).split("|")
	marker.visible = hint.size() == 2
	if marker.visible:
		var key := hint[0]
		var at: Vector3
		if key == "panel" or key == "section":
			at = bay.targets["fuse" if key == "panel" else key].get_parent().global_position
			at.y = 2.18 if key == "section" else 2.45
			at.z -= 0.8
		else:
			at = controls[key].get_parent().global_position
			at.y = 2.39 if key != "filter" else 3.25
			at.z += 0.55
		marker.global_position = at
		marker.text = "▼"
		marker.pixel_size = 0.004
	var alarm: bool = s.crack > 0 or s.clogged or true in s.failed or true in s.grid.tripped or s.temperature.max() > 75 or not s.fuse_ok
	for light in lamps:
		light.light_energy = (2.1 + sin(s.water.elapsed*3.0)) if alarm else 0.0
	var text := "ПОДГОТОВКА    /    ПУСК НАСОСА НАЧНЁТ СМЕНУ"
	if shift.phase != WorkShift.Phase.PREP:
		text = "СЕВЕР   %.1f / %.1f     •     ЮГ   %.1f / %.1f   Л/С" % [s.water.parts.city_n.flow,shift.rates.x,s.water.parts.city_s.flow,shift.rates.y]
	for board in boards:
		board.text = text + "\n" + (hint[1] if marker.visible else shift.title)
		board.modulate = Art.GOLD if alarm else Art.MINT
	var cue := "%d:%d:%d:%s" % [shift.round_id, shift.phase, shift.orders, shift.radio]
	if (alarm and not last_alarm) or cue != previous:
		sound.stream = warning if alarm else chime
		if DisplayServer.get_name() != "headless":
			sound.play()
	last_alarm = alarm
	previous = cue
	return hint[1] if marker.visible else ""
