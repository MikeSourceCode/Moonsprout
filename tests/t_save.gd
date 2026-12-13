extends SceneTree
var main: Node
var fails := 0
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _by_role(m: Node, id: StringName) -> Astronaut:
	for a in m.crew:
		if a.role.id == id: return a
	return null
func _wipe() -> void:
	var d := DirAccess.open(SaveGame.save_dir)
	if d == null: return
	for fn in d.get_files():
		d.remove(fn)
func _write(slot: int, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(SaveGame.save_dir)
	var f := FileAccess.open(SaveGame.slot_path(slot), FileAccess.WRITE)
	f.store_string(text)
	f.close()
func _spot(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z).normalized() * 60.05
func _initialize() -> void:
	SaveGame.save_dir = "user://test_saves"                  # never touch the player's real saves
	GameSettings.path = "user://test_settings.cfg"
	_run()
func _run() -> void:
	_wipe()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	# --- build a recognisable state: explorer, engineer, scientist at three spots, engineer leads
	var e: Astronaut = _by_role(main, &"explorer")
	var g: Astronaut = _by_role(main, &"engineer")
	var s: Astronaut = _by_role(main, &"scientist")
	main._cycle_lead()                                   # engineer leads now
	var spots := {&"explorer": _spot(10, 50, 8), &"engineer": _spot(-20, 40, 30), &"scientist": _spot(30, 30, -30)}
	for a in [e, g, s]:
		a.teleport_to(spots[a.role.id], Vector3(1, 0, 0))
	main.playtime = 123.0
	await _f(10)
	main.lander.inventory.remove("ration_pack", 7)         # 40 -> 33
	main.lander.inventory.add("battery", 3)                # 8 -> 11
	g.inventory.add("sealant_tube", 5)
	var bag_before: Dictionary = g.inventory.totals()
	var lander_before: Dictionary = main.lander.inventory.totals()
	var lead_before: StringName = main.player.role.id
	var order_before: Array = main.crew.map(func(a): return a.role.id)
	var saved_pos := {}
	for a in main.crew:
		saved_pos[a.role.id] = a.global_position
	_check("save slot 1 succeeds", main.save_to_slot(1), SaveGame.last_error)
	_check("save file exists, no .tmp left", FileAccess.file_exists(SaveGame.slot_path(1)) and not FileAccess.file_exists(SaveGame.slot_path(1) + ".tmp"))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveGame.slot_path(1)))
	_check("file is valid JSON with version 1 and the parts", parsed is Dictionary and int(parsed["version"]) == 1 and parsed["parts"].has("game") and parsed["parts"].has("crew/explorer") and parsed["parts"].has("crew/engineer") and parsed["parts"].has("crew/scientist"))
	var sm := SaveGame.slot_summary(1)
	_check("summary: lead + playtime", sm.get("lead") == "Engineer" and absf(float(sm.get("playtime", 0)) - 123.0) < 5.0, str(sm))
	# --- scramble the world
	main._cycle_lead()
	for a in main.crew:
		a.teleport_to(_spot(0, 1, 0.01), Vector3(0, 0, -1))
	main.playtime = 5.0
	await _f(5)
	# --- load through the scene reload path
	var old_main := main
	_check("load_from_slot returns true", main.load_from_slot(1))
	await _f(8)
	main = current_scene
	_check("scene was reloaded (new instance)", main != old_main and is_instance_valid(main) and not is_instance_valid(old_main) or main != old_main)
	await _f(20)
	var lead_d: float = main.player.global_position.distance_to(saved_pos[main.player.role.id])
	_check("the lead is back at its saved spot", lead_d < 0.3, "%.2f m" % lead_d)
	var worst_f := 0.0
	for a in main.crew:
		if not a.is_lead:
			worst_f = maxf(worst_f, a.global_position.distance_to(saved_pos[a.role.id]))
	_check("followers are near theirs (they walk on towards the lead)", worst_f < 1.5, "%.2f m" % worst_f)
	_check("same lead after load", main.player.role.id == lead_before and main.player.is_lead, str(main.player.role.id))
	_check("same crew order after load", main.crew.map(func(a): return a.role.id) == order_before)
	_check("exactly one lead", main.crew.filter(func(a): return a.is_lead).size() == 1)
	_check("camera follows the lead", main.cam_rig.target == main.player)
	_check("play time restored (about 123 s)", main.playtime >= 123.0 and main.playtime < 130.0, "%.1f" % main.playtime)
	_check("game not left paused", not paused)
	_check("ship inventory restored", main.lander.inventory.totals() == lander_before and main.lander.inventory.count_of("ration_pack") == 33, str(main.lander.inventory.count_of("ration_pack")))
	_check("character bag restored", _by_role(main, &"engineer").inventory.totals() == bag_before and bag_before.get("sealant_tube", 0) == 5)
	_check("old followers' histories do not pull them across the moon", main.crew.filter(func(a): return not a.is_lead).all(func(a): return a.global_position.distance_to(saved_pos[a.role.id]) < 6.0))
	# --- exact restore: apply a save and compare BEFORE any physics step runs
	var snap := {}
	for a in main.crew:
		snap[a.role.id] = a.global_position
	var data := SaveGame.read_slot(1)
	for a in main.crew:
		a.teleport_to(_spot(5, 5, 50), Vector3(0, 0, -1))
	SaveGame.apply(self, data)
	var exact := true
	var worst_x := 0.0
	var saved_parts: Dictionary = data["parts"]
	for a in main.crew:
		var want := SaveGame.to_v3(saved_parts["crew/" + String(a.role.id)]["pos"])
		worst_x = maxf(worst_x, a.global_position.distance_to(want))
	_check("apply() puts everyone exactly on the saved position", worst_x < 0.001, "%.5f m" % worst_x)
	# --- quick save slot
	_check("quick save (slot 0)", main.save_to_slot(SaveGame.QUICK_SLOT))
	_check("quick slot has a summary", not SaveGame.slot_summary(0).is_empty())
	# --- bad files must fail politely
	_write(2, "this is not json {{{")
	_check("garbage file: refused", not main.load_from_slot(2) and SaveGame.last_error.contains("damaged"), SaveGame.last_error)
	_write(2, JSON.stringify({"version": 99, "parts": {}}))
	_check("newer version: refused", not main.load_from_slot(2) and SaveGame.last_error.contains("newer"), SaveGame.last_error)
	_write(2, JSON.stringify({"version": 1}))
	_check("missing parts: refused", not main.load_from_slot(2))
	_check("empty slot: refused", not main.load_from_slot(3) and SaveGame.last_error == "empty slot")
	_check("bad slot number refused", not SaveGame.write_slot(self, 9))
	# a save with unusable values must load without crashing and without moving anyone to NaN
	_write(2, JSON.stringify({"version": 1, "saved_at": 0, "parts": {"game": {"order": ["nobody"], "playtime": "oops"}, "crew/explorer": {"pos": [null, "x"], "heading": 5}}}))
	var before_e: Vector3 = _by_role(main, &"explorer").global_position
	var lead_now: StringName = main.player.role.id
	_check("odd values load without crashing", main.load_from_slot(2))
	await _f(8)
	main = current_scene
	await _f(10)
	_check("odd values: nobody teleported to junk", main.crew.all(func(a): return a.global_position.is_finite() and a.global_position.length() > 59.0 and a.global_position.length() < 61.5))
	# --- pause menu
	var pm: PauseMenu = main.pause_menu
	pm.open()
	_check("menu open pauses", paused and pm.is_open())
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	pm._unhandled_input(ev)
	_check("Esc closes the menu and resumes", not paused and not pm.is_open())
	var pev := InputEventAction.new()
	pev.action = "pause"                 # Esc and the controller's Start are both bound to it
	pev.pressed = true
	pm._unhandled_input(pev)
	_check("Esc opens it", paused and pm.is_open())
	pm._open_slots("save")
	await process_frame
	_check("slot page lists 4 slots (quick + 3)", pm._slots_list.get_child_count() == 4, str(pm._slots_list.get_child_count()))
	_wipe()
	pm._open_slots("load")
	await process_frame
	var all_disabled := true
	for b in pm._slots_list.get_children():
		if not (b as Button).disabled: all_disabled = false
	_check("load page: empty slots are disabled", all_disabled)
	pm._open_slots("save")
	await process_frame
	pm._on_slot_pressed(3)
	_check("clicking a save slot saves it", FileAccess.file_exists(SaveGame.slot_path(3)))
	pm._show_page("settings")
	pm._master_slider.value = 40
	pm._music_check.button_pressed = false
	_check("settings page changes the real settings", absf(GameSettings.master_volume - 0.4) < 0.01 and not GameSettings.music_enabled)
	pm._music_check.button_pressed = true
	pm._master_slider.value = 100
	pm.close()
	_check("closing the menu resumes", not paused)
	_check("format_time", PauseMenu.format_time(75) == "1:15" and PauseMenu.format_time(3725) == "1:02:05")
	_wipe()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	print("RESULT %d failures" % fails)
	quit()
