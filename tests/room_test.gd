extends SceneTree

# Resource-only test. Does not instantiate a scene or activate the renderer.
func _init() -> void:
	var scene: PackedScene = load("res://hall.tscn")
	assert(scene != null and scene.can_instantiate())
	for path in ["main.gd", "walk.gd", "stage.gd"]:
		var script: GDScript = load("res://" + path)
		assert(script != null and script.can_instantiate(), path)
	assert(ProjectSettings.get_setting("audio/driver/driver") == "WASAPI")
	assert(ProjectSettings.get_setting("application/run/max_fps") == 60)
	var total := 0
	for i in 9:
		var mesh: ArrayMesh = load("res://zone%d.res" % i)
		assert(mesh != null and mesh.get_surface_count() > 0)
		for j in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d" % j)
			assert(spec.indices > 0 and spec.key == mesh.surface_get_name(j))
			total += int(spec.indices)/3
		print("SECTION ", i, " bounds ", mesh.get_aabb())
	var shape: ConcavePolygonShape3D = load("res://collision.res")
	print("RESOURCES sections=9 triangles=",total," collision=",shape.get_faces().size()/3)
	quit()
