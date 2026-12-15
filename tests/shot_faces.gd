extends SceneTree
## Face close-ups of the crew, from the front and three-quarters.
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
	await _f(20)
	for h in get_nodes_in_group("hud"):
		h.visible = false
	var cam := Camera3D.new()
	cam.fov = 22.0
	main.add_child(cam)
	cam.make_current()
	var i := 0
	for a in main.crew:
		var up: Vector3 = a.get_up()
		var fwd: Vector3 = SphereWalker.tangent(a.heading, up)
		var side := fwd.cross(up)
		var head: Vector3 = a.global_position + up * 1.5
		for view in [["front", fwd], ["three", (fwd + side * 0.9).normalized()]]:
			cam.global_position = head + (view[1] as Vector3) * 2.6 + up * 0.1
			cam.look_at(head, up)
			await _f(3)
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("%s/shots/face_%d_%s.png" % [OS.get_environment("SHOTDIR"), i, view[0]])
		i += 1
	quit()
