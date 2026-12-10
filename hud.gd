class_name GameHud
extends CanvasLayer
## On-screen buttons (right side), camera toggle, crew card, lander prompt and cargo panel.
## The buttons press the same input actions as the keyboard, so there is one code path.

signal switch_requested

var camera_rig: CameraRig
var lander: Lander
var player: Astronaut                 # the current lead (set by set_lead)

var _cam_button: Button
var _jump_bar: ProgressBar
var _bar_shown := 0.0
var _skill_button: Button
var _crew_label: Label
var _prompt: Button
var _panel: PanelContainer
var _panel_title: Label
var _panel_list: VBoxContainer
var _tab_buttons: Dictionary = {}
var _tab := "Storage"
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
	layer = 10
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
	switch_b.text = "SWITCH  [Tab]"
	switch_b.focus_mode = Control.FOCUS_NONE
	switch_b.custom_minimum_size = Vector2(170.0, 56.0)
	switch_b.add_theme_font_size_override("font_size", 20)
	switch_b.pressed.connect(func() -> void: switch_requested.emit())
	box.add_child(switch_b)

	_skill_button = _make_action_button("SKILL", &"skill", 64.0, 24)
	box.add_child(_skill_button)
	box.add_child(_make_action_button("JUMP", &"jump"))
	box.add_child(_make_action_button("DUCK", &"duck"))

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

	# Lander prompt, bottom centre. Also a button, so touch screens can use it.
	_prompt = Button.new()
	_prompt.text = "[E]  Open lander cargo bay"
	_prompt.focus_mode = Control.FOCUS_NONE
	_prompt.custom_minimum_size = Vector2(320.0, 52.0)
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.offset_top = -90.0
	_prompt.offset_bottom = -90.0
	_prompt.visible = false
	_prompt.pressed.connect(_open_panel)
	root.add_child(_prompt)

	# Controls label, bottom left.
	var label := Label.new()
	label.text = "WASD move | Space jump | C duck | Q skill | Tab switch | E lander | V camera | F call | RMB look\nEsc menu | F5 quick save | F9 quick load"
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

	_build_panel(root)
	if player != null:
		set_lead(player)


## True while the cargo panel is open (it owns the Esc key then).
func is_open() -> bool:
	return _panel != null and _panel.visible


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
	_crew_label.text = "Leading: %s\n%s" % [astronaut.role.title, astronaut.role.tagline]
	_crew_label.add_theme_color_override("font_color", astronaut.role.accent.lightened(0.35))
	_skill_button.text = "%s  [Q]" % astronaut.role.tool_name


func _process(delta: float) -> void:
	if player == null or _jump_bar == null:
		return
	var target := player.jump_hold_ratio
	# Rises instantly, falls back smoothly so even a short tap stays readable.
	_bar_shown = target if target > _bar_shown else lerpf(_bar_shown, target, 1.0 - exp(-8.0 * delta))
	_jump_bar.value = _bar_shown
	_prompt.visible = not _panel.visible and lander != null and lander.is_near(player.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if _panel.visible:
			_close_panel()
		elif _prompt.visible:
			_open_panel()
		get_viewport().set_input_as_handled()
	elif _panel.visible and event.is_action_pressed("ui_cancel"):
		_close_panel()
		get_viewport().set_input_as_handled()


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


# ---------------------------------------------------------------- cargo panel
func _build_panel(root: Control) -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(460.0, 330.0)
	root.add_child(_panel)

	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	_panel.add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	pad.add_child(col)

	_panel_title = Label.new()
	_panel_title.text = "Lander cargo bay"
	_panel_title.add_theme_font_size_override("font_size", 26)
	col.add_child(_panel_title)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	for key in Lander.CARGO.keys():
		var b := Button.new()
		b.text = key
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_show_tab.bind(key))
		tabs.add_child(b)
		_tab_buttons[key] = b

	_panel_list = VBoxContainer.new()
	_panel_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel_list.add_theme_constant_override("separation", 6)
	col.add_child(_panel_list)

	var close := Button.new()
	close.text = "Close  [E]"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(0.0, 44.0)
	close.pressed.connect(_close_panel)
	col.add_child(close)


func _open_panel() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel.visible = true
	_prompt.visible = false
	get_tree().paused = true
	_show_tab(_tab)


func _close_panel() -> void:
	_panel.visible = false
	get_tree().paused = false


func _show_tab(key: String) -> void:
	_tab = key
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).button_pressed = (k == key)
	for c in _panel_list.get_children():
		c.queue_free()
	for item in Lander.CARGO[key]:
		var row := HBoxContainer.new()
		var name_l := Label.new()
		name_l.text = item[0]
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var count_l := Label.new()
		count_l.text = "x %d" % item[1]
		row.add_child(name_l)
		row.add_child(count_l)
		_panel_list.add_child(row)
