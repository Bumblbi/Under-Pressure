extends Node3D

const Walk = preload("res://walk.gd")
const Stage = preload("res://stage.gd")
const VIEWS := [
	[Vector3(0,1.74,7.92), Vector3(0,3.34,-.7), 16.0, "21"],
	[Vector3(-.41,1.64,5.7), Vector3(-2.01,2.38,-.32), 18.0, "40"],
	[Vector3(-2.01,1.61,4.76), Vector3(-4.74,2.01,.9), 25.0, "22"],
	[Vector3(-1.04,6.14,-8.52), Vector3(.59,3.47,-.53), 16.0, "23"],
	[Vector3(.32,1.74,15.2), Vector3(0,2.26,9.45), 15.0, "36"],
	[Vector3(5.02,1.74,10.32), Vector3(8.44,1.46,13.6), 16.0, "32"],
	[Vector3(-5.4,1.74,10.38), Vector3(-9,1.8,14.14), 16.0, "16"],
	[Vector3(-10.49,6.24,-4.04), Vector3(-7.3,4.35,12.4), 16.0, "08"],
	[Vector3(22.74,1.74,4.60), Vector3(24.65,1.15,1.70), 18.5, "09"],
	[Vector3(32.60,1.74,10.40), Vector3(29.48,1.45,8.55), 18.8, "00"],
]
var walker := Walk.new()
var stage := Stage.new()
var alarm := false
var stats: Label
var help: Label
var show_help := false
var tour := false
const Shift = preload("res://shift.gd")
var shift: Shift
var automatic := false
var board := true
var balance := 0
var fuse := false
var discovery := false
var profile := ConfigFile.new()
var account_path := "user://spektr_crew.cfg"

func load_account() -> void:
	if profile.load(account_path)!=OK: return
	balance = maxi(0,int(profile.get_value("crew","credits",0)))
	fuse = profile.get_value("crew","fuse",false)==true
	discovery = profile.get_value("crew","discovery",false)==true

func sync_account(job: RefCounted) -> void:
	if balance==job.wallet and fuse==job.insured and discovery==job.discovered: return
	balance = job.wallet
	fuse = job.insured
	discovery = job.discovered
	# Developer scenes and automated tests never touch a player's account.
	if get_tree().current_scene!=self: return
	profile.set_value("crew","credits",balance)
	profile.set_value("crew","fuse",fuse)
	profile.set_value("crew","discovery",discovery)
	if profile.save(account_path)!=OK:
		push_warning("Не удалось сохранить расчётный лист")

func choose(training: bool, walk_only:=false) -> void:
	board = false
	tour = walk_only
	show_help = false
	_alarm(false)
	_view(0)
	walker.set_process_input(true)
	walker.set_physics_process(true)
	walker._capture(true)
	shift.begin(training)

func menu() -> void:
	board = true
	tour = false
	show_help = false
	walker._capture(false)
	walker.set_process_input(false)
	walker.set_physics_process(false)
	shift.begin(true)
	_alarm(false)
	_view(0)
	walker.warp(Vector3(-2.9,1.74,7.88),Vector3(-3.77,2.77,-.7))
	help.hide()
	stats.hide()

func _ready() -> void:
	add_child(stage)
	add_child(walker)
	_view(0)
	for arg in OS.get_cmdline_user_args():
		if arg == "--profile":
			automatic = true
			_profile()
			return
		if arg.begins_with("--capture="):
			automatic = true
			_capture(arg.trim_prefix("--capture="))
			return
	shift = Shift.new()
	stats = Label.new()
	help = Label.new()
	var overlay := CanvasLayer.new()
	add_child(overlay)
	for panel in [stats,help]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("101b20e9")
		box.set_corner_radius_all(5)
		box.set_content_margin_all(13)
		box.border_color = Color("eeae42")
		box.border_width_left = 4
		panel.add_theme_stylebox_override("normal",box)
		panel.add_theme_font_size_override("font_size",16)
		panel.add_theme_color_override("font_color",Color("fff3d3"))
		overlay.add_child(panel)
	add_child(shift)
	shift.setup(walker,stage,overlay)
	overlay.move_child(help,-1)
	stats.position = Vector2(18,18)
	stats.hide()
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if get_tree().current_scene==self:
		load_account()
	menu()

func _process(_delta: float) -> void:
	if automatic:
		return
	if board:
		shift.hud.visible = true
		return
	if stats.visible:
		stats.text = "%d FPS   /   %d × %d" % [Engine.get_frames_per_second(),get_window().size.x,get_window().size.y]
	shift.hud.visible = walker.captured and not show_help and not tour
	help.visible = show_help or not walker.captured
	if not help.visible:
		return
	help.text = "СПЕКТР   /   12      •      "+("ОБУЧЕНИЕ" if shift.batch.s.tutorial else "ПРОИЗВОДСТВО")
	help.text += "\n\nWASD   Ходьба     Shift   Бег     Ctrl   Присесть     Пробел   Прыжок     E / ЛКМ   Действие"
	help.text += "\nРучки   Зажмите ЛКМ и тяните вверх или вниз     Колесо   Точно     E / ПКМ   + / −"
	if shift.batch.s.tutorial:
		help.text += "\n1–9   Ракурс      0   Конвейер   (до пуска)      H   Обход      F   Свет"
	else:
		help.text += "\n\nНайдите рецепт в приёмке или у телефона в лаборатории наверху. Сверьте серию на таре."
		help.text += "\nTab   Листки      Q   Бросить пробу      G   Респиратор      F   Удерживать у разлива"
		help.text += "\n«Стоп» до пуска сливает последнюю порцию. При аварии сохраняет верное начало."
		help.text += "\nB   Купить автосброс       КТ–01   Красный реактор       КТ–02   Бирюзовый реактор"
	help.text += "\nF3   FPS     F4   Звук %d%%     F5   Без звука     F11   Полный экран" % shift.sound.level
	help.text += "\n\nЛКМ   Вернуться      M   В меню и прервать смену      Q   Выйти" if not walker.captured else "\n\nF1   Скрыть подсказку      Esc   Пауза"
	help.reset_size()
	var size_px := Vector2(get_window().size)
	var scale_px := minf(1., (size_px.x-16)/help.size.x)
	help.scale = Vector2.ONE*scale_px
	help.position = Vector2((size_px.x-help.size.x*scale_px)*.5,size_px.y-help.size.y*scale_px-22.).round()

func _view(id: int) -> void:
	var view: Array = VIEWS[id]
	var height := 4.5 if id in [3,7] else 0.
	var eye: Vector3 = view[0]
	walker.warp(Vector3(eye.x, height+1.74, eye.z), view[1]+Vector3.UP*(height+1.74-eye.y))
	walker.camera.position.y = eye.y-height
	walker.camera.fov = rad_to_deg(2.*atan(18.*1020./(1800.*float(view[2]))))

func _alarm(active: bool) -> void:
	alarm = active
	stage.set_alarm(active or (shift!=null and shift.alarm))

func _input(event: InputEvent) -> void:
	if board and not automatic and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var action: int = shift.hud.option(event.position)
		if action>=0: choose(action!=0,action==2)
		return
	if automatic or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if board:
		if event.is_action_pressed(&"work_shift"):
			choose(false)
		elif event.is_action_pressed(&"training") or code==KEY_H:
			choose(true,code==KEY_H)
		elif code==KEY_Q:
			get_tree().quit()
		return
	if event.is_action_pressed(&"menu") and (not walker.captured or shift.batch.s.phase>=shift.Batch.WON):
		menu()
		return
	if code>=KEY_0 and code<=KEY_9 and (not shift.batch.s.tutorial or shift.batch.s.phase!=0):
		return
	match code:
		KEY_F1: show_help = not show_help
		KEY_H:
			if shift.batch.s.tutorial and shift.batch.s.phase==0:
				tour = not tour
		KEY_F3: stats.visible = not stats.visible
		KEY_ESCAPE: show_help = false
		KEY_Q:
			if not walker.captured:
				get_tree().quit()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9: _view(code-KEY_1)
		KEY_0: _view(9)
		KEY_F,KEY_F2:
			if shift.batch.s.tutorial: _alarm(not alarm)
		KEY_F11:
			var win := get_window()
			win.mode = Window.MODE_FULLSCREEN if win.mode == Window.MODE_WINDOWED else Window.MODE_WINDOWED

func _capture(dest: String) -> void:
	walker.set_physics_process(false)
	walker.set_process_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for state in [false,true]:
		if state:
			_alarm(true)
		for i in VIEWS.size():
			_view(i)
			for k in range(44 if i==0 else 22):
				await RenderingServer.frame_post_draw
			var path := dest.path_join(("alarm" if state else "cam")+str(VIEWS[i][3])+".png")
			var err := get_viewport().get_texture().get_image().save_png(path)
			print("Frame ",path," err=",err," fps=",Engine.get_frames_per_second())
	await _close()

func _close() -> void:
	stage.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()

func _profile() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	walker.set_physics_process(false)
	walker.set_process_input(false)
	print("DISPLAY ",get_viewport().size, " GPU ", RenderingServer.get_video_adapter_name())
	for night in [false,true]:
		if night:
			_alarm(true)
		_view(0)
		for warmup in 80:
			await RenderingServer.frame_post_draw
		var samples: Array[float] = []
		var start := Time.get_ticks_usec()
		var last := start
		for i in 300:
			walker.position.x = sin(TAU*i/300.) * 2.0
			walker.rotation.y = .17*sin(TAU*i/300.)
			await RenderingServer.frame_post_draw
			var stamp := Time.get_ticks_usec()
			samples.append(float(stamp-last)/1000.)
			last = stamp
		samples.sort()
		print("PROFILE mode=%s frames=%d avg_fps=%.2f p50_ms=%.2f p95_ms=%.2f p99_ms=%.2f draws=%d mem_MB=%d"%["alarm" if night else "work",samples.size(),300000000./float(last-start),samples[150],samples[285],samples[297],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576])
	await _close()
