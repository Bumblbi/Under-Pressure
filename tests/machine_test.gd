extends SceneTree

const Stage := preload("res://stage.gd")

# Inspect exported ArrayMesh coordinates, independently of Blender objects and their pivots.
func _init() -> void:
	var model := Stage.new()
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../tests/marks.json")))
	var prints: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../tests/labels.json")))
	var used := {}
	var rows := {}
	var expected_x := [-4.74,4.74,-4.56,-2.28,0.0,2.28,4.56]
	var slots := {}
	var zones := {}
	var dials: Array[Vector3] = []
	var contacts := PackedVector3Array()
	var screens := 0
	var phones := 0
	for zone in 9:
		var mesh: ArrayMesh = load("res://zone%d.res"%zone)
		for j in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d"%j)
			var kind := int(spec.id)
			if not kind in [75,84,85,86,87]:
				continue
			var mat := model._surface(spec) as ShaderMaterial
			var arrays := mesh.surface_get_arrays(j)
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			assert(uv.size()==pos.size() and pos.size()>0)
			if kind==75:
				var inks: PackedVector3Array = mat.get_shader_parameter("paints")
				assert(not zones.has(zone) and inks.size()==15)
				zones[zone]=true
				for p in uv.size():
					var slot := roundi(uv[p].x)
					assert(uv[p].x==slot and slot>=0 and slot<15)
					slots[slot]=true
					if slot==5 and zone in [0,8]:
						contacts.append(pos[p])
				for k in range(0,idx.size(),3):
					assert(uv[idx[k]]==uv[idx[k+1]] and uv[idx[k]]==uv[idx[k+2]])
				continue
			var tex := mat.get_shader_parameter("lettering") as Texture2D
			var regions := prints if kind==87 else atlas
			assert(tex.get_image().has_mipmaps())
			if kind==87:
				assert(tex==Stage.DESKS and tex.get_size()==Vector2(2048,1536))
			else:
				assert(tex==Stage.MARKS and tex.get_size()==Vector2(4096,2048))
			for i in uv.size():
				var p := uv[i]*tex.get_size()
				var found := false
				for key: String in regions:
					var v: Array = regions[key]
					var rect := Rect2(v[0],v[1],v[2],v[3])
					if not rect.has_point(p):
						continue
					assert((kind==85)==key.begins_with("crt"))
					assert((kind==86)==key.begins_with("shell"))
					if key.begins_with("crt") and not used.has(key):
						screens+=1
					if key.begins_with("tel") and not used.has(key):
						phones+=1
					if key.begins_with("row") or key.begins_with("crt"):
						var id := int(key.substr(3))
						var high := id>=2
						assert(zone==(8 if high else 0))
						var left := p.x<rect.get_center().x
						var is_row := key.begins_with("row")
						var center: float = expected_x[id] - (0.0 if is_row else .462)
						var dx := .948 if is_row else .3745
						assert(absf(pos[i].x-center-(-dx if left else dx))<.002)
						if is_row:
							var y := (4.5 if high else 0.0)+1.0964
							var z := (-16.38 if high else 0.0)+2.2221
							assert((pos[i].y>y)==(p.y<rect.get_center().y))
							assert(absf(absf(pos[i].y-y)-.0401)<.001)
							assert(absf(absf(pos[i].z-z)-.05495)<.001)
							rows[key]=true
					if key=="dial" or key.begins_with("meter"):
						# Rightmost point on each dial is exactly one radius from the axis.
						var rel := (p-rect.get_center())/(rect.size*0.5-Vector2.ONE)
						if rel.x>.9999 and absf(rel.y)<.001:
							var r := .443 if absf(pos[i].z)<1 else .273
							dials.append(pos[i]-Vector3.RIGHT*r*.885)
					used[key]=true
					found=true
					break
				assert(found)
	for origin in dials:
		var touching := false
		for point in contacts:
			var delta := point-origin
			if Vector2(delta.x,delta.y).length()<.032 and delta.z>.034 and delta.z<.06:
				touching=true
				break
		assert(touching,"Dial detached from spindle at "+str(origin))
	assert(dials.size()==9 and screens==7 and phones==7 and slots.size()==15)
	assert(zones.size()==8 and atlas.size()==51 and prints.size()==26 and rows.size()==7 and used.size()==74)
	for card in ["stock0","stock1","stock2"]:
		assert(atlas.has(card) and not used.has(card))
	print("MACHINE PASS dials=",dials.size()," screens=",screens," new_phones=",phones," regions=",used.size()," finishes=",slots.size()," hardware_batches=",zones.size())
	model.free()
	quit()
