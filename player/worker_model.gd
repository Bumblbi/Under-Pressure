extends Node3D

const HELMETS := [Color("ffbf30"), Color("38d4c7"), Color("ede9d8"), Color("a99df4")]
const JACKET := Color("fb691f")
const RUBBER := Color("192d3b")
const DENIM := Color("314b5d")
const TAPE := Color("fff5ae")
const LEG_SEGMENT := 0.35

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _boots: Array[Node3D] = []
var _phase := 0.0
var _squat := 0.0
var _reach := 0.0


func build(slot: int) -> void:
	var helmet: Color = HELMETS[slot % HELMETS.size()]
	_torso = _pivot(self, Vector3.ZERO)
	_drum(_torso, Vector3(0, 0.27, 0), 0.24, 0.54, JACKET).scale.z = 0.70
	_drum(_torso, Vector3(0, 0.21, 0), 0.245, 0.055, TAPE).scale.z = 0.71
	_drum(_torso, Vector3(0, 0.04, 0), 0.25, 0.085, RUBBER).scale.z = 0.72
	_box(_torso, Vector3(0, 0.04, -0.18), Vector3(0.10, 0.06, 0.02), helmet)
	_box(_torso, Vector3(0, 0.31, -0.17), Vector3(0.018, 0.45, 0.015), RUBBER)
	_box(_torso, Vector3(0.11, 0.35, -0.17), Vector3(0.10, 0.13, 0.05), DENIM)
	_box(_torso, Vector3(0.14, 0.46, -0.17), Vector3(0.012, 0.15, 0.012), RUBBER)
	_drum(_torso, Vector3(0, 0.54, 0), 0.17, 0.10, DENIM)

	_head = _pivot(_torso, Vector3(0, 0.71, 0))
	_drum(_head, Vector3.ZERO, 0.20, 0.31, RUBBER)
	_drum(_head, Vector3(0, 0.025, 0), 0.212, 0.155, Color("195369"))
	_box(_head, Vector3(-0.06, 0.065, -0.213), Vector3(0.12, 0.018, 0.01), Color("a0e8e4"))
	_drum(_head, Vector3(0, 0.125, -0.028), 0.249, 0.036, helmet)
	var crown := _drum(_head, Vector3(0, 0.20, 0), 0.226, 0.134, helmet)
	(crown.mesh as CylinderMesh).top_radius = 0.165
	_box(_head, Vector3(0, 0.265, 0), Vector3(0.065, 0.028, 0.32), helmet)
	_box(_head, Vector3(0, 0.18, -0.215), Vector3(0.115, 0.08, 0.052), RUBBER)
	_box(_head, Vector3(0, 0.18, -0.244), Vector3(0.087, 0.053, 0.01), TAPE)

	for side in [-1.0, 1.0]:
		_box(_head, Vector3(side * 0.21, 0, 0), Vector3(0.06, 0.14, 0.12), DENIM)
		_box(_torso, Vector3(side * 0.11, 0.39, 0), Vector3(0.05, 0.31, 0.327), TAPE)
		var arm := _pivot(_torso, Vector3(side * 0.28, 0.46, 0))
		_arms.append(arm)
		_drum(arm, Vector3(0, -0.18, 0), 0.093, 0.47, JACKET)
		_drum(arm, Vector3(0, -0.23, 0), 0.096, 0.055, TAPE)
		_drum(arm, Vector3(0, -0.445, 0), 0.094, 0.095, RUBBER)
		_box(arm, Vector3(0, -0.525, -0.02), Vector3(0.148, 0.14, 0.18), DENIM)

		var thigh := _pivot(self, Vector3(side * 0.118, 0, 0))
		var shin := _pivot(thigh, Vector3.DOWN * LEG_SEGMENT)
		var boot := _pivot(shin, Vector3.DOWN * LEG_SEGMENT)
		_thighs.append(thigh)
		_shins.append(shin)
		_boots.append(boot)
		_drum(thigh, Vector3(0, -0.14, 0), 0.118, 0.43, DENIM)
		_drum(shin, Vector3(0, -0.14, 0), 0.106, 0.38, DENIM)
		_drum(shin, Vector3(0, -0.16, 0), 0.109, 0.049, TAPE)
		_box(boot, Vector3(0, -0.035, -0.044), Vector3(0.22, 0.17, 0.32), RUBBER)
	pose(0.0, Vector3.ZERO, 0.0, false, false)


func pose(delta: float, velocity: Vector3, pitch: float, low: bool, carrying: bool) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var gait := minf(speed / 3.8, 1.0) if absf(velocity.y) < 0.1 else 0.0
	_phase = fmod(_phase + speed * 2.8 * delta, TAU)
	_squat = move_toward(_squat, 1.0 if low else 0.0, delta * 8.0)
	_reach = move_toward(_reach, 1.0 if carrying else 0.0, delta * 6.0)
	_torso.position = Vector3(0, 0.82, 0).lerp(Vector3(0, 0.255, 0.247), _squat)
	_torso.rotation.x = -0.64 * _squat
	_head.rotation.x = -_torso.rotation.x + pitch * 0.4
	for i in 2:
		var phase := _phase + i * PI
		var step := sin(phase) * gait
		var carry_angle := PI / 2 + pitch - _torso.rotation.x
		_arms[i].rotation.x = lerpf(0.14 + _squat * 1.35 - step * 0.42, carry_angle, _reach)
		_arms[i].position.z = -0.19 * _reach
		_thighs[i].position.y = _torso.position.y
		_thighs[i].position.z = _torso.position.z
		# Solve two equal segments to the animated boot, leaving its sole level.
		var foot_y := 0.12 + maxf(cos(phase), 0.0) * gait * 0.12
		var foot_z := _squat * 0.10 - step * lerpf(0.25, 0.07, _squat)
		var reach := Vector2(_torso.position.y - foot_y, _torso.position.z - foot_z)
		var bend := acos(minf(1.0, reach.length() / (2.0 * LEG_SEGMENT)))
		_thighs[i].rotation.x = reach.angle() + bend
		_shins[i].rotation.x = -2.0 * bend
		_boots[i].rotation.x = bend - reach.angle()


func _pivot(base: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	base.add_child(node)
	node.position = at
	return node


func _drum(base: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 0
	mesh.height = height
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	return _part(base, at, mesh, color)


func _box(base: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(base, at, mesh, color)


func _part(base: Node3D, at: Vector3, mesh: Mesh, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_materials[color] = material
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _materials[color]
	base.add_child(piece)
	piece.position = at
	return piece
