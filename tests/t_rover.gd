extends SceneTree
## Mars: red rovers with a solar panel and an antenna that shoot slow bolts at the crew.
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
func _fresh(id: String) -> void:
	if main != null:
		main.queue_free()
		await _f(3)
	StageDef.current = id
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
func _rovers() -> Array:
	return get_nodes_in_group("drones").filter(func(d): return d.kind == Drone.Kind.ROVER)

func _run() -> void:
	await _fresh("moon")
	_check("no rovers on the Moon", _rovers().is_empty())
	await _fresh("mars")
	var rs := _rovers()
	_check("Mars has five rovers", rs.size() == 5)
	_check("and no guard drones", get_nodes_in_group("drones").filter(func(d): return d.kind == Drone.Kind.GUARD).is_empty())
	_check("harvesters still work the ground", get_nodes_in_group("drones").any(func(d): return d.kind == Drone.Kind.HARVESTER))
	var near_beacon := false
	for r in rs:
		for b in get_nodes_in_group("beacons"):
			if r.global_position.distance_to(b.global_position) < 5.0: near_beacon = true
	_check("none of them sit on a beacon", not near_beacon)
	var r: Drone = rs[0]
	_check("it is hostile and hittable", r.is_hostile() and r.is_in_group("hittable") and r.hp == Drone.ROVER_HP)

	# one rover, one lead, a clear line
	for d in get_nodes_in_group("drones"):
		if d != r:
			d.remove_from_group("drones"); d.remove_from_group("hittable"); d.queue_free()
	var lead: Astronaut = main.player
	var up := Vector3(0.4, 1.0, 0.3).normalized()
	r.global_position = up * 60.35
	r.home = r.global_position
	var t := SphereWalker.any_tangent(up)
	lead.teleport_to((up * 60.35 + t * 8.0).normalized() * 60.35, -t)
	for a in main.crew:
		if a != lead:
			a.teleport_to((up * 60.35 - t * 40.0).normalized() * 60.35, t)
	lead.health = 3
	await _f(40)
	_check("the rover notices the crew", r.state in [Drone.State.CHASE, Drone.State.TELEGRAPH, Drone.State.RECOVER], str(r.state))
	var saw_telegraph := false
	var saw_shot := false
	for i in 400:
		await physics_frame
		if r.state == Drone.State.TELEGRAPH: saw_telegraph = true
		if get_nodes_in_group("rover_shots").size() > 0: saw_shot = true
		if saw_shot and lead.health < 3: break
	_check("it warns before it shoots", saw_telegraph)
	_check("it fires a bolt", saw_shot)
	_check("a bolt that connects costs a heart", lead.health < 3, str(lead.health))
	_check("it keeps its distance", r.global_position.distance_to(lead.global_position) > 4.0)

	# a hit from a tool still breaks it and drops iron ore among the loot
	r.hp = 1.0
	r.take_hit(5.0, lead)
	await _f(5)
	var ore := false
	for p in get_nodes_in_group("pickups"):
		if p.item_id == "iron_ore": ore = true
	_check("a broken rover drops iron ore", ore)

	# a bolt can be jumped: one fired at a lead that is high enough misses
	await _fresh("mars")
	var l2: Astronaut = main.player
	l2.health = 3
	var base := (Vector3(0.0, 1.0, 0.5).normalized()) * 60.35
	l2.teleport_to(base, Vector3.FORWARD)
	await _f(20)
	var tan := SphereWalker.any_tangent(base.normalized())
	var shot := RoverShot.fire(main, (base + tan * 2.0).normalized() * 60.35, base, null)
	l2.global_position += l2.get_up() * 2.5              # in mid-jump, well above the bolt
	await _f(30)
	_check("a bolt passes under a jumping astronaut", l2.health == 3, str(l2.health))
	await _f(240)
	_check("a bolt fades away by itself", not is_instance_valid(shot))

	# save and load keep the rovers
	var w: WorldState = main.world
	var data: Dictionary = w.save_data()
	_check("rovers are saved as kind 2", (data["drones"] as Array).any(func(d): return int(d["kind"]) == 2))
	print("RESULT %d failures" % fails)
	quit(fails)
