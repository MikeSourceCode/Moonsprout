extends SceneTree
## The Moon Stomper from the front and from the crew's side.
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
	await _f(60)
	for d in get_nodes_in_group("drones"):
		d.queue_free()
	for b in get_nodes_in_group("beacons"):
		b.fixed = true
	await _f(400)
	var boss: WalkerBoss = main.boss_fight.boss
	boss._shot_t = 99.0
	boss._stomp_t = 99.0
	var cam := Camera3D.new()
	cam.fov = 50.0
	main.add_child(cam)
	cam.make_current()
	var up: Vector3 = boss.up()
	var fwd: Vector3 = boss.heading
	var side := fwd.cross(up)
	var tg: Vector3 = boss.global_position + up * 3.8
	cam.global_position = tg + (fwd * 1.0 + side * 0.7).normalized() * 17.0 + up * 1.0
	cam.look_at(tg, up)
	await _f(3)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/boss_front.png" % OS.get_environment("SHOTDIR"))
	for h in get_nodes_in_group("hud"):
		h.visible = true
	main.cam_rig.camera.make_current()
	for a in get_nodes_in_group("astronauts"):
		a.teleport_to(boss.global_position.normalized().rotated(side.normalized(), -0.14) * 60.2, fwd)
	await _f(120)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/boss_play.png" % OS.get_environment("SHOTDIR"))
	quit()
