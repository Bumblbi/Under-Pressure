extends SceneTree

const FX := preload("res://reaction_fx.gd")
const KINDS := ["mix", "foam", "slime", "blast", "boom", "void", "rare"]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var fx := FX.new()
	root.add_child(fx)
	var count := 0
	var max_visible := 0
	fx.show_reaction("",0.,0.,Color.WHITE)
	assert(not fx.visible and fx.get_child_count()==0)
	for kind: String in KINDS:
		for i in 121:
			var t := float(i)/30.
			fx.show_reaction(kind,t,t/3.,Color.DEEP_SKY_BLUE)
			assert(fx.get_child_count()==6)
			assert(fx.visible==(kind!="boom" or t<3.))
			if not fx.visible:
				continue
			assert(fx.lamp.position.is_finite() and is_finite(fx.lamp.light_energy))
			var total := 0
			for pool: FX.Pool in [fx.bubbles,fx.sparks,fx.vapor,fx.rings,fx.chips]:
				var mesh := pool.multimesh
				assert(pool.used==0)
				assert(mesh.visible_instance_count>=0 and mesh.visible_instance_count<=mesh.instance_count)
				total += mesh.visible_instance_count
			if t<2.8:
				assert(total>0)
			max_visible = maxi(max_visible,total)
			count += 1
		fx.show_reaction("",0.,0.,Color.WHITE)
		assert(not fx.visible)
	fx.free()
	print("FX PASS modes=",KINDS.size()," active_frames=",count," peak_instances=",max_visible)
	quit()
