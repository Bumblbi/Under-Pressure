extends SceneTree

func _init() -> void:
	var source := ProjectSettings.globalize_path("res://").path_join("../artifacts/factory")
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(FileAccess.get_file_as_bytes(source.path_join("collider.bin")).to_vector3_array())
	assert(ResourceSaver.save(shape, source.path_join("game/collision.res"), ResourceSaver.FLAG_COMPRESS) == OK)
	var meshes: Array[ArrayMesh] = []
	for i in 9:
		meshes.append(ArrayMesh.new())
	var file := FileAccess.open(source.path_join("model.bin"), FileAccess.READ)
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("model.json")))
	var tris := 0
	for entry: Dictionary in entries:
		var mesh: ArrayMesh = meshes[int(entry.zone)]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(int(entry.points)*12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(int(entry.points)*12).to_vector3_array()
		if entry.get("uv",false):
			arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(int(entry.points)*8).to_vector2_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer(int(entry.indices)*4).to_int32_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var surface := mesh.get_surface_count()-1
		mesh.surface_set_name(surface, entry.key)
		mesh.set_meta("s%d"%surface, entry)
		tris += int(entry.indices)/3
	assert(file.get_position()==file.get_length())
	for i in meshes.size():
		var mesh: ArrayMesh = meshes[i]
		var path := source.path_join("game/zone%d.res"%i)
		print("Zone ",i," surfaces ",mesh.get_surface_count()," bounds ",mesh.get_aabb())
		var err := ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			quit(err)
			return
	print("Triangles ",tris," collision ",shape.get_faces().size()/3)
	quit()
