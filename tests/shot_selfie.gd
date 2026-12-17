extends SceneTree
## Selfie shots: the three famous poses on the three characters.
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
	await _f(300)
	for d in get_nodes_in_group("drones"):
		d.queue_free()
	main.start_selfie()
	await _f(20)
	var s: SelfieMode = main.selfie
	var set_ := [["heart", "kiss", "peace_leg"], ["star", "cheer", "hero"]]
	var n := 0
	for combo in set_:
		var i := 0
		for a in get_nodes_in_group("astronauts"):
			s.set_pose(a, combo[i])
			i += 1
		await _f(50)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/shots/selfie_%d.png" % [OS.get_environment("SHOTDIR"), n])
		n += 1
	quit()
