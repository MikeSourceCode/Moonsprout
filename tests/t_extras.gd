extends SceneTree
## Claw aim assist, dropping items from a bag, and the display settings (interface size).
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
func _fresh(intro := 0) -> void:
	if main != null:
		main.queue_free()
		await _f(3)
	Intro.forced = intro
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
func _lead(id: StringName) -> Astronaut:
	while main.player.role.id != id:
		main._cycle_lead()
		await _f(2)
	return main.player
func _clear_pickups() -> void:
	for p in get_nodes_in_group("pickups"):
		p.remove_from_group("pickups")
		p.queue_free()
func _shoot_at(angle_deg: float, dist: float) -> bool:
	## Stand the scientist on open ground, drop a pickup off the facing by angle_deg, fire; true if it ends up in the bag.
	var a: Astronaut = await _lead(&"scientist")
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.queue_free()
	_clear_pickups()
	a.inventory.clear()
	var spot := Vector3(10.0, 58.0, 12.0).normalized() * 60.2
	a.teleport_to(spot, Vector3.FORWARD)
	await _f(25)
	var up := a.get_up()
	var dir := a.heading.rotated(up, deg_to_rad(angle_deg))
	var at := (a.global_position + dir * dist).normalized() * 60.35
	Pickup.spawn(main, "scrap", 1, at).drop_lock = 30.0       # nobody walks into it by accident
	await _f(2)
	a.role.skill_pressed(a)
	await _f(80)
	for p in get_nodes_in_group("pickups"):
		p.drop_lock = 0.0
	await _f(30)
	return a.inventory.count_of("scrap") > 0

func _run() -> void:
	# ---------------------------------------------------------------- settings
	GameSettings.path = "user://t_extras.cfg"
	GameSettings.load_settings()
	_check("aim assist is on by default", GameSettings.aim_assist)
	_check("auto scale: 720p is 1.0", is_equal_approx(GameSettings.effective_ui_scale(720.0), 1.0))
	_check("auto scale: 1080p is 1.5", is_equal_approx(GameSettings.effective_ui_scale(1080.0), 1.5))
	_check("auto scale: tiny windows never shrink the text", is_equal_approx(GameSettings.effective_ui_scale(400.0), 1.0))
	_check("auto scale: capped at 2.5", is_equal_approx(GameSettings.effective_ui_scale(4320.0), 2.5))
	GameSettings.set_ui_scale(1.75)
	GameSettings.aim_assist = false
	GameSettings.set_fullscreen(false)
	GameSettings.save_settings()
	GameSettings.ui_scale = 0.0
	GameSettings.aim_assist = true
	var cfg := ConfigFile.new()
	cfg.load(GameSettings.path)
	_check("display settings are saved", is_equal_approx(float(cfg.get_value("display", "ui_scale")), 1.75) and cfg.get_value("controller", "aim_assist") == false)
	GameSettings._loaded = false
	GameSettings.load_settings()
	_check("and read back", is_equal_approx(GameSettings.ui_scale, 1.75) and not GameSettings.aim_assist)
	_check("the window's content scale follows", is_equal_approx(root.content_scale_factor, 1.75))
	GameSettings.aim_assist = true

	# ---------------------------------------------------------------- the landing text keeps its pixel size
	for sc in [1.0, 2.0]:
		GameSettings.set_ui_scale(sc)
		await _fresh(1)
		var t: Label = main.intro._title
		var px := t.get_theme_font_size("font_size")
		_check("landing title is 140 real pixels at interface scale %.1f" % sc, px * sc > 139.0 and px * sc < 141.0, str(px))
		main.intro.skip()
	GameSettings.set_ui_scale(1.0)

	# ---------------------------------------------------------------- aim assist
	await _fresh(0)
	GameSettings.aim_assist = false
	var miss := await _shoot_at(28.0, 3.6)
	_check("without assist a target 28 degrees off is missed", not miss)
	GameSettings.aim_assist = true
	var hit := await _shoot_at(28.0, 3.6)
	_check("with assist the claw locks on and brings it back", hit)
	var straight := await _shoot_at(0.0, 3.0)
	_check("straight ahead still works", straight)
	var far := await _shoot_at(80.0, 3.0)
	_check("a target far off to the side is not grabbed", not far)

	# ---------------------------------------------------------------- dropping items
	await _fresh(0)
	var lead: Astronaut = main.player
	lead.inventory.clear()
	lead.inventory.add("scrap", 5)
	var panel: InventoryPanel = main.hud.inventory_panel
	panel.open_personal(lead)
	await _f(2)
	var before := get_nodes_in_group("pickups").size()
	var p: Pickup = panel.drop(lead.inventory, 0)
	await _f(2)
	_check("drop empties the slot", lead.inventory.count_of("scrap") == 0)
	_check("and leaves a pickup with the whole stack", p != null and p.item_id == "scrap" and p.count == 5 and get_nodes_in_group("pickups").size() == before + 1)
	_check("it lies on the ground in front of the lead", p.global_position.distance_to(lead.global_position) > 1.8 and absf(p.global_position.length() - 60.35) < 1.0, str(p.global_position.distance_to(lead.global_position)))
	_check("an empty slot drops nothing", panel.drop(lead.inventory, 0) == null)
	panel.close()
	# the full name is shown for the focused / hovered / carried item
	lead.inventory.add("sprout", 3)
	panel.open_personal(lead)
	await _f(2)
	_check("nothing pointed at: a hint", panel.item_name_text().begins_with("Point at"))
	panel.point_at(lead.inventory, 0)
	_check("pointing at a stack spells out its name", panel.item_name_text().begins_with("Moon sprout") and panel.item_name_text().contains("x3"), panel.item_name_text())
	panel.click(lead.inventory, 0)
	_check("carrying it says so", panel.item_name_text().begins_with("Carrying: Moon sprout"), panel.item_name_text())
	panel.click(lead.inventory, 1)
	panel.point_away(lead.inventory, 0)
	panel.point_at(lead.inventory, 1)
	_check("a focused slot's name follows the focus", panel.item_name_text().contains("Moon sprout"))
	lead.inventory.clear()
	panel.close()
	p.global_position = lead.global_position
	await _f(60)
	_check("it cannot be picked straight back up", is_instance_valid(p) and lead.inventory.count_of("scrap") == 0)
	await _f(240)
	_check("after a few seconds it can be", lead.inventory.count_of("scrap") == 5)

	var ship: Inventory = main.lander.inventory
	var n0 := ship.count_of("battery")
	panel.open_lander(ship, main.crew, lead)
	var slot := -1
	for i in ship.size():
		if not ship.is_slot_empty(i) and ship.get_slot(i)["id"] == "battery":
			slot = i
			break
	var cnt: int = ship.get_slot(slot)["count"] if slot >= 0 else 0
	var q: Pickup = panel.drop(ship, slot) if slot >= 0 else null
	_check("dropping ship cargo puts it beside the lander", q != null and q.global_position.distance_to(main.lander.global_position) < 8.0 and q.count == cnt)
	_check("and the total is conserved", ship.count_of("battery") + (q.count if q != null else 0) == n0)
	_check("drop has keyboard, mouse and pad bindings", InputMap.has_action("inv_drop") and InputMap.action_get_events("inv_drop").size() >= 2)
	panel.close()

	# ---------------------------------------------------------------- the ship alone can finish every mission
	for id in StageDef.ORDER:
		StageDef.current = id
		await _fresh(0)
		var need := {}
		for b in get_nodes_in_group("beacons"):
			var n: Dictionary = Beacon.MISSIONS[b.mission]["need"]
			for k in n:
				need[k] = int(need.get(k, 0)) + int(n[k])
		if id == "moon":
			for k in Station.RECIPES["floodlight"]["cost"]:
				need[k] = int(need.get(k, 0)) + 2 * int(Station.RECIPES["floodlight"]["cost"][k])
		var ship2: Inventory = main.lander.inventory
		var lacking := []
		for k in need:
			if ship2.count_of(k) < int(need[k]):
				lacking.append("%s %d/%d" % [k, ship2.count_of(k), need[k]])
		_check("%s: the ship carries everything its missions need" % id, lacking.is_empty(), str(lacking))
	StageDef.current = "moon"

	# the galley cooks from a freeze-dried meal when there are no sprouts
	await _fresh(0)
	var gal := Station.create("galley") as Galley
	main.add_child(gal)
	var ex: Astronaut = null
	for a in main.crew:
		if a.role.id == &"explorer": ex = a
	ex.inventory.clear()
	main.lander.inventory.clear()
	main.lander.inventory.add("ration_pack", 2)
	main.lander.inventory.add("freeze_dried_meal", 1)
	var msg: String = gal.interact(ex)
	_check("galley cooks with no sprouts", msg == "Cooking..." and gal.cooking_left > 0.0, msg)
	gal.cooking_left = 0.01
	await _f(5)
	gal.interact(ex)
	_check("and hands over two hot meals", ex.inventory.count_of("hot_meal") + main.lander.inventory.count_of("hot_meal") == 2)

	for f in DirAccess.get_files_at("res://art/items"):
		if f.ends_with(".png"):
			_check("art/items/%s belongs to a real item" % f, Items.is_valid(f.get_basename()))
			_check("and loads as the bag picture", Items.icon(f.get_basename()) != null)
	GameSettings.ui_scale = 0.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://t_extras.cfg"))
	print("RESULT %d failures" % fails)
	quit(fails)
