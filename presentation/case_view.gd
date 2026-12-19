extends Node3D
## Centred on the carryable's box, including the raised handle.

const SHELL := Color("#fc791a")
const RIDGE := Color("#ffb83b")
const RUBBER := Color("#162c37")
const STEEL := Color("#b4cccc")

var _materials: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	_box(Vector3(0, -0.099, 0), Vector3(0.61, 0.26, 0.397), SHELL)
	_box(Vector3(0, 0.035, 0), Vector3(0.616, 0.026, 0.401), RUBBER)
	_box(Vector3(0, 0.086, 0), Vector3(0.61, 0.076, 0.397), RIDGE)
	for side in [-1, 1]:
		# Skids and ribs protect the shell when tipped on its end.
		_box(Vector3(side * 0.282, -0.206, 0), Vector3(0.076, 0.068, 0.44), RUBBER)
		_box(Vector3(side * 0.286, 0.09, 0), Vector3(0.068, 0.09, 0.44), RUBBER)
		_box(Vector3(side * 0.277, -0.066, 0), Vector3(0.052, 0.2, 0.422), RIDGE)
		_box(Vector3(side * 0.18, 0.128, 0), Vector3(0.056, 0.022, 0.395), SHELL)
		_box(Vector3(side * 0.1, 0.17, 0), Vector3(0.036, 0.102, 0.056), STEEL)
		for x in [-0.181, 0.181]:
			_box(Vector3(x, 0.011, side * 0.202), Vector3(0.066, 0.145, 0.022), RUBBER)
			_box(Vector3(x, 0.025, side * 0.212), Vector3(0.044, 0.085, 0.016), STEEL)
		_stencil(side)
	_box(Vector3(0, 0.217, 0), Vector3(0.252, 0.046, 0.064), RUBBER)


func _stencil(side: int) -> void:
	_box(Vector3(0, -0.082, side * 0.201), Vector3(0.183, 0.136, 0.012), RUBBER)
	var label := Label3D.new()
	label.text = "07"
	label.font_size = 64
	label.pixel_size = 0.00185
	label.outline_size = 0
	label.position = Vector3(0, -0.082, side * 0.209)
	label.rotation.y = PI if side == -1 else 0.0
	add_child(label)


func _box(at: Vector3, size: Vector3, color: Color) -> void:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.6
		_materials[color] = material
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _materials[color]
	piece.position = at
	add_child(piece)
