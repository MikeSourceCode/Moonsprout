extends SceneTree
## HUD with controller pictures (next to the lander), then the controls help page.
var main: Node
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
	await _f(20)
	Gamepad.using_pad = true
	var l = main.lander
	main.player.global_position = l.global_position + l.global_position.normalized() * 1.0 + SphereWalker.any_tangent(l.global_position.normalized()) * 3.0
	await _f(40)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR") + "/shots/glyph_hud.png")
	main.pause_menu.open()
	main.pause_menu._show_page("controls")
	await _f(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTDIR") + "/shots/glyph_help.png")
	quit()
