class_name PauseMenu
extends CanvasLayer
## Esc menu: Resume, Save, Load, Settings, Quit. Pauses the whole world while it is open.
## Pages: "main", "slots" (used for both saving and loading) and "settings".
##
## It talks to the game only through `main`: main.save_to_slot(slot), main.load_from_slot(slot)
## and main.hud (to know whether the cargo panel is open, since that panel owns Esc while open).

var main: Node                         # the Main scene script
var _dim: ColorRect
var _pages: Dictionary = {}            # page name -> Control
var _page := "main"
var _slots_mode := "save"              # "save" or "load"
var _slots_title: Label
var _slots_list: VBoxContainer
var _master_label: Label
var _master_slider: HSlider
var _music_check: CheckButton
var _music_label: Label
var _music_slider: HSlider


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS          # keep working while the world is paused
	visible = false

	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.0, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520.0, 0.0)
	center.add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(pad)
	var stack := VBoxContainer.new()
	pad.add_child(stack)

	_pages["main"] = _build_main_page()
	_pages["slots"] = _build_slots_page()
	_pages["settings"] = _build_settings_page()
	for page_name in _pages:
		stack.add_child(_pages[page_name])
	_show_page("main")


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	get_tree().paused = true
	_show_page("main")


func close() -> void:
	if not visible:
		return
	GameSettings.save_settings()
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		if _page == "main":
			close()
		else:
			_show_page("main")
		get_viewport().set_input_as_handled()
	elif not (main != null and main.hud != null and main.hud.is_open()):
		open()                                       # the cargo panel closes itself on Esc instead
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- pages
func _show_page(page_name: String) -> void:
	_page = page_name
	for k in _pages:
		(_pages[k] as Control).visible = (k == page_name)
	if page_name == "slots":
		_refresh_slots()
	elif page_name == "settings":
		_refresh_settings()
	# keyboard users: focus the first button of the page
	var first := _first_button(_pages[page_name])
	if first != null:
		first.grab_focus.call_deferred()


func _first_button(node: Node) -> Button:
	for c in node.get_children():
		if c is Button and not (c as Button).disabled:
			return c
		var inner := _first_button(c)
		if inner != null:
			return inner
	return null


func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _button(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0.0, 48.0)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(handler)
	return b


func _build_main_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.add_child(_title("Paused"))
	box.add_child(_button("Resume", close))
	box.add_child(_button("Save game", _open_slots.bind("save")))
	box.add_child(_button("Load game", _open_slots.bind("load")))
	box.add_child(_button("Settings", _show_page.bind("settings")))
	box.add_child(_button("Quit", func() -> void: get_tree().quit()))
	var hint := Label.new()
	hint.text = "Esc resumes  |  F5 quick save  |  F9 quick load"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(1.0, 1.0, 1.0, 0.6)
	box.add_child(hint)
	return box


func _build_slots_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_slots_title = _title("Save game")
	box.add_child(_slots_title)
	_slots_list = VBoxContainer.new()
	_slots_list.add_theme_constant_override("separation", 8)
	box.add_child(_slots_list)
	box.add_child(_button("Back", _show_page.bind("main")))
	return box


func _build_settings_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_child(_title("Settings"))

	_master_label = Label.new()
	box.add_child(_master_label)
	_master_slider = _make_slider()
	_master_slider.value_changed.connect(_on_master_changed)
	box.add_child(_master_slider)

	_music_check = CheckButton.new()
	_music_check.text = "Music"
	_music_check.add_theme_font_size_override("font_size", 20)
	_music_check.toggled.connect(_on_music_toggled)
	box.add_child(_music_check)

	_music_label = Label.new()
	box.add_child(_music_label)
	_music_slider = _make_slider()
	_music_slider.value_changed.connect(_on_music_volume_changed)
	box.add_child(_music_slider)

	box.add_child(_button("Back", func() -> void:
		GameSettings.save_settings()
		_show_page("main")))
	return box


func _make_slider() -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 100.0
	s.step = 1.0
	s.custom_minimum_size = Vector2(0.0, 28.0)
	s.drag_ended.connect(func(_changed: bool) -> void: GameSettings.save_settings())
	return s


func _refresh_settings() -> void:
	_master_slider.set_value_no_signal(roundf(GameSettings.master_volume * 100.0))
	_music_slider.set_value_no_signal(roundf(GameSettings.music_volume * 100.0))
	_music_check.set_pressed_no_signal(GameSettings.music_enabled)
	_master_label.text = "Master volume: %d%%" % int(_master_slider.value)
	_music_label.text = "Music volume: %d%%" % int(_music_slider.value)
	_music_slider.editable = GameSettings.music_enabled


func _on_master_changed(v: float) -> void:
	GameSettings.set_master_volume(v / 100.0)
	_master_label.text = "Master volume: %d%%" % int(v)


func _on_music_volume_changed(v: float) -> void:
	GameSettings.set_music_volume(v / 100.0)
	_music_label.text = "Music volume: %d%%" % int(v)


func _on_music_toggled(on: bool) -> void:
	GameSettings.set_music_enabled(on)
	_music_slider.editable = on
	GameSettings.save_settings()


# ---------------------------------------------------------------- save / load slots
func _open_slots(mode: String) -> void:
	_slots_mode = mode
	_show_page("slots")


func _refresh_slots() -> void:
	_slots_title.text = "Save game" if _slots_mode == "save" else "Load game"
	for c in _slots_list.get_children():
		c.queue_free()
	for slot in range(SaveGame.QUICK_SLOT, SaveGame.MANUAL_SLOTS + 1):
		var info := SaveGame.slot_summary(slot)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0.0, 58.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 18)
		b.text = "%s\n%s" % [SaveGame.slot_label(slot), _describe(info)]
		if _slots_mode == "load" and info.is_empty():
			b.disabled = true
		b.pressed.connect(_on_slot_pressed.bind(slot))
		_slots_list.add_child(b)


func _describe(info: Dictionary) -> String:
	if info.is_empty():
		return "Empty"
	var when_unix: int = int(info["saved_at"]) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return "%s   |   %s leading   |   %s played" % [
		Time.get_datetime_string_from_unix_time(when_unix, true),
		info["lead"],
		format_time(float(info["playtime"]))]


static func format_time(seconds: float) -> String:
	var t := int(seconds)
	if t >= 3600:
		return "%d:%02d:%02d" % [t / 3600, (t % 3600) / 60, t % 60]
	return "%d:%02d" % [t / 60, t % 60]


func _on_slot_pressed(slot: int) -> void:
	if _slots_mode == "save":
		if main.save_to_slot(slot):
			_refresh_slots()                         # show the new time and stay in the menu
	else:
		visible = false
		if not main.load_from_slot(slot):
			visible = true
			get_tree().paused = true
