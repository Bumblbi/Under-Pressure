extends "trial_test.gd"
const Prod = preload("res://production.gd")
const STOCK := [Vector3(-18.53,1.922,7.42),Vector3(-20.43,1.922,7.42),Vector3(-19.48,1.922,7.42)]
func pose(eye:Vector3, dest:Vector3, delay:=4) -> void:
	player.warp(eye,dest)
	player.camera.fov = 60.
	for i in delay:
		await physics_frame

func tap(code:Key, down:bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode=code
	ev.keycode=code
	ev.pressed=down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func run() -> void:
	capture = true
	main = load("res://hall.tscn").instantiate()
	root.add_child(main)
	player = main.walker
	shift = main.shift
	await frame("10-menu")
	assert(main.board)
	var click := InputEventMouseButton.new()
	click.position=Vector2(200,414)
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	await frame("11-start")
	batch = shift.batch
	assert(not main.board and not batch.s.tutorial)
	tap(KEY_TAB,true)
	await frame("11-tab-empty")
	tap(KEY_TAB,false)
	await pose(Vector3(-18.2,1.74,9.75),shift.papers.POINTS[0])
	await frame("11-receiving")
	assert(shift.paper==0)
	key(KEY_E)
	for i in 4: await physics_frame
	await pose(Vector3(-13.8,6.24,-14.5),shift.papers.POINTS[1])
	await frame("11-lab")
	assert(shift.paper==1)
	key(KEY_E)
	for i in 4: await physics_frame
	await pose(Vector3(-17.40,1.74,9.45),shift.cargo.dispenser_point(4))
	assert(batch.s.found==[true,true] and shift.stock==4)
	await frame("11-cart")
	key(KEY_E)
	for i in 4: await physics_frame
	await pose(Vector3(0,1.74,7.92),Vector3(-.2,.0,5.75),16)
	key(KEY_Q)
	for i in 75: await physics_frame
	assert(shift.spills.patches.size()==1)
	await frame("11-spill")
	key(KEY_G)
	await pose(Vector3(-19.48,1.74,9.20),STOCK[0])
	await frame("12-pick")
	assert(shift.stock==0)
	key(KEY_E)
	for i in 4: await physics_frame
	assert(batch.s.held==0)
	await pose(Vector3(-16.1,1.74,10.48),Vector3(-10.,1.4,10.48),14)
	await frame("13-carry")
	await pose(Vector3(-5.44,1.74,3.38),shift.point("KT01.load"))
	await frame("14-load")
	key(KEY_E)
	await frame("15-loaded")
	assert(batch.s.loads.size()==1)
	tap(KEY_TAB,true)
	await frame("16-tab")
	tap(KEY_TAB,false)
	await act("GL2.call")
	tap(KEY_TAB,true)
	await frame("17-secret")
	tap(KEY_TAB,false)
	for kind: String in ["mix","rare","foam","slime","void","blast"]:
		var job := shift.job as Prod
		job.reset()
		shift._refresh_order()
		var doses: Array = job.s.recipe.duplicate()
		match kind:
			"rare": doses = job.secret.duplicate()
			"foam": doses = [0,0,0]
			"slime": doses = [2,2,2]
			"void": doses = [job.secret[2],job.secret[1],job.secret[0]]
			"blast": doses = [1,1,1]
		for id:int in doses:
			job.collect(id)
			job.command("KT01.load")
		await act("KT01.mixer")
		assert(job.reaction==kind)
		await pose(Vector3(-3.92,1.74,4.72),Vector3(-3.44,1.05 if kind=="slime" else 1.53,1.60))
		for q in 200:
			job.tick(1./60.)
		await frame("18-"+kind)
		if kind=="mix":
			await aim("KT01.speed")
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = true
			Input.parse_input_event(button)
			Input.flush_buffered_events()
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(0,-88)
			Input.parse_input_event(motion)
			Input.flush_buffered_events()
			await frame("18-dial")
			assert(shift.drag_key=="KT01.speed" and is_equal_approx(job.s.speed,2.88))
			button.pressed = false
			Input.parse_input_event(button)
			Input.flush_buffered_events()
		if kind=="void": assert(player.drift.length()>.1)
		if kind=="foam":
			await pose(Vector3(-3.75,1.74,2.88),shift.point("KT01.stop"))
			assert(player.traction<1.)
		if kind=="slime":
			await pose(Vector3(-2.87,1.74,3.15),shift.point("KT01.stop"))
			assert(shift.bumped)
		if kind=="blast":
			for q in 360:
				job.tick(1./60.)
				if job.dead: break
			assert(job.dead)
			await frame("19-boom")
			await pose(Vector3(-3.95,1.74,4.35),Vector3(-3.58,1.45,1.60),100)
			await frame("20-failure")
			key(KEY_R)
			await frame("21-reset")
			assert(job.s.loads.is_empty())
	for id in 3:
		var j := shift.job as Prod
		for dose:int in j.s.recipe:
			j.collect(dose)
			j.command("KT01.load")
		j.command("KT01.mixer")
		for i in 1300:
			if i%30==0: j.adjust("KT01.speed",(j.pressure_target()-j.setpoint())/.9)
			j.tick(1./60.)
		for action:String in ["KT01.sample","KT04.compare","KT04.approve","KT02.receive","KT01.transfer","KT02.cooler"]:
			j.command(action)
		j.adjust("KT02.cold",j.s.cold_goal-j.s.cold)
		for i in 1600: j.tick(1./60.)
		for action:String in ["KT02.inspect","KT06.check","KT06.allow","KT02.out"]: j.command(action)
		for i in 555: j.tick(1./60.)
		assert(j.s.phase==Batch.WON)
		await frame("24-pay%d"%id)
		if id==0:
			key(KEY_B)
			await frame("25-fuse")
			assert(j.insured)
		if id<2:
			key(KEY_ENTER)
			await physics_frame
	key(KEY_R)
	await physics_frame
	key(KEY_ESCAPE)
	await frame("22-pause")
	key(KEY_M)
	await frame("23-board")
	assert(main.board)
	print("PROOF PASS board, 2 sheets, dispenser, spill, dial, cargo, lab, six reactions, death, reset, pause and menu")
	quit()
