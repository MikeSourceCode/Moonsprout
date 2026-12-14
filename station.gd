class_name Station
extends Node3D
## Base class of everything the crew can build and operate: Lab, Galley, Hydroponic bed, Floodlight.
## A station:
##   - is built by the ENGINEER in build mode (build_mode.gd), paid for from the ship's inventory
##   - is OPERATED by a particular skill (use_skill): the Lab by the scientist, the Galley by the
##     explorer, the bed by the scientist (botany), the floodlight by the engineer
##   - can be saved and restored (save_state / load_state, collected by world_state.gd)
## To add a station: write stations/<name>.gd extending Station, add it to RECIPES and PATHS below.

const INTERACT_RADIUS := 4.0
const GRID_R := 60.0

## What can be built. "cost" is paid from the ship's inventory. "unlock": must be researched first.
const RECIPES := {
	"lab": {"name": "Lab", "blurb": "Research rare finds. Built by the Engineer, run by the Scientist.",
		"cost": {"aluminium_strut": 12, "solar_panel": 1, "fastener_box": 4, "sealant_tube": 2, "battery": 2}},
	"galley": {"name": "Galley", "blurb": "Cook hot meals. Built by the Engineer, run by the Explorer.",
		"cost": {"aluminium_strut": 8, "fastener_box": 3, "sealant_tube": 1, "battery": 1, "water_tank": 1}},
	"hydro_bed": {"name": "Hydroponic bed", "blurb": "Grow sprouts from seed trays. Run by the Scientist.",
		"cost": {"aluminium_strut": 6, "water_tank": 1, "filter_cartridge": 1, "sealant_tube": 1}},
	"floodlight": {"name": "Floodlight", "blurb": "Lights up the dark. Comes with a charged battery; feed it more to keep it lit.",
		"cost": {"scrap": 6, "solar_panel": 1, "battery": 1}},
}
const PATHS := {
	"lab": "res://stations/lab.gd", "galley": "res://stations/galley.gd",
	"hydro_bed": "res://stations/hydro_bed.gd", "floodlight": "res://stations/floodlight.gd",
	"beacon": "res://stations/beacon.gd",          # placed by the world (missions), not buildable
}
## Who can do what, for the "only the X can do this" message.
const SKILL_ROLE := {&"lab": "Scientist", &"botany": "Scientist", &"cook": "Explorer", &"build": "Engineer", &"repair": "Engineer",
	&"scout": "Explorer", &"climb": "Explorer", &"experiment": "Scientist"}

var kind := ""
var moon_center := Vector3.ZERO
var ghost := false
var facing := Vector3.FORWARD          # which way the front points (a tangent)
var _body: StaticBody3D


static func recipe_ids() -> Array:
	return RECIPES.keys()


static func create(station_kind: String) -> Station:
	if not PATHS.has(station_kind):
		return null
	var s: Station = load(PATHS[station_kind]).new()
	s.kind = station_kind
	return s


## Put it on the ground at `at`, front facing `face` (any direction, made tangent).
func place_at(at: Vector3, face: Vector3) -> void:
	var up := (at - moon_center).normalized()
	var f := SphereWalker.tangent(face, up)
	if f == Vector3.ZERO:
		f = SphereWalker.any_tangent(up)
	facing = f
	global_transform = Transform3D(Basis(f.cross(up), up, -f), moon_center + up * GRID_R)


# ---------------------------------------------------------------- to override
func use_skill() -> StringName:
	return &"build"


func display_name() -> String:
	return str(RECIPES[kind]["name"])


## What the HUD prompt says when the user is close.
func prompt_text(user: Astronaut) -> String:
	if not user.role.can(use_skill()):
		return "%s  (only the %s can operate this)" % [display_name(), SKILL_ROLE.get(use_skill(), "crew")]
	return "%s  %s" % [Gamepad.hint("interact"), _action_text(user)]


func _action_text(_user: Astronaut) -> String:
	return "Use " + display_name()


## Called when the user presses E next to it. Returns a message for the toast.
func interact(user: Astronaut) -> String:
	if not user.role.can(use_skill()):
		return "Only the %s can operate the %s" % [SKILL_ROLE.get(use_skill(), "crew"), display_name()]
	return _operate(user)


func _operate(_user: Astronaut) -> String:
	return ""


func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	pass


func _build() -> void:
	pass


# ---------------------------------------------------------------- shared
func _ready() -> void:
	_build()
	if not ghost:
		add_to_group("stations")


func _toast(text: String) -> void:
	get_tree().call_group("hud", "show_toast", text)


func _ship() -> Inventory:
	var l := get_tree().get_nodes_in_group("lander")
	return l[0].inventory if not l.is_empty() else null


func _world() -> Node:
	var w := get_tree().get_nodes_in_group("world_state")
	return w[0] if not w.is_empty() else null


## How many of `id` the ship plus the user's bag hold.
func available(user: Astronaut, id: String) -> int:
	var n := user.inventory.count_of(id)
	var ship := _ship()
	if ship != null:
		n += ship.count_of(id)
	return n


## Take `n` of `id` (ship first, then the bag). False and nothing taken if there is not enough.
func take(user: Astronaut, id: String, n: int) -> bool:
	if available(user, id) < n:
		return false
	var ship := _ship()
	var left := n
	if ship != null:
		left -= ship.remove(id, left)
	if left > 0:
		user.inventory.remove(id, left)
	return true


## Give items to the user; whatever does not fit goes to the ship, then is lost on the ground as a pickup.
func give(user: Astronaut, id: String, n: int) -> void:
	var left := user.inventory.add(id, n)
	var ship := _ship()
	if left > 0 and ship != null:
		left = ship.add(id, left)
	if left > 0:
		Pickup.spawn(get_parent(), id, left, global_position + facing * 2.5)


## A solid box so nobody walks through it. Not for ghosts.
func _solid(size: Vector3, pos: Vector3) -> void:
	if ghost:
		return
	if _body == null:
		_body = StaticBody3D.new()
		add_child(_body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	_body.add_child(cs)


## Turn it into a see-through preview: valid = green, invalid = red.
func set_ghost_look(valid: bool) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.2, 1.0, 0.4, 0.45) if valid else Color(1.0, 0.25, 0.2, 0.45)
	_apply_ghost(self, m)


func _apply_ghost(n: Node, m: Material) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = m
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif c is Light3D or c is GPUParticles3D:
			(c as Node3D).visible = false
		_apply_ghost(c, m)
