class_name Role
extends RefCounted
## Who an astronaut IS: look, tool and skill. One subclass per character (see explorer.gd,
## engineer.gd, scientist.gd). To give a character a new ability, override the hooks below; the
## Astronaut calls them and knows nothing else about the role.
##
## Hooks (all optional):
##   build_tool(model)          attach the tool / gear to the model (called once)
##   skill_pressed(user)        the skill button / key went down (again and again while held, if repeat_on_hold;
##                              it must ignore calls while the last one is still playing)
##   skill_held(user, delta)    every physics step while it is held
##   skill_released(user)       the button / key came up
##   on_tool_hit(user)          the swing animation reached its strike frame
##   can(skill_id)              capability check, e.g. interactables asking "can this one repair?"

var id: StringName = &"role"
var title := "Astronaut"
var tagline := ""                       # one line for the HUD
var accent := Color(0.2, 0.45, 0.95)    # suit trim colour
var hair := Color(0.1, 0.1, 0.1)
var person := ""                        # the character's name, shown in the HUD
var skin := Color(1.0, 0.87, 0.75)      # head colour (matches the portrait)
var hair_style := "short"               # "wavy", "bob", "short" or "pigtails" (hair_styles.gd)
var eye_color := Color(0.3, 0.3, 0.35)  # printed-face iris colour
var brow_slope := 0.6                   # 0 calm .. 1 stern
var mouth_down := 0.5                   # 0 flat .. 1 frown
var face_path := ""                     # portrait cropped for the face, art/faces/<role>.png
var chest_path := ""                    # suit front, art/chests/<role>.png
var tool_name := "Tool"                 # label of the on-screen skill button
var repeat_on_hold := false             # holding the skill re-triggers skill_pressed (swing again, fire again)
var skills: Array[StringName] = []      # capabilities, e.g. &"build", &"climb", &"lab"


func can(skill_id: StringName) -> bool:
	return skills.has(skill_id)


func build_tool(_model: AstronautModel) -> void:
	pass


func skill_pressed(_user: Astronaut) -> void:
	pass


func skill_held(_user: Astronaut, _delta: float) -> void:
	pass


func skill_released(_user: Astronaut) -> void:
	pass


func on_tool_hit(_user: Astronaut) -> void:
	pass


## Idle action: after IDLE_AFTER seconds of standing still, the character does something silly until the
## player moves again. idle_step(user, t, delta) runs every frame with t = seconds since it began and sets
## user.model.idle_arm_l / idle_arm_r / idle_lean (the model blends them in); idle_begin and idle_end bracket it.
func idle_begin(_user: Astronaut) -> void:
	pass


func idle_step(_user: Astronaut, _t: float, _delta: float) -> void:
	pass


func idle_end(_user: Astronaut) -> void:
	pass


# ---------------------------------------------------------------- helpers for building tools
static func mat(color: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if metal >= 0.5:
		SuitTextures.apply(m, "metal", 4.0)        # steel tools, tanks and fittings
	return m


static func mesh_at(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh_at(parent, m, pos, material, rot_deg)


static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, rot_deg := Vector3.ZERO, top_radius := -1.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = 16
	m.rings = 1
	return mesh_at(parent, m, pos, material, rot_deg)


## Little yellow spark burst at a world position (hammer strikes, axe chips). Frees itself.
static func spark_burst(world: Node, at: Vector3, up: Vector3, color := Color(1.0, 0.8, 0.3)) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = up
	pm.spread = 70.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.0
	pm.gravity = -up * 4.0
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color.r, color.g * 0.5, 0.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	var bit := SphereMesh.new()
	bit.radius = 0.025
	bit.height = 0.05
	bit.radial_segments = 6
	bit.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bit.material = m
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.process_material = pm
	p.draw_pass_1 = bit
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
