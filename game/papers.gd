extends Node3D
## The two clipboards are props in the same world as the controls. Both carry a
## full, plausible sheet. Only the lot printed on the stock distinguishes them.
const Job = preload("res://production.gd")
const POINTS := [Vector3(-18.04,1.49,8.31), Vector3(-12.52,5.99,-14.91)]
const HEADINGS := ["ПРИЁМКА", "ЛАБОРАТОРИЯ"]
const INK := Color("123338")
const CREAM := Color("fff1cb")
const BRASS := Color("ffc152")
var boards: Array[Node3D] = []
var cards: Array[Node3D] = []
var titles: Array[Label3D] = []
var rows: Array[Label3D] = []

func _box(parent:Node3D, at:Vector3, size:Vector3, color:Color, metal:=false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = .48 if metal else .0
	mat.roughness = .4 if metal else .85
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)

func _label(parent:Node3D, at:Vector3, text:String, size:int, color:Color) -> Label3D:
	var title := Label3D.new()
	title.text = text
	title.font_size = size
	title.pixel_size = .001
	title.outline_size = 0
	title.position = at
	title.modulate = color
	title.double_sided = false
	parent.add_child(title)
	return title

func _ready() -> void:
	for i in 2:
		var stand := StaticBody3D.new()
		stand.position = POINTS[i]
		stand.rotation.y = -PI*.5 if i else 0.
		add_child(stand)
		boards.append(stand)
		var hull := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(.42,1.78,.22)
		hull.shape = shape
		hull.position = Vector3(0,-.60,-.04)
		stand.add_child(hull)
		_box(stand,Vector3(0,-1.45,-.04),Vector3(.4,.08,.28),INK,true)
		_box(stand,Vector3(0,-.74,-.06),Vector3(.066,1.40,.066),Color("596769"),true)
		_box(stand,Vector3(0,-.39,-.06),Vector3(.072,.10,.072),BRASS,true)
		var panel := Node3D.new()
		stand.add_child(panel)
		panel.rotation.x = -.20
		_box(panel,Vector3(0,0,-.024),Vector3(.43,.58,.048),INK,true)
		_box(panel,Vector3(0,.27,.005),Vector3(.42,.033,.016),BRASS,true)
		_label(panel,Vector3(0,-.05,.006),"ВЫДАНО",37,BRASS)
		var card := Node3D.new()
		panel.add_child(card)
		card.rotation.z = .025 if i else -.026
		cards.append(card)
		_box(card,Vector3(0,0,.009),Vector3(.39,.50,.006),CREAM)
		_box(card,Vector3(0,.174,.013),Vector3(.35,.061,.003),INK)
		_label(card,Vector3(0,.174,.016),"РЕЦЕПТ   /   12",34,CREAM)
		titles.append(_label(card,Vector3(0,.099,.016),"",34,INK))
		_box(card,Vector3(0,.051,.014),Vector3(.342,.003,.002),INK)
		for j in 3:
			rows.append(_label(card,Vector3(.013,.012-.060*j,.016),"",39,INK))
		_label(card,Vector3(0,-.20,.016),HEADINGS[i],24,Color("a34126"))
		_box(panel,Vector3(0,.247,.023),Vector3(.153,.058,.021),Color("68665c"),true)
		_box(panel,Vector3(0,.23,.036),Vector3(.16,.021,.01),Color("b1bdb9"),true)

func refresh(job:Job) -> void:
	for i in 2:
		cards[i].visible = job!=null and not job.s.found[i]
		if not cards[i].visible: continue
		var sheet: Dictionary = job.s.papers[i]
		titles[i].text = "СЕРИЯ   %03d" % sheet.lot
		for j in 3:
			rows[i*3+j].text = "%02d      %s" % [j+1,Job.CODES[sheet.recipe[j]]]

func focus(player:CharacterBody3D) -> int:
	var eye: Vector3 = player.camera.global_position
	for i in 2:
		if not cards[i].visible or eye.distance_to(POINTS[i])>2.5: continue
		var board := boards[i]
		if board.to_local(eye).z<.05: continue
		var ray := PhysicsRayQueryParameters3D.create(eye,eye-player.camera.global_basis.z*2.5,1,[player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.collider==board and absf(hit.position.y-POINTS[i].y)<.31:
			return i
	return -1
