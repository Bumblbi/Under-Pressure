extends Node3D
# The fixed warehouse models include the stock collision hulls. Identify the first
# physical surface hit, so storage crates, front barrels and walls occlude stock.
const REACH := 2.5
const ATLAS := preload("res://raw_drums.png")
const Cart := preload("res://stock_cart.gd")
const Production := preload("res://production.gd")

var _stock := PackedVector4Array()
var _cart := Cart.new()
var _player: CharacterBody3D
var _camera: Camera3D
var _sample := Node3D.new()
var _sleeve := StandardMaterial3D.new()
var _code: Label3D
var _surfaces: Dictionary[StandardMaterial3D,SurfaceTool] = {}
var _held := -1
var _step := 0.
var _lift := 0.

func setup(player: CharacterBody3D) -> void:
	_player = player
	_camera = player.camera
	# Centres and colour IDs from S10 • Бочки сырья in Factory10, in world space.
	for shelf in 3:
		for col in 3:
			_stock.append(Vector4(-20.43+.95*col, .742+1.18*shelf, 7.42, (shelf+col)%3))
	for x: float in [-14.05,-15.11]:
		_stock.append(Vector4(x,.52,14.53,2))
		_stock.append(Vector4(x,.52,13.47,1))
	# Three rows. The third tier holds crates, empty drum cells are -1.
	_rack(Vector3(-42.7,.75,13.838),Vector3.FORWARD,[0,0,1,-1, 0,1,0,0, 0,2,0,0])
	_rack(Vector3(-42.948,.75,6.22),Vector3.RIGHT,[0,2,0,-1, 0,0,2,2, 2,1,2,2])
	_rack(Vector3(-42.948,.75,1.28),Vector3.RIGHT,[-1,1,2,2, 0,0,0,1, 2,2,1,0])
	for x: float in [-32.,-31.04]:
		for z: float in [7.18,6.22,4.44,3.48]:
			_stock.append(Vector4(x,.783,z,1))
	add_child(_cart)
	_camera.add_child(_sample)
	_sample.hide()
	_build()
	_code = Cart.label(_sample,Vector3(0,0,.171),"",.00153,Cart.INK)
	_code.outline_size = 8
	_code.outline_modulate = Cart.PAPER

func set_lot(lot: int) -> void:
	_cart.set_lot(lot)

func cart_stand() -> Vector3:
	return Vector3(Cart.CENTER.x,0,9.20)

func dispenser_point(id: int) -> Vector3:
	return _cart.point(id)

func _rack(base: Vector3, along: Vector3, ids: Array) -> void:
	for i in ids.size():
		if ids[i]<0:
			continue
		var point: Vector3 = base + along*[0.,2.076,3.38,5.456][i%4] + Vector3.UP*[0.,1.22,3.66][i/4]
		_stock.append(Vector4(point.x,point.y,point.z,ids[i]))

func focus() -> int:
	var eye := _camera.global_position
	if eye.x > -10. or eye.z < -2.:
		return -1
	var ray := PhysicsRayQueryParameters3D.create(eye,eye-_camera.global_basis.z*REACH,1,[_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return -1
	if hit.collider==_cart:
		return _cart.selection(hit.shape)
	var p: Vector3 = hit.position
	for b in _stock:
		var small := absf(b.z-7.42)<.01 and b.x > -21.
		if absf(p.y-b.y) > (.495 if small else .521):
			continue
		if Vector2(p.x-b.x,p.z-b.z).length_squared() <= .443*.443:
			return int(b.w)
	return -1

# A short camera-space bottle, inside the walker's collision radius even near a wall.
# The same enamel atlas as the barrels carries the code, colour, stamp and barcode.
func display(held: int) -> void:
	if held == _held:
		return
	_held = held
	_sample.visible = held>=0 and held<Production.CODES.size()
	if _sample.visible:
		var drum := held<3
		_sleeve.uv1_offset = Vector3(0,held*1088./4096. if drum else 0.,0)
		_sleeve.albedo_texture = ATLAS if drum else null
		_sleeve.emission_texture = ATLAS if drum else null
		_sleeve.albedo_color = Color.WHITE if drum else Production.COLORS[held]
		_sleeve.emission = _sleeve.albedo_color*.24
		_code.visible = not drum
		_code.text = Production.CODES[held]
		_lift = .25
		_pose(0.)

func _process(dt: float) -> void:
	if _sample.visible:
		_pose(dt)

func _pose(dt: float) -> void:
	var pace := minf(1.,Vector2(_player.velocity.x,_player.velocity.z).length() / 5.)
	_step += dt * (1.7 + 9.*pace)
	_lift = move_toward(_lift,0.,dt)
	var viewport := _camera.get_viewport().get_visible_rect().size
	var depth := .13
	var height := tan(deg_to_rad(_camera.fov)*.5)*depth
	var aspect := minf(viewport.x/maxf(viewport.y,1.),2.1)
	var bob := (.004+.013*pace)
	_sample.position = Vector3(.66*aspect*height + height*bob*sin(_step),height*(-.685 + bob*cos(_step*2.)-5.*_lift*_lift),-depth)
	_sample.scale = Vector3.ONE*height*minf(1.,aspect)
	_sample.rotation = Vector3(.047,-atan(.66*aspect*height/depth),.12+bob*sin(_step))

func _metal(hex: String, shine: float = .65) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = shine
	m.roughness = .33
	return m

func _part(mesh: Mesh, surface: StandardMaterial3D, at: Vector3, yaw := 0.) -> void:
	if not _surfaces.has(surface):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(surface)
		_surfaces[surface] = tool
	_surfaces[surface].append_from(mesh,0,Transform3D(Basis(Vector3.UP,yaw),at))

func _ring(mat: StandardMaterial3D, y: float, height: float, radius: float, top: float, sides := 32) -> void:
	var piece := CylinderMesh.new()
	piece.top_radius = top
	piece.bottom_radius = radius
	piece.height = height
	piece.radial_segments = sides
	piece.rings = 0
	_part(piece,mat,Vector3.UP*y)

func _block(mat: StandardMaterial3D, size: Vector3, at: Vector3, yaw := 0.) -> void:
	var block := BoxMesh.new()
	block.size = size
	_part(block,mat,at,yaw)

func _build() -> void:
	_sleeve.albedo_texture = ATLAS
	_sleeve.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_sleeve.roughness = .38
	_sleeve.metallic = .18
	_sleeve.clearcoat_enabled = true
	_sleeve.clearcoat = .15
	_sleeve.emission_enabled = true
	_sleeve.emission_texture = ATLAS
	_sleeve.emission = Color(.24,.24,.24)
	_sleeve.emission_energy_multiplier = .68
	# Wrap at the back; the first motif at u=.25 faces the player.
	var tube := SurfaceTool.new()
	tube.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 33:
		var t := i/32.
		var dir := Vector3(sin((t-.5)*TAU),0.,cos((t-.5)*TAU))
		for j in 2:
			tube.set_normal(dir)
			tube.set_uv(Vector2(t-.25,(8.+528.*j)/4096.))
			tube.add_vertex(.168*dir+Vector3.UP*(.20-.40*j))
		if i<32:
			for n: int in [0,2,1, 1,2,3]:
				tube.add_index(i*2+n)
	_part(tube.commit(),_sleeve,Vector3.ZERO)
	var steel := _metal("c3bfaa")
	var graphite := _metal("283536",.46)
	var brass := _metal("edac4a",.55)
	var red := _metal("cc3923",.16)
	_ring(graphite,-.217,.035,.16,.173)
	_ring(steel,-.199,.012,.17,.174)
	for y: float in [-.092,.094]:
		_ring(graphite,y,.014,.175,.175)
		_ring(steel,y+.009,.005,.175,.17)
	_ring(graphite,.20,.022,.174,.174)
	_ring(steel,.217,.022,.175,.158)
	_ring(steel,.241,.029,.158,.099)
	_ring(graphite,.26,.014,.101,.101)
	_ring(brass,.274,.015,.098,.098)
	_ring(graphite,.303,.045,.099,.099,16)
	_ring(steel,.329,.007,.097,.088,16)
	_ring(red,.338,.013,.081,.078,16)
	_ring(red,.348,.007,.078,.073,16)
	# Ribbed cap and breakaway seal.
	for i in 16:
		var a := TAU*(i+.5)/16.
		_block(graphite,Vector3(.013,.039,.011),Vector3(sin(a)*.1,.303,cos(a)*.1),a)
	_block(steel,Vector3(.094,.007,.019),Vector3(0,.353,0),-.4)
	_block(brass,Vector3(.027,.063,.021),Vector3(.126,.219,.119),.816)
	_block(red,Vector3(.039,.032,.016),Vector3(.136,.194,.13),.816)
	# One draw per finish, including all sixteen cap ribs.
	var model := ArrayMesh.new()
	for tool: SurfaceTool in _surfaces.values():
		tool.commit(model)
	_surfaces.clear()
	var body := MeshInstance3D.new()
	body.mesh = model
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sample.add_child(body)
