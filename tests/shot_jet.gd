extends SceneTree
## The lead flying with the jetpack (third-person camera) with the AIR bar visible.
var main: Node
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _run() -> void:
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(40)
	var pl: Astronaut = main.player
	Input.action_press("jump"); await _f(3); Input.action_release("jump")
	await _f(20)
	Input.action_press("jump")
	await _f(75)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR") + "/shots/jet.png")
	Input.action_release("jump")
	quit()
