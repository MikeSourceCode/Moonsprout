class_name GameHud
extends CanvasLayer
## On-screen buttons (right side), camera toggle, crew card, lander prompt and inventory screens.
## The buttons press the same input actions as the keyboard, so there is one code path.

signal takeoff_requested
signal switch_requested

var camera_rig: CameraRig
var lander: Lander
var player: Astronaut                 # the current lead (set by set_lead)

var _cam_button: Button
var _jump_bar: ProgressBar
var _air_bar: ProgressBar
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _minimap: Minimap
var _stud_label: Label
var _hearts: HeartBar
var _bar_shown := 0.0
var _skill_button: Button
var _crew_label: Label
var _switch_b: Button
var _bag_b: Button
var _controls_label: Label
var _hints_pad := false      # which hint set the buttons currently show
var _mission_label: Label
var _mission_clock := 0.0
var _portrait: TextureRect
var _prompt: Button
var _takeoff_btn: Button
var _near: Node3D
var inventory_panel: InventoryPanel
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
	layer = 10
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS          # the cargo panel pauses the world; the HUD must keep working
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Right-centre button stack. Anchored to the right edge, growing leftwards.
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	box.offset_left = -24.0
	box.offset_right = -24.0
	box.offset_top = 0.0
	box.offset_bottom = 0.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(box)

	var switch_b := Button.new()
	_switch_b = switch_b
	Gamepad.set_hint(switch_b, "switch_character", "SWITCH", true)
	switch_b.focus_mode = Control.FOCUS_NONE
	switch_b.custom_minimum_size = Vector2(170.0, 56.0)
	switch_b.add_theme_font_size_override("font_size", 20)
	switch_b.pressed.connect(func() -> void: switch_requested.emit())
	box.add_child(switch_b)

	_skill_button = _make_action_button("SKILL", &"skill", 64.0, 24)
	box.add_child(_skill_button)
	box.add_child(_make_action_button("JUMP", &"jump"))
	box.add_child(_make_action_button("DUCK", &"duck"))
	var bag_b := Button.new()
	_bag_b = bag_b
	Gamepad.set_hint(bag_b, "inventory", "BAG", true)
	bag_b.focus_mode = Control.FOCUS_NONE
	bag_b.custom_minimum_size = Vector2(170.0, 44.0)
	bag_b.add_theme_font_size_override("font_size", 20)
	bag_b.pressed.connect(_toggle_bag)
	box.add_child(bag_b)

	# Radar, top right: base, crew, drones, beacons and the goal.
	_minimap = Minimap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -(Minimap.RADIUS * 2.0 + 8.0 + 16.0)
	_minimap.offset_right = -16.0
	_minimap.offset_top = 10.0
	_minimap.offset_bottom = 10.0 + Minimap.RADIUS * 2.0 + 8.0
	_minimap.camera_rig = camera_rig
	root.add_child(_minimap)

	# Stud wallet, left of the radar: a gold coin and the count.
	var stud_box := HBoxContainer.new()
	stud_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stud_box.offset_left = -(Minimap.RADIUS * 2.0 + 8.0 + 16.0) - 150.0
	stud_box.offset_right = -(Minimap.RADIUS * 2.0 + 8.0 + 24.0)
	stud_box.offset_top = 14.0
	stud_box.offset_bottom = 48.0
	stud_box.alignment = BoxContainer.ALIGNMENT_END
	stud_box.add_theme_constant_override("separation", 8)
	stud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stud_box)
	_stud_label = Label.new()
	_stud_label.add_theme_font_size_override("font_size", 26)
	_stud_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	_stud_label.add_theme_color_override("font_outline_color", Color(0.15, 0.1, 0.0))
	_stud_label.add_theme_constant_override("outline_size", 6)
	stud_box.add_child(_stud_label)
	var coin := Panel.new()
	coin.custom_minimum_size = Vector2(28.0, 28.0)
	var coin_style := StyleBoxFlat.new()
	coin_style.bg_color = Color(1.0, 0.78, 0.12)
	coin_style.set_corner_radius_all(14)
	coin_style.set_border_width_all(3)
	coin_style.border_color = Color(0.7, 0.45, 0.05)
	coin.add_theme_stylebox_override("panel", coin_style)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stud_box.add_child(coin)
	Profile.ensure()

	# Camera toggle, top left.
	_cam_button = Button.new()
	_cam_button.text = "Camera: Over-the-shoulder"
	_cam_button.focus_mode = Control.FOCUS_NONE
	_cam_button.custom_minimum_size = Vector2(280.0, 48.0)
	_cam_button.position = Vector2(16.0, 16.0)
	root.add_child(_cam_button)
	if camera_rig != null:
		_cam_button.pressed.connect(camera_rig.toggle_mode)
		camera_rig.mode_changed.connect(_on_mode_changed)

	# Jump boost bar under the camera button: fills while the jump boost is active.
	_jump_bar = ProgressBar.new()
	_jump_bar.min_value = 0.0
	_jump_bar.max_value = 1.0
	_jump_bar.value = 0.0
	_jump_bar.show_percentage = false
	_jump_bar.custom_minimum_size = Vector2(280.0, 14.0)
	_jump_bar.position = Vector2(16.0, 72.0)
	_jump_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_jump_bar)

	# Jetpack air: a bar next to the portrait that drains while the jetpack is puffing.
	_air_bar = ProgressBar.new()
	_air_bar.min_value = 0.0
	_air_bar.max_value = 1.0
	_air_bar.value = 1.0
	_air_bar.show_percentage = false
	_air_bar.custom_minimum_size = Vector2(120.0, 14.0)
	_air_bar.size = Vector2(120.0, 14.0)
	_air_bar.position = Vector2(160.0, 100.0)
	_air_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.55, 0.85, 1.0)
	fill.set_corner_radius_all(5)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.14, 0.2, 0.75)
	back.set_corner_radius_all(5)
	_air_bar.add_theme_stylebox_override("fill", fill)
	_air_bar.add_theme_stylebox_override("background", back)
	root.add_child(_air_bar)
	# The boss health bar, top centre, only while a boss stands.
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss_box.position.y = 92.0
	_boss_box.custom_minimum_size = Vector2(420.0, 0.0)
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	var boss_l := Label.new()
	boss_l.text = "MOON STOMPER"
	boss_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_l.add_theme_font_size_override("font_size", 22)
	boss_l.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
	boss_l.add_theme_color_override("font_outline_color", Color(0.2, 0.0, 0.0))
	boss_l.add_theme_constant_override("outline_size", 6)
	_boss_box.add_child(boss_l)
	_boss_bar = ProgressBar.new()
	_boss_bar.max_value = WalkerBoss.MAX_HP
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(420.0, 18.0)
	var bfill := StyleBoxFlat.new()
	bfill.bg_color = Color(0.95, 0.3, 0.25)
	bfill.set_corner_radius_all(6)
	var bback := StyleBoxFlat.new()
	bback.bg_color = Color(0.15, 0.05, 0.05, 0.8)
	bback.set_corner_radius_all(6)
	_boss_bar.add_theme_stylebox_override("fill", bfill)
	_boss_bar.add_theme_stylebox_override("background", bback)
	_boss_box.add_child(_boss_bar)
	root.add_child(_boss_box)
	var air_l := Label.new()
	air_l.text = "AIR"
	air_l.add_theme_font_size_override("font_size", 16)
	air_l.position = Vector2(118.0, 94.0)
	air_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(air_l)

	# Hearts of the lead, under the jump bar.
	_hearts = HeartBar.new()
	_hearts.position = Vector2(16.0, 94.0)
	_hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hearts)

	# Portrait of the lead, under the hearts.
	_portrait = TextureRect.new()
	_portrait.position = Vector2(16.0, 126.0)
	_portrait.custom_minimum_size = Vector2(76.0, 76.0)
	_portrait.size = Vector2(76.0, 76.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_portrait)

	# Crew card, top centre: who leads and what they can do.
	_crew_label = Label.new()
	_crew_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_crew_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_crew_label.offset_top = 16.0
	_crew_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crew_label.add_theme_font_size_override("font_size", 22)
	_crew_label.add_theme_constant_override("outline_size", 6)
	_crew_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_crew_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crew_label)

	# Mission tracker, top left under the hearts: the beacons and the gate.
	_mission_label = Label.new()
	_mission_label.position = Vector2(16.0, 134.0)
	_mission_label.add_theme_font_size_override("font_size", 20)
	_mission_label.add_theme_constant_override("outline_size", 5)
	_mission_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_mission_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mission_label)

	# Lander prompt, bottom centre. Also a button, so touch screens can use it.
	_prompt = Button.new()
	Gamepad.set_hint(_prompt, "interact", "Open lander cargo bay")
	_prompt.focus_mode = Control.FOCUS_NONE
	_prompt.custom_minimum_size = Vector2(320.0, 52.0)
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.offset_top = -90.0
	_prompt.offset_bottom = -90.0
	_prompt.visible = false
	_prompt.pressed.connect(_interact)
	root.add_child(_prompt)

	# Offered once the mission is done and the crew are at the lander.
	_takeoff_btn = Button.new()
	_takeoff_btn.focus_mode = Control.FOCUS_NONE
	_takeoff_btn.custom_minimum_size = Vector2(420.0, 56.0)
	_takeoff_btn.add_theme_font_size_override("font_size", 22)
	_takeoff_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_takeoff_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_takeoff_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_takeoff_btn.offset_top = -160.0
	_takeoff_btn.offset_bottom = -160.0
	_takeoff_btn.visible = false
	_takeoff_btn.pressed.connect(func() -> void: takeoff_requested.emit())
	root.add_child(_takeoff_btn)

	# Controls label, bottom left.
	var label := Label.new()
	_controls_label = label
	label.text = Gamepad.controls_text()
	label.anchor_left = 0.0
	label.anchor_right = 0.0
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_left = 16.0
	label.offset_top = -16.0
	label.offset_bottom = -16.0
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(label)

	# Short message (saved, loaded, errors), fades out by itself.
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.offset_top = -160.0
	_toast.offset_bottom = -160.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 24)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	var toast_layer := CanvasLayer.new()          # above the pause menu (layer 20), so it is never dimmed
	toast_layer.layer = 30
	add_child(toast_layer)
	toast_layer.add_child(_toast)

	inventory_panel = InventoryPanel.new()
	inventory_panel.closed.connect(func() -> void: get_tree().paused = false)
	root.add_child(inventory_panel)
	if player != null:
		set_lead(player)


## True while the cargo panel is open (it owns the Esc key then).
func is_open() -> bool:
	return inventory_panel != null and inventory_panel.visible


func show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # also fades while the world is paused
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


## Tell the HUD who leads now: updates the crew card and the skill button label.
func set_lead(astronaut: Astronaut) -> void:
	player = astronaut
	if _crew_label == null or astronaut == null:
		return
	var who: String = astronaut.role.person
	_crew_label.text = "%s\n%s" % [("%s (%s)" % [who, astronaut.role.title]) if who != "" else "Leading: " + astronaut.role.title, astronaut.role.tagline]
	if _portrait != null:
		var path: String = astronaut.role.face_path if Astronaut.USE_CHARACTER_ART else ""
		_portrait.texture = load(path) if path != "" and ResourceLoader.exists(path) else null
		_portrait.visible = _portrait.texture != null
	_crew_label.add_theme_color_override("font_color", astronaut.role.accent.lightened(0.35))
	Gamepad.set_hint(_skill_button, "skill", astronaut.role.tool_name, true)


## Re-word every key hint when the player picks up the other kind of device.
func _refresh_hints() -> void:
	_hints_pad = Gamepad.using_pad
	if _switch_b != null:
		Gamepad.set_hint(_switch_b, "switch_character", "SWITCH", true)
		Gamepad.set_hint(_bag_b, "inventory", "BAG", true)
		_controls_label.text = Gamepad.controls_text()
	if player != null and _skill_button != null:
		Gamepad.set_hint(_skill_button, "skill", player.role.tool_name, true)


func _process(delta: float) -> void:
	if _hints_pad != Gamepad.using_pad:
		_refresh_hints()
	if player == null or _jump_bar == null:
		return
	var target := player.jump_hold_ratio
	# Rises instantly, falls back smoothly so even a short tap stays readable.
	_bar_shown = target if target > _bar_shown else lerpf(_bar_shown, target, 1.0 - exp(-8.0 * delta))
	_jump_bar.value = _bar_shown
	_hearts.health = player.health
	_minimap.player = player
	_stud_label.text = str(Profile.studs)
	Profile.tick(delta)
	var boss := get_tree().get_first_node_in_group("boss")
	_boss_box.visible = boss != null and not boss.dead and boss.hp < WalkerBoss.MAX_HP + 1.0 and boss.altitude <= 0.0
	if _boss_box.visible:
		_boss_bar.value = boss.hp
	_air_bar.value = player.jet_fuel
	_air_bar.modulate = Color(1, 1, 1) if player.jet_fuel > 0.15 else Color(1.0, 0.65, 0.55)
	_mission_clock -= delta
	if _mission_clock <= 0.0:
		_mission_clock = 0.5
		_mission_label.text = mission_text()
	_takeoff_btn.visible = not inventory_panel.visible and lander != null and player != null \
		and lander.is_near(player.global_position) and Takeoff.objectives_met(get_tree())
	if _takeoff_btn.visible:
		Gamepad.set_hint(_takeoff_btn, "takeoff", "Complete the mission and take off")
	_near = _nearest_interactable()
	_prompt.visible = not inventory_panel.visible and _near != null
	if _prompt.visible:
		if _near == lander:
			Gamepad.set_hint(_prompt, "interact", "Open lander cargo bay")
		else:
			Gamepad.set_hint_from_text(_prompt, "interact", _near.prompt_text(player))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("takeoff") and _takeoff_btn != null and _takeoff_btn.visible:
		takeoff_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		if _building():
			return                       # X places the station then (build mode listens for it)
		if inventory_panel.visible:
			inventory_panel.close()
		elif _prompt.visible:
			_interact()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		_toggle_bag()
		get_viewport().set_input_as_handled()
	elif inventory_panel.visible and event.is_action_pressed("ui_cancel"):
		inventory_panel.close()
		get_viewport().set_input_as_handled()


func _building() -> bool:
	for b in get_tree().get_nodes_in_group("build_mode"):
		if b.active:
			return true
	return false


func _make_action_button(text: String, action: StringName, height := 100.0, font := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170.0, height)
	b.focus_mode = Control.FOCUS_NONE          # Space/Enter never re-trigger a button
	b.add_theme_font_size_override("font_size", font)
	b.button_down.connect(func() -> void: Input.action_press(action))
	b.button_up.connect(func() -> void: Input.action_release(action))
	return b


func _on_mode_changed(shoulder: bool) -> void:
	_cam_button.text = "Camera: Over-the-shoulder" if shoulder else "Camera: Third-person"


# ---------------------------------------------------------------- mission tracker
func mission_text() -> String:
	var lines: Array = ["MISSION: " + StageDef.current_def()["mission_title"]]
	var beacons := get_tree().get_nodes_in_group("beacons")
	for id in Beacon.order():
		for b in beacons:
			if b.mission == id:
				lines.append("%s %s (%s)" % ["[x]" if b.fixed else "[ ]", b.display_name(), Station.SKILL_ROLE.get(b.use_skill(), "crew")])
	var g := get_tree().get_first_node_in_group("stage_goal")
	if g != null:
		lines.append(g.status_text())
	if Takeoff.objectives_met(get_tree()):
		lines.append("Return to the lander to take off (%s)" % Gamepad.hint("takeoff"))
	return "\n".join(lines)


# ---------------------------------------------------------------- interacting (E)
## The lander or a station close enough to use, the nearest one.
func _nearest_interactable() -> Node3D:
	if player == null:
		return null
	var best: Node3D = null
	var bd := 1e9
	if lander != null and lander.is_near(player.global_position):
		best = lander
		bd = lander.global_position.distance_to(player.global_position)
	for st in get_tree().get_nodes_in_group("stations"):
		var d: float = st.global_position.distance_to(player.global_position)
		if d <= Station.INTERACT_RADIUS and d < bd:
			best = st
			bd = d
	return best


func _interact() -> void:
	var target := _near if _near != null else _nearest_interactable()
	if target == null:
		return
	if target == lander:
		_open_lander()
	else:
		show_toast((target as Station).interact(player))


# ---------------------------------------------------------------- inventory screens
func _open_lander() -> void:
	if lander == null or player == null:
		return
	_prompt.visible = false
	get_tree().paused = true
	inventory_panel.open_lander(lander.inventory, get_tree().get_nodes_in_group("astronauts"), player)


func _toggle_bag() -> void:
	if inventory_panel.visible:
		inventory_panel.close()
	elif player != null:
		get_tree().paused = true
		inventory_panel.open_personal(player)


## Row of hearts. Set `health` (0..Astronaut.MAX_HEALTH).
class HeartBar extends Control:
	var health := Astronaut.MAX_HEALTH:
		set(v):
			if v != health:
				health = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(Astronaut.MAX_HEALTH * 30.0, 26.0)
		size = custom_minimum_size

	func _draw() -> void:
		for i in Astronaut.MAX_HEALTH:
			var c := Vector2(14.0 + i * 30.0, 12.0)
			var col := Color(0.95, 0.2, 0.25) if i < health else Color(0.25, 0.1, 0.12)
			draw_circle(c + Vector2(-5.0, -3.0), 6.5, col)
			draw_circle(c + Vector2(5.0, -3.0), 6.5, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-11.0, -1.0), c + Vector2(11.0, -1.0), c + Vector2(0.0, 12.0)]), col)
