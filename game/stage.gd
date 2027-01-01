extends Node3D

const PAINT := preload("res://enamel.gdshader")
const PANEL := preload("res://panel.gdshader")
const LETTERING := preload("res://lettering.png")
const LOGISTICS := preload("res://logistics.png")
const DESKS := preload("res://desks.png")
const MARKS := preload("res://marks.png")
const COATING := preload("res://finish.png")
const STEAM := preload("res://plume.gdshader")
var environment := Environment.new()
var materials: Array[ShaderMaterial] = []
var vapor: Array[MeshInstance3D] = []
var lamps: Array[Light3D] = []
var noise_map := NoiseTexture2D.new()
var reflections: Array[Sky] = []

func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 557
	noise.frequency = 0.016
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.56
	noise_map.noise = noise
	noise_map.seamless = true
	noise_map.normalize = true
	var world := WorldEnvironment.new()
	add_child(world)
	world.environment = environment
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Both radiance maps come from the same world location, rendered in the source files.
	for texture in [preload("res://work.exr"), preload("res://red.exr")]:
		var sky := Sky.new()
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = texture
		pano.energy_multiplier = .63
		sky.sky_material = pano
		sky.process_mode = Sky.PROCESS_MODE_QUALITY
		reflections.append(sky)
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.03
	environment.ssao_enabled = true
	environment.ssao_radius = 1.12
	environment.ssao_intensity = 4.0
	environment.ssao_power = 1.5
	environment.ssao_detail = 0.8
	environment.ssao_light_affect = 0.68
	environment.ssil_enabled = false
	environment.ssil_radius = 2.4
	environment.ssil_intensity = 1.25
	environment.ssr_enabled = true
	environment.ssr_max_steps = 48
	environment.ssr_depth_tolerance = 0.32
	environment.glow_enabled = true
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_intensity = 0.38
	environment.glow_hdr_threshold = 1.35
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.11
	environment.adjustment_contrast = 1.06
	environment.volumetric_fog_length = 18.0
	environment.volumetric_fog_density = 0.0015
	environment.volumetric_fog_ambient_inject = 0.32
	environment.volumetric_fog_temporal_reprojection_amount = 0.59
	environment.volumetric_fog_anisotropy = 0.28
	var palette := {}
	var sections := ["ReactorHall", "West", "East", "Skyline", "Warehouse",
		"Shipping", "Laboratory", "Club", "Dispatch"]
	for i in sections.size():
		var obj := MeshInstance3D.new()
		obj.name = sections[i]
		var mesh: ArrayMesh = load("res://zone%d.res"%i)
		obj.mesh = mesh
		if i != 0:
			obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d"%surface)
			if not palette.has(spec.key):
				palette[spec.key] = _surface(spec)
			obj.set_surface_override_material(surface,palette[spec.key])
		add_child(obj)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = preload("res://collision.res")
	body.add_child(shape)
	add_child(body)
	_gates()
	_cloud(Vector3(-2.01,2.52,-0.17),Vector3(1.43,1.3,1.32),4.3,0.84)
	_cloud(Vector3(-1.66,3.54,-0.1),Vector3(2.31,3.3,2.2),2.3,0.67)
	_cloud(Vector3(-1.52,5.47,-0.23),Vector3(4.44,4.87,3.65),0.58,0.41)
	_cloud(Vector3(2.33,0.52,0),Vector3(3.83,1.28,3.3),0.68,0.3)
	_cloud(Vector3(0.61,0.23,0.1),Vector3(7.43,0.84,4.22),0.31,0.17)
	set_alarm(false)

func _surface(spec: Dictionary) -> Material:
	if int(spec.id)==22:
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.24,.45,.47,.12)
		glass.roughness = 0.19
		glass.metallic = 0.37
		glass.metallic_specular = 0.23
		return glass
	var mat := ShaderMaterial.new()
	var equipment := int(spec.id) >= 60 and int(spec.id) <= 90
	mat.shader = PANEL if equipment else PAINT
	mat.set_shader_parameter("tint",Vector3(spec.base[0],spec.base[1],spec.base[2]))
	mat.set_shader_parameter("finish",spec.rough)
	mat.set_shader_parameter("metal",spec.metal)
	mat.set_shader_parameter("glow",spec.emit)
	if int(spec.id)==75:
		var swatches := PackedVector3Array()
		var properties := PackedVector3Array()
		for item: Dictionary in spec.coatings:
			swatches.append(Vector3(item.base[0],item.base[1],item.base[2]))
			properties.append(Vector3(item.rough,item.metal,item.emit))
		mat.set_shader_parameter("paints",swatches)
		mat.set_shader_parameter("properties",properties)
	if equipment:
		var atlas := LETTERING
		match int(spec.id):
			82,83: atlas = LOGISTICS
			84,85,86: atlas = MARKS
			87: atlas = DESKS
			88: atlas = preload("res://safety.png")
			89: atlas = preload("res://gallery.png")
			90: atlas = preload("res://raw_drums.png")
		mat.set_shader_parameter("lettering",atlas)
		mat.set_shader_parameter("coating",COATING)
	else:
		mat.set_shader_parameter("patina",noise_map)
		mat.set_shader_parameter("occlusion",preload("res://occlusion.exr"))
	mat.set_shader_parameter("kind",int(spec.id))
	materials.append(mat)
	return mat

func _cloud(center: Vector3, extent: Vector3, density: float, speed: float) -> void:
	var fog := MeshInstance3D.new()
	fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = STEAM
	mat.set_shader_parameter("turbulence",noise_map)
	mat.set_shader_parameter("pressure",density)
	mat.set_shader_parameter("speed",speed)
	mat.set_shader_parameter("seed",vapor.size()*3.89)
	mat.set_shader_parameter("center",center)
	mat.set_shader_parameter("extent",extent)
	fog.material_override = mat
	var cube := BoxMesh.new()
	cube.size = extent
	fog.mesh = cube
	fog.position = center
	add_child(fog)
	vapor.append(fog)

func _beam(p: Vector3, focus: Vector3, hue: String, power: float, reach: float, angle: float, shadows := false, spec := 0.7) -> void:
	var light: Light3D
	if angle > 0.0:
		var spot := SpotLight3D.new()
		spot.spot_angle = angle
		spot.spot_range = reach
		spot.spot_angle_attenuation = 0.84
		spot.spot_attenuation = 1.32
		light = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = reach
		omni.omni_attenuation = 1.45
		light = omni
	light.light_color = Color(hue)
	light.light_energy = power
	light.light_specular = spec
	light.shadow_enabled = shadows
	light.shadow_bias = 0.045
	light.shadow_normal_bias = 0.8
	light.shadow_blur = 2.
	light.light_volumetric_fog_energy = 0.29
	light.position = p
	add_child(light)
	if angle>0:
		light.look_at(focus,Vector3.UP if abs((p-focus).normalized().y)<.999 else Vector3.FORWARD)
	lamps.append(light)

func _point(p: Vector3, hue: String, power: float, reach: float, spec := .45) -> void:
	_beam(p,Vector3.ZERO,hue,power,reach,0.,false,spec)

func set_alarm(active: bool) -> void:
	for mat in materials:
		mat.set_shader_parameter("alarm",float(active))
	for fog in vapor:
		fog.visible = active
	for lamp in lamps:
		lamp.queue_free()
	lamps.clear()
	environment.volumetric_fog_enabled = active
	environment.ambient_light_color = Color("aebcde" if active else "e3eef6")
	environment.ambient_light_energy = .24 if active else .295
	environment.background_color = Color("bcd6ed" if active else "c3cfd5")
	environment.background_energy_multiplier = .72 if active else 1.35
	environment.glow_intensity = .41 if active else .13
	environment.fog_enabled = true
	environment.fog_light_color = Color("988ba1" if active else "acc5cf")
	environment.fog_density = .0054 if active else .0006
	for e in [-1.,1.]:
		var x: float = e*4.74
		if active:
			_beam(Vector3(x,7.99,4.32),Vector3(x,2.1,0),"9ebcdd",18.,16.,36.,true)
			_beam(Vector3(x,5.25,-4.52),Vector3(x,2.5,0),"ff7a56" if e<0 else "759bc2",22.,11.,59.,true)
			_point(Vector3(x+1.45,1.96,1.05),"ff5432",1.34,4.7,.3)
			_point(Vector3(x+1.59,6.18,-.38),"ff4629",2.47,5.4,.42)
			_point(Vector3(x,2.14,2.48),"91cfef",.47,2.35)
			_point(Vector3(x,3.83,-7.2),"ee6a32",5.,6.5)
			_point(Vector3(e*7.7,3.83,1),"ff5937",5.,7.)
			_point(Vector3(8.8*e,5.7,-8.7),"ff4d25",2.5,4.)
		else:
			_beam(Vector3(x+e*1.35,6.81,3.63),Vector3(x,2.94,-.32),"fff1d2" if e<0 else "fffbf4",23.,14.,60.,true,.41)
			_beam(Vector3(x,6.96,-4.93),Vector3(x,3.79,0),"c4e7fd",19.,14.,62.,true,.34)
			_beam(Vector3(e*7.46,7.69,-8.81),Vector3(e*6.6,1.,-7.34),"fff1dd",15.,11.,60.)
			_point(Vector3(e*2.35,7.37,1.8),"c6e4ff",3.8,4.1,.78)
			_point(Vector3(e*8.6,6.6,5.4),"fff0d3",9.,10.)
			_point(Vector3(e*6.6,3.35,-12.5),"ddf4ff",7.5,7.)
			_point(Vector3(e*4.2,7.9,-12.8),"fff5e3",9.,6.2)
		for y in [-11.9, .1, 10.9]:
			_point(Vector3(e*16.35,3.56,y),"ffe7c0" if not active else "78bcec",1.3 if active else 10.,7.6)
		for y in [-8.52,-12.97]:
			var tint := "d3efff" if e < 0 else "ffda9d"
			_point(Vector3(-18.56 if e < 0 else 17.33,7.77,y),"89b2ea" if active else tint,1.7 if active else 8.,6.4)
	_warehouse_lights(active)
	if not active:
		_point(Vector3(0,6.42,6.8),"a1c8e9",6.4,6.5,.9)
	_point(Vector3(0,7.32,-5.65),"91bdff" if active else "ffefcc",7. if active else 11.,11.)
	_point(Vector3(0,5.14,6.59),"8ab8e9" if active else "fff4e3",1.4 if active else 9.,12.,.1)
	_point(Vector3(0,3.56,13.1),"ff815b" if active else "ffdda3",2. if active else 8.,6.)
	_point(Vector3(7.7,3.54,12.56),"83bdea" if active else "def3ff",2.2 if active else 8.,6.)
	for x in [-10.45,-6.45]:
		_point(Vector3(x,2.95,12.66),"ff7648" if active else "ffe1b5",1. if active else 4.3,4.9)
	_beam(Vector3(0,5.55,3.56), Vector3(0,0.,.5),"cebfe9" if active else "d3e8ff",10. if active else 10.,10.,51.,false,.05)
	if active:
		for e in [-1,1]:
			_point(Vector3(2.19*e,1.79,-.85),"ff7852",.87,6.7,1.35)
		_point(Vector3(-1.77,3.22,.7),"c4e3ff",3.,3.8)
		_point(Vector3(0.,4.45,-6.8),"95d3ff",.61,4.4,.2)
	environment.sky = reflections[int(active)]

func _warehouse_lights(active: bool) -> void:
	# Light the paths between racks and the two sides of the filling line.
	for z in [1.7,7.3,12.28]:
		for x in [-35.,-40.]:
			_point(Vector3(x,5.17,z),"87abdc" if active else "ffe8bd",2.5 if active else 11.,7.9,.25)
	_point(Vector3(-26.,3.12,10.5),"8dbbe7" if active else "e5f4ff",1.6 if active else 4.6,6.)
	for x in [25.1,30.05,35.86]:
		for z in [1.52,9.6]:
			_point(Vector3(x,4.51,z),"ffa384" if active else "e6f4ff",2.4 if active else 11.5,8.2,.3)

# Cordon only the three exits leading outside.
func _gates() -> void:
	_barrier(Vector3(0.,0.,16.0),4.0)
	_barrier(Vector3(-33.,0.,-3.),2.78)
	_barrier(Vector3(34.68,0.,13.47),5.2)

func _barrier(at: Vector3, width: float, sideways := false) -> void:
	var link := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(width,.103,.025)
	link.mesh = bar
	link.rotation.y = PI*.5 if sideways else 0.
	link.position = at+Vector3.UP*1.012
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://stripe.gdshader")
	link.material_override = paint
	add_child(link)
