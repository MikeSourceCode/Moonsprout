class_name GameSettings
extends RefCounted
## Player settings (audio for now) and the audio buses they control.
##
## Everything here is static: call GameSettings.load_settings() once at startup, change a value
## with the setters (they apply immediately), and call GameSettings.save_settings() to keep it.
## Settings live in user://settings.cfg, separate from game saves, so loading a save never
## changes your volume.
##
## Buses: "Master" (always exists), "Music" and "SFX" (created here on first use, both send to
## Master). Put music players on &"Music" and sound effects on &"SFX".

## Where the settings file lives. A static var, not a const, so tests can point it somewhere harmless.
static var path := "user://settings.cfg"
const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

static var master_volume := 1.0       # 0..1 linear
static var music_enabled := true
static var music_volume := 1.0        # 0..1 linear, on top of the master volume
static var look_sensitivity := 1.0    # multiplier on the right-stick look speed
static var stick_deadzone := 0.18     # 0.05..0.40, how far a stick must move before it counts
static var invert_y := false          # right stick up looks down
static var aim_assist := true         # the claw locks onto the nearest thing in front of you
static var vibration := true          # rumble on hits, landings and finished jobs
static var ui_scale := 0.0            # 0 = automatic (follows the window height), else 0.75..2.5
static var fullscreen := false
static var window_size := Vector2i.ZERO   # 0,0 = leave the window alone
static var _loaded := false

## Standard window sizes offered in the settings.
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
## Interface size choices: 0 is "Auto".
const UI_SCALES: Array[float] = [0.0, 1.0, 1.25, 1.5, 1.75, 2.0]
const BASE_HEIGHT := 720.0


## Make sure the Music and SFX buses exist. Safe to call any number of times.
static func ensure_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


## Read the settings file (if any) and apply it. Call once at startup; later calls do nothing.
static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
		music_enabled = bool(cfg.get_value("audio", "music_enabled", true))
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 1.0)), 0.0, 1.0)
		look_sensitivity = clampf(float(cfg.get_value("controller", "look_sensitivity", 1.0)), 0.4, 2.5)
		stick_deadzone = clampf(float(cfg.get_value("controller", "stick_deadzone", 0.18)), 0.05, 0.4)
		invert_y = bool(cfg.get_value("controller", "invert_y", false))
		vibration = bool(cfg.get_value("controller", "vibration", true))
		aim_assist = bool(cfg.get_value("controller", "aim_assist", true))
		ui_scale = clampf(float(cfg.get_value("display", "ui_scale", 0.0)), 0.0, 2.5)
		fullscreen = bool(cfg.get_value("display", "fullscreen", false))
		var ws: Variant = cfg.get_value("display", "window_size", [0, 0])
		if ws is Array and (ws as Array).size() == 2:
			window_size = Vector2i(int(ws[0]), int(ws[1]))
	apply_display()
	apply()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("controller", "look_sensitivity", look_sensitivity)
	cfg.set_value("controller", "aim_assist", aim_assist)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "window_size", [window_size.x, window_size.y])
	cfg.set_value("controller", "stick_deadzone", stick_deadzone)
	cfg.set_value("controller", "invert_y", invert_y)
	cfg.set_value("controller", "vibration", vibration)
	cfg.save(path)


static func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply()


static func set_music_enabled(on: bool) -> void:
	music_enabled = on
	apply()


static func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	apply()


static func set_look_sensitivity(value: float) -> void:
	look_sensitivity = clampf(value, 0.4, 2.5)


static func set_stick_deadzone(value: float) -> void:
	stick_deadzone = clampf(value, 0.05, 0.4)
	Gamepad.apply_deadzones()


static func set_invert_y(on: bool) -> void:
	invert_y = on


static func set_vibration(on: bool) -> void:
	vibration = on


static func set_aim_assist(on: bool) -> void:
	aim_assist = on


## The interface scale actually in use: the chosen one, or (Auto) the window height over 720, never below 1.
static func effective_ui_scale(window_height: float) -> float:
	if ui_scale > 0.0:
		return ui_scale
	return clampf(snappedf(window_height / BASE_HEIGHT, 0.25), 1.0, 2.5)


static func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, 0.0, 2.5)
	apply_display()


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_display()


static func set_window_size(size: Vector2i) -> void:
	window_size = size
	fullscreen = false
	apply_display()


## Window mode, window size and interface scale. All text and menus follow the scale (the window's
## content_scale_factor); the 3D view is not affected by it.
static func apply_display() -> void:
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return
	var win: Window = (loop as SceneTree).root
	if not win.size_changed.is_connected(_on_window_resized):
		win.size_changed.connect(_on_window_resized)          # Auto follows manual resizing too
	if DisplayServer.get_name() == "headless":
		win.content_scale_factor = effective_ui_scale(float(win.size.y))
		return
	if fullscreen:
		win.mode = Window.MODE_FULLSCREEN
	else:
		if win.mode == Window.MODE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
		if window_size.x > 0:
			win.size = window_size
			var screen := DisplayServer.screen_get_usable_rect()
			win.position = screen.position + (screen.size - window_size) / 2
	win.content_scale_factor = effective_ui_scale(float(win.size.y))


static func _on_window_resized() -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and ui_scale <= 0.0:
		var win: Window = (loop as SceneTree).root
		win.content_scale_factor = effective_ui_scale(float(win.size.y))


## Push the current values onto the audio buses.
static func apply() -> void:
	ensure_buses()
	_set_bus(&"Master", master_volume, false)
	_set_bus(MUSIC_BUS, music_volume, not music_enabled)
	Gamepad.apply_deadzones()


static func _set_bus(bus_name: StringName, linear: float, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	# linear_to_db(0) is -inf, so a zero slider is a mute instead of a volume.
	AudioServer.set_bus_mute(idx, muted or linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))
