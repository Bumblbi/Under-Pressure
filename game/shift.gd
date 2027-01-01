extends Node3D
const Batch = preload("res://batch.gd")
const Keys = preload("res://bindings.gd").KEYS
const Readout = preload("res://crt.gd")
const Hud = preload("res://production_hud.gd")
const Production = preload("res://production.gd")
var cargo := preload("res://cargo.gd").new()
var fx := preload("res://reaction_fx.gd").new()
var papers := preload("res://papers.gd").new()
var spills := preload("res://spills.gd").new()
var sound := preload("res://sound.gd").new()
var paper := -1
var stock := -1
var drag_key := ""
var dragged := false
var tune_key := ""
var tune_delta := 0.
var leaked := false
var job: Production
var bumped := false

func begin(training: bool) -> void:
	if training:
		job = null
		if not batch.s.tutorial: batch = Batch.new()
		else: batch.reset()
	else:
		job = Production.new()
		job.start(get_parent().balance,get_parent().fuse,get_parent().discovery)
		batch = job
	_refresh_order()
	page.batch = batch
	walker.finished = false
	walker.drift = Vector3.ZERO
	walker.traction = 1.
	bumped = false
	alarm = false
	get_parent().stage.set_alarm(false)
	queued.clear()
	stock = -1
	aimed = ""
	pressed = ""
	message_t = 0.
	display_t = 0.
	cargo.display(-1)
	fx.show_reaction("",0.,0.,Color.WHITE)
const Walker = preload("res://walk.gd")
const REACH := 2.45

var batch := Batch.new()
var walker: Walker
var hud := Hud.new()
var page := Readout.new()
var crt := SubViewport.new()
var hardware: ShaderMaterial
var state := PackedVector4Array()
var aimed := ""
var message := ""
var message_t := 0.
var pressed := ""
var press_t := 0.
var alarm := false
var display_t := 0.
var queued: Array[int] = []

func setup(player: Walker, stage: Node3D, overlay: CanvasLayer) -> void:
	walker = player
	add_child(cargo)
	cargo.setup(player)
	add_child(fx)
	add_child(papers)
	add_child(spills)
	add_child(sound)
	spills.broken.connect(sound.cue.bind("break"))
	_bind(&"tune_up", KEY_NONE, MOUSE_BUTTON_WHEEL_UP)
	_bind(&"tune_down", KEY_NONE, MOUSE_BUTTON_WHEEL_DOWN)
	_bind(&"throw_sample", KEY_Q, MOUSE_BUTTON_NONE)
	_bind(&"mask", KEY_G, MOUSE_BUTTON_NONE)
	_bind(&"clean", KEY_F, MOUSE_BUTTON_NONE)
	_bind(&"volume", KEY_F4, MOUSE_BUTTON_NONE)
	_bind(&"silence", KEY_F5, MOUSE_BUTTON_NONE)
	_bind(&"work_shift", KEY_ENTER, MOUSE_BUTTON_NONE)
	_bind(&"training", KEY_T, MOUSE_BUTTON_NONE)
	_bind(&"menu", KEY_M, MOUSE_BUTTON_NONE)
	_bind(&"order", KEY_TAB, MOUSE_BUTTON_NONE)
	_bind(&"buy", KEY_B, MOUSE_BUTTON_NONE)
	_bind(&"operate", KEY_E, MOUSE_BUTTON_LEFT)
	_bind(&"decrease", KEY_NONE, MOUSE_BUTTON_RIGHT)
	_bind(&"again", KEY_R, MOUSE_BUTTON_NONE)
	crt.size = Vector2i(1100,632)
	crt.disable_3d = true
	crt.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(crt)
	page.batch = batch
	crt.add_child(page)
	var origins := PackedVector4Array()
	origins.resize(40)
	state.resize(40)
	for key: String in Keys:
		var b: Array = Keys[key]
		var code: int = {"needle":3,"dial":3,"lamp":0,"toggle":2}.get(b[1],1)
		origins[b[0]] = Vector4(b[3],b[4]+(.062 if code==2 else 0.),b[5],code)
	for mat: ShaderMaterial in stage.materials:
		if mat.get_shader_parameter("kind")==75:
			hardware = mat
			mat.set_shader_parameter("pivot",origins)
		if mat.get_shader_parameter("kind")==85:
			mat.set_shader_parameter("readouts",crt.get_texture())
			mat.set_shader_parameter("live_crt",true)
	hud.source = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _bind(action: StringName, code: Key, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	if code:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		InputMap.action_add_event(action,ev)
	if button:
		var click := InputEventMouseButton.new()
		click.button_index = button
		InputMap.action_add_event(action,click)

func _refresh_order() -> void:
	_cancel_dial()
	paper = -1
	stock = -1
	leaked = false
	spills.reset()
	papers.refresh(job)
	cargo.set_lot(job.s.lot if job else 0)
	sound.stop()

func _cancel_dial() -> void:
	drag_key = ""
	tune_delta = 0.
	tune_key = ""

func _tune(key: String, delta: float) -> void:
	if key!=tune_key: tune_delta = 0.
	tune_key = key
	tune_delta += delta

func _dial_input(event:InputEvent) -> bool:
	if not drag_key.is_empty():
		if event is InputEventMouseMotion:
			var motion: Vector2 = event.screen_relative if event.screen_relative!=Vector2.ZERO else event.relative
			if motion.y!=0.:
				dragged = true
				_tune(drag_key,-motion.y*.01)
			# Shift is after the walk controller in the tree and gets first refusal.
			get_viewport().set_input_as_handled()
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			if not dragged and batch.s.tutorial: _tune(drag_key,1.)
			drag_key = ""
			return true
	if not aimed in Batch.DIALS or batch.s.phase>=Batch.WON: return false
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		dragged = false
		drag_key = aimed
		return true
	if event.is_action_pressed(&"tune_up") or event.is_action_pressed(&"tune_down"):
		dragged = true
		_tune(aimed,.05 if event.is_action_pressed(&"tune_up") else -.05)
		return true
	return false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"volume") or event.is_action_pressed(&"silence"):
		sound.cycle(event.is_action_pressed(&"silence"))
		message = "Звук  /  %d%%" % sound.level
		message_t = 1.5
		return
	if event.is_action_pressed(&"order") or (event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_F1]):
		_cancel_dial()
	if get_parent().board or get_parent().show_help or get_parent().tour or not walker.captured or Engine.get_process_frames() <= walker._capture_frame+1:
		return
	if job and event.is_action_pressed(&"work_shift") and job.advance():
		_refresh_order()
		message_t = 0.
		queued.clear()
		return
	if job and event.is_action_pressed(&"buy") and (batch.s.phase<Batch.WON or (batch.s.phase==Batch.WON and job.number<Production.JOB_COUNT-1)):
		message = job.buy()
		get_parent().sync_account(job)
		message_t = 2.
		return
	if job and Input.is_action_pressed(&"order") and batch.s.phase<Batch.WON and not job.danger() and batch.s.risk<=0.:
		return
	if _dial_input(event): return
	if job and batch.s.phase<Batch.WON:
		if event.is_action_pressed(&"mask"):
			queued.append(2)
			return
		if event.is_action_pressed(&"throw_sample"):
			queued.append(3)
			return
	if event.is_action_pressed(&"again") and batch.s.phase >= Batch.WON:
		if job and job.s.phase==Batch.WON and job.number<Production.JOB_COUNT-1: return
		queued.clear()
		batch.reset()
		_refresh_order()
		get_parent()._view(0)
		message_t = 0.
		press_t = 0.
	elif event.is_action_pressed(&"operate"):
		queued.append(1)
	elif event.is_action_pressed(&"decrease"):
		queued.append(-1)

func point(key: String) -> Vector3:
	var b: Array = Keys[key]
	var lift: float = {"button":.071,"stop":.123,"toggle":.11,"lamp":.04}.get(b[1],0.)
	return Vector3(b[3],b[4]+(.017 if key.begins_with("GL") else lift),b[5])

# Select the closest control under the reticle, from the operator side only.
# The shallow tolerance at the end accounts for the coarse console hull.
func focus() -> String:
	var eye := walker.camera.global_position
	var ray := eye-walker.camera.global_basis.z*REACH
	var nearest := REACH
	var target := ""
	var best := INF
	for key: String in Keys:
		var kind: String = Keys[key][1]
		if kind=="needle":
			continue
		var p := point(key)
		if eye.distance_squared_to(p)>7.:
			continue
		if key.begins_with("GL"):
			if (eye.x-p.x)*(1. if key.begins_with("GL1") else -1.)<.08:
				continue
		elif eye.z-p.z<.08:
			continue
		var radius := Vector3(.105,.099,.085) if kind=="dial" else Vector3(.13,.074,.115)
		if key.begins_with("GL"):
			radius = Vector3(.115,.05,.13)
		var hit: Variant = AABB(p-radius,2.*radius).intersects_segment(eye,ray)
		if hit==null or eye.distance_to(p)>REACH:
			continue
		var deviation := (p-eye).cross(walker.camera.global_basis.z).length_squared()/eye.distance_squared_to(p)
		if deviation<best:
			best = deviation
			nearest = eye.distance_to(hit)
			target = key
	if target.is_empty():
		return ""
	var q := PhysicsRayQueryParameters3D.create(eye,ray,1,[walker.get_rid()])
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	if wall and eye.distance_to(wall.position)<nearest-.13:
		return ""
	return target

func _active(key: String) -> bool:
	var s := batch.s
	match key:
		"KT01.ready": return s.phase in [Batch.READY,Batch.POUR]
		"KT02.released": return s.phase in [Batch.OUT,Batch.FINISH,Batch.WON]
		"KT04.received": return s.phase in [Batch.CHECK,Batch.PERMIT]
		"KT06.pass": return s.phase in [Batch.RELEASE,Batch.OUT,Batch.FINISH,Batch.WON]
		"GL1.lamp","GL2.lamp": return s.answered
	return false

func _operate(direction: int) -> void:
	if job and direction==2:
		message = job.equip()
		message_t = 1.3
		sound.cue("switch")
		return
	if job and direction==3:
		message = spills.launch(job,walker)
		message_t = 1.1
		return
	if job and paper>=0 and direction==1:
		job.s.found[paper] = true
		papers.refresh(job)
		message = "Лист из "+("приёмки" if paper==0 else "лаборатории")+"   /   Tab   Сверить серию"
		message_t = 2.
		paper = -1
		sound.cue("paper")
		return
	if job and stock>=0 and direction>0 and batch.s.phase==Batch.IDLE:
		sound.cue("switch")
		message = job.collect(stock)
		message_t = 1.65
		return
	if aimed.is_empty() or batch.s.phase>=Batch.WON:
		return
	var kind: String = Keys[aimed][1]
	if direction<0 and kind!="dial" or kind=="lamp":
		return
	if kind=="dial":
		_tune(aimed,direction*(1. if batch.s.tutorial else .1))
		return
	sound.cue("switch")
	message = batch.command(aimed,direction)
	message_t = 1.65
	pressed = aimed
	press_t = .15
	display_t = 0.

func _reaction_motion() -> void:
	# Propagate forces through the existing character controller. Never warp through a guardrail.
	walker.finished = job.s.phase>=Batch.WON and (job.reaction!="boom" or job.age>=.48)
	walker.traction = 1.
	walker.drift = Vector3.ZERO
	if job.reaction!="slime": bumped = false
	if walker.position.y>2. or walker.position.z<1.6 or job.distance>7. or walker.finished: return
	var feet := Vector2(walker.position.x,walker.position.z)
	match job.reaction:
		"foam":
			var foam := (feet-Vector2(-3.31,2.3))*Vector2(1.,1./.64)
			if foam.length()<.88+2.48*job.age/13.:
				walker.traction = .12
		"void":
			var pull := Vector2(-2.87,1.79)-feet
			if pull.length()>.35:
				walker.drift = Vector3(pull.x,0,pull.y).normalized()*minf(2.35,.2*job.age)
		"slime":
			if not bumped and job.age>1. and feet.distance_to(Vector2(-2.78,2.14))<1.45:
				bumped = true
				walker.velocity += Vector3(-2.2,0,6.)
		"boom":
			walker.drift = Vector3(feet.x+4.74,0,feet.y-1.).normalized()*9.

func _physics_process(dt: float) -> void:
	if not walker.captured or get_parent().board:
		queued.clear()
		_cancel_dial()
		aimed = ""
		return
	aimed = focus()
	if not drag_key.is_empty() and (aimed!=drag_key or batch.s.phase>=Batch.WON): _cancel_dial()
	paper = papers.focus(walker) if job and batch.s.phase<Batch.WON and aimed.is_empty() else -1
	stock = cargo.focus() if job and batch.s.phase==Batch.IDLE and aimed.is_empty() and paper<0 else -1
	if job: job.distance = walker.position.distance_to(Vector3(-4.74,0,1.))
	for direction: int in queued:
		_operate(direction)
	queued.clear()
	if tune_delta!=0. and tune_key==aimed:
		message = batch.adjust(tune_key,tune_delta)
		message_t = .45
		display_t = 0.
	tune_delta = 0.
	var phase_before: int = batch.s.phase
	batch.tick(dt)
	if batch.s.phase!=phase_before and batch.s.phase<Batch.LOST: sound.cue("pass")
	if job:
		get_parent().sync_account(job)
		cargo.display(job.s.held)
		_reaction_motion()
		if not job.danger(): leaked = false
		elif not leaked and job.age>=4.:
			leaked = true
			spills.leak(job.reaction)
		if job.s.phase<Batch.WON:
			var cleaning: bool = Input.is_action_pressed(&"clean") and not get_parent().show_help and not Input.is_action_pressed(&"order")
			spills.tick(dt,job,walker,cleaning)
	press_t = maxf(0.,press_t-dt)
	message_t = maxf(0.,message_t-dt)
	var alert: bool = batch.s.risk>0.0 or batch.s.phase==Batch.LOST or (job!=null and job.danger())
	if alert!=alarm:
		if alert: sound.cue("warning")
		alarm = alert
		get_parent().stage.set_alarm(alert or get_parent().alarm)

func _process(dt: float) -> void:
	hud.queue_redraw()
	if job and walker.captured:
		var tint: Color = Color.WHITE if job.s.loads.is_empty() else Production.COLORS[job.s.loads[0]]
		var power: float = job.s.progress
		if job.danger(): power = 1.-job.hazard_left()/float(Production.HAZARDS[job.reaction][1])
		fx.show_reaction(job.reaction,job.age,power,tint)
	display_t -= dt
	if display_t<=0.:
		page.queue_redraw()
		crt.render_target_update_mode = SubViewport.UPDATE_ONCE
		display_t = .10
	var s := batch.s
	var next: String = "" if get_parent().tour else batch.goal()[0]
	var pulse := .33+.18*sin(s.elapsed*5.)
	for key: String in Keys:
		var b: Array = Keys[key]
		var target := 0.
		var lens := 0.
		match b[1]:
			"needle":
				var bars: float = s.p if key in ["KT01","R01","KT04"] else batch.pressure_b()
				target = b[6]+deg_to_rad(135.-45.*minf(6.,bars))
			"dial":
				target = b[6]+deg_to_rad(55.*(3-s[key.get_slice(".",1)]))
			"toggle":
				target = 0. if s[key.get_slice(".",1)] else .84
			"lamp":
				lens = 1. if _active(key) else -1.
				if key.begins_with("GL") and s.caller and not s.answered:
					lens = .44+.32*sin(Time.get_ticks_msec()*.008)
			_:
				if key==pressed and press_t>0.:
					target = -.022
		var travel := lerpf(state[b[0]].x,target,minf(1.,dt*24.))
		state[b[0]] = Vector4(travel,.55 if key==aimed else 0.,pulse if key==next else 0.,lens)
	hardware.set_shader_parameter("state",state)
