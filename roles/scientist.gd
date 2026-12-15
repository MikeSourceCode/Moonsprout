class_name ScientistRole
extends Role
## Lab scientist and botanist: experiments, plants. Carries a retractable claw hand, claw-machine style.
## Skill: press to shoot the claw forward; it grabs loose items (and small drones) and reels them in.
## Lab and botany skills are used at stations (see station.gd / build_mode.gd).

var claw: ClawTool


func _init() -> void:
	id = &"scientist"
	title = "Scientist"
	tagline = "Lab & botany - claw hand"
	accent = Color(0.2, 0.75, 0.35)         # green suit trim
	hair = Color(0.35, 0.2, 0.1)         # (art: 0.06, 0.06, 0.08)
	hair_style = "short"
	eye_color = Color(0.85, 0.55, 0.15)
	brow_slope = 0.5
	mouth_down = 0.0
	person = "Rafael Ortega"
	skin = Color(0.976, 0.827, 0.722)       # matches the skin of art/faces/scientist_wrap.png
	face_path = "res://art/faces/scientist.png"
	chest_path = "res://art/chests/scientist.png"
	tool_name = "CLAW"
	repeat_on_hold = true
	skills = [&"lab", &"botany", &"experiment"]


func build_tool(model: AstronautModel) -> void:
	claw = ClawTool.new()
	claw.name = "claw"
	var tip := claw.build()
	model.equip(claw, tip)

	# Winch pack on the back where the cable reel lives.
	var grey := mat(Color(0.75, 0.78, 0.82), 0.4, 0.6)
	box(model.upper, Vector3(0.3, 0.3, 0.14), Vector3(-0.15, 0.36, 0.43), grey)
	cyl(model.upper, 0.09, 0.12, Vector3(-0.15, 0.36, 0.53), mat(Color(0.2, 0.75, 0.35), 0.5), Vector3(90.0, 0.0, 0.0))


func skill_pressed(user: Astronaut) -> void:
	claw.fire(user)
