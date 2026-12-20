extends Node3D
## Pump fascia. Local +Z faces the operator. All dimensions in metres.

const INK := Color("#152b34")
const PETROL := Color("#226866")
const ENAMEL := Color("#e6dfbe")
const STEEL := Color("#8ca5a3")
const RED := Color("#f43621")
const AMBER := Color("#ffb22d")
const DIAL := Vector3(0, 1.897, 0.214)

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _wheel := Node3D.new()
var _needle := Node3D.new()
var _lamp := StandardMaterial3D.new()
var _status: Label3D
var _blocked := false
var _setting := 0.0
var _turn: Tween


func _ready() -> void:
	_build_housing()
	_build_gauge()
	_build_wheel()
	_build_indicator()
	_set_lamp(false)
	display_state(0.0, 0.0)


func display_state(setting: float, pressure: float, blocked := false) -> void:
	_needle.rotation.z = _dial_angle(clampf(pressure, 0.0, 6.0))
	if setting == _setting and _blocked == blocked:
		return
	_setting = setting
	_blocked = blocked
	_set_lamp(setting > 0 and not blocked)
	if _turn and _turn.is_valid():
		_turn.kill()
	_turn = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn.tween_property(_wheel, "rotation:z", -PI * 0.75 * setting, 0.28)


func _set_lamp(on: bool) -> void:
	_lamp.albedo_color = Color("#58ffbb") if on else AMBER
	_lamp.emission = _lamp.albedo_color
	_lamp.emission_energy_multiplier = 0.65 if on else 0.25
	_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_status.text = "ОТКЛ." if _blocked else "%d %%" % roundi(_setting * 100)


func _build_housing() -> void:
	_box(self, Vector3(0, 0.06, 0), Vector3(1.7, 0.12, 0.8), INK)
	_box(self, Vector3(0, 0.15, -0.06), Vector3(1.58, 0.06, 0.66), AMBER)
	_box(self, Vector3(0, 0.51, -0.09), Vector3(1.38, 0.66, 0.54), PETROL)
	for i in 5:
		_box(self, Vector3(0, 0.34 + 0.075 * i, 0.18), Vector3(0.90, 0.036, 0.022), INK)
	_box(self, Vector3(0, 1.48, -0.12), Vector3(1.62, 1.40, 0.54), INK)
	_box(self, Vector3(0, 1.5, 0.148), Vector3(1.54, 1.28, 0.04), ENAMEL)
	_box(self, Vector3(0, 2.165, -0.088), Vector3(1.7, 0.07, 0.62), PETROL)
	for side in [-1, 1]:
		_box(self, Vector3(side * 0.807, 1.48, -0.12), Vector3(0.056, 1.35, 0.48), PETROL)
		for y in [0.92, 2.07]:
			_disc(self, Vector3(side * 0.71, y, 0.171), 0.023, 0.018, STEEL, 6)
		# Vertical safety paint at the edges of the wheel's operating area.
		_box(self, Vector3(side * 0.563, 1.29, 0.171), Vector3(0.118, 0.49, 0.01), AMBER)
		for i in 4:
			var stripe := _box(self, Vector3(side * 0.563, 1.115 + i * 0.115, 0.179),
				Vector3(0.135, 0.055, 0.008), INK)
			stripe.rotation.z = side * PI / 6
	_label("НАСОС", Vector3(-0.49, 2.0, 0.175), 0.112, INK)
	_label("А", Vector3(-0.49, 1.793, 0.175), 0.282, INK)


func _dial_angle(bar: float) -> float:
	# Clockwise sweep, starting at lower left.
	return deg_to_rad(126.0 - bar * 42.0)


func _build_gauge() -> void:
	_disc(self, DIAL + Vector3(0, 0, -0.033), 0.248, 0.06, INK)
	_disc(self, DIAL, 0.224, 0.019, Color("#fff9df"))
	for i in 25:
		var angle := _dial_angle(i * 0.25)
		var radial := Vector3(-sin(angle), cos(angle), 0)
		var major := i % 4 == 0
		var mark := _box(self, DIAL + radial * 0.19 + Vector3.BACK * 0.012,
			Vector3(0.009 if major else 0.004, 0.032 if major else 0.015, 0.004),
			RED if i >= 20 else INK)
		mark.rotation.z = angle
		if major:
			_label(str(roundi(i * 0.25)), DIAL + radial * 0.143 + Vector3.BACK * 0.012, 0.05, INK)
	_label("бар", DIAL + Vector3(0, -0.116, 0.012), 0.053, INK)
	_needle.position = DIAL + Vector3.BACK * 0.024
	add_child(_needle)
	_box(_needle, Vector3(0, 0.062, 0), Vector3(0.014, 0.216, 0.01), RED)
	_disc(_needle, Vector3.ZERO, 0.026, 0.018, INK)


func _build_wheel() -> void:
	_wheel.position = Vector3(0, 1.30, 0.32)
	add_child(_wheel)
	_disc(self, Vector3(0, 1.30, 0.192), 0.142, 0.055, INK)
	_disc(self, Vector3(0, 1.30, 0.26), 0.065, 0.111, STEEL)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.258
	rim.outer_radius = 0.342
	rim.rings = 36
	rim.ring_segments = 10
	_mount(_wheel, rim, Vector3.ZERO, RED).rotation.x = PI / 2
	for i in 3:
		var spoke := _box(_wheel, Vector3.ZERO, Vector3(0.046, 0.6, 0.035), RED)
		spoke.rotation.z = i * PI / 3
	_disc(_wheel, Vector3.ZERO, 0.094, 0.083, RED)
	_disc(_wheel, Vector3.BACK * 0.048, 0.043, 0.03, STEEL, 6)
	_disc(_wheel, Vector3(0, 0.299, 0.044), 0.032, 0.018, ENAMEL)


func _build_indicator() -> void:
	_disc(self, Vector3(0.49, 1.942, 0.18), 0.114, 0.05, INK)
	var lens := _disc(self, Vector3(0.49, 1.942, 0.212), 0.086, 0.047, AMBER)
	_lamp.emission_enabled = true
	lens.material_override = _lamp
	_status = _label("", Vector3(0.49, 1.735, 0.175), 0.125, INK)


func _label(caption: String, at: Vector3, height: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.modulate = color
	label.font_size = 64
	label.pixel_size = height / label.font_size
	label.outline_size = 0
	label.position = at
	add_child(label)
	return label


func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mount(parent, box, at, color)


func _disc(parent: Node3D, at: Vector3, radius: float, depth: float, color: Color,
		segments: int = 36) -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = depth
	disc.radial_segments = segments
	var piece := _mount(parent, disc, at, color)
	piece.rotation.x = PI / 2
	return piece


func _mount(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.46
		_materials[color] = material
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _materials[color]
	piece.position = at
	parent.add_child(piece)
	return piece
