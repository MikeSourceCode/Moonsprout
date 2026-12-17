class_name SelfieMode
extends Node
## Photo mode. It is always a selfie: the crew squeeze together, face a camera held out in front of them and
## strike a pose, 3-2-1, shutter, and the picture is saved to user://photos/. (P, or hold Back and press X.)
##   Space / Enter / A   take the picture (3-2-1)        Tab / RB   new poses        Esc / B / P   back to the game
## Poses (one each, never the same twice in a shot): hand heart, blow a kiss, double peace with one leg up,
## star, victory cheer, superhero. Add more to POSES: a pose is just angles for the arms, legs and torso.

const POSES := {
	"heart": {   # both arms up, hands meeting over the head, a heart floating there
		"arm_l": Vector2(3.0, 0.5), "arm_r": Vector2(3.0, -0.5),
		"leg_l": Vector3.ZERO, "leg_r": Vector3.ZERO, "lean": Vector3(0.0, 0.0, 0.0), "prop": "heart_over",
	},
	"kiss": {    # one hand to the lips, a heart flying to the camera, a cheeky head tilt, a hand on the hip
		"arm_l": Vector2(0.35, -0.8), "arm_r": Vector2(2.55, -0.35),
		"leg_l": Vector3.ZERO, "leg_r": Vector3(0.1, -0.3, 0.12), "lean": Vector3(0.0, 0.0, 0.18), "prop": "heart_fly",
	},
	"peace_leg": {   # double peace sign and one foot kicked up behind
		"arm_l": Vector2(2.75, -0.55), "arm_r": Vector2(2.75, 0.55),
		"leg_l": Vector3.ZERO, "leg_r": Vector3(-0.3, -2.0, 0.0), "lean": Vector3(-0.08, 0.0, 0.1), "prop": "peace",
	},
	"star": {
		"arm_l": Vector2(0.0, -1.45), "arm_r": Vector2(0.0, 1.45),
		"leg_l": Vector3(0.0, 0.0, -0.4), "leg_r": Vector3(0.0, 0.0, 0.4), "lean": Vector3.ZERO, "prop": "sparkle",
	},
	"cheer": {   # one fist in the air, one hand on the hip, a little hop
		"arm_l": Vector2(0.3, -0.8), "arm_r": Vector2(3.1, 0.15),
		"leg_l": Vector3(0.15, -0.35, 0.0), "leg_r": Vector3(-0.2, -0.5, 0.0), "lean": Vector3(0.0, 0.0, -0.1), "prop": "sparkle", "hop": 0.16,
	},
	"hero": {    # fist forward, flying
		"arm_l": Vector2(0.2, -0.3), "arm_r": Vector2(2.9, 0.1),
		"leg_l": Vector3(0.25, -0.2, 0.0), "leg_r": Vector3(-0.35, -1.0, 0.0), "lean": Vector3(-0.2, 0.0, 0.0), "prop": "none",
	},
}
const SPREAD := 0.95
const CAMERA_DISTANCE := 2.7
const COUNTDOWN := 3.0

var active := false
var assigned: Dictionary = {}          # role id -> pose name (for tests)
var last_photo := ""                   # path of the last picture saved
var photos_taken := 0
var counting := 0.0                    # seconds of countdown left, 0 when not counting

var main_node: Node
var _cam: Camera3D
var _prev_cam: Camera3D
var _layer: CanvasLayer
var _count_l: Label
var _hint_l: Label
var _flash: ColorRect
var _props: Array[Node3D] = []
var _owned: Dictionary = {}            # role id -> that character's prop nodes
var _flyer: Node3D
var _fly_t := 0.0
var _hud_hidden: Array = []
var _lead: Astronaut
var _t := 0.0
var _busy := false


func _ready() -> void:
	name = "SelfieMode"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Start the selfie with the whole crew around `lead`.
func begin(lead: Astronaut) -> void:
	if active or lead == null:
		return
	active = true
	_lead = lead
	_t = 0.0
	var up := lead.get_up()
	var face := SphereWalker.tangent(lead.heading, up)
	var side := up.cross(face).normalized()          # to the lead's left when facing `face`
	var centre := lead.global_position
	var cam_pos := centre + face * CAMERA_DISTANCE + up * 1.65
	# the crew turn to face the camera and stand shoulder to shoulder
	var crew: Array = [lead]
	for a in lead.get_tree().get_nodes_in_group("astronauts"):
		if a != lead:
			crew.append(a)
	var offsets := [Vector3.ZERO, side * -SPREAD - face * 0.35, side * SPREAD - face * 0.35]
	var i := 0
	for a: Astronaut in crew:
		var o: Vector3 = offsets[mini(i, 2)]
		var p := ((centre + o).normalized() * 60.2) if i > 0 else a.global_position
		a.teleport_to(p, (cam_pos - p))
		a.script_pos = p
		a.script_face = cam_pos - p
		a.scripted = true
		a.script_visible = true
		a.model.selfie_on = true
		i += 1
	# our camera
	_prev_cam = lead.get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 78.0
	lead.get_parent().add_child(_cam)
	_cam.global_position = cam_pos
	_cam.look_at(centre + up * 0.95 + face * -0.1, up)
	_cam.rotate_object_local(Vector3.BACK, 0.07)               # a slightly tilted phone
	_cam.make_current()
	_hide_hud()
	_build_ui()
	shuffle()


func end() -> void:
	if not active:
		return
	active = false
	counting = 0.0
	_clear_props()
	for a in get_tree().get_nodes_in_group("astronauts"):
		a.scripted = false
		a.model.selfie_on = false
		a.model.set_peace(false)
	if _cam != null:
		_cam.queue_free()
		_cam = null
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	for h in _hud_hidden:
		if is_instance_valid(h):
			h.visible = true
	_hud_hidden.clear()
	if _layer != null:
		_layer.queue_free()
		_layer = null


func _hide_hud() -> void:
	_hud_hidden.clear()
	for h in get_tree().get_nodes_in_group("hud"):
		if "visible" in h and h.visible:
			h.visible = false
			_hud_hidden.append(h)


## Hand out new poses: everybody different.
func shuffle() -> void:
	_clear_props()
	var names := POSES.keys()
	names.shuffle()
	var i := 0
	assigned = {}
	for a in get_tree().get_nodes_in_group("astronauts"):
		# the lead always gets one of the three famous ones
		var pose_name: String = names[i % names.size()]
		if a == _lead and not ["heart", "kiss", "peace_leg"].has(pose_name):
			pose_name = ["heart", "kiss", "peace_leg"].pick_random()
			names[names.find(pose_name)] = names[i % names.size()]
		set_pose(a, pose_name)
		i += 1
	Sfx.play_ui("pickup", self, -6.0)


func set_pose(a: Astronaut, pose_name: String) -> void:
	var d: Dictionary = POSES[pose_name]
	var m := a.model
	m.selfie_arm_l = d["arm_l"]
	m.selfie_arm_r = d["arm_r"]
	m.selfie_leg_l = d["leg_l"]
	m.selfie_leg_r = d["leg_r"]
	m.selfie_lean = d["lean"]
	m.selfie_hop = float(d.get("hop", 0.0))
	m.set_peace(str(d["prop"]) == "peace")
	assigned[a.role.id] = pose_name
	for old in _owned.get(a.role.id, []):
		if is_instance_valid(old):
			old.queue_free()
			_props.erase(old)
			if old == _flyer:
				_flyer = null
	_owned[a.role.id] = []
	var before := _props.size()
	var up := a.get_up()
	match str(d["prop"]):
		"heart_over":
			_props.append(_heart(a.global_position + up * 2.3, up, Color(1.0, 0.3, 0.5), 0.27))
		"heart_fly":
			_flyer = _heart(a.global_position + up * 1.5, up, Color(1.0, 0.35, 0.55), 0.18)
			_props.append(_flyer)
			_fly_t = 0.0
		"sparkle":
			for k in 4:
				_props.append(_star(a.global_position + up * (1.2 + 0.5 * k) + up.cross(Vector3.RIGHT).normalized() * (0.5 if k % 2 == 0 else -0.5), Color(1.0, 0.95, 0.5)))
	_owned[a.role.id] = _props.slice(before)


func _clear_props() -> void:
	for p in _props:
		if is_instance_valid(p):
			p.queue_free()
	_props.clear()
	_owned.clear()
	_flyer = null


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.4
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## A toy heart: a tilted block plus two round lobes, always facing the camera.
func _heart(at: Vector3, up: Vector3, c: Color, size: float) -> Node3D:
	var root := Node3D.new()
	get_parent().add_child(root)
	root.global_position = at
	var m := _mat(c)
	var block := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 0.35) * size
	bm.material = m
	block.mesh = bm
	block.rotation.z = PI / 4.0
	root.add_child(block)
	for sgn in [-1.0, 1.0]:
		var lobe := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = size * 0.5
		cm.bottom_radius = size * 0.5
		cm.height = size * 0.35
		cm.material = m
		lobe.mesh = cm
		lobe.rotation.x = PI / 2.0
		lobe.position = Vector3(sgn * size * 0.354, size * 0.354, 0.0)
		root.add_child(lobe)
	root.set_meta("base", at)
	root.set_meta("size", size)
	return root


func _star(at: Vector3, c: Color) -> Node3D:
	var root := Node3D.new()
	get_parent().add_child(root)
	root.global_position = at
	var m := _mat(c)
	for rz in [0.0, PI / 4.0]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.2, 0.04, 0.04)
		bm.material = m
		b.mesh = bm
		b.rotation.z = rz
		root.add_child(b)
		var b2 := MeshInstance3D.new()
		b2.mesh = bm
		b2.rotation.z = rz + PI / 2.0
		root.add_child(b2)
	root.set_meta("base", at)
	return root


# ---------------------------------------------------------------- ui
func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 60
	add_child(_layer)
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(1, 1, 1, 0.85)
	sb.set_border_width_all(10)
	sb.set_corner_radius_all(36)
	frame.add_theme_stylebox_override("panel", sb)
	_layer.add_child(frame)
	var title := Label.new()
	title.text = "SELFIE TIME!"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.position.y = 24.0
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	title.add_theme_constant_override("outline_size", 8)
	_layer.add_child(title)
	_count_l = Label.new()
	_count_l.set_anchors_preset(Control.PRESET_CENTER)
	_count_l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_count_l.grow_vertical = Control.GROW_DIRECTION_BOTH
	_count_l.add_theme_font_size_override("font_size", 140)
	_count_l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
	_count_l.add_theme_color_override("font_outline_color", Color(0.1, 0.0, 0.2))
	_count_l.add_theme_constant_override("outline_size", 14)
	_layer.add_child(_count_l)
	_hint_l = Label.new()
	_hint_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_l.position.y = -26.0
	_hint_l.add_theme_font_size_override("font_size", 22)
	_hint_l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hint_l.add_theme_constant_override("outline_size", 6)
	_layer.add_child(_hint_l)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash)
	_update_hint()


func _update_hint() -> void:
	if _hint_l == null:
		return
	if Gamepad.using_pad:
		_hint_l.text = "A  take the picture      RB  new poses      B  back"
	else:
		_hint_l.text = "Space  take the picture      Tab  new poses      Esc  back"


# ---------------------------------------------------------------- running
func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion or event is InputEventJoypadMotion:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("photo_mode") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		end()
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		snap()
	elif event.is_action_pressed("switch_character") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if counting <= 0.0:
			shuffle()
	else:
		get_viewport().set_input_as_handled()      # nothing else reaches the game while posing


## Start the 3-2-1 (does nothing if one is running).
func snap() -> void:
	if not active or counting > 0.0 or _busy:
		return
	counting = COUNTDOWN


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_update_hint()
	# floating things bob, the flying heart flies to the camera and starts over
	for p in _props:
		if not is_instance_valid(p):
			continue
		if _cam != null and p.has_meta("size"):
			p.look_at(_cam.global_position, p.global_position.normalized())
			p.rotate_object_local(Vector3.UP, PI)
		elif _cam != null:
			p.look_at(_cam.global_position, p.global_position.normalized())
			p.rotate_object_local(Vector3.UP, PI)
		var base: Vector3 = p.get_meta("base")
		if p == _flyer:
			continue
		p.global_position = base + base.normalized() * (0.06 * sin(_t * 3.0 + base.x))
	if _flyer != null and is_instance_valid(_flyer) and _cam != null:
		_fly_t = fposmod(_fly_t + delta * 0.7, 1.0)
		var from: Vector3 = _flyer.get_meta("base")
		var to: Vector3 = _cam.global_position - _cam.global_transform.basis.z * 0.7 + _cam.global_transform.basis.y * 0.1
		_flyer.global_position = from.lerp(to, _fly_t)
		_flyer.scale = Vector3.ONE * (1.0 + 0.9 * _fly_t)
	if _flash != null:
		_flash.color.a = move_toward(_flash.color.a, 0.0, delta * 2.5)
	if counting > 0.0:
		counting -= delta
		if counting > 0.0:
			_count_l.text = str(int(ceil(counting)))
		else:
			counting = 0.0
			_count_l.text = ""
			_capture()
	elif _count_l != null:
		_count_l.text = ""


func _capture() -> void:
	_busy = true
	# for the picture itself: no words, no frame, and the prop that flies at the camera stays where it is
	_layer.visible = false
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
	_layer.visible = true
	Sfx.play_ui("shutter", self)
	_flash.color.a = 1.0
	if img != null and not img.is_empty():
		DirAccess.make_dir_recursive_absolute("user://photos")
		var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
		var path := "user://photos/moonsprout_%s_%d.png" % [stamp, photos_taken + 1]
		if img.save_png(path) == OK:
			last_photo = path
	photos_taken += 1
	get_tree().call_group("hud", "show_toast", "Saved to your photos folder!")
	_busy = false
