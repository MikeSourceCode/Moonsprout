extends SceneTree
## Aldebaran: sprites gather loose glitter and hand it over; the light dims and the plants glow toward sunset.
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
func _glitter() -> Array:
	return get_nodes_in_group("pickups").filter(func(p): return p.item_id == "glitter")
func _run() -> void:
	StageDef.current = "fantasy"
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	var sp: GlitterSprite = get_nodes_in_group("sprites")[0]
	# a heap of glitter far from the crew but near the sprite
	for p in _glitter():
		p.queue_free()
	await _f(2)
	# glitter on the far side of the planet from every astronaut, with the sprite hovering over it
	var spot: Vector3 = -main.player.global_position.normalized() * 60.35
	sp._dir = spot.normalized()
	Pickup.spawn(main, "glitter", 1, spot)
	Pickup.spawn(main, "glitter", 1, (spot.normalized() + main.player.global_position.normalized().cross(Vector3.UP).normalized() * 0.01).normalized() * 60.35)
	await _f(60)
	#print("DBG sprite_d=", sp.global_position.distance_to(spot), " glitter=", _glitter().size(), " player_d=", main.player.global_position.distance_to(spot), " sprites=", get_nodes_in_group("sprites").size())
	await _f(240)
	_check("sprite gathered the loose glitter", sp.gathered >= 1, "gathered=%d" % sp.gathered)
	# bring the lead to it: it hands the glitter over
	main.player.global_position = sp.global_position.normalized() * 60.4
	await _f(120)
	_check("sprite handed the glitter over", sp.carried == 0 and sp.given >= 1, "given=%d" % sp.given)
	# day/night
	var st: Stage = main.stage
	st.set_clock(0.0)
	var day_sun: float = st._sun.light_energy
	var day_glow: float = (st._glow_mats[0] as StandardMaterial3D).emission_energy_multiplier
	st.set_clock(120.0)
	_check("dusk reaches 1 at half a day", absf(st.dusk - 1.0) < 0.01)
	_check("sun dims at dusk", st._sun.light_energy < day_sun * 0.5)
	_check("never fully dark", st._sun.light_energy > 0.2 and st._env.ambient_light_energy > 0.3)
	_check("plants glow brighter at dusk", (st._glow_mats[0] as StandardMaterial3D).emission_energy_multiplier > day_glow * 2.0)
	st.set_clock(240.0)
	_check("dawn again after a full day", st.dusk < 0.01)
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
