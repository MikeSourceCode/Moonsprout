extends SceneTree
## Phase 6: five beacon missions (role + supplies), the floodlights, the dark-side gate and the finish.
## Plays the whole chain through the real station and build-mode code.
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
func _beacon(id: String) -> Beacon:
	for b in get_nodes_in_group("beacons"):
		if b.mission == id: return b
	return null
## What the ship and this person's bag hold together (rewards go to the bag first).
func _have(ship: Inventory, a: Astronaut, id: String) -> int:
	return ship.count_of(id) + a.inventory.count_of(id)
func _stand(a: Astronaut, p: Vector3, face: Vector3) -> void:
	a.teleport_to(p.normalized() * 60.2, face)
	await _f(25)

func _run() -> void:
	StageDef.force_gate = true          # this test is about the old dark-side gate
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	var ship: Inventory = main.lander.inventory
	var w: WorldState = main.world
	var gate: DarkGate = main.gate
	var bm: BuildMode = main.build_mode
	var sci := _crew(&"scientist"); var exp_ := _crew(&"explorer"); var eng := _crew(&"engineer")
	for a in [sci, exp_, eng]:
		a.inventory.clear()

	# --- the world
	var beacons := get_nodes_in_group("beacons")
	var ids := {}
	var lit_side := true
	var spaced := true
	for b in beacons:
		ids[b.mission] = true
		if gate.depth_of(b.global_position) > -4.0: lit_side = false
		if b.global_position.distance_to(gate.gate_point()) < 6.0: spaced = false
	_check("five beacons, one per mission", beacons.size() == 5 and ids.size() == 5, str(ids.keys()))
	_check("they stand on the lit side, away from the gate", lit_side and spaced)
	_check("the gate starts sealed behind the shadow wall", not gate.opened and gate.wall.collision_layer == 8)
	gate.evaluate()
	_check("status reads 0/5 and 0/2", gate.beacons_fixed == 0 and gate.lights_near == 0 and gate.status_text().find("0/5") >= 0)
	_check("HUD tracker lists the five", main.hud.mission_text().count("[ ]") == 5)

	# --- role and supply rules
	var relay := _beacon("relay")
	var struts := ship.count_of("aluminium_strut")
	_check("wrong role cannot repair", relay.interact(sci).begins_with("Only the Engineer") and not relay.fixed)
	ship.remove("aluminium_strut", struts)
	var msg := relay.interact(eng)
	_check("missing supplies are named, nothing taken", msg.begins_with("Missing") and msg.find("Aluminium strut") >= 0 and not relay.fixed, msg)
	ship.add("aluminium_strut", struts)
	var batt := _have(ship, eng, "battery")
	relay.interact(eng)
	_check("engineer repairs the relay: costs paid, reward given", relay.fixed and _have(ship, eng, "aluminium_strut") == struts - 4 and _have(ship, eng, "battery") == batt + 1)
	_check("a repaired beacon says so", relay.interact(eng).find("already online") >= 0 and relay.prompt_text(eng).find("online") >= 0)

	var power := _beacon("power")
	batt = _have(ship, eng, "battery")
	var panels := _have(ship, eng, "solar_panel")
	power.interact(eng)
	_check("power array: 2 batteries and a panel in, 2 and 1 out", power.fixed and _have(ship, eng, "battery") == batt and _have(ship, eng, "solar_panel") == panels)

	ship.remove("hot_meal", 99)                       # the ship starts with some; this checks the "missing" path
	ship.remove("glow_crystal", 99)
	var survey := _beacon("survey")
	_check("survey needs a hot meal", survey.interact(exp_).begins_with("Missing") and not survey.fixed)
	_check("the scientist cannot scout", survey.interact(sci).begins_with("Only the Explorer"))
	ship.add("hot_meal", 1)
	survey.interact(exp_)
	_check("explorer scouts with a hot meal", survey.fixed and ship.count_of("hot_meal") == 0)

	var sample := _beacon("sample")
	_check("sample station needs a glow crystal", sample.interact(sci).begins_with("Missing"))
	_check("the explorer cannot calibrate it", sample.interact(exp_).begins_with("Only the Scientist"))
	ship.add("glow_crystal", 3)
	sample.interact(sci)
	_check("scientist calibrates the sampler", sample.fixed and ship.count_of("glow_crystal") == 2)

	gate.evaluate()
	_check("four of five: gate still sealed", gate.beacons_fixed == 4 and not gate.opened)
	var decode := _beacon("decode")
	ship.add("ancient_chip", 1)
	decode.interact(sci)
	gate.evaluate()
	_check("all five beacons online", gate.beacons_fixed == 5)
	_check("beacons alone do not open the gate", not gate.opened and gate.wall.collision_layer == 8)

	# --- research the floodlight (lab built by the engineer, run by the scientist)
	await _lead(&"engineer")
	var l: Vector3 = main.lander.global_position
	var lit := -gate.sun_dir
	var away := SphereWalker.any_tangent(l.normalized()).rotated(l.normalized(), 2.0)
	await _stand(main.player, l + away * 12.0, away)
	bm.set_active(true)
	bm.select(0)
	await _f(5)
	var lab: Station = bm.place()
	_check("lab built", lab is Lab, bm.problem())
	bm.set_active(false)
	_check("floodlight needs no research", w.is_unlocked("floodlight"))
	await _lead(&"scientist")
	main.player.teleport_to(lab.global_position + lab.facing * 2.5, -lab.facing)
	await _f(10)
	lab.interact(sci)
	await _f(500)
	_check("the lab still pays out data for a rare find", w.research_points >= 1)

	# --- floodlights: a lit one far from the gate does not count
	ship.add("scrap", 20)
	var far: Floodlight = w.place_station("floodlight", (lit * 35.0 + Vector3.UP * 49.0).normalized() * 60.0, Vector3.FORWARD)
	far.power_left = 600.0
	far._refresh()
	gate.evaluate()
	_check("a floodlight far from the gate does not count", gate.lights_near == 0 and not gate.opened, str(far.global_position.distance_to(gate.gate_point())))

	# --- build two floodlights next to the gate
	await _lead(&"engineer")
	var gp := gate.gate_point()
	var built: Array = []
	for off in [-6.0, 6.0]:
		var side := gate.sun_dir.cross(Vector3.UP).normalized()
		var stand: Vector3 = (gp + lit * 10.0 + side * off)
		await _stand(main.player, stand, gate.sun_dir)
		bm.set_active(true)
		bm.select(3)
		await _f(5)
		var why := bm.problem()
		var fl: Station = bm.place()
		bm.set_active(false)
		_check("floodlight built near the gate (%d)" % (built.size() + 1), fl is Floodlight, why)
		if fl != null: built.append(fl)
	gate.evaluate()
	_check("both are within range of the gate", built.size() == 2 and built.all(func(f): return f.global_position.distance_to(gp) <= DarkGate.LIGHT_RADIUS), str(built.map(func(f): return snappedf(f.global_position.distance_to(gp), 0.1))))
	_check("a new floodlight arrives lit", built.size() == 2 and built.all(func(f): return f.is_lit()))
	_check("the sealed gate tells the engineer what to do", gate.status_text().contains("build floodlights") or gate.opened)
	await _f(40)
	_check("two lit floodlights open the gate", gate.opened and gate.wall.collision_layer == 0)
	_check("opening is announced on the HUD line", gate.status_text().begins_with("Gate OPEN"))

	# --- the gate stays open, even if the lights go out
	for f in built:
		f.power_left = 0.0
		f._refresh()
	await _f(60)
	_check("it stays open when the lights fail", gate.opened)

	# --- saving
	var wdata: Dictionary = w.save_data()
	var gdata: Dictionary = gate.save_data()
	var fixed_before := get_nodes_in_group("beacons").filter(func(b): return b.fixed).size()
	for b in get_nodes_in_group("beacons"):
		b.fixed = false
	gate.opened = false
	gate.wall.collision_layer = 8
	w.load_data(wdata)
	gate.load_data(gdata)
	await _f(5)
	var back := get_nodes_in_group("beacons")
	_check("beacons come back with their state", back.size() == 5 and back.filter(func(b): return b.fixed).size() == fixed_before and fixed_before == 5)
	_check("each mission is restored once", back.map(func(b): return b.mission).size() == 5 and back.map(func(b): return b.mission).filter(func(m): return Beacon.ORDER.has(m)).size() == 5)
	_check("the open gate is restored and the wall is down", gate.opened and gate.wall.collision_layer == 0)

	# --- an old save with no beacons gets fresh ones
	var old: Dictionary = wdata.duplicate(true)
	old["stations"] = []
	w.load_data(old)
	await _f(3)
	_check("saves from before missions get fresh, unrepaired beacons", get_nodes_in_group("beacons").size() == 5 and get_nodes_in_group("beacons").all(func(b): return not b.fixed))

	# --- crossing the line ends the run
	_check("not finished yet", not gate.finished)
	var lead: Astronaut = main.player
	var cross: Vector3 = (gate.sun_dir * (gate.wall_distance + DarkGate.FINISH_DEPTH + 4.0) + Vector3.UP * 40.0).normalized() * 60.2
	await _stand(lead, cross, gate.sun_dir)
	gate.evaluate()
	_check("walking past the open gate finishes the mission", gate.finished and gate.status_text().find("complete") >= 0, str(gate.depth_of(lead.global_position)))

	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
