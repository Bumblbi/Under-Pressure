extends SceneTree

# Check the actual resources sent to the renderer. Never enter main or stage.
const Stage := preload("res://stage.gd")

func _init() -> void:
	var model := Stage.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../tests/lettering.json")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(layout.size() == 24)
	var found := {}
	var triangle_count := 0
	var surfaces := 0
	var print_surfaces := 0
	var groups := {}
	for zone in 9:
		var mesh: ArrayMesh = load("res://zone%d.res" % zone)
		for j in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d" % j)
			if int(spec.id) < 60 or int(spec.id) >= 82:
				continue
			assert(zone in [0,1,2,4,5,6,7,8])
			assert(spec.key.contains("S12"))
			var mat := model._surface(spec) as ShaderMaterial
			assert(mat.shader == Stage.PANEL)
			var atlas := mat.get_shader_parameter("lettering") as Texture2D
			var tile := mat.get_shader_parameter("coating") as Texture2D
			assert(atlas != null and atlas.get_size() == Vector2(2048,2048))
			assert(tile != null and tile.get_size() == Vector2(512,512))
			assert(mat.get_shader_parameter("kind") == int(spec.id))
			assert(spec.rough > 0.1 and spec.rough < 0.85)
			surfaces += 1
			triangle_count += int(spec.indices)/3
			if not int(spec.id) in [80,81]:
				continue
			print_surfaces += 1
			var arrays := mesh.surface_get_arrays(j)
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var xyz: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			assert(uv.size() == xyz.size() and uv.size() > 0)
			for k in range(0,idx.size(),3):
				var i0 := idx[k]
				var i1 := idx[k+1]
				var i2 := idx[k+2]
				var p := uv[i0]*2048.0
				var key := ""
				for name: String in layout:
					var v: Array = layout[name]
					var rect := Rect2(v[0],v[1],v[2],v[3]).grow(.75)
					if rect.has_point(p):
						assert(rect.has_point(uv[i1]*2048.) and rect.has_point(uv[i2]*2048.))
						key = name
						break
				assert(not key.is_empty(),str(p))
				assert(key.begins_with("crt_") == (int(spec.id)==81))
				var phone := key.begins_with("phone") or key.begins_with("key_")
				if not phone:
					assert(zone in [2,5] and key.ends_with("_a" if zone==2 else "_b"))
				# Check orientation from actual vertex positions, including Godot V flip.
				for pair in [[i0,i1],[i1,i2],[i2,i0]]:
					var left: int = pair[0]
					var right: int = pair[1]
					var d := xyz[right]-xyz[left]
					var du := uv[right]-uv[left]
					assert((phone or d.x*du.x > -.00001) and d.y*du.y < .00001)
				found[key] = true
				groups[zone]=true
	model.free()
	print("ART marks=",found.size()," surfaces=",surfaces," print_batches=",print_surfaces,
		" triangles=",triangle_count," zones=",groups.keys())
	assert(found.size()==layout.size() and groups.has(2) and groups.has(5) and print_surfaces>=4)
	print("ART PASS")
	quit()
