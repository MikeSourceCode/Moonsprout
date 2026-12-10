extends SceneTree
var main: Node
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _arc(p: Vector3) -> float:
	return rad_to_deg(acos(clampf(p.normalized().dot(Vector3.UP), -1, 1)))
func _go(dir: Vector3, secs: int) -> float:
	var pl = main.player
	pl.global_position = Vector3(0, 60.3, 0)
	pl.velocity = Vector3.ZERO
	main.cam_rig.set("_heading", dir)
	await _f(30)
	Input.action_press("move_forward")
	await _f(60 * secs)
	Input.action_release("move_forward")
	return _arc(pl.global_position)
func _run() -> void:
	await _f(20)
	var pl = main.player
	print("RESULT spawn y after settling: %.2f (60 expected), arc %.2f deg" % [pl.global_position.y, _arc(pl.global_position)])
	var sun: Vector3 = -main._sun.global_transform.basis.z
	sun.y = 0
	sun = sun.normalized()
	var toward: float = await _go(sun, 12)
	print("RESULT toward dark side stops at arc %.1f deg (wall expected near 19.5)" % toward)
	var away: float = await _go(-sun, 12)
	print("RESULT away from dark side reaches arc %.1f deg (free walking)" % away)
	print("%s the wall stops walkers at about 1/3 radius, the other way is free" % ("ok  " if (toward > 14.0 and toward < 21.0 and away > 40.0) else "FAIL"))
	quit()
