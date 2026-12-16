extends SceneTree
## Studs: scattered on each planet, collected by walking into them, dropped by drones and beacons, saved.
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
	Profile.path = "user://test_profile_studs.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	Profile.reread()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	var pl: Astronaut = main.player
	var n0 := get_nodes_in_group("studs").size()
	_check("studs are scattered on the moon", n0 > 40, "%d studs" % n0)
	var airborne := 0
	for s in get_nodes_in_group("studs"):
		if s.value == 3:
			airborne += 1
	_check("some blue ones hang in the air for the jetpack", airborne >= 9, "%d" % airborne)
	# collect one by walking into it
	var s0 := Stud.spawn(main, pl.global_position + pl.get_up() * 0.0, 1, true)
	await _f(8)
	_check("a stud next to the lead is collected", Profile.studs >= 1 and not is_instance_valid(s0), "wallet %d" % Profile.studs)
	var before := Profile.studs
	var blue := Stud.spawn(main, pl.global_position, 3, true)
	await _f(8)
	_check("a blue stud is worth 3", Profile.studs == before + 3, "%d -> %d" % [before, Profile.studs])
	# a far stud is left alone
	var far := Stud.spawn(main, -pl.global_position.normalized() * 60.0, 1, true)
	await _f(8)
	_check("a far stud stays", is_instance_valid(far) and far.is_inside_tree())
	far.queue_free()
	# a burst waits a moment, then it is collected too
	var w0 := Profile.studs
	Stud.burst(main, pl.global_position, 5)
	await _f(5)
	_check("burst studs cannot be grabbed in the first instant", Profile.studs == w0)
	await _f(60)
	_check("burst studs are collected after the pop", Profile.studs > w0, "%d -> %d" % [w0, Profile.studs])
	# drones drop studs
	var d: Drone = get_nodes_in_group("drones")[0]
	var count_before := get_nodes_in_group("studs").size()
	d.global_position = -pl.global_position.normalized() * 60.5       # far from the crew
	d.take_hit(999.0)
	await _f(3)
	_check("a defeated drone drops studs", get_nodes_in_group("studs").size() >= count_before + 4, "%d -> %d" % [count_before, get_nodes_in_group("studs").size()])
	# wallet persists in the profile file
	Profile.tick(10.0)
	var kept := Profile.studs
	Profile.reread()
	_check("the wallet is kept in the profile file", Profile.studs == kept, "%d vs %d" % [Profile.studs, kept])
	# saved with the world: remaining studs come back, collected ones do not
	var data: Dictionary = main.world.save_data()
	var saved_n: int = (data["studs"] as Array).size()
	_check("the world save lists the remaining studs", saved_n == get_nodes_in_group("studs").size(), "%d" % saved_n)
	for st in get_nodes_in_group("studs").slice(0, 10):
		st.remove_from_group("studs")
		st.queue_free()
	main.world.load_data(data)
	await _f(3)
	_check("loading brings the studs back", get_nodes_in_group("studs").size() == saved_n, "%d" % get_nodes_in_group("studs").size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path))
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
