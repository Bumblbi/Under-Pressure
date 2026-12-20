extends SceneTree
## Run only via tools/test.ps1 or as paired Godot processes. No test RPCs.

var game
var deadline: int
var high := false
var moved := false
var picked := false
var dropped := false


func _initialize() -> void:
	deadline = Time.get_ticks_msec() + 18000
	_run.call_deferred()


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > deadline:
		printerr("FAIL network timeout")
		quit(1)
	return false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var drill := "--incident" in args and "--host" in args
	game = load("res://game/cascade.tscn" if drill else "res://game/station_test.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.active:
		await physics_frame
	if "--portable" in args:
		await _portable()
	elif "--crew" in args:
		await _crew()
	elif "--incident" in OS.get_cmdline_user_args():
		await _incident()
	elif "--crowd" in OS.get_cmdline_user_args():
		await _late_join()
	elif game.session.mode == "host":
		await _host()
	else:
		await _client()
	print("LAN PASS ", game.session.mode)
	quit()


func _tap_use() -> void:
	Input.action_press("use")
	await physics_frame
	await physics_frame
	Input.action_release("use")


func _approach() -> void:
	var actor: Technician = game.workers[game.session.local_id]
	actor.set_look(Vector2.ZERO)
	Input.action_press("forward")
	while actor.position.z > 0.62:
		await physics_frame
	Input.action_release("forward")
	await create_timer(0.25).timeout
	actor.set_look(Vector2(atan2(actor.position.x, actor.position.z + 2.0), -0.12))
	await physics_frame
	print("USE console at ", actor.position)
	await _tap_use()


func _client() -> void:
	var id: int = game.session.local_id
	var actor: Technician = game.workers[id]
	actor.set_look(Vector2(0, -0.56))
	await _tap_use()
	while game.item.holder != id:
		await physics_frame
	actor.set_look(Vector2.ZERO)
	while game.item.position.y < 1.1:
		await physics_frame
	print("CLIENT held=", id, " y=", game.item.position.y)
	actor.set_look(Vector2(-1.25, 0))
	await create_timer(0.6).timeout
	await _tap_use()
	while game.item.holder != 0:
		await physics_frame
	await _approach()
	var p: Dictionary[String, WaterPart] = game.water.parts
	while p.pump_a.setting != 1.0 or p.g_header.pressure < 0.5:
		await physics_frame
	print("CLIENT pump=ON pressure=", p.g_header.pressure)
	actor.set_look(Vector2(0, -0.2))
	await physics_frame
	Input.action_press("decrease")
	await physics_frame
	await physics_frame
	Input.action_release("decrease")
	while p.valve_t.setting != 0.75 or p.tank.volume <= 0 or p.city_n.flow <= 0:
		await physics_frame
	print("CLIENT tank valve=75%, volume=", p.tank.volume)
	while p.pump_a.setting > 0 or game.workers[1].position.z >= 1.0 or p.valve_t.flow >= 0:
		await physics_frame
	print("CLIENT pump=OFF host moved, tank flow reversed")
	game.active = false
	game.multiplayer.multiplayer_peer.disconnect_peer(1)
	await process_frame


func _host() -> void:
	var p: Dictionary[String, WaterPart] = game.water.parts
	while not (high and moved and dropped and p.pump_a.setting == 1.0
			and p.g_header.pressure > 0.7 and p.valve_t.setting == 0.75):
		await physics_frame
		for id in game.workers:
			if id == 1:
				continue
			picked = picked or game.item.holder == id
			high = high or (game.item.holder == id and game.item.position.y > 1.1)
			dropped = dropped or (picked and game.item.holder == 0)
			moved = moved or game.workers[id].position.z < 1.0
	print("HOST saw grab, lift, drop, travel, pump=ON and tank valve=75%")
	await _approach()
	while game.workers.size() > 1:
		await physics_frame
	print("HOST disconnect cleaned")


func _late_join() -> void:
	var p: Dictionary[String, WaterPart] = game.water.parts
	if game.session.mode == "host":
		await _approach()
		while p.pump_a.setting != 1 or p.g_header.pressure < 1.0 or p.tank.volume < 0.5:
			await physics_frame
		print("READY FOR LATE JOIN")
	while game.workers.size() != 4 or p.pump_a.setting != 1 or p.g_header.pressure < 1.0 \
			or p.tank.volume < 0.5 or p.filter.wear <= 0 or p.city_n.flow <= 0:
		await physics_frame
	if absf(game.water.balance_error()) > 0.00001:
		printerr("FAIL snapshot inventory")
	print("FOUR pump=ON pressure=", p.g_header.pressure, " tank=", p.tank.volume)
	if game.slots[game.session.local_id] == 1:
		game.workers[game.session.local_id].set_look(Vector2(0, -0.56))
		await _tap_use()
		while game.item.holder != game.session.local_id:
			await physics_frame
		await create_timer(0.65).timeout
		game.active = false
		game.multiplayer.multiplayer_peer.disconnect_peer(1)
		await process_frame
	else:
		while game.item.holder == 0:
			await physics_frame
		while game.item.holder != 0 or game.workers.size() > 3:
			await physics_frame
		print("RELEASE on disconnect")
		if game.session.mode == "host":
			await create_timer(0.5).timeout


func _incident() -> void:
	var s: StationSystems = game.systems
	if game.session.mode == "host":
		s.step(15.0)
		print("READY FLOODED")
		while game.workers.size() < 2:
			await physics_frame
		var visitor: Technician = game.workers[game.workers.keys().back()]
		var apex := 0.0
		var distance := 0.0
		while s.grid.source != 1 or not s.grid.running[0] or not s.grid.running[1] or s.pumps[0].setting != 0:
			apex = maxf(apex, visitor.position.y)
			distance = maxf(distance, visitor.position.x - 1.35)
			await physics_frame
		_verify_motion(distance, apex)
		print("HOST remote stop and reserve drainage")
		while game.workers.size() > 1:
			await physics_frame
	else:
		while not s.grid.wet_trip or not s.jammed[2] or s.crack != 2 or s.flood.depth(1) < 0.05:
			await physics_frame
		print("CLIENT received rupture and both levels")
		var actor: Technician = game.workers[game.session.local_id]
		var start := actor.position.x
		Input.action_press("right")
		await create_timer(0.65).timeout
		Input.action_release("right")
		await create_timer(0.35).timeout
		var distance := actor.position.x - start
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		Input.action_release("jump")
		var apex := 0.0
		for i in 45:
			await physics_frame
			apex = maxf(apex, actor.position.y)
			var surface: MeshInstance3D = game.get_node("FloodView")._surfaces[1]
			if absf(surface.position.y + surface.scale.y * 0.5 - s.flood.depth(1)) > 0.00001:
				printerr("FAIL client flood surface")
		_verify_motion(distance, apex)
		for value in [6, 1, 4, 5]:
			game.ui.dispatch.ordered.emit(value)
			await create_timer(0.18).timeout
		while s.grid.source != 1 or s.flood.drained < 2:
			await physics_frame
		if absf(s.balance_error()) > 1e-5:
			printerr("FAIL incident balance")
		print("CLIENT reserve drainage replicated")
		game.active = false
		game.multiplayer.multiplayer_peer.disconnect_peer(1)
		await process_frame


func _verify_motion(distance: float, apex: float) -> void:
	print("WET distance %.3f apex %.3f" % [distance, apex])
	if distance < 0.85 or distance > 1.85 or apex < 0.15 or apex > 0.48:
		printerr("FAIL wet network motion")


func _aim(actor: Technician, goal: Vector3) -> void:
	var direction := actor.camera.global_position.direction_to(goal)
	actor.set_look(Vector2(atan2(-direction.x, -direction.z), asin(direction.y)))


func _crew() -> void:
	var shop: Workshop = game.workshop
	var host: bool = game.session.mode == "host"
	var local: Technician = game.workers[game.session.local_id]
	if host:
		game.systems.crack = 2
		game.workers[1].position = Vector3(-1.25, 0, 5.1)
		print("CREW READY")
	while game.workers.size() != 2:
		await physics_frame
	var remote: int = game.workers.keys().back()
	if host:
		game.workers[remote].position = Vector3(-0.15, 0, 5.1)
	while local.position.z < 5.0:
		await physics_frame
	_aim(local, shop.bay.shutter.global_position)
	await create_timer(0.25).timeout
	# Match the arriving remote command on the same host physics tick.
	if host:
		while not game.session.commands[remote].use:
			await physics_frame
	await _tap_use()
	await create_timer(0.4).timeout
	if not shop.cabinet:
		printerr("FAIL contested cabinet switched twice")
	print("CREW contested cabinet opened once")
	if host:
		game.workers[1].position = Vector3(6.54, 0, 5.25)
		game.workers[remote].position = Vector3(shop.items[6].position.x, 0, 5.25)
	while local.position.x < 2.9:
		await physics_frame
	await create_timer(0.35).timeout
	_aim(local, shop.items[1 if host else 6].global_position)
	await physics_frame
	await _tap_use()
	while shop.items[1].holder != 1 or shop.items[6].holder != remote:
		await physics_frame
	print("CREW independent wrench and pipe confirmed")
	var socket: Vector3 = shop.bay.targets["section"].get_parent().global_position
	if host:
		await create_timer(0.4).timeout
		var start_x: float = game.workers[remote].position.x
		for i in 150:
			game.workers[1].position.x = lerpf(6.54, -2.44, (i + 1) / 150.0)
			game.workers[remote].position.x = lerpf(start_x, -3.55, (i + 1) / 150.0)
			await physics_frame
		_aim(local, socket)
		await create_timer(0.25).timeout
		await _tap_use()
	while shop.pipe != 0:
		await physics_frame
	if not host:
		_aim(local, socket)
		await create_timer(0.45).timeout
		await _tap_use()
	while shop.pipe != 6 or game.systems.crack != 0:
		await physics_frame
	if not shop.items[6].stowed or shop.items[6].holder != 0 or not shop.items[10].damaged:
		printerr("FAIL replicated pipe state")
	print("CREW shared repair confirmed")
	if host:
		while game.workers.size() != 1:
			await physics_frame
	else:
		game.active = false
		game.multiplayer.multiplayer_peer.disconnect_peer(1)
		await process_frame


func _hand(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await create_timer(0.25).timeout


func _portable() -> void:
	var s: StationSystems = game.systems
	var pump: CarryBody = game.workshop.items[Workshop.DRAIN]
	var host: bool = game.session.mode == "host"
	if host:
		s.start_exercise()
		s.command(StationSystems.Order.TRANSFER)
		s.step(2.4)
		s.command(StationSystems.Order.TRANSFER)
		s.step(16.0)
		s.command(StationSystems.Order.STOP)
		print("PORTABLE READY")
	while game.workers.size() < 2:
		await physics_frame
	var id: int = game.session.local_id
	var actor: Technician = game.workers[id]
	if host:
		for peer in game.workers:
			if peer != 1:
				game.workers[peer].position = Vector3(1.7, 0, 5.1)
	else:
		while actor.position.z < 5.0:
			await physics_frame
		_aim(actor, pump.global_position)
		await create_timer(0.3).timeout
		await _hand("use")
		while pump.holder != id:
			await physics_frame
		await _hand("tool_power")
		while not pump.powered:
			await physics_frame
		await _hand("drop_item")
	while s.portable_zone != 1 or s.flood.portable_drained < 0.6:
		await physics_frame
	if not pump.powered or pump.holder or not s.grid.tripped.all(func(v): return v) or s.grid.load_kw != 0:
		printerr("FAIL portable ownership or blackout")
	var start := s.flood.portable_drained
	var water: float = s.flood.litres[0] + s.flood.litres[1]
	var leaked := s.water.leaked
	while s.flood.portable_drained < start + 1.0:
		await physics_frame
	var pumped := s.flood.portable_drained - start
	var measured: float = water + s.water.leaked - leaked - s.flood.litres[0] - s.flood.litres[1]
	if absf(pumped - measured) > 1e-5 or absf(s.balance_error()) > 1e-5 or not is_equal_approx(s.flood.portable_rate, 2.0) \
			or not is_equal_approx(s.flood.drained, s.flood.portable_drained) or s.flood.outflow[1] != 2.0:
		printerr("FAIL replicated portable rate or volume")
	print("PORTABLE replicated power, zone and actual draw ", measured, " L")
	if not host:
		await create_timer(0.3).timeout
		_aim(actor, pump.global_position)
		await _hand("use")
		while pump.holder != id:
			await physics_frame
		await _hand("tool_power")
		await _hand("drop_item")
	while pump.holder or pump.powered or s.portable_zone != -1:
		await physics_frame
	var stop := s.flood.drained
	await create_timer(0.4).timeout
	if s.flood.portable_rate != 0 or s.flood.drained != stop:
		printerr("FAIL portable switch-off")
	print("PORTABLE off, drained ", stop, " L")
	if host:
		while game.workers.size() != 1:
			await physics_frame
	else:
		game.active = false
		game.multiplayer.multiplayer_peer.disconnect_peer(1)
		await process_frame
