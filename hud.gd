class_name GameHud
extends CanvasLayer
## On-screen JUMP / DUCK buttons (right side), camera toggle and a controls label.
## The buttons press the same input actions as the keyboard, so there is one code path.

var camera_rig: CameraRig
var player: Player
var _cam_button: Button
var _jump_bar: ProgressBar
var _bar_shown := 0.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Right-centre button stack. Anchored to the right edge, growing leftwards.
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	box.offset_left = -24.0
	box.offset_right = -24.0
	box.offset_top = 0.0
	box.offset_bottom = 0.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(box)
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

	# Controls label, bottom left.
	var label := Label.new()
	label.text = "WASD move | Space hold = higher jump | C duck | V camera | F call friends | RMB look"
	label.anchor_left = 0.0
	label.anchor_right = 0.0
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_left = 16.0
	label.offset_top = -16.0
	label.offset_bottom = -16.0
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(label)


func _process(delta: float) -> void:
	if player == null or _jump_bar == null:
		return
	var target := player.jump_hold_ratio
	# Rises instantly, falls back smoothly so even a short tap stays readable.
	_bar_shown = target if target > _bar_shown else lerpf(_bar_shown, target, 1.0 - exp(-8.0 * delta))
	_jump_bar.value = _bar_shown


func _make_action_button(text: String, action: StringName) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170.0, 100.0)
	b.focus_mode = Control.FOCUS_NONE          # Space/Enter never re-trigger a button
	b.add_theme_font_size_override("font_size", 28)
	b.button_down.connect(func() -> void: Input.action_press(action))
	b.button_up.connect(func() -> void: Input.action_release(action))
	return b


func _on_mode_changed(shoulder: bool) -> void:
	_cam_button.text = "Camera: Over-the-shoulder" if shoulder else "Camera: Third-person"
