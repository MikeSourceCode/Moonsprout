class_name ScientistRole
extends Role
## Lab scientist and botanist: experiments, plants. Carries a retractable claw hand, claw-machine style.
## Skill: press to shoot the claw forward; it grabs loose items (and small drones) and reels them in.
## Lab and botany skills are used at stations (see station.gd / build_mode.gd).

var claw: ClawTool
var idle_catches := 0                   # butterflies "caught" in the current idle (tests read it)
var _catch_t := 0.0
var _snap := 0.0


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


# ---------------------------------------------------------------- idle: catching invisible butterflies
const PASTELS := [Color(1.0, 0.7, 0.85), Color(0.7, 0.9, 1.0), Color(1.0, 0.95, 0.6), Color(0.8, 1.0, 0.75), Color(0.85, 0.75, 1.0)]


func idle_begin(_user: Astronaut) -> void:
	idle_catches = 0
	_catch_t = 1.2
	_snap = 0.0


## Looks up, follows something small flying about, reaches for it with the claw hand and snaps: a pastel pop.
func idle_step(user: Astronaut, t: float, delta: float) -> void:
	var m := user.model
	var a := t * 1.6
	m.idle_lean = Vector3(0.26, sin(a * 0.5) * 0.55, 0.0)                     # head back, turning to follow it
	m.idle_arm_r = Vector2(2.45 + 0.35 * sin(a * 2.0), 0.15 + 0.5 * sin(a))
	m.idle_arm_l = Vector2(0.5 + 0.25 * sin(a + 1.0), -0.25)
	_catch_t -= delta
	if _catch_t <= 0.0:
		_catch_t = randf_range(1.8, 2.6)
		_snap = 0.22
		idle_catches += 1
		var up := user.get_up()
		var at: Vector3 = m.tool_tip.global_position if m.tool_tip != null else user.global_position + up * 2.0
		IdleFx.sparkle(user.get_parent(), at, up, PASTELS[randi() % PASTELS.size()])
		Sfx.play("chime", user, at, -16.0, randf_range(1.5, 2.1), 0.05)
	if _snap > 0.0:
		_snap -= delta
		m.idle_arm_r.x += 0.5 * sin(clampf(_snap / 0.22, 0.0, 1.0) * PI)       # the grab
