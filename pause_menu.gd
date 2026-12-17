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
var _look_label: Label
var _look_slider: HSlider
var _dead_label: Label
var _dead_slider: HSlider
var _invert_check: CheckButton
var _vibe_check: CheckButton
var _aim_check: CheckButton
var _res_option: OptionButton
var _scale_option: OptionButton
var _full_check: CheckButton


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
	_pages["wardrobe"] = _build_wardrobe_page()
	_pages["settings"] = _build_settings_page()
	_pages["display"] = _build_display_page()
	_pages["controller"] = _build_controller_page()
	_pages["controls"] = _build_controls_page()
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
	if visible:
		# Esc and the controller's B go back a page; Start (or Esc) closes from the top page.
		if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
			return
		if _page == "main":
			close()
		else:
			_show_page(_parent_page())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not (main != null and main.has_method("cutscene_active") and main.cutscene_active()) and not (main != null and main.hud != null and main.hud.is_open()):
		open()                                       # the cargo panel closes itself on Esc / B instead
		get_viewport().set_input_as_handled()


func _parent_page() -> String:
	return "settings" if _page == "controller" or _page == "display" else "main"


# ---------------------------------------------------------------- pages
func _show_page(page_name: String) -> void:
	_page = page_name
	for k in _pages:
		(_pages[k] as Control).visible = (k == page_name)
	if page_name == "slots":
		_refresh_slots()
	elif page_name == "wardrobe":
		_wd_open()
	elif page_name == "settings" or page_name == "controller" or page_name == "display":
		_refresh_settings()
	# keyboard users: focus the first button of the page
	var first := _first_button(_pages[page_name])
	if first != null:
		first.grab_focus.call_deferred()


## The first control a pad or keyboard can focus: buttons, check boxes and sliders.
func _first_button(node: Node) -> Control:
	for c in node.get_children():
		if c is Button and not (c as Button).disabled:
			return c
		if c is HSlider and (c as HSlider).editable:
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
	box.add_child(_button("Wardrobe", _show_page.bind("wardrobe")))
	box.add_child(_button("Settings", _show_page.bind("settings")))
	box.add_child(_button("Controls", _show_page.bind("controls")))
	box.add_child(_button("Quit", func() -> void: get_tree().quit()))
	var hint := Label.new()
	hint.text = "Esc or Start resumes  |  F5 quick save  |  F9 quick load"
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

	box.add_child(_button("Display: window and text size", _show_page.bind("display")))
	box.add_child(_button("Controller settings", _show_page.bind("controller")))
	box.add_child(_button("Back", func() -> void:
		GameSettings.save_settings()
		_show_page("main")))
	return box


func _build_display_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_child(_title("Display"))
	var l1 := Label.new()
	l1.text = "Window size"
	box.add_child(l1)
	_res_option = OptionButton.new()
	_res_option.add_item("Keep current", 0)
	for i in GameSettings.RESOLUTIONS.size():
		var r: Vector2i = GameSettings.RESOLUTIONS[i]
		_res_option.add_item("%d x %d" % [r.x, r.y], i + 1)
	_res_option.item_selected.connect(func(idx: int) -> void:
		if idx > 0:
			GameSettings.set_window_size(GameSettings.RESOLUTIONS[idx - 1])
			GameSettings.save_settings()
			_refresh_settings())
	box.add_child(_res_option)
	_full_check = _make_check("Fullscreen", func(on: bool) -> void:
		GameSettings.set_fullscreen(on)
		GameSettings.save_settings())
	box.add_child(_full_check)
	var l2 := Label.new()
	l2.text = "Text and menu size"
	box.add_child(l2)
	_scale_option = OptionButton.new()
	for i in GameSettings.UI_SCALES.size():
		var v: float = GameSettings.UI_SCALES[i]
		_scale_option.add_item("Auto (follows the window)" if v <= 0.0 else "%d%%" % roundi(v * 100.0), i)
	_scale_option.item_selected.connect(func(idx: int) -> void:
		GameSettings.set_ui_scale(GameSettings.UI_SCALES[idx])
		GameSettings.save_settings())
	box.add_child(_scale_option)
	var note := Label.new()
	note.text = "The landing title is not affected by the text size."
	note.modulate = Color(1.0, 1.0, 1.0, 0.6)
	box.add_child(note)
	box.add_child(_button("Back", func() -> void:
		GameSettings.save_settings()
		_show_page("settings")))
	return box


func _build_controller_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_child(_title("Controller"))
	_look_label = Label.new()
	box.add_child(_look_label)
	_look_slider = _make_slider(40.0, 250.0, 5.0)
	_look_slider.value_changed.connect(func(v: float) -> void:
		GameSettings.set_look_sensitivity(v / 100.0)
		_look_label.text = "Look sensitivity: %d%%" % int(v))
	box.add_child(_look_slider)
	_dead_label = Label.new()
	box.add_child(_dead_label)
	_dead_slider = _make_slider(5.0, 40.0, 1.0)
	_dead_slider.value_changed.connect(func(v: float) -> void:
		GameSettings.set_stick_deadzone(v / 100.0)
		_dead_label.text = "Stick dead zone: %d%%" % int(v))
	box.add_child(_dead_slider)
	_invert_check = _make_check("Invert look up / down", func(on: bool) -> void:
		GameSettings.set_invert_y(on)
		GameSettings.save_settings())
	box.add_child(_invert_check)
	_vibe_check = _make_check("Vibration", func(on: bool) -> void:
		GameSettings.set_vibration(on)
		GameSettings.save_settings()
		if on:
			Gamepad.rumble(0.5, 0.5, 0.25))
	box.add_child(_vibe_check)
	_aim_check = _make_check("Aim assist (claw hand locks on)", func(on: bool) -> void:
		GameSettings.set_aim_assist(on)
		GameSettings.save_settings())
	box.add_child(_aim_check)
	box.add_child(_button("Controls list", _show_page.bind("controls")))
	box.add_child(_button("Back", func() -> void:
		GameSettings.save_settings()
		_show_page("settings")))
	return box


func _build_controls_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(_title("Controls"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 3)
	for h in ["", "Keyboard + mouse", "Controller"]:
		var hl := Label.new()
		hl.text = h
		hl.modulate = Color(1.0, 0.85, 0.4)
		grid.add_child(hl)
	for row in Gamepad.CONTROLS:
		for ci in row.size():
			var cell: String = row[ci]
			if ci == 2:
				grid.add_child(Gamepad.hint_row(cell))
				continue
			var l := Label.new()
			l.text = cell
			l.add_theme_font_size_override("font_size", 18)
			grid.add_child(l)
	box.add_child(grid)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 8.0)
	box.add_child(gap)
	box.add_child(_button("Back", _show_page.bind("main")))
	return box


func _make_check(text: String, handler: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.add_theme_font_size_override("font_size", 20)
	c.toggled.connect(handler)
	return c


func _make_slider(lo := 0.0, hi := 100.0, step := 1.0) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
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
	_look_slider.set_value_no_signal(roundf(GameSettings.look_sensitivity * 100.0))
	_dead_slider.set_value_no_signal(roundf(GameSettings.stick_deadzone * 100.0))
	_invert_check.set_pressed_no_signal(GameSettings.invert_y)
	_vibe_check.set_pressed_no_signal(GameSettings.vibration)
	_aim_check.set_pressed_no_signal(GameSettings.aim_assist)
	_full_check.set_pressed_no_signal(GameSettings.fullscreen)
	var sel := 0
	for i in GameSettings.RESOLUTIONS.size():
		if GameSettings.RESOLUTIONS[i] == GameSettings.window_size and not GameSettings.fullscreen:
			sel = i + 1
	_res_option.select(sel)
	_scale_option.select(maxi(0, GameSettings.UI_SCALES.find(GameSettings.ui_scale)))
	_look_label.text = "Look sensitivity: %d%%" % int(_look_slider.value)
	_dead_label.text = "Stick dead zone: %d%%" % int(_dead_slider.value)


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


# ---------------------------------------------------------------- wardrobe
## Pick a crew member, flip through suit colours, gloves and hats (arrows) and wear or buy what you like with studs.
## A little live model turns round to show it. Nothing is worn until you press Wear / Buy.
const WD_ROLES := ["explorer", "engineer", "scientist"]
var _wd_role := "explorer"
var _wd_sel := {"suit": 0, "gloves": 0, "hat": 0}
var _wd_rows: Dictionary = {}            # slot -> {name: Label, act: Button}
var _wd_studs: Label
var _wd_model: AstronautModel
var _wd_pivot: Node3D
var _wd_role_buttons: Dictionary = {}


static func make_role(key: String) -> Role:
	match key:
		"engineer":
			return EngineerRole.new()
		"scientist":
			return ScientistRole.new()
	return ExplorerRole.new()


func _build_wardrobe_page() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(_title("Wardrobe"))
	_wd_studs = Label.new()
	_wd_studs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wd_studs.add_theme_font_size_override("font_size", 22)
	_wd_studs.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	box.add_child(_wd_studs)
	var who := HBoxContainer.new()
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	for key in WD_ROLES:
		var b := _button(key.capitalize(), _wd_pick_role.bind(key))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(130.0, 40.0)
		who.add_child(b)
		_wd_role_buttons[key] = b
	box.add_child(who)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 14)
	box.add_child(mid)
	# the live model
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(190.0, 280.0)
	var vp := SubViewport.new()
	vp.size = Vector2i(190, 280)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.65)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, 35.0, 0.0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.15, 4.4), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	_wd_pivot = Node3D.new()
	vp.add_child(_wd_pivot)
	mid.add_child(svc)
	# the three rows
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(rows)
	for slot in Cosmetics.SLOTS:
		var t := Label.new()
		t.text = Cosmetics.SLOT_TITLES[slot]
		t.add_theme_font_size_override("font_size", 18)
		rows.add_child(t)
		var line := HBoxContainer.new()
		var prev := _button("<", _wd_step.bind(slot, -1))
		prev.custom_minimum_size = Vector2(48.0, 44.0)
		line.add_child(prev)
		var nm := Label.new()
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 20)
		line.add_child(nm)
		var nxt := _button(">", _wd_step.bind(slot, 1))
		nxt.custom_minimum_size = Vector2(48.0, 44.0)
		line.add_child(nxt)
		rows.add_child(line)
		var act := _button("Wear", _wd_act.bind(slot))
		act.custom_minimum_size = Vector2(0.0, 40.0)
		rows.add_child(act)
		_wd_rows[slot] = {"name": nm, "act": act}
	box.add_child(_button("Back", _show_page.bind("main")))
	return box


func _wd_open() -> void:
	Profile.ensure()
	var lead: Variant = main.get("player") if main != null else null
	if lead != null:
		_wd_role = String(lead.role.id)
	_wd_load_role()


func _wd_pick_role(key: String) -> void:
	_wd_role = key
	_wd_load_role()


## Rebuild the preview for `_wd_role` and select what that character wears now.
func _wd_load_role() -> void:
	for k in _wd_role_buttons:
		(_wd_role_buttons[k] as Button).set_pressed_no_signal(k == _wd_role)
	for slot in Cosmetics.SLOTS:
		_wd_sel[slot] = maxi(Cosmetics.options(slot).find(Profile.worn(_wd_role, slot)), 0)
	if _wd_model != null:
		_wd_model.queue_free()
	var r := make_role(_wd_role)
	_wd_model = AstronautModel.new()
	_wd_pivot.add_child(_wd_model)
	_wd_pivot.rotation.y = PI
	_wd_model.build(r.accent, r.hair, Astronaut.look_for(r))
	r.build_tool(_wd_model)
	_wd_refresh()


func _wd_id(slot: String) -> String:
	var opts := Cosmetics.options(slot)
	return opts[int(_wd_sel[slot]) % opts.size()]


func _wd_step(slot: String, dir: int) -> void:
	var n := Cosmetics.options(slot).size()
	_wd_sel[slot] = posmod(int(_wd_sel[slot]) + dir, n)
	_wd_refresh()


func _wd_refresh() -> void:
	_wd_studs.text = "Studs: %d" % Profile.studs
	if _wd_model != null:
		_wd_model.apply_cosmetics(_wd_id("suit"), _wd_id("gloves"), _wd_id("hat"))
	for slot in Cosmetics.SLOTS:
		var id := _wd_id(slot)
		var row: Dictionary = _wd_rows[slot]
		(row["name"] as Label).text = Cosmetics.item_name(id)
		var act: Button = row["act"]
		if id == Profile.worn(_wd_role, slot):
			act.text = "Wearing it"
			act.disabled = true
		elif id == "" or Profile.owns(id):
			act.text = "Wear"
			act.disabled = false
		else:
			var c := Cosmetics.cost(id)
			act.text = "Buy for %d studs" % c if Profile.studs >= c else "Needs %d studs" % c
			act.disabled = Profile.studs < c


func _wd_act(slot: String) -> void:
	var id := _wd_id(slot)
	if id != "" and not Profile.owns(id):
		if not Cosmetics.buy(id):
			return
		Sfx.play_ui("chime", self)
	if Cosmetics.equip(_wd_role, slot, id):
		Profile.flush()
		if main != null:
			for a in main.get("crew"):
				a.refresh_look()
	_wd_refresh()


func _process(delta: float) -> void:
	if _wd_pivot != null and visible and _page == "wardrobe":
		_wd_pivot.rotation.y += delta * 0.8
