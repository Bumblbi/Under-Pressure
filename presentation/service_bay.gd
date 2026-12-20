class_name ServiceBay
extends Node3D
## Local +Z faces the operator. All switches have distinct ray colliders.
const Art = preload("res://presentation/workshop_art.gd")
const STOCK := ["wrench", "driver", "clamp", "fuse", "fuse", "pipe", "pipe", "drain", "lamp"]
const NAMES := {"wrench": "Ключ", "driver": "Отвёртка", "clamp": "Хомут", "pipe": "Труба",
	"fuse": "Вставка", "drain": "Дренаж", "lamp": "Фонарь"}
const KEYS := ["source", "reset", "motors", "rear", "front", "stop"]
const TITLES := ["Ввод", "Автомат", "Приводы", "Зал", "Вход", "Стоп"]
var targets: Dictionary[String, InteractionTarget] = {}
var handles: Array[Node3D] = []
var status: Array[Label3D] = []
var shutter_tag: Label3D
var shutter: StaticBody3D
var door: StaticBody3D
var panel: Node3D
var sleeve: MeshInstance3D
var section_shape: CollisionShape3D
var band: MeshInstance3D
var cartridge: MeshInstance3D
var fault: MeshInstance3D
var pipe_tag: Label3D
var fuse_tag: Label3D


func _body(at: Vector3, size: Vector3, color: Color, key := "") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	Art.collide(body, size)
	if color.a > 0:
		Art.box(body, Vector3.ZERO, size, color)
	if not key.is_empty():
		var target := InteractionTarget.new()
		target.key = key
		body.add_child(target)
		targets[key] = target
	return body


func _ready() -> void:
	for x in [-4.25, 0.6, 4.5]:
		var light := OmniLight3D.new()
		light.omni_range = 4.6
		light.light_energy = 1.45
		light.position = Vector3(x, 2.85, 1.8)
		add_child(light)
	_bench()
	_board()
	_pipeline()
	_gate()


func _bench() -> void:
	_body(Vector3(-3.78, 0.455, 0.32), Vector3(6.32, 0.91, 1.0), Art.TEAL)
	_body(Vector3(-3.78, 1.62, -0.15), Vector3(6.32, 1.44, 0.12), Art.DARK)
	Art.box(self, Vector3(-3.78, 0.947, 0.32), Vector3(6.34, 0.07, 1.04), Color("254554"))
	_body(Vector3(-3.78, 0.948, 0.32), Vector3(6.32, 0.076, 1.0), Color.TRANSPARENT)
	Art.label(self, Vector3(-3.78, 2.084, -0.08), "01     /     И Н С Т Р У М Е Н Т Ы", 0.21, Art.GOLD)
	Art.label(self, Vector3(-3.78, 1.71, -0.08), "E   взять     •     Q   положить     •     ПКМ   бросить     •     F   питание", 0.112)
	for i in STOCK.size():
		var x := stock_x(i)
		Art.box(self, Vector3(x, 0.46, 0.83), Vector3(0.65, 0.79, 0.045), Art.DARK)
		Art.box(self, Vector3(x, 0.61, 0.86), Vector3(0.23, 0.05, 0.03), Art.STEEL)
		Art.label(self, Vector3(x, 1.49, -0.075), NAMES[STOCK[i]], 0.1)
		Art.box(self, Vector3(x, 1.39, -0.08), Vector3(0.52, 0.028, 0.02), Art.GOLD)


func stock_x(i: int) -> float:
	# Slot order is visual only. Keep the network item IDs stable.
	const POSITIONS := [0, 4, 1, 5, 6, 2, 3, 7, 8]
	return -6.54 + 0.69 * POSITIONS[i]


func _board() -> void:
	_body(Vector3(0.68, 1.18, 0), Vector3(2.36, 2.36, 0.4), Art.DARK)
	Art.label(self, Vector3(0.68, 2.18, 0.21), "02    /    ЭЛЕКТРОЩИТ", 0.14, Art.GOLD)
	for i in 6:
		var at := Vector3(-0.04 + (i % 3) * 0.72, 1.76 if i < 3 else 1.24, 0.31)
		var control := _body(at, Vector3(0.655, 0.48, 0.22), Art.TEAL, KEYS[i])
		Art.label(control, Vector3(0, 0.164, 0.116), TITLES[i], 0.084)
		var lever := Node3D.new()
		control.add_child(lever)
		lever.position = Vector3(-0.15, -0.043, 0.12)
		handles.append(lever)
		if i in [0, 2, 3, 4]:
			Art.box(lever, Vector3(0, 0, 0.073), Vector3(0.046, 0.046, 0.15), Art.STEEL)
			Art.box(lever, Vector3(0, 0, 0.16), Vector3(0.17, 0.065, 0.076), Art.GOLD)
		else:
			var button := Art.box(lever, Vector3(0, 0, 0.05), Vector3(0.19, 0.12, 0.19),
				Art.RED if i == 5 else Art.MINT, true)
			button.rotation.x = PI / 2
		status.append(Art.label(control, Vector3(0.126, -0.045, 0.123), "—", 0.066))
	var socket := _body(Vector3(0.68, 0.71, 0.32), Vector3(1.95, 0.44, 0.24), Art.STEEL, "fuse")
	cartridge = Art.box(socket, Vector3(-0.61, 0, 0.145), Vector3(0.37, 0.112, 0.07), Art.WHITE)
	panel = Node3D.new()
	socket.add_child(panel)
	Art.box(panel, Vector3(-0.61, 0, 0.19), Vector3(0.55, 0.31, 0.045), Art.DARK)
	Art.label(panel, Vector3(-0.61, 0, 0.219), "⊕  F1", 0.116, Art.GOLD)
	fuse_tag = Art.label(socket, Vector3(0.26, 0, 0.13), "", 0.088, Art.DARK)
	shutter = _body(Vector3(0.68, 1.225, 0.7), Vector3(2.35, 1.61, 0.095), Art.TEAL, "cabinet")
	for j in 10:
		Art.box(shutter, Vector3(0, 0.71 - j * 0.155, 0.051), Vector3(2.31, 0.018, 0.012), Art.DARK)
	Art.box(shutter, Vector3(0, 0, 0.064), Vector3(1.78, 0.38, 0.038), Art.DARK)
	shutter_tag = Art.label(shutter, Vector3(0, 0, 0.089), "E    /    ОТКРЫТЬ", 0.156, Art.GOLD)
	Art.box(shutter, Vector3(0, -0.63, 0.091), Vector3(0.63, 0.068, 0.13), Art.STEEL)


func _pipeline() -> void:
	var mount := _body(Vector3(2.99, 1.15, 0.08), Vector3(2.02, 2.3, 0.58), Art.DARK, "section")
	Art.label(mount, Vector3(0, 0.91, 0.3), "03   /   МАГИСТРАЛЬ", 0.14, Art.GOLD)
	Art.label(mount, Vector3(0, -0.68, 0.3), "СНЯТИЕ   •   КЛЮЧ", 0.107)
	pipe_tag = Art.label(mount, Vector3(0, 0.58, 0.3), "", 0.13)
	for side in [-1, 1]:
		var pipe := Node3D.new()
		mount.add_child(pipe)
		pipe.position = Vector3(0.71 * side, 0.04, 0.495)
		Solid.cylinder(mount, pipe.position, 0.17, 0.54, Vector3.RIGHT)
		Solid.cylinder(mount, pipe.position - Vector3.RIGHT * 0.22 * side, 0.23, 0.085, Vector3.RIGHT)
		Art.horizontal(pipe, 0, 0.54, 0.34, Art.TEAL)
		Art.horizontal(pipe, -0.22 * side, 0.085, 0.46, Art.STEEL)
	sleeve = Art.box(mount, Vector3(0, 0.04, 0.495), Vector3(0.31, 0.91, 0.31), Art.TEAL, true)
	sleeve.rotation.z = PI / 2
	section_shape = Solid.cylinder(mount, sleeve.position, 0.155, 0.91, Vector3.RIGHT)
	band = Art.box(mount, Vector3(0, 0.04, 0.495), Vector3(0.38, 0.26, 0.38), Art.GOLD, true)
	band.rotation.z = PI / 2
	fault = Art.box(mount, Vector3(0, 0.04, 0.65), Vector3(0.081, 0.32, 0.04), Art.RED)
	fault.rotation.z = 0.3


func _gate() -> void:
	for x in [4.52, 7.3]:
		_body(Vector3(x, 1.35, 1.25), Vector3(1.0 if x < 5 else 1.4, 2.7, 0.23), Art.TEAL)
	_body(Vector3(5.81, 2.55, 1.25), Vector3(1.62, 0.3, 0.3), Art.DARK)
	Art.label(self, Vector3(5.81, 2.55, 1.42), "04   /   СЛУЖЕБНАЯ", 0.116)
	door = _body(Vector3(5.81, 1.19, 1.48), Vector3(1.58, 2.38, 0.16), Color.TRANSPARENT, "door")
	Art.module(door, "door")
	Solid.box(door, Vector3(-0.56, -0.1, 0), Vector3(0.085, 0.45, 0.36))


func display(s: StationSystems, open: bool, gate: bool, cover: bool, fuse_present: bool,
		pressed: int, delta: float) -> void:
	shutter_tag.text = "E    /    ЗАКРЫТЬ" if open else "E    /    ОТКРЫТЬ"
	shutter.position.y = move_toward(shutter.position.y, 2.94 if open else 1.225, delta * 4.8)
	door.position.x = move_toward(door.position.x, 7.35 if gate else 5.81, delta * 3.2)
	panel.visible = not cover
	cartridge.visible = fuse_present
	fuse_tag.text = "F1   /   " + ("ИСПРАВЕН" if s.fuse_ok else ("СГОРЕЛ" if fuse_present else "ПУСТО"))
	band.visible = s.clamped
	sleeve.visible = s.pipe_fitted
	section_shape.disabled = not s.pipe_fitted
	fault.visible = s.pipe_fitted and s.crack > 0 and not s.clamped
	pipe_tag.text = "НЕТ СЕКЦИИ" if not s.pipe_fitted else ("ХОМУТ" if s.clamped else ["В НОРМЕ", "ТЕЧЬ", "РАЗРЫВ"][s.crack])
	pipe_tag.modulate = Art.MINT if s.pipe_fitted and not s.crack else Art.GOLD
	var g := s.grid
	var on := [g.source == 1, not g.tripped[g.source], g.motors, g.drains[0], g.drains[1], false]
	for i in 6:
		var lever := handles[i]
		if i in [1, 5]:
			lever.position.z = move_toward(lever.position.z, 0.059 if pressed == i + 1 else 0.12, delta * 1.6)
		else:
			lever.rotation.x = move_toward(lever.rotation.x, -0.78 if on[i] else 0.78, delta * 8)
		status[i].text = "ВКЛ" if on[i] else "ОТКЛ"
		if i == 0:
			status[i].text = "РЕЗ." if on[i] else "СЕТЬ"
		if i == 5:
			status[i].text = "А + Б"
		status[i].modulate = Art.MINT if on[i] else Art.WHITE
