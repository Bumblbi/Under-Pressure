class_name Workshop
extends Node
## Handles shared parts, inventory and ray interactions. Only the host calls act and advance.
const Art = preload("res://presentation/workshop_art.gd")
const SLOT_PIPE := 10
const SLOT_FUSE := 11
const CLAMP := 3
const DRAIN := 8
const LAMP := 9
const DROP := 1
const THROW := 2
const POWER := 3
var bay: ServiceBay
var systems: StationSystems
var items: Array[CarryBody] = []
var cabinet := false
var gate := false
var cover := false
var pipe := SLOT_PIPE
var fuse := SLOT_FUSE
var pressed := 0
var _button_time := 0.0
var _claimants := {}
var _goals: Array[Transform3D] = []
var _received := false
var _power_light := SpotLight3D.new()


func setup(view: ServiceBay, station: StationSystems, case: CarryBody) -> void:
	bay = view
	systems = station
	items.append(case)
	for i in ServiceBay.STOCK.size() + 2:
		var kind: String = ServiceBay.STOCK[i] if i < 9 else ("pipe" if i == 9 else "fuse")
		var body := Art.tool(kind, ServiceBay.NAMES[kind])
		body.name = "Part%d" % (i + 1)
		bay.get_parent().add_child(body)
		items.append(body)
		if i < ServiceBay.STOCK.size():
			body.global_position = bay.to_global(Vector3(bay.stock_x(i), 1.24, 0.4))
		else:
			body.store_part(true)
	for body in items:
		_goals.append(body.global_transform)
	bay.add_child(_power_light)
	_power_light.spot_range = 13
	_power_light.spot_angle = 24
	_power_light.spot_attenuation = 0.76
	_power_light.light_energy = 7.0
	_power_light.light_color = Color("fff1c7")
	_power_light.hide()


func held(id: int) -> CarryBody:
	for body in items:
		if body.holder == id:
			return body
	return null


func disconnect_actor(id: int) -> void:
	var body := held(id)
	if body:
		body.release()


func _claim(key: String, id: int) -> bool:
	var tick := Engine.get_physics_frames()
	if _claimants.has(key):
		var last: Vector2i = _claimants[key]
		if last.x != id and tick - last.y < 15:
			return false
	_claimants[key] = Vector2i(id, tick)
	return true


func order(id: int, code: int) -> bool:
	if code < 1 or code > 6 or not _claim(ServiceBay.KEYS[code - 1], id):
		return false
	if code == 3 and not systems.grid.motors and (not systems.fuse_ok or not systems.pipe_fitted or cover):
		return false
	systems.command(code)
	pressed = code
	_button_time = 0.22
	return true


func available(kind: String) -> bool:
	for item in items:
		if item.kind == kind and not item.stowed and not item.damaged:
			return true
	return false


func hint(target: InteractionTarget, body: CarryBody) -> String:
	if body and body.kind == "case":
		return "Отпустить ящик    ·    ПКМ  Бросить"
	if target and target.get_parent() is CarryBody:
		var other := target.get_parent() as CarryBody
		if not body:
			if other.kind == "drain" and other.powered:
				if systems.portable_zone < 0:
					return "Взять дренаж    ·    Включён, поставьте на пол"
				return "Взять дренаж    ·    Включён    ·    %.2f л/с" % systems.flood.portable_rate
			return "Взять    ·    " + other.title + ("    /    повреждено" if other.damaged else "")
	if target:
		var key := target.key
		if key == "cabinet":
			return "Закрыть шкаф" if cabinet else "Открыть шкаф"
		if key == "door":
			return "Закрыть дверь" if gate else "Открыть дверь"
		if key == "section":
			if not pipe:
				return "Установить целую трубу" if available("pipe") else "Целых труб нет"
			if systems.clamped:
				return "Снять хомут свободной рукой"
			if systems.crack and not available("pipe"):
				return "Труб нет    ·    Оставьте секцию и установите хомут"
			return "Ключ — снять   /   Хомут — сдержать течь" if systems.crack else "Секция исправна    ·    Ключ — снять"
		if key == "fuse":
			if systems.grid.motors:
				return "Сначала отключите приводы"
			if not systems.fuse_ok and not available("fuse"):
				return "Целых вставок нет"
			if cover and body and body.kind == "driver":
				return "Закрыть крышку F1    ·    Q освободить руки"
			if not cover:
				return "Открыть защиту F1    ·    Отвёртка"
			return "Извлечь вставку    ·    Пустые руки" if fuse else "Установить вставку F1"
		if key == "stop":
			return "Стоп    ·    Остановить оба насоса"
		if key == "reset":
			return "Автомат    ·    Взвести"
		if key in ServiceBay.KEYS:
			return ServiceBay.TITLES[ServiceBay.KEYS.find(key)] + "    ·    Переключить"
		if key == "filter":
			return "Снять засор    ·    Отвёртка"
		if key in StationSystems.VALVES and (body or systems.jammed[StationSystems.VALVES.find(key)]):
			return "Обслужить клапан    ·    Ключ"
		if key in ["pump_a", "pump_b"] and body:
			return "Обслужить привод    ·    Отвёртка"
		if not body:
			return target.prompt
	if body:
		return body.title + ("    ·    F  Питание" if body.kind in ["lamp", "drain"] else "") + "    ·    Q  Положить    ·    ПКМ  Бросить"
	return ""


func act(id: int, actor: Technician, adjust: int, hand: int) -> String:
	var body := held(id)
	if hand or (body and body.kind == "case"):
		if not body:
			return ""
		match hand:
			THROW:
				body.toss(actor)
				return "Бросок"
			POWER:
				if body.kind in ["lamp", "drain"]:
					body.powered = not body.powered
					if body.powered and body.kind == "drain":
						return "Включён    ·    Q  Опустите насос на пол"
					return "Включено" if body.powered else "Выключено"
				return "Наведите инструмент на узел"
			_:
				if not adjust:
					body.release()
				return ""
	var target := InteractionTarget.in_sight(actor, body)
	if not target:
		return ""
	if body and body.global_position.distance_to(actor.camera.global_position) > 2.8:
		return "Подтяните инструмент ближе"
	var key := target.key
	if target.get_parent() is CarryBody:
		if body:
			return "Сначала положите предмет    ·    Q"
		if not adjust:
			target.activated.emit(id)
		return ""
	if key.begins_with("station_"):
		if not adjust and not order(id, ServiceBay.KEYS.find(key.trim_prefix("station_")) + 1):
			return "Занято или отсутствует деталь"
		return ""
	if key in ServiceBay.KEYS:
		var code := ServiceBay.KEYS.find(key) + 1
		if not cabinet or bay.shutter.position.y < 2.92 or adjust:
			return ""
		if not order(id, code):
			return "Занято или отсутствует деталь"
		return ""
	if adjust and (body or not systems.water.parts.has(key)):
		return ""
	if not _claim(key, id):
		return "С этим узлом уже работает напарник"
	if key == "cabinet":
		cabinet = not cabinet
		return ""
	if key == "door":
		if not _clear_door():
			return "Проход занят"
		gate = not gate
		return ""
	if key in StationSystems.VALVES or key in ["pump_a", "pump_b"]:
		if not body:
			if adjust:
				target.adjusted.emit(id, adjust)
			else:
				target.activated.emit(id)
			return ""
	if not systems.service_ready():
		return "Остановите А и Б    ·    До 50 °C    ·    Вода ниже 4 см"
	var tool := body.kind if body else ""
	return _service(key, tool, body, id)


func _clear_door() -> bool:
	# Swept bounds over 1.54 m of travel. Only the handle projects beyond the leaf.
	return _free_path(Vector3(6.58, 1.19, 1.48), Vector3(3.12, 2.38, 0.16)) \
		and _free_path(Vector3(6.02, 1.09, 1.48), Vector3(1.625, 0.45, 0.36))


func _free_path(center: Vector3, size: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var volume := BoxShape3D.new()
	volume.size = size
	query.shape = volume
	query.transform = Transform3D(bay.global_basis, bay.to_global(center))
	query.collision_mask = 6
	return bay.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _service(key: String, tool: String, body: CarryBody, id: int) -> String:
	if key == "fuse":
		if not cabinet or bay.shutter.position.y < 2.92:
			return "Откройте шкаф"
		if systems.grid.motors:
			return "Выключите приводы"
		if tool == "driver":
			cover = not cover
			return "Крышка F1 открыта" if cover else "Крышка F1 закрыта"
		if not cover:
			return "Нужна отвёртка"
		if fuse and not body:
			_extract(fuse, id, key)
			fuse = 0
			systems.fuse_ok = false
			return "Вставка извлечена"
		if not fuse and tool == "fuse" and not body.damaged:
			fuse = items.find(body)
			body.store_part(true)
			systems.fuse_ok = true
			cover = false
			return "F1 установлен"
		return "Нужна целая вставка и пустое гнездо"
	if key == "section":
		if systems.clamped:
			if body:
				return "Освободите руки"
			systems.clamped = false
			_extract(CLAMP, id, key)
			return "Хомут снят"
		if pipe and tool == "clamp" and systems.crack:
			systems.clamped = true
			body.store_part(true)
			return "Течь локализована    ·    При разрыве замените секцию"
		if pipe and tool == "wrench":
			items[pipe].damaged = systems.crack > 0
			_extract(pipe, 0, key)
			pipe = 0
			systems.pipe_fitted = false
			systems.grid.motors = false
			return "Секция снята    ·    Установите целую трубу"
		if not pipe and tool == "pipe" and not body.damaged:
			pipe = items.find(body)
			body.store_part(true)
			systems.repair("main")
			return "Секция установлена    ·    Включите приводы"
		return "Проверьте инструмент и состояние секции"
	if key in StationSystems.VALVES and tool == "wrench":
		systems.repair(key)
		return "Клапан свободен"
	if key == "filter" and tool == "driver":
		systems.repair(key)
		return "Фильтр очищен"
	if key in ["pump_a", "pump_b"] and tool == "driver":
		systems.repair(key)
		return "Привод восстановлен"
	return "Нужен другой инструмент"


func _extract(index: int, actor_id: int, key: String) -> void:
	var part := items[index]
	part.global_basis = bay.global_basis
	part.global_position = bay.targets[key].get_parent().global_position + bay.global_basis.z * 0.88
	part.store_part(false)
	part.sleeping = false
	if actor_id:
		part.take(actor_id)


func advance(workers: Dictionary[int, Technician]) -> void:
	for body in items:
		if body.holder:
			body.follow(workers[body.holder])
	var drain := items[DRAIN]
	systems.portable_zone = -1
	if drain.powered and not drain.holder and drain.global_position.y < 0.31 and drain.linear_velocity.length() < 0.5:
		systems.portable_zone = FloodZones.zone_at(drain.global_position)


func sync_fuse() -> void:
	if fuse and not systems.fuse_ok:
		items[fuse].damaged = true


func display(delta: float, workers: Dictionary[int, Technician], replica: bool) -> void:
	if not replica:
		_button_time = maxf(0, _button_time - delta)
		if _button_time == 0:
			pressed = 0
		if not gate and bay.door.position.x > 5.82 and not _clear_door():
			gate = true
	bay.display(systems, cabinet, gate, cover, fuse != 0, pressed, delta)
	for i in items.size():
		var body := items[i]
		if i and not body.stowed:
			var mark := body.get_node("Fault") as MeshInstance3D
			mark.visible = body.damaged or body.powered
			if i == DRAIN or i == LAMP:
				mark.material_override.albedo_color = Art.MINT
		if replica and not body.stowed:
			body.global_transform = body.global_transform.interpolate_with(_goals[i], minf(delta * 26, 1))
	var lamp := items[LAMP]
	_power_light.visible = lamp.powered and workers.has(lamp.holder)
	if _power_light.visible:
		_power_light.global_transform = workers[lamp.holder].camera.global_transform


func pack_poses() -> PackedFloat32Array:
	var data := PackedFloat32Array()
	for body in items:
		var pos := body.global_position
		var q := body.global_basis.get_rotation_quaternion()
		data.append_array(PackedFloat32Array([pos.x, pos.y, pos.z, q.x, q.y, q.z, q.w]))
	return data


func pack_state() -> PackedInt32Array:
	var data := PackedInt32Array([int(cabinet), int(gate), int(cover), pipe, fuse, pressed])
	for body in items:
		data.append(body.holder)
		data.append(int(body.stowed) + 2 * int(body.damaged) + 4 * int(body.powered))
	return data


func receive(poses: PackedFloat32Array, data: PackedInt32Array, new_round := false) -> bool:
	if poses.size() != items.size() * 7 or data.size() != items.size() * 2 + 6:
		return false
	cabinet = bool(data[0])
	gate = bool(data[1])
	cover = bool(data[2])
	pipe = data[3]
	fuse = data[4]
	pressed = data[5]
	for i in items.size():
		var body := items[i]
		var j := i * 7
		var q := Quaternion(poses[j+3], poses[j+4], poses[j+5], poses[j+6]).normalized()
		_goals[i] = Transform3D(Basis(q), Vector3(poses[j], poses[j+1], poses[j+2]))
		var flags := data[7 + i * 2]
		body.holder = data[6 + i * 2]
		var moved := body.stowed != bool(flags & 1)
		if moved or not _received or new_round:
			body.store_part(bool(flags & 1), true)
			body.global_transform = _goals[i]
		body.target.enabled = not body.stowed and not body.holder
		body.damaged = bool(flags & 2)
		body.powered = bool(flags & 4)
	_received = true
	return true


## Authority only. On the host, _goals retains the original placement of every item.
func reset_shift(station: StationSystems) -> void:
	systems = station
	_claimants.clear()
	pipe = SLOT_PIPE
	fuse = SLOT_FUSE
	gate = false
	cabinet = false
	cover = false
	pressed = 0
	_button_time = 0.0
	for i in items.size():
		var body := items[i]
		body.store_part(true)
		body.damaged = false
		body.powered = false
		body.global_transform = _goals[i]
		body.store_part(i >= SLOT_PIPE)
		body.sleeping = false
	bay.display(systems, false, false, false, true, 0, 1.0)
