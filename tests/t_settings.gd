extends SceneTree
var fails := 0
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _initialize() -> void:
	GameSettings.path = "user://test_settings.cfg"        # never touch the player's real settings
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	GameSettings.ensure_buses()
	GameSettings.ensure_buses()
	var count := 0
	for i in AudioServer.bus_count:
		if AudioServer.get_bus_name(i) == "Music": count += 1
	_check("Music bus created exactly once", count == 1)
	_check("SFX bus exists, sends to Master", AudioServer.get_bus_index("SFX") != -1 and AudioServer.get_bus_send(AudioServer.get_bus_index("SFX")) == &"Master")
	var m := AudioServer.get_bus_index("Master")
	var mu := AudioServer.get_bus_index("Music")
	GameSettings.set_master_volume(0.5)
	_check("master 50% = -6 dB", absf(AudioServer.get_bus_volume_db(m) + 6.02) < 0.1 and not AudioServer.is_bus_mute(m), "%.2f dB" % AudioServer.get_bus_volume_db(m))
	GameSettings.set_master_volume(0.0)
	_check("master 0% mutes", AudioServer.is_bus_mute(m))
	GameSettings.set_master_volume(0.8)
	_check("master back up unmutes", not AudioServer.is_bus_mute(m))
	GameSettings.set_music_enabled(false)
	_check("music disabled mutes Music bus only", AudioServer.is_bus_mute(mu) and not AudioServer.is_bus_mute(m))
	GameSettings.set_music_enabled(true)
	GameSettings.set_music_volume(0.25)
	_check("music volume 25% = -12 dB", absf(AudioServer.get_bus_volume_db(mu) + 12.04) < 0.1 and not AudioServer.is_bus_mute(mu))
	# survive a restart: write, reset the in-memory values, read the file back
	GameSettings.set_music_enabled(false)
	GameSettings.save_settings()
	GameSettings.master_volume = 1.0
	GameSettings.music_enabled = true
	GameSettings.music_volume = 1.0
	GameSettings._loaded = false
	GameSettings.load_settings()
	_check("settings file round trip", absf(GameSettings.master_volume - 0.8) < 0.001 and not GameSettings.music_enabled and absf(GameSettings.music_volume - 0.25) < 0.001)
	_check("loading applied to buses", AudioServer.is_bus_mute(mu))
	# garbage in the file must not crash
	var f := FileAccess.open(GameSettings.path, FileAccess.WRITE)
	f.store_string("this is [[ not a config")
	f.close()
	GameSettings._loaded = false
	GameSettings.load_settings()
	_check("corrupt settings file is ignored", GameSettings.master_volume >= 0.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	print("RESULT %d failures" % fails)
	quit()
