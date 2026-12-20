class_name StationUI
extends CanvasLayer

signal start_requested(kind: String, address: String)
signal restart_requested
signal leave_requested

const AMBER := Color("ffbc39")
const IVORY := Color("fff7e2")
const MINT := Color("71eac7")
const INK := Color("091e23")
const MUTED := Color("b1cdc9")
const MODES := {"solo": "ОДИН ИГРОК", "host": "ХОСТ", "join": "КЛИЕНТ"}

var scenario := OptionButton.new()
var _shift_bar := Label.new()
var report := VBoxContainer.new()
var _result := Label.new()
var _again: Button
var overlay := Control.new()
var message := Label.new()
var hud := Control.new()
var dispatch := preload("res://ui/dispatch.gd").new()
var _alarm := Label.new()
var panel := preload("res://ui/water_panel.gd").new()
var _diagnostics := false
var _menu := VBoxContainer.new()
var _join := VBoxContainer.new()
var _pause := VBoxContainer.new()
var _address := LineEdit.new()
var _network := Label.new()
var _pressure := Label.new()
var _prompt := Label.new()
var _playing := false
var _pending := false
var _bold := SystemFont.new()
var _title := SystemFont.new()


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_bold.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
	_bold.font_weight = 700
	_title.font_names = PackedStringArray(["Impact", "Arial Black", "DejaVu Sans"])
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_make_menu()
	_make_hud()
	_menu.get_child(1).grab_focus()


func _make_menu() -> void:
	var shade := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = PackedFloat32Array([0.0, 0.26, 0.55, 1.0])
	gradient.gradient.colors = PackedColorArray([
		Color("06191efc"), Color("071c20ec"), Color("06141b46"), Color("07161b0a")
	])
	shade.texture = gradient
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var sheet := Control.new()
	overlay.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	sheet.offset_left = 70
	sheet.offset_top = -306
	sheet.offset_right = 470
	sheet.offset_bottom = 306
	var icon := TextureRect.new()
	icon.texture = preload("res://ui/icon.svg")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(46, 46)
	sheet.add_child(icon)
	_caption(sheet, "ГОРВОДОКАНАЛ     /     СТАНЦИЯ  07", Vector2(58, 13), 16, MINT)
	for line in 2:
		var word := _caption(sheet, ["UNDER", "PRESSURE"][line], Vector2(-2, 54 + line * 84),
			96, IVORY if line == 0 else AMBER)
		word.add_theme_font_override("font", _title)
		word.add_theme_constant_override("shadow_offset_y", 4)
		word.add_theme_color_override("font_shadow_color", Color("03141688"))
		word.scale.x = minf(1.0, 398.0 / word.get_minimum_size().x)

	for box in [_menu, _join, _pause]:
		sheet.add_child(box)
		box.position = Vector2(0, 245)
		box.size.x = 400
		box.add_theme_constant_override("separation", 6)
		box.visible = box == _menu

	for profile in WorkShift.RULES.data.profiles:
		scenario.add_item("%s   /   %d мин" % [profile.name,profile.minutes])
	scenario.add_item("Свободный режим   /   без таймера")
	scenario.custom_minimum_size.y = 42
	scenario.add_theme_font_override("font", _bold)
	scenario.add_theme_font_size_override("font_size", 17)
	scenario.add_theme_color_override("font_color", MINT)
	scenario.add_theme_stylebox_override("normal", _style(INK, MINT))
	_menu.add_child(scenario)
	_button(_menu, "Одиночная игра", func(): start_requested.emit("solo", ""), true)
	_button(_menu, "Создать сетевую игру", func(): start_requested.emit("host", ""))
	_button(_menu, "Подключиться", _open_join)
	_button(_menu, "Учения  /  Цепная авария", func(): start_requested.emit("cascade", ""))
	_button(_menu, "Выйти из игры", func(): get_tree().quit())

	_caption(_join, "ЛОКАЛЬНАЯ СЕТЬ    /    IP-АДРЕС ХОСТА", Vector2.ZERO, 15, MUTED)
	_address.text = "127.0.0.1"
	_address.custom_minimum_size = Vector2(0, 48)
	_address.add_theme_font_size_override("font_size", 21)
	_address.add_theme_stylebox_override("normal", _style(INK, MUTED))
	_address.add_theme_stylebox_override("focus", _style(INK, MINT))
	_address.text_submitted.connect(func(_value: String): _connect_to_host())
	_join.add_child(_address)
	_button(_join, "Подключиться", _connect_to_host, true)
	_button(_join, "Назад", _back)

	_button(_pause, "Продолжить", _resume, true)
	_button(_pause, "В главное меню", func(): leave_requested.emit())
	_caption(_pause, "Смена продолжается", Vector2.ZERO, 17, MUTED)

	sheet.add_child(report)
	report.position = Vector2(0, 252)
	report.size.x = 400
	report.add_theme_constant_override("separation", 8)
	report.hide()
	report.add_child(_result)
	_result.add_theme_font_override("font", _bold)
	_result.add_theme_font_size_override("font_size", 20)
	_result.add_theme_color_override("font_color", IVORY)
	var card := _style(Color("071c21ee"), MINT)
	card.content_margin_top = 12
	card.content_margin_bottom = 12
	_result.add_theme_stylebox_override("normal", card)
	_button(report, "Ещё смена", func(): restart_requested.emit(), true)
	_again = report.get_child(1)
	_button(report, "В главное меню", func(): leave_requested.emit())
	sheet.add_child(message)
	message.position = Vector2(0, 557)
	message.add_theme_color_override("font_color", AMBER)
	message.add_theme_font_size_override("font_size", 18)
	var version: String = ProjectSettings.get_setting("application/config/version")
	_caption(sheet, "СТАНЦИЯ 07     /     " + version, Vector2(0, 594), 14, MUTED)


func _make_hud() -> void:
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.hide()
	_chip(_network, Control.PRESET_TOP_LEFT, Vector2(24, 40))
	_chip(_pressure, Control.PRESET_TOP_RIGHT, Vector2(-24, 40))
	_chip(_prompt, Control.PRESET_CENTER, Vector2(0, 56))
	var help := Label.new()
	help.text = "Верстак 01     E / ЛКМ  Действие     Q  Положить     ПКМ  Бросок     F  Питание     TAB  Схема     F2  Щиты     F3  Диагностика     ESC  Меню"
	_chip(help, Control.PRESET_CENTER_BOTTOM, Vector2(0, -38))
	help.add_theme_font_size_override("font_size", 15)
	var dot := Panel.new()
	# Captured mouse motion hits the reticle before the player's _unhandled_input.
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dot)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -5
	dot.offset_top = -5
	dot.offset_right = 5
	dot.offset_bottom = 5
	var circle := StyleBoxFlat.new()
	circle.set_corner_radius_all(5)
	circle.bg_color = IVORY
	circle.set_border_width_all(2)
	circle.border_color = INK
	dot.add_theme_stylebox_override("panel", circle)
	_chip(_alarm, Control.PRESET_CENTER_TOP, Vector2(0, 84))
	_alarm.add_theme_color_override("font_color", AMBER)
	_chip(_shift_bar, Control.PRESET_CENTER_BOTTOM, Vector2(0,-91))
	_shift_bar.hide()
	_shift_bar.add_theme_font_size_override("font_size",16)
	panel.hide()
	hud.add_child(panel)
	dispatch.hide()
	hud.add_child(dispatch)


func _chip(label: Label, anchor: Control.LayoutPreset, at: Vector2) -> void:
	hud.add_child(label)
	label.set_anchors_and_offsets_preset(anchor)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	if anchor == Control.PRESET_TOP_LEFT:
		label.grow_horizontal = Control.GROW_DIRECTION_END
	elif anchor == Control.PRESET_TOP_RIGHT:
		label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.offset_left = at.x
	label.offset_right = at.x
	label.offset_top = at.y
	label.offset_bottom = at.y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", _bold)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", IVORY)
	var panel := _style(Color("071c21dd"), Color.TRANSPARENT)
	panel.content_margin_top = 9
	panel.content_margin_bottom = 8
	label.add_theme_stylebox_override("normal", panel)


func _caption(parent: Control, text: String, at: Vector2, height: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _bold)
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	label.position = at
	return label


func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(5)
	style.set_border_width_all(1)
	style.border_color = edge
	style.content_margin_left = 16
	style.content_margin_right = 16
	return style


func _button(box: VBoxContainer, title: String, callback: Callable, primary := false) -> void:
	var button := Button.new()
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 46)
	button.add_theme_font_override("font", _bold)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_stylebox_override("normal", _style(AMBER if primary else Color("123039ef"),
		AMBER if primary else Color("426066")))
	button.add_theme_stylebox_override("hover", _style(Color("ffcf6a") if primary else Color("25515a"), AMBER))
	button.add_theme_stylebox_override("pressed", _style(MINT, MINT))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, IVORY))
	for field in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(field, INK if primary else IVORY)
	button.add_theme_color_override("font_pressed_color", INK)
	button.pressed.connect(callback)
	box.add_child(button)


func _open_join() -> void:
	_menu.hide()
	_join.show()
	message.text = ""
	_address.grab_focus()
	_address.select_all()


func _connect_to_host() -> void:
	start_requested.emit("join", _address.text)


func _back() -> void:
	if _pending:
		leave_requested.emit()
		return
	_join.hide()
	_menu.show()
	message.text = ""
	_menu.get_child(3).grab_focus()


func connecting() -> void:
	_pending = true
	_menu.hide()
	_join.hide()
	message.text = "Подключение…    ESC   Отмена"


func enter_session() -> void:
	report.hide()
	panel.hide()
	dispatch.hide()
	_playing = true
	_pending = false
	message.text = ""
	_menu.hide()
	_join.hide()
	_pause.show()
	_resume()


func _resume() -> void:
	overlay.hide()
	hud.show()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if report.visible:
		return
	if _playing and not overlay.visible:
		if event.is_action_pressed("dispatch"):
			panel.hide()
			dispatch.visible = not dispatch.visible
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if dispatch.visible else Input.MOUSE_MODE_CAPTURED
			return
		if event.is_action_pressed("diagram") or event.is_action_pressed("diagnostics"):
			dispatch.hide()
			var debug := event.is_action_pressed("diagnostics")
			panel.visible = not panel.visible or _diagnostics != debug
			_diagnostics = debug
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if panel.visible else Input.MOUSE_MODE_CAPTURED
			return
		if event.is_action_pressed("ui_cancel") and (panel.visible or dispatch.visible):
			dispatch.hide()
			panel.hide()
			_resume()
			return
	if event.is_action_pressed("ui_cancel"):
		if not _playing:
			_back()
		elif overlay.visible:
			_resume()
		else:
			hud.hide()
			overlay.show()
			_pause.get_child(0).grab_focus()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func update_hud(mode: String, count: int, systems: StationSystems, prompt: String, drain_on: bool) -> void:
	var water := systems.water
	dispatch.refresh(systems, drain_on)
	_alarm.text = dispatch.alert()
	_alarm.visible = not _alarm.text.is_empty() and not panel.visible and not dispatch.visible
	_network.text = "07    /    " + MODES[mode] + ("     %d / 4" % count if mode != "solo" else "")
	var p := water.parts
	var warning := ""
	if p.tank.overflow > 0.001:
		warning = "ПЕРЕЛИВ    "
	elif p.g_header.pressure >= 5:
		warning = "ВЫСОКОЕ ДАВЛЕНИЕ    "
	elif p.city_n.flow + p.city_s.flow < p.city_n.demand + p.city_s.demand - 0.01:
		warning = "ДЕФИЦИТ    "
	_pressure.text = "%s%.2f БАР     ГОРОД  %.1f / %.1f Л/С     БАК  %d%%" % [
		warning, p.g_header.pressure, p.city_n.flow + p.city_s.flow, p.city_n.demand + p.city_s.demand,
		roundi(100 * p.tank.volume / p.tank.spec.capacity)]
	_pressure.add_theme_color_override("font_color", MINT if warning.is_empty() else AMBER)
	if panel.visible:
		panel.refresh(water, _diagnostics, dispatch.portable_reading() if _diagnostics else "")
	_prompt.visible = not prompt.is_empty() and not dispatch.visible and not panel.visible
	_prompt.text = prompt


func shift_status(shift: WorkShift, hint: String, client: bool) -> void:
	if shift.phase == WorkShift.Phase.DONE:
		if report.visible:
			return
		hud.hide()
		_pause.hide()
		overlay.show()
		report.show()
		_again.visible = not client
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_result.text = "%s     /     %d из 100\n%s\n\nЗаявки     %d из %d   ·   %.0f %%\nДоставлено     %.1f л\nАварии     %d      Ремонты     %d\nПростой     %02d:%02d" % [
			shift.verdict(), roundi(shift.score()*100), shift.profile.name, shift.completed, shift.orders,
			100*shift.fulfilment(), shift.litres, shift.incidents, shift.repairs, roundi(shift.downtime)/60, roundi(shift.downtime)%60]
		if client:
			_result.text += "\nНовый запуск у хоста"
		report.get_child(2 if client else 1).grab_focus()
		return
	_shift_bar.visible = not panel.visible and not dispatch.visible
	if shift.phase == WorkShift.Phase.PREP:
		_shift_bar.text = "ПОДГОТОВКА     /     %s     •     Цель за минуту — от %d %% в каждом районе" % [shift.profile.name,roundi(100*shift.rules.quota)]
	else:
		var t := ceili(shift.duration-shift.elapsed)
		var line := shift.radio if shift.notice > 0 else shift.title
		var count := "Заявка %d" % (shift.orders+1) if not shift.orders else "Зачтено %d из %d" % [shift.completed,shift.orders]
		_shift_bar.text = "%02d:%02d     /     %s     •     %s     /     ещё %d с" % [t/60,t%60,count,line,ceili(shift.due-shift.elapsed)]
		if hint and shift.notice <= 0:
			_shift_bar.text += "\n" + hint
	_shift_bar.add_theme_color_override("font_color",AMBER if shift.notice > 0 else MINT)
