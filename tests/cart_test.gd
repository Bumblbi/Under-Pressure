extends SceneTree

const Walk := preload("res://walk.gd")
const Cargo := preload("res://cargo.gd")
const Production := preload("res://production.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var player := Walk.new()
	var stage := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = preload("res://collision.res")
	stage.add_child(shape)
	root.add_child(stage)
	root.add_child(player)
	var cargo := Cargo.new()
	root.add_child(cargo)
	cargo.setup(player)
	var eye := cargo.cart_stand()+Vector3.UP*Walk.EYE
	player.warp(eye,eye+Vector3.FORWARD)
	for frame in 8:
		await physics_frame
	assert(player.is_on_floor())
	assert(player.camera.global_position.distance_to(eye)<.01)
	assert(Production.CODES.size()==10)
	for id in range(3,10):
		var target := cargo.dispenser_point(id)
		for dx: float in [-.25,0.,.25]:
			player.warp(eye+Vector3.RIGHT*dx,target)
			var selected := cargo.focus()
			assert(selected==id,"Cart %d: selected %d from %.2f" % [id,selected,dx])
		player.warp(eye+Vector3.BACK*2.,target)
		assert(cargo.focus()==-1)
		cargo.display(id)
		assert(cargo._sample.visible and cargo._code.visible)
		assert(cargo._code.text==Production.CODES[id])
		assert(cargo._sleeve.albedo_color.is_equal_approx(Production.COLORS[id]))
		cargo.display(0)
		assert(not cargo._code.visible and cargo._sleeve.albedo_texture==Cargo.ATLAS)
		cargo.display(-1)
		assert(not cargo._sample.visible)
	assert(cargo._cart._tags.size()==2)
	for lot in [411,720,0]:
		cargo.set_lot(lot)
		await process_frame
		for tag in cargo._cart._tags:
			assert(tag.text==("СЕРИЯ   %d" % lot if lot else "СЕРИЯ   —"))
			assert(tag.get_aabb().size.x<.478)
	for tag in cargo._cart.get_children():
		if tag is Label3D:
			var bounds := (tag as Label3D).get_aabb()
			var label_width := .185 if tag.text in Production.CODES else .478
			var label_height := .138 if tag.text=="ДОБАВКИ" else .098
			assert(bounds.size.x<label_width and bounds.size.y<label_height,"Label too large: "+tag.text+" "+str(bounds))
	# The shelf lip, cart frame and gaps are not reagent sources.
	for p: Vector3 in [Vector3(-17.04,1.075,7.815),Vector3(-16.40,1.42,7.78),Vector3(-17.04,.69,7.67)]:
		player.warp(eye,p)
		assert(cargo.focus()==-1)
	# The trolley is solid but leaves the main aisle clear for a sprint.
	player.warp(eye,eye+Vector3.FORWARD)
	assert(player.test_move(player.global_transform,Vector3.FORWARD*2.))
	player.warp(Vector3(-19.48,1.74,10.5),eye)
	assert(not player.test_move(player.global_transform,Vector3.RIGHT*6.))
	# Even within reach, a plate placed between the player and the cart must occlude the dose.
	var block := StaticBody3D.new()
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.,2.,.06)
	wall.shape = box
	block.add_child(wall)
	block.position = Vector3(eye.x,1.,8.40)
	root.add_child(block)
	player.warp(eye,cargo.dispenser_point(4))
	await physics_frame
	await physics_frame
	assert(cargo.focus()==-1)
	print("CART PASS 7 dispensers / 21 angles, matching samples and lot tags, solid frame, distance and occlusion")
	quit()
