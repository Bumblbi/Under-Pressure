extends Control
## Keyboard and pointer share the same six server-checked intents.
signal ordered(value: int)
const BOARD := Vector2(1180, 570)
const INK := Color("081d24")
const CARD := Color("102f37")
const LINE := Color("28525b")
const WHITE := Color("fff7e2")
const MUTED := Color("a6c4ca")
const GOOD := Color("68eaca")
const WATER := Color("65caff")
const GOLD := Color("ffbc39")
const BAD := Color("ff8970")
var _font := SystemFont.new()
var service_hint := ""
var _station: StationSystems
var _drain_on := false
var _buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
	_font.font_weight = 600
	for i in 6:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", WHITE)
		for state in ["normal", "hover", "pressed"]:
			var skin := StyleBoxFlat.new()
			skin.bg_color = (Color("743931") if i == 5 else LINE) if state == "normal" else Color("367a86")
			skin.border_color = GOLD if state != "normal" else MUTED
			skin.border_width_bottom = 2
			b.add_theme_stylebox_override(state, skin)
		b.pressed.connect(ordered.emit.bind(i + 1))
		add_child(b)
		_buttons.append(b)
	resized.connect(_place)
	_place()


func _place() -> void:
	for i in 6:
		var width := 286 if i < 4 else 572
		_buttons[i].position = ((size - BOARD) * 0.5).round() + Vector2(18 + (i % 4) * width, 405 if i < 4 else 455)
		_buttons[i].size = Vector2(width - 8, 41)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	for i in 6:
		if event.is_action_pressed("order_%d" % (i + 1)):
			ordered.emit(i + 1)
			get_viewport().set_input_as_handled()
			return


func portable_reading() -> String:
	var zone := _station.portable_zone
	if zone < 0:
		return "Переносной    ·    " + ("ВКЛ, поставьте на пол" if _drain_on else "ВЫКЛ")
	var rate := _station.flood.portable_rate
	return "Переносной    ·    %s    ·    %s л/с" % [["Зал", "Вход"][zone], _rate(rate)]


func _rate(value: float) -> String:
	return "<0.01" if value > 0.0 and value < 0.01 else "%.2f" % value


func refresh(s: StationSystems, drain_on: bool) -> void:
	_drain_on = drain_on
	_station = s
	if not visible:
		return
	var g := s.grid
	var captions := ["На резерв" if g.source == 0 else "На сеть", "Взвести автомат",
		"Отключить двигатели" if g.motors else "Включить двигатели",
		"Дренаж зала", "Дренаж входа", "Стоп обоих насосов"]
	for i in 6:
		var extra := ""
		if i in [3, 4]:
			extra = "  •  ВКЛ" if g.drains[i - 3] else "  •  ВЫКЛ"
		_buttons[i].text = "%d     %s%s" % [i + 1, captions[i], extra]
	queue_redraw()


func alert() -> String:
	var s := _station
	var g := s.grid
	var action := ""
	if g.tripped[g.source]:
		action = "Вода у щита   /   Перейдите на резерв" if g.source == 0 and g.wet_trip else "Автомат отключён   /   Уменьшите нагрузку"
	elif g.overload > 0.05:
		action = "Перегрузка   /   Снизьте обороты"
	elif s.clamped and s.crack:
		action = "Хомут сдерживает разрыв" if s.crack == 2 else "Течь локализована"
	elif s.crack > 0 and s.service_ready():
		action = "Магистраль повреждена   /   Обслужите станцию"
	elif s.crack == 2:
		action = "Разрыв магистрали   /   Остановите насосы и включите дренаж"
	elif s.crack == 1 or s.strain > 0.1:
		action = "Течь   /   Остановите насосы" if s.crack else "Напор растёт   /   Откройте выход"
	elif true in s.failed:
		action = "Отказ двигателя   /   Остановите насосы и дождитесь охлаждения"
	elif s.temperature.max() >= 70:
		action = "Перегрев   /   Снизьте обороты"
	elif s.clogged:
		action = "Засор фильтра   /   Остановите насосы для очистки"
	elif maxf(s.flood.depth(0), s.flood.depth(1)) > 0.015:
		action = "Вода на полу   /   Проверьте дренаж"
	elif true in s.jammed:
		action = "Клапан заклинило   /   Проверьте открытые выходы"
	elif not g.motors:
		action = "Щит двигателей отключён"
	elif s.water.parts.filter.wear >= 0.09:
		action = "Фильтр загрязнён   /   Нужна очистка"
	return action + "     ·     F2" if action else ""


func _text(x: float, y: float, value: String, color := WHITE, height := 18) -> void:
	draw_string(_font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)


func _bar(x: int, y: int, fraction: float, tint: Color) -> void:
	draw_rect(Rect2(x, y, 324, 8), LINE)
	draw_rect(Rect2(x, y, 324 * clampf(fraction, 0, 1), 8), tint)


func _draw() -> void:
	if not _station:
		return
	var s := _station
	var g := s.grid
	var f := s.flood
	draw_set_transform(((size - BOARD) * 0.5).round())
	draw_rect(Rect2(Vector2.ZERO, BOARD), INK)
	draw_rect(Rect2(0, 0, 1180, 64), CARD)
	draw_rect(Rect2(0, 0, 6, 64), GOLD)
	_text(24, 42, "Диспетчерская   /   07", WHITE, 27)
	_text(440, 40, "УЧЕНИЯ     •     ЗАКЛИНИЛО КЛАПАН БАКА" if s.exercise else "УПРАВЛЕНИЕ СТАНЦИЕЙ", GOLD)
	_text(1005, 40, "F2    Закрыть", MUTED)
	for i in 3:
		draw_rect(Rect2(18 + 384 * i, 80, 374, 306), CARD)
	_text(42, 114, "01    ЭЛЕКТРОСНАБЖЕНИЕ", GOOD)
	_text(42, 157, ["Сеть", "Резерв"][g.source] + "    %.1f / %.0f кВт" % [g.load_kw, g.CAPACITY[g.source]], WHITE, 24)
	_bar(42, 173, g.load_kw / g.CAPACITY[g.source], BAD if g.overload > 0 else GOOD)
	for i in 2:
		var label: String = ["Ввод сети       9 кВт", "Генератор      3 кВт"][i]
		_text(42, 213 + i * 30, label, MUTED)
		_text(240, 213 + i * 30, "ОТСЕЧКА" if g.tripped[i] else ("В РАБОТЕ" if g.source == i else "ГОТОВ"), BAD if g.tripped[i] else GOOD)
	_text(42, 278, "Щит приводов      " + ("ВКЛ" if g.motors else "ОТКЛ"), GOOD if g.motors else GOLD)
	_text(42, 311, "Щит дренажа        " + ("БЕЗ ТОКА" if g.tripped[g.source] else "ПОД ТОКОМ"), MUTED)
	_text(42, 358, "Перегрузка  %.1f / 2 с" % g.overload if g.overload > 0 else "Энергия   %.4f кВт·ч" % g.energy_kwh, BAD if g.overload > 0 else WHITE)
	_text(426, 114, "02    ОБОРУДОВАНИЕ", GOOD)
	for i in 2:
		var t: float = s.temperature[i]
		var status := "ОТКАЗ" if s.failed[i] else ("БЕЗ ТОКА" if s.pumps[i].blocked else "%.1f кВт" % g.motor_kw(s.pumps[i]))
		_text(426, 153 + i * 52, "Насос %s      %.1f °C       %s" % [["А", "Б"][i], t, status], BAD if s.failed[i] or t >= 70 else WHITE)
		_bar(426, 165 + i * 52, t / 95.0, BAD if t >= 70 else GOOD)
	_text(426, 259, "Магистраль    " + ["ЦЕЛА", "ТЕЧЬ", "РАЗРЫВ"][s.crack] + "   %.2f л/с" % s.leak_rate, BAD if s.crack else WHITE)
	_text(426, 291, "Фильтр    " + ("ЗАСОР" if s.clogged else "загрязнение %.0f%%" % (s.water.parts.filter.wear * 100 / s.FILTER_LIMIT)), BAD if s.clogged else WHITE)
	_text(426, 325, "Клапаны       Север     Юг      Бак", MUTED)
	for i in 3:
		_text(541 + i * 74, 356, "КЛИН" if s.jammed[i] else "%d / 3" % s.impacts[i], BAD if s.jammed[i] else GOOD, 16)
	_text(810, 114, "03    ЗАТОПЛЕНИЕ", WATER)
	for i in 2:
		var cm := 100.0 * f.depth(i)
		var reading := _rate(cm)
		_text(810, 153 + i * 69, "%s     %s см     %s" % [["Зал", "Вход"][i], reading, "−%s л/с" % _rate(f.outflow[i]) if f.outflow[i] > 0 else "—"], WHITE, 20)
		_bar(810, 168 + i * 69, f.depth(i) / g.WET, WATER)
	_text(810, 264, portable_reading(), GOOD if f.portable_rate > 0 else MUTED, 16)
	_text(810, 290, "Зал → вход    %+.2f л/с" % f.transfer, MUTED)
	_text(810, 316, "Всего %.2f л    •    переносным %.2f л" % [f.drained, f.portable_drained], WHITE, 16)
	_text(810, 340, "Невязка    %+.6f л" % s.balance_error(), MUTED, 16)
	_text(810, 364, "Отсечка в зале при 18 см", GOLD, 16)
	draw_rect(Rect2(0, 511, 1180, 59), CARD)
	var hint := "Ключ — клапаны и трубы    •    Отвёртка — фильтр, приводы, F1"
	if s.exercise and not s.crack and not s.service_ready() and s.water.parts.valve_n.setting == 0 and s.water.parts.valve_s.setting == 0:
		hint = "Выходы закрыты! Остановите насосы (6) или откройте район до разрыва трубы."
	elif g.overload > 0:
		hint = "Перегрузка! Снизьте обороты или отключите щит приводов. Автомат срабатывает за 2 с."
	elif g.source == 0 and g.wet_trip and f.depth(0) < g.RESET:
		hint = "Зал осушен. Взведите автомат сети (2), включите приводы (3). Откройте выход перед пуском."
	elif g.tripped[0] and g.tripped[1]:
		hint = "Оба ввода отключены. Переносной дренаж работает автономно. Остановите насосы (6)."
	elif g.tripped[g.source]:
		hint = "Вода у щита. Нажмите 6, выберите резерв (1), включите дренаж (4 и 5)." if g.source == 0 and g.wet_trip else "Сбросьте нагрузку (6), затем взведите автомат выбранного ввода (2)."
	elif s.strain > 0.0 and s.crack < 2 and s.water.parts.clean.pressure > s.RATED_BAR:
		hint = "Напор выше 4,8 бар! До разрыва %.1f с. Откройте выход или остановите насосы (6)." % (5.0 - s.strain)
	elif s.temperature.max() > 70 and true not in s.failed:
		hint = "Низкий расход перегревает привод. Остановите насосы (6) до отказа при 95 °C."
	elif not s.service_ready():
		hint = "Для сервиса остановите оба насоса (6), остудите до 50 °C и осушите обе зоны ниже 4 см (4 и 5)."
	elif g.wet_trip:
		hint = "Замените секцию на стенде 03 и снимите клин ключом." if s.crack or true in s.jammed else "Выберите сеть (1), взведите автомат (2), включите приводы (3)."
	elif not g.motors:
		hint = "Включите щит приводов (3). Перед пуском откройте хотя бы один выход."
	if not s.fuse_ok:
		hint = "F1 отсутствует или сгорел. Откройте шкаф 02 и замените вставку."
	elif not s.pipe_fitted:
		hint = "Вставьте целую трубу в секцию 03."
	elif s.service_ready() and s.crack:
		hint = "Секция 03    •    Снимите повреждённую трубу ключом и установите запасную."
	elif s.service_ready() and true in s.jammed:
		hint = "Примените ключ к заклинившему клапану."
	if s.clamped and s.service_ready():
		hint = "Сначала снимите хомут пустой рукой для замены секции 03."
	if not service_hint.is_empty() and (g.wet_trip or s.crack or not s.pipe_fitted or not s.fuse_ok or true in s.jammed):
		hint = service_hint
	_text(24, 548, hint, GOLD, 19)
