extends StaticBody3D
## Station 07. The upper landing is 7.2 m above the original sump datum.
const Art = preload("res://presentation/workshop_art.gd")
const DECK := 7.2
const TURN := PI / 2
var rotors: Array[Node3D] = []
var signal_light := StandardMaterial3D.new()
var screens: Array[Label3D] = []
var readout: Label3D
var power: Label3D


func _solid(at: Vector3, size: Vector3, pitch := 0.0) -> void:
	Solid.box(self, at, size, Vector3(pitch, 0, 0))


func _block(at: Vector3, size: Vector3, tint: Color) -> void:
	Art.box(self, at, size, tint)
	_solid(at, size)


func _sign(at: Vector3, caption: String, yaw := 0.0, width := 3.8) -> void:
	var panel := Node3D.new()
	add_child(panel)
	panel.position = at
	panel.rotation.y = yaw
	Art.box(panel, Vector3.ZERO, Vector3(width, 0.52, 0.08), Art.DARK)
	Art.box(panel, Vector3(-width/2 + 0.06, 0, 0.05), Vector3(0.1, 0.51, 0.04), Art.GOLD)
	Art.label(panel, Vector3(0, 0, 0.05), caption, 0.204, Color("fff3cf"))


func _light(at: Vector3, ceiling: float) -> void:
	# Two tension cables from the fixture casing to ceiling anchors.
	var length := ceiling - at.y
	for dx in [-0.76, 0.76]:
		var base: Vector3 = at + Vector3.RIGHT * dx
		Art.box(self, base + Vector3.UP * length/2, Vector3(0.034, length, 0.034), Art.STEEL, true)
		Art.box(self, base + Vector3.UP * (length-0.035), Vector3(0.16, 0.08, 0.16), Art.STEEL)
		Art.box(self, base + Vector3.UP * 0.09, Vector3(0.105, 0.065, 0.105), Art.GOLD)
	Art.module(self, "fixture", at)
	var light := OmniLight3D.new()
	add_child(light)
	light.position = at - Vector3.UP * 0.3
	light.omni_range = 7
	light.light_energy = 1.65
	light.light_color = Color("ffe6bb")


func _alarm(at: Vector3) -> void:
	Art.box(self, at, Vector3(0.27, 0.12, 0.27), Art.DARK, true)
	var lens := Art.box(self, at + Vector3.UP * 0.16, Vector3(0.2, 0.24, 0.2), Art.RED, true)
	lens.material_override = signal_light


func _ready() -> void:
	signal_light.emission_enabled = true
	signal_light.emission_energy_multiplier = 1.6
	for side in [-1, 1]:
		var x: float = side * 3.1
		Art.module(self, "pump", Vector3(x, 0, -4.7))
		rotors.append(Art.module(self, "rotor", Vector3(x, 1.36, -3.49)))
		Art.module(self, "elbow", Vector3(x, 3.5, -4.7), PI if side < 0 else 0.0).scale = Vector3(1.07, 1.07, 1.82)
		_alarm(Vector3(x + side * 0.67, 2.13, -4.22))
		_sign(Vector3(5.85 * side, 3.66, -3.31), "ФИЛЬТРАЦИЯ" if side < 0 else "РЕЗЕРВУАРЫ", 0, 2.99)
		_sign(Vector3(7.91 * side, 2.72, 4.5), "01    /    НАВЕРХ", -side * TURN, 2.9)
		_stair(side)
	_sign(Vector3(0, 5.37, -4.65), "−01    /    НАСОСНЫЙ ЗАЛ")
	_sign(Vector3(0, 3.56, 7.6), "−01    /    МАСТЕРСКАЯ", PI)
	_sign(Vector3(-7.93, 2.2, -2.0), "ДРЕНАЖ   /   01", TURN, 2.6)
	for s in [-1, 1]:
		_light(Vector3(3.2*s, 4.65, -0.5), 7.0)
		for pos in [Vector3(5.85*s, 3.66, -3.31), Vector3(1.48*s, 5.37, -4.65), Vector3(1.48*s, 3.56, 7.6)]:
			var h: float = 6.99 - pos.y
			Art.box(self, pos + Vector3.UP*h/2, Vector3(0.048, h, 0.048), Art.DARK)
	_upper()


func _stair(side: int) -> void:
	var x := side * 9.8
	Art.module(self, "stairs", Vector3(x, 0, 3.5))
	var slope := atan(0.72)
	_solid(Vector3(x, 3.6, -1.5) - Vector3.UP.rotated(Vector3.RIGHT, slope) * 0.1,
		Vector3(3.1, 0.2, Vector2(10, DECK).length()), slope)
	# The walk surface stays continuous. Narrow rails leave room to carry parts.
	for offset in [-1.4, 1.4]:
		for height in [0.56, 1.06]:
			_solid(Vector3(x+offset, 3.6+height, -1.5), Vector3(0.08, 0.08, 12.32), slope)
		for step in range(0, 36, 3):
			var post := Vector3(x+offset, (step+1)*0.2+0.465, 3.5-(step+0.5)*10/36)
			_solid(post, Vector3(0.072, 1, 0.072))
	_block(Vector3(x, -0.1, 4.75), Vector3(3.24, 0.2, 2.5), Art.STEEL)
	_block(Vector3(side * 9.675, DECK - 0.11, -7.75), Vector3(3.35, 0.22, 2.5), Art.STEEL)
	_block(Vector3(side * 11.46, 5.6, -1.5), Vector3(0.22, 11.2, 15.4), Art.TEAL)
	_block(Vector3(x, 5.6, 6.105), Vector3(3.35, 11.2, 0.24), Art.DARK)
	_block(Vector3(x, 5.6, -9.12), Vector3(3.35, 11.2, 0.24), Art.DARK)
	_block(Vector3(x, 11.3, -1.5), Vector3(3.4, 0.2, 15.4), Art.DARK)
	_solid(Vector3(8.13 * side, 9.1, -0.25), Vector3(0.26, 4.2, 12.5))
	Art.box(self, Vector3(side*8.15, 7.1, -0.25), Vector3(0.3, 0.2, 12.5), Art.DARK)
	# Continue the office wall finish on the room side of the stair shaft.
	for i in 8:
		Art.module(self, "wall", Vector3(side*8.1, DECK, -5.53125+i*1.9375), TURN).scale.x = 0.96875
	Art.box(self, Vector3(side*8.21, 9.2, 1.25), Vector3(0.15, 4, 15.5), Art.TEAL)
	Art.box(self, Vector3(side*8.15, 1.5, 2.98), Vector3(0.4, 3, 0.075), Art.DARK)
	# One continuous finish over the hall plaster, lintel and upper partition.
	Art.box(self, Vector3(side*8.32, 7.1, -0.25), Vector3(0.06, 8.2, 12.5), Art.TEAL)
	Art.box(self, Vector3(side*8.32, 1.5, -1.75), Vector3(0.06, 3, 9.5), Art.TEAL)
	_sign(Vector3(x, 9.1, -8.955), "01    /    СТАНЦИЯ", 0, 2.9)
	for z in [-6, -2, 2]:
		_light(Vector3(x, 10.6 - (z + 6) * 0.72, z), 11.2)
	Art.box(self, Vector3(side*11.31, 4.56, -1.5), Vector3(0.12, 0.15, 12.32), Art.GOLD).rotation.x = slope


func _upper() -> void:
	_solid(Vector3(0, 11.3, 0), Vector3(16, 0.2, 18))
	for x in range(-7, 8, 2):
		for z in range(-8, 9, 2):
			Art.module(self, "floor", Vector3(x, DECK, z))
			Art.module(self, "ceiling", Vector3(x, 11.2, z))
		for s in [-1, 1]:
			Art.module(self, "wall", Vector3(x, DECK, s * 9.1))
		if abs(x) != 5 and abs(x) != 3:
			Art.module(self, "wall", Vector3(x, DECK, 0))
			_solid(Vector3(x, 9.2, 0), Vector3(2, 4, 0.24))
		for s in [-1, 1]:
			Art.module(self, "straight", Vector3(x, 10.63, s * 1.24))
	for side in [-1, 1]:
		Solid.cylinder(self, Vector3(0, 10.63, side*1.24), 0.19, 16, Vector3.RIGHT)
		Solid.cylinder(self, Vector3(side*7.66, 10.39, 4), 0.19, 6, Vector3.BACK)
		for z in [2, 4, 6]:
			Solid.cylinder(self, Vector3(side*7.66, 10.74, z), 0.19, 0.7)
	for z in range(-8, 9, 2):
		if abs(z) != 4 and abs(z) != 6:
			Art.module(self, "wall", Vector3(0, DECK, z), TURN)
			_solid(Vector3(0, 9.2, z), Vector3(0.24, 4, 2))
	for s in [-1, 1]:
		_solid(Vector3(8.13*s, 9.2, 7.5), Vector3(0.26, 4, 3))
		_solid(Vector3(0, 9.2, 9.1*s), Vector3(16, 4, 0.2))
		_block(Vector3(4*s, 10.6, 0), Vector3(4, 1.2, 0.22), Art.TEAL)
		_block(Vector3(0, 10.6, 5*s), Vector3(0.22, 1.2, 4), Art.TEAL)
		_sign(Vector3(4*s, 10.39, -0.17), "03   /   СКЛАД" if s < 0 else "04   /   РАЗДЕВАЛКА", PI)
		_sign(Vector3(4*s, 10.39, 0.17), "01   /   ДИСПЕТЧЕРСКАЯ" if s < 0 else "02   /   ЭЛЕКТРОЩИТОВАЯ")
		_block(Vector3(s*8.1, 10.6, -7.75), Vector3(0.2, 1.2, 2.5), Art.TEAL)
		_sign(Vector3(s*7.95, 10.38, -7.74), "−01   /   ВНИЗ", -s*TURN, 2.38)
		_sign(Vector3(s*0.2, 10.38, -5), "02   /   ЭЛЕКТРОЩИТОВАЯ" if s < 0 else "01   /   ДИСПЕТЧЕРСКАЯ", s*TURN)
		_sign(Vector3(s*0.2, 10.38, 5), "04   /   РАЗДЕВАЛКА" if s < 0 else "03   /   СКЛАД", s*TURN)
		for z in [-5.2, 4.8]:
			_light(Vector3(s*4, 10.89, z), 11.2)
			_alarm(Vector3(s*1.65, 9.6, signf(z)*0.31))
		for z in [2, 4, 6]:
			Art.module(self, "tee", Vector3(s*7.66, 10.39, z), TURN).scale.x = 1.25
		if s < 0:
			Art.module(self, "skylight", Vector3(-4, 10.49, -8.959)).scale.y = 0.59
		else:
			Art.module(self, "vent", Vector3(6.89, 10.02, -8.95))
		Art.module(self, "vent", Vector3(s*6.4, 10.02, 8.95), PI)
		Art.module(self, "badge", Vector3(s*7.94, 8.94, 2.22), -TURN*s)
		Art.module(self, "badge", Vector3(s*0.16, 8.93, -1.61), TURN*s)
		Art.module(self, "badge", Vector3(s*0.16, 8.93, 1.61), TURN*s)
		for z in [-4.8, 4.8]:
			for dx in [-1.6, 1.6]:
				Art.box(self, Vector3(4*s+dx, DECK+.008, z), Vector3(.064,.012,5.6), Art.GOLD)
	_furniture()


func _control(id: String, caption: String, at: Vector3, kind: String, size: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	Art.module(body, kind)
	if kind == "desk":
		_frame(body, Vector3.ZERO, [0.17, 0.9], 0.94)
		Solid.box(body, Vector3(0, 1.28, -0.12), Vector3(1.76, 0.7, 0.42))
	else:
		Solid.box(body, Vector3(0, size.y/2, 0.02), Vector3(size.x, size.y, 0.64))
	Solid.box(body, Vector3(0, size.y+0.112, 0.195), Vector3(1.14, 0.225, 0.08))
	var target := InteractionTarget.new()
	target.key = "station_" + id
	target.prompt = caption
	body.add_child(target)
	Art.box(body, Vector3(0, size.y+0.112, 0.195), Vector3(1.14, 0.225, 0.08), Art.DARK)
	Art.label(body, Vector3(0, size.y+0.115, 0.24), caption, 0.115, Art.GOLD)
	if kind == "desk":
		for dx in [-0.42, 0.42]:
			screens.append(Art.label(body, Vector3(dx, 1.3, 0.14), "", 0.099, Art.MINT))


func _frame(body: StaticBody3D, base: Vector3, shelves: Array, height: float, scale_y := 1.0, turned := false) -> void:
	var basis := Basis(Vector3.UP, TURN if turned else 0.0)
	var span := Vector3(0.82, 0.08*scale_y, 2) if turned else Vector3(2, 0.08*scale_y, 0.82)
	for y in shelves:
		Solid.box(body, base + Vector3.UP * y * scale_y, span)
	for x in [-0.94, 0.94]:
		for z in [-0.35, 0.35]:
			var center := base + basis * Vector3(x, height*scale_y/2, z)
			Solid.box(body, center, Vector3(0.088, height*scale_y, 0.088))


func _furniture() -> void:
	for i in 3:
		var x := -6.1 + i * 2.1
		_control(["rear", "stop", "front"][i], ["Дренаж зала", "Стоп А + Б", "Дренаж входа"][i],
			Vector3(x, DECK, -8.45), "desk", Vector3(2, 1.63, 0.8))
		_control(["source", "reset", "motors"][i], ["Ввод", "Автомат", "Приводы"][i],
			Vector3(2.1 + i * 1.44, DECK, -8.45), "switchboard", Vector3(1.16, 2.2, 0.7))
	for at in [Vector3(-4, 9.62, -8.04), Vector3(3.54, 10.03, -8.04)]:
		_block(at - Vector3.BACK*0.06, Vector3(4.2, .54, .1), Art.DARK)
		for dx in [-1.57,1.57]:
			Art.box(self, Vector3(at.x+dx,(11.2+at.y)/2,at.z-.06),Vector3(.06,11.2-at.y,.06),Art.STEEL)
	readout = Art.label(self, Vector3(-4, 9.62, -8.04), "", 0.21, Art.MINT)
	power = Art.label(self, Vector3(3.54, 10.03, -8.04), "", 0.18, Art.MINT)
	for x in [-6.6, -4.5, -2.4]:
		Art.module(self, "rack", Vector3(x, DECK, 8.32), PI)
		_frame(self, Vector3(x, DECK, 8.32), [0.14, 0.86, 1.58, 2.32], 2.4)
		for j in 3:
			for dx in [-0.44, 0.44]:
				var foot := Vector3(x+dx, DECK+0.18+j*0.72, 8.32)
				Art.module(self, "crate" if j != 1 else "drum", foot, PI).scale.y = 0.75
				if j == 1:
					Solid.cylinder(self, foot + Vector3.UP*0.315, 0.33, 0.63)
				else:
					_solid(foot + Vector3.UP*0.19, Vector3(0.75, 0.38, 0.61))
	for i in 5:
		Art.module(self, "locker", Vector3(1.65+i*1.24, DECK, 8.47), PI)
		_solid(Vector3(1.65+i*1.24, 8.3, 8.45), Vector3(1.16, 2.2, 0.64))
	for x in [3, 5.1]:
		Art.module(self, "bench", Vector3(x, DECK, 5.65)).scale.y = 0.54
		_frame(self, Vector3(x, DECK, 5.65), [0.17, 0.9], 0.94, 0.54)
	for z in [2.4, 3.46]:
		Art.module(self, "bench", Vector3(-7.36, DECK, z*2), TURN)
		_frame(self, Vector3(-7.36, DECK, z*2), [0.17, 0.9], 0.94, 1.0, true)


func display(s: StationSystems, delta: float, shift: WorkShift = null) -> void:
	for i in 2:
		if not s.pumps[i].blocked:
			rotors[i].rotation.z -= delta * s.pumps[i].setting * 5
	for i in 2:
		var j := i * 4
		screens[j].text = ("ЗАЛ" if i == 0 else "ВХОД") + "\n%.1f см" % (100*s.flood.depth(i))
		screens[j+1].text = "ОТКАЧКА\n%.2f л/с" % s.flood.outflow[i]
		screens[i+2].text = ("НАСОС А" if i == 0 else "НАСОС Б") + "\n%.1f °C" % s.temperature[i]
	var alarm: bool = s.crack > 0 or s.grid.tripped[s.grid.source] or true in s.failed or s.clogged
	signal_light.albedo_color = Art.RED if alarm else Art.MINT
	signal_light.emission = signal_light.albedo_color
	readout.text = "А  %d%%    /    Б  %d%%     •     %.2f БАР" % [100*s.pumps[0].setting, 100*s.pumps[1].setting, s.water.parts.g_header.pressure]
	if shift and shift.phase == WorkShift.Phase.RUN:
		var served := shift.district_percent()
		readout.pixel_size = 0.0027
		readout.text += "\nЗАЯВКА   •   СЕВЕР %d%%   /   ЮГ %d%%" % [served.x, served.y]
	else:
		readout.pixel_size = 0.21/56
	power.text = "%s    %.1f кВт    /    %s" % ["СЕТЬ" if s.grid.source == 0 else "РЕЗЕРВ", s.grid.load_kw, "ОТСЕЧКА" if s.grid.tripped[s.grid.source] else "В РАБОТЕ"]
