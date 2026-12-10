extends SceneTree
# Do footsteps fire, are prints stamped, and do they sit on the ground (distance from moon centre)?
var main: Node
var steps := 0

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await _frames(5)
	if main.get("_shadow_wall") != null:
		main._shadow_wall.queue_free()
		main._shadow_wall = null
	var pl = main.player
	pl.model.footstep.connect(func(_l): steps += 1)
	Input.action_press("move_forward")
	await _frames(60 * 6)
	Input.action_release("move_forward")
	var fp = main.footprints
	var vis := 0
	var bad := 0
	var rs: Array[float] = []
	for m in fp._meshes:
		if m.visible:
			vis += 1
			var xf: Transform3D = m.global_transform
			if not xf.basis.is_finite() or xf.basis.get_scale().length() < 0.5:
				bad += 1
			rs.append(m.global_position.length())
	rs.sort()
	print("RESULT footstep_signals=%d visible_prints=%d degenerate_prints=%d" % [steps, vis, bad])
	if rs.size() > 0:
		print("RESULT print distance from centre: min=%.3f max=%.3f (ground is 60.000)" % [rs[0], rs[-1]])
	print("RESULT player arc moved, pos=%s" % [pl.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
	var ground_ok := rs.size() > 0 and rs[0] > 59.9 and rs[-1] < 60.2
	print("%s footprints: steps fired, prints stamped on the ground, none degenerate" % ("ok  " if (steps > 5 and vis > 10 and bad == 0 and ground_ok) else "FAIL"))
	quit()
