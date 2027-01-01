extends "trial_test.gd"

func hold(k:Key, down:bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func run() -> void:
	main = load("res://hall.tscn").instantiate()
	root.add_child(main)
	player = main.walker
	shift = main.shift
	key(KEY_ENTER)
	batch = shift.batch
	for i in 7: await process_frame
	var spills:Node = shift.spills
	var eye := Vector3(-19.48,1.74,9.20)
	player.warp(eye,Vector3(-20.43,1.922,7.42))
	for i in 4: await physics_frame
	assert(shift.stock==1)
	key(KEY_E)
	for i in 4: await physics_frame
	assert(batch.s.held==1 and shift.cargo._sample.visible)
	player.warp(Vector3(0,1.74,7.92),Vector3(-.2,.0,5.75))
	key(KEY_Q)
	for i in 6: await physics_frame
	assert(batch.s.held==-1 and spills.thrown==1 and spills.bottle.visible)
	key(KEY_ESCAPE)
	var frozen:Vector3 = spills.bottle.position
	for i in 10: await physics_frame
	assert(frozen==spills.bottle.position)
	mouse(MOUSE_BUTTON_LEFT)
	for i in 72: await physics_frame
	assert(spills.thrown==-1 and spills.patches.size()==1)
	var p:Vector3 = spills.patches[0].at
	assert(p.y<.1 and p.y>=0. and batch.s.fine==5 and shift.job.incidents==1)
	spills._spill(p+Vector3.RIGHT*.7,"mist")
	for i in 110: await physics_frame
	assert(spills.patches[1].kind=="fire" and shift.job.incidents==2)
	player.warp(p+Vector3.UP*1.74,p+Vector3.FORWARD)
	key(KEY_G)
	for i in 16: await physics_frame
	assert(shift.job.protected and shift.job.health<100. and shift.job.health>95.)
	hold(KEY_F,true)
	for i in 325: await physics_frame
	hold(KEY_F,false)
	assert(spills.patches.is_empty() and shift.job.health>0. and not main.alarm)
	spills._spill(p,"foam")
	for i in 4: await physics_frame
	assert(player.traction<.25)
	key(KEY_G)
	spills._spill(p,"fire")
	for i in 340: await physics_frame
	assert(shift.job.dead and batch.s.phase==Batch.LOST)
	key(KEY_R)
	for i in 4: await physics_frame
	assert(batch.s.phase==Batch.IDLE and shift.job.health==100. and spills.patches.is_empty())
	for i in 3:
		shift.job.collect(2)
		shift.job.command("KT01.load")
	shift.job.command("KT01.mixer")
	for i in 255: await physics_frame
	assert(shift.leaked and spills.patches.size()==1 and spills.patches[0].kind=="mist")
	await act("KT01.stop")
	assert(not shift.job.danger() and not shift.leaked and spills.patches.size()==1)
	key(KEY_ESCAPE)
	key(KEY_M)
	assert(main.board and not spills.bottle.visible and spills.patches.is_empty())
	print("SPILLS PASS drum, throw, pause, impact, chain, PPE, cleanup, slip, injury, reset, delayed leak and menu")
	quit()
