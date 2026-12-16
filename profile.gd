class_name Profile
extends RefCounted
## What the player keeps between games, in user://profile.cfg: the stud wallet, the cosmetics they own and
## what each crew member is wearing. It is not part of a save slot: loading an old save does not take your
## studs or hats away.
##
##   Profile.add_studs(3)   Profile.spend(20) -> bool   Profile.owns("hat_chef")   Profile.worn("engineer", "hat")
## Changes are written to disk a few seconds later (Profile.tick from the HUD) and when the game closes.

const DEFAULT_PATH := "user://profile.cfg"
const SAVE_EVERY := 4.0

static var path := DEFAULT_PATH            # tests point this somewhere else
static var studs := 0
static var owned: Array = []               # cosmetic ids
static var look: Dictionary = {}           # role key -> {"suit": id, "gloves": id, "hat": id}
static var _loaded := false
static var _dirty := false
static var _since_save := 0.0
static var listeners: Array[Callable] = []   # called after any change (the HUD counter, the wardrobe)


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	studs = maxi(int(cf.get_value("wallet", "studs", 0)), 0)
	var o: Variant = cf.get_value("wardrobe", "owned", [])
	owned = (o as Array).duplicate() if o is Array else []
	var l: Variant = cf.get_value("wardrobe", "look", {})
	look = (l as Dictionary).duplicate(true) if l is Dictionary else {}


## Forget everything in memory and read the file again (tests; not called reload because Script.reload() already exists and would reset everything).
static func reread() -> void:
	_loaded = false
	studs = 0
	owned = []
	look = {}
	_dirty = false
	ensure()


static func _changed() -> void:
	_dirty = true
	for c in listeners:
		if c.is_valid():
			c.call()


static func add_studs(n: int) -> void:
	ensure()
	if n == 0:
		return
	studs = maxi(studs + n, 0)
	_changed()


static func spend(n: int) -> bool:
	ensure()
	if n > studs:
		return false
	studs -= n
	_changed()
	return true


static func owns(id: String) -> bool:
	ensure()
	return id in owned


static func give(id: String) -> void:
	ensure()
	if id not in owned:
		owned.append(id)
		_changed()


## What `role_key` wears in `slot` ("suit", "gloves" or "hat"): a cosmetic id, or "" for the standard look.
static func worn(role_key: String, slot: String) -> String:
	ensure()
	var d: Variant = look.get(role_key, {})
	return str((d as Dictionary).get(slot, "")) if d is Dictionary else ""


static func wear(role_key: String, slot: String, id: String) -> void:
	ensure()
	var d: Dictionary = look.get(role_key, {})
	d[slot] = id
	look[role_key] = d
	_changed()


## Write the file if something changed (`force` = now, else at most every SAVE_EVERY seconds).
static func tick(delta: float, force := false) -> void:
	_since_save += delta
	if _dirty and (force or _since_save >= SAVE_EVERY):
		flush()


static func flush() -> void:
	_since_save = 0.0
	if not _dirty:
		return
	_dirty = false
	var cf := ConfigFile.new()
	cf.set_value("wallet", "studs", studs)
	cf.set_value("wardrobe", "owned", owned)
	cf.set_value("wardrobe", "look", look)
	cf.save(path)
