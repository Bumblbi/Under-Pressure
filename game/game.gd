extends Node3D
## Composition root for the test hall. Only an authority advances the world.

const PLAYER := preload("res://player/player.tscn")
const SPAWNS := [0.0, 1.35, -1.35, 2.7]

@onready var session: StationSession = $Session
@onready var ui: StationUI = $Interface
@onready var item: CarryBody = $ToolCase
@onready var switch_target: InteractionTarget = $Console/Target

var pump := Pump.new()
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
	switch_target.activated.connect(func(_id: int): pump.toggle())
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
	elif "--host" in args:
		start("host")
	elif "--join" in args:
		var i := args.find("--join") + 1
		start("join", args[i] if i < args.size() else "127.0.0.1")
	elif "--solo" in args:
		start("solo")
	print("HALL READY")


func start(kind: String, address: String = "") -> void:
	if not session.mode.is_empty():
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
	var enabled := not ui.overlay.visible
	var move := Input.get_vector("left", "right", "forward", "back") if enabled else Vector2.ZERO
	session.submit(move, worker.get_look(), enabled and Input.is_action_pressed("sprint"),
		enabled and Input.is_action_pressed("crouch"), enabled and Input.is_action_just_pressed("jump"),
		enabled and Input.is_action_just_pressed("use"))
	if session.mode != "join":
		_advance(delta)
	elif item.global_transform != item_goal:
		item.global_transform = item.global_transform.interpolate_with(item_goal, minf(delta * 22, 1.0))
	for worker_id in workers:
		workers[worker_id].carrying = item.holder == worker_id
	$Console/View.display_state(pump.running, pump.pressure)
	switch_target.prompt = "Остановить насос" if pump.running else "Запустить насос"
	var prompt := ""
	if item.holder == id:
		prompt = "Отпустить ящик"
	else:
		var target := InteractionTarget.in_sight(worker)
		if target:
			prompt = target.prompt
	ui.update_hud(session.mode, workers.size(), pump.running, pump.pressure, prompt)


func _advance(delta: float) -> void:
	for id in workers:
		var worker := workers[id]
		var cmd := session.commands[id]
		if Time.get_ticks_msec() - cmd.last_motion > StationSession.TIMEOUT_MSEC:
			cmd.move = Vector2.ZERO
			cmd.sprint = false
		worker.simulate(delta, cmd.move, cmd.use_look if cmd.use else cmd.look, cmd.sprint, cmd.low, cmd.jump)
		if cmd.use:
			_use(id)
		cmd.jump = false
		cmd.use = false
	if item.holder:
		item.follow(workers[item.holder])
	pump.step(delta)
	if session.mode == "host" and Engine.get_physics_frames() % 3 == 0:
		var states := {}
		for id in workers:
			var worker := workers[id]
			states[id] = [slots[id], worker.position, worker.velocity, worker.get_look(), worker.crouched]
		session.publish(states, pump.running, pump.pressure, item.global_transform, item.holder)


func _use(id: int) -> void:
	if item.holder == id:
		item.release()
		return
	var target := InteractionTarget.in_sight(workers[id])
	if target:
		target.activated.emit(id)


func _receive(states: Dictionary, running: bool, pressure: float, pose: Transform3D, holder: int) -> void:
	if leaving:
		return
	for id in workers.keys():
		if not states.has(id):
			_remove(id)
	for id: int in states:
		var state: Array = states[id]
		if not workers.has(id):
			_add(id, state[0])
		workers[id].apply_snapshot(state[1], state[2], state[3], state[4])
	pump.running = running
	pump.pressure = pressure
	item_goal = pose
	item.holder = holder
	item.target.enabled = holder == 0
	if not active:
		item.global_transform = pose
		_begin()
