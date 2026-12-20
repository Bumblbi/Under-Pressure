class_name WorkshopArt
extends RefCounted

const DARK := Color("152f39")
const TEAL := Color("147879")
const WHITE := Color("fff3cf")
const STEEL := Color("9bb2b4")
const ORANGE := Color("ff7429")
const GOLD := Color("ffba25")
const RED := Color("ee4123")
const MINT := Color("46ffd0")


static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color, round_part := false) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	if round_part:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 20
		cylinder.rings = 1
		model.mesh = cylinder
		size.y *= 0.5
	else:
		model.mesh = BoxMesh.new()
	model.scale = size
	model.position = at
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.63
	model.material_override = mat
	parent.add_child(model)
	return model


static func label(parent: Node3D, at: Vector3, caption: String, height := 0.09, tint := WHITE) -> Label3D:
	var tag := Label3D.new()
	tag.position = at
	tag.font_size = 56
	tag.pixel_size = height / 56
	tag.text = caption
	tag.modulate = tint
	tag.outline_size = 0
	tag.double_sided = false
	parent.add_child(tag)
	return tag


static func collide(parent: CollisionObject3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	parent.add_child(collider)


static func horizontal(parent: Node3D, x: float, length: float, width: float, color: Color) -> void:
	var part := box(parent, Vector3(x, 0, 0), Vector3(width, length, width), color, true)
	part.rotation.z = PI / 2


static func tool(kind: String, title: String) -> CarryBody:
	var body := CarryBody.new()
	body.kind = kind
	body.title = title
	body.mass = 0.65
	body.angular_damp = 3.0
	body.collision_layer = 4
	body.collision_mask = 7
	body.continuous_cd = true
	var target := InteractionTarget.new()
	target.name = "Target"
	body.add_child(target)
	var size := Vector3(0.47, 0.1, 0.17)
	match kind:
		"wrench":
			box(body, Vector3.ZERO, Vector3(0.42, 0.055, 0.075), STEEL)
			box(body, Vector3(0.08, 0, 0), Vector3(0.25, 0.07, 0.09), ORANGE)
			for side in [-1, 1]:
				box(body, Vector3(-0.174, 0, side * 0.064), Vector3(0.135, 0.065, 0.05), STEEL)
			box(body, Vector3(-0.125, 0, 0), Vector3(0.052, 0.07, 0.14), STEEL)
		"driver":
			horizontal(body, -0.07, 0.31, 0.033, STEEL)
			horizontal(body, 0.105, 0.23, 0.093, GOLD)
			for x in [0.02, 0.18]:
				horizontal(body, x, 0.045, 0.102, DARK)
			box(body, Vector3(-0.215, 0, 0), Vector3(0.05, 0.012, 0.05), STEEL)
		"pipe":
			size = Vector3(0.53, 0.24, 0.24)
			body.mass = 2.4
			horizontal(body, 0, 0.49, 0.18, TEAL)
			for x in [-0.225, 0.225]:
				horizontal(body, x, 0.055, 0.24, STEEL)
				horizontal(body, x * 1.12, 0.02, 0.148, DARK)
		"fuse":
			size = Vector3(0.3, 0.12, 0.125)
			horizontal(body, 0, 0.22, 0.093, WHITE)
			horizontal(body, 0, 0.036, 0.1, RED)
			for x in [-0.11, 0.11]:
				horizontal(body, x, 0.07, 0.123, GOLD)
		"clamp":
			size = Vector3(0.3, 0.24, 0.17)
			var rim := TorusMesh.new()
			rim.inner_radius = 0.081
			rim.outer_radius = 0.12
			var ring := box(body, Vector3.ZERO, Vector3.ONE, GOLD)
			ring.mesh = rim
			ring.rotation.x = PI / 2
			box(body, Vector3(0.1, 0, 0), Vector3(0.086, 0.06, 0.12), STEEL)
			box(body, Vector3(0.11, 0, 0), Vector3(0.04, 0.13, 0.04), DARK, true)
		"drain":
			size = Vector3(0.38, 0.46, 0.34)
			body.mass = 2.1
			box(body, Vector3(0, -0.043, 0), Vector3(0.29, 0.32, 0.29), GOLD, true)
			for y in [-0.19, -0.125, 0.094]:
				box(body, Vector3(0, y, 0), Vector3(0.32, 0.055, 0.32), DARK, true)
			for x in [-0.095, 0.095]:
				box(body, Vector3(x, 0.16, 0), Vector3(0.04, 0.14, 0.06), DARK)
			box(body, Vector3(0, 0.22, 0), Vector3(0.23, 0.04, 0.06), DARK)
			horizontal(body, 0.14, 0.15, 0.088, STEEL)
		"lamp":
			size = Vector3(0.43, 0.17, 0.17)
			horizontal(body, 0, 0.39, 0.103, DARK)
			horizontal(body, 0.02, 0.19, 0.113, ORANGE)
			horizontal(body, -0.145, 0.115, 0.168, DARK)
			horizontal(body, -0.205, 0.02, 0.13, WHITE)
	collide(body, size)
	var mark := box(body, Vector3(0, size.y * 0.5, 0), Vector3(0.09, 0.024, 0.11), RED)
	mark.name = "Fault"
	mark.hide()
	return body


static func gloves(camera: Camera3D) -> Node3D:
	var pair := Node3D.new()
	camera.add_child(pair)
	for side in [-1, 1]:
		var hand := Node3D.new()
		pair.add_child(hand)
		hand.position = Vector3(side * 0.27, -0.248, -0.408)
		hand.rotation = Vector3(0.35, side * 0.48, side * 0.26)
		hand.scale = Vector3.ONE * 0.78
		box(hand, Vector3(0, 0, 0.11), Vector3(0.114, 0.107, 0.226), ORANGE)
		box(hand, Vector3(0, 0, 0.055), Vector3(0.118, 0.11, 0.029), WHITE)
		box(hand, Vector3.ZERO, Vector3(0.11, 0.102, 0.058), DARK)
		box(hand, Vector3(0, 0, -0.061), Vector3(0.109, 0.083, 0.102), Color("304851"))
		for i in 4:
			box(hand, Vector3(0.026 * (i - 1.5), 0.006, -0.122), Vector3(0.024, 0.064, 0.053), DARK)
		box(hand, Vector3(-side * 0.055, 0.03, -0.073), Vector3(0.036, 0.043, 0.067), DARK).rotation.y = -side * 0.47
	return pair
