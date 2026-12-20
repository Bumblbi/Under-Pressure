extends Node3D
## Lower pump hall. All dimensions in metres. Only the solids participate in gameplay.

const PETROL := Color("16454e")
const TEAL := Color("16898a")
const IRON := Color("293741")
const STEEL := Color("667982")
const ALLOY := Color("b0c1bd")
const PAINT := Color("efe1bb")
const AMBER := Color("ffb83b")
const RED := Color("df6343")
const GLAZING := Color("c2efff")
const LIGHT := Color("fff3cd")
const PLASTER := Color("dacfb5")
const ROOF := Color("45565c")

var _cube := BoxMesh.new()
var _drum := CylinderMesh.new()
var _batches := {}


func _ready() -> void:
	_drum.radial_segments = 24
	_drum.rings = 1
	_room()
	_identification()
	for side in [-1, 1]:
		_windows(side)
		_pump(side)
		_service_pipe(side, 1.25 if side < 0 else 0.04)
		_floor_paint(side)
	_batch_meshes()


func _room() -> void:
	_solid(Vector3(0, -0.15, 0), Vector3(16, 0.3, 18))
	_solid(Vector3(0, 7.1, 0), Vector3(16, 0.2, 18))
	_box(Vector3(0, 7.05, 0), Vector3(16, 0.1, 18), ROOF)
	_box(Vector3(0, -0.08, 0), Vector3(16, 0.15, 18), STEEL)
	for x in range(-7, 8, 2):
		for z in range(-8, 9, 2):
			_box(Vector3(x, -0.04, z), Vector3(1.982, 0.08, 1.982), Color("8c9995"))
	for s in [-1, 1]:
		for section in [Vector2(-3, 12), Vector2(7.5, 3)]:
			var at := Vector3(8.15 * s, 3.5, section.x)
			var extent := Vector3(0.3, 7, section.y)
			_solid(at, extent)
			_box(at, extent, PLASTER)
			_box(Vector3(7.99 * s, 1.15, section.x), Vector3(0.05, 2.3, section.y), PETROL)
		_box(Vector3(8.15 * s, 5, 4.5), Vector3(0.3, 4, 3), PETROL)
		_solid(Vector3(8.15 * s, 5, 4.5), Vector3(0.3, 4, 3))
		_solid(Vector3(0, 3.5, 9.15 * s), Vector3(16, 7, 0.3))
		_box(Vector3(0, 3.5, 9.15 * s), Vector3(16, 7, 0.3), PLASTER)
		for band in [[1.13, 2.26, PETROL], [2.41, 0.13, AMBER], [0.1, 0.2, IRON]]:
			var h: float = band[0]
			_box(Vector3(0, h, 8.98 * s), Vector3(16, band[1], 0.06), band[2])
		for z in [-6, -2, 2, 6]:
			var point := Vector3(2.9 * s, 6.05, z)
			for offset in [-1, 1]:
				_box(point + Vector3(offset, 0.5, 0), Vector3(0.035, 1, 0.035), IRON)
			_box(point, Vector3(2.5, 0.15, 0.38), IRON)
			_box(point + Vector3.DOWN * 0.1, Vector3(2.35, 0.07, 0.3), LIGHT)
		var fill := OmniLight3D.new()
		fill.position = Vector3(0, 4.5, s * 3.5)
		fill.omni_range = 9.0
		fill.light_color = LIGHT
		fill.light_energy = 0.88
		add_child(fill)
	for z in [-8, -4, 0, 4, 8]:
		_box(Vector3(0, 6.67, z), Vector3(16, 0.57, 0.13), STEEL)
		_box(Vector3(0, 6.38, z), Vector3(16, 0.085, 0.36), IRON)


func _windows(side: int) -> void:
	for z in [-6, -2, 2, 6]:
		# The backing does not cast a shadow. Only the mullions break up the sunlight.
		_box(Vector3(7.96 * side, 4.49, z), Vector3(0.06, 2.86, 3.46), ROOF)
		_box(Vector3(7.92 * side, 4.49, z), Vector3(0.05, 2.62, 3.23), GLAZING)
		_box(Vector3(7.84 * side, 3.1, z), Vector3(0.31, 0.14, 3.65), STEEL)
		for dz in [-0.8, 0.0, 0.8]:
			_box(Vector3(7.86 * side, 4.49, z + dz), Vector3(0.09, 2.68, 0.065), IRON)
		_box(Vector3(7.86 * side, 4.83, z), Vector3(0.1, 0.075, 3.3), IRON)
	for z in [-8, -4, 0, 2.75, 6.25, 8]:
		var column := Vector3(7.82 * side, 3.5, z)
		_box(column, Vector3(0.36, 7, 0.32), STEEL)
		_box(column + Vector3.DOWN * 2.9, Vector3(0.42, 1.2, 0.39), AMBER)
		_solid(column, Vector3(0.42, 7, 0.39))


func _identification() -> void:
	_box(Vector3(0, 3.5, -8.91), Vector3(3.2, 7, 0.13), PETROL)
	_solid(Vector3(0, 3.5, -8.91), Vector3(3.2, 7, 0.13))
	_label("07", Vector3(0, 4.46, -8.82), 0.024, AMBER)
	_label("С Т А Н Ц И Я", Vector3(0, 5.85, -8.82), 0.0038, PAINT)
	for s in [-1, 1]:
		_box(Vector3(1.54 * s, 3.5, -8.83), Vector3(0.06, 7, 0.04), PAINT)
		_box(Vector3(2.54 * s, 2.05, 8.86), Vector3(0.18, 4.1, 0.28), AMBER)
		_solid(Vector3(2.54 * s, 2.05, 8.86), Vector3(0.18, 4.1, 0.28))
		for x in [2.1, 5.9]:
			_pipe(Vector3(x * s, 3.5, -8.74), 0.15, 7, Vector3.UP, STEEL)
			_solid(Vector3(x * s, 3.5, -8.74), Vector3(0.32, 7, 0.32))
			for y in [0.5, 3.2, 5.9]:
				_pipe(Vector3(x * s, y, -8.74), 0.19, 0.13, Vector3.UP, IRON)
	for i in 16:
		_box(Vector3(0, i * 0.25 + 0.125, 8.94), Vector3(4.92, 0.238, 0.08), STEEL)
	_box(Vector3(0, 4.29, 8.84), Vector3(5.3, 0.58, 0.3), IRON)
	_label("С Л У Ж Е Б Н Ы Й   В Ъ Е З Д", Vector3(0, 4.29, 8.67), 0.0031, PAINT, PI)


func _pump(side: int) -> void:
	var x := 3.1 * side
	_solid(Vector3(x, 0.1875, -4.7), Vector3(2.34, 0.375, 2.66))
	for offset in [-0.54, 0.54]:
		_solid(Vector3(x+offset, 0.56, -4.7), Vector3(0.31, 0.52, 1.85))
	Solid.cylinder($FloorAndFixtures, Vector3(x, 1.36, -4.7), 0.98, 2.02, Vector3.BACK)
	Solid.cylinder($FloorAndFixtures, Vector3(x, 1.36, -3.61), 0.86, 0.16, Vector3.BACK)
	Solid.cylinder($FloorAndFixtures, Vector3(x, 1.36, -3.48), 0.56, 0.14, Vector3.BACK)
	_pipe(Vector3(x, 1.36, -7.3), 0.38, 3.4, Vector3.BACK, TEAL)
	Solid.cylinder($FloorAndFixtures, Vector3(x, 1.36, -7.3), 0.38, 3.4, Vector3.BACK)
	_pipe(Vector3(x, 2.75, -4.7), 0.36, 1.5, Vector3.UP, TEAL)
	Solid.cylinder($FloorAndFixtures, Vector3(x, 2.95, -4.7), 0.39, 1.38)
	Solid.cylinder($FloorAndFixtures, Vector3(x + side*0.23, 4.0, -4.7), 0.35, 1.06, Vector3(side, 1, 0))
	_flange(Vector3(x, 2.84, -4.7), Vector3.UP)
	_pipe(Vector3(5.925 * side, 4.25, -4.7), 0.36, 4.15, Vector3.RIGHT, TEAL)
	Solid.cylinder($FloorAndFixtures, Vector3(5.925*side, 4.25, -4.7), 0.36, 4.15, Vector3.RIGHT)
	for joint in [4.24, 6.9]:
		_flange(Vector3(joint * side, 4.25, -4.7), Vector3.RIGHT)


func _flange(at: Vector3, axis: Vector3) -> void:
	Solid.cylinder($FloorAndFixtures, at, 0.5, 0.23, axis)
	_pipe(at, 0.43, 0.26, axis, IRON)
	for s in [-1, 1]:
		_pipe(at + axis * s * 0.08, 0.5, 0.1, axis, PETROL)
		_pipe(at + axis * s * 0.24, 0.365, 0.06, axis, AMBER)
	for i in 12:
		var normal := Vector3.BACK.rotated(axis, TAU * i / 12)
		_pipe(at + normal * 0.433, 0.039, 0.35, axis, ALLOY)


func _service_pipe(side: int, clearance: float) -> void:
	var at := Vector3(side * 5.3, clearance + 0.2, 1.2)
	_pipe(at, 0.2, 3.2, Vector3.RIGHT, AMBER)
	Solid.cylinder($FloorAndFixtures, at, 0.2, 3.2, Vector3.RIGHT)
	for direction in [-1, 1]:
		var post: Vector3 = at + Vector3.RIGHT * 1.49 * direction
		post.y = (at.y + 0.29) / 2
		var size := Vector3(0.34, post.y * 2, 0.56)
		_box(post, size, IRON)
		_solid(post, size)
		_box(post + Vector3.UP * (post.y - 0.08), Vector3(0.35, 0.16, 0.57), RED)
		for dx in [0.84, 1.08]:
			_pipe(at + Vector3.RIGHT * dx * direction, 0.201, 0.12, Vector3.RIGHT, IRON)
	var plate := at + Vector3.BACK * 0.2
	_solid(plate, Vector3(1.25, 0.31, 0.05))
	_box(plate, Vector3(1.25, 0.31, 0.05), IRON)
	_label("1,25 м" if side < 0 else "0,44 м", plate + Vector3.BACK * 0.03, 0.0026, AMBER)


func _floor_paint(side: int) -> void:
	_box(Vector3(2.78 * side, 0.002, 2.8), Vector3(0.09, 0.004, 10.1), AMBER)
	_box(Vector3(4.9 * side, 0.002, -2.29), Vector3(4.33, 0.004, 0.09), AMBER)
	_box(Vector3(5.3 * side, 0.002, -2.62), Vector3(4.2, 0.004, 0.29), IRON)
	for i in 35:
		_box(Vector3((3.26 + 0.12 * i) * side, 0.005, -2.62), Vector3(0.054, 0.003, 0.29), STEEL)
	for i in 9:
		var stripe := Vector3((4.1 + i * 0.3) * side, 0.002, 1.9)
		_box(stripe, Vector3(0.155, 0.004, 0.49), AMBER, Basis(Vector3.UP, 0.57))


func _solid(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	$FloorAndFixtures.add_child(collider)


func _label(text: String, at: Vector3, pixel: float, color: Color, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.position = at
	label.rotation.y = yaw
	label.pixel_size = pixel
	label.font_size = 100
	label.outline_size = 0
	label.double_sided = false
	add_child(label)


func _box(at: Vector3, size: Vector3, color: Color, rot := Basis.IDENTITY) -> void:
	_add(_cube, color, Transform3D(rot.scaled_local(size), at))


func _pipe(at: Vector3, radius: float, length: float, axis: Vector3, color: Color) -> void:
	var rot := Basis(Quaternion(Vector3.UP, axis))
	_add(_drum, color, Transform3D(rot.scaled_local(Vector3(radius * 2, length / 2, radius * 2)), at))


# Reuse primitive meshes and submit one draw batch per shape and finish.
func _add(mesh: Mesh, color: Color, trans: Transform3D) -> void:
	var finishes: Dictionary = _batches.get_or_add(mesh, {})
	var transforms: Array = finishes.get_or_add(color, [])
	transforms.append(trans)


func _batch_meshes() -> void:
	for mesh in _batches:
		for color in _batches[mesh]:
			var transforms: Array = _batches[mesh][color]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = transforms.size()
			for i in transforms.size():
				batch.set_instance_transform(i, transforms[i])
			var material := StandardMaterial3D.new()
			material.albedo_color = color
			material.roughness = 0.39 if color in [TEAL, AMBER, STEEL] else 0.78
			if color in [GLAZING, LIGHT]:
				material.emission_enabled = true
				material.emission = color
				material.emission_energy_multiplier = 1.6
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = batch
			instance.material_override = material
			if color in [GLAZING, PLASTER, ROOF]:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instance)
	_batches.clear()


# A 90° section of torus, matching the 24-sided straight discharge pipe.
