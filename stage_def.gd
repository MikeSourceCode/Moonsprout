class_name StageDef
extends RefCounted
## The planets (stages). One table describes everything that differs between them: ground colours and
## relief, sky, light, fog, things hanging in the sky, scattered scenery and gravity. Stage.apply() (stage.gd)
## turns an entry into a world; main.gd asks here which one to build.
##
## To add a planet: add an id to ORDER and an entry to DEFS (copy one and change the numbers).
## Pick one when starting: `--stage=mars` (or MOONSPROUT_STAGE=mars). The take-off card moves on to the next.

const ORDER := ["moon", "mars", "fantasy", "ice"]

## The stage being played. Set before the main scene loads (the card, a load, the command line).
static var current := ""

## Tests only: build the old dark-side gate on the moon.
static var force_gate := false


static func has_gate() -> bool:
	return force_gate or bool(current_def()["gate"])


static func has_wall() -> bool:
	return has_gate() or bool(current_def().get("wall", false))


static func has_boss() -> bool:
	return not has_gate() and bool(current_def().get("boss", false))

const DEFS := {
	"moon": {
		"name": "Moon",
		"tagline": "Grey dust, long shadows, Earth overhead.",
		"gravity_scale": 1.0,
		"mission_title": "defeat the Moon Stomper",
		"beacons": ["relay", "power", "survey", "sample", "decode"],
		"gate": false,                       # the old dark-side gate (tests can force it with StageDef.force_gate)
		"wall": true,                        # the invisible shadow wall that keeps the crew out of the dark
		"boss": true,                        # the final beacon calls the Moon Stomper (otherwise a Goal)
		"goal": {},
		"grip": 1.0,                         # 1 = normal; small = slippery
		"weather": {},
		"finds": {},                         # item -> total count lying about at the start
		"supplies": {},
		"rovers": 0,                         # red rovers that shoot at the crew (replace the guard drones)                      # extra cargo aboard so the missions can be finished from the ship alone
		"sprites": 0,                        # harmless glitter sprites following the crew
		"earth": true,                       # the textured Earth hangs in the sky
		"stars": true,
		"soil_light": Color(0.60, 0.59, 0.56), "soil_dark": Color(0.34, 0.33, 0.32),
		"crater_strength": 1.0, "grain_strength": 1.0, "pebble_strength": 1.0,
		"rugged": 0.0, "ripple": 0.0, "sparkle": 0.0, "ice": 0.0,
		"sun_color": Color(1.0, 1.0, 1.0), "sun_energy": 1.0,
		"ambient_color": Color(0.10, 0.10, 0.12), "ambient_energy": 0.6,
		"fill_color": Color(0.72, 0.82, 1.0), "fill_energy": 0.45,
		"sky": {},                           # empty = plain black space
		"fog": {},
		"bodies": [],
		"scenery": {},
	},
	"mars": {
		"name": "Mars",
		"tagline": "Rust-red sand, rugged ridges and a dusty orange-yellow sky.",
		"gravity_scale": 1.25,
		"mission_title": "bring the ridge relay online",
		"beacons": ["m_ore", "m_dust", "m_ridge", "m_cell", "m_seis"],
		"gate": false,
		"goal": {"name": "ridge relay", "spot": [0.5, 50.0], "color": Color(1.0, 0.6, 0.25), "kind": "mast"},
		"grip": 1.0,
		"weather": {"kind": "dust", "amount": 260, "wind": Vector3(2.5, 0.0, 1.0)},
		"finds": {"iron_ore": 10, "dust_sample": 7},
		"supplies": {"iron_ore": 8, "dust_sample": 6, "battery": 10},
		"rovers": 5,
		"sprites": 0,
		"earth": false,
		"stars": false,
		"soil_light": Color(0.80, 0.40, 0.20), "soil_dark": Color(0.56, 0.26, 0.14),
		"crater_strength": 0.10, "grain_strength": 1.3, "pebble_strength": 0.9,
		"rugged": 1.0, "ripple": 0.35, "sparkle": 0.0, "ice": 0.0,
		"sun_color": Color(1.0, 0.84, 0.64), "sun_energy": 1.05,
		"ambient_color": Color(0.46, 0.27, 0.15), "ambient_energy": 0.85,
		"fill_color": Color(1.0, 0.62, 0.38), "fill_energy": 0.30,
		"sky": {
			"horizon": Color(1.00, 0.78, 0.40), "zenith": Color(0.80, 0.42, 0.18), "haze": Color(1.0, 0.66, 0.30),
			"sun_glow": Color(1.0, 0.90, 0.60), "dust": 1.0, "sparkle": 0.0, "stars": 0.0, "aurora": 0.0,
		},
		"fog": {"color": Color(0.95, 0.62, 0.32), "density": 0.0065},
		"bodies": [
			{"dir": Vector3(-0.55, 0.60, -0.55), "dist": 300.0, "radius": 5.0, "color": Color(0.45, 0.38, 0.33), "glow": 0.05},
			{"dir": Vector3(0.50, 0.75, 0.40), "dist": 320.0, "radius": 2.8, "color": Color(0.52, 0.45, 0.40), "glow": 0.05},
		],
		"scenery": {"kind": "rocks", "count": 280, "big": 40},
	},
	"fantasy": {
		"name": "Aldebaran",
		"tagline": "Purple sand and pebbles under a pink, sparkling sky.",
		"gravity_scale": 0.8,
		"mission_title": "wake the heart crystal",
		"beacons": ["f_prism", "f_bloom", "f_chime", "f_lens", "f_song"],
		"gate": false,
		"goal": {"name": "heart crystal", "spot": [-0.6, 50.0], "color": Color(1.0, 0.45, 0.9), "kind": "crystal"},
		"grip": 1.0,
		"weather": {"kind": "glitter", "amount": 220, "wind": Vector3(0.6, 0.4, 0.3)},
		"finds": {"prism_shard": 7, "glitter": 8, "glow_crystal": 3},
		"supplies": {"prism_shard": 6, "glitter": 8},
		"sprites": 2,
		"cycle": 240.0,                      # seconds per day: the plants glow brighter toward sunset
		"earth": false,
		"stars": false,
		"soil_light": Color(0.62, 0.36, 0.74), "soil_dark": Color(0.34, 0.18, 0.50),
		"crater_strength": 0.18, "grain_strength": 1.2, "pebble_strength": 2.2,
		"rugged": 0.35, "ripple": 1.0, "sparkle": 1.0, "ice": 0.0,
		"sun_color": Color(1.0, 0.82, 0.96), "sun_energy": 1.0,
		"ambient_color": Color(0.50, 0.28, 0.55), "ambient_energy": 0.9,
		"fill_color": Color(1.0, 0.55, 0.85), "fill_energy": 0.35,
		"sky": {
			"horizon": Color(1.00, 0.62, 0.84), "zenith": Color(0.78, 0.34, 0.74), "haze": Color(1.0, 0.72, 0.9),
			"sun_glow": Color(1.0, 0.85, 0.95), "dust": 0.0, "sparkle": 1.0, "stars": 0.0, "aurora": 0.0,
		},
		"fog": {"color": Color(0.95, 0.55, 0.80), "density": 0.0045},
		"bodies": [
			{"dir": Vector3(-0.6, 0.45, -0.65), "dist": 420.0, "radius": 70.0, "color": Color(0.82, 0.55, 0.95), "glow": 0.25, "ring": true},
		],
		"scenery": {"kind": "crystals", "count": 230, "big": 55, "plants": 70},
	},
	"ice": {
		"name": "Glacier",
		"tagline": "Blue ice under a dark sky, with a slow aurora.",
		"gravity_scale": 1.0,
		"mission_title": "light the aurora pylon",
		"beacons": ["i_core", "i_heat", "i_pole", "i_lab", "i_aurora"],
		"gate": false,
		"goal": {"name": "aurora pylon", "spot": [1.1, 50.0], "color": Color(0.4, 1.0, 0.8), "kind": "spire"},
		"grip": 0.15,                        # glare ice: the crew slide
		"weather": {"kind": "snow", "amount": 260, "wind": Vector3(1.2, 0.0, 0.5)},
		"finds": {"ice_core": 7, "heater_cell": 3, "aurora_shard": 4},
		"supplies": {"ice_core": 6, "heater_cell": 3, "aurora_shard": 4},
		"sprites": 0,
		"earth": false,
		"stars": true,
		"soil_light": Color(0.62, 0.82, 0.97), "soil_dark": Color(0.28, 0.48, 0.78),
		"crater_strength": 0.12, "grain_strength": 0.5, "pebble_strength": 0.6,
		"rugged": 0.55, "ripple": 0.0, "sparkle": 0.6, "ice": 1.0,
		"sun_color": Color(0.82, 0.92, 1.0), "sun_energy": 0.95,
		"ambient_color": Color(0.12, 0.20, 0.36), "ambient_energy": 0.9,
		"fill_color": Color(0.45, 0.85, 0.85), "fill_energy": 0.35,
		"sky": {
			"horizon": Color(0.05, 0.10, 0.20), "zenith": Color(0.01, 0.02, 0.06), "haze": Color(0.10, 0.22, 0.36),
			"sun_glow": Color(0.7, 0.85, 1.0), "dust": 0.0, "sparkle": 0.0, "stars": 1.0, "aurora": 1.0,
			"aurora_a": Color(0.15, 1.0, 0.55), "aurora_b": Color(0.55, 0.25, 1.0),
		},
		"fog": {"color": Color(0.35, 0.55, 0.80), "density": 0.003},
		"bodies": [
			{"dir": Vector3(0.7, 0.35, -0.6), "dist": 340.0, "radius": 55.0, "color": Color(0.55, 0.70, 0.90), "glow": 0.12},
		],
		"scenery": {"kind": "ice", "count": 230, "big": 50},
	},
}


## The id of the stage to play: --stage=ID or MOONSPROUT_STAGE the first time, then whatever was set.
static func current_id() -> String:
	if current == "":
		current = "moon"
		var env := OS.get_environment("MOONSPROUT_STAGE")
		if env != "":
			current = env
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--stage="):
				current = arg.substr(8)
	if not DEFS.has(current):
		current = "moon"
	return current


static func get_def(id: String) -> Dictionary:
	return DEFS[id] if DEFS.has(id) else DEFS["moon"]


static func current_def() -> Dictionary:
	return get_def(current_id())


## The stage after `id`, or "" after the last one.
static func next_id(id: String) -> String:
	var i := ORDER.find(id)
	if i == -1 or i + 1 >= ORDER.size():
		return ""
	return ORDER[i + 1]


static func gravity_scale() -> float:
	return float(current_def().get("gravity_scale", 1.0))


## How well the crew grip the ground: scales walking acceleration and braking. Ice is slippery.
static func grip() -> float:
	return float(current_def().get("grip", 1.0))


# ---------------------------------------------------------------- the trip
## Planets finished so far (saved), and what the crew carry on to the next one.
static var finished: Array = []
static var carry: Dictionary = {}


static func mark_finished(id: String) -> void:
	if not finished.has(id):
		finished.append(id)


## Start a new trip (back to the first planet): nothing finished, nothing carried.
static func reset_trip() -> void:
	finished = []
	carry = {}
