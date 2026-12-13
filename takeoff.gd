class_name Takeoff
extends Node
## The leaving cutscene: the crew walk to the ladder and climb in one by one, the camp props are
## collected, the ladder folds away and the hatch shuts, the engines light and the lander climbs for
## three seconds while the screen fades to black. Then a summary card.
##
## Like Intro, everything is a pure function of one clock `t` (see apply()), so skip() and tests can jump
## anywhere. The offer to leave appears when objectives_met() is true and the crew stand near the lander.

signal finished

const GATHER_RADIUS := 22.0        # every crew member must be this close to the lander to leave
const WALK_SPEED := 6.0
const CLIMB_START := [3.5, 4.9, 6.3]
const OUT_TIME := 0.7              # last metre into the doorway
const LADDER_TIME := 2.3           # ladder foot to the doorway to inside (as in the intro, reversed)
const T_PROPS := 3.0
const PROPS_TIME := 3.4
const T_LADDER := 8.8              # the ladder folds away
const T_HATCH := 10.0              # the hatch shuts
const T_IGNITE := 11.4
const T_LIFT := 12.4
const LIFT_TIME := 3.0             # the 3-second climb
const T_FADE := 14.4
const T_BLACK := 15.6
const T_END := 16.0
const GROUND_R := 60.2

var t := 0.0
var time_scale := 1.0
var paused := false                # tests freeze the clock and use seek()
var done := false
var active := false

var game: Node3D
var crew: Array[Astronaut] = []
var lander: Lander
var cam: Camera3D
var _props: Array = []

var _L := Transform3D.IDENTITY     # the lander's parked transform
var _start: Array[Vector3] = []    # where each crew member stood when we began
var _walk_time: Array[float] = []
var _layer: CanvasLayer
var _fade: ColorRect
var _hint: Label
var _card: PanelContainer
var _dust: CPUParticles3D
var _rig_cam: Camera3D


## Everything the mission asks for is done: all beacons fixed and the dark side reached.
static func objectives_met(tree: SceneTree) -> bool:
	var beacons := tree.get_nodes_in_group("beacons")
	if beacons.is_empty():
		return false
	for b in beacons:
		if not b.fixed:
			return false
	var g := tree.get_first_node_in_group("stage_goal")
	return g != null and g.finished


## True when the crew are close enough to the lander to leave together.
static func crew_gathered(tree: SceneTree, lander_node: Lander) -> bool:
	for a in tree.get_nodes_in_group("astronauts"):
		if a.global_position.distance_to(lander_node.global_position) > GATHER_RADIUS:
			return false
	return true


func start(main: Node3D) -> void:
	game = main
	process_mode = Node.PROCESS_MODE_ALWAYS
	crew = main.crew.duplicate()
	lander = main.lander
	_L = lander.global_transform
	_rig_cam = main.cam_rig.camera
	main.cam_rig.stick_look = false
	if main.hud != null:
		main.hud.visible = false
	var foot := _ground_at(Lander.ladder_foot())
	for a in crew:
		a.scripted = true
		a.script_visible = true
		a.script_speed = 0.0
		_start.append(a.global_position)
		_walk_time.append(clampf(a.global_position.distance_to(foot) / WALK_SPEED, 0.2, CLIMB_START[0] - 0.2))
	for st in main.get_tree().get_nodes_in_group("stations"):
		if st is Node3D and st.visible:
			_props.append({"node": st, "xf": st.global_transform, "scale": st.scale})
	cam = Camera3D.new()
	cam.fov = 52.0
	cam.far = 4000.0
	add_child(cam)
	cam.make_current()
	_build_overlay()
	_build_dust()
	active = true
	apply(0.0)


func _process(delta: float) -> void:
	if done or paused or not active:
		return
	var prev := t
	t += delta * time_scale
	if prev < T_HATCH and t >= T_HATCH:
		Sfx.play("hatch", self, lander.global_position + Vector3.UP, 0.0)
	if t >= T_END:
		finish()
	else:
		apply(t)


func _unhandled_input(event: InputEvent) -> void:
	if done or not active:
		return
	var skip_it := false
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		skip_it = k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_ESCAPE
	elif event is InputEventJoypadButton and event.pressed:
		var b := (event as InputEventJoypadButton).button_index
		skip_it = b == JOY_BUTTON_A or b == JOY_BUTTON_START or b == JOY_BUTTON_B
	if skip_it:
		get_viewport().set_input_as_handled()
		skip()


func seek(time: float) -> void:
	t = clampf(time, 0.0, T_END)
	apply(t)


func skip() -> void:
	finish()


# ---------------------------------------------------------------- the timeline
func apply(time: float) -> void:
	var up := _L.basis.y
	var alt := _altitude(time)
	lander.global_transform = Transform3D(_L.basis, _L.origin + up * alt)
	lander.set_cargo_progress(1.0 - clampf((time - T_PROPS) / PROPS_TIME, 0.0, 1.0))
	lander.set_ladder(1.0 - smoothstep(T_LADDER, T_LADDER + 1.2, time))
	lander.set_hatch(1.0 - smoothstep(T_HATCH, T_HATCH + 1.2, time))
	_place_props(time)
	var burn := 0.0
	if time >= T_IGNITE:
		burn = lerpf(0.3, 1.0, smoothstep(T_IGNITE, T_LIFT, time))
	lander.set_thrust(burn, time)
	_dust.global_transform = Transform3D(_L.basis, _L.origin + up * 0.3)
	_dust.emitting = time >= T_IGNITE and alt < 25.0
	for i in crew.size():
		_place_crew(i, time)
	_place_camera(time)
	_fade.color.a = smoothstep(T_FADE, T_BLACK, time)
	_hint.modulate.a = 0.7 * (1.0 - _fade.color.a)


## The crew's stations and beacons are carried to the hatch: each one lifts, arcs over and shrinks away,
## staggered one after another. A pure function of time like everything else here.
func _place_props(time: float) -> void:
	var n := _props.size()
	if n == 0:
		return
	var hatch := _L * Vector3(0.0, 1.6, 0.0)
	for i in n:
		var p: Dictionary = _props[i]
		var node: Node3D = p["node"]
		if not is_instance_valid(node):
			continue
		var start_t := T_PROPS + (PROPS_TIME - 1.2) * float(i) / maxf(1.0, float(n - 1))
		var k := clampf((time - start_t) / 1.2, 0.0, 1.0)
		var xf: Transform3D = p["xf"]
		var e := k * k * (3.0 - 2.0 * k)
		var pos := xf.origin.lerp(hatch, e) + _L.basis.y * (sin(e * PI) * 3.0)
		node.global_transform = Transform3D(xf.basis, pos)
		node.scale = (p["scale"] as Vector3) * maxf(1.0 - e, 0.001)
		node.visible = k < 1.0


## Height of the lander above its parked spot: still, a brief shudder on ignition, then a 3 s climb.
func _altitude(time: float) -> float:
	if time < T_LIFT:
		return 0.03 * sin(time * 40.0) * smoothstep(T_IGNITE, T_LIFT, time)
	var u := clampf((time - T_LIFT) / LIFT_TIME, 0.0, 1.5)
	return 0.2 + 120.0 * pow(u, 2.2)


func _ground_at(local: Vector3) -> Vector3:
	return (_L * Vector3(local.x, 0.0, local.z)).normalized() * GROUND_R


func _place_crew(i: int, time: float) -> void:
	var a := crew[i]
	var fwd := _L.basis.z
	var foot_local := Lander.ladder_foot() + Vector3(0.0, 0.12, 0.0)
	var top := Lander.ladder_top() + Vector3(0.0, 0.12, 0.0)
	a.script_speed = 0.0
	a.script_face = -fwd                              # facing the ship
	var climb: float = CLIMB_START[i]
	if time < climb:                                  # walk to the foot of the ladder, then wait
		var wt: float = _walk_time[i]
		var u := clampf(time / wt, 0.0, 1.0)
		var foot := _ground_at(Lander.ladder_foot())
		var p := (_start[i].lerp(foot, u)).normalized() * GROUND_R
		a.script_pos = p
		a.script_visible = true
		if u < 1.0:
			a.script_speed = 0.9
			var dir := foot - _start[i]
			if dir.length() > 0.01:
				a.script_face = dir
		return
	var k := time - climb
	if k < LADDER_TIME - OUT_TIME:                    # up the ladder
		a.script_pos = _L * foot_local.lerp(top, k / (LADDER_TIME - OUT_TIME))
		a.script_speed = 0.5
		a.script_visible = true
	elif k < LADDER_TIME:                             # into the doorway
		var v := (k - (LADDER_TIME - OUT_TIME)) / OUT_TIME
		a.script_pos = _L * top.lerp(Vector3(0.0, 2.57, 0.5), v)
		a.script_speed = 0.5
		a.script_visible = true
	else:                                             # inside
		a.script_pos = _L * Vector3(0.0, 2.5, 0.5)
		a.script_visible = false


func _place_camera(time: float) -> void:
	var up := _L.basis.y
	var lp := lander.global_position
	var pos: Vector3
	var look: Vector3
	var fov := 52.0
	if time < T_LADDER:                               # the crew climb in
		var u := time / T_LADDER
		pos = _L * Vector3(5.5 - 1.0 * u, 1.9, 10.0 - 1.2 * u)
		look = _L * Vector3(0.0, 1.8, 2.2)
	elif time < T_LIFT:                               # low, close, at the legs as the fire starts
		pos = _L * Vector3(9.0, 1.4, 12.0)
		look = lp + up * 1.8
		fov = 62.0
	else:                                             # from the ground, following it up
		pos = _L * Vector3(-14.0, 3.0, 24.0)
		look = lp + up * 1.5
		fov = lerpf(55.0, 38.0, clampf((time - T_LIFT) / LIFT_TIME, 0.0, 1.0))
	cam.global_transform = Transform3D(Basis.looking_at(look - pos, up), pos)
	cam.fov = fov


# ---------------------------------------------------------------- ending
## The black screen with the summary card. The lander is gone, so the world just waits behind it.
func finish() -> void:
	if done:
		return
	apply(T_END)
	StageDef.mark_finished(StageDef.current_id())
	StageDef.carry = capture_carry(game)
	lander.set_thrust(0.0, T_END)                      # the engine roar stops with the picture
	done = true
	for a in crew:
		a.script_visible = false
	_dust.emitting = false
	_fade.color.a = 1.0
	_hint.visible = false
	_build_card()
	game.get_tree().paused = true
	finished.emit()


## What goes with the crew to the next world: the ship's cargo, each bag, blueprints and research.
static func capture_carry(main: Node3D) -> Dictionary:
	var bags := {}
	for a in main.crew:
		bags[String(a.role.id)] = a.inventory.to_array()
	var unlocked: Array = []
	for k in main.world.unlocked:
		if main.world.unlocked[k]:
			unlocked.append(k)
	return {"ship": main.lander.inventory.to_array(), "bags": bags, "unlocked": unlocked,
		"research": main.world.research_points}


func summary() -> Dictionary:
	var fixed := 0
	for b in game.get_tree().get_nodes_in_group("beacons"):
		if b.fixed:
			fixed += 1
	var built := 0
	for s in game.get_tree().get_nodes_in_group("stations"):
		if s.kind != "beacon":
			built += 1
	return {"time": game.playtime, "beacons": fixed, "beacons_total": Beacon.total(), "stations": built}


func _build_card() -> void:
	var s := summary()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(center)
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(460.0, 0.0)
	center.add_child(_card)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	_card.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pad.add_child(box)
	var title := Label.new()
	title.text = "%s: mission complete" % StageDef.current_def()["name"]
	title.add_theme_font_size_override("font_size", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var stats := Label.new()
	stats.text = "Beacons repaired: %d / %d\nStations built: %d\nTime on the moon: %s" % [
		s["beacons"], s["beacons_total"], s["stations"], PauseMenu.format_time(float(s["time"]))]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 20)
	box.add_child(stats)
	var next_id := StageDef.next_id(StageDef.current_id())
	var note := Label.new()
	note.text = "Next stop: %s. %s" % [StageDef.get_def(next_id)["name"], StageDef.get_def(next_id)["tagline"]] \
		if next_id != "" else "That was the last world. The crew are going home."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.modulate = Color(1.0, 1.0, 1.0, 0.65)
	box.add_child(note)
	var again := Button.new()
	again.text = ("Fly to %s" % StageDef.get_def(next_id)["name"]) if next_id != "" else "Back to the Moon"
	again.custom_minimum_size = Vector2(0.0, 48.0)
	again.pressed.connect(_play_again.bind(next_id if next_id != "" else "moon"))
	box.add_child(again)
	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(0.0, 48.0)
	quit.pressed.connect(func() -> void: game.get_tree().quit())
	box.add_child(quit)
	again.grab_focus.call_deferred()


func _play_again(stage_id: String) -> void:
	if StageDef.next_id(StageDef.current_id()) == "":
		StageDef.reset_trip()                              # the trip is over: start fresh
	StageDef.current = stage_id
	var tree := game.get_tree()
	tree.paused = false
	tree.reload_current_scene()


# ---------------------------------------------------------------- overlay and dust
func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_hint = Label.new()
	_hint.text = "Space to skip" if not Gamepad.using_pad else "A to skip"
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_left = -160.0
	_hint.offset_top = -40.0
	_hint.offset_right = -16.0
	_hint.offset_bottom = -12.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_hint)


func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.amount = 110
	_dust.lifetime = 3.0
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 2.2
	_dust.direction = Vector3.UP
	_dust.spread = 88.0
	_dust.flatness = 0.9
	_dust.initial_velocity_min = 4.0
	_dust.initial_velocity_max = 10.0
	_dust.gravity = Vector3.ZERO
	_dust.damping_min = 1.2
	_dust.damping_max = 2.4
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 2.6
	var fade := Gradient.new()
	fade.set_color(0, Color(0.75, 0.72, 0.68, 0.0))
	fade.add_point(0.15, Color(0.75, 0.72, 0.68, 0.45))
	fade.set_color(1, Color(0.75, 0.72, 0.68, 0.0))
	_dust.color_ramp = fade
	var blob := SphereMesh.new()
	blob.radius = 0.4
	blob.height = 0.8
	blob.radial_segments = 8
	blob.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color.WHITE
	blob.material = m
	_dust.mesh = blob
	add_child(_dust)
