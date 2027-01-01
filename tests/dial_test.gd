extends "trial_test.gd"

func click(down:bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func move_mouse(v:Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = v
	event.screen_relative = v
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	for i in 3: await physics_frame

func run() -> void:
	main = load("res://hall.tscn").instantiate()
	root.add_child(main)
	player = main.walker
	shift = main.shift
	assert(shift.sound.level==0 and not shift.sound.playing)
	for volume in [15,30,50,75,100,0]:
		key(KEY_F4)
		assert(shift.sound.level==volume)
	assert(not shift.sound.playing)
	key(KEY_F4)
	assert(shift.sound.playing)
	key(KEY_F5)
	assert(shift.sound.level==0 and not shift.sound.playing)
	key(KEY_ENTER)
	batch = shift.batch
	for i in 8: await process_frame
	for id:String in Batch.DIALS:
		await aim(id)
		var field := id.get_slice(".",1)
		var view: Basis = player.camera.global_basis
		click(true)
		await move_mouse(Vector2(81,-37))
		assert(view.is_equal_approx(player.camera.global_basis))
		assert(shift.drag_key==id and is_equal_approx(batch.s[field],2.37))
		mouse(MOUSE_BUTTON_WHEEL_DOWN)
		for i in 3: await physics_frame
		assert(is_equal_approx(batch.s[field],2.32))
		click(false)
		await move_mouse(Vector2(61,14))
		assert(not view.is_equal_approx(player.camera.global_basis))
		assert(shift.drag_key.is_empty() and is_equal_approx(batch.s[field],2.32))
	await aim("KT01.speed")
	click(true)
	key(KEY_ESCAPE)
	for i in 3: await physics_frame
	assert(not player.captured and shift.drag_key.is_empty())
	click(false)
	mouse(MOUSE_BUTTON_LEFT)
	for i in 5: await process_frame
	assert(player.captured and shift.drag_key.is_empty())
	await aim("KT01.feed")
	click(true)
	key(KEY_F1)
	click(false)
	assert(main.show_help and shift.drag_key.is_empty())
	key(KEY_F1)
	key(KEY_ESCAPE)
	key(KEY_M)
	assert(main.board and shift.drag_key.is_empty())
	print("CAPTURE PASS four dials, fractional drag, wheel, camera lock, release, pause, help, menu and sound levels")
	quit()
