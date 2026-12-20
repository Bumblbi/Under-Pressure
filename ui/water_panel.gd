extends Control
## Read-only process diagram for station 07. The diagnostics table follows the configuration.

const BOARD := Vector2(1180, 570)
const INK := Color("081d24")
const PANEL := Color("102f37")
const LINE := Color("36575d")
const TEXT := Color("fff7e2")
const MUTED := Color("b0c9c8")
const FLOW := Color("68eaca")
const REVERSE := Color("78bfff")
const GOLD := Color("ffbc39")
const WARN := Color("ff8870")
const ROWS := 21

var _font := SystemFont.new()
var _mono := SystemFont.new()
var _water: WaterNetwork
var _parts: Dictionary[String, WaterPart]
var _diagnostics := false
var _drain := ""
var _phase: Dictionary[String, float] = {}
var _page := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
	_font.font_weight = 600
	_mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono"])


func refresh(water: WaterNetwork, diagnostics: bool, drain := "") -> void:
	_drain = drain
	_water = water
	_parts = water.parts
	_diagnostics = diagnostics
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _diagnostics or _parts.size() <= ROWS:
		return
	var move := int(event.is_action_pressed("decrease")) - int(event.is_action_pressed("increase"))
	if move != 0:
		_page = wrapi(_page + move, 0, ceili(float(_parts.size()) / ROWS))
		queue_redraw()


func _draw() -> void:
	if not _water:
		return
	var origin := ((size - BOARD) * 0.5).round()
	draw_set_transform(origin)
	draw_rect(Rect2(4, 6, BOARD.x, BOARD.y), Color("00000055"))
	draw_rect(Rect2(Vector2.ZERO, BOARD), INK)
	draw_rect(Rect2(Vector2.ZERO, BOARD), LINE, false, 2.0)
	draw_rect(Rect2(0, 0, BOARD.x, 62), PANEL)
	draw_rect(Rect2(0, 0, 6, 62), GOLD)
	_text(26, 40, "Диагностика сети" if _diagnostics else "Схема водоснабжения", 26, TEXT)
	_text(344, 38, "СТАНЦИЯ  07", 15, MUTED)
	_text(960, 38, "TAB   Схема", 17, MUTED if _diagnostics else GOLD, 0.5)
	_text(1090, 38, "F3   Диагностика", 17, GOLD if _diagnostics else MUTED, 0.5)
	draw_rect(Rect2(1022 if _diagnostics else 910, 59, 136 if _diagnostics else 100, 3), GOLD)
	if _diagnostics:
		_text(478, 38, _drain, 16, FLOW)
		_table()
	else:
		_diagram()


func _text(x: float, y: float, value: String, height: int, color: Color,
		align := 0.0, mono := false) -> void:
	var font := _mono if mono else _font
	if align > 0.0:
		x -= align * font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	draw_string(font, Vector2(roundf(x), roundf(y)), value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)


func _diagram() -> void:
	for x in range(30, 1180, 32):
		draw_line(Vector2(x, 62), Vector2(x, 503), Color("17323a"))
	for y in range(90, 504, 32):
		draw_line(Vector2(1, y), Vector2(1179, y), Color("17323a"))

	_pipe("source", [Vector2(76, 282), Vector2(150, 282)])
	for key in ["pump_a", "pump_b"]:
		var y := 167 if key == "pump_a" else 397
		_pipe(key, [Vector2(150, 282), Vector2(150, y), Vector2(352, y), Vector2(352, 282)])
		_pump(key, Vector2(252, y))
	_pipe("filter", [Vector2(352, 282), Vector2(552, 282)])
	_pipe("main", [Vector2(552, 282), Vector2(624, 282)])
	_branch("n", 145, "Север")
	_branch("s", 282, "Юг")
	_branch("t", 419, "Резерв")
	for x in [150, 352, 552, 624]:
		draw_circle(Vector2(x, 282), 8, LINE)
		draw_circle(Vector2(x, 282), 4, TEXT)

	# Intake waves, pressure tap before filtration, and filter cartridge.
	draw_circle(Vector2(76, 282), 31, PANEL)
	draw_circle(Vector2(76, 282), 31, REVERSE, false, 3, true)
	for y in [274, 282, 290]:
		draw_polyline([Vector2(58, y), Vector2(67, y - 3), Vector2(76, y + 1),
			Vector2(85, y - 3), Vector2(94, y)], REVERSE, 2.5, true)
	_text(76, 230, "Водозабор", 17, TEXT, 0.5)
	_text(76, 337, "%.1f л/с" % _parts.source.flow, 16, REVERSE, 0.5)
	draw_line(Vector2(429, 282), Vector2(429, 175), LINE, 4)
	draw_circle(Vector2(429, 282), 5, TEXT)
	_text(429, 118, "Коллектор", 17, TEXT, 0.5)
	_gauge(Vector2(429, 167), _parts.g_header.pressure)
	draw_rect(Rect2(475, 246, 48, 72), PANEL)
	draw_rect(Rect2(475, 246, 48, 72), TEXT, false, 2)
	var wear: float = _parts.filter.wear
	for y in range(255, 317, 10):
		draw_line(Vector2(483, y + 4), Vector2(515, y - 4), FLOW.lerp(WARN, wear), 3, true)
	_text(499, 345, "Фильтр", 17, TEXT, 0.5)
	_text(499, 369, "ЗАСОР" if _parts.filter.blocked else "Износ %.1f%%" % (wear * 100), 16, GOLD if wear >= 0.09 else MUTED, 0.5)
	_text(585, 256, "%.1f л/с" % _parts.main.flow, 15, MUTED, 0.5)

	draw_rect(Rect2(1, 504, 1178, 65), PANEL)
	_text(26, 544, "Подача / спрос", 17, MUTED)
	var supplied: float = _parts.city_n.flow + _parts.city_s.flow
	var wanted: float = _parts.city_n.demand + _parts.city_s.demand
	_text(168, 545, "%.1f / %.1f л/с" % [supplied, wanted], 21, WARN if wanted - supplied > 0.01 else FLOW)
	for entry in [[574, FLOW, "Поток"], [736, REVERSE, "Обратный ход"], [962, LINE, "Нет потока"]]:
		draw_line(Vector2(entry[0], 537), Vector2(entry[0] + 30, 537), entry[1], 6)
		_text(entry[0] + 42, 543, entry[2], 17, TEXT)


func _pipe(key: String, points: PackedVector2Array) -> void:
	var flow: float = _parts[key].flow
	draw_polyline(points, LINE, 12, true)
	if absf(flow) < 0.005:
		return
	var color := FLOW if flow > 0 else REVERSE
	draw_polyline(points, color.darkened(0.45), 8, true)
	# Integrate actual signed flow so markers stop or reverse without jumping.
	var speed := signf(flow) * clampf(absf(flow) * 18, 19, 130)
	var offset: float = fposmod(_phase.get(key, 0.0) + speed * get_process_delta_time(), 36.0)
	_phase[key] = offset
	for i in range(1, points.size()):
		var length := points[i - 1].distance_to(points[i])
		var direction := points[i - 1].direction_to(points[i])
		var wing := direction.orthogonal() * 4
		while offset < length:
			var tip := points[i - 1] + direction * offset
			var tail := tip - direction * signf(flow) * 7
			draw_polyline([tail + wing, tip, tail - wing], color, 2.5, true)
			offset += 36
		offset -= length


func _pump(key: String, at: Vector2) -> void:
	var part = _parts[key]
	var color := FLOW if part.setting > 0 and not part.blocked else GOLD
	draw_circle(at, 30, PANEL)
	draw_circle(at, 30, color, false, 3, true)
	draw_colored_polygon([at + Vector2(-14, -19), at + Vector2(25, 0), at + Vector2(-14, 19)], color)
	_text(at.x, at.y - 46, "Насос А" if key == "pump_a" else "Насос Б", 18, TEXT, 0.5)
	_text(at.x, at.y + 55, "%.0f%%   /   %.1f л/с" % [part.setting * 100, part.flow], 17, color, 0.5)


func _gauge(at: Vector2, value: float) -> void:
	var angle := PI * (0.8 + 1.4 * clampf(value / 6.0, 0, 1))
	draw_circle(at, 29, TEXT)
	draw_arc(at, 23, PI * 0.8, PI * 1.97, 32, PANEL, 3, true)
	draw_arc(at, 23, PI * 1.97, PI * 2.2, 12, WARN, 3, true)
	draw_line(at, at + Vector2.from_angle(angle) * 22, Color("c23b1e"), 3, true)
	draw_circle(at, 4, INK)
	_text(at.x, at.y + 53, "%.2f бар" % value, 16, WARN if value >= 5 else TEXT, 0.5)


func _branch(suffix: String, y: int, title: String) -> void:
	var key := "valve_" + suffix
	var part = _parts[key]
	var points := PackedVector2Array([Vector2(624, 282)])
	if y != 282:
		points.append(Vector2(624, y))
	points.append(Vector2(851, y))
	if suffix == "t":
		points.append(Vector2(965, y))
	else:
		_pipe("city_" + suffix, [Vector2(851, y), Vector2(965, y)])
	_pipe(key, points)
	var color := GOLD if part.setting == 0 else TEXT
	draw_line(Vector2(730, y), Vector2(730, y - 21), color, 3)
	draw_line(Vector2(717, y - 21), Vector2(743, y - 21), color, 4)
	for end in [705, 755]:
		draw_colored_polygon([Vector2(end, y - 16), Vector2(730, y), Vector2(end, y + 16)], color)
	_text(730, y - 36, title, 17, TEXT, 0.5)
	_text(730, y + 47, "%.0f%%" % (part.setting * 100), 18, color, 0.5)
	_gauge(Vector2(851, y), _parts["g_" + suffix].pressure)
	if suffix == "t":
		var tank = _parts.tank
		var fill: float = 68 * tank.volume / tank.spec.capacity
		draw_rect(Rect2(938, y - 38, 54, 76), PANEL)
		draw_rect(Rect2(942, y + 34 - fill, 46, fill), REVERSE)
		draw_rect(Rect2(938, y - 38, 54, 76), TEXT, false, 2)
		_text(1013, y - 22, "Резервуар", 18, TEXT)
		_text(1013, y + 4, "%.1f / %.0f л" % [tank.volume, tank.spec.capacity], 18, REVERSE)
		if tank.overflow > 0.001:
			_text(1013, y + 29, "Перелив %.1f л/с" % tank.overflow, 15, WARN)
		else:
			_text(1013, y + 29, "%+.1f л/с" % part.flow, 16, MUTED)
		return
	var city = _parts["city_" + suffix]
	var deficit: float = city.demand - city.flow
	var tint := WARN if deficit > 0.01 else FLOW
	for x in [938, 957, 976]:
		var top := y - 32 if x == 957 else y - 14
		draw_rect(Rect2(x, top, 16, y + 28 - top), MUTED)
		for row in range(top + 6, y + 20, 10):
			draw_rect(Rect2(x + 4, row, 8, 5), INK)
	_text(1013, y - 22, "Северный район" if suffix == "n" else "Южный район", 17, TEXT)
	_text(1013, y + 4, "%.1f / %.1f л/с" % [city.flow, city.demand], 18, tint)
	_text(1013, y + 29, "Дефицит %.2f л/с" % deficit if deficit > 0.01 else "Спрос покрыт", 15, tint)


func _table() -> void:
	if _parts.size() > ROWS:
		_text(650, 38, "↑↓   Страница %d / %d" % [_page + 1, ceili(float(_parts.size()) / ROWS)],
			16, FLOW, 0.5)
	_text(22, 86, "ID", 14, MUTED)
	_text(156, 86, "Компонент", 14, MUTED)
	var columns := [456, 567, 674, 769, 858, 951, 1047, 1158]
	var labels := ["P, бар", "Q, л/с", "Лимит, л/с", "Режим", "R", "Износ", "V, л", "Спрос, л/с"]
	for i in columns.size():
		_text(columns[i], 86, labels[i], 14, MUTED, 1)
	var stride := 19.0
	var keys := _parts.keys().slice(_page * ROWS, (_page + 1) * ROWS)
	for index in keys.size():
		var key: String = keys[index]
		var part := _parts[key]
		var y := 92 + index * stride
		if index % 2 == 0:
			draw_rect(Rect2(1, y, 1178, stride), PANEL)
		var baseline := y + stride * 0.76
		_text(22, baseline, key, 15, FLOW, 0, true)
		_text(156, baseline, part.spec.label, 14, TEXT)
		var spec := part.spec
		var gauge := spec.kind == WaterSpec.Kind.GAUGE
		var link := not gauge and not spec.is_storage()
		var resistance := "%.3f" % part.resistance
		if spec.kind == WaterSpec.Kind.VALVE and part.setting == 0:
			resistance = "закр."
		var fields := ["%.3f" % part.pressure, "—" if gauge else "%+.3f" % part.flow,
			"%.2f" % spec.max_flow if link else "—",
			"%.0f%%" % (part.setting * 100) if spec.adjustable() else "—",
			resistance if link else "—",
			"%.2f%%" % (part.wear * 100) if spec.wear_rate > 0 or part.wear > 0 else "—",
			"%.3f" % part.volume if spec.is_storage() else "—",
			"%.2f" % part.demand if spec.kind == WaterSpec.Kind.CONSUMER else "—"]
		for i in fields.size():
			_text(columns[i], baseline, fields[i], 15, MUTED if fields[i] == "—" else TEXT, 1, true)
	draw_line(Vector2(18, 502), Vector2(1162, 502), LINE, 1)
	var diff: float = _water.balance_error()
	var titles := ["Время, с", "Начало, л", "Приток, л", "Город, л", "В зал, л", "Запас, л", "Невязка, л"]
	var values := [_water.elapsed, _water.initial_volume, _water.supplied, _water.delivered,
		_water.spilled + _water.leaked, _water.stored(), diff]
	for i in values.size():
		var x := 22 + 166 * i
		_text(x, 525, titles[i], 14, MUTED)
		var last := i == values.size() - 1
		var color := WARN if last and absf(diff) > 0.001 else FLOW
		_text(x, 551, ("%+.7f" if last else "%.2f") % values[i], 19, color, 0, true)
