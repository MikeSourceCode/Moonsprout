extends SceneTree
## Phase 7: the landing intro. A pure function of the clock, so seek() can check any moment.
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
func _fresh() -> void:
	if main != null:
		main.queue_free()
		await _f(3)
	Intro.forced = 1
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(5)

func _run() -> void:
	# --- off by default when headless, and when forced off
	Intro.forced = -1
	_check("headless runs skip the intro by default", not Intro.should_play())
	Intro.forced = 0
	_check("forced off", not Intro.should_play())
	Intro.forced = 1
	_check("forced on", Intro.should_play())

	await _fresh()
	var it: Intro = main.intro
	var L: Transform3D = it._L
	_check("a new game starts the intro", it != null and not it.done)
	_check("crew are scripted and hidden at the start", main.crew.all(func(a): return a.scripted and not a.script_visible))
	_check("the HUD is hidden during the intro", not main.hud.visible)
	_check("the cutscene camera is current", it.cam.current)
	_check("starts on black", it._fade.color.a > 0.99)
	it.paused = true
	it.seek(0.5)
	var a_before: float = it._title.modulate.a
	it.seek((Intro.T_NAME_IN + Intro.T_NAME_OUT) * 0.5)
	var a_mid: float = it._title.modulate.a
	it.seek(Intro.T_LAND - 0.5)
	var a_end: float = it._title.modulate.a
	_check("planet name fades in and out before touchdown", a_before < 0.01 and a_mid > 0.99 and a_end < 0.01, "%.2f %.2f %.2f" % [a_before, a_mid, a_end])
	_check("the big text is the planet's name", it._title.text == StageDef.current_def()["name"] and it._title.get_theme_font_size("font_size") >= 100)
	it.seek(0.0)
	it.paused = true

	# --- descent: high at the start, lower and lower, flames swelling near the ground
	var prev := 1e9
	var monotone := true
	var thr_start := 0.0
	var thr_near := 0.0
	for k in 20:
		var tt: float = Intro.T_LAND * k / 20.0
		it.seek(tt)
		var alt: float = (main.lander.global_position - L.origin).dot(L.basis.y)
		if alt > prev + 0.001: monotone = false
		prev = alt
		if k == 0: thr_start = main.lander.thrust
		if k == 19: thr_near = main.lander.thrust
	_check("the lander only ever goes down", monotone)
	it.seek(0.0)
	var alt0: float = (main.lander.global_position - L.origin).dot(L.basis.y)
	_check("it starts high above the landing spot", absf(alt0 - Intro.START_ALT) < 0.01, str(alt0))
	it.seek(Intro.T_LAND - 0.3)
	var alt_end: float = (main.lander.global_position - L.origin).dot(L.basis.y)
	_check("it slows to a crawl near the ground", alt_end < 0.5, str(alt_end))
	_check("the fire is stronger near the ground", thr_near > thr_start + 0.3, "%.2f -> %.2f" % [thr_start, thr_near])
	_check("flame cones are visible during the burn", main.lander._flames.any(func(f): return f.visible))
	it.seek(Intro.T_LAND + 2.0)
	_check("after touchdown the lander sits exactly on its spot", main.lander.global_position.distance_to(L.origin) < 0.001)
	_check("engines are off after touchdown", main.lander.thrust == 0.0 and not main.lander._flames.any(func(f): return f.visible))

	# --- hatch, stairs, props
	it.seek(Intro.T_HATCH - 0.1)
	_check("hatch is still closed before it opens", absf(main.lander.hatch.rotation_degrees.x) < 0.01)
	it.seek(Intro.T_HATCH + 1.5)
	_check("hatch opens", main.lander.hatch.rotation_degrees.x < -100.0)
	it.seek(Intro.T_LADDER - 0.1)
	_check("stairs are stowed first", not main.lander.ladder.visible)
	it.seek(Intro.T_LADDER + 1.5)
	_check("stairs extend", main.lander.ladder.visible and main.lander.ladder.scale.x > 0.99)
	it.seek(Intro.T_PROPS - 0.1)
	_check("props are hidden before they appear", main.lander.cargo.get_children().all(func(c): return not c.visible))
	it.seek(Intro.T_PROPS + Intro.PROPS_TIME + 0.2)
	_check("props have all appeared at full size", main.lander.cargo.get_children().all(func(c): return c.visible and absf(c.scale.x - 1.0) < 0.01))

	# --- crew come down one at a time
	it.seek(Intro.CREW_START[0] - 0.1)
	_check("nobody is out before the first crew member's cue", main.crew.all(func(a): return not a.script_visible))
	it.seek(Intro.CREW_START[0] + 0.5)
	_check("the first crew member is out, the others not yet", main.crew[0].script_visible and not main.crew[1].script_visible and not main.crew[2].script_visible)
	it.seek(Intro.CREW_START[0] + 1.5)
	var lead: Astronaut = main.crew[0]
	var on_ladder := lead.script_pos.distance_to(L * Lander.ladder_top()) > 0.3 and lead.script_pos.distance_to(L * Lander.ladder_foot()) > 0.3
	_check("they climb down the ladder (walking)", on_ladder and lead.script_speed > 0.0)
	it.seek(Intro.CREW_START[2] + 0.5)
	_check("all three are out", main.crew.all(func(a): return a.script_visible))
	it.seek(Intro.T_BLEND)
	var ok_spots := true
	for i in 3:
		var want: Vector3 = (L * Vector3(Intro.STAND[i].x, 0.0, Intro.STAND[i].z)).normalized() * Intro.GROUND_R
		if main.crew[i].script_pos.distance_to(want) > 0.05: ok_spots = false
	_check("by the end each stands on their spot beside the stairs", ok_spots)

	# --- real-time playback to the end, fast
	it.seek(0.0)
	it.paused = false
	it.time_scale = 40.0
	var frames := 0
	while not it.done and frames < 400:
		await _f(1)
		frames += 1
	_check("the intro finishes by itself", it.done, "%d frames" % frames)
	await _f(3)
	_check("control is handed back: nobody scripted, all visible", main.crew.all(func(a): return not a.scripted and a.model.visible))
	_check("the HUD is back", main.hud.visible)
	_check("the game camera is current again", main.cam_rig.camera.current)
	_check("the lander is parked", main.lander.global_position.distance_to(L.origin) < 0.001 and main.lander.thrust == 0.0)
	_check("hatch open, stairs out, props in after the intro", main.lander.hatch.rotation_degrees.x < -100.0 and main.lander.ladder.visible and main.lander.cargo.get_children().all(func(c): return c.visible))
	var p: Astronaut = main.player
	_check("the lead can walk: stepping forward moves them", p.is_lead and not p.scripted)
	var before := p.global_position
	Input.action_press("move_forward")
	await _f(40)
	Input.action_release("move_forward")
	_check("W moves the lead after the intro", p.global_position.distance_to(before) > 1.0, str(p.global_position.distance_to(before)))
	_check("the crew are near the lander", main.crew.all(func(a): return a.global_position.distance_to(L.origin) < 15.0))
	_check("nobody was hurt during the intro", main.crew.all(func(a): return a.health >= Astronaut.MAX_HEALTH))

	# --- skipping lands in the same place
	await _fresh()
	var it2: Intro = main.intro
	var L2: Transform3D = it2._L
	await _f(30)
	var fin := [false]
	it2.finished.connect(func(): fin[0] = true)
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _f(3)
	if not it2.done:
		it2.skip()
	_check("skipping ends the intro", it2.done and fin[0])
	_check("skip leaves the same final state", main.lander.global_position.distance_to(L2.origin) < 0.001 and main.crew.all(func(a): return not a.scripted) and main.hud.visible and main.cam_rig.camera.current)
	var d1: float = main.crew[0].global_position.distance_to((L2 * Vector3(Intro.STAND[0].x, 0.0, Intro.STAND[0].z)).normalized() * Intro.GROUND_R)
	_check("the lead stands at the lander's front", d1 < 0.6, str(d1))
	it2.skip()
	_check("skipping twice is harmless", it2.done)

	Intro.forced = -1
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
