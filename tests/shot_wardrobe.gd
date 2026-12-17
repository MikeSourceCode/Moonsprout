extends SceneTree
## The wardrobe page, and the crew in their new clothes.
var main: Node
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _run() -> void:
	Profile.path = "user://shot_profile.cfg"
	Profile.reread()
	Profile.studs = 120
	for id in ["hat_propeller", "hat_chef", "hat_crown", "suit_pink", "suit_blue", "gloves_yellow", "gloves_red"]:
		Profile.give(id)
	Cosmetics.equip("explorer", "hat", "hat_propeller"); Cosmetics.equip("explorer", "suit", "suit_pink"); Cosmetics.equip("explorer", "gloves", "gloves_yellow")
	Cosmetics.equip("engineer", "hat", "hat_chef"); Cosmetics.equip("engineer", "suit", "suit_blue"); Cosmetics.equip("engineer", "gloves", "gloves_red")
	Cosmetics.equip("scientist", "hat", "hat_crown")
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(300)
	for d in get_nodes_in_group("drones"):
		d.queue_free()
	main.start_selfie()
	await _f(40)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/wardrobe_crew.png" % OS.get_environment("SHOTDIR"))
	main.selfie.end()
	await _f(20)
	main.pause_menu.open()
	main.pause_menu._show_page("wardrobe")
	await _f(30)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/shots/wardrobe_page.png" % OS.get_environment("SHOTDIR"))
	DirAccess.remove_absolute(Profile.path)
	quit()
