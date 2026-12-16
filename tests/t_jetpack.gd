extends SceneTree
## Jetpack: after the double hop, holding jump burns the tank and lifts; it runs dry; the ground refills it.
var fails := 0
var main: Node
var pl: Astronaut
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _height() -> float:
	return pl.global_position.length() - 60.0
func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	if main.get("_shadow_wall") != null:
		main._shadow_wall.queue_free()
		main._shadow_wall = null
	pl = main.player
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	var up := Vector3(1, 0.1, 0.5).normalized()
	pl.teleport_to(up * 60.2, SphereWalker.any_tangent(up))
	pl.camera_rig.restore(pl.heading, -0.3)
	await _f(40)
	_check("starts with a full tank", pl.jet_fuel > 0.99)
	# a plain jump while holding jump does not fly
	Input.action_press("jump")
	await _f(90)
	_check("holding jump on a single jump does not light the jetpack", not pl.jetting)
	Input.action_release("jump")
	while not pl.is_on_floor():
		await _f(1)
	await _f(10)
	# jump, release, hop again and keep holding
	Input.action_press("jump"); await _f(3); Input.action_release("jump")
	await _f(20)
	Input.action_press("jump")
	await _f(30)
	_check("jetpack on after the double hop and a short hold", pl.jetting)
	var h0 := _height()
	await _f(120)
	var h1 := _height()
	_check("it carries the lead up", h1 > h0 + 2.0 and h1 > 6.0, "%.1f -> %.1f m" % [h0, h1])
	_check("tank is draining", pl.jet_fuel < 0.8, "fuel %.2f" % pl.jet_fuel)
	# hold until empty: about JET_TIME seconds in all
	var frames := 0
	while pl.jet_fuel > 0.0 and frames < 900:
		await _f(1)
		frames += 1
	_check("tank runs dry after about 10 s of thrust", pl.jet_fuel <= 0.0 and frames < 700, "%d extra frames" % frames)
	await _f(5)
	_check("thrust stops when empty", not pl.jetting)
	Input.action_release("jump")
	while not pl.is_on_floor():
		await _f(1)
	await _f(150)
	_check("the ground refills the tank", pl.jet_fuel > 0.99, "fuel %.2f" % pl.jet_fuel)
	_check("HUD air bar follows the tank", absf(main.hud._air_bar.value - pl.jet_fuel) < 0.05)
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
