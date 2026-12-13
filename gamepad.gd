class_name Gamepad
extends RefCounted
## Xbox-style controller support: the button map, free-look, rumble and the on-screen hints.
##
## Layout (Xbox names; PlayStation and Switch pads map the same positions):
##   Left stick  move (analog: a gentle push walks slowly)      L3  bag (sprint has no button yet; the game has no sprint)
##   Right stick free-look, with a response curve               R3  camera: shoulder / third person
##   A jump   B duck / ground pound   Y use (also: place, in build mode)   X skill (as RT)   L3 bag
##   RT skill / tool   LT call the crew   RB next character   LB previous character
##   D-pad left/right  previous / next station   D-pad down  build mode (engineer)   D-pad up  eat a hot meal
##   Start  pause   Back (View)  take off when the mission is done   Back + A / Back + B  quick save / load
## Menus use Godot's built-in ui_* actions, which already include the D-pad, left stick, A (accept) and
## B (back). The bag adds Y (send to the other side) and L3 (split a stack).
##
## Settings (GameSettings): look_sensitivity, stick_deadzone, invert_y, vibration.

## Look speed at full stick, in degrees per second, before the sensitivity multiplier.
const LOOK_DEG_PER_SEC := 150.0
## Response curve: 1 = linear. Above 1 gives fine control near the centre and full speed at the edge.
const LOOK_CURVE := 1.8
## Looking up and down is slower than turning, which is easier on the eyes.
const PITCH_RATIO := 0.7

const ACTION_KEY := {
	"interact": "E", "skill": "Q", "switch_character": "Tab", "switch_character_prev": "Shift+Tab", "quick_save": "F5", "quick_load": "F9", "inventory": "I", "build_mode": "B",
	"eat": "H", "jump": "Space", "duck": "C", "toggle_camera": "V", "call_companions": "F",
	"pause": "Esc", "takeoff": "T", "build_place": "Enter", "build_next": "]", "build_prev": "[",
}
const ACTION_PAD := {
	"interact": "Y", "skill": "RT / X", "switch_character": "RB", "switch_character_prev": "LB", "quick_save": "Back+A", "quick_load": "Back+B", "inventory": "L3", "build_mode": "D-pad Down",
	"eat": "D-pad Up", "jump": "A", "duck": "B", "toggle_camera": "R3", "call_companions": "LT",
	"pause": "Start", "takeoff": "Back", "build_place": "Y", "build_next": "D-pad Right", "build_prev": "D-pad Left",
}

## Help page rows: [what, keyboard and mouse, controller].
const CONTROLS := [
	["Move", "W A S D", "Left stick"],
	["Look", "Right mouse drag", "Right stick"],
	["Jump (tap again: double hop)", "Space", "A"],
	["Duck, long jump, ground pound", "C or Ctrl", "B"],
	["Use skill / tool (hold to keep hitting)", "Q", "RT or X"],
	["Use / open / repair", "E", "Y"],
	["Bag (and split a stack inside it)", "I", "L3 (press left stick)"],
	["Next / previous character", "Tab / Shift+Tab", "RB / LB"],
	["Call the crew", "F", "LT"],
	["Eat a hot meal", "H", "D-pad Up"],
	["Camera: shoulder / third person", "V", "R3 (press right stick)"],
	["Build mode (engineer)", "B", "D-pad Down"],
	["Choose station / place it", "[ ]  /  Enter", "D-pad Left, Right  /  Y"],
	["Inventory: pick up / put down", "Click", "A"],
	["Inventory: send across / split", "Shift+click / right-click", "Y / L3"],
	["Inventory: drop the stack on the ground", "G / middle-click", "R3"],
	["Take off (mission done, at the lander)", "T", "Back (View)"],
	["Pause menu", "Esc", "Start"],
	["Quick save / load", "F5 / F9", "Back+A / Back+B"],
]

## True after the last input came from a controller (drives the on-screen hints).
static var using_pad := false


## Add the controller events to the input actions. Safe to call more than once.
static func register_actions() -> void:
	for a in ["look_left", "look_right", "look_up", "look_down", "pause", "inv_quick", "inv_split", "inv_drop"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	# Left stick: move.
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	# Right stick: look.
	_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	# Face buttons.
	_btn("jump", JOY_BUTTON_A)
	_btn("duck", JOY_BUTTON_B)
	_btn("interact", JOY_BUTTON_Y)
	_btn("build_place", JOY_BUTTON_Y)
	_btn("inv_quick", JOY_BUTTON_Y)
	_btn("skill", JOY_BUTTON_X)                      # X and RT both use the skill; hold to repeat
	_btn("inventory", JOY_BUTTON_LEFT_STICK)         # L3 opens the bag and, inside it, splits a stack
	_btn("inv_split", JOY_BUTTON_LEFT_STICK)
	_btn("inv_drop", JOY_BUTTON_RIGHT_STICK)          # R3 inside the bag drops the stack (it is the camera toggle outside)
	# Shoulders, triggers, stick clicks.
	_btn("switch_character_prev", JOY_BUTTON_LEFT_SHOULDER)       # LB / RB step through the crew (Shift+Tab / Tab)
	_btn("switch_character", JOY_BUTTON_RIGHT_SHOULDER)
	_axis("skill", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis("call_companions", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_btn("toggle_camera", JOY_BUTTON_RIGHT_STICK)
	# D-pad and Start.
	_btn("eat", JOY_BUTTON_DPAD_UP)
	_btn("takeoff", JOY_BUTTON_BACK)
	_btn("build_mode", JOY_BUTTON_DPAD_DOWN)
	_btn("build_prev", JOY_BUTTON_DPAD_LEFT)
	_btn("build_next", JOY_BUTTON_DPAD_RIGHT)
	_key("pause", KEY_ESCAPE)
	_btn("pause", JOY_BUTTON_START)
	_key("inv_quick", KEY_X)
	_key("inv_split", KEY_Z)
	_key("inv_drop", KEY_G)
	# Menus: make sure A accepts and B goes back (Godot's own defaults, added only if missing).
	_btn("ui_accept", JOY_BUTTON_A)
	_btn("ui_cancel", JOY_BUTTON_B)
	_btn("ui_up", JOY_BUTTON_DPAD_UP)
	_btn("ui_down", JOY_BUTTON_DPAD_DOWN)
	_btn("ui_left", JOY_BUTTON_DPAD_LEFT)
	_btn("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_axis("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_axis("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_axis("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("ui_right", JOY_AXIS_LEFT_X, 1.0)
	apply_deadzones()


## Push the dead-zone setting onto the stick actions (triggers keep a fixed, larger one).
static func apply_deadzones() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back", "look_left", "look_right", "look_up", "look_down"]:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, GameSettings.stick_deadzone)
	for a in ["skill", "call_companions"]:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, 0.35)


static func _btn(action: StringName, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


static func _axis(action: StringName, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


static func _key(action: StringName, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	if not InputMap.action_has_event(action, ev):
		InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- free-look
## The right stick after the response curve: x right, y down, each -1..1. Zero inside the dead zone.
static func look_vector() -> Vector2:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var len := v.length()
	if len < 0.001:
		return Vector2.ZERO
	return v / len * pow(minf(len, 1.0), LOOK_CURVE)


## Turn the stick into a look delta in radians for this frame: (yaw to the right, pitch down).
static func look_delta(delta: float) -> Vector2:
	var v := look_vector()
	if v == Vector2.ZERO:
		return Vector2.ZERO
	var rate := deg_to_rad(LOOK_DEG_PER_SEC * GameSettings.look_sensitivity)
	var y := v.y * (-1.0 if GameSettings.invert_y else 1.0)
	return Vector2(v.x * rate * delta, y * rate * PITCH_RATIO * delta)


# ---------------------------------------------------------------- which device, and the hints
## Call with every input event: the hints follow whatever the player touched last.
static func note_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		using_pad = true
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > 0.5:
			using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 3.0:
		using_pad = false


## "[E]" on the keyboard, "(X)" on a controller.
static func hint(action: String) -> String:
	if using_pad:
		return "(%s)" % ACTION_PAD.get(action, "?")
	return "[%s]" % ACTION_KEY.get(action, "?")


## The one-line help at the bottom of the screen.
static func controls_text() -> String:
	if using_pad:
		return "L-stick move | R-stick look | A jump | B duck | RT or X skill | Y use | LB/RB switch | LT call | R3 camera\nL3 bag | D-pad down build (engineer) | D-pad up eat | Back+A/B quick save/load | Start menu"
	return "WASD move | Space jump | C duck | Q skill | Tab switch | E use | V camera | F call | RMB look\nI bag | B build (engineer) | H eat | Esc menu | F5 quick save | F9 quick load"


# ---------------------------------------------------------------- rumble
## A short buzz on every connected controller: `weak` is the high-frequency motor, `strong` the low.
static func rumble(weak: float, strong: float, seconds: float) -> void:
	if not GameSettings.vibration:
		return
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)
