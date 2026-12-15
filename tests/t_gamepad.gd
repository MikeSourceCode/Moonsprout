extends SceneTree
## Controller support: bindings, free-look, dead zone, settings round trip, pause menu, hint switching.
var fails := 0
var main: Node
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
func _button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
func _initialize() -> void:
	_run()

func _has_pad_event(action: String) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return true
	return false

func _run() -> void:
	GameSettings.path = "user://t_gamepad_settings.cfg"
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(10)

	for a in ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right", "look_up", "look_down",
			"jump", "duck", "interact", "inventory", "skill", "call_companions", "switch_character", "eat",
			"toggle_camera", "build_mode", "switch_character_prev", "takeoff", "build_next", "build_prev", "build_place", "pause", "inv_quick", "inv_split"]:
		_check("%s has a controller binding" % a, _has_pad_event(a))
	var n_before := InputMap.action_get_events("jump").size()
	Gamepad.register_actions()
	_check("registering twice adds nothing", InputMap.action_get_events("jump").size() == n_before)
	_check("keyboard binding kept", InputMap.action_get_events("jump").any(func(e): return e is InputEventKey))

	# --- left stick moves the lead, a gentle push is slower
	var lead: Astronaut = main.player
	var cam: CameraRig = main.cam_rig
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _f(30)
	var fast := Vector3(lead.velocity.x, 0.0, lead.velocity.z).length()
	var up := lead.get_up()
	var v_full := (lead.velocity - up * lead.velocity.dot(up)).length()
	_axis(JOY_AXIS_LEFT_Y, -0.4)
	await _f(60)
	var v_soft := (lead.velocity - up * lead.velocity.dot(up)).length()
	_check("left stick moves", v_full > 1.0, str(v_full))
	_check("a gentle push is slower", v_soft < v_full * 0.8, "%.2f < %.2f" % [v_soft, v_full])
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _f(30)

	# --- right stick looks; dead zone ignored
	var h0 := cam._heading
	_axis(JOY_AXIS_RIGHT_X, 0.1)
	await _f(30)
	_check("inside the dead zone does nothing", Gamepad.look_delta(1.0) == Vector2.ZERO and cam._heading.angle_to(h0) < 0.05, "%s %.3f" % [Gamepad.look_delta(1.0), cam._heading.angle_to(h0)])
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _f(30)
	var turned := h0.angle_to(cam._heading)
	_check("full right stick turns the camera", turned > 0.5, "%.2f rad in .5 s" % turned)
	_check("right stick turns clockwise (right)", h0.cross(cam._heading).dot(cam._up) < 0.0)
	_axis(JOY_AXIS_RIGHT_X, 0.5)
	var h1 := cam._heading
	await _f(30)
	var half := h1.angle_to(cam._heading)
	_check("response curve: half stick is well under half speed", half < turned * 0.45, "%.2f vs %.2f" % [half, turned])
	_axis(JOY_AXIS_RIGHT_X, 0.0)

	# --- up / down and invert
	var p0 := cam._pitch
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _f(20)
	_check("stick down looks down", cam._pitch < p0)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _f(2)
	GameSettings.set_invert_y(true)
	p0 = cam._pitch
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _f(20)
	_check("invert flips it", cam._pitch > p0)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	GameSettings.set_invert_y(false)

	# --- sensitivity scales the speed
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _f(2)
	GameSettings.set_look_sensitivity(2.0)
	var d2 := Gamepad.look_delta(1.0).length()
	GameSettings.set_look_sensitivity(1.0)
	var d1 := Gamepad.look_delta(1.0).length()
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check("sensitivity doubles the look speed", absf(d2 - 2.0 * d1) < 0.01, "%.3f %.3f" % [d1, d2])
	await _f(2)

	# --- settings round trip
	GameSettings.set_look_sensitivity(1.7)
	GameSettings.set_stick_deadzone(0.3)
	GameSettings.set_invert_y(true)
	GameSettings.set_vibration(false)
	GameSettings.save_settings()
	GameSettings.set_look_sensitivity(1.0)
	GameSettings.set_stick_deadzone(0.18)
	GameSettings.set_invert_y(false)
	GameSettings.set_vibration(true)
	GameSettings._loaded = false
	GameSettings.load_settings()
	_check("settings round trip", is_equal_approx(GameSettings.look_sensitivity, 1.7) and is_equal_approx(GameSettings.stick_deadzone, 0.3)
		and GameSettings.invert_y and not GameSettings.vibration)
	_check("dead zone is applied to the actions", is_equal_approx(InputMap.action_get_deadzone("look_left"), 0.3))
	GameSettings.set_look_sensitivity(1.0)
	GameSettings.set_stick_deadzone(0.18)
	GameSettings.set_invert_y(false)
	GameSettings.set_vibration(true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t_gamepad_settings.cfg"))

	# --- hints follow the device
	Gamepad.note_event(InputEventKey.new())
	_check("keyboard hint", Gamepad.hint("interact") == "[E]")
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	Gamepad.note_event(jb)
	_check("controller hint", Gamepad.hint("interact") == "(Y)")
	await _f(3)
	_check("HUD shows the L3 picture on the bag button", main.hud._bag_b.text == "BAG" and main.hud._bag_b.icon == Gamepad.glyph_texture("L3"), main.hud._bag_b.text)
	_check("help line changes", main.hud._controls_label.text.contains("R-stick"))

	# --- Y uses, X and RT both fire the skill, L3 is the bag
	var has := func(action: String, b: JoyButton) -> bool:
		return InputMap.action_get_events(action).any(func(e): return e is InputEventJoypadButton and e.button_index == b)
	_check("Y = use / place / send across", has.call("interact", JOY_BUTTON_Y) and has.call("build_place", JOY_BUTTON_Y) and has.call("inv_quick", JOY_BUTTON_Y))
	_check("X = skill, and RT too", has.call("skill", JOY_BUTTON_X) and InputMap.action_get_events("skill").any(func(e): return e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_RIGHT))
	_check("L3 = bag and split", has.call("inventory", JOY_BUTTON_LEFT_STICK) and has.call("inv_split", JOY_BUTTON_LEFT_STICK))

	# --- holding the skill keeps hitting (explorer's axe)
	while main.player.role.id != &"explorer":
		main._cycle_lead()
		await _f(5)
	var hits := [0]
	var cb := func(): hits[0] += 1
	main.player.model.tool_hit.connect(cb)
	Input.action_press("skill")
	await _f(150)
	Input.action_release("skill")
	main.player.model.tool_hit.disconnect(cb)
	_check("holding the skill swings again and again", hits[0] >= 3, "hits=%d in 2.5 s" % hits[0])
	await _f(40)

	# --- RB / LB step through the crew
	var order_before: Array = main.crew.duplicate()
	_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _f(3)
	_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	_check("RB: next character leads", main.crew[0] == order_before[1] and main.crew[2] == order_before[0])
	_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _f(3)
	_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_check("LB: previous character leads again", main.crew[0] == order_before[0])
	var evs := InputMap.action_get_events("eat")
	_check("eat is on D-pad up", evs.any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_DPAD_UP))
	_check("take-off is on Back", InputMap.action_get_events("takeoff").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_BACK))
	var sp := InputEventKey.new()
	sp.physical_keycode = KEY_TAB
	sp.shift_pressed = true
	sp.pressed = true
	Input.parse_input_event(sp)
	await _f(3)
	_check("Shift+Tab steps back on the keyboard", main.crew[0] == order_before[2])
	main._cycle_lead()
	await _f(2)

	# --- pause menu: Start opens, B in gameplay does not
	var pm: PauseMenu = main.pause_menu
	_button(JOY_BUTTON_B, true)
	await _f(3)
	_button(JOY_BUTTON_B, false)
	_check("B in gameplay does not pause", not pm.visible)
	_button(JOY_BUTTON_START, true)
	await _f(3)
	_button(JOY_BUTTON_START, false)
	_check("Start opens the pause menu", pm.visible and paused)
	pm._show_page("controller")
	await _f(3)
	_check("controller page has a focused control", root.gui_get_focus_owner() != null, str(root.gui_get_focus_owner()))
	_button(JOY_BUTTON_B, true)
	await _f(3)
	_button(JOY_BUTTON_B, false)
	_check("B goes back to settings", pm.visible and pm._page == "settings", pm._page)
	pm._show_page("controls")
	await _f(2)
	_check("controls page exists", pm._pages.has("controls"))
	_button(JOY_BUTTON_START, true)
	await _f(3)
	_button(JOY_BUTTON_START, false)
	_check("Start closes it from a sub-page? (goes back)", pm._page == "main" or not pm.visible)
	if pm.visible:
		_button(JOY_BUTTON_START, true)
		await _f(3)
		_button(JOY_BUTTON_START, false)
	_check("closed again, game running", not pm.visible and not paused)

	# --- inventory slots reachable by a controller
	main.hud.inventory_panel.open_personal(lead)
	await _f(3)
	var slot = main.hud.inventory_panel._slots[0]
	_check("inventory slots are focusable", slot.focus_mode == Control.FOCUS_ALL)
	slot.grab_focus()
	await _f(2)
	_check("slot takes focus", slot.has_focus())
	main.hud.inventory_panel.close()

	print("RESULT %d failures" % fails)
	quit(fails)
