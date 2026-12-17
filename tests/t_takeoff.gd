extends SceneTree
## Phase 8: leaving. The offer, the gathering rule, the timeline (pure function of the clock) and the card.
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

	_check("not offered at the start", not Takeoff.objectives_met(self))
	main.start_takeoff()
	_check("start_takeoff refuses until the mission is done", main.takeoff == null)

	# --- finish the mission by fiat
	for b in get_nodes_in_group("beacons"):
		b.fixed = true
	var gate = get_first_node_in_group("stage_goal")
	gate.finished = true
	_check("objectives met", Takeoff.objectives_met(self))
	_check("mission text mentions the take-off", main.hud.mission_text().contains("take off"))

	# --- crew far away: refuses and calls them
	var lead: Astronaut = main.player
	var far: Vector3 = (main.lander.global_position.normalized().rotated(Vector3.FORWARD, 1.0)) * 60.2
	for a in main.crew:
		a.teleport_to(far, Vector3.FORWARD)
	await _f(3)
	main.start_takeoff()
	_check("crew too far: no take-off yet", main.takeoff == null)

	# --- everyone at the lander
	var base: Vector3 = main.lander.global_position
	var i := 0
	for a in main.crew:
		var p := (base + Vector3(3.0 + 2.0 * i, 0.0, 6.0)).normalized() * 60.2
		a.teleport_to(p, Vector3.FORWARD)
		i += 1
	await _f(5)
	_check("crew gathered", Takeoff.crew_gathered(self, main.lander))
	main.start_takeoff()
	var to: Takeoff = main.takeoff
	_check("take-off starts", to != null and to.active)
	_check("crew are scripted", main.crew.all(func(a): return a.scripted))
	to.paused = true
	var L: Transform3D = to._L

	# --- timeline
	to.seek(0.0)
	_check("lander parked at the start", main.lander.global_position.distance_to(L.origin) < 0.01)
	_check("props out at the start", main.lander.cargo.get_child(0).visible)
	to.seek(Takeoff.CLIMB_START[0] + 1.0)
	var c0: Astronaut = main.crew[0]
	var lp := L.affine_inverse() * c0.script_pos
	_check("first crew member is on the ladder", lp.y > 0.5 and lp.y < 2.6 and c0.script_visible, str(lp))
	to.seek(Takeoff.CLIMB_START[2] + Takeoff.LADDER_TIME + 0.2)
	_check("all crew are inside", main.crew.all(func(a): return not a.script_visible))
	to.seek(Takeoff.T_PROPS + Takeoff.PROPS_TIME + 0.1)
	_check("props are collected", not main.lander.cargo.get_child(0).visible)
	to.seek(Takeoff.T_HATCH + 1.5)
	_check("hatch shut, ladder stowed", is_equal_approx(main.lander.hatch.rotation_degrees.x, 0.0) and not main.lander.ladder.visible)
	to.seek(Takeoff.T_IGNITE + 0.5)
	_check("engines burning", main.lander.thrust > 0.3)
	to.seek(Takeoff.T_LIFT + 0.1)
	var a0: float = main.lander.global_position.distance_to(L.origin)
	to.seek(Takeoff.T_LIFT + 1.5)
	var a1: float = main.lander.global_position.distance_to(L.origin)
	to.seek(Takeoff.T_LIFT + Takeoff.LIFT_TIME)
	var a2: float = main.lander.global_position.distance_to(L.origin)
	_check("it climbs faster and faster", a0 < a1 and a1 < a2 and (a2 - a1) > (a1 - a0), "%.1f %.1f %.1f" % [a0, a1, a2])
	_check("well clear after 3 s", a2 > 60.0, "%.1f m" % a2)
	to.seek(Takeoff.T_FADE - 0.5)
	_check("not black yet", to._fade.color.a < 0.01)
	to.seek(Takeoff.T_BLACK + 0.1)
	_check("black at the end", to._fade.color.a > 0.99)

	# --- finishing: card, paused world
	to.skip()
	await _f(2)
	_check("card shown and the game paused", to.done and paused and to._card != null)
	var s := to.summary()
	_check("summary counts the beacons", int(s["beacons"]) == int(s["beacons_total"]), str(s))
	_check("no pause menu over the card", main.cutscene_active())
	paused = false
	print("RESULT %d failures" % fails)
	quit(fails)
