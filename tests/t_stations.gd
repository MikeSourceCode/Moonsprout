extends SceneTree
## Stations, role gating, build mode, research, cooking, farming, floodlights and saving them.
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
func _lead(id: StringName) -> Astronaut:
	while main.player.role.id != id:
		main._cycle_lead()
		await _f(2)
	return main.player
func _crew(id: StringName) -> Astronaut:
	for a in main.crew:
		if a.role.id == id: return a
	return null
func _stations() -> Array:     # mission beacons are stations too; this test counts only the buildable ones
	return get_nodes_in_group("stations").filter(func(s): return s.kind != "beacon")
func _wipe_stations() -> void:
	for s in _stations():
		s.remove_from_group("stations"); s.remove_from_group("floodlights"); s.queue_free()
	await _f(2)
## Stand the lead 12 m from the lander, facing away from it (so the preview lands ~17 m out).
func _stand_for_build(a: Astronaut, bearing := 1.0) -> void:
	var l: Vector3 = main.lander.global_position
	var up := l.normalized()
	var away := SphereWalker.any_tangent(up).rotated(up, bearing)
	var pos := (l + away * 12.0).normalized() * 60.2
	a.teleport_to(pos, away)
	await _f(30)

func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	var ship: Inventory = main.lander.inventory
	var w: WorldState = main.world
	var bm: BuildMode = main.build_mode

	# --- recipes
	var bad := 0
	var total := {}
	for k in Station.RECIPES:
		if Station.create(k) == null: bad += 1
		for id in Station.RECIPES[k]["cost"]:
			if not Items.is_valid(id): bad += 1
			if k != "floodlight": total[id] = int(total.get(id, 0)) + int(Station.RECIPES[k]["cost"][id])
	_check("every recipe has a station class and valid cost items", bad == 0)
	var affordable := true
	for id in total:
		if ship.count_of(id) < int(total[id]): affordable = false
	_check("starter ship cargo pays for the lab, galley and bed together", affordable, str(total))
	_check("floodlight starts locked, the rest open", not w.is_unlocked("floodlight") and w.is_unlocked("lab") and w.is_unlocked("galley") and w.is_unlocked("hydro_bed"))

	# --- build mode gating
	var ex := await _lead(&"explorer")
	bm.set_active(true)
	_check("explorer cannot enter build mode", not bm.active)
	var eng := await _lead(&"engineer")
	await _stand_for_build(eng)
	bm.set_active(true)
	_check("engineer can enter build mode", bm.active)
	bm.select(0)
	_check("the preview is a ghost, not a real station", _stations().is_empty())
	await _f(5)
	_check("preview spot is buildable here", bm.problem() == "", bm.problem())
	var struts_before := ship.count_of("aluminium_strut")
	var st: Station = bm.place()
	_check("placing builds the lab and pays its cost exactly", st is Lab and _stations().size() == 1 and ship.count_of("aluminium_strut") == struts_before - 12 and ship.count_of("battery") == 8 - 2 and ship.count_of("solar_panel") == 3)
	_check("station stands on the ground, upright", absf(st.global_position.length() - 60.0) < 0.05 and st.global_transform.basis.y.dot(st.global_position.normalized()) > 0.999)
	_check("a second one at the same spot is refused", bm.problem() == "Too close to another station")
	var cnt := _stations().size()
	bm.place()
	_check("refused placement builds nothing and costs nothing", _stations().size() == cnt and ship.count_of("aluminium_strut") == struts_before - 12)
	bm.select(3)
	_check("locked floodlight cannot be built", bm.problem().begins_with("Locked"))
	bm.select(1)
	eng.teleport_to(main.lander.global_position.normalized() * 60.2 + Vector3(0, 0, 0), eng.heading)
	await _f(20)
	var near_spot := bm.problem()
	_check("too close to the lander is refused", near_spot == "Too close to the lander", near_spot)
	await _stand_for_build(eng, -1.2)
	var saved := ship.count_of("aluminium_strut")
	ship.remove("aluminium_strut", saved - 3)
	await _f(3)
	_check("missing materials are named", bm.problem().begins_with("Missing"), bm.problem())
	ship.add("aluminium_strut", saved - 3)
	await _stand_for_build(eng, 2.4)
	bm.select(1); bm.place()
	bm.select(2)
	await _stand_for_build(eng, 3.6)
	bm.place()
	_check("galley and hydroponic bed built too", _stations().size() == 3, str(_stations().map(func(s): return s.kind)))
	await _lead(&"scientist")
	await _f(5)
	_check("switching lead leaves build mode", not bm.active)
	bm.set_active(false)

	var lab: Station = _stations().filter(func(s): return s.kind == "lab")[0]
	var galley: Station = _stations().filter(func(s): return s.kind == "galley")[0]
	var bed: Station = _stations().filter(func(s): return s.kind == "hydro_bed")[0]
	var sci := _crew(&"scientist"); var exp_ := _crew(&"explorer"); var eg := _crew(&"engineer")

	# --- gating
	_check("explorer cannot operate the lab", lab.interact(exp_).begins_with("Only the Scientist"), lab.interact(exp_))
	_check("engineer cannot operate the lab or the bed", lab.interact(eg).begins_with("Only the Scientist") and bed.interact(eg).begins_with("Only the Scientist"))
	_check("scientist cannot cook", galley.interact(sci).begins_with("Only the Explorer"))
	_check("the prompt says who may use it", lab.prompt_text(eg).contains("only the Scientist") and lab.prompt_text(sci).begins_with("[E]"), lab.prompt_text(eg))

	# --- lab
	sci.inventory.clear(); ship.remove("glow_crystal", 99); ship.remove("ancient_chip", 99)
	_check("lab with nothing to study says so", lab.interact(sci).begins_with("Nothing to study"))
	ship.add("glow_crystal", 1)
	var msg: String = lab.interact(sci)
	_check("lab starts researching and takes the find", msg.begins_with("Researching") and ship.count_of("glow_crystal") == 0 and lab.research_left > 7.0, msg)
	_check("a busy lab says so", lab.interact(sci).begins_with("The lab is busy"))
	await _f(520)
	_check("first research unlocks the floodlight blueprint", w.is_unlocked("floodlight") and lab.research_left == 0.0)
	sci.inventory.add("ancient_chip", 1)
	lab.interact(sci)
	await _f(520)
	_check("later research gives a data point", w.research_points == 1 and sci.inventory.count_of("ancient_chip") == 0)

	# --- galley and eating
	ship.remove("sprout", 99); exp_.inventory.clear()
	_check("galley without sprouts refuses", galley.interact(exp_).begins_with("Need"))
	exp_.inventory.add("sprout", 2)
	var rations := ship.count_of("ration_pack")
	galley.interact(exp_)
	_check("cooking uses 2 sprouts and 1 ration", exp_.inventory.count_of("sprout") == 0 and ship.count_of("ration_pack") == rations - 1 and galley.cooking_left > 5.0)
	await _f(400)
	_check("meals are ready after the cook time", galley.ready_meals == 2 and galley.cooking_left == 0.0)
	galley.interact(exp_)
	_check("the explorer collects 2 hot meals", exp_.inventory.count_of("hot_meal") == 2 and galley.ready_meals == 0)
	exp_.health = 1
	var ate := exp_.eat()
	_check("eating heals one heart and gives a speed boost", ate and exp_.health == 2 and exp_.buff_time > 50.0 and exp_.inventory.count_of("hot_meal") == 1)
	exp_.buff_time = 0.0
	var no_meal := _crew(&"engineer").eat()
	_check("nothing to eat does nothing", not no_meal)

	# --- hydroponic bed
	sci.inventory.clear()
	var seeds := ship.count_of("seed_tray")
	_check("bed starts empty", bed.stage() == 0 and not bed.planted)
	var pmsg: String = bed.interact(sci)
	_check("planting takes one seed tray", bed.planted and ship.count_of("seed_tray") == seeds - 1 and pmsg.begins_with("Planted"), pmsg)
	_check("a growing bed cannot be harvested yet", bed.interact(sci).begins_with("Still growing"))
	bed.grow_t = 100.0
	_check("stage 2 (growing) after a third of the time", bed.stage() == 2)
	bed.grow_t = HydroBed.GROW_TIME - 1.0
	await _f(80)
	_check("bed is ready after the grow time", bed.is_ready() and bed.stage() == 3)
	bed.interact(sci)
	_check("harvest gives 4 sprouts and empties the bed", sci.inventory.count_of("sprout") + ship.count_of("sprout") >= 4 and not bed.planted)
	ship.remove("seed_tray", 99); sci.inventory.clear()
	_check("no seed tray, no planting", bed.interact(sci).begins_with("You need a seed tray"))
	ship.add("seed_tray", 1)

	# --- floodlight
	var fl: Floodlight = w.place_station("floodlight", main.lander.global_position.normalized() * 60.0 + Vector3(10, 0, 10), Vector3(1, 0, 0))
	await _f(3)
	_check("floodlight starts dark", not fl.is_lit() and get_nodes_in_group("floodlights").is_empty())
	ship.remove("battery", 99)
	_check("floodlight needs a battery", fl.interact(eg).begins_with("You need"))
	ship.add("battery", 2)
	fl.interact(eg)
	_check("a battery lights it and it joins the lit group", fl.is_lit() and ship.count_of("battery") == 1 and get_nodes_in_group("floodlights").has(fl))
	_check("other roles may not feed it", fl.interact(sci).begins_with("Only the Engineer"))
	fl.power_left = 0.5
	await _f(60)
	_check("it goes dark when the power runs out", not fl.is_lit() and not get_nodes_in_group("floodlights").has(fl))
	fl.power_left = 120.0
	fl._refresh()

	# --- interaction prompt
	await _lead(&"scientist")
	main.player.teleport_to(lab.global_position + lab.facing * 2.5, -lab.facing)
	await _f(20)
	_check("HUD finds the nearest station to use", main.hud._nearest_interactable() == lab)
	main.player.teleport_to(main.lander.global_position.normalized() * 60.2 + Vector3(0, 0, 0), Vector3(1, 0, 0))
	await _f(20)
	_check("next to the lander the prompt is the lander's", main.hud._nearest_interactable() == main.lander)

	# --- saving
	lab.research_left = 3.0
	bed.interact(sci)
	bed.grow_t = 100.0
	galley.ready_meals = 1
	var lab_pos: Vector3 = lab.global_position
	var lab_face: Vector3 = lab.facing
	var data: Dictionary = w.save_data()
	var json = JSON.parse_string(JSON.stringify(data))
	w.research_points = 5
	await _wipe_stations()
	_check("stations cleared", _stations().is_empty())
	w.load_data(json)
	await _f(3)
	var back := _stations()
	var by := {}
	for s in back: by[s.kind] = s
	_check("all four stations restored", back.size() == 4 and by.has("lab") and by.has("galley") and by.has("hydro_bed") and by.has("floodlight"), str(by.keys()))
	_check("lab research progress restored", absf(by["lab"].research_left - 3.0) < 0.1)
	_check("bed growth restored", by["hydro_bed"].planted and absf(by["hydro_bed"].grow_t - 100.0) < 0.1 and by["hydro_bed"].stage() == 2)
	_check("galley meals restored", by["galley"].ready_meals == 1)
	_check("floodlight power and lit group restored", absf(by["floodlight"].power_left - 120.0) < 1.0 and get_nodes_in_group("floodlights").has(by["floodlight"]))
	_check("unlocked blueprints and data points restored", w.is_unlocked("floodlight") and w.research_points == 1, str(w.research_points))
	_check("restored position and orientation match", by["lab"].global_position.distance_to(lab_pos) < 0.01 and by["lab"].facing.distance_to(lab_face) < 0.01)
	w.load_data({"stations": [5, {"kind": "nope", "pos": [1, 60, 1]}, {"kind": "lab"}, {"kind": "lab", "pos": [0, 60, 0], "state": "x"}], "unlocked": "x", "points": -4})
	await _f(3)
	_check("garbage station data is ignored safely", _stations().size() == 1 and w.research_points == 0)
	print("RESULT %d failures" % fails)
	quit()
