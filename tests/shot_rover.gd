extends SceneTree
## A red rover and the lead facing it, mid-warning.
var main: Node
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _run() -> void:
	Intro.forced = 0
	StageDef.current = "mars"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(20)
	var r: Drone = get_nodes_in_group("drones").filter(func(d): return d.kind == Drone.Kind.ROVER)[0]
	for d in get_nodes_in_group("drones"):
		if d != r: d.queue_free()
	var up := Vector3(0.4, 1.0, 0.3).normalized()
	r.global_position = up * 60.35
	r.home = r.global_position
	var t := SphereWalker.any_tangent(up)
	var lead: Astronaut = main.player
	lead.teleport_to((up * 60.35 + t * 9.0).normalized() * 60.3, -t)
	for a in main.crew:
		if a != lead: a.teleport_to((up * 60.35 + t * 11.0 + t.cross(up) * 2.0).normalized() * 60.3, -t)
	await _f(30)
	main.cam_rig.toggle_mode()
	main.cam_rig._heading = SphereWalker.tangent(r.global_position - lead.global_position, lead.get_up())
	main.cam_rig._pitch = -0.12
	var got := false
	for i in 300:
		await physics_frame
		if get_nodes_in_group("rover_shots").size() > 0:
			got = true
			await _f(6)
			break
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/rover.png" % OS.get_environment("SHOTDIR"))
	# close-up of the rover itself: a camera of our own, front three-quarter view
	var rup := r.get_up()
	var fwd := SphereWalker.tangent(r.heading, rup)
	var cam := Camera3D.new()
	cam.fov = 45.0
	main.add_child(cam)
	cam.global_position = r.global_position + rup * 1.6 + fwd * 3.4 + fwd.cross(rup) * 2.2
	cam.look_at(r.global_position + rup * 0.7, rup)
	cam.make_current()
	for h in get_nodes_in_group("hud"):
		h.visible = false
	await _f(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/rover_close.png" % OS.get_environment("SHOTDIR"))
	quit()
