# Run from the project directory with godot --headless --fixed-fps 60 --script ../rails_test.gd.
extends SceneTree

const Walker := preload("res://walk.gd")
const Collision := preload("res://collision.res")
const MODES := {KEY_NONE: "walk", KEY_SHIFT: "run", KEY_CTRL: "crouch"}
const STAIR_CENTER := 10.48
const LANDING_HEIGHT := 4.5
const RAIL_OFFSET := 1.17
const RAIL_RADIUS := 0.053

var player := Walker.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _key(k: Key, down: bool) -> void:
	if k == KEY_NONE:
		return
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", tag, " at ", player.position)


func _place(feet: Vector3) -> void:
	var eye := feet + Vector3.UP * (Walker.EYE + .09)
	player.warp(eye, eye + Vector3.FORWARD)
	await _ticks(14)


# Measure the capsule centre relative to each visible rail. A wall behind the rail
# must not conceal a missing rail, and an oversized collider must not narrow the path.
func _push(feet: Vector3, direction: Vector3, to_rail: float, key: Key, mode: Key, tag: String) -> void:
	await _place(feet)
	var start := player.position
	var contact := to_rail - RAIL_RADIUS - Walker.RADIUS
	var maximum := 0.0
	var top_speed := 0.0
	var on_walkway := player.is_on_floor()
	_key(mode, true)
	_key(key, true)
	for i in 55:
		await physics_frame
		top_speed = maxf(top_speed, player.velocity.dot(direction))
		maximum = maxf(maximum, (player.position - start).dot(direction))
		on_walkway = on_walkway and player.is_on_floor() and absf(player.position.y - start.y) < .07
	var forward := (player.position - start).dot(direction)
	var stopped := absf(forward - contact) <= .075 and maximum <= contact + .075
	var correct_mode := top_speed > 3.0 and top_speed < 4.5
	if mode == KEY_CTRL:
		correct_mode = player.camera.position.y < 1.0 and top_speed > 1.5 and top_speed < 2.5
	elif mode == KEY_SHIFT:
		correct_mode = top_speed > 4.5
	_check(stopped and on_walkway and correct_mode, "%s %s travel=%.3f expected=%.3f grounded=%s speed=%.1f" % [
		tag, MODES[mode], maximum, contact, on_walkway, top_speed])
	_key(key, false)
	_key(mode, false)
	await _ticks(4)


# Cover the full length of the stairs close to each rail, including both transitions.
func _traverse(x: float, up: bool) -> void:
	var start := Vector3(x, 0, 7.9) if up else Vector3(x, LANDING_HEIGHT, -5.7)
	await _place(start)
	var k := KEY_W if up else KEY_S
	_key(k, true)
	var elapsed := 0
	for i in 265:
		await physics_frame
		elapsed += 1
		if (player.position.z < -5.35 if up else player.position.z > 7.72):
			break
	_key(k, false)
	await _ticks(10)
	var level := LANDING_HEIGHT if up else 0.0
	var ok := elapsed < 255 and absf(player.position.y - level) < .05 and player.is_on_floor()
	_check(ok and absf(player.position.x - x) < .10, "traverse x=%.2f up=%s ticks=%d" % [x, up, elapsed])


func _run() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = Collision
	body.add_child(shape)
	root.add_child(body)
	root.add_child(player)
	for side in [-1, 1]:
		for z in [6.45, 3.8, 1.42, -.45, -2.62]:
			var h: float = (7.22 - z) * LANDING_HEIGHT / 10.2
			var feet := Vector3(side * STAIR_CENTER, h, z)
			for lateral in [-1, 1]:
				var key: Key = KEY_A if lateral < 0 else KEY_D
				for mode in MODES:
					await _push(feet, Vector3.RIGHT * lateral, RAIL_OFFSET, key, mode,
						"ramp side=%d z=%.2f dx=%d" % [side, z, lateral])
		for mode in MODES:
			await _push(Vector3(side * STAIR_CENTER, LANDING_HEIGHT, -5.65), Vector3.LEFT * side,
				STAIR_CENTER - 9.0, KEY_D if side < 0 else KEY_A, mode, "landing side=%d" % side)
		for offset in [-.69, .69]:
			for up in [false, true]:
				await _traverse(side * STAIR_CENTER + offset, up)
	for x in [-7.43, 0.0, 7.43]:
		for mode in MODES:
			await _push(Vector3(x, LANDING_HEIGHT, -8.92), Vector3.BACK, .96, KEY_S, mode, "bridge x=%.2f" % x)
	print("RAILS checks=", checks, " failed=", failed, " triangles=", Collision.get_faces().size() / 3)
	quit(1 if failed else 0)
