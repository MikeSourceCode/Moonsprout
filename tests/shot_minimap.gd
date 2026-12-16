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
	await _f(40)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR") + "/shots/minimap.png")
	quit()
