extends SceneTree
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _run() -> void:
	Intro.forced = 0
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	var pl: Astronaut = main.player
	var up := pl.get_up()
	var fwd := SphereWalker.tangent(pl.camera_rig.get_heading(), up)
	for i in 6:
		Stud.spawn(main, (pl.global_position + fwd * (4.0 + i * 2.0)).normalized() * 60.0, 1)
	Stud.ring(main, (pl.global_position + fwd * 10.0).normalized() * 67.0 , fwd.cross(up), 2.5, 8, 3)
	Profile.studs = 128
	await _f(20)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR") + "/shots/studs.png")
	quit()
