extends Node3D
## Station 07. The four local controls and the two vessels only display the network.

const INK := Color("142c35")
const ENAMEL := Color("f5e6bf")
const PAINT := Color("216764")
const STEEL := Color("8ba3a4")
const GOLD := Color("ffb329")
const RED := Color("e8391f")
const AQUA := Color("39d9fa")
const MINT := Color("7cffcb")
const GAUGES := {"valve_n": "g_n", "valve_s": "g_s", "valve_t": "g_t", "pump_b": "g_header"}
const COLUMN := 5.4
const LEVEL_BOTTOM := 0.54
const LEVEL_SPAN := 2.08

class StationDial:
	var hand := Node3D.new()
	var wheel := Node3D.new()
	var value: Label3D
	var arrows: Label3D
	var flow := 0.0
	var phase := 0.0

var targets: Dictionary[String, InteractionTarget] = {}
var _dials: Dictionary[String, StationDial] = {}
var _water: MeshInstance3D
var _tank_text: Label3D
var _filter_text: Label3D
var _box := BoxMesh.new()
var _cylinder := CylinderMesh.new()
var _rim := TorusMesh.new()
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _batches := {}


func _ready() -> void:
	_cylinder.radial_segments = 32
	_cylinder.rings = 0
	_rim.inner_radius = 0.18
	_rim.outer_radius = 0.235
	_rim.rings = 28
	_rim.ring_segments = 8
	_control("valve_n", "СЕВЕР", -2.65)
	_control("valve_s", "ЮГ", -1.45)
	_control("valve_t", "БАК", 1.45)
	_control("pump_b", "НАСОС Б", 2.65)
	_vessel(true)
	_vessel(false)
	_draw_static()


func display_state(water: WaterNetwork) -> void:
	for id in _dials:
		var dial := _dials[id]
		var part := water.parts[id]
		var bar: float = water.parts[GAUGES[id]].pressure
		dial.hand.rotation.z = _angle(bar)
		dial.wheel.rotation.z = lerpf(dial.wheel.rotation.z, -part.setting * 0.8 * PI, 0.23)
		dial.value.text = "ОТКЛ." if part.blocked else "%d %%" % roundi(part.setting * 100)
		dial.value.modulate = MINT if part.setting > 0 and not part.blocked else GOLD
		dial.flow = part.flow
		dial.arrows.visible = absf(dial.flow) >= 0.01
		dial.arrows.text = "▲" if dial.flow > 0 else "▼"

	var tank := water.parts["tank"]
	var level := clampf(tank.volume / tank.spec.capacity, 0.0, 1.0)
	_water.visible = level > 0.001
	_water.scale.y = maxf(level, 0.001) * LEVEL_SPAN * 0.5
	_water.position.y = LEVEL_BOTTOM + _water.scale.y
	_tank_text.text = "ПЕРЕЛИВ" if tank.overflow > 0 else "%d %%" % roundi(level * 100)
	_tank_text.modulate = GOLD if tank.overflow > 0 else MINT
	var wear: float = water.parts["filter"].wear
	_filter_text.text = "ЗАСОР" if water.parts.filter.blocked else "ЗАГР.  %d %%" % roundi(wear * 100 / StationSystems.FILTER_LIMIT)
	_filter_text.modulate = GOLD if wear >= 0.09 else MINT


func _process(delta: float) -> void:
	for dial in _dials.values():
		if dial.arrows.visible:
			var speed := clampf(absf(dial.flow) * 0.28, 0.45, 3.0)
			dial.phase = wrapf(dial.phase + signf(dial.flow) * speed * delta, 0.0, 1.0)
			dial.arrows.position.y = 0.22 + 0.30 * dial.phase


func _control(id: String, caption: String, x: float) -> void:
	var origin := Vector3(x, 0, -2)
	var body := _solid(origin + Vector3.UP * 0.89, Vector3(1.02, 1.78, 0.74))
	body.position.z += 0.03
	body.name = id
	var target := InteractionTarget.new()
	body.add_child(target)
	targets[id] = target
	var dial := StationDial.new()
	_dials[id] = dial
	_block(origin + Vector3(0, 0.065, 0), Vector3(1.02, 0.13, 0.67), INK)
	_block(origin + Vector3(0, 0.145, 0), Vector3(0.94, 0.035, 0.56), GOLD)
	# Riser with a moving direction marker inside its sight glass.
	_pipe(origin + Vector3(0, 0.4, 0), 0.175, 0.55, PAINT)
	for y in [0.19, 0.58]:
		_pipe(origin + Vector3(0, y, 0), 0.216, 0.06, STEEL)
	_block(origin + Vector3(0, 0.38, 0.17), Vector3(0.16, 0.46, 0.05), INK)
	dial.arrows = _label("▲", origin + Vector3(0, 0.37, 0.201), 0.128, AQUA)
	dial.arrows.hide()
	_block(origin + Vector3(0, 1.20, -0.07), Vector3(1.02, 1.14, 0.48), INK)
	_block(origin + Vector3(0, 1.20, 0.17), Vector3(0.96, 1.05, 0.025), ENAMEL)
	_block(origin + Vector3(0, 1.75, -0.05), Vector3(1.02, 0.06, 0.49), PAINT)
	_block(origin + Vector3(0.214, 1.45, 0.19), Vector3(0.49, 0.35, 0.018), INK)
	_label(caption, origin + Vector3(0.214, 1.53, 0.201), 0.092, ENAMEL)
	dial.value = _label("—", origin + Vector3(0.214, 1.38, 0.202), 0.119, MINT)
	_manometer(dial.hand, origin + Vector3(-0.25, 1.46, 0.21))
	_wheel(dial.wheel, origin + Vector3(0, 1.04, 0.31), GOLD if id == "pump_b" else RED)
	for side in [-1, 1]:
		_block(origin + Vector3(side * 0.39, 0.97, 0.19), Vector3(0.062, 0.39, 0.02), PAINT)


func _angle(bar: float) -> float:
	return deg_to_rad(126 - clampf(bar, 0, 6) * 42)


func _manometer(hand: Node3D, at: Vector3) -> void:
	_pipe(at, 0.207, 0.06, INK, Vector3.BACK)
	_pipe(at + Vector3.BACK * 0.033, 0.184, 0.013, Color("fff9e6"), Vector3.BACK)
	for i in 13:
		var turn := Basis(Vector3.BACK, _angle(i * 0.5))
		var tick := Vector3(0.009, 0.032 if i % 2 == 0 else 0.016, 0.005)
		_block(at + turn * Vector3(0, 0.157, 0.041), tick, RED if i >= 10 else INK, turn)
	_label("3", at + Vector3(0, 0.103, 0.045), 0.056, INK)
	_label("0      6", at + Vector3(0, -0.066, 0.045), 0.055, INK)
	_label("бар", at + Vector3(0, -0.115, 0.045), 0.047, INK)
	hand.position = at + Vector3.BACK * 0.054
	hand.rotation.z = _angle(0)
	add_child(hand)
	_moving(hand, _box, Vector3(0, 0.055, 0), Vector3(0.013, 0.18, 0.008), RED)
	_pipe(at + Vector3.BACK * 0.061, 0.02, 0.015, INK, Vector3.BACK)


func _wheel(wheel: Node3D, at: Vector3, color: Color) -> void:
	_pipe(at - Vector3.BACK * 0.075, 0.084, 0.15, INK, Vector3.BACK)
	wheel.position = at
	add_child(wheel)
	_moving(wheel, _rim, Vector3.ZERO, Vector3.ONE, color).rotation.x = PI / 2
	for i in 3:
		var spoke := _moving(wheel, _box, Vector3.ZERO, Vector3(0.037, 0.4, 0.029), color)
		spoke.rotation.z = i * PI / 3
	_moving(wheel, _box, Vector3(0, 0.208, 0.027), Vector3(0.04, 0.04, 0.01), INK)
	_pipe(at + Vector3.BACK * 0.023, 0.055, 0.035, STEEL, Vector3.BACK)


func _vessel(is_tank: bool) -> void:
	var base := Vector3(COLUMN if is_tank else -COLUMN, 0, -3.3)
	var finish := PAINT if is_tank else GOLD
	var vessel := _solid(base + Vector3.UP * 1.61, Vector3(1.52, 3.22, 1.62))
	if not is_tank:
		var target := InteractionTarget.new()
		vessel.add_child(target)
		targets["filter"] = target
	_pipe(base + Vector3.UP * 0.17, 0.76, 0.34, INK)
	_pipe(base + Vector3.UP * 1.76, 0.667, 2.85, INK if is_tank else finish)
	for y in [0.4, 2.73, 3.14]:
		_pipe(base + Vector3.UP * y, 0.735, 0.16, STEEL)
		_pipe(base + Vector3.UP * y, 0.74, 0.075, INK)
	_pipe(base + Vector3.UP * 2.93, 0.699, 0.31, finish)
	_label("БАК" if is_tank else "ФИЛЬТР", base + Vector3(0, 2.93, 0.71), 0.17, ENAMEL if is_tank else INK)
	_block(base + Vector3(0, 0.74, 0.72), Vector3(1.03, 0.29, 0.13), INK)
	var readout := _label("—", base + Vector3(0, 0.74, 0.79), 0.14, MINT)
	if is_tank:
		_tank_text = readout
		_water = _moving(self, _cylinder, base + Vector3.UP * LEVEL_BOTTOM, Vector3(1.36, 1, 1.36), AQUA)
		_water.hide()
		for i in 11:
			var tick := base + Vector3(0.42, LEVEL_BOTTOM + i * LEVEL_SPAN / 10.0, 0.592)
			_block(tick, Vector3(0.18 if i % 5 == 0 else 0.09, 0.028, 0.034), ENAMEL)
	else:
		_filter_text = readout
		for i in 24:
			var fin := Vector3.BACK.rotated(Vector3.UP, i * TAU / 24) * 0.671
			_pipe(base + fin + Vector3.UP * 1.64, 0.034, 2.14, Color("c4752e"))
		for y in [1.01, 2.29]:
			_pipe(base + Vector3.UP * y, 0.717, 0.08, PAINT)


func _solid(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	return body


func _label(text: String, at: Vector3, height: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.position = at
	label.font_size = 64
	label.pixel_size = height / label.font_size
	label.outline_size = 0
	label.double_sided = false
	add_child(label)
	return label


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.55
		_materials[color] = material
	return _materials[color]


func _moving(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = size
	part.material_override = _material(color)
	parent.add_child(part)
	return part


func _block(at: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	_batch(_box, Transform3D(turn.scaled_local(size), at), color)


func _pipe(at: Vector3, radius: float, height: float, color: Color, axis := Vector3.UP) -> void:
	var turn := Basis(Quaternion(Vector3.UP, axis))
	var size := Vector3(radius * 2, height * 0.5, radius * 2)
	_batch(_cylinder, Transform3D(turn.scaled_local(size), at), color)


func _batch(mesh: Mesh, pose: Transform3D, color: Color) -> void:
	var groups: Dictionary = _batches.get_or_add(mesh, {})
	var transforms: Array = groups.get_or_add(color, [])
	transforms.append(pose)


func _draw_static() -> void:
	for mesh in _batches:
		for color in _batches[mesh]:
			var transforms: Array = _batches[mesh][color]
			var batch := MultiMesh.new()
			batch.mesh = mesh
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.instance_count = transforms.size()
			for i in transforms.size():
				batch.set_instance_transform(i, transforms[i])
			var model := MultiMeshInstance3D.new()
			model.multimesh = batch
			model.material_override = _material(color)
			add_child(model)
	_batches.clear()
