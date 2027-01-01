extends SceneTree

const Stage := preload("res://stage.gd")

func _init() -> void:
	var model := Stage.new()
	var panels := 0
	var barrels := [0,0,0,0,0,0]
	var lids := [0,0,0,0,0,0]
	for i in 9:
		var mesh: ArrayMesh = load("res://zone%d.res"%i)
		for j in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d"%j)
			if int(spec.id)!=90:
				continue
			assert(i in [1,4])
			var mat := model._surface(spec) as ShaderMaterial
			assert(mat.shader == Stage.PANEL)
			var atlas := mat.get_shader_parameter("lettering") as Texture2D
			assert(atlas == preload("res://raw_drums.png") and atlas.get_size() == Vector2(2048,4096))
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
				for p: Vector2 in [u,v,w]:
					assert(p.is_finite() and p.x>0.0 and p.x<1.0 and p.y>0.0 and p.y<1.0)
				if u.y*4096.0>=3264.0:
					var lid := floori(u.x*2048./340.)
					assert(lid>=0 and lid<6)
					for p: Vector2 in [u,v,w]:
						assert(absf(p.y*4096.-3640.)<169. and absf(p.x*2048.-170.-lid*340.)<169.)
					lids[lid]+=1
					continue
				var band := floori(u.y*4096./544.)
				assert(band in [0,1,2,3,4,5] and floori(v.y*4096./544.)==band and floori(w.y*4096./544.)==band)
				assert(maxf(u.x,maxf(v.x,w.x))-minf(u.x,minf(v.x,w.x))<.029)
				assert(area>0.)
				assert((xyz[idx[k+1]].y-xyz[idx[k]].y)*(v.y-u.y)<=.00001)
				barrels[band]+=1
			panels+=1
	model.free()
	print("STOCK surfaces=",panels," drum_triangles=",barrels," lid_triangles=",lids)
	assert(panels==2)
	# Four of the eleven red M-02 bodies use the alternate ink on the two pallets.
	var counts := [9,10,7,12,5,11]
	for i in 6:
		assert(barrels[i]==counts[i]*1008)
		assert(lids[i]==counts[i]*482)
	print("RAW PASS drums=54, 6 UV bands and lids, mipmaps")
	quit()
