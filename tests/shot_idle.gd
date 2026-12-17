extends SceneTree
## Each character in the middle of their idle action.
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
	for h in get_nodes_in_group("hud"):
		h.visible = false
	var cam := Camera3D.new()
	cam.fov = 38.0
	main.add_child(cam)
	cam.make_current()
	var wanted := {&"engineer": 1.9, &"explorer": 1.45, &"scientist": 1.0}
	for a in get_nodes_in_group("astronauts"):
		a._idle_time = Astronaut.IDLE_AFTER
	var i := 0
	for id in wanted:
		var a: Astronaut = null
		for c in get_nodes_in_group("astronauts"):
			if c.role.id == id:
				a = c
		await _f(int(60.0 * float(wanted[id])))
		print("DBG ", id, " idling=", a.idling, " t=", a._idle_time, " floor=", a.is_on_floor(), " vel=", a.velocity.length(), " scripted=", a.scripted, " pressed=", Input.is_anything_pressed(), " skill=", a._skill_down, " air=", a._idle_air, " swing=", a.model._swing_t, " jet=", a.jetting, " hp=", a.health)
		var up: Vector3 = a.get_up()
		var fwd: Vector3 = SphereWalker.tangent(a.heading, up)
		var side := fwd.cross(up)
		var target: Vector3 = a.global_position + up * 1.3
		cam.global_position = target + (fwd * 1.0 + side * 0.55).normalized() * 5.2 + up * 0.4
		cam.look_at(target, up)
		await _f(2)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/shots/idle_%s.png" % [OS.get_environment("SHOTDIR"), id])
		i += 1
	# the explorer's axe, shortly after the throw
	var ex: Astronaut = null
	for c in get_nodes_in_group("astronauts"):
		if c.role.id == &"explorer":
			ex = c
	var n0: int = ex.role.axes_thrown
	while ex.role.axes_thrown == n0:
		await _f(1)
	await _f(36)
	var up2: Vector3 = ex.get_up()
	var f2: Vector3 = SphereWalker.tangent(ex.heading, up2)
	var tg: Vector3 = ex.global_position + f2 * 1.8 + up2 * 0.8
	cam.global_position = tg + (f2.cross(up2) * 0.9 - f2 * 0.6).normalized() * 3.4 + up2 * 0.6
	cam.look_at(tg, up2)
	await _f(2)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/idle_axe.png" % OS.get_environment("SHOTDIR"))
	quit()
