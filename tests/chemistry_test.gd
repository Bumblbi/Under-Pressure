extends SceneTree
# Test only the production rules. Separate walking tests cover the physical controls.
const Job = preload("res://production.gd")
var j := Job.new()

func load_mix(doses: Array) -> void:
	for id: int in doses:
		j.collect(id)
		j.command("KT01.load")
	assert(j.s.phase==Job.MIX)
	j.command("KT01.mixer")

func wait_for(phase: int, n: int=1400) -> void:
	for frame in n:
		if j.s.phase==phase: return
		j.tick(1./60.)
	assert(false,"Expected phase %d" % phase)

func finish() -> void:
	# Model a player retuning a dial to the nearest 0.05 once a second.
	for frame in 1500:
		if frame % 60==0:
			j.adjust("KT01.speed",snappedf((j.pressure_target()-j.setpoint())/.9,.05))
		j.tick(1./60.)
		if j.s.phase==Job.SAMPLE: break
	assert(j.s.phase==Job.SAMPLE)
	var locked: float = j.s.speed
	j.adjust("KT01.speed",1.)
	assert(j.s.speed==locked)
	for key:String in ["KT01.sample","KT04.compare","KT04.approve","KT02.receive","KT01.transfer","KT02.cooler"]:
		j.command(key)
	j.adjust("KT02.cold",j.s.cold_goal-j.s.cold)
	wait_for(Job.LAB)
	assert(absf(j.s.temp-j.cooling_target())<=j.cold_tolerance())
	j.adjust("KT02.cold",1.)
	assert(j.s.cold==j.s.cold_goal)
	for key:String in ["KT02.inspect","KT06.check","KT06.allow","KT02.out"]:
		j.command(key)
	wait_for(Job.WON)
	var current := j.wallet
	j.tick(2.)
	j.command("KT02.out")
	assert(j.wallet==current and j.s.delivered==20.)

func test_papers() -> void:
	var seen := {}
	var slots := {}
	for order in Job.JOBS.size():
		var variants := {}
		for i in 32:
			j.start(0,false,false)
			j.jobs[0]=order
			j._order(0.)
			assert(j.s.lot>=100 and j.s.lot<=999 and j.s.papers.size()==2)
			assert(j.s.papers[0].lot!=j.s.papers[1].lot and j.s.found==[false,false])
			var winner := 0 if j.s.papers[0].lot==j.s.lot else 1
			slots[winner] = true
			var current: Dictionary = j.s.papers[winner]
			var stale: Dictionary = j.s.papers[1-winner]
			assert(current.lot==j.s.lot and current.recipe==j.s.recipe)
			assert(stale.recipe!=current.recipe and stale.recipe!=j.secret)
			var a: Array = current.recipe.duplicate()
			var b: Array = stale.recipe.duplicate()
			a.sort()
			b.sort()
			assert(a==b)
			for id: int in a:
				seen[id] = true
			variants[str(current.recipe)] = true
			load_mix(stale.recipe)
			assert(j.danger())
		assert(variants.size()>1)
	assert(slots.size()==2 and seen.size()==Job.CODES.size())
	print("PAPERS PASS both locations, different lots, all codes, shuffled orders, misleading copies rejected")

func test_matrix() -> void:
	var total := 0
	for order in Job.JOBS.size():
		j.start(0,false,false)
		j.jobs[0]=order
		var results := {}
		for a in Job.CODES.size():
			for b in Job.CODES.size():
				for c in Job.CODES.size():
					# Repeat a single lot while enumerating every possible input.
					seed(1000+order)
					j._order(0.)
					var trial := [a,b,c]
					load_mix(trial)
					results[j.reaction]=results.get(j.reaction,0)+1
					total+=1
					if j.danger():
						assert(j.hazard_left()>=9.)
						var n := 0
						while n<3 and trial[n]==j.s.recipe[n]:
							n+=1
						assert(n<3 and trial!=j.secret)
						j.command("KT01.stop")
						assert(j.s.loads==trial.slice(0,n))
						assert(not j.s.committed and not j.danger() and j.s.phase==Job.IDLE and j.s.fine==25)
						load_mix(j.remaining())
						assert(j.reaction=="mix")
					elif trial==j.secret:
						assert(j.reaction=="rare")
					else:
						assert(j.reaction=="mix" and trial==j.s.recipe)
		assert(results.mix==1 and results.rare==1 and results.has("void") and results.has("blast") and results.has("slime") and results.has("foam"))
		j._order(0.)
		load_mix(j.s.recipe)
		finish()
		assert(j.s.pay==j.s.price and j.s.pay==j.wallet)
	print("MATRIX PASS ",total," combinations. All standard orders shipped. All wrong recipes recoverable.")

func test_controls() -> void:
	j.reset()
	for key: String in Job.DIALS:
		var field := key.get_slice(".",1)
		j.adjust(key,.017)
		assert(is_equal_approx(j.s[field],2.017))
		j.adjust(key,NAN)
		assert(is_equal_approx(j.s[field],2.017))
		j.adjust(key,1000.)
		assert(j.s[field]==5.)
		j.adjust(key,-1000.)
		assert(j.s[field]==1.)
	j.reset()
	load_mix(j.s.recipe)
	j.adjust("KT01.speed",(j.pressure_target()-j.setpoint())/.9)
	var initial := j.setpoint()
	j.tick(.1)
	assert(j.s.p>0. and j.s.p<initial and j.s.progress==0.)
	var last := initial
	for frame in 1200:
		j.tick(1./60.)
		assert(j.setpoint()>=last and j.setpoint()-last<.004)
		last = j.setpoint()
	assert(j.s.phase==Job.MIX and j.s.progress>0. and j.s.progress<1.)
	finish()
	for expose in [false,true]:
		j.reset()
		if expose: j.equip()
		load_mix(j.s.recipe)
		j.distance = 1.
		j.adjust("KT01.speed",3.)
		wait_for(Job.LOST)
		assert(j.dead and j.health==0. and j.reaction=="boom")
	j.reset()
	load_mix(j.s.recipe)
	j.adjust("KT01.speed",3.)
	for frame in 300: j.tick(1./60.)
	assert(j.s.risk>0.)
	j.command("KT01.stop")
	assert(j.s.risk==0. and not j.s.mixer)
	j.command("KT01.mixer")
	finish()
	print("DIALS PASS fine control, limits, interlocks, thickening, overpressure and manual restart")

func test_cooling() -> void:
	j.reset()
	# Isolate R-02 at its two boundaries. The full route is covered by finish().
	j.phase(Job.COOL)
	j.command("KT02.cooler")
	j.adjust("KT02.cold",3.)
	for frame in 210: j.tick(1./60.)
	var before: float = j.s.temp
	j.adjust("KT02.cold",-4.)
	assert(j.cold_setting()>before)
	j.tick(1./60.)
	assert(j.s.temp<before)
	for direction in [-1,1]:
		j.s.temp = j.cooling_target() + direction * j.cold_tolerance()
		j.s.jacket = j.s.temp
		j.adjust("KT02.cold",j.s.cold_goal - direction * j.cold_tolerance()/8. - j.s.cold)
		j.tick(1./60.)
		assert(j.s.progress>0.)
		j.adjust("KT02.cold",-.01*direction)
		j.tick(1./60.)
		assert(j.s.progress==0.)
	j.command("KT02.stop")
	assert(j.s.phase==Job.COOL and not j.s.cooler)
	j.command("KT02.cooler")
	j.adjust("KT02.cold",j.s.cold_goal-j.s.cold)
	wait_for(Job.LAB)
	print("COLD PASS delayed reversal, inclusive limits, lost hold, recovery")

func test_health() -> void:
	j.reset()
	j.equip()
	j.hurt(40.)
	assert(j.protected and j.health==90.)
	load_mix(j.s.recipe)
	finish()
	j.hurt(500.)
	assert(j.health==90. and not j.dead and j.advance())
	assert(j.health==90. and j.protected and j.s.found==[false,false])
	j.equip()
	j.hurt(40.)
	assert(not j.protected and j.health==50.)
	j.hurt(100.)
	assert(j.dead and j.health==0. and j.s.phase==Job.LOST)
	j.reset()
	assert(not j.dead and j.health==100. and not j.protected)
	print("HEALTH PASS protection, unprotected damage, fatal injury, order carryover and restart")

func _init() -> void:
	seed(4312)
	test_papers()
	test_matrix()
	test_controls()
	test_cooling()
	test_health()
	j.start(0,false,false)
	j.collect(0)
	j.collect(1)
	j.command("KT01.load")
	j.command("KT01.load")
	assert(j.s.loads==[1] and j.s.held==-1)
	j.command("KT01.stop")
	assert(j.s.loads.is_empty() and j.s.fine==0)
	for cycle in 2:
		load_mix([1,1,1])
		assert(j.reaction=="blast")
		j.command("KT01.stop")
		while not j.s.loads.is_empty():
			j.command("KT01.stop")
	assert(j.incidents==2 and j.s.fine==50)
	for id in [0,2]:
		j.reset()
		load_mix([id,id,id])
		j.tick(j.hazard_left()+.01)
		assert(j.s.phase==Job.IDLE and j.s.loads.is_empty() and j.s.fine==50 and not j.dead)
	for radius:float in [6.99,7.,8.]:
		for mode in ["blast","void"]:
			j.reset()
			j.distance=radius
			load_mix([1,1,1] if mode=="blast" else [j.secret[2],j.secret[1],j.secret[0]])
			assert(j.reaction==mode)
			j.tick(j.hazard_left()-.01)
			assert(j.s.phase==Job.MIX)
			j.tick(.02)
			assert(j.s.phase==Job.LOST and j.dead==(radius<7.))
	print("RISK PASS replace, drain, repeated faults, fine, automatic cleanup, lethal boundary, escape")
	j.start(79,false,false)
	j.buy()
	assert(j.wallet==79 and not j.insured)
	j.start(80,false,false)
	j.buy()
	j.buy()
	assert(j.wallet==0 and j.insured)
	load_mix([1,1,1])
	j.tick(10.)
	assert(not j.insured and not j.dead and j.s.fine==0 and not j.danger())
	load_mix(j.remaining())
	finish()
	assert(j.wallet==j.s.price)
	assert(j.advance())
	j.command("GL1.call")
	j.command("GL2.call")
	assert(j.notebook and j.s.answered)
	load_mix(j.secret)
	assert(j.s.rare and j.discovered)
	finish()
	assert(j.s.pay==j.s.price+Job.RARE_BONUS and j.earned==j.wallet)
	var bal:=j.wallet
	j.reset()
	assert(j.wallet==bal and j.discovered and not j.notebook and j.earned==0)
	j.tick(Job.DURATION-.1)
	assert(j.s.phase==Job.IDLE)
	j.tick(.2)
	assert(j.s.phase==Job.LOST and j.s.held==-1 and j.wallet==bal)
	print("ECONOMY PASS fuse, lab radio, rare payment, no duplicate pay, new shift, deadline")
	quit()
