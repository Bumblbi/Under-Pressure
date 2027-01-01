extends Node3D
## R-01. Visuals are reconstructed from the simulation clock, including after pauses.
## The operator can always reach the stop button on the front of the desk.

const PIPE := Vector3(-3.21, 1.99, 1.07)
const GAUGE := Vector3(-4.74, 2.50, 1.02)
const GOLD := Color("ffac2b")
const HOT := Color("ff471c")
const MILK := Color("f5fff0")
const DARK := Color("070b17")

# A fixed number of draw calls, independent of the number of drops.
class Pool extends MultiMeshInstance3D:
	var used := 0

	func _init(shape: PrimitiveMesh, capacity: int, glow: float, haze := false) -> void:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .24
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_energy_multiplier = glow
		if haze:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = .95
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		material_override = mat
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = shape
		multimesh.instance_count = capacity
		multimesh.visible_instance_count = 0

	func dot(at: Vector3, r: float, color: Color, stretch := Vector3.ONE, frame := Basis.IDENTITY) -> void:
		if r < .001:
			return
		multimesh.set_instance_transform(used, Transform3D(frame.scaled_local(stretch*r), at))
		multimesh.set_instance_color(used, color)
		used += 1

	func finish() -> void:
		multimesh.visible_instance_count = used
		used = 0

var bubbles: Pool
var sparks: Pool
var vapor: Pool
var rings: Pool
var chips: Pool
var lamp: OmniLight3D

func _setup() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = 18
	sphere.rings = 10
	var hoop := TorusMesh.new()
	hoop.inner_radius = .975
	hoop.outer_radius = 1.025
	hoop.rings = 64
	hoop.ring_segments = 8
	bubbles = Pool.new(sphere, 160, .24)
	sparks = Pool.new(sphere, 128, 4.)
	vapor = Pool.new(sphere, 36, .12, true)
	rings = Pool.new(hoop, 8, 3.)
	chips = Pool.new(BoxMesh.new(), 24, .12)
	add_child(bubbles)
	add_child(sparks)
	add_child(vapor)
	add_child(rings)
	add_child(chips)
	lamp = OmniLight3D.new()
	lamp.omni_range = 4.7
	lamp.light_volumetric_fog_energy = .2
	lamp.shadow_enabled = false
	add_child(lamp)

func _light(at: Vector3, color: Color, power: float) -> void:
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = power

func show_reaction(kind: String, age: float, intensity: float, tint: Color) -> void:
	if kind.is_empty() or (kind=="boom" and age>=3.):
		visible = false
		return
	if bubbles == null:
		_setup()
	visible = true
	var v := clampf(intensity, 0., 1.)
	match kind:
		"mix", "rare", "blast":
			_brew(age, v, tint, kind)
		"foam":
			_foam(age, v)
		"slime":
			_slime(age, v)
		"void":
			_singularity(age, v)
		"boom":
			_explosion(age)
		_:
			visible = false
	bubbles.finish()
	sparks.finish()
	vapor.finish()
	rings.finish()
	chips.finish()

# Stable fractional offsets avoid RNG changes when switching effects or pausing.
func _seed(i: int) -> float:
	return fposmod(.61803399*(i+1), 1.)

func _brew(t: float, v: float, tint: Color, kind: String) -> void:
	var golden := kind=="rare"
	var angry := kind=="blast"
	var paint := HOT if angry else (GOLD if golden else tint)
	_light(PIPE+Vector3.BACK*.45, paint, (.6+v*1.6 if angry else .55)+.13*sin(t*6.))
	for i in 20:
		var f := fposmod(t*.62+_seed(i), 1.)
		var a := i*2.7+t*.85
		var p := PIPE+Vector3(.28*cos(a)*f, f*1.54, (.18+.1*sin(a))*f)
		vapor.dot(p, .08+.24*f, Color(paint.lerp(MILK,.37), .21*sin(PI*f)))
		if not angry:
			var r := .033+.03*_seed(i*5)
			bubbles.dot(p+Vector3(.30*sin(a),.02,.16), r*sin(PI*f), paint.lerp(MILK,.25))
	if not (angry or golden):
		return
	for i in 52:
		var f := fposmod(t*(1.15 if angry else .54)+_seed(i), 1.)
		var a := 1.7*i
		var dir := Vector3(sin(a), 1.5+_seed(i*9), .46+.5*cos(a))
		var p := PIPE+dir*f
		if angry:
			p.y -= 2.7*f*f
			dir.y -= 5.4*f
			var axis := Basis(Quaternion(Vector3.UP, dir.normalized()))
			sparks.dot(p, .012*(1.-f), GOLD.lerp(HOT,f), Vector3(1.,6.,1.), axis)
		else:
			var size := .012*pow(sin(f*PI),3.)
			sparks.dot(p, size, MILK, Vector3(1.,7.,1.))
			sparks.dot(p, size, GOLD, Vector3(4.,1.,1.))

func _foam(t: float, v: float) -> void:
	var mint := Color("49ecc9")
	_light(PIPE, mint, 1.+v)
	for i in 48:
		var f := fposmod(_seed(i)+.69*t, 1.)
		var side := -1. if i%2 else 1.
		var a := i*2.32
		var p := PIPE+Vector3(.18*cos(a)+side*.29*f, .96*f-2.85*f*f, .19*sin(a)+1.16*f)
		bubbles.dot(p, (.065+.12*_seed(i*5))*(.85+.22*v), mint.lerp(MILK,.9*_seed(i*7)))
	for i in 94:
		var a := i*2.4
		var d := sqrt(_seed(i))
		var spread := (.45+v*2.48)*d
		var p := Vector3(-3.31+cos(a)*spread, .035, 2.3+sin(a)*spread*.64)
		var pulse := .96+.04*sin(t*3.+i)
		var r := (.086+.20*_seed(i*5))*(1.2-.42*d)*pulse
		p.y += .08+(1.-d)*(.36+.38*v)*_seed(i*9)
		bubbles.dot(p, r, mint.lerp(MILK,.24+.73*_seed(i*4)))
		if i%6==0:
			var f := fposmod(t*.45+_seed(i), 1.)
			vapor.dot(p+Vector3.UP*(.33+f), .076*sin(f*PI), Color(.68,1.,.96,.55))

func _slime(t: float, v: float) -> void:
	var hue := Color("86e738")
	var hop := fposmod(t*1.55,1.)
	var lift := 4.*hop*(1.-hop)
	var size := .73+.32*v
	var foot := Vector3(-2.78+.36*sin(t*2.2), .02, 2.14+.15*sin(t*2.9))
	var height := .6+.53*lift
	var center := foot+Vector3.UP*(.44*size*height+.64*lift)
	var frame := Basis(Vector3.UP,.27+.31*sin(t*2.))
	_light(center+Vector3.BACK*.38,hue, .69)
	bubbles.dot(foot, size*.64, Color("4c9e36"), Vector3(1.,.11,.79))
	bubbles.dot(center, .49*size, hue, Vector3(1.37-.36*height,height,1.))
	# Little lobes of jelly trail behind each hop.
	for i in 9:
		var a := i*TAU/9.
		var lobe := Vector3(.35*cos(a),-.21*height,.30*sin(a))*size
		bubbles.dot(center+lobe, size*(.17+.04*sin(i+t*7.)),hue)
		bubbles.dot(foot+lobe*Vector3(1.8,0.,1.6),.04+.08*_seed(i),hue,Vector3(1.,.43,1.))
	var blink := smoothstep(.015,.081,absf(fposmod(t+1.,3.)-1.42))
	for i in [-1,1]:
		var radius := size*(.16+.017*float(i))
		var eye := center+frame*Vector3(.186*i,.235*height+.038*i,.338)*size
		var lid := Vector3(1.,.10+.9*blink,1.)
		bubbles.dot(eye,radius,MILK,lid)
		var pup := eye+frame*Vector3(.052*sin(3.*t+i*.38),.029*cos(4.*t),radius*.88)
		bubbles.dot(pup, radius*.55*blink,DARK,Vector3(1.,1.18,.69),frame)
		sparks.dot(pup+frame*Vector3(.023,.031,.05), .022*blink,MILK)
	bubbles.dot(center+frame*Vector3(0.,-.042,.478)*size, size*.098, DARK, Vector3(1.,.46+.33*lift,.33),frame)

func _singularity(t: float, v: float) -> void:
	var center := Vector3(-2.87,1.88+.12*sin(t*3.),1.79)
	var size := .48+.43*v
	var violet := Color("9052ff")
	var ice := Color("68e0ff")
	var axis := Basis(Vector3.BACK,.36)*Basis(Vector3.RIGHT,.29+.16*sin(.7*t))
	_light(center+Vector3.BACK*.48,violet,1.4+v)
	bubbles.dot(center,.63*size,Color.BLACK)
	# Tilted, counter-rotating accretion disc with a near-vertical photon ring.
	rings.dot(center,.675*size,MILK,Vector3.ONE,Basis(Vector3.RIGHT,PI*.5))
	rings.dot(center,.74*size,violet,Vector3.ONE,Basis(Vector3.RIGHT,PI*.5))
	for j in 3:
		var frame := axis*Basis(Vector3.RIGHT,j*.087)
		rings.dot(center,(.89+j*.22)*size,violet.lerp(ice,j*.39),Vector3.ONE,frame)
		for i in 23:
			var a := i*TAU/23.+t*(3.+j)
			var radial := Vector3(cos(a),0.,sin(a))
			var at := center+frame*radial*size*(.84+j*.22-.086*sin(t+i))
			var turn := frame*Basis(Vector3.UP,-a)
			sparks.dot(at,(.013+.018*_seed(i+j))*size,ice.lerp(violet,_seed(i*5)),Vector3(1.,1.,3.2),turn)
	for i in 20:
		var f := fposmod(_seed(i)+.33*t,1.)
		var a := TAU*1.6*f+float(i)*.9
		var r := (1.-f)*.85+1.23*size
		var p := center+axis*Vector3(cos(a)*r,(1.-f)*sin(i)*.88,sin(a)*r)
		chips.dot(p,.105*sin(f*PI),GOLD if i%3==0 else Color("8ba3af"),Vector3(1.,.53,1.82),Basis(Vector3.ONE.normalized(),t*6.+a))

func _explosion(t: float) -> void:
	var origin := GAUGE+Vector3(.34,-.53,.39)
	var heat := 1.-smoothstep(.06,.91,t)
	_light(origin+Vector3.BACK,HOT.lerp(GOLD,heat),heat*11.)
	if heat>.09:
		rings.dot(origin, (1.-heat)*3.3, GOLD*heat)
	for i in 31:
		var a := i*2.39
		var h := _seed(i*3)
		var dir := Vector3(cos(a),h*1.8-.76,.44+.6*sin(a))
		var p := origin+dir*(.26+minf(t*2.4,1.64)) + Vector3.UP*(.33+t*(.49+h*.67))
		var r := (.47+.39*_seed(i))*(1.-smoothstep(1.13,3.,t))
		var fire := HOT.lerp(GOLD,h).lerp(MILK,.61*heat*heat)
		sparks.dot(p, r*heat, fire)
		var smoke := Color("393344").lerp(Color("ac8a7b"),h)
		smoke.a = (1.-heat)*.84*(1.-smoothstep(1.15,3.,t))
		vapor.dot(p, r*1.3, smoke)
	for i in 68:
		var f := t*(1.+_seed(i))
		var a := i*2.39
		var vel := Vector3(cos(a)*3.2, 1.+_seed(i*3)*3.8, .63+sin(a)*2.1)
		var p := origin+vel*f-Vector3.UP*4.9*f*f
		if p.y>.04:
			var axis := Basis(Quaternion(Vector3.UP,(vel-Vector3.UP*9.8*f).normalized()))
			sparks.dot(p,.036*heat,GOLD.lerp(HOT,1.-heat),Vector3(1.,4.7,1.),axis)
