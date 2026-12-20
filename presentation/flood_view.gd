extends Node3D
## Two water surfaces and a single solid stream. All gameplay stays in StationSystems.
var _surfaces: Array[MeshInstance3D] = []
var _indicators: Array[StandardMaterial3D] = []
var _jet := MeshInstance3D.new()


func _ready() -> void:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://presentation/flood.gdshader")
	for i in 2:
		var plane := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(16.0, 1, 9.0)
		plane.mesh = slab
		plane.material_override = surface.duplicate()
		plane.position.z = -4.5 if i == 0 else 4.5
		plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plane.hide()
		add_child(plane)
		_surfaces.append(plane)
		_grate(Vector3(-3.3, 0.008, -0.5) if i == 0 else Vector3(3.3, 0.008, 1.65))
	var line := CylinderMesh.new()
	line.top_radius = 0.6
	line.bottom_radius = 1.0
	line.radial_segments = 12
	line.rings = 14
	_jet.mesh = line
	var flange := Vector3(-4.24, 4.12, -4.7)
	var impact := Vector3(-3.5, 0, -1.2)
	_jet.position = (flange + impact) * 0.5
	_jet.basis = Basis(Quaternion(Vector3.UP, impact.direction_to(flange)))
	line.height = flange.distance_to(impact)
	var stream := surface.duplicate() as ShaderMaterial
	stream.set_shader_parameter("stream", true)
	_jet.material_override = stream
	_jet.hide()
	add_child(_jet)


func _grate(at: Vector3) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("12272f")
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("85989b")
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_indicators.append(light)
	_box(at, Vector3(0.82, 0.01, 0.66), dark)
	for n in 9:
		_box(at + Vector3((n - 4) * 0.08, 0.012, 0), Vector3(0.032, 0.015, 0.59), steel)
	for sign_x in [-1, 1]:
		_box(at + Vector3(sign_x * 0.39, 0.01, 0), Vector3(0.04, 0.012, 0.66), light)


func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var model := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	model.position = at
	model.mesh = box
	model.material_override = material
	add_child(model)


func refresh(s: StationSystems) -> void:
	for i in 2:
		var depth := s.flood.depth(i)
		var surface := _surfaces[i]
		surface.visible = depth > 0.0
		var material := surface.material_override as ShaderMaterial
		material.set_shader_parameter("level", depth)
		material.set_shader_parameter("adjacent", s.flood.depth(1 - i))
		surface.scale.y = maxf(depth, 0.0002)
		# Keep a non-singular mesh, with any excess thickness below the floor.
		surface.position.y = depth - surface.scale.y * 0.5
		_indicators[i].albedo_color = Color("27ffd5") if s.grid.running[i] else Color("ffb42c")
	_jet.visible = s.leak_rate > 0.01
	var width := clampf(s.leak_rate * 0.024, 0.024, 0.16)
	_jet.scale = Vector3(width, 1, width)
