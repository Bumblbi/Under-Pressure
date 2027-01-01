extends "route_test.gd"
# Use --fixed-fps 60 --quit-after 60000 --script ../tests/contract_route.gd -- --full for three orders.
# Add --recover to trigger an accident, retain the first two doses and replace just one.
# Production walkthrough using the same continuous steering and real controls as the tutorial.
# Aim at the centres of the three middle-shelf drums, ordered by product code.
const DRUMS := [
	Vector3(-18.53,1.922,7.42), Vector3(-20.43,1.922,7.42), Vector3(-19.48,1.922,7.42)
]
const BOARDS := preload("res://papers.gd").POINTS
const RACK := Vector3(-19.48,0,9.20)

func _tap(code: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	for frame in 4:
		await physics_frame

func _look_at(point: Vector3) -> void:
	var dir: Vector3 = (point-player.camera.global_position).normalized()
	player.rotation.y = atan2(-dir.x,-dir.z)
	player.camera.rotation.x = asin(dir.y)
	for frame in 3:
		await physics_frame

func _button(button: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _drag(key: String, delta: float) -> void:
	await _look_at(shift.point(key))
	assert(shift.aimed==key)
	var view: Basis = player.camera.global_basis
	var field := key.get_slice(".",1)
	var before: float = batch.s[field]
	_button(MOUSE_BUTTON_LEFT,true)
	await physics_frame
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(0,-100.*delta)
	motion.screen_relative = motion.relative
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await physics_frame
	_button(MOUSE_BUTTON_LEFT,false)
	for i in 3:
		await physics_frame
	assert(view.is_equal_approx(player.camera.global_basis) and shift.aimed==key)
	assert(is_equal_approx(batch.s[field],clampf(before+delta,1.,5.)))
	print("DRAG ",key," ",before," -> ",batch.s[field]," (camera locked)")

func _trim(steps: int) -> void:
	assert(shift.aimed=="KT01.speed")
	var before: float = batch.s.speed
	var button := MOUSE_BUTTON_WHEEL_UP if steps>0 else MOUSE_BUTTON_WHEEL_DOWN
	for i in absi(steps):
		_button(button,true)
		_button(button,false)
	for i in 3:
		await physics_frame
	assert(is_equal_approx(batch.s.speed,clampf(before+.05*steps,1.,5.)))

func _papers() -> Array:
	# Collect the laboratory copy and then the intake copy. The lot is only
	# read after the focus ray has actually reached a stock drum.
	assert(batch.s.found==[false,false])
	await go(-10.48,7.92)
	await go(-10.48,-7.)
	await go(-14.4,-7.)
	await go(-14.4,-14.5)
	await go(-13.8,-14.5)
	await _look_at(BOARDS[1])
	await _tap(KEY_E)
	if batch.s.found!=[false,true]:
		push_error("Missing lab paper at %s" % player.position)
		return []
	await go(-14.4,-14.5)
	await go(-14.4,-7.)
	await go(-10.48,-7.)
	await go(-10.48,7.92)
	await shelf(RACK)
	await _look_at(BOARDS[0])
	await _tap(KEY_E)
	if batch.s.found!=[true,true]:
		push_error("Missing intake paper at %s" % player.position)
		return []
	await _look_at(DRUMS[0])
	if shift.stock!=0:
		push_error("No visible drum for the lot check")
		return []
	var lot: int = batch.s.lot
	var order := []
	for i in 2:
		var sheet: Dictionary = batch.s.papers[i]
		if sheet.lot==lot:
			assert(order.is_empty())
			order = sheet.recipe.duplicate()
			print("PAPERS PASS walked to both, lot ",lot," matches ",["intake","lab"][i])
	return order

func shelf(stand: Vector3) -> void:
	await go(-8.1,7.92)
	await go(-8.1,10.5)
	await go(stand.x,10.5)
	await go(stand.x,stand.z)

func reactor() -> void:
	await go(player.position.x,10.5)
	await go(-8.1,10.5)
	await go(-8.1,7.92)
	await go(-4.74,7.92)
	await go(-4.74,3.2)

func run() -> void:
	var main := load("res://hall.tscn").instantiate() as Node
	root.add_child(main)
	if not main.get("shift") or not main.get("walker"):
		push_error("Cannot initialize the playable scene")
		quit(1)
		return
	player = main.walker
	shift = main.shift
	for frame in 14:
		await process_frame
	await _tap(KEY_ENTER)
	batch = shift.batch
	previous = player.position
	if not batch.s.has("papers"):
		push_error("Enter did not start a production shift")
		quit(4)
		return
	var count := 3 if "--full" in OS.get_cmdline_user_args() else 1
	var products: Array[String] = []
	var delivered := 0.
	var income := 0
	var last_elapsed := 0.
	for id in count:
		if id:
			await _tap(KEY_ENTER)
			await go(4.74,7.92)
		if batch.s.job_id != 101+id or batch.s.elapsed < last_elapsed or batch.s.product in products:
			push_error("Unexpected contract, duplicate product or clock reset")
			quit(8)
			return
		products.append(batch.s.product)
		await _fill_order()
		if batch.s.phase != Batch.WON:
			return
		last_elapsed = batch.s.elapsed
		delivered += batch.s.delivered
		income += batch.s.pay
		if income != shift.batch.earned:
			push_error("Incorrect total pay")
			quit(9)
			return
	print("CONTRACT PASS %d orders, %.1f m, %.1f seconds elapsed, %.1f L, pay %d" % [count,length,last_elapsed,delivered,income])
	quit()

func _fill_order() -> void:
	var order := await _papers()
	print("ORDER ",batch.s.job_id, " ",order)
	if order.size() != 3:
		push_error("Expected three doses")
		quit(10)
		return
	var recover: bool = "--recover" in OS.get_cmdline_user_args() and batch.s.job_id == 101
	var plan := order.duplicate()
	if recover:
		plan.insert(2, 8 if order[2]==9 else 9)
	var expected: Array = []
	for dose: int in plan:
		var stand: Vector3 = RACK if dose<3 else shift.cargo.cart_stand()
		if not expected.is_empty():
			await go(-4.74,7.92)
			await shelf(stand)
		elif dose>=3:
			await go(stand.x,stand.z)
		await _look_at(DRUMS[dose] if dose<3 else shift.cargo.dispenser_point(dose))
		await _tap(KEY_E)
		print("Dose ",expected.size()+1," from shelf ",dose," -> ",shift.message)
		if batch.s.held != dose:
			push_error("Wrong dose or missed drum")
			quit(5)
			return
		await reactor()
		await act("KT01.load")
		expected.append(dose)
		if batch.s.held != -1 or batch.s.loads != expected:
			push_error("Loading failed")
			quit(6)
			return
		if recover and expected.size() == 3 and expected != order:
			await act("KT01.mixer")
			if not shift.job.danger():
				push_error("Incorrect recipe did not trigger a hazard")
				quit(14)
				return
			print("INCIDENT ",shift.job.reaction)
			await act("KT01.stop")
			expected.pop_back()
			if batch.s.phase != Batch.IDLE or batch.s.loads != expected or batch.s.committed or shift.job.danger():
				push_error("Stop did not recover the valid doses and reset the reaction")
				quit(15)
				return
	if batch.s.phase != Batch.MIX:
		push_error("R-01 not ready after loading")
		quit(11)
		return
	await act("KT01.mixer")
	# Start near the middle of the dial and trim from the observed pressure,
	# including the slow rise in viscosity. Never write simulation state.
	await _drag("KT01.speed",1.)
	var trims := 0
	for frame in 1800:
		await physics_frame
		if batch.s.phase == Batch.SAMPLE:
			break
		if frame>=150 and frame % 30==0:
			var error: float = batch.pressure_target()-batch.s.p
			if absf(error)>.075:
				await _trim(roundi(error/(.9*.05)))
				trims += 1
	assert(trims>0)
	print("TRIM PASS ",trims," wheel adjustments")
	if batch.s.phase != Batch.SAMPLE:
		push_error("R-01 did not produce a sample")
		quit(12)
		return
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
	await _drag("KT02.cold",(batch.cold_setting()-batch.cooling_target())/8.)
	for frame in 1500:
		await physics_frame
		if batch.s.phase == Batch.LAB:
			break
	if batch.s.phase != Batch.LAB:
		push_error("R-02 did not reach target")
		quit(13)
		return
	await act("KT02.inspect")
	await upstairs(1)
	await act("KT06.check")
	await act("KT06.allow")
	await downstairs(1)
	await go(4.74,7.88)
	await go(4.74,3.20)
	await act("KT02.out")
	for frame in 900:
		await physics_frame
		if batch.s.phase >= Batch.WON:
			break
	if batch.s.phase != Batch.WON or batch.s.delivered != 20.0 or batch.s.pay <= 0:
		push_error("Contract failure: %s" % batch.s)
		quit(7)
		return
	if recover:
		if batch.s.pay != batch.s.price - shift.job.REJECT_COST:
			push_error("Incorrect penalty after emergency Stop")
			quit(16)
			return
		print("RECOVERY PASS retained 2 doses, fee ",batch.s.fine)
	print("ORDER PASS %.1f m, %.1f seconds elapsed, %.1f L, cold %.1f C, pay %d" % [length,batch.s.elapsed,batch.s.delivered,batch.cooling_target(),batch.s.pay])
