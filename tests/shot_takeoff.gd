extends SceneTree
var main: Node
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_run()
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/%s.png" % [OS.get_environment("SHOTDIR"), n])
func _run() -> void:
	await _f(20)
	for b in get_nodes_in_group("beacons"):
		b.fixed = true
	get_first_node_in_group("stage_goal").finished = true
	var base: Vector3 = main.lander.global_position
	var i := 0
	for a in main.crew:
		a.teleport_to((base + Vector3(3.0 + 2.0 * i, 0.0, 6.0)).normalized() * 60.2, Vector3.FORWARD)
		i += 1
	await _f(5)
	main.start_takeoff()
	var to: Takeoff = main.takeoff
	to.paused = true
	for tt in [1.5, 4.5, 6.0, 8.0, 10.6, 11.9, 12.9, 13.8, 14.8, 16.0]:
		to.seek(tt)
		await _f(4)
		await _shot("take_%04d" % int(tt * 10))
	to.skip()
	await _f(4)
	await _shot("take_card")
	quit()
