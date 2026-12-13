extends SceneTree
## Sound effects: every file loads, loops loop, and the actions ask for the right sounds.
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

func _crew(id: StringName) -> void:
	while main.player.role.id != id:
		main._cycle_lead()
		await _f(5)

func _run() -> void:
	var names := ["torch_loop", "thruster_loop", "axe_swing", "axe_hit", "claw_launch", "claw_grab", "claw_retract", "hatch",
		"land_thud", "ground_pound", "land_soft", "jump", "hurt", "pickup", "chime", "gate_open", "build_place"]
	for n in names:
		var s := Sfx.stream(n)
		_check("%s loads" % n, s is AudioStreamWAV and (s as AudioStreamWAV).data.size() > 1000)
	Intro.forced = 0
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(30)
	var loopp := Sfx.loop("torch_loop", main)
	_check("a loop loops", (loopp.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD and (loopp.stream as AudioStreamWAV).loop_end > 1000)
	loopp.queue_free()

	# --- explorer: swing and hit
	await _crew(&"explorer")
	Sfx.played.clear()
	Input.action_press("skill")
	await _f(80)
	Input.action_release("skill")
	_check("axe swings and hits", Sfx.played.has("axe_swing") and Sfx.played.has("axe_hit"), str(Sfx.played))
	_check("holding it swings more than once", Sfx.played.count("axe_swing") >= 2, str(Sfx.played.count("axe_swing")))
	await _f(40)

	# --- engineer: torch hiss only while held
	await _crew(&"engineer")
	var eng = main.player.role
	Input.action_press("skill")
	await _f(20)
	_check("torch hiss plays while held", eng._snd != null and eng._snd.playing)
	Input.action_release("skill")
	await _f(10)
	_check("and stops when released", not eng._snd.playing)

	# --- scientist: claw
	await _crew(&"scientist")
	Sfx.played.clear()
	Input.action_press("skill")
	await _f(5)
	Input.action_release("skill")
	await _f(120)
	_check("claw launches, grabs and reels in", Sfx.played.has("claw_launch") and Sfx.played.has("claw_grab") and Sfx.played.has("claw_retract"), str(Sfx.played))

	# --- jump, hurt, pound
	var lead: Astronaut = main.player
	Sfx.played.clear()
	lead.take_damage(1, lead.global_position)
	_check("hurt", Sfx.played.has("hurt"))
	Input.action_press("jump")
	await _f(5)
	Input.action_release("jump")
	await _f(90)
	_check("jump and a landing", Sfx.played.has("jump") and Sfx.played.has("land_soft"), str(Sfx.played))

	# --- lander engine follows the thrust
	main.lander.set_thrust(1.0, 0.0)
	_check("engine roars at full thrust", main.lander._engine_snd != null and main.lander._engine_snd.playing)
	main.lander.set_thrust(0.0, 0.0)
	_check("and is silent at zero", not main.lander._engine_snd.playing)

	print("RESULT %d failures" % fails)
	quit(fails)
