extends SceneTree
const Walk = preload("res://walk.gd")
const Cargo = preload("res://cargo.gd")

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
	var mesh: ArrayMesh = cargo._sample.get_child(0).mesh
	assert(mesh.get_surface_count()==5 and mesh.surface_get_material(0)==cargo._sleeve)
	var a := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	assert(pos.size()==66 and uv.size()==66 and indices.size()==192)
	assert(pos[32].z>0. and is_equal_approx(uv[32].x,.25))
	var p0 := pos[indices[96]]
	assert((pos[indices[97]]-p0).cross(pos[indices[98]]-p0).z<0.)
	var eye := Vector3(-19.48,1.74,9.20)
	player.warp(eye,eye+Vector3.FORWARD)
	for i in 12:
		await physics_frame
	print("STANDING ",player.camera.global_position, " floor=",player.is_on_floor())
	assert(player.is_on_floor() and player.camera.global_position.distance_to(eye)<.01)
	assert(cargo._stock.size()==54)
	var count := [0,0,0]
	var visible := 0
	for stock in cargo._stock:
		count[int(stock.w)]+=1
		var point := Vector3(stock.x,stock.y,stock.z)
		var at := Vector3(point.x,1.74,point.z+1.6)
		if point.x>-21. and point.x< -18.:
			at = eye
		elif point.x<-42.9 and absf(point.z-6.22)<.01:
			at.z = point.z-1.6
		elif point.x>-16.:
			at.z = point.z-1.6 if point.z<14. else point.z+1.
		elif point.x>-34.:
			at = point+Vector3(-1.6 if point.x<-31.5 else .9,.957,0.)
		elif point.z>8.:
			at = point+Vector3(1.6,1.74-point.y,0.)
		player.warp(at,point)
		var selected := cargo.focus()
		if point.y > 4.:
			# Product behind the upper beam is out of reach from the ground.
			assert(selected == -1)
		else:
			assert(selected == int(stock.w))
			visible+=1
	assert(visible==42)
	# The front orange drum blocks the green one behind it.
	player.warp(Vector3(-14.05,1.74,12.10),Vector3(-14.05,.52,14.53))
	assert(cargo.focus()==1)
	# Aiming at the shelf beam, between two barrels.
	player.warp(eye,Vector3(-19.48,1.355,8.0))
	assert(cargo.focus()==-1)
	assert(count==[19,19,16])
	for i in 3:
		var x: float = [-18.53,-20.43,-19.48][i]
		player.warp(eye,Vector3(x,1.922,7.42))
		assert(cargo.focus()==i)
		cargo.display(i)
		assert(cargo._sample.visible)
		assert(is_equal_approx(cargo._sleeve.uv1_offset.y,i*1088./4096.))
		await process_frame
		cargo.display(-1)
		assert(not cargo._sample.visible)
		player.warp(eye+Vector3.BACK*3.,Vector3(x,1.922,7.42))
		assert(cargo.focus()==-1)
	print("CARGO PASS ",count," drum hits ",visible, " out of reach 12, front occlusion, shelf beam, distance, carry")
	quit()
