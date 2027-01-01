extends SceneTree

const Batch = preload("res://batch.gd")
const Keys = preload("res://bindings.gd").KEYS
var main: Node
var shift: Node
var player: CharacterBody3D
var batch: Batch
var capture := false

func _initialize() -> void:
	run.call_deferred()

func key(k: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode=k
		ev.keycode=k
		ev.pressed=down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()

func mouse(button: MouseButton) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func frame(label: String) -> void:
	if capture:
		for i in 12:
			await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("res://../artifacts/Hall12/play/"+label+".png")
		assert(root.get_texture().get_image().save_png(path)==OK)
		print("Frame ",label)
	else:
		await physics_frame

func aim(id: String) -> void:
	var p: Vector3 = shift.point(id)
	var eye := Vector3(p.x,1.74,3.04)
	if id.begins_with("GL"):
		eye = Vector3(-10.2 if id.begins_with("GL1") else -13.8,6.24,-13.6)
	elif p.y>4.5:
		eye = Vector3(p.x,6.24,-13.28)
	player.warp(eye,p)
	player.camera.fov=65.
	for i in 3:
		await physics_frame
	if shift.aimed!=id:
		print("MISS ",id," got ",shift.aimed," at ",player.global_position," camera ",player.camera.global_position," target ",p," captured ",player.captured)
		quit(2)
		await process_frame
		assert(false)

func act(id: String,button := MOUSE_BUTTON_NONE) -> void:
	await aim(id)
	if button==MOUSE_BUTTON_NONE:
		key(KEY_E)
	else:
		mouse(button)
	await physics_frame
	await physics_frame
	print("Used ",id," / ",shift.message," phase ",batch.s.phase)

func until(phase: int,limit: int) -> void:
	for i in limit:
		if batch.s.phase==phase:
			return
		if not player.captured:
			print("Regaining focus via LMB")
			mouse(MOUSE_BUTTON_LEFT)
		await physics_frame
	print("Timeout ",phase," ",batch.s)
	quit(3)
	assert(false)

func run() -> void:
	capture = DisplayServer.get_name()!="headless"
	main = load("res://hall.tscn").instantiate()
	root.add_child(main)
	player = main.walker
	shift = main.shift
	batch = shift.batch
	for i in 14:
		await process_frame
	key(KEY_T)
	await frame("01-start")
	for k: String in Keys:
		if Keys[k][1]!="needle":
			await aim(k)
	print("PASS aim on all 32 controls and lamps")
	await act("GL1.call")
	await frame("02-ring")
	await act("GL2.call")
	assert(batch.s.answered)
	await act("GL1.cancel")
	assert(not batch.s.answered and not batch.s.caller)
	await act("KT01.load",MOUSE_BUTTON_LEFT)
	assert(batch.s.phase==Batch.MIX)
	var paused: float = batch.s.elapsed
	key(KEY_ESCAPE)
	for j in 17:
		await physics_frame
	assert(batch.s.elapsed==paused)
	mouse(MOUSE_BUTTON_LEFT)
	for j in 5:
		await process_frame
	assert(player.captured and batch.s.elapsed>=paused)
	key(KEY_0)
	assert(player.position.z<4.)
	await act("KT01.mixer")
	await act("KT01.speed")
	await act("KT01.speed")
	await act("KT01.speed")
	for j in 182:
		await physics_frame
	assert(shift.alarm)
	await frame("03-danger")
	await act("KT01.stop")
	assert(not batch.s.mixer and not shift.alarm and batch.s.stops==1)
	await act("KT01.speed",MOUSE_BUTTON_RIGHT)
	await act("KT01.speed",MOUSE_BUTTON_RIGHT)
	await act("KT01.mixer")
	await frame("04-reactor")
	for i in 650:
		if batch.s.p>3.5 and batch.s.progress>=.5:
			break
		await physics_frame
	await act("KT01.speed",MOUSE_BUTTON_RIGHT)
	await until(Batch.SAMPLE,540)
	await act("KT01.sample")
	await frame("05-up")
	await act("KT04.compare")
	await frame("06-desk")
	await act("KT04.approve")
	await act("KT02.receive")
	await act("KT01.transfer")
	await act("KT02.cooler")
	await act("KT02.cold")
	await until(Batch.COOL,400)
	for i in 450:
		await physics_frame
	await frame("07-cold")
	await until(Batch.LAB,420)
	await act("KT02.inspect")
	await act("KT06.check")
	await act("KT06.allow")
	await act("KT02.out")
	await act("KT02.rate")
	await until(Batch.WON,360)
	assert(batch.s.delivered==Batch.TARGET)
	await frame("08-won")
	key(KEY_R)
	assert(batch.s.phase==Batch.IDLE and batch.s.elapsed==0.0)
	await act("KT01.load")
	await act("KT01.speed")
	await act("KT01.speed")
	await act("KT01.speed")
	await act("KT01.mixer")
	await until(Batch.LOST,700)
	await frame("09-lost")
	key(KEY_R)
	await physics_frame
	await physics_frame
	assert(not shift.alarm and batch.s.phase==Batch.IDLE)
	print("INPUT TRIAL PASS gallery, 32 sights, paused clock, stop, 20 L win, failure and 2 retries")
	quit()
