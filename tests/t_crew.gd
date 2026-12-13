extends SceneTree
var main: Node
var fails := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _run() -> void:
	await _f(30)
	var crew: Array = main.crew
	_check("3 crew", crew.size() == 3)
	_check("tools equipped", crew.all(func(a): return a.model.tool != null and a.model.tool_tip != null))
	_check("lead is explorer", main.player.role.id == &"explorer" and main.player.is_lead)
	_check("cam follows lead", main.cam_rig.target == main.player)
	# Each switch: exactly one lead, camera follows, followers follow the new lead
	var seen := []
	for i in 4:
		var leads: Array = crew.filter(func(a): return a.is_lead)
		seen.append(String(main.player.role.id))
		_check("switch %d: one lead, cam target, followers ok" % i,
			leads.size() == 1 and leads[0] == main.player and main.cam_rig.target == main.player
			and crew.all(func(a): return a.is_lead or a.leader == main.player), String(main.player.role.id))
		main._cycle_lead()
		await _f(20)
	_check("rotation visits all three roles", seen.slice(0, 3).size() == 3 and seen[0] != seen[1] and seen[1] != seen[2] and seen[0] != seen[3] == false)
	# skills: press the key for each role, expect the hooks to fire without errors
	for i in 3:
		var a = main.player
		var hits := [0]
		a.model.tool_hit.connect(func(): hits[0] += 1)
		Input.action_press("skill")
		await _f(45)
		var flame_on := false
		var claw_out := false
		if a.role.id == &"engineer":
			flame_on = a.role._flame.visible
		if a.role.id == &"scientist":
			claw_out = a.role.claw.is_busy() or a.role.claw.length > a.role.claw.HOME_LEN
		Input.action_release("skill")
		await _f(45)
		if a.role.id == &"engineer":
			_check("engineer torch lit while held, off after", flame_on and not a.role._flame.visible)
		elif a.role.id == &"scientist":
			_check("scientist claw shoots out and is folded again", claw_out and not a.role.claw.is_busy() and a.role.claw.length <= a.role.claw.HOME_LEN + 0.01)
		else:
			# held for 0.75 s the axe keeps swinging (repeat_on_hold), so at least one hit; a tap is one (t_gamepad)
			_check("%s swing fires tool_hit" % a.role.id, hits[0] >= 1, "hits=%d" % hits[0])
		main._cycle_lead()
		await _f(10)
	# new lead is steerable: W moves it, a follower does not move on its own
	var lead = main.player
	var p0: Vector3 = lead.global_position
	Input.action_press("move_forward")
	await _f(60)
	Input.action_release("move_forward")
	_check("new lead walks with W", (lead.global_position - p0).length() > 2.0, "%.1f m" % (lead.global_position - p0).length())
	# lander
	var l = main.lander
	_check("lander on the ground", absf(l.global_position.length() - 60.0) < 0.1, "r=%.2f" % l.global_position.length())
	var d: float = l.global_position.distance_to(main.player.global_position)
	print("INFO lander distance from lead: %.1f m (interact radius %.1f)" % [d, l.INTERACT_RADIUS])
	main.player.global_position = l.global_position + l.global_transform.basis.z * 5.5 + l.global_transform.basis.y * 0.3
	await _f(30)
	_check("prompt shows near lander", main.hud._prompt.visible)
	Input.action_press("interact"); await _f(2); Input.action_release("interact")
	var ev := InputEventAction.new(); ev.action = "interact"; ev.pressed = true
	main.hud._unhandled_input(ev)
	await _f(2)
	var ip: InventoryPanel = main.hud.inventory_panel
	_check("cargo panel opens and pauses", ip.visible and paused)
	_check("ship grid is 8x8 and holds the starter cargo", ip._slots.size() == 64 + 12 and main.lander.inventory.count_of("ration_pack") == 40)
	main.hud._unhandled_input(ev)
	await process_frame
	_check("cargo panel closes and unpauses", not ip.visible and not paused)
	var iv := InputEventAction.new(); iv.action = "inventory"; iv.pressed = true
	main.hud._unhandled_input(iv)
	_check("I opens the personal bag (2x2) and pauses", ip.visible and ip._slots.size() == 4 and paused)
	main.hud._unhandled_input(iv)
	_check("I again closes it", not ip.visible and not paused)
	print("RESULT %d failures" % fails)
	quit()
