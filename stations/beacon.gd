class_name Beacon
extends Station
## A broken signal beacon out on the lit side. Each one needs a particular crew role and some supplies to
## repair. Repair all five and the dark-side gate (dark_gate.gd) can open. Beacons are placed by
## world_state.gd (not built in build mode) and saved with the other stations.
##
## To add a mission: add an entry to MISSIONS and its id to ORDER. "spot" is [bearing, arc in metres]:
## the bearing is the angle from the lit direction (away from the shadow wall) around the pole.

const MISSIONS := {
	"relay": {"title": "Relay mast", "skill": &"build", "spot": [-0.9, 22.0],
		"blurb": "Bolt the relay mast back together.",
		"need": {"aluminium_strut": 4, "fastener_box": 2}, "reward": {"battery": 1}},
	"power": {"title": "Power cell array", "skill": &"repair", "spot": [0.35, 36.0],
		"blurb": "Rewire the cell array and fit a panel.",
		"need": {"battery": 2, "solar_panel": 1}, "reward": {"battery": 2, "solar_panel": 1}},
	"survey": {"title": "Survey marker", "skill": &"scout", "spot": [1.6, 22.0],
		"blurb": "Climb up and re-aim the dish. Bring a hot meal for the long walk.",
		"need": {"hot_meal": 1}, "reward": {"battery": 1}},
	"sample": {"title": "Sample station", "skill": &"lab", "spot": [-2.0, 20.0],
		"blurb": "Calibrate the sampler with a glow crystal.",
		"need": {"sample_container": 1, "glow_crystal": 1}, "reward": {"solar_panel": 1}},
	"decode": {"title": "Code receiver", "skill": &"experiment", "spot": [2.4, 14.0],
		"blurb": "Feed an ancient chip into the receiver and decode the signal.",
		"need": {"ancient_chip": 1}, "reward": {"battery": 2}},
}
const ORDER := ["relay", "power", "survey", "sample", "decode"]

var mission := "relay"
var fixed := false

var _lamp_mat: StandardMaterial3D
var _beam_mat: StandardMaterial3D
var _glow: OmniLight3D


static func total() -> int:
	return ORDER.size()


func mission_def() -> Dictionary:
	return MISSIONS[mission]


func display_name() -> String:
	return str(MISSIONS[mission]["title"])


func use_skill() -> StringName:
	return MISSIONS[mission]["skill"]


## "4x Aluminium strut, 2x Fastener box"
func need_text() -> String:
	var parts: Array = []
	var need: Dictionary = MISSIONS[mission]["need"]
	for id in need:
		parts.append("%dx %s" % [need[id], Items.display_name(id)])
	return ", ".join(parts)


func prompt_text(user: Astronaut) -> String:
	if fixed:
		return "%s: online" % display_name()
	if not user.role.can(use_skill()):
		return "%s  (only the %s can repair this)" % [display_name(), SKILL_ROLE.get(use_skill(), "crew")]
	return "%s  %s" % [Gamepad.hint("interact"), _action_text(user)]


func _action_text(_user: Astronaut) -> String:
	return "Repair %s  (needs %s)" % [display_name(), need_text()]


func interact(user: Astronaut) -> String:
	if fixed:
		return "%s is already online" % display_name()
	return super.interact(user)


func _operate(user: Astronaut) -> String:
	var need: Dictionary = MISSIONS[mission]["need"]
	var missing: Array = []
	for id in need:
		var have := available(user, id)
		if have < int(need[id]):
			missing.append("%dx %s (have %d)" % [need[id], Items.display_name(id), have])
	if not missing.is_empty():
		return "Missing: " + ", ".join(missing)
	for id in need:
		take(user, id, int(need[id]))
	var reward: Dictionary = MISSIONS[mission]["reward"]
	for id in reward:
		give(user, id, int(reward[id]))
	fixed = true
	Gamepad.rumble(0.4, 0.6, 0.3)
	Sfx.play("chime", self, global_position, 0.0, 1.0, 0.0)
	_refresh()
	var done := 0
	for b in get_tree().get_nodes_in_group("beacons"):
		if b.fixed:
			done += 1
	var gift: Array = []
	for id in reward:
		gift.append("%dx %s" % [reward[id], Items.display_name(id)])
	var msg := "%s online (%d/%d). Salvaged: %s" % [display_name(), done, total(), ", ".join(gift)]
	if done >= total():
		msg += "\nAll beacons online! Light the floodlights near the dark-side line."
	return msg


func save_state() -> Dictionary:
	return {"mission": mission, "fixed": fixed}


func load_state(d: Dictionary) -> void:
	var m := str(d.get("mission", mission))
	if MISSIONS.has(m):
		mission = m
	fixed = bool(d.get("fixed", false))
	_refresh()


func _refresh() -> void:
	var c := Color(0.3, 1.0, 0.5) if fixed else Color(1.0, 0.3, 0.2)
	if _lamp_mat != null:
		_lamp_mat.albedo_color = c
		_lamp_mat.emission = c
	if _beam_mat != null:
		_beam_mat.albedo_color = Color(c.r, c.g, c.b, 0.22 if fixed else 0.35)
	if _glow != null:
		_glow.light_color = c


func _ready() -> void:
	super._ready()
	if not ghost:
		add_to_group("beacons")


func _build() -> void:
	var steel := Role.mat(Color(0.5, 0.53, 0.58), 0.45, 0.6)
	var dark := Role.mat(Color(0.15, 0.17, 0.2), 0.6, 0.4)
	_lamp_mat = Role.mat(Color(1.0, 0.3, 0.2), 0.3)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.3, 0.2)
	_lamp_mat.emission_energy_multiplier = 3.0
	Role.cyl(self, 0.9, 0.3, Vector3(0.0, 0.15, 0.0), dark)                          # base plate
	Role.cyl(self, 0.08, 3.6, Vector3(0.0, 2.0, 0.0), steel, Vector3.ZERO, 0.05)     # mast
	Role.box(self, Vector3(0.7, 0.5, 0.4), Vector3(0.0, 0.55, -0.35), steel)         # control box
	Role.box(self, Vector3(1.1, 0.07, 0.07), Vector3(0.0, 3.1, 0.0), steel)          # cross arm
	Role.box(self, Vector3(0.9, 0.9, 0.06), Vector3(0.0, 2.5, 0.25), dark, Vector3(-20.0, 0.0, 0.0))  # dish
	var lamp := SphereMesh.new()
	lamp.radius = 0.2
	lamp.height = 0.4
	Role.mesh_at(self, lamp, Vector3(0.0, 3.85, 0.0), _lamp_mat)
	# A tall faint beam, so the broken beacons can be spotted from far away.
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.albedo_color = Color(1.0, 0.3, 0.2, 0.35)
	var beam := Role.cyl(self, 0.18, 22.0, Vector3(0.0, 15.0, 0.0), _beam_mat)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0.0, 3.9, 0.0)
	_glow.omni_range = 9.0
	_glow.light_energy = 1.2
	add_child(_glow)
	_solid(Vector3(1.6, 1.0, 1.6), Vector3(0.0, 0.5, 0.0))
	_refresh()
