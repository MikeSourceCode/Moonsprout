extends SceneTree
## Jump tricks: double hop, chain hop, long jump, ground pound. Run at the pole and on the moon's side
## (everything must work along the surface normal, not along world Y).
var fails := 0
var main: Node
var pl: Astronaut
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()

func _height() -> float:
	return pl.global_position.length() - 60.0
func _tap(action: String, frames := 2) -> void:
	Input.action_press(action)
	await _f(frames)
	Input.action_release(action)

## put the lead on the ground at `dir`, standing still, with the camera facing along the ground
func _stand_at(dir: Vector3) -> void:
	var up := dir.normalized()
	pl.teleport_to(up * 60.2, SphereWalker.any_tangent(up))
	pl.camera_rig.restore(pl.heading, -0.3)
	await _f(40)

## Wait until feet touch the ground; returns frames waited (cap 240).
func _until_landed(max_f := 240) -> int:
	var n := 0
	while not pl.is_on_floor() and n < max_f:
		await _f(1)
		n += 1
	return n

func _peak_of_air_time() -> float:
	var peak := _height()
	var n := 0
	while n < 300:
		await _f(1)
		n += 1
		peak = maxf(peak, _height())
		if pl.is_on_floor() and n > 3:
			break
	return peak

func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	if main.get("_shadow_wall") != null:
		main._shadow_wall.queue_free()
		main._shadow_wall = null
	pl = main.player
	for d in get_nodes_in_group("drones"):          # keep this test about jumping, not fighting
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	for place in [["pole", Vector3(0, 1, 0)], ["side", Vector3(1, 0.1, 0.5)]]:
		var tag: String = place[0]
		var dir: Vector3 = place[1]
		print("--- at the %s" % tag)
		await _stand_at(dir)
		var base := _height()

		# plain jump (tap) for reference
		await _tap("jump", 1)
		var single := (await _peak_of_air_time()) - base
		await _f(40)                                   # long rest: no chain
		# double hop: tap, wait until falling, tap again
		await _tap("jump", 1)
		var n := 0
		while n < 120 and not (pl.velocity.dot(pl.get_up()) < 0.2):
			await _f(1); n += 1
		var h0 := _height() - base
		await _tap("jump", 1)
		var up_speed_after := pl.velocity.dot(pl.get_up())
		var double := (await _peak_of_air_time()) - base
		_check("%s: double hop gives a second boost in mid-air" % tag, up_speed_after > 2.5, "up speed %.2f" % up_speed_after)
		_check("%s: double hop goes clearly higher than one jump" % tag, double > single + 0.35, "single %.2f m, double %.2f m" % [single, double])
		await _f(40)

		# only ONE extra hop: a third tap in the air must not boost again
		await _tap("jump", 1)
		n = 0
		while n < 120 and not (pl.velocity.dot(pl.get_up()) < 0.2):
			await _f(1); n += 1
		await _tap("jump", 1)                          # the double hop
		await _f(20)
		var vy_before := pl.velocity.dot(pl.get_up())
		await _tap("jump", 1)                          # no more hops left
		var vy_after := pl.velocity.dot(pl.get_up())
		_check("%s: no third mid-air hop" % tag, vy_after <= vy_before + 0.2, "%.2f -> %.2f" % [vy_before, vy_after])
		await _until_landed()
		await _f(40)

		# chain hop: land and jump again at once, five times
		var peaks: Array[float] = []
		for i in 5:
			await _tap("jump", 1)
			peaks.append((await _peak_of_air_time()) - base)
			# peak function returns when the feet touch down: jump straight away (inside the window)
		print("   chain peaks: ", peaks)
		_check("%s: chain hops get higher (1<2<3<4)" % tag, peaks[0] < peaks[1] and peaks[1] < peaks[2] and peaks[2] < peaks[3], str(peaks))
		_check("%s: chain bonus is capped (5th ~ 4th)" % tag, absf(peaks[4] - peaks[3]) < 0.15, str(peaks))
		await _f(60)
		await _tap("jump", 1)
		var after_rest := (await _peak_of_air_time()) - base
		_check("%s: waiting resets the chain" % tag, absf(after_rest - peaks[0]) < 0.15, "%.2f vs %.2f" % [after_rest, peaks[0]])
		await _f(40)

		# long jump: run + duck + jump travels far and low
		await _stand_at(dir)
		Input.action_press("move_forward")
		await _f(40)
		var p0 := pl.global_position
		var top := 0.0
		Input.action_press("duck")
		await _tap("jump", 1)
		Input.action_release("move_forward")
		var m := 0
		var flat_before := 0.0
		while m < 240:
			await _f(1); m += 1
			top = maxf(top, _height() - base)
			if pl.is_on_floor() and m > 5: break
		var travelled := pl.global_position.distance_to(p0)
		Input.action_release("duck")
		_check("%s: long jump covers a lot of ground" % tag, travelled > 5.5, "%.1f m" % travelled)
		_check("%s: long jump arc is low" % tag, top < single + 0.1, "peak %.2f vs jump %.2f" % [top, single])
		await _f(60)
		await _stand_at(dir)
		Input.action_press("move_forward")
		await _f(40)
		p0 = pl.global_position
		await _tap("jump", 1)
		Input.action_release("move_forward")
		m = 0
		while m < 240:
			await _f(1); m += 1
			if pl.is_on_floor() and m > 5: break
		var normal_travel := pl.global_position.distance_to(p0)
		_check("%s: long jump goes farther than a walking jump" % tag, travelled > normal_travel + 1.5, "%.1f vs %.1f" % [travelled, normal_travel])
		await _f(40)

		# ground pound
		await _stand_at(dir)
		var pounds := [0]
		var hit := [Vector3.ZERO]
		pl.ground_pounded.connect(func(pt: Vector3, r: float) -> void:
			pounds[0] += 1
			hit[0] = pt)
		await _tap("jump", 1)
		await _f(8)
		await _tap("duck", 2)
		var down_speed := 0.0
		var k := 0
		while k < 120 and not (pl.is_on_floor() and k > 3):
			await _f(1); k += 1
			down_speed = maxf(down_speed, -pl.velocity.dot(pl.get_up()))
		await _f(2)
		_check("%s: pound slams downward fast" % tag, down_speed > 12.0, "%.1f m/s" % down_speed)
		_check("%s: pound lands once and fires the shockwave" % tag, pounds[0] == 1 and hit[0].distance_to(pl.global_position) < 0.6, "pounds=%d" % pounds[0])
		# frozen for a moment after the slam
		Input.action_press("move_forward")
		var q0 := pl.global_position
		await _f(8)
		var moved_locked := pl.global_position.distance_to(q0)
		await _f(40)
		var q1 := pl.global_position
		await _f(30)
		var moved_free := pl.global_position.distance_to(q1)
		Input.action_release("move_forward")
		_check("%s: can't steer right after the slam, can later" % tag, moved_locked < 0.3 and moved_free > 2.0, "locked %.2f m, free %.2f m" % [moved_locked, moved_free])
		_check("%s: tricks leave the walker upright on the ground" % tag, absf(pl.global_position.length() - 60.0) < 0.4 and pl.get_up().dot(pl.global_position.normalized()) > 0.99)
		await _f(30)
	print("RESULT %d failures" % fails)
	quit()
