extends SceneTree
## Cosmetics: buying with studs, wearing, the model changing, the wardrobe page, persistence.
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
	Profile.path = "user://test_profile_wardrobe.cfg"
	DirAccess.remove_absolute(Profile.path)
	Profile.reread()
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(40)
	var eng: Astronaut = null
	for a in main.crew:
		if a.role.id == &"engineer": eng = a
	var white: Color = eng.model._suit_mat.albedo_color
	_check("starts standard", Profile.worn("engineer", "hat") == "" and eng.model._hat == null)
	# can't wear what you don't own
	_check("cannot wear unowned", not Cosmetics.equip("engineer", "hat", "hat_crown"))
	# can't afford
	Profile.studs = 5
	_check("cannot buy without studs", not Cosmetics.buy("hat_crown") and not Profile.owns("hat_crown"))
	Profile.studs = 100
	_check("buying spends studs", Cosmetics.buy("hat_crown") and Profile.studs == 50 and Profile.owns("hat_crown"))
	_check("buying twice is free", Cosmetics.buy("hat_crown") and Profile.studs == 50)
	_check("wrong slot refused", not Cosmetics.equip("engineer", "suit", "hat_crown"))
	Cosmetics.buy("suit_red"); Cosmetics.buy("gloves_green")
	_check("equip all three", Cosmetics.equip("engineer", "hat", "hat_crown") and Cosmetics.equip("engineer", "suit", "suit_red") and Cosmetics.equip("engineer", "gloves", "gloves_green"))
	eng.refresh_look()
	_check("hat appears", eng.model._hat != null and eng.model._hat.get_child_count() > 3)
	_check("suit colour changes", eng.model._suit_mat.albedo_color.is_equal_approx(Cosmetics.ITEMS["suit_red"]["color"]) and not eng.model._suit_mat.albedo_color.is_equal_approx(white))
	_check("gloves colour changes", eng.model._glove_mat.albedo_color.is_equal_approx(Cosmetics.ITEMS["gloves_green"]["color"]))
	for a in main.crew:
		if a != eng:
			a.refresh_look()
			_check("%s stays standard" % a.role.id, a.model._hat == null and a.model._suit_mat.albedo_color.is_equal_approx(white))
	# every hat builds, the propeller spins
	for id in Cosmetics.options("hat"):
		eng.model.set_hat(id)
		_check("hat %s builds" % id, (id == "" and eng.model._hat == null) or eng.model._hat.get_child_count() >= 3)
	eng.model.set_hat("hat_propeller")
	var r0: float = eng.model._blades.rotation.y
	await _f(20)
	_check("propeller spins", eng.model._blades.rotation.y != r0)
	eng.model.set_hat("")
	# persistence
	Profile.flush()
	Profile.reread()
	_check("kept in the profile", Profile.owns("hat_crown") and Profile.studs == 20 and Profile.worn("engineer", "hat") == "hat_crown")
	Profile.studs = 50
	# the page
	var pm: PauseMenu = main.pause_menu
	pm.open()
	pm._show_page("wardrobe")
	await _f(5)
	_check("wardrobe shows the wearer", pm._wd_role == "explorer" and pm._wd_model != null)
	pm._wd_pick_role("engineer")
	_check("shows what the engineer wears", pm._wd_id("hat") == "hat_crown" and pm._wd_rows["hat"]["act"].text == "Wearing it")
	pm._wd_step("hat", 1)
	var after: String = pm._wd_id("hat")
	_check("arrow moves on", after != "hat_crown")
	_check("studs shown", pm._wd_studs.text == "Studs: 50")
	# buy through the page: party hat costs 25
	for i in 10:
		if pm._wd_id("hat") == "hat_party": break
		pm._wd_step("hat", 1)
	_check("party hat offered for sale", pm._wd_rows["hat"]["act"].text.begins_with("Buy for 25"))
	pm._wd_act("hat")
	_check("bought and worn", Profile.owns("hat_party") and Profile.worn("engineer", "hat") == "hat_party" and Profile.studs == 25)
	_check("the crew member changed live", eng.model.hat_id == "hat_party")
	pm._wd_pick_role("scientist")
	pm._wd_step("suit", 5)
	var act: Button = pm._wd_rows["suit"]["act"]
	_check("too expensive shown", act.disabled and act.text.begins_with("Needs"), act.text)
	pm.close()
	DirAccess.remove_absolute(Profile.path)
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
