class_name ScientistRole
extends Role
## Lab scientist and botanist: experiments, plants. Carries a blowtorch with a gas tank.
## Skill (to come): lab work, planting, experiments. For now: hold to fire the torch.

var _flame: MeshInstance3D
var _glow: OmniLight3D
var _t := 0.0


func _init() -> void:
	id = &"scientist"
	title = "Scientist"
	tagline = "Lab & botany - blowtorch"
	accent = Color(0.2, 0.75, 0.35)         # green suit trim
	hair = Color(0.35, 0.2, 0.1)
	tool_name = "TORCH"
	skills = [&"lab", &"botany", &"experiment"]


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


func skill_pressed(user: Astronaut) -> void:
	user.model.set_holding(true)
	_flame.visible = true
	_glow.visible = true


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
