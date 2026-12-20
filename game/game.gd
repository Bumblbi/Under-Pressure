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

var shift: WorkShift
var shift_view: ShiftView
var systems: StationSystems
var water := WaterNetwork.new()
var controls: Dictionary[String, InteractionTarget] = {}
var workers: Dictionary[int, Technician] = {}
var slots: Dictionary[int, int] = {}
var active := false
var port := StationSession.PORT
var leaving := false
@onready var workshop: Workshop = $Workshop
var _notes := {}
var _gloves: Node3D
var _reach := 0.0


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
	workshop.setup($ServiceBay, systems, item)
	ui.dispatch.ordered.connect(session.order)
	controls["pump_a"] = switch_target
	controls.merge($WaterRig.targets)
	for key in controls:
		controls[key].key = key
		if key == "filter":
			continue
		controls[key].activated.connect(_toggle.bind(key))
		controls[key].adjusted.connect(_adjust.bind(key))
	_display_water()
	ui.start_requested.connect(_menu_start)
	ui.restart_requested.connect(_restart_shift)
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
	elif "--shift" in args and args.find("--shift")+1 < args.size():
		start("host" if "--host" in args else "solo", "", int(args[args.find("--shift")+1]))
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
	$Works.display(systems, get_physics_process_delta_time(), shift)
	for key in controls:
		if key == "filter":
			continue
		var part := water.parts[key]
		var index := StationSystems.VALVES.find(key)
		if index >= 0 and systems.jammed[index]:
			controls[key].prompt = part.spec.label + "    ·    ЗАКЛИНИЛО    ·    Нужен ключ"
			continue
		var action := "Закрыть" if part.setting > 0 else "Открыть"
		if part.spec.kind == WaterSpec.Kind.PUMP:
			action = "Остановить" if part.setting > 0 else "Запустить"
		if part.spec.kind == Kind.VALVE and part.setting >= 0.75 and part.inlet.pressure > 1.0:
			action = "Резко закрыть  ·  риск клина"
		controls[key].prompt = "%s    ·    %s  %d%%    ·    Колесо / ↑↓   ±25%%" % [
			action, part.spec.label, roundi(part.setting * 100)]


func _menu_start(kind: String, address: String) -> void:
	start(kind, address, ui.scenario.selected)


func _new_shift(index: int, serial: int) -> void:
	shift = WorkShift.new(index, serial)
	if not shift_view:
		shift_view = ShiftView.new()
		add_child(shift_view)
	if session.mode != "join":
		shift.prepare(systems)
	print("SHIFT round=", serial, " profile=", index)


func _restart_shift() -> void:
	if not shift or session.mode == "join" or shift.phase != WorkShift.Phase.DONE:
		return
	water.configure(layout)
	systems = StationSystems.new(water)
	workshop.reset_shift(systems)
	_notes.clear()
	for id in workers:
		var actor := workers[id]
		actor.position = Vector3(SPAWNS[slots[id]],0.02,3)
		actor.velocity = Vector3.ZERO
		actor.jet_cooldown = 0.0
		session.commands[id] = StationSession.Command.new()
		actor.set_look(Vector2(0,-0.1))
	_new_shift(shift.index, shift.round_id+1)
	ui.enter_session()


func start(kind: String, address: String = "", scenario := -1) -> void:
	if not session.mode.is_empty():
		return
	if kind == "cascade":
		get_tree().change_scene_to_file("res://game/cascade.tscn")
		return
	var result := session.start(kind, address.strip_edges(), port)
	if result != OK:
		ui.message.text = "Проверьте IP-адрес" if kind == "join" else "Не удалось открыть порт %d" % port
		return
	for body in workshop.items:
		body.freeze = kind == "join" or body.stowed
	if kind == "join":
		ui.connecting()
	else:
		if scenario >= 0 and scenario < WorkShift.RULES.data.profiles.size():
			_new_shift(scenario, 1)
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
		_gloves = WorkshopArt.gloves(worker.camera)
	workers[id] = worker
	slots[id] = slot


func _remove(id: int) -> void:
	workshop.disconnect_actor(id)
	_notes.erase(id)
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
	var hand := 0
	if enabled:
		if Input.is_action_just_pressed("drop_item"):
			hand = Workshop.DROP
		elif Input.is_action_just_pressed("throw_item"):
			hand = Workshop.THROW
		elif Input.is_action_just_pressed("tool_power"):
			hand = Workshop.POWER
		if hand or adjust or Input.is_action_just_pressed("use"):
			_reach = 1.0
	session.submit(move, worker.get_look(), enabled and Input.is_action_pressed("sprint"),
		enabled and Input.is_action_pressed("crouch"), enabled and Input.is_action_just_pressed("jump"),
		enabled and Input.is_action_just_pressed("use"), adjust if enabled else 0, hand)
	if session.mode != "join":
		_advance(delta)
	workshop.display(delta, workers, session.mode == "join")
	for worker_id in workers:
		workers[worker_id].carrying = workshop.held(worker_id) != null
	_display_water()
	var body := workshop.held(id)
	var target := InteractionTarget.in_sight(worker, body)
	var prompt := workshop.hint(target, body)
	if not prompt.is_empty() and (target or (body and body.kind == "case")):
		prompt = "E     " + prompt
	_gloves.visible = enabled
	_reach = move_toward(_reach, 0, delta * 4)
	_gloves.position.y = lerpf(_gloves.position.y, (0.047 if body else 0.0) + _reach * 0.044, 0.32)
	_gloves.rotation.z = _reach * 0.13
	_gloves.position.z = -_reach * 0.08
	if _notes.has(id) and _notes[id][1] > Engine.get_physics_frames():
		prompt = _notes[id][0]
	ui.update_hud(session.mode, workers.size(), systems, prompt, workshop.items[Workshop.DRAIN].powered)
	if shift:
		var hint := shift_view.refresh(shift, systems, controls, $ServiceBay)
		ui.shift_status(shift, hint, session.mode == "join")


func _impact(id: int, worker: Technician, delta: float) -> void:
	worker.jet_cooldown = maxf(worker.jet_cooldown-delta,0)
	if worker.jet_cooldown > 0 or systems.leak_rate < 1.0:
		return
	var chest := worker.position + Vector3.UP * (0.65 if worker.crouched else 1.0)
	var contact := Geometry3D.get_closest_point_to_segment(chest, FloodZones.FLANGE, FloodZones.IMPACT)
	if chest.distance_to(contact) > 0.58:
		return
	worker.jet_cooldown = 1.6
	worker.velocity += Vector3(1.7,0,6.8)
	var tool := workshop.held(id)
	if tool:
		tool.release()
		tool.linear_velocity = Vector3(1,2,3)
	_notes[id] = ["Смывает!    •    Выйдите из струи", Engine.get_physics_frames()+75]


func _advance(delta: float) -> void:
	if not shift or shift.phase != WorkShift.Phase.DONE:
		_step_world(delta)
		if shift and shift.phase == WorkShift.Phase.DONE:
			for body in workshop.items:
				body.freeze = true
	if session.mode == "host" and workers.size() > 1 and Engine.get_physics_frames() % 3 == 0:
		var states := {}
		for id in workers:
			var worker := workers[id]
			states[id] = [slots[id], worker.position, worker.velocity, worker.get_look(), worker.crouched,
				_notes[id][0] if _notes.has(id) and _notes[id][1] > Engine.get_physics_frames() else ""]
		session.publish(states, systems.snapshot(), workshop.pack_poses(), workshop.pack_state(), shift.snapshot() if shift else [])


func _step_world(delta: float) -> void:
	for id in workers:
		var worker := workers[id]
		var cmd := session.commands[id]
		if Time.get_ticks_msec() - cmd.last_motion > StationSession.TIMEOUT_MSEC:
			cmd.move = Vector2.ZERO
			cmd.sprint = false
		if cmd.order != 0:
			workshop.order(id, cmd.order)
			cmd.order = 0
		var depth := systems.flood.immersion(worker.position)
		var interacting := cmd.use or cmd.adjust != 0 or cmd.hand != 0
		worker.simulate(delta, cmd.move, cmd.use_look if interacting else cmd.look, cmd.sprint, cmd.low, cmd.jump, depth, shift != null)
		if interacting:
			var note := workshop.act(id, worker, cmd.adjust, cmd.hand)
			_notes[id] = [note, Engine.get_physics_frames() + (65 if note else 0)]
		if shift:
			_impact(id, worker, delta)
		cmd.hand = 0
		cmd.jump = false
		cmd.use = false
		cmd.adjust = 0
	workshop.advance(workers)
	if shift:
		shift.tick(systems, delta, workers.size())
	else:
		systems.step(delta)
	workshop.sync_fuse()


func _receive(states: Dictionary, data: PackedFloat64Array, poses: PackedFloat32Array, props: PackedInt32Array, ledger: Array) -> void:
	if leaving:
		return
	var new_round := false
	if not ledger.is_empty():
		if ledger.size() != 18 or ledger[0] < 0 or ledger[0] >= WorkShift.RULES.data.profiles.size():
			_leave("Версии смены не совпадают")
			return
		if not shift or shift.round_id != ledger[1]:
			_new_shift(ledger[0], ledger[1])
			if active:
				ui.enter_session()
				new_round = true
				workers[session.local_id].set_look(Vector2(0,-0.1))
		shift.receive(ledger)
		if shift.phase != WorkShift.Phase.PREP:
			shift.apply_rates(systems)
		else:
			water.parts.city_n.order_rate = -1
			water.parts.city_s.order_rate = -1
	if not systems.apply_snapshot(data) or not workshop.receive(poses, props, new_round):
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
		if id == session.local_id:
			_notes[id] = [state[5], Engine.get_physics_frames() + (65 if state[5] else 0)]
	if not active:
		_begin()
