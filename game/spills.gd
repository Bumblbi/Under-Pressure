extends Node3D
## Swept world-space throws and bounded floor hazards. The shift drives this at
## the physics rate, so pause also freezes airborne jars and cleanup progress.
signal broken
const Job := preload("res://production.gd")
const Walker := preload("res://walk.gd")
const Pool := preload("res://reaction_fx.gd").Pool
const LIMIT := 8
const FIRE := Color("ff661e")
const GAS := Color("cdf98d")
const FOAM := Color("8acde5")
const TYPES := ["foam","fire","mist","mist","foam","fire","foam","mist","fire","mist"]
var patches: Array[Dictionary] = []
var dots: Pool
var fumes: Pool
var bottle := Node3D.new()
var paint := StandardMaterial3D.new()
var velocity := Vector3.ZERO
var thrown := -1
var flight := 0.
var clock := 0.
var message := ""
var lamp := OmniLight3D.new()

func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = 12
	sphere.rings = 6
	dots = Pool.new(sphere, LIMIT*25+16, .28)
	fumes = Pool.new(sphere, LIMIT*12, .28, true)
	add_child(dots)
	add_child(fumes)
	add_child(lamp)
	lamp.light_color = FIRE
	lamp.omni_range = 2.8
	lamp.light_volumetric_fog_energy = 0.
	add_child(bottle)
	for i in 4:
		var mesh := CylinderMesh.new()
		mesh.top_radius = [.088,.092,.092,.05][i]
		mesh.bottom_radius = mesh.top_radius
		mesh.height = [.23,.022,.024,.065][i]
		var part := MeshInstance3D.new()
		part.position.y = [0.,-.109,.113,.155][i]
		part.mesh = mesh
		var material := paint if i==0 else StandardMaterial3D.new()
		material.albedo_color = Color("ac3023") if i==3 else Color("626e77")
		material.metallic = .35
		part.material_override = material
		bottle.add_child(part)
	reset()

func reset() -> void:
	patches.clear()
	thrown = -1
	message = ""
	clock = 0.
	bottle.hide()
	lamp.hide()
	dots.finish()
	fumes.finish()

func hint() -> String:
	return message

func launch(job:Job, player:Walker) -> String:
	if thrown>=0: return "Дождитесь падения колбы"
	if job.s.held<0 or job.s.phase!=Job.IDLE: return "В руках нет пробы"
	if patches.size()>=LIMIT: return "Сначала уберите разливы   /   F"
	thrown = job.s.held
	job.s.held = -1
	flight = 0.
	bottle.position = player.camera.global_position
	bottle.rotation = Vector3.ZERO
	paint.albedo_color = Job.COLORS[thrown]
	velocity = -player.camera.global_basis.z*8.6+player.velocity*.42+Vector3.UP*1.6
	return "Бухгалтерия записала бросок"

func _spill(at:Vector3, kind:String) -> void:
	if patches.size()>=LIMIT: patches.pop_front()
	patches.append({at=at,kind=kind,age=0.,wash=0.,spread=false})
	broken.emit()

func leak(reaction:String) -> void:
	var kind := "fire" if reaction=="blast" else ("foam" if reaction=="foam" else "mist")
	_spill(Vector3(-3.04,.012,2.77),kind)

func _ray(a:Vector3,b:Vector3,player:Walker) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,[player.get_rid()]))

func _fly(dt:float,job:Job,player:Walker) -> void:
	flight += dt
	var pos := bottle.position
	var next := pos+velocity*dt+Vector3.DOWN*7.*dt*dt
	velocity.y -= 14.*dt
	var hit := _ray(pos,next,player)
	if hit.is_empty() and flight<4.:
		bottle.position = next
		bottle.rotate_x(dt*9.)
		bottle.visible = flight>.025
		return
	bottle.hide()
	if not hit.is_empty():
		var at:Vector3 = hit.position
		# Wall impacts run down the near side. Never project through a ceiling.
		if hit.normal.y<.65:
			var start:Vector3 = at+hit.normal*.16
			var floor_hit := _ray(start,start+Vector3.DOWN*10.,player)
			if not floor_hit.is_empty(): at = floor_hit.position
		_spill(at+Vector3.UP*.012,TYPES[thrown])
		job.incidents += 1
		job.s.fine += 5
	thrown = -1

func _visible_from(player:Walker,p:Dictionary) -> bool:
	return _ray(player.camera.global_position,p.at+Vector3.UP*.14,player).is_empty()

func tick(dt:float,job:Job,player:Walker,cleaning:bool) -> void:
	clock += dt
	if thrown>=0: _fly(dt,job,player)
	message = ""
	lamp.hide()
	if patches.is_empty(): return
	var nearest := 3.25
	var target:Dictionary = {}
	var fire_distance := INF
	var damaged := false
	for p in patches:
		p.age += dt
		var to:Vector3 = p.at-player.camera.global_position
		var d := to.length()
		if d<nearest and _visible_from(player,p):
			nearest = d
			target = p
		var gap := player.global_position.distance_to(p.at)
		if gap<1.22 and _visible_from(player,p):
			if p.kind=="foam":
				player.traction = minf(player.traction,.16)
			else:
				job.hurt((19. if p.kind=="fire" else 10.)*dt)
				damaged = true
		if p.kind=="fire":
			if d<fire_distance:
				fire_distance = d
				lamp.position = p.at+Vector3.UP*.44
				lamp.light_energy = 2.+.27*sin(clock*19.)
				lamp.show()
			if p.age>=1.5 and not p.spread:
				for other in patches:
					if other.kind!="mist" or p.at.distance_to(other.at)>2.35: continue
					if not _ray(p.at+Vector3.UP*.15,other.at+Vector3.UP*.15,player).is_empty(): continue
					p.spread = true
					other.kind = "fire"
					other.age = 0.
					job.incidents += 1
					job.notice = "Цепная реакция! Огонь добрался до облака"
					job.notice_t = 3.
					broken.emit()
					break
	if not target.is_empty():
		var label:String = {"mist":"Облако","foam":"Скользко","fire":"Огонь"}[target.kind]
		message = label+"   /   Удерживайте F для уборки"
		if damaged and not job.protected: message += "   •   G   Маска"
		if cleaning:
			target.wash += dt / (2.5 if target.kind=="fire" else 1.6)
			message = "Нейтрализатор    %d%%" % mini(100,roundi(target.wash*100.))
			var origin := player.camera.global_position+player.camera.global_basis*Vector3(.18,-.21,-.37)
			for i in 16:
				var u := fposmod(clock*2.+i/16.,1.)
				var drop:Vector3 = origin.lerp(target.at,u)+Vector3.UP*sin(u*PI)*.18
				dots.dot(drop,.013+.029*u,Color("d9ffff"))
	for i in range(patches.size()-1,-1,-1):
		var p := patches[i]
		if p.wash>=1. or p.age>=32.:
			patches.remove_at(i)
			if p.wash>=1.:
				job.notice = "Участок очищен"
				job.notice_t = 1.4
		else:
			_render_patch(p)
	dots.finish()
	fumes.finish()

func _render_patch(p:Dictionary) -> void:
	var power := minf(1.,p.age*4.)*(1.-float(p.wash))*minf(1.,32.-p.age)
	var color:Color = {"foam":FOAM,"fire":FIRE,"mist":GAS}[p.kind]
	dots.dot(p.at,power*.85,color.darkened(.13),Vector3(1.,.055,1.))
	for i in 12:
		var a := i*2.40
		var v := Vector3(cos(a),0.,sin(a))
		var pos:Vector3 = p.at+v*power*(.4+.46*absf(sin(i*3.1)))
		dots.dot(pos,power*(.23+.14*sin(i*.88)),color,Vector3(1.,.068,1.))
		var t := fposmod(p.age*(1.63 if p.kind=="fire" else .45)+i*.3819,1.)
		if p.kind=="fire":
			dots.dot(p.at+v*power*.47+Vector3.UP*t*.52,power*(1.-t)*.18,FIRE.lerp(Color("ffec77"),t),Vector3(1.,2.2,1.))
		elif p.kind=="foam":
			dots.dot(pos+Vector3.UP*(.048*power),power*(.10+.035*sin(11*t)),Color("e2f9ff"),Vector3(1.,.71,1.))
		else:
			fumes.dot(pos+Vector3.UP*t*1.55,power*(.21+.32*t),Color(GAS,.46*(1.-t)))
