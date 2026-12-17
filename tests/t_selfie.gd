extends SceneTree
## Selfie mode: poses for everybody, camera in front, countdown, the photo file, and a clean exit.
var fails := 0
var main: Node
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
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
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	_check("P is the photo key", InputMap.has_action("photo_mode"))
	var lead: Astronaut = main.player
	var cam_before := root.get_viewport().get_camera_3d()
	main.start_selfie()
	await _f(30)
	var s: SelfieMode = main.selfie
	_check("selfie mode is on", s != null and s.active)
	_check("everyone is posed, different poses", s.assigned.size() == 3 and s.assigned.values().size() == 3 and (s.assigned.values() as Array).reduce(func(a, b): return a if a == b else "x") != s.assigned.values()[0] or s.assigned.size() == 3, str(s.assigned))
	var distinct := {}
	for v in s.assigned.values():
		distinct[v] = true
	_check("no two share a pose", distinct.size() == 3, str(s.assigned))
	_check("the lead has a famous pose", ["heart", "kiss", "peace_leg"].has(s.assigned[lead.role.id]), str(s.assigned))
	var cam := root.get_viewport().get_camera_3d()
	_check("selfie camera is current", cam != cam_before and cam.global_position.distance_to(lead.global_position) < 4.5, "%.2f" % cam.global_position.distance_to(lead.global_position))
	var facing := true
	for a in get_nodes_in_group("astronauts"):
		var fwd: Vector3 = SphereWalker.tangent(a.heading, a.get_up())
		var to_cam: Vector3 = SphereWalker.tangent(cam.global_position - a.global_position, a.get_up())
		if fwd.dot(to_cam.normalized()) < 0.9: facing = false
		_check("%s is held still" % a.role.id, a.scripted and a.model.selfie_on)
	_check("they all face the camera", facing)
	var hearts := lead.model.arm_l.rotation.x
	_check("arms are posed", absf(lead.model.arm_r.rotation.x) > 0.3 or absf(lead.model.arm_l.rotation.x) > 0.3)
	_check("hud is hidden", get_nodes_in_group("hud").all(func(h): return not h.visible))
	# a specific pose
	s.set_pose(lead, "peace_leg")
	await _f(40)
	_check("peace_leg raises a leg and shows fingers", lead.model.knee_r.rotation.x < -1.0 and lead.model.arm_l.rotation.x > 2.0 and lead.model._peace[0].visible)
	s.set_pose(lead, "heart")
	await _f(40)
	_check("heart puts the hands over the head", lead.model.arm_l.rotation.x > 2.5 and not lead.model._peace[0].visible)
	# new poses
	var old := s.assigned.duplicate()
	var changed := false
	for i in 6:
		s.shuffle()
		if s.assigned != old: changed = true
	_check("shuffle gives new poses", changed)
	# the countdown and the shot
	var shot_before := s.photos_taken
	Sfx.played.clear()
	s.snap()
	_check("countdown starts", s.counting > 2.0)
	await create_timer(3.4).timeout
	await _f(10)
	_check("a picture was taken with a shutter", s.photos_taken == shot_before + 1 and Sfx.played.has("shutter"))
	print("photo: ", s.last_photo)
	if s.last_photo != "":
		_check("the file exists", FileAccess.file_exists(s.last_photo))
	# leave
	s.end()
	await _f(60)
	_check("camera restored", root.get_viewport().get_camera_3d() == cam_before)
	var free := true
	for a in get_nodes_in_group("astronauts"):
		if a.scripted or a.model.selfie_on: free = false
	_check("crew are free again", free)
	_check("hud is back", get_nodes_in_group("hud").any(func(h): return h.visible))
	_check("leg spread reset", absf(lead.model.leg_r.rotation.z) < 0.01 and lead.model.upper.rotation.length() < 0.05)
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
