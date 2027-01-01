extends StaticBody3D

const Production := preload("res://production.gd")
const CENTER := Vector3(-17.04,0,7.47)
const STEEL := Color("bdc9bf")
const RUBBER := Color("242e31")
const PETROL := Color("215359")
const INK := Color("10252a")
const PAPER := Color("fff4d6")
const AMBER := Color("ffae32")
const FACE := Basis(Vector3.RIGHT, PI / 2.)
var _mesh := SurfaceTool.new()
var _tags: Array[Label3D] = []


func _ready() -> void:
	position = CENTER
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_frame()
	for id in range(3, Production.CODES.size()):
		_dispenser(id,point(id)-CENTER)
	# Both plates are attached to a crossbar. Neither conceals a drum code.
	_plate(Vector3(-19.005,1.36,8.045)-CENTER)
	_plate(Vector3(.271,1.765,.204))
	set_lot(0)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.metallic = .23
	finish.roughness = .36
	_mesh.set_material(finish)
	_mesh.index()
	var body := MeshInstance3D.new()
	body.mesh = _mesh.commit()
	add_child(body)
	_mesh.clear()


func point(id: int) -> Vector3:
	# Aim at the centre of the printed label.
	var upper := id < 6
	var x := .374*(id-4.) if upper else .304*(id-7.5)
	return CENTER+Vector3(x,1.31 if upper else .64,.206)


func selection(shape_index: int) -> int:
	var part := shape_owner_get_owner(shape_find_owner(shape_index))
	return part.get_meta(&"stock_id",-1)


func set_lot(lot: int) -> void:
	for tag in _tags:
		tag.text = "СЕРИЯ   %03d" % lot if lot else "СЕРИЯ   —"


static func label(parent: Node3D, at: Vector3, value: String, pixel: float, color: Color) -> Label3D:
	var tag := Label3D.new()
	tag.text = value
	tag.position = at
	tag.font_size = 56
	tag.pixel_size = pixel
	tag.modulate = color
	tag.outline_size = 0
	tag.double_sided = false
	tag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tag)
	return tag


func _plate(at: Vector3) -> void:
	_box(at-Vector3.BACK*.012, Vector3(.512,.119,.024), INK)
	_box(at, Vector3(.478,.098,.005), AMBER)
	_tags.append(label(self,at+Vector3.BACK*.005,"",.00118,INK))
	for side in [-1,1]:
		_round(at+Vector3(.229*side,0,.004),.005,.006,STEEL,FACE)


func _frame() -> void:
	# Rubber castors, wheel forks, pull handle and two recessed spill trays.
	for side in [-1,1]:
		for end in [-1,1]:
			var wheel := Vector3(.535*side,.093,.233*end)
			_round(wheel,.093,.067,RUBBER,FACE)
			_round(wheel,.058,.071,STEEL,FACE)
			_round(wheel,.024,.094,INK,FACE)
			_box(wheel+Vector3(.0,.06,.044*end),Vector3(.042,.142,.012),PETROL)
			_round(wheel+Vector3.UP*.122,.047,.063,STEEL)
			var post := Vector3(.642*side,.98,.309*end)
			_box(post,Vector3(.042,1.52,.042),PETROL)
			_block(post,Vector3(.042,1.52,.042))
		_box(Vector3(.642*side,1.724,0),Vector3(.043,.047,.66),STEEL)
		_box(Vector3(.642*side,1.724,0),Vector3(.052,.058,.404),RUBBER)
	_box(Vector3(0,.301,0),Vector3(1.235,.128,.622),PETROL)
	_block(Vector3(0,.295,0),Vector3(1.235,.216,.622))
	_box(Vector3(0,.30,.32),Vector3(.315,.041,.032),RUBBER)
	_box(Vector3(0,.30,.334),Vector3(.277,.016,.027),STEEL)
	for y: float in [.44,1.11]:
		_box(Vector3(0,y-.042,0),Vector3(1.33,.084,.701),AMBER)
		_box(Vector3(0,y-.011,.352),Vector3(1.33,.015,.007),STEEL)
		_box(Vector3(0,y,0),Vector3(1.23,.005,.633),RUBBER)
		_block(Vector3(0,y-.042,0),Vector3(1.33,.084,.701))
		for side in [-1,1]:
			_round(Vector3(.624*side,y-.049,.355),.014,.014,INK,FACE)
	_box(Vector3(0,1.765,.161),Vector3(1.332,.138,.049),PETROL)
	_block(Vector3(0,1.765,.161),Vector3(1.332,.138,.049))
	for side in [-1,1]:
		_box(Vector3(.642*side,1.763,.161),Vector3(.038,.136,.064),STEEL)
	label(self,Vector3(-.278,1.765,.19),"ДОБАВКИ",.00148,PAPER)


func _dispenser(id: int, target: Vector3) -> void:
	var tint: Color = Production.COLORS[id]
	var base := target-Vector3(0,.2,.134)
	_round(base+Vector3.UP*.023,.137,.04,RUBBER)
	_round(base+Vector3.UP*.201,.123,.336,tint.darkened(.17))
	_round(base+Vector3.UP*.394,.124,.065,tint.darkened(.17),Basis.IDENTITY,.065)
	for y: float in [.06,.34]:
		_round(base+Vector3.UP*y,.128,.021,STEEL)
		_round(base+Vector3.UP*(y-.016),.127,.011,INK)
	_round(base+Vector3.UP*.299,.124,.029,PAPER)
	_round(base+Vector3.UP*.441,.064,.035,RUBBER)
	_round(base+Vector3.UP*.472,.078,.035,STEEL)
	_round(base+Vector3.UP*.493,.075,.009,tint)
	_box(base+Vector3(0,.517,0),Vector3(.037,.045,.033),INK)
	_box(base+Vector3(0,.541,.04),Vector3(.134,.02,.119),RUBBER)
	_box(base+Vector3(0,.554,.044),Vector3(.089,.008,.075),tint)
	_box(target-Vector3.BACK*.019,Vector3(.202,.112,.036),INK)
	_box(target,Vector3(.185,.092,.008),PAPER)
	label(self,target+Vector3.BACK*.007,Production.CODES[id],.00116,INK)
	# Match the visible body and cap separately so the gaps between bottles
	# cannot be used to select ingredients through other parts of the cart.
	_block(base+Vector3.UP*.206,Vector3(.252,.412,.267),id)
	_block(base+Vector3.UP*.486,Vector3(.149,.147,.175),id)


func _block(at: Vector3, size: Vector3, id := -1) -> void:
	var hull := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hull.shape = shape
	hull.position = at
	add_child(hull)
	if id >= 0:
		hull.set_meta(&"stock_id",id)


# Batch the cart's opaque finishes into a single draw.
func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_append(mesh,at,Basis.IDENTITY,color)


func _round(at: Vector3, radius: float, h: float, color: Color, axis := Basis.IDENTITY, top := -1.) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 0
	mesh.bottom_radius = radius
	mesh.top_radius = top if top >= 0. else radius
	mesh.height = h
	_append(mesh,at,axis,color)


func _append(mesh: Mesh, at: Vector3, axis: Basis, color: Color) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		_mesh.set_color(color)
		_mesh.set_normal(axis*normals[i])
		_mesh.add_vertex(axis*vertices[i]+at)
