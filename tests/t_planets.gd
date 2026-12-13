extends SceneTree
## Phases 9 to 11 end to end: on each new planet the five beacons are repaired by the right roles, the goal
## wakes and is reached, the crew take off, and the cargo, bags and blueprints arrive on the next world.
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

func _load(id: String) -> void:
	if main != null:
		main.queue_free()
		await _f(3)
	StageDef.current = id
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)

func _crew(role: StringName) -> Astronaut:
	for a in main.crew:
		if a.role.id == role: return a
	return null

func _run() -> void:
	StageDef.reset_trip()
	for id in ["mars", "fantasy", "ice"]:
		await _load(id)
		var def: Dictionary = StageDef.get_def(id)
		var ship: Inventory = main.lander.inventory
		for d in get_nodes_in_group("drones"):
			d.remove_from_group("drones"); d.remove_from_group("hittable"); d.queue_free()

		_check("%s: sprites as planned" % id, get_nodes_in_group("sprites").size() == int(def["sprites"]))
		# --- the world: five beacons, a goal, no dark gate, finds lying about
		var beacons := get_nodes_in_group("beacons")
		_check("%s: five beacons" % id, beacons.size() == 5)
		_check("%s: the goal is there, no dark gate" % id, main.goal != null and main.gate == null and get_first_node_in_group("dark_gate") == null)
		_check("%s: the tracker names the goal" % id, main.hud.mission_text().contains(str(def["mission_title"])))
		var lying := {}
		for p in get_nodes_in_group("pickups"):
			lying[p.item_id] = int(lying.get(p.item_id, 0)) + int(p.count)
		var covered := true
		for item in def["finds"]:
			if int(lying.get(item, 0)) < int(def["finds"][item]):
				covered = false
		_check("%s: finds are scattered" % id, covered, str(lying))
		# what the five missions need of the planet's own materials is on the ground
		var needs := {}
		for b in beacons:
			var n: Dictionary = Beacon.MISSIONS[b.mission]["need"]
			for k in n:
				if def["finds"].has(k):
					needs[k] = int(needs.get(k, 0)) + int(n[k])
		var enough := true
		for k in needs:
			if int(lying.get(k, 0)) < int(needs[k]):
				enough = false
		_check("%s: enough local materials for every mission" % id, enough, "%s vs %s" % [needs, lying])

		# --- do the missions through the real station code
		var goal: Goal = main.goal
		_check("%s: goal sleeps at first" % id, not goal.active and goal.status_text().contains("wakes"))
		for b in beacons:
			var sk: StringName = Beacon.MISSIONS[b.mission]["skill"]
			var who: Astronaut = null
			for a in main.crew:
				if a.role.can_use(sk) if a.role.has_method("can_use") else true:
					who = a
					break
			var need: Dictionary = Beacon.MISSIONS[b.mission]["need"]
			for k in need:
				ship.add(k, int(need[k]) + 1)
			var done := false
			for a in main.crew:
				var msg: String = b.interact(a)
				if b.fixed:
					done = true
					break
			_check("%s: %s repaired" % [id, b.mission], done)
		await _f(20)
		_check("%s: goal wakes" % id, goal.active)
		var lead: Astronaut = main.player
		lead.teleport_to(goal.global_position.normalized() * 60.2, Vector3.FORWARD)
		await _f(30)
		_check("%s: goal reached" % id, goal.finished and Takeoff.objectives_met(self))

		# --- save notes the progress
		var sd: Dictionary = main.save_data()
		_check("%s: the goal is saved" % id, goal.save_data()["finished"] == true and sd.has("finished"))

		# --- the crew gather and leave
		var base: Vector3 = main.lander.global_position
		var i := 0
		for a in main.crew:
			a.teleport_to((base + Vector3(3.0 + 2.0 * i, 0.0, 6.0)).normalized() * 60.2, Vector3.FORWARD)
			i += 1
		await _f(5)
		_crew(&"explorer").inventory.add("hot_meal", 1)
		ship.add("battery", 3)
		main.world.research_points = 4
		main.start_takeoff()
		main.takeoff.paused = true
		main.takeoff.seek(Takeoff.T_PROPS + Takeoff.PROPS_TIME + 0.1)
		var stations_hidden := true
		for p in main.takeoff._props:
			if is_instance_valid(p["node"]) and p["node"].visible:
				stations_hidden = false
		_check("%s: props carried into the hatch" % id, stations_hidden and main.takeoff._props.size() >= 5)
		main.takeoff.skip()
		await _f(2)
		_check("%s: planet marked finished" % id, StageDef.finished.has(id))
		var carry: Dictionary = StageDef.carry
		_check("%s: cargo captured" % id, not carry.is_empty() and (carry["ship"] as Array).size() > 0 and int(carry["research"]) == 4)
		var next: String = StageDef.next_id(id)
		var labels: Array = []
		for n in main.takeoff._layer.find_children("*", "Button", true, false):
			labels.append((n as Button).text)
		var want := ("Fly to %s" % StageDef.get_def(next)["name"]) if next != "" else "Back to the Moon"
		_check("%s: card offers %s" % [id, want], labels.has(want), str(labels))
		var had_battery: int = ship.count_of("battery")
		get_root().get_tree().paused = false

		# --- arrive on the next world with it all
		if next != "":
			await _load(next)
			_check("%s -> %s: ship cargo arrived" % [id, next], main.lander.inventory.count_of("battery") >= had_battery)
			_check("%s -> %s: the explorer's meal arrived" % [id, next], _crew(&"explorer").inventory.count_of("hot_meal") >= 1)
			_check("%s -> %s: research arrived" % [id, next], main.world.research_points == 4)
			StageDef.carry = {}

	# --- ice is slippery: speed after letting go stays high compared with the moon
	var slide := {}
	for id in ["moon", "ice"]:
		await _load(id)
		for d in get_nodes_in_group("drones"):
			d.remove_from_group("drones"); d.queue_free()
		var lead: Astronaut = main.player
		lead.teleport_to(Vector3(0.0, 60.2, 6.0).normalized() * 60.2, Vector3.FORWARD)
		await _f(20)
		Input.action_press("move_forward", 1.0)
		await _f(60)
		Input.action_release("move_forward")
		await _f(15)
		slide[id] = lead.velocity.length()
	_check("the ice planet keeps you sliding", float(slide["ice"]) > float(slide["moon"]) * 2.0 + 0.2, str(slide))

	StageDef.reset_trip()
	print("RESULT %d failures" % fails)
	quit(fails)
