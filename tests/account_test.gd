extends SceneTree
# Use a private config under test logs. Keep the actual user profile untouched.
const Main := preload("res://main.gd")
const Job := preload("res://production.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := Main.new()
	scene.account_path=ProjectSettings.globalize_path("res://../artifacts/Hall12/logs/crew-check.cfg")
	root.add_child(scene)
	current_scene=scene
	for frame in 6: await process_frame
	var j := Job.new()
	j.start(215,false,true)
	scene.sync_account(j)
	j.buy()
	scene.sync_account(j)
	scene.balance=0
	scene.discovery=false
	scene.fuse=false
	scene.profile=ConfigFile.new()
	scene.load_account()
	assert(scene.balance==135 and scene.fuse and scene.discovery)
	scene.choose(false)
	var job:Job = scene.shift.job
	assert(job.insured and job.wallet==135 and job.discovered)
	for i in 3:
		job.collect(1)
		job.command("KT01.load")
	job.command("KT01.mixer")
	job.tick(10.)
	for frame in 6: await physics_frame
	scene.load_account()
	assert(not scene.fuse and scene.balance==135 and not job.dead and not job.danger())
	print("SAVE PASS credits, discovery, purchased fuse, single use and reload (test file)")
	quit()
