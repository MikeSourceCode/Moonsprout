class_name EngineerRole
extends Role
## The builder. Fixes and builds things, carries a blowtorch (and a hammer on the belt).
## Skill: hold to fire the torch (a weapon). Build mode (key B) is handled by BuildMode; the
## engineer is the only one who can use it, see can(&"build").

var _flame: MeshInstance3D
var _glow: OmniLight3D
var _t := 0.0
var _snd: AudioStreamPlayer3D           # the hiss of the flame while the skill is held


func _init() -> void:
	id = &"engineer"
	title = "Engineer"
	tagline = "Builder & fixer - blowtorch"
	accent = Color(0.2, 0.45, 0.95)         # blue suit trim
	hair = Color(0.08, 0.08, 0.08)       # (art: 0.1, 0.3, 0.75)
	hair_style = "bob"
	eye_color = Color(0.2, 0.65, 0.4)
	brow_slope = 0.6
	mouth_down = 0.6
	person = "Lena Kowalski"
	skin = Color(1.0, 0.906, 0.827)       # matches art/faces/engineer_wrap.png
	face_path = "res://art/faces/engineer.png"
	chest_path = "res://art/chests/engineer.png"
	tool_name = "TORCH"
	skills = [&"build", &"repair"]


func build_tool(model: AstronautModel) -> void:
	var dark := mat(Color(0.2, 0.21, 0.24), 0.5, 0.5)
	var brass := mat(Color(0.8, 0.6, 0.2), 0.35, 0.9)
	var red := mat(Color(0.85, 0.2, 0.15), 0.6)

	# Hand torch built along +Y: handle, valve, barrel and nozzle.
	var torch := Node3D.new()
	torch.name = "blowtorch"
	cyl(torch, 0.035, 0.24, Vector3(0.0, 0.0, 0.0), dark)                       # handle
	cyl(torch, 0.05, 0.3, Vector3(0.0, 0.26, 0.0), brass)                       # barrel
	cyl(torch, 0.025, 0.12, Vector3(0.0, 0.47, 0.0), dark, Vector3.ZERO, 0.045) # nozzle (tapers)
	box(torch, Vector3(0.05, 0.05, 0.05), Vector3(0.0, 0.12, 0.06), red)        # valve knob
	var tip := Node3D.new()
	tip.position = Vector3(0.0, 0.55, 0.0)
	torch.add_child(tip)

	# Flame: an emissive cone (hidden until used) plus a warm glow.
	var cone := CylinderMesh.new()
	cone.bottom_radius = 0.075
	cone.top_radius = 0.0
	cone.height = 0.55
	cone.radial_segments = 10
	cone.rings = 1
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0.75, 0.92, 1.0)
	fm.emission_enabled = true
	fm.emission = Color(0.4, 0.7, 1.0)
	fm.emission_energy_multiplier = 5.0
	_flame = mesh_at(tip, cone, Vector3(0.0, 0.27, 0.0), fm)
	_flame.visible = false
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.6, 0.75, 1.0)
	_glow.omni_range = 5.0
	_glow.light_energy = 2.5
	_glow.shadow_enabled = false
	_glow.position = Vector3(0.0, 0.2, 0.0)
	_glow.visible = false
	tip.add_child(_glow)
	model.equip(torch, tip)

	# Gas tank on the back pack.
	cyl(model.upper, 0.085, 0.42, Vector3(-0.17, 0.34, 0.43), mat(Color(0.75, 0.78, 0.82), 0.4, 0.6))
	cyl(model.upper, 0.088, 0.06, Vector3(-0.17, 0.50, 0.43), red)

	# The hammer hangs on the hip: it is what build mode swings.
	var steel := mat(Color(0.35, 0.37, 0.42), 0.4, 0.8)
	box(model.body, Vector3(0.16, 0.18, 0.12), Vector3(0.33, 0.66, 0.0), SuitTextures.apply(mat(Color(0.45, 0.3, 0.15), 0.9), "leather", 8.0))   # leather pouch
	cyl(model.body, 0.025, 0.4, Vector3(0.38, 0.5, 0.05), mat(Color(0.6, 0.4, 0.22), 0.7))
	box(model.body, Vector3(0.1, 0.09, 0.2), Vector3(0.38, 0.7, 0.05), steel)


func skill_pressed(user: Astronaut) -> void:
	user.model.set_holding(true)
	_flame.visible = true
	_glow.visible = true
	if _snd == null or not is_instance_valid(_snd):
		_snd = Sfx.loop("torch_loop", _flame)
	_snd.volume_db = -3.0
	_snd.play()


func skill_held(user: Astronaut, delta: float) -> void:
	Combat.strike(user, 1.0 * delta, 1.6)          # the torch burns 1 HP per second
	_t += delta
	var flicker := 1.0 + 0.18 * sin(_t * 47.0) + 0.1 * sin(_t * 23.0)
	_flame.scale = Vector3(1.0, flicker, 1.0)
	_glow.light_energy = 2.2 + 0.6 * sin(_t * 31.0)


func skill_released(user: Astronaut) -> void:
	user.model.set_holding(false)
	_flame.visible = false
	_glow.visible = false
	if _snd != null and is_instance_valid(_snd):
		_snd.stop()


# ---------------------------------------------------------------- idle: singing into the blowtorch
var notes_sung := 0                     # in the current idle (tests read it)
var _note_t := 0.0
var _tool_rot := Vector3.ZERO
const NOTE_COLOURS := [Color(1.0, 0.4, 0.5), Color(1.0, 0.8, 0.2), Color(0.4, 0.85, 1.0), Color(0.6, 1.0, 0.5), Color(0.85, 0.55, 1.0)]


func idle_begin(user: Astronaut) -> void:
	notes_sung = 0
	_note_t = 0.2
	if user.model.tool != null:
		_tool_rot = user.model.tool.rotation_degrees


## The blowtorch becomes a microphone: free hand in the air, swaying, and music notes float up (no sound).
func idle_step(user: Astronaut, t: float, delta: float) -> void:
	var m := user.model
	m.idle_arm_r = Vector2(1.95 + 0.06 * sin(t * 5.0), -0.15)
	m.idle_arm_l = Vector2(2.9 + 0.25 * sin(t * 3.0), -0.7)
	m.idle_lean = Vector3(0.12 + 0.05 * sin(t * 2.0), 0.18 * sin(t * 1.3), 0.12 * sin(t * 2.6))
	if m.tool != null:
		m.tool.rotation_degrees = m.tool.rotation_degrees.lerp(Vector3(-165.0, 0.0, 0.0), 1.0 - exp(-8.0 * delta))
	_note_t -= delta
	if _note_t <= 0.0:
		_note_t = randf_range(0.45, 0.8)
		notes_sung += 1
		var up := user.get_up()
		var side := SphereWalker.tangent(user.heading, up).cross(up)
		IdleFx.note(user.get_parent(), user.global_position + up * 1.95 + side * randf_range(-0.25, 0.25), up, NOTE_COLOURS[randi() % NOTE_COLOURS.size()])


func idle_end(user: Astronaut) -> void:
	if user.model.tool != null:
		user.model.tool.rotation_degrees = _tool_rot
