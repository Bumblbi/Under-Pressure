extends SceneTree
const Batch = preload("res://batch.gd")
const Keys = preload("res://bindings.gd").KEYS
var b := Batch.new()

func frames(count: int) -> void:
	for i in count:
		b.tick(1.0/60.)

func _initialize() -> void:
	var seen := {}
	for zone in 9:
		var mesh: ArrayMesh = load("res://zone%d.res"%zone)
		for j in mesh.get_surface_count():
			var spec: Dictionary = mesh.get_meta("s%d"%j)
			if int(spec.id)==75:
				for uv in mesh.surface_get_arrays(j)[Mesh.ARRAY_TEX_UV]:
					if uv.y>0.:
						seen[int(uv.y)] = true
	assert(seen.size()==38)
	for k: String in Keys:
		assert(seen.has(Keys[k][0]))
	print("MOTION PASS 38 moving or illuminated parts including 6 needles")
	frames(18001)
	assert(b.s.phase==Batch.IDLE and b.s.elapsed==0.)
	for name in ["KT02.out","KT06.allow","KT01.sample","KT01.transfer","KT04.approve","KT01.mixer"]:
		b.command(name)
		assert(b.s.phase==Batch.IDLE)
	b.command("KT01.load")
	frames(17999)
	assert(b.s.phase==Batch.MIX)
	frames(2)
	assert(b.s.phase==Batch.LOST)
	print("CLOCK PASS pending, protected sequence, deadline")
	for f in range(1,6):
		for speed in range(1,6):
			b.reset()
			b.command("KT01.load")
			b.command("KT01.mixer")
			for i in absi(f-2): b.command("KT01.feed",signi(f-2))
			for i in absi(speed-2): b.command("KT01.speed",signi(speed-2))
			for i in 100:
				var p := b.setpoint()
				if p>3.45 or p<2.65:
					b.command(b.goal()[0],1 if p<2.65 else -1)
				frames(15)
				if b.s.phase==Batch.SAMPLE: break
			assert(b.s.phase==Batch.SAMPLE)
	print("MIX PASS 25 initial settings recovered with hints")
	b.command("KT01.sample")
	b.command("KT04.hold")
	b.command("KT01.sample")
	assert(b.s.phase==Batch.SAMPLE)
	b.command("KT04.request")
	b.command("KT01.sample")
	b.command("KT04.compare")
	b.command("KT04.approve")
	b.command("KT01.transfer")
	assert(b.s.phase==Batch.READY)
	b.command("KT02.receive")
	b.command("KT01.transfer")
	frames(100)
	assert(b.pressure_b()>0.)
	b.command("KT01.stop")
	assert(b.s.phase==Batch.READY and b.pressure_b()==0.0)
	b.command("KT01.transfer")
	frames(315)
	var snapshot := b.s.duplicate()
	b.command("KT02.cooler")
	for i in 3: b.command("KT02.cold")
	frames(600)
	assert(b.s.risk>0. and b.s.phase==Batch.COOL)
	frames(500)
	assert(b.s.phase==Batch.LOST and "замёрзла" in b.s.reason)
	b.s=snapshot
	b.command("KT02.cooler")
	b.command("KT02.cold")
	frames(520)
	assert(b.s.progress>0.)
	b.command("KT02.stop")
	assert(b.s.progress==0.)
	b.command("KT02.cooler")
	frames(410)
	assert(b.s.phase==Batch.LAB)
	for k in ["KT02.inspect","KT06.check","KT06.retry"]:
		b.command(k)
	assert(b.s.phase==Batch.COOL)
	frames(375)
	for k in ["KT02.inspect","KT06.check","KT06.allow","KT02.out"]:
		b.command(k)
	frames(120)
	b.command("KT02.stop")
	var poured: float = b.s.delivered
	frames(90)
	assert(poured>0 and b.s.delivered==poured)
	b.command("KT02.out")
	frames(500)
	assert(b.s.phase==Batch.WON and b.s.delivered==20.)
	assert(b.s.repeat_count==2 and b.s.stops==3)
	print("BATCH PASS reject, repeat, interlocks, freeze, stop and resume, no duplicate product")
	quit()
