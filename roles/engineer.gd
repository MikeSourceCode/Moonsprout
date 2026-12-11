class_name EngineerRole
extends Role
## The builder. Fixes and builds things, carries a hammer.
## Skill (to come): repair broken equipment, assemble modules. For now: swing the hammer.


func _init() -> void:
	id = &"engineer"
	title = "Engineer"
	tagline = "Builder & fixer - hammer"
	accent = Color(0.2, 0.45, 0.95)         # blue suit trim
	hair = Color(0.08, 0.08, 0.08)
	tool_name = "HAMMER"
	skills = [&"build", &"repair"]


func build_tool(model: AstronautModel) -> void:
	var steel := mat(Color(0.35, 0.37, 0.42), 0.4, 0.8)
	var wood := mat(Color(0.6, 0.4, 0.22), 0.7)
	var yellow := mat(Color(1.0, 0.82, 0.1), 0.6)

	# Claw hammer built along +Y.
	var hammer := Node3D.new()
	hammer.name = "hammer"
	cyl(hammer, 0.033, 0.7, Vector3(0.0, 0.22, 0.0), wood)
	cyl(hammer, 0.04, 0.2, Vector3(0.0, -0.02, 0.0), yellow)                    # grip
	box(hammer, Vector3(0.12, 0.13, 0.30), Vector3(0.0, 0.62, 0.0), steel)      # head
	box(hammer, Vector3(0.09, 0.07, 0.13), Vector3(0.0, 0.62, 0.2), steel, Vector3(-20.0, 0.0, 0.0))   # claw
	var tip := Node3D.new()
	tip.position = Vector3(0.0, 0.62, -0.17)
	hammer.add_child(tip)
	model.equip(hammer, tip)

	# Tool pouch on the hip.
	box(model.body, Vector3(0.16, 0.18, 0.12), Vector3(0.33, 0.66, 0.0), mat(Color(0.45, 0.3, 0.15), 0.9))


func skill_pressed(user: Astronaut) -> void:
	user.model.play_swing()                 # TODO: repair / build


func on_tool_hit(user: Astronaut) -> void:
	Combat.strike(user, 2.0)
	spark_burst(user.get_parent(), user.model.tool_tip.global_position, user.get_up(), Color(1.0, 0.75, 0.25))
