extends SceneTree
# Spawn once. Steering only, including the two climbs. No warp or edits to simulation.
const Batch = preload("res://batch.gd")
var player: CharacterBody3D
var shift: Node
var batch: Batch
var length := 0.
var previous := Vector3.ZERO

func _initialize() -> void:
	run.call_deferred()

func _move(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode=KEY_W
	ev.keycode=KEY_W
	ev.pressed=down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func go(x:float,z:float) -> void:
	var dst := Vector2(x,z)
	var dir := (dst-Vector2(player.position.x,player.position.z)).normalized()
	player.rotation.y=atan2(-dir.x,-dir.y)
	player.camera.rotation.x=0.
	_move(true)
	for j in 470:
		await physics_frame
		length += previous.distance_to(player.position)
		previous = player.position
		var gap := dst-Vector2(player.position.x,player.position.z)
		if gap.dot(dir)<.205:
			break
	_move(false)
	for j in 10:
		await physics_frame
	print("Leg ",dst," reached ",player.position)
	if dst.distance_to(Vector2(player.position.x,player.position.z))>.35:
		quit(3)
		assert(false)

func act(key: String, less:=false) -> void:
	var dir: Vector3 = (shift.point(key)-player.camera.global_position).normalized()
	player.rotation.y=atan2(-dir.x,-dir.z)
	player.camera.rotation.x=asin(dir.y)
	for i in 3:
		await physics_frame
	if shift.aimed!=key:
		print("No reach ",key," from ",player.position," focus ",shift.aimed)
		quit(2)
		assert(false)
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_RIGHT if less else MOUSE_BUTTON_LEFT
		ev.pressed=down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	for i in 3:
		await physics_frame
	print(key," -> ",shift.message)

func upstairs(side: int) -> void:
	await go(4.74*side,7.88)
	await go(10.48*side,7.88)
	await go(10.48*side,-8.88)
	await go(9.70*side,-8.88)
	await go(9.70*side,-11.72)
	await go(2.28*side,-11.72)
	await go(2.28*side,-13.02)

func downstairs(side: int) -> void:
	await go(2.28*side,-11.72)
	await go(9.70*side,-11.72)
	await go(9.70*side,-8.88)
	await go(10.48*side,-8.88)
	await go(10.48*side,7.88)

func run() -> void:
	var main := load("res://hall.tscn").instantiate() as Node
	root.add_child(main)
	player=main.walker
	shift=main.shift
	batch=shift.batch
	for i in 14:
		await process_frame
	var start := InputEventKey.new()
	start.physical_keycode=KEY_T
	start.keycode=KEY_T
	start.pressed=true
	Input.parse_input_event(start)
	Input.flush_buffered_events()
	start = start.duplicate()
	start.pressed=false
	Input.parse_input_event(start)
	Input.flush_buffered_events()
	previous=player.position
	await go(-4.74,7.88)
	await go(-4.74,3.20)
	await act("KT01.load")
	await act("KT01.mixer")
	await act("KT01.speed")
	for i in 540:
		await physics_frame
	await act("KT01.speed",true)
	for i in 468:
		await physics_frame
	await act("KT01.sample")
	await upstairs(-1)
	await act("KT04.compare")
	await act("KT04.approve")
	await downstairs(-1)
	await go(4.74,7.88)
	await go(4.74,3.20)
	await act("KT02.receive")
	await go(-4.74,3.20)
	await act("KT01.transfer")
	await go(4.74,3.20)
	await act("KT02.cooler")
	await act("KT02.cold")
	for i in 1000:
		await physics_frame
	await act("KT02.inspect")
	await upstairs(1)
	await act("KT06.check")
	await act("KT06.allow")
	await downstairs(1)
	await go(4.74,7.88)
	await go(4.74,3.20)
	await act("KT02.out")
	for i in 460:
		await physics_frame
	assert(batch.s.phase==Batch.WON)
	print("WALKTHROUGH PASS %.1f m, %.1f seconds elapsed, %.1f L" % [length,batch.s.elapsed,batch.s.delivered])
	quit()
