class_name SaveGame
extends RefCounted
## Saving and loading the game to JSON files: user://saves/slot_N.json
## Slot 0 is the quick save (F5 / F9), slots 1 to 3 are the manual slots of the pause menu.
##
## HOW A FEATURE SAVES ITSELF (do this for anything new that has state):
##   1. In _ready(): add_to_group("saveable")
##   2. func save_key() -> String        a unique name, e.g. "crew/explorer" or "lander"
##   3. func save_data() -> Dictionary   plain values only: numbers, strings, bools, arrays,
##                                       dictionaries. JSON has no Vector3: use SaveGame.v3(vec)
##   4. func load_data(d: Dictionary)    restore it. Use d.get("key", default): older saves
##                                       will not have fields that were added later.
##   5. optional: func after_load()      called once on every saveable after ALL load_data calls
##                                       (use it for things that need the others restored first)
## Then bump VERSION below only if you CHANGE the meaning of an existing field (and migrate it in
## _migrate). Adding a field needs no version bump.
##
## Loading reloads the scene and applies the data once the new scene is ready, so a load always
## starts from a clean world instead of patching live objects.

const VERSION := 1
## Where the slot files live. A static var, not a const, so tests can point it somewhere harmless.
static var save_dir := "user://saves"
const QUICK_SLOT := 0
const MANUAL_SLOTS := 3

## Data waiting for the freshly reloaded scene (a static survives the scene change).
static var pending: Dictionary = {}
static var pending_label := ""
static var last_error := ""


# ---------------------------------------------------------------- small helpers
static func v3(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func to_v3(a: Variant, fallback := Vector3.ZERO) -> Vector3:
	if a is Array and (a as Array).size() == 3:
		var arr: Array = a
		var v := Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		if v.is_finite():
			return v
	return fallback


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_dir, slot]


static func slot_label(slot: int) -> String:
	return "Quick save" if slot == QUICK_SLOT else "Slot %d" % slot


static func is_valid_slot(slot: int) -> bool:
	return slot >= QUICK_SLOT and slot <= MANUAL_SLOTS


# ---------------------------------------------------------------- writing
## Collect every saveable and write the slot. Returns true on success (else see last_error).
static func write_slot(tree: SceneTree, slot: int) -> bool:
	last_error = ""
	if not is_valid_slot(slot):
		last_error = "no such slot"
		return false
	var parts := {}
	for n in tree.get_nodes_in_group("saveable"):
		if not (n.has_method("save_key") and n.has_method("save_data")):
			push_warning("SaveGame: %s is in group 'saveable' but lacks save_key()/save_data()" % n.name)
			continue
		var key: String = n.save_key()
		if parts.has(key):
			push_error("SaveGame: two saveables share the key '%s'" % key)
			last_error = "duplicate save key"
			return false
		parts[key] = n.save_data()
	var data := {
		"version": VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"parts": parts,
	}
	DirAccess.make_dir_recursive_absolute(save_dir)
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	# Write to a temporary file first: a crash mid-write must not destroy the old save.
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "cannot write (%s)" % error_string(FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		last_error = "cannot replace the old save"
		return false
	return true


# ---------------------------------------------------------------- reading
## The parsed save of a slot, or {} if there is none or it is unusable (see last_error).
static func read_slot(slot: int) -> Dictionary:
	last_error = ""
	if not is_valid_slot(slot):
		last_error = "no such slot"
		return {}
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		last_error = "empty slot"
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		last_error = "the save file is damaged"
		return {}
	var data: Dictionary = parsed
	if not (data.get("parts") is Dictionary):
		last_error = "the save file is damaged"
		return {}
	var version := int(data.get("version", 0))
	if version > VERSION:
		last_error = "saved by a newer version of the game"
		return {}
	return _migrate(data, version)


## Upgrade old save data to the current layout. Nothing to do yet: VERSION 1 is the first.
static func _migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data


## For the menu: when it was saved, who led, how long was played. {} for an empty or bad slot.
static func slot_summary(slot: int) -> Dictionary:
	var data := read_slot(slot)
	if data.is_empty():
		return {}
	var parts: Dictionary = data["parts"]
	var game: Dictionary = parts.get("game", {}) if parts.get("game") is Dictionary else {}
	return {
		"saved_at": int(data.get("saved_at", 0)),
		"lead": str(game.get("lead", "?")),
		"playtime": float(game.get("playtime", 0.0)),
	}


# ---------------------------------------------------------------- loading
## Load a slot. Reloads the scene (the data is applied by apply_pending() once it is ready).
## Without a current scene (tests, tools) it applies to the live scene instead.
static func request_load(tree: SceneTree, slot: int) -> bool:
	var data := read_slot(slot)
	if data.is_empty():
		return false
	tree.paused = false
	if tree.current_scene == null:
		apply(tree, data)
		return true
	var game: Variant = (data.get("parts", {}) as Dictionary).get("game", {})
	if game is Dictionary:
		StageDef.current = str((game as Dictionary).get("stage", "moon"))    # old saves are the moon
	pending = data
	pending_label = slot_label(slot)
	return tree.reload_current_scene() == OK


## Call at the end of the main scene's _ready(). Applies and clears any waiting data.
static func apply_pending(tree: SceneTree) -> String:
	if pending.is_empty():
		return ""
	var data := pending
	var label := pending_label
	pending = {}
	pending_label = ""
	apply(tree, data)
	return label


static func apply(tree: SceneTree, data: Dictionary) -> void:
	var parts: Dictionary = data.get("parts", {})
	var touched: Array[Node] = []
	for n in tree.get_nodes_in_group("saveable"):
		if not (n.has_method("save_key") and n.has_method("load_data")):
			continue
		var key: String = n.save_key()
		if parts.get(key) is Dictionary:
			n.load_data(parts[key])
			touched.append(n)
	for n in touched:
		if n.has_method("after_load"):
			n.after_load()
