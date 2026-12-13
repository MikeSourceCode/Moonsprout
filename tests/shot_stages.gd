extends SceneTree
## Screenshots of every planet: the normal view, the sky, and a wide view. SHOTDIR as in the other shot scripts.
var main: Node
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/%s.png" % [OS.get_environment("SHOTDIR"), n])
func _run() -> void:
	Intro.forced = 0
	var only := OS.get_environment("STAGES")
	for id in (StageDef.ORDER if only == "" else only.split(",")):
		StageDef.current = id
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		current_scene = main
		await _f(30)
		main.cam_rig.toggle_mode()          # third person: the crew and the ground in one view
		await _f(40)
		await _shot("stage_%s_a" % id)
		main.cam_rig._pitch = 0.55
		await _f(10)
		await _shot("stage_%s_sky" % id)
		main.cam_rig._pitch = -0.15
		main.cam_rig._heading = main.cam_rig._heading.rotated(main.cam_rig._up, 2.2)
		await _f(10)
		await _shot("stage_%s_b" % id)
		main.queue_free()
		await _f(5)
	quit()
