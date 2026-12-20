extends Node3D
## Composition root for the test hall. Only an authority advances the world.

const PLAYER := preload("res://player/player.tscn")
const SPAWNS := [0.0, 1.35, -1.35, 2.7]
const Kind := WaterSpec.Kind
const STATION_BINDINGS := {
	"clean": Kind.JUNCTION, "pump_a": Kind.PUMP, "pump_b": Kind.PUMP, "source": Kind.SOURCE,
	"filter": Kind.FILTER, "main": Kind.PIPE, "tank": Kind.TANK,
	"valve_n": Kind.VALVE, "valve_s": Kind.VALVE, "valve_t": Kind.VALVE,
	"city_n": Kind.CONSUMER, "city_s": Kind.CONSUMER,
	"g_header": Kind.GAUGE, "g_n": Kind.GAUGE, "g_s": Kind.GAUGE, "g_t": Kind.GAUGE,
}

@export var exercise := false
@export var layout: WaterLayout
@onready var session: StationSession = $Session
@onready var ui: StationUI = $Interface
@onready var item: CarryBody = $ToolCase
@onready var switch_target: InteractionTarget = $Console/Target

var systems: StationSystems
var water := WaterNetwork.new()
var controls: Dictionary[String, InteractionTarget] = {}
var workers: Dictionary[int, Technician] = {}
var slots: Dictionary[int, int] = {}
var active := false
var port := StationSession.PORT
var leaving := false
var item_goal: Transform3D


func _ready() -> void:
	$Overview.look_at(Vector3(-2.2, 1.7, -1.6))
	item.hide()
	session.arrived.connect(_spawn_host_side)
	session.departed.connect(_remove)
	session.failed.connect(_leave)
	session.received.connect(_receive)
	var error := water.configure(layout)
	if error.is_empty():
		for key in STATION_BINDINGS:
			if not water.parts.has(key) or water.parts[key].spec.kind != STATION_BINDINGS[key]:
				error = "Missing or incompatible station component: " + key
				break
	if not error.is_empty():
		push_error(error)
		ui.message.text = "Ошибка конфигурации сети"
		return
	systems = StationSystems.new(water)
	ui.dispatch.ordered.connect(session.order)
	controls["pump_a"] = switch_target
	controls.merge($WaterRig.targets)
	for key in controls:
		controls[key].activated.connect(_toggle.bind(key))
		controls[key].adjusted.connect(_adjust.bind(key))
	_display_water()
	ui.start_requested.connect(start)
	ui.leave_requested.connect(_leave)
	var returning := get_tree().has_meta("disconnect_reason")
	if returning:
		ui.message.text = get_tree().get_meta("disconnect_reason")
		get_tree().remove_meta("disconnect_reason")
	var args := OS.get_cmdline_user_args()
	if "--port" in args and args.find("--port") + 1 < args.size():
		port = clampi(int(args[args.find("--port") + 1]), 1024, 65535)
	if returning:
		print("MENU RESTORED")
	elif exercise:
		systems.start_exercise()
		start("host" if "--host" in args else "solo")
	elif "--cascade" in args:
		start.call_deferred("cascade")
	elif "--host" in args:
		start("host")
	elif "--join" in args:
		var i := args.find("--join") + 1
		start("join", args[i] if i < args.size() else "127.0.0.1")
	elif "--solo" in args:
		start("solo")
	print("HALL READY")


func _toggle(_actor: int, key: String) -> void:
	systems.adjust(key, 0.0 if water.parts[key].setting > 0 else 1.0)


func _adjust(_actor: int, direction: int, key: String) -> void:
	systems.adjust(key, water.parts[key].setting + direction * 0.25)


func _display_water() -> void:
	if session.mode != "join":
		$FloodView.refresh(systems)
	$Console/View.display_state(water.parts.pump_a.setting, water.parts.g_header.pressure,
		water.parts.pump_a.blocked)
	$WaterRig.display_state(water)
	for key in controls:
		var part := water.parts[key]
		var index := StationSystems.VALVES.find(key)
		if index >= 0 and systems.jammed[index]:
			controls[key].prompt = part.spec.label + "    ·    ЗАКЛИНИЛО    ·    F2  Сервис"
			continue
		var action := "Закрыть" if part.setting > 0 else "Открыть"
		if part.spec.kind == WaterSpec.Kind.PUMP:
			action = "Остановить" if part.setting > 0 else "Запустить"
		if part.spec.kind == Kind.VALVE and part.setting >= 0.75 and part.inlet.pressure > 1.0:
			action = "Резко закрыть  ·  риск клина"
		controls[key].prompt = "%s    ·    %s  %d%%    ·    Колесо / ↑↓   ±25%%" % [
			action, part.spec.label, roundi(part.setting * 100)]


func start(kind: String, address: String = "") -> void:
	if not session.mode.is_empty():
		return
	if kind == "cascade":
		get_tree().change_scene_to_file("res://game/cascade.tscn")
		return
	var result := session.start(kind, address.strip_edges(), port)
	if result != OK:
		ui.message.text = "Проверьте IP-адрес" if kind == "join" else "Не удалось открыть порт %d" % port
		return
	item.freeze = kind == "join"
	if kind == "join":
		ui.connecting()
	else:
		_begin()


func _begin() -> void:
	active = true
	item.show()
	ui.enter_session()
	print("PLAYING ", session.mode, " id=", session.local_id, " players=", workers.size())


func _leave(reason: String = "") -> void:
	if leaving:
		return
	leaving = true
	active = false
	get_tree().set_meta("disconnect_reason", reason)
	_reset.call_deferred()


func _reset() -> void:
	session.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if exercise:
		get_tree().change_scene_to_file("res://game/station_test.tscn")
	else:
		get_tree().reload_current_scene()


func _spawn_host_side(id: int) -> void:
	for slot in SPAWNS.size():
		if slot not in slots.values():
			_add(id, slot)
			return


func _add(id: int, slot: int) -> void:
	var worker: Technician = PLAYER.instantiate()
	worker.name = str(id)
	worker.position = Vector3(SPAWNS[slot], 0.02, 3.0)
	$Workers.add_child(worker)
	worker.configure(id == session.local_id, slot)
	if id == session.local_id:
		worker.set_look(Vector2(0, -0.10))
	workers[id] = worker
	slots[id] = slot


func _remove(id: int) -> void:
	if item.holder == id:
		item.release()
	workers[id].queue_free()
	workers.erase(id)
	slots.erase(id)


func _physics_process(delta: float) -> void:
	if not active or leaving:
		return
	var id := session.local_id
	var worker := workers[id]
	var enabled := not ui.overlay.visible and not ui.panel.visible and not ui.dispatch.visible
	var move := Input.get_vector("left", "right", "forward", "back") if enabled else Vector2.ZERO
	var adjust := int(Input.is_action_just_pressed("increase")) - int(Input.is_action_just_pressed("decrease"))
	session.submit(move, worker.get_look(), enabled and Input.is_action_pressed("sprint"),
		enabled and Input.is_action_pressed("crouch"), enabled and Input.is_action_just_pressed("jump"),
		enabled and Input.is_action_just_pressed("use"), adjust if enabled else 0)
	if session.mode != "join":
		_advance(delta)
	elif item.global_transform != item_goal:
		item.global_transform = item.global_transform.interpolate_with(item_goal, minf(delta * 22, 1.0))
	for worker_id in workers:
		workers[worker_id].carrying = item.holder == worker_id
	_display_water()
	var prompt := ""
	if item.holder == id:
		prompt = "Отпустить ящик"
	else:
		var target := InteractionTarget.in_sight(worker)
		if target:
			prompt = target.prompt
	ui.update_hud(session.mode, workers.size(), systems, prompt)


func _advance(delta: float) -> void:
	for id in workers:
		var worker := workers[id]
		var cmd := session.commands[id]
		if Time.get_ticks_msec() - cmd.last_motion > StationSession.TIMEOUT_MSEC:
			cmd.move = Vector2.ZERO
			cmd.sprint = false
		if cmd.order != 0:
			systems.command(cmd.order)
			cmd.order = 0
		var depth := systems.flood.immersion(worker.position)
		var interacting := cmd.use or cmd.adjust != 0
		worker.simulate(delta, cmd.move, cmd.use_look if interacting else cmd.look, cmd.sprint, cmd.low, cmd.jump, depth)
		if interacting:
			_use(id, cmd.adjust)
		cmd.jump = false
		cmd.use = false
		cmd.adjust = 0
	if item.holder:
		item.follow(workers[item.holder])
	systems.step(delta)
	if session.mode == "host" and workers.size() > 1 and Engine.get_physics_frames() % 3 == 0:
		var states := {}
		for id in workers:
			var worker := workers[id]
			states[id] = [slots[id], worker.position, worker.velocity, worker.get_look(), worker.crouched]
		session.publish(states, systems.snapshot(), item.global_transform, item.holder)


func _use(id: int, adjust: int) -> void:
	if item.holder == id:
		if adjust == 0:
			item.release()
		return
	var target := InteractionTarget.in_sight(workers[id])
	if target and adjust:
		target.adjusted.emit(id, adjust)
	elif target:
		target.activated.emit(id)


func _receive(states: Dictionary, data: PackedFloat64Array, pose: Transform3D, holder: int) -> void:
	if leaving:
		return
	if not systems.apply_snapshot(data):
		_leave("Версии станции не совпадают")
		return
	# A network snapshot may arrive between physics frames.
	$FloodView.refresh(systems)
	for id in workers.keys():
		if not states.has(id):
			_remove(id)
	for id: int in states:
		var state: Array = states[id]
		if not workers.has(id):
			_add(id, state[0])
		workers[id].apply_snapshot(state[1], state[2], state[3], state[4])
	item_goal = pose
	item.holder = holder
	item.target.enabled = holder == 0
	if not active:
		item.global_transform = pose
		_begin()
