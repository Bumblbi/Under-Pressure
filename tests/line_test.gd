extends SceneTree

const Stage := preload("res://stage.gd")

func _init() -> void:
	var model := Stage.new()
	var panels := 0
	var barrels := [0,0,0]
	var wood := 0
	for i in 9:
		var mesh: ArrayMesh = load("res://zone%d.res"%i)
		for j in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d"%j)
			if not int(spec.id) in [82,83]:
				continue
			assert(i in [2,5] or (i==4 and int(spec.id)==83))
			var mat := model._surface(spec) as ShaderMaterial
			assert(mat.shader == Stage.PANEL)
			var atlas := mat.get_shader_parameter("lettering") as Texture2D
			assert(atlas == Stage.LOGISTICS and atlas.get_size() == Vector2(2048,2048))
			assert(atlas.get_image().has_mipmaps())
			var arrays := mesh.surface_get_arrays(j)
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var xyz: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			assert(uv.size() == xyz.size() and uv.size() > 0)
			for k in range(0,idx.size(),3):
				var u := uv[idx[k]]
				var v := uv[idx[k+1]]
				var w := uv[idx[k+2]]
				var area := (v-u).cross(w-u)
				assert(absf(area)>0.00000001)
				for p: Vector2 in [u,v,w]:
					assert(p.is_finite() and p.x>0.0 and p.x<1.0 and p.y>0.0 and p.y<1.0)
				if int(spec.id)==83:
					assert(minf(u.y,minf(v.y,w.y))*2048.0 >= 1640.0)
					wood+=1
					continue
				var band := floori(u.y*2048./544.)
				assert(band in [0,1,2] and floori(v.y*2048./544.)==band and floori(w.y*2048./544.)==band)
				assert(maxf(u.x,maxf(v.x,w.x))-minf(u.x,minf(v.x,w.x))<.029)
				assert(area>0.)
				assert((xyz[idx[k+1]].y-xyz[idx[k]].y)*(v.y-u.y)<=.00001)
				barrels[band]+=1
			panels+=1
	model.free()
	print("LINES surfaces=",panels," drum_triangles=",barrels," timber_triangles=",wood)
	assert(panels==5 and wood==12060)
	assert(barrels[0]==10080 and barrels[1]+barrels[2]==17136)
	print("LINE PASS drums=27 (10 empty, 17 product), boards=1005 (44 dispatch, 961 warehouse and intake)")
	quit()
