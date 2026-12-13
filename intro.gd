class_name Intro
extends Node
## The landing cutscene that opens a new game: fade in from black, the lander comes down on its leg
## thrusters, the fire swells near the ground, it slows and settles, the hatch opens, the stairs extend, the
## camp props pop in and the three crew walk down to the surface. Then the camera glides into the normal
## game camera and control passes to the lead.
##
## Everything is a pure function of the clock `t` (see apply()), so skipping, seeking and testing are
## trivial: skip() jumps straight to the finished state. Loading a save never plays it.

signal finished

## -1 = automatic (on in the real game; off headless and with MOONSPROUT_NO_INTRO or --no-intro), 0 = off,
## 1 = on (tests).
static var forced := -1

const FADE_IN := 1.5
const START_ALT := 60.0            # metres above the landing spot at t = 0
const T_NAME_IN := 1.8             # the planet's name fades in ...
const T_NAME_OUT := 6.8            # ... and out again before touchdown
const T_LAND := 9.5                # touchdown
const T_HATCH := 11.0              # hatch opens over 1.2 s
const T_LADDER := 12.0             # ladder extends over 1.2 s
const T_PROPS := 12.0              # props pop in over PROPS_TIME
const PROPS_TIME := 3.4
const CREW_START := [13.2, 14.8, 16.4]
const OUT_TIME := 0.7              # walking out of the doorway
const LADDER_TIME := 2.3           # doorway + ladder
const WALK_TIME := 1.8             # foot of the ladder to the standing spot
const T_BLEND := 20.5              # camera starts gliding to the game camera
const T_END := 21.7
const GROUND_R := 60.2             # radius at which a body stands on the moon
## Where the crew stand when the cutscene ends, in lander space (+Z is the hatch side).
const STAND := [Vector3(0.0, 0.0, 5.4), Vector3(-1.7, 0.0, 4.5), Vector3(1.7, 0.0, 4.5)]

var time_scale := 1.0
var paused := false                # tests and screenshots freeze the clock with this and use seek()
var t := 0.0
var done := false

var game: Node3D
var crew: Array[Astronaut] = []
var lander: Lander
var cam: Camera3D

var _L := Transform3D.IDENTITY     # the lander's final (parked) transform
var _layer: CanvasLayer
var _fade: ColorRect
var _title: Label
var _tag: Label
var _hint: Label
var _dust: CPUParticles3D
var _rig_cam: Camera3D


static func should_play() -> bool:
	if forced == 0:
		return false
	if forced == 1:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	if OS.get_environment("MOONSPROUT_NO_INTRO") != "":
		return false
	return not OS.get_cmdline_user_args().has("--no-intro")


func start(main: Node3D) -> void:
	game = main
	crew = main.crew.duplicate()
	lander = main.lander
	_L = lander.global_transform
	_rig_cam = main.cam_rig.camera
	main.cam_rig.stick_look = false
	if main.hud != null:
		main.hud.visible = false
	for a in crew:
		a.scripted = true
		a.script_visible = false
		a.script_pos = _L * Lander.ladder_top()
		a.script_face = _L.basis.z
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	add_child(cam)
	cam.make_current()
	_build_overlay()
	_build_dust()
	apply(0.0)


func _process(delta: float) -> void:
	if done or paused:
		return
	var prev := t
	t += delta * time_scale
	if prev < T_LAND and t >= T_LAND:
		Sfx.play("land_thud", self, lander.global_position, 4.0, 1.0, 0.0)
	if prev < T_HATCH and t >= T_HATCH:
		Sfx.play("hatch", self, lander.global_position + Vector3.UP, 0.0)
	if t >= T_END:
		finish()
	else:
		apply(t)


func _unhandled_input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			skip()
	elif event is InputEventJoypadButton and event.pressed:
		var b := (event as InputEventJoypadButton).button_index
		if b == JOY_BUTTON_A or b == JOY_BUTTON_START or b == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			skip()


## Jump the clock to `time` (and show that moment).
func seek(time: float) -> void:
	t = clampf(time, 0.0, T_END)
	apply(t)


func skip() -> void:
	finish()


# ---------------------------------------------------------------- the timeline
## Put everything where it is at `time` seconds.
func apply(time: float) -> void:
	var up := _L.basis.y
	# --- lander: eased descent, a small rebound on touchdown
	var alt := 0.0
	var burn := 0.0
	if time < T_LAND:
		alt = START_ALT * pow(1.0 - time / T_LAND, 2.2)
		burn = 0.30 + 0.70 * smoothstep(30.0, 4.0, alt)       # a low burn, swelling near the ground
	else:
		var s := clampf(time - T_LAND, 0.0, 1.0)
		alt = 0.09 * sin(PI * s) * (1.0 - s)
		burn = clampf(1.0 - (time - T_LAND) / 0.5, 0.0, 1.0)   # engines cut just after touchdown
	lander.global_transform = Transform3D(_L.basis, _L.origin + up * alt)
	lander.set_thrust(burn, time)
	lander.set_hatch(smoothstep(T_HATCH, T_HATCH + 1.2, time))
	lander.set_ladder(smoothstep(T_LADDER, T_LADDER + 1.2, time))
	lander.set_cargo_progress(clampf((time - T_PROPS) / PROPS_TIME, 0.0, 1.0))
	# --- dust blown off the ground by the final burn
	_dust.global_transform = Transform3D(_L.basis, _L.origin + up * 0.3)
	_dust.emitting = alt < 14.0 and time < T_LAND + 0.9
	# --- crew
	for i in crew.size():
		_place_crew(i, time)
	# --- camera, fade, captions
	_place_camera(time, alt)
	_fade.color.a = 1.0 - smoothstep(0.0, FADE_IN, time)
	# the planet's name, big in the middle of the screen while the lander comes down
	var name_a := smoothstep(T_NAME_IN, T_NAME_IN + 1.4, time) * (1.0 - smoothstep(T_NAME_OUT, T_NAME_OUT + 1.8, time))
	_title.modulate.a = name_a
	_tag.modulate.a = name_a * 0.85
	_hint.modulate.a = 0.7 * (1.0 - smoothstep(T_BLEND, T_END, time))


func _ground(local: Vector3) -> Vector3:
	return (_L * Vector3(local.x, 0.0, local.z)).normalized() * GROUND_R


func _place_crew(i: int, time: float) -> void:
	var a := crew[i]
	var k := time - float(CREW_START[i])
	var fwd := _L.basis.z
	a.script_speed = 0.0
	a.script_face = fwd
	if k < 0.0:
		a.script_visible = false
		a.script_pos = _L * Vector3(0.0, 2.5, 0.5)
		return
	a.script_visible = true
	var top := Lander.ladder_top() + Vector3(0.0, 0.12, 0.0)
	var foot := Lander.ladder_foot() + Vector3(0.0, 0.12, 0.0)
	if k < OUT_TIME:                                   # out of the dark doorway
		a.script_pos = _L * Vector3(0.0, 2.57, 0.5).lerp(top, k / OUT_TIME)
		a.script_speed = 0.5
	elif k < LADDER_TIME:                              # down the ladder
		a.script_pos = _L * top.lerp(foot, (k - OUT_TIME) / (LADDER_TIME - OUT_TIME))
		a.script_speed = 0.5
	else:                                              # across the ground to the standing spot
		var spot: Vector3 = STAND[i]
		var mid := Vector3(0.0, 0.0, 4.0)
		var start := Vector3(0.0, 0.0, foot.z)
		var l1 := start.distance_to(mid)
		var l2 := mid.distance_to(spot)
		var w := clampf((k - LADDER_TIME) / WALK_TIME, 0.0, 1.0) * (l1 + l2)
		var from := start
		var to := mid
		var d := w
		if w > l1:
			from = mid
			to = spot
			d = w - l1
		var seg := from.distance_to(to)
		var p := to if seg < 0.001 else from.lerp(to, clampf(d / seg, 0.0, 1.0))
		a.script_pos = _ground(p)
		if w < l1 + l2 - 0.001:
			a.script_speed = 0.9
			var dir := _L.basis * (to - from)
			if dir.length() > 0.001:
				a.script_face = dir


func _place_camera(time: float, alt: float) -> void:
	var up := _L.basis.y
	var lp := lander.global_position
	var shot := _shot(time, lp, up, alt)
	var xf: Transform3D = shot["xf"]
	var fov: float = shot["fov"]
	if time > T_BLEND:                                 # glide into the game camera
		var u := smoothstep(T_BLEND, T_END, time)
		if game.cam_rig != null:                       # have the game camera ready, behind the lead
			game.cam_rig.restore(_L.basis.z, -0.25)
		var rig_xf := _rig_cam.global_transform
		xf = xf.interpolate_with(rig_xf, u)
		fov = lerpf(fov, _rig_cam.fov, u)
	cam.global_transform = xf
	cam.fov = fov


## The camera shot for `time`: {xf, fov}. Hard cuts between shots.
func _shot(time: float, lp: Vector3, up: Vector3, _alt: float) -> Dictionary:
	var pos: Vector3
	var look: Vector3
	var fov := 55.0
	if time < T_LAND - 3.5:                            # A: from the ground, watching it come down
		var u := time / (T_LAND - 3.5)
		pos = _L * Vector3(-26.0 + 8.0 * u, 5.0, 32.0 - 4.0 * u)
		look = lp + up * 2.0
	elif time < T_LAND + 1.0:                          # B: low and close, at the flames and the legs
		pos = _L * Vector3(9.0, 1.4, 12.0)
		look = lp + up * 1.8
		fov = 62.0
	elif time < CREW_START[0]:                         # C: wide, the hatch and ladder open
		var u := clampf((time - (T_LAND + 1.0)) / (CREW_START[0] - T_LAND - 1.0), 0.0, 1.0)
		pos = _L * Vector3(-6.5, 2.0, 12.5 - 1.5 * u)
		look = _L * Vector3(0.0, 2.2, 1.8)
	else:                                              # D: the crew come toward the camera
		var u := clampf((time - CREW_START[0]) / (T_BLEND - CREW_START[0]), 0.0, 1.0)
		pos = _L * Vector3(5.5 - 1.0 * u, 1.9, 10.0 - 1.2 * u)
		look = _L * Vector3(0.0, 1.5, 3.4)
		fov = 52.0
	return {"xf": Transform3D(Basis.looking_at(look - pos, up), pos), "fov": fov}


# ---------------------------------------------------------------- ending
func finish() -> void:
	if done:
		return
	done = true
	lander.global_transform = _L
	lander.set_thrust(0.0, t)
	lander.set_hatch(1.0)                  # the crew left it open
	lander.set_ladder(1.0)
	lander.set_cargo_progress(1.0)
	var fwd := _L.basis.z
	for i in crew.size():
		var a := crew[i]
		a.scripted = false
		a.script_visible = true
		a.teleport_to(_ground(STAND[i]), fwd)
		a.model.visible = true
	_dust.emitting = false
	if game.cam_rig != null:
		_rig_cam.make_current()
		game.cam_rig.restore(fwd, -0.25)
		game.cam_rig.stick_look = true
	if game.hud != null:
		game.hud.visible = true
	_layer.queue_free()
	cam.queue_free()
	game.playtime = 0.0
	set_process(false)
	finished.emit()


# ---------------------------------------------------------------- overlay and dust
func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_title = Label.new()
	_title.text = StageDef.current_def()["name"]
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", _unscaled(140))
	_title.add_theme_constant_override("outline_size", _unscaled(10))
	_title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_title)
	_tag = Label.new()
	_tag.text = StageDef.current_def()["tagline"]
	_tag.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tag.offset_top = 130.0 / maxf(get_tree().root.content_scale_factor, 0.01)                      # just under the name
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag.add_theme_font_size_override("font_size", _unscaled(28))
	_tag.add_theme_constant_override("outline_size", _unscaled(6))
	_tag.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_tag)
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
	_dust.amount = 90
	_dust.lifetime = 3.0
	_dust.explosiveness = 0.0
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 2.2
	_dust.direction = Vector3.UP
	_dust.spread = 88.0
	_dust.flatness = 0.9
	_dust.initial_velocity_min = 3.0
	_dust.initial_velocity_max = 8.0
	_dust.gravity = Vector3.ZERO
	_dust.damping_min = 1.2
	_dust.damping_max = 2.4
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 2.4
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


## The landing title is sized in real screen pixels, so the interface scale setting never changes how it looks.
func _unscaled(px: int) -> int:
	return maxi(1, roundi(float(px) / maxf(get_tree().root.content_scale_factor, 0.01)))
