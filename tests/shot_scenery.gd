extends SceneTree
## Close-up of each planet's scenery: puts the lead beside the nearest big rock / crystal / spike.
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
	for id in OS.get_environment("STAGES").split(","):
		StageDef.current = id
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		current_scene = main
		await _f(20)
		var best: Node3D = null
		for body in main.get_node("Scenery").get_children():
			if body is StaticBody3D:
				var d: float = (body as Node3D).global_position.distance_to(Vector3(0, 60, 0))
				if best == null or d < best.global_position.distance_to(Vector3(0, 60, 0)):
					best = body
		var target := best.global_position.normalized()
		var lead: Astronaut = main.player
		var start := (best.global_position + best.global_basis.x * 4.5).normalized() * 60.3
		lead.teleport_to(start, -best.global_basis.x)
		await _f(30)
		main.cam_rig.toggle_mode()
		main.cam_rig._heading = SphereWalker.tangent(best.global_position - lead.global_position, lead.get_up())
		main.cam_rig._pitch = -0.1
		await _f(30)
		await _shot("scen_%s" % id)
		main.queue_free()
		await _f(5)
	quit()
