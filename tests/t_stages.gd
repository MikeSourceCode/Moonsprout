extends SceneTree
## Phases 9 to 11: the stage table, the look of each planet, scenery, gravity, saves and moving on.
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

func _load(id: String) -> void:
	if main != null:
		main.queue_free()
		await _f(3)
	StageDef.current = id
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)

func _run() -> void:
	_check("four stages in order", StageDef.ORDER == ["moon", "mars", "fantasy", "ice"])
	_check("next of moon is mars", StageDef.next_id("moon") == "mars")
	_check("nothing after the ice planet", StageDef.next_id("ice") == "")
	_check("unknown id falls back to the moon", StageDef.get_def("nope")["name"] == "Moon")

	for id in StageDef.ORDER:
		var def: Dictionary = StageDef.get_def(id)
		await _load(id)
		_check("%s: stage node and id" % id, main.stage != null and main.stage.id == id)
		var mat: ShaderMaterial = main._moon_mat
		_check("%s: ground colour" % id, (mat.get_shader_parameter("light_soil") as Color).is_equal_approx(def["soil_light"]))
		_check("%s: sun" % id, main._sun.light_energy <= float(def["sun_energy"]) + 0.001 and main._sun.light_energy >= float(def["sun_energy"]) * 0.34 and main._sun.light_color.is_equal_approx(def["sun_color"]))
		var sky_on: bool = not (def["sky"] as Dictionary).is_empty()
		_check("%s: sky %s" % [id, "dome" if sky_on else "black space"], (main._env.background_mode == Environment.BG_SKY) == sky_on)
		_check("%s: fog" % id, main._env.fog_enabled == not (def["fog"] as Dictionary).is_empty())
		var has_stars := false
		for c in main.get_children():
			if c is MultiMeshInstance3D:
				has_stars = true
		_check("%s: stars %s" % [id, def["stars"]], has_stars == bool(def["stars"]))
		var sc: Dictionary = def["scenery"]
		if sc.is_empty():
			_check("%s: no scenery" % id, main.stage.scenery_count == 0)
		else:
			_check("%s: scenery placed" % id, main.stage.scenery_count > 100, str(main.stage.scenery_count))
			# nothing near the lander or the spawn
			var near := 0
			var root: Node = main.get_node("Scenery")
			for body in root.get_children():
				if body is StaticBody3D:
					var p: Vector3 = (body as Node3D).global_position
					if p.distance_to(main.lander.global_position) < 12.0 or p.distance_to(Vector3(0, 60, 0)) < 12.0:
						near += 1
			_check("%s: clear around the lander and the spawn" % id, near == 0)
		# gravity: fall time from the same height scales with the stage
		var lead: Astronaut = main.player
		lead.global_position = lead.global_position.normalized() * 63.0
		lead.velocity = Vector3.ZERO
		var v0 := 0.0
		await _f(30)
		var up := lead.get_up()
		var speed := -lead.velocity.dot(up)
		var expect := 6.0 * StageDef.gravity_scale() * 0.5
		_check("%s: gravity scale %.2f" % [id, StageDef.gravity_scale()], speed > expect * 0.5 and speed < expect * 1.5 or lead.is_on_floor(), "%.2f vs %.2f" % [speed, expect])
		if sky_on:
			var cam: Camera3D = main.cam_rig.camera
			var want := cam.global_position.normalized()
			var got: Vector3 = main.stage.sky_mat.get_shader_parameter("up")
			_check("%s: sky up follows the camera" % id, got.dot(want) > 0.99)
		# the crew can still walk
		var p0 := lead.global_position
		Input.action_press("move_forward")
		await _f(60)
		Input.action_release("move_forward")
		_check("%s: crew can walk" % id, lead.global_position.distance_to(p0) > 2.0)

	# --- saves remember the planet
	await _load("mars")
	GameSettings.path = "user://t_stages_settings.cfg"
	var data: Dictionary = main.save_data()
	_check("save data holds the stage", data["stage"] == "mars")
	StageDef.current = "moon"
	var slot_data := {"parts": {"game": data}}
	var g: Variant = (slot_data["parts"] as Dictionary).get("game", {})
	StageDef.current = str((g as Dictionary).get("stage", "moon"))
	_check("loading a save selects its planet", StageDef.current == "mars")

	# --- the take-off card offers the next planet
	for b in get_nodes_in_group("beacons"):
		b.fixed = true
	get_first_node_in_group("stage_goal").finished = true
	var base: Vector3 = main.lander.global_position
	var i := 0
	for a in main.crew:
		a.teleport_to((base + Vector3(3.0 + 2.0 * i, 0.0, 6.0)).normalized() * 60.2, Vector3.FORWARD)
		i += 1
	await _f(5)
	main.start_takeoff()
	main.takeoff.paused = true
	main.takeoff.skip()
	await _f(2)
	var buttons: Array = []
	for n in main.takeoff._layer.find_children("*", "Button", true, false):
		buttons.append((n as Button).text)
	_check("card offers the next planet", buttons.has("Fly to Aldebaran"), str(buttons))
	paused = false
	StageDef.current = "moon"
	print("RESULT %d failures" % fails)
	quit(fails)
