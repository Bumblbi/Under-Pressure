extends SceneTree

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

func run() -> void:
	var main := (load("res://hall.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var player: CharacterBody3D = main.walker
	for i in 12:
		await RenderingServer.frame_post_draw
	assert(AudioServer.get_driver_name()=="Dummy")
	var out := ProjectSettings.globalize_path("res://../artifacts/Hall12/play/01-start.png")
	assert(root.get_texture().get_image().save_png(out)==OK)
	assert(main.board)
	key(KEY_T)
	await process_frame
	await RenderingServer.frame_post_draw
	key(KEY_H)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(main.tour and not main.shift.hud.visible)
	key(KEY_H)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(not main.tour and main.shift.hud.visible)
	key(KEY_0)
	for i in 6:
		await RenderingServer.frame_post_draw
	assert(player.is_on_floor() and player.position.distance_to(Vector3(32.6,0,10.4))<.03)
	key(KEY_ESCAPE)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(not player.captured and main.help.visible and "Конвейер" in main.help.text)
	print("Help rect ",main.help.get_global_rect()," viewport ",root.size)
	assert(Rect2(Vector2.ZERO,root.size).encloses(main.help.get_global_rect()))
	var ev := InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	for i in 5:
		await RenderingServer.frame_post_draw
	assert(player.captured and not main.help.visible)
	var m := InputEventMouseMotion.new()
	m.relative=Vector2(45,-28)
	var yaw := player.rotation.y
	var pitch: float = player.camera.rotation.x
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	assert(absf(player.rotation.y-yaw)>.04 and absf(player.camera.rotation.x-pitch)>.03)
	key(KEY_F)
	assert(main.alarm)
	key(KEY_F)
	assert(not main.alarm)
	key(KEY_9)
	await physics_frame
	assert(player.position.distance_to(Vector3(22.74,0,4.6))<.04)
	key(KEY_1)
	await physics_frame
	assert(player.position.distance_to(Vector3(0,0,7.92))<.04)
	print("INPUT PASS H H 0 Esc LMB mouse yaw/pitch F F 9 1")
	key(KEY_ESCAPE)
	key(KEY_Q)
