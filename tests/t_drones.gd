extends SceneTree
## Drones, hits, loot, pickups, crew health, fainting and saving the world.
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
func _at(bearing: Vector3, arc_m: float) -> Vector3:
	return WorldState.spot(bearing, arc_m)
func _clear_drones() -> void:
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners")
		d.queue_free()
	for p in get_nodes_in_group("pickups"):
		p.remove_from_group("pickups"); p.queue_free()
	await _f(2)
func _by_role(id: StringName) -> Astronaut:
	for a in main.crew:
		if a.role.id == id: return a
	return null
func _bag_total(a: Astronaut) -> int:
	var t := 0
	for k in a.inventory.totals(): t += int(a.inventory.totals()[k])
	return t

func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	for b in get_nodes_in_group("beacons"):          # keep the arena clear: these tests place drones by hand
		b.remove_from_group("stations"); b.remove_from_group("beacons"); b.queue_free()
	await _f(2)
	if main.get("_shadow_wall") != null:
		main._shadow_wall.queue_free(); main._shadow_wall = null
	var lead: Astronaut = main.player
	var far := Vector3(1, 0, 0)

	# --- default population
	var harv := 0; var guards := 0
	for d in get_nodes_in_group("drones"):
		if d.is_guard(): guards += 1
		else: harv += 1
		if absf(d.global_position.length() - 60.35) > 0.5: _check("drone on the ground", false)
	_check("starting population: 6-8 harvesters, 1-2 guards", harv >= 6 and harv <= 8 and guards >= 1 and guards <= 2, "%d / %d" % [harv, guards])
	var near_start := false
	for d in get_nodes_in_group("drones"):
		if d.is_guard() and d.global_position.distance_to(lead.global_position) < Drone.G_AGGRO + 1.0: near_start = true
	_check("no guard starts within aggro range of the crew", not near_start)
	await _clear_drones()

	# --- harvester wanders, flees, can be broken
	lead.teleport_to(_at(far, 40.0), Vector3(0, 0, 1))
	var h := Drone.spawn(main, Drone.Kind.HARVESTER, _at(Vector3(-1, 0, 0), 20.0))
	await _f(10)
	var start := h.global_position
	var travelled := 0.0
	var last := start
	for i in 600:
		await _f(1)
		travelled += h.global_position.distance_to(last); last = h.global_position
	_check("harvester works around its site", travelled > 3.0 and h.global_position.distance_to(h.home) < Drone.SITE_RADIUS + 2.0, "%.1f m walked, %.1f from home" % [travelled, h.global_position.distance_to(h.home)])
	lead.teleport_to(h.global_position + (h.global_position - Vector3.ZERO).normalized().cross(Vector3(0,0,1)).normalized() * 2.0, Vector3(1,0,0))
	await _f(5)
	var d0 := h.global_position.distance_to(lead.global_position)
	await _f(60)
	_check("harvester flees from a close astronaut", h.state == Drone.State.FLEE and h.global_position.distance_to(lead.global_position) > d0 + 1.5, "%.1f -> %.1f" % [d0, h.global_position.distance_to(lead.global_position)])
	# tool damage: axe 1, torch 1/s (call the role hook with the tip next to the drone)
	await _clear_drones()
	lead.teleport_to(_at(far, 40.0), Vector3(0, 0, 1))
	h = Drone.spawn(main, Drone.Kind.HARVESTER, _at(far, 41.2))
	h.hp = 3.0
	var explorer := _by_role(&"explorer"); var engineer := _by_role(&"engineer")
	explorer.model.tool_tip.global_position = h.hit_center()
	explorer.role.on_tool_hit(explorer)
	_check("axe does 1 damage", absf(h.hp - 2.0) < 0.01, "hp %.1f" % h.hp)
	engineer.model.tool_tip.global_position = h.hit_center()
	engineer.role.skill_held(engineer, 1.0)
	_check("torch burns 1 HP per second", absf(h.hp - 1.0) < 0.01, "hp %.2f" % h.hp)
	engineer.role.skill_held(engineer, 1.5)
	_check("torch breaks the drone", h.dead or h.is_queued_for_deletion(), "hp %.1f" % h.hp)
	await _f(3)
	var drops := get_nodes_in_group("pickups")
	_check("broken drone leaves loot (at least scrap)", drops.size() >= 1 and drops.any(func(p): return p.item_id == "scrap"), "%d pickups" % drops.size())
	# a tool far away does nothing
	var h2 := Drone.spawn(main, Drone.Kind.HARVESTER, _at(far, 44.0))
	explorer.model.tool_tip.global_position = h2.hit_center() + Vector3(0, 5, 0)
	explorer.role.on_tool_hit(explorer)
	_check("a strike out of reach misses", absf(h2.hp - 3.0) < 0.01)
	# shockwave
	var hp_before := h2.hp
	h2.on_shockwave(h2.global_position + Vector3(0, 0, 2), 4.0)
	_check("ground pound shockwave hurts nearby drones", h2.hp < hp_before)
	h2.on_shockwave(h2.global_position + Vector3(0, 0, 30), 4.0)
	_check("...but not far ones", absf(h2.hp - (hp_before - 2.0)) < 0.01 or h2.dead)

	# --- pickups
	await _clear_drones()
	lead.teleport_to(_at(far, 30.0), Vector3(0, 0, 1))
	lead.inventory.clear()
	await _f(5)
	Pickup.spawn(main, "sprout", 2, lead.global_position + lead.get_up() * 0.0 + Vector3(0, 0, 1.0))
	Pickup.spawn(main, "glow_crystal", 1, lead.global_position + Vector3(1.0, 0, 0))
	for a in main.crew:
		if a != lead: a.teleport_to(_at(Vector3(-1, 0, 0), 20.0), Vector3(0, 0, 1))      # keep the others away from the loot
	await _f(60)
	print("   lead bag: ", lead.inventory.totals(), " pickups left: ", get_nodes_in_group("pickups").size())
	_check("walking over loot picks it up", lead.inventory.count_of("sprout") == 2 and lead.inventory.count_of("glow_crystal") == 1 and get_nodes_in_group("pickups").is_empty())
	for i in 4: lead.inventory.add("battery", 16)
	Pickup.spawn(main, "scrap", 5, lead.global_position + Vector3(1.0, 0, 0))
	await _f(60)
	_check("full bag leaves the item on the ground", get_nodes_in_group("pickups").size() == 1 and lead.inventory.count_of("scrap") == 0)
	lead.inventory.clear()
	await _f(30)
	_check("...and picks it up once there is room", get_nodes_in_group("pickups").is_empty() and lead.inventory.count_of("scrap") == 5)
	lead.inventory.clear()

	# --- guard: idle, chase, telegraph, slam, invulnerability, leash, speed
	await _clear_drones()
	lead.teleport_to(_at(far, 55.0), Vector3(0, 0, 1))
	var g := Drone.spawn(main, Drone.Kind.GUARD, _at(Vector3(-1, 0, 0), 5.0))
	await _f(120)
	_check("guard ignores a distant crew", g.state in [Drone.State.PATROL, Drone.State.WORK] and lead.health == 3)
	g.home = g.global_position
	lead.teleport_to(g.global_position + Vector3(0, 0, 1).cross(g.get_up()).normalized() * 11.0, Vector3(1, 0, 0))
	await _f(20)
	_check("guard chases the lead inside aggro range", g.state == Drone.State.CHASE, str(g.state))
	var maxspeed := 0.0
	var saw_telegraph := false
	var hp_seen: Array[int] = []
	var cur_lead_pos := lead.global_position
	for i in 240:
		await _f(1)
		maxspeed = maxf(maxspeed, (g.velocity - g.get_up() * g.velocity.dot(g.get_up())).length())
		if g.state == Drone.State.TELEGRAPH: saw_telegraph = true
		if lead.global_position.distance_to(cur_lead_pos) > 0.5:
			cur_lead_pos = lead.global_position
		hp_seen.append(lead.health)
		if lead.health < 3: break
	_check("guard telegraphs before it slams", saw_telegraph)
	_check("slam costs one heart", lead.health == 2, "health %d" % lead.health)
	_check("guard is slower than a walking astronaut", maxspeed <= Astronaut.WALK_SPEED - 0.2, "%.2f m/s" % maxspeed)
	var hp_a := lead.health
	await _f(30)
	_check("invulnerability after a hit (no double damage)", lead.health == hp_a)
	_check("take_damage refused while invulnerable", not lead.take_damage(1, g.global_position))
	# guard targets only the lead: switch lead, guard follows the new one
	main._cycle_lead()
	await _f(2)
	var new_lead: Astronaut = main.player
	new_lead.teleport_to(g.global_position + g.get_up().cross(Vector3(0, 0, 1)).normalized() * 9.0, Vector3(1, 0, 0))
	for a in main.crew:
		if a != new_lead: a.teleport_to(g.global_position + Vector3(0, 0, 1).cross(g.get_up()).normalized() * 3.0, Vector3(1, 0, 0))
	g._set_state(Drone.State.PATROL)
	g._ignore = 0.0
	await _f(30)
	_check("guard goes for the NEW lead only", g.state == Drone.State.CHASE or g.state == Drone.State.TELEGRAPH, str(g.state))
	# leash
	new_lead.teleport_to(_at(Vector3(1, 0, 0), 55.0), Vector3(0, 0, 1))
	for a in main.crew:
		if a != new_lead: a.teleport_to(_at(Vector3(1, 0, 0), 56.0), Vector3(0, 0, 1))
	await _f(240)
	_check("guard gives up and heads home when the lead is far", g.state in [Drone.State.PATROL, Drone.State.WORK] and g.global_position.distance_to(g.home) < 9.0, "%.1f m from home, %s" % [g.global_position.distance_to(g.home), str(g.state)])
	# guard needs more hits
	g.hp = Drone.GUARD_HP
	g.take_hit(2.0, null)
	_check("guard is bulky (8 hp)", absf(g.hp - 6.0) < 0.01 and not g.dead)

	# --- scientist's claw: reels in a far item, drags a harvester, only pinches a guard
	await _clear_drones()
	var sci := _by_role(&"scientist")
	for a in main.crew:
		if a != sci: a.teleport_to(_at(Vector3(-1, 0, 0), 20.0), Vector3(0, 0, 1))
	sci.teleport_to(_at(far, 30.0), Vector3(0, 0, 1))
	sci.inventory.clear()
	main._cycle_lead()
	while main.player != sci: main._cycle_lead()
	await _f(30)
	var fwd := SphereWalker.tangent(sci.heading, sci.get_up())
	Pickup.spawn(main, "glow_crystal", 1, sci.global_position + fwd * 3.5)
	var claw: ClawTool = sci.role.claw
	claw.fire(sci)
	await _f(8)
	_check("claw extends out from the hand", claw.phase != ClawTool.Phase.IDLE and claw.length > 1.0, "length %.2f" % claw.length)
	await _f(120)
	_check("claw brings back an item from 3.5 m and bags it", sci.inventory.count_of("glow_crystal") == 1 and get_nodes_in_group("pickups").is_empty() and not claw.is_busy())
	var hv := Drone.spawn(main, Drone.Kind.HARVESTER, sci.global_position + fwd * 3.5)
	await _f(2)
	hv.hp = 3.0
	claw.fire(sci)
	await _f(120)
	_check("claw hurts a harvester it catches", hv.hp < 3.0 or hv.dead, "hp %.1f" % hv.hp)
	var gd := Drone.spawn(main, Drone.Kind.GUARD, sci.global_position + fwd * 3.5)
	gd.home = gd.global_position
	await _f(2)
	claw.fire(sci)
	await _f(120)
	_check("claw only pinches a guard (0.5), it is too heavy", gd.hp > Drone.GUARD_HP - 0.6 and not gd.dead and gd.global_position.distance_to(sci.global_position) > 1.5, "hp %.1f" % gd.hp)
	var tries := 0
	claw.fire(sci); claw.fire(sci)
	_check("firing again while out is ignored", claw.phase == ClawTool.Phase.EXTEND)
	await _f(120)
	await _clear_drones()
	for a in main.crew: a.health = 3

	# --- fainting
	await _clear_drones()
	var l2: Astronaut = main.player
	for a in main.crew: a.health = 3
	l2.teleport_to(_at(far, 40.0), Vector3(0, 0, 1))
	l2.inventory.clear(); l2.inventory.add("ration_pack", 3); l2.inventory.add("battery", 2)
	await _f(60)
	l2._invuln = 0.0
	var fell_at := l2.global_position
	l2.take_damage(3, fell_at + Vector3(1, 0, 0))
	await _f(3)
	var lander: Node3D = main.lander
	_check("fainted: wakes up at the lander with full health", l2.health == 3 and l2.global_position.distance_to(lander.global_position) < 8.0, "%.1f m from lander" % l2.global_position.distance_to(lander.global_position))
	_check("fainted: bag spilled where it fell", _bag_total(l2) == 0 and get_nodes_in_group("pickups").size() == 2)
	var ps := get_nodes_in_group("pickups")
	_check("fainted: spilled items are near the spot", ps.all(func(p): return p.global_position.distance_to(fell_at) < 4.0))
	await _f(60)
	_check("fainted: the loot is still there (not picked up from afar)", get_nodes_in_group("pickups").size() == 2)
	l2.teleport_to(fell_at, Vector3(0, 0, 1))
	await _f(80)
	var got_r := 0; var got_b := 0
	for a in main.crew:
		got_r += a.inventory.count_of("ration_pack"); got_b += a.inventory.count_of("battery")
	_check("fainted: walking back recovers the items (whoever gets there first)", got_r >= 3 and got_b >= 2 and get_nodes_in_group("pickups").is_empty(), "%d rations, %d batteries" % [got_r, got_b])

	# --- saving the world
	await _clear_drones()
	var sg := Drone.spawn(main, Drone.Kind.GUARD, _at(Vector3(0, 0, 1), 30.0)); sg.hp = 5.0
	var sh := Drone.spawn(main, Drone.Kind.HARVESTER, _at(Vector3(0, 0, -1), 25.0))
	Pickup.spawn(main, "ancient_chip", 2, _at(Vector3(1, 0, 1), 20.0))
	for a in main.crew: a.health = 2
	var data: Dictionary = main.world.save_data()
	var json = JSON.parse_string(JSON.stringify(data))
	await _clear_drones()
	_check("cleared", get_nodes_in_group("drones").is_empty())
	main.world.load_data(json)
	await _f(3)
	var dl := get_nodes_in_group("drones")
	var kinds := dl.map(func(d): return int(d.kind))
	kinds.sort()
	_check("world load restores both drones, with their hp", dl.size() == 2 and kinds == [0, 1] and dl.any(func(d): return d.is_guard() and absf(d.hp - 5.0) < 0.01))
	var pl := get_nodes_in_group("pickups")
	print("   pickups: ", pl.map(func(p): return "%s x%d at %s" % [p.item_id, p.count, p.global_position]), " data: ", json["pickups"])
	_check("world load restores the pickup", pl.size() == 1 and pl[0].item_id == "ancient_chip" and pl[0].count == 2)
	main.world.load_data({"drones": [5, {"kind": 99, "pos": [1, 1, 1]}, {"kind": 0}], "pickups": [{"id": "bogus", "count": 3, "pos": [0, 60, 0]}, "x"]})
	await _f(3)
	_check("garbage world data is ignored, no crash", get_nodes_in_group("drones").is_empty() and get_nodes_in_group("pickups").is_empty())
	var ad: Dictionary = main.player.save_data()
	_check("crew health is saved", ad.get("health") == 2)
	print("RESULT %d failures" % fails)
	quit()
