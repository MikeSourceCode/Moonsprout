extends SceneTree
## The moon boss: appears after the last beacon, can be hurt, music layer follows distance, save/load, defeat.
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
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(40)
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	var bf: BossFight = main.boss_fight
	_check("the moon has a boss fight and no gate", bf != null and main.gate == null and get_first_node_in_group("dark_gate") == null)
	_check("it is the stage goal", get_first_node_in_group("stage_goal") == bf)
	_check("no boss yet", bf.boss == null and not bf.spawned)
	_check("the tracker teases it", main.hud.mission_text().contains("Moon Stomper"))
	_check("no take-off offer yet", not Takeoff.objectives_met(self))
	# fix the beacons: the walker arrives
	for b in get_nodes_in_group("beacons"):
		b.fixed = true
	await _f(50)
	_check("boss spawns after the last beacon", bf.spawned and bf.boss != null)
	var boss: WalkerBoss = bf.boss
	_check("it drops from the sky", boss.altitude > 5.0)
	_check("tracker says defeat it", main.hud.mission_text().contains("Defeat"))
	_check("it is hittable and in the boss group", boss.is_in_group("hittable") and boss.is_in_group("boss"))
	var before := boss.hp
	boss.take_hit(3.0, null)
	_check("hits are ignored while it falls", is_equal_approx(boss.hp, before))
	await _f(240)
	_check("it landed", boss.altitude <= 0.0 and boss._landed)
	_check("on the ground", absf(boss.global_position.length() - 60.2) < 0.5, str(boss.global_position.length()))
	# music follows distance
	for a in get_nodes_in_group("astronauts"):
		a.teleport_to(boss.global_position.normalized().rotated(boss.global_position.cross(Vector3.UP).normalized(), 0.15) * 60.2, Vector3.FORWARD)
	await _f(120)
	var near_db := bf.music_db
	var axis: Vector3 = boss.global_position.cross(Vector3.UP).normalized()
	for a in get_nodes_in_group("astronauts"):
		a.teleport_to(boss.global_position.normalized().rotated(axis, 1.5) * 60.2, Vector3.FORWARD)
	await _f(200)
	_check("beat layer is louder near the boss", near_db > bf.music_db + 10.0, "%.1f vs %.1f" % [near_db, bf.music_db])
	_check("beat layer is silent far away", not bf._music.playing)
	# it walks toward the crew
	var d0 := boss.global_position.distance_to(main.player.global_position)
	await _f(120)
	var d1 := boss.global_position.distance_to(main.player.global_position)
	_check("it walks toward the crew", d1 < d0 - 2.0, "%.1f -> %.1f" % [d0, d1])
	# damage and save/load
	boss.take_hit(5.0, null)
	_check("damage lowers health", is_equal_approx(boss.hp, WalkerBoss.MAX_HP - 5.0))
	var saved := bf.save_data()
	_check("health is saved", is_equal_approx(float(saved["hp"]), WalkerBoss.MAX_HP - 5.0) and bool(saved["spawned"]))
	bf.load_data(saved)
	await _f(5)
	_check("load brings it back with the same health", bf.boss != null and is_equal_approx(bf.boss.hp, WalkerBoss.MAX_HP - 5.0))
	boss = bf.boss
	# a shot is fired at the crew
	var shots := 0
	for i in 400:
		await _f(1)
		shots = maxi(shots, get_nodes_in_group("rover_shots").size())
	_check("it fires bolts", shots > 0)
	# beat it
	var drops_before := get_nodes_in_group("studs").size()
	boss.take_hit(100.0, null)
	await _f(200)
	_check("the fight is won", bf.finished and bf.boss == null)
	_check("studs rain down", get_nodes_in_group("studs").size() > drops_before + 10)
	_check("take-off is offered", Takeoff.objectives_met(self))
	_check("tracker says return", main.hud.mission_text().contains("lander"))
	var again := bf.save_data()
	_check("finish is saved", bool(again["finished"]))
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
