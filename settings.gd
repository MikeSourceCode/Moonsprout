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
static var vibration := true          # rumble on hits, landings and finished jobs
static var _loaded := false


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
	apply()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("controller", "look_sensitivity", look_sensitivity)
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
