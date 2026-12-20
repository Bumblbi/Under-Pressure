class_name StationSession
extends Node
## Only the server keeps commands. All RPCs stay on this fixed node path.

signal arrived(id: int)
signal departed(id: int)
signal failed(reason: String)
signal received(workers: Dictionary, water: PackedFloat64Array, poses: PackedFloat32Array, props: PackedInt32Array, shift: Array)

const PORT := 28707
const CAPACITY := 4
const SERVER := 1
const LOOK_LIMIT := 1.52
const TIMEOUT_MSEC := 350

class Command:
	var move := Vector2.ZERO
	var look := Vector2.ZERO
	var sprint := false
	var low := false
	var jump := false
	var use := false
	var hand := 0
	var adjust := 0
	var use_look := Vector2.ZERO
	var last_motion := 0
	var last_action := -150
	var order := 0
	var last_order := -1

var commands: Dictionary[int, Command] = {}
var mode := ""
var local_id := 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_connected)
	multiplayer.peer_disconnected.connect(_on_disconnected)
	multiplayer.connected_to_server.connect(_on_joined)
	multiplayer.connection_failed.connect(func(): failed.emit("Не удалось подключиться к хосту"))
	multiplayer.server_disconnected.connect(func(): failed.emit("Хост завершил сеанс"))


func start(kind: String, address: String = "", port: int = PORT) -> Error:
	if kind != "solo":
		var peer := ENetMultiplayerPeer.new()
		var result: Error
		if kind == "host":
			if "--loopback" in OS.get_cmdline_user_args():
				peer.set_bind_ip("127.0.0.1")
			result = peer.create_server(port, CAPACITY - 1)
			multiplayer.server_relay = false
		else:
			if not address.is_valid_ip_address():
				return ERR_INVALID_PARAMETER
			result = peer.create_client(address, port)
		if result != OK:
			return result
		multiplayer.multiplayer_peer = peer
	mode = kind
	if mode != "join":
		local_id = SERVER
		_on_connected(SERVER)
	print("SESSION ", mode, " port=", port)
	return OK


func close() -> void:
	mode = ""
	local_id = 0
	commands.clear()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _on_joined() -> void:
	local_id = multiplayer.get_unique_id()
	print("CONNECTED local=", local_id)


func _on_connected(id: int) -> void:
	if multiplayer.is_server() and commands.size() < CAPACITY and not commands.has(id):
		commands[id] = Command.new()
		arrived.emit(id)
		print("ROSTER +", id, " players=", commands.size())


func _on_disconnected(id: int) -> void:
	if commands.erase(id):
		departed.emit(id)
		print("ROSTER -", id, " players=", commands.size())


func submit(move: Vector2, look: Vector2, sprint: bool, low: bool, jump: bool, use: bool, adjust: int, hand := 0) -> void:
	if mode == "join":
		_motion.rpc_id(SERVER, move, look, sprint, low)
		if jump or use or adjust or hand:
			_action.rpc_id(SERVER, jump, use, look, adjust, hand)
	else:
		_store_motion(local_id, move, look, sprint, low)
		if jump or use or adjust or hand:
			_store_action(local_id, jump, use, look, adjust, hand)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _motion(move: Vector2, look: Vector2, sprint: bool, low: bool) -> void:
	if mode == "host":
		_store_motion(multiplayer.get_remote_sender_id(), move, look, sprint, low)


@rpc("any_peer", "call_remote", "reliable", 0)
func _action(jump: bool, use: bool, look: Vector2, adjust: int, hand: int) -> void:
	if mode == "host":
		_store_action(multiplayer.get_remote_sender_id(), jump, use, look, adjust, hand)


func _bounded(look: Vector2) -> Vector2:
	return Vector2(wrapf(look.x, -PI, PI), clampf(look.y, -LOOK_LIMIT, LOOK_LIMIT))


func _store_motion(id: int, move: Vector2, look: Vector2, sprint: bool, low: bool) -> void:
	if not commands.has(id) or not move.is_finite() or not look.is_finite():
		return
	var cmd := commands[id]
	cmd.move = move.limit_length()
	cmd.look = _bounded(look)
	cmd.sprint = sprint
	cmd.low = low
	cmd.last_motion = Time.get_ticks_msec()


func _store_action(id: int, jump: bool, use: bool, look: Vector2, adjust := 0, hand := 0) -> void:
	if not commands.has(id) or not look.is_finite() or adjust < -1 or adjust > 1 or hand < 0 or hand > 3:
		return
	var cmd := commands[id]
	cmd.jump = cmd.jump or jump
	var now := Time.get_ticks_msec()
	if hand != 0 and not cmd.use and cmd.hand == 0:
		cmd.hand = hand
		cmd.use_look = _bounded(look)
		return
	if cmd.hand != 0:
		return
	if use and now - cmd.last_action >= 150:
		cmd.use = true
		cmd.adjust = 0
		cmd.use_look = _bounded(look)
		cmd.last_action = now
	elif not cmd.use and adjust != 0:
		cmd.adjust = adjust
		cmd.use_look = _bounded(look)


# All workers can operate the shared remote panel. Commands carry no state or peer ID.
func order(value: int) -> void:
	if mode == "join":
		_dispatch.rpc_id(SERVER, value)
	elif mode in ["solo", "host"]:
		_store_order(local_id, value)


@rpc("any_peer", "call_remote", "reliable", 0)
func _dispatch(value: int) -> void:
	if mode == "host":
		_store_order(multiplayer.get_remote_sender_id(), value)


func _store_order(id: int, value: int) -> void:
	if not commands.has(id) or value <= 0 or value > StationSystems.Order.STOP:
		return
	var cmd := commands[id]
	var now := Engine.get_physics_frames()
	if cmd.order == 0 and now > cmd.last_order:
		cmd.order = value
		cmd.last_order = now


func publish(workers: Dictionary, water: PackedFloat64Array, poses: PackedFloat32Array, props: PackedInt32Array, shift: Array) -> void:
	if mode == "host" and commands.size() > 1:
		# Compress one atomic frame, including users, station and every loose body.
		var frame := var_to_bytes([workers, water, poses, props, shift])
		_snapshot.rpc(frame.compress(FileAccess.COMPRESSION_ZSTD), frame.size())


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _snapshot(packet: PackedByteArray, size: int) -> void:
	if mode != "join" or size <= 0 or size > 32768:
		return
	var frame: Variant = bytes_to_var(packet.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if frame is Array and frame.size() == 5 and frame[0] is Dictionary and frame[0].has(local_id) \
			and frame[1] is PackedFloat64Array and frame[2] is PackedFloat32Array and frame[3] is PackedInt32Array \
			and frame[4] is Array:
		received.emit(frame[0], frame[1], frame[2], frame[3], frame[4])
