class_name ExplorerRole
extends Role
## The generalist. Carries a climbing axe and a coil of rope.
## Skill (to come): anchor the rope and climb ledges / crater walls. For now: swing the axe.


func _init() -> void:
	id = &"explorer"
	title = "Explorer"
	tagline = "Generalist - climbing axe & rope"
	accent = Color(1.0, 0.45, 0.1)          # orange suit
	hair = Color(0.85, 0.35, 0.1)         # (art: 0.9, 0.48, 0.1)
	hair_style = "pigtails"
	eye_color = Color(0.55, 0.58, 0.62)
	brow_slope = 0.8
	mouth_down = 0.4
	person = "Vicka Romakhova"
	skin = Color(1.0, 0.906, 0.827)       # matches art/faces/explorer_wrap.png
	face_path = "res://art/faces/explorer.png"
	chest_path = "res://art/chests/explorer.png"
	tool_name = "AXE"
	repeat_on_hold = true
	skills = [&"climb", &"scout", &"cook"]


func build_tool(model: AstronautModel) -> void:
	var steel := mat(Color(0.72, 0.76, 0.82), 0.35, 0.8)
	var wood := mat(Color(0.55, 0.36, 0.2), 0.7)
	var grip := mat(Color(1.0, 0.45, 0.1), 0.6)

	# Ice axe: shaft with a pick on one side and an adze on the other. Built along +Y.
	var axe := Node3D.new()
	axe.name = "climbing_axe"
	cyl(axe, 0.03, 0.78, Vector3(0.0, 0.25, 0.0), wood)
	cyl(axe, 0.036, 0.22, Vector3(0.0, -0.02, 0.0), grip)                       # rubber grip
	box(axe, Vector3(0.05, 0.05, 0.34), Vector3(0.0, 0.66, 0.0), steel)         # head bar
	box(axe, Vector3(0.04, 0.12, 0.04), Vector3(0.0, 0.62, -0.19), steel, Vector3(25.0, 0.0, 0.0))   # curved pick
	box(axe, Vector3(0.04, 0.10, 0.10), Vector3(0.0, 0.69, 0.17), steel)        # adze blade
	var tip := Node3D.new()
	tip.position = Vector3(0.0, 0.62, -0.26)
	axe.add_child(tip)
	model.equip(axe, tip)

	# Rope coil on the back pack.
	var rope := TorusMesh.new()
	rope.inner_radius = 0.10
	rope.outer_radius = 0.21
	rope.rings = 20
	rope.ring_segments = 10
	mesh_at(model.upper, rope, Vector3(0.0, 0.36, 0.43), mat(Color(1.0, 0.78, 0.15), 0.9), Vector3(90.0, 0.0, 0.0))
	cyl(model.upper, 0.016, 0.1, Vector3(0.0, 0.36, 0.43), mat(Color(0.2, 0.2, 0.22)), Vector3(90.0, 0.0, 0.0))   # tie-off strap


func skill_pressed(user: Astronaut) -> void:
	if user.model.play_swing():             # TODO: anchor rope / climb
		Sfx.play("axe_swing", user, user.model.tool_tip.global_position, -4.0)


func on_tool_hit(user: Astronaut) -> void:
	Combat.strike(user, 1.0)
	Sfx.play("axe_hit", user, user.model.tool_tip.global_position, 0.0)
	spark_burst(user.get_parent(), user.model.tool_tip.global_position, user.get_up(), Color(0.9, 0.95, 1.0))


# ---------------------------------------------------------------- idle: throwing axes at the ground
var axes_thrown := 0                    # in the current idle (tests read it)
var _thrown_this_cycle := false


func idle_begin(_user: Astronaut) -> void:
	axes_thrown = 0
	_thrown_this_cycle = false


## Wind up, throw a copy of the axe so it sticks in the ground ahead and fades away, pull the axe out again.
func idle_step(user: Astronaut, t: float, _delta: float) -> void:
	var m := user.model
	var cycle := 1.9
	var p := fmod(t, cycle) / cycle
	if p < 0.05:
		_thrown_this_cycle = false
	if p < 0.4:
		var k := smoothstep(0.0, 0.4, p)
		m.idle_arm_r = Vector2(lerpf(0.3, 2.7, k), 0.0)
		m.idle_lean = Vector3(lerpf(0.0, 0.25, k), 0.0, 0.0)
	elif p < 0.52:
		var k2 := smoothstep(0.4, 0.52, p)
		m.idle_arm_r = Vector2(lerpf(2.7, -0.2, k2), 0.0)
		m.idle_lean = Vector3(lerpf(0.25, -0.3, k2), 0.0, 0.0)
	else:
		var k3 := smoothstep(0.52, 0.8, p)
		m.idle_arm_r = Vector2(lerpf(-0.2, 0.3, k3), 0.0)
		m.idle_lean = Vector3(lerpf(-0.3, 0.0, k3), 0.0, 0.0)
	m.idle_arm_l = Vector2(0.35 + 0.15 * sin(t * 2.0), -0.2)
	if m.tool != null:
		m.tool.visible = not (p >= 0.46 and p < 0.85)                   # the axe is out of the hand until the next one
	if p >= 0.46 and not _thrown_this_cycle and m.tool != null:
		_thrown_this_cycle = true
		axes_thrown += 1
		_throw(user)


func _throw(user: Astronaut) -> void:
	var m := user.model
	var up := user.get_up()
	var facing := SphereWalker.tangent(user.heading, up)
	if facing == Vector3.ZERO:
		facing = SphereWalker.any_tangent(up)
	var side := facing.cross(up)
	var copy := m.tool.duplicate() as Node3D
	copy.visible = true
	var from: Vector3 = m.tool.global_position
	var spot := user.global_position + facing * randf_range(2.6, 3.6) + side * randf_range(-0.7, 0.7)
	var ground := user.moon_center + (spot - user.moon_center).normalized() * 60.0
	IdleFx.thrown_axe(user.get_parent(), copy, from, ground, (ground - user.moon_center).normalized(), facing)
	Sfx.play("axe_swing", user, from, -6.0, 1.2)


func idle_end(user: Astronaut) -> void:
	if user.model.tool != null:
		user.model.tool.visible = true
