class_name AstronautModel
extends Node3D
## Procedural LEGO-like astronaut built from primitives. ~1.83 m tall, faces -Z,
## feet at the node origin. Call build() once, then set_pose() every frame.

## Emitted each time a foot plants while walking (left = the character's left foot).
signal footstep(left: bool)
signal tool_hit                  # the swing reached its strike frame (see play_swing)

const UPPER := 0.32          # thigh length
const LOWER := 0.32          # shin + boot length
const HIP_Y := 0.64
const SWING := 0.55          # walk swing amplitude (rad)
const STEP_RATE := 11.0      # rad/s of the walk phase at speed_ratio 1
const DUCK_HIP := 1.2        # thigh angle when fully ducked
const DUCK_KNEE := 2.34      # knee bend when fully ducked
const DUCK_LEAN := 0.55      # torso lean when fully ducked
const POSE_SMOOTH := 14.0

var body: Node3D             # vertical offset (keeps the lowest foot on the ground)
var upper: Node3D            # torso pivot at the hips (lean)
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var knee_l: Node3D
var knee_r: Node3D

var tool: Node3D             # what the right hand holds (set by equip)
var tool_tip: Node3D         # the working end of the tool, in world space for sparks and hits

const SWING_TIME := 0.55
const SWING_HIT_AT := 0.5     # fraction of the swing at which tool_hit fires
var _swing_t := -1.0          # <0 = not swinging
var _hit_fired := false
var _holding := 0.0           # 0..1 how far the right arm is raised for a held tool (blowtorch)
var _holding_goal := false

var trick: StringName = &""    # "", "tuck", "dive", "pound": set by the walker every frame
var _hold_angle := 0.55
# Idle actions (see Role.idle_step): a role fills these in and the model blends the pose in by idle_w.
var idle_w := 0.0                        # 0 = normal pose .. 1 = the idle pose
var idle_arm_l := Vector2.ZERO           # shoulder pitch (x) and spread (z) of the left arm
var idle_arm_r := Vector2.ZERO
var idle_lean := Vector3.ZERO            # torso: x back-lean (+) / forward (-), y turn, z tilt
# Selfie poses (selfie_mode.gd): blended in by _selfie_k on top of everything else.
var selfie_on := false
var selfie_arm_l := Vector2.ZERO         # shoulder pitch (x) and spread (z, negative = out for the left arm)
var selfie_arm_r := Vector2.ZERO
var selfie_leg_l := Vector3.ZERO         # hip pitch, knee bend (negative = shin back), hip spread
var selfie_leg_r := Vector3.ZERO
var selfie_lean := Vector3.ZERO
var selfie_hop := 0.0                    # lifts the whole body (a little jump)
var _selfie_k := 0.0
var _peace: Array[Node3D] = []
var _suit_mat: StandardMaterial3D
var _glove_mat: StandardMaterial3D
var _suit_base := Color(0.93, 0.94, 0.96)
var _glove_base := Color(0.58, 0.60, 0.64)
var _hat: Node3D
var _blades: Node3D
var hat_id := ""
var _tuck_w := 0.0
var _dive_w := 0.0
var _pound_w := 0.0
var _phase := 0.0
var _swing := 0.0
var _air := 0.0
var _duck := 0.0


## `look` (all optional): "skin" Color of the head, "hair_style" ("wavy", "bob", "short", "pigtails"), "eye" Color,
## "brow_slope", "mouth_down" for the printed face, "face" / "chest" Texture2D for the old portrait art.
## Everything is glossy moulded plastic with chamfered edges: sculpted hair, a printed face, a raised chest
## control panel, a collar ring, knee pads, elbow bands and C-shaped clip hands.
func build(accent: Color, hair: Color, look: Dictionary = {}) -> void:
	var white := _plastic(_suit_base)
	_suit_mat = white
	_glove_mat = _plastic(_glove_base)
	var gray := _plastic(Color(0.58, 0.60, 0.64))
	var light_gray := _plastic(Color(0.78, 0.80, 0.83))
	var accent_m := _plastic(accent)
	var skin_m := _plastic(look.get("skin", Color(1.0, 0.82, 0.1)), 0.35)
	var hair_m := _plastic(hair, 0.3)

	body = Node3D.new()
	body.name = "body"
	add_child(body)

	# Hips and legs
	_box(body, Vector3(0.62, 0.14, 0.34), Vector3(0.0, 0.70, 0.0), gray)
	leg_l = _make_leg(-0.15, white, gray, "leg_l")
	leg_r = _make_leg(0.15, white, gray, "leg_r")
	knee_l = leg_l.get_node("knee") as Node3D
	knee_r = leg_r.get_node("knee") as Node3D

	# Torso pivot (everything above the hips)
	upper = Node3D.new()
	upper.name = "upper"
	upper.position = Vector3(0.0, 0.70, 0.0)
	body.add_child(upper)

	_box(upper, Vector3(0.64, 0.55, 0.34), Vector3(0.0, 0.345, 0.0), white)         # torso
	if look.has("chest"):
		var chest_m := _mat(Color.WHITE, 0.8)
		chest_m.albedo_texture = look["chest"]
		var chest := QuadMesh.new()
		chest.size = Vector2(0.62, 0.53)
		var chest_mi := _mesh(upper, chest, Vector3(0.0, 0.345, -0.172), chest_m)
		chest_mi.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		chest_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_chest_panel(accent, gray)
	# Backpack with two little tanks
	_box(upper, Vector3(0.50, 0.45, 0.20), Vector3(0.0, 0.34, 0.27), light_gray)
	for sx in [-1.0, 1.0]:
		_cyl(upper, 0.055, 0.34, Vector3(sx * 0.14, 0.34, 0.39), gray)
		_cyl(upper, 0.045, 0.03, Vector3(sx * 0.14, 0.52, 0.39), accent_m)

	# Collar ring
	_cyl(upper, 0.24, 0.05, Vector3(0.0, 0.645, 0.0), gray, Vector3.ZERO, 32)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.20
	ring.outer_radius = 0.275
	ring.rings = 32
	ring.ring_segments = 10
	_mesh(upper, ring, Vector3(0.0, 0.67, 0.0), gray).scale = Vector3(1.0, 0.6, 1.0)

	# Head (skin-coloured moulded plastic) with a printed face
	_cyl(upper, 0.20, 0.30, Vector3(0.0, 0.77, 0.0), skin_m, Vector3.ZERO, 48)
	if look.has("face_wrap"):
		# your own picture of a face (art/faces/<role>_wrap.png), wrapped round the front of the head
		# the band is as wide as the picture's shape needs, so it is never stretched
		var tex: Texture2D = look["face_wrap"]
		var hh := SuitPrints.FACE_HALF_H * SuitPrints.WRAP_SCALE
		var span := clampf(rad_to_deg(tex.get_width() / float(tex.get_height()) * hh / 0.204), 15.0, 75.0)
		var wrap := _mesh(upper, ToyMesh.curved_strip(0.204, hh, span, 28), Vector3(0.0, 0.762, 0.0), _print_material(tex))
		wrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif look.has("face"):
		var face := QuadMesh.new()
		face.size = Vector2(0.30, 0.30)
		var face_mi := _mesh(upper, face, Vector3(0.0, 0.77, -0.206), _face_material(look["face"]))
		face_mi.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		face_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var brow_c := hair.darkened(0.35)
		var tex := SuitPrints.face(look.get("eye", Color(0.3, 0.3, 0.35)), brow_c,
				look.get("brow_slope", 0.6), look.get("mouth_down", 0.5))
		var strip := _mesh(upper, ToyMesh.curved_strip(0.204, SuitPrints.FACE_HALF_H, SuitPrints.FACE_SPAN_DEG, 24), Vector3(0.0, 0.78, 0.0), _print_material(tex))
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Sculpted hair
	HairStyles.build(look.get("hair_style", "short"), upper, hair_m)

	# Helmet glass: a faint bubble
	var glass := SphereMesh.new()
	glass.radius = 0.32
	glass.height = 0.64
	glass.radial_segments = 48
	glass.rings = 24
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.75, 0.88, 1.0, 0.13)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.02
	glass_mat.metallic = 0.3
	glass_mat.metallic_specular = 1.0
	glass_mat.rim_enabled = true               # faint bright edge, like a curved visor
	glass_mat.rim = 0.6
	var glass_mi := _mesh(upper, glass, Vector3(0.0, 0.81, 0.0), glass_mat)
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Arms
	arm_l = _make_arm(-0.40, white, gray, accent_m, "arm_l")
	arm_r = _make_arm(0.40, white, gray, accent_m, "arm_r")


## The raised grey control panel on the chest, with the printed plate on its face and a few real
## little buttons that stand proud of it.
func _chest_panel(accent: Color, frame: Material) -> void:
	_box(upper, Vector3(0.41, 0.35, 0.03), Vector3(0.0, 0.38, -0.185), frame)
	var plate := QuadMesh.new()
	plate.size = Vector2(0.38, 0.332)
	var pm := _mesh(upper, plate, Vector3(0.0, 0.38, -0.2012), _print_material(SuitPrints.chest_panel(accent)))
	pm.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Two buttons that really stick out (yellow, and the accent colour)
	_cyl(upper, 0.022, 0.02, Vector3(-0.0889, 0.449, -0.2105), _plastic(Color(1.0, 0.8, 0.1)), Vector3(90.0, 0.0, 0.0), 20)
	_cyl(upper, 0.021, 0.02, Vector3(-0.059, 0.285, -0.2105), _plastic(accent.lightened(0.1)), Vector3(90.0, 0.0, 0.0), 20)


## speed_ratio: 0..1 (1 = full walk speed). Limb swing speed and size follow it.
## airborne: arms up, legs tucked. duck_amount: 0..1 crouch.
func set_pose(speed_ratio: float, airborne: bool, duck_amount: float, delta: float) -> void:
	if body == null:
		return
	var k := 1.0 - exp(-POSE_SMOOTH * delta)
	var sr := clampf(speed_ratio, 0.0, 1.3)
	_swing = lerpf(_swing, sr, k)
	_air = lerpf(_air, 1.0 if airborne else 0.0, k)
	_duck = lerpf(_duck, clampf(duck_amount, 0.0, 1.0), k)
	var prev_phase := _phase
	_phase = fposmod(_phase + delta * sr * STEP_RATE, TAU)
	if _swing > 0.25 and _air < 0.5 and _duck < 0.5:
		if _crossed(prev_phase, _phase, PI * 0.5):
			footstep.emit(true)        # left leg is at its forward extreme: heel strike
		if _crossed(prev_phase, _phase, PI * 1.5):
			footstep.emit(false)

	var ext_l := _pose_leg(leg_l, knee_l, _phase)
	var ext_r := _pose_leg(leg_r, knee_r, _phase + PI)
	# Keep the lowest foot on the ground (this is what makes the crouch drop the body).
	var pin := maxf(ext_l, ext_r) - (UPPER + LOWER)
	body.position.y = lerpf(pin, 0.0, _air)
	upper.rotation.x = -DUCK_LEAN * _duck

	var arm_amp := 0.6 * _swing
	arm_l.rotation.x = lerpf(sin(_phase + PI) * arm_amp, 2.4, _air) + 0.5 * _duck
	arm_r.rotation.x = lerpf(sin(_phase) * arm_amp, 2.4, _air) + 0.5 * _duck
	arm_l.rotation.z = -0.5 * _air
	arm_r.rotation.z = 0.5 * _air
	_apply_tricks(delta)
	_apply_tool_arm(delta)
	if idle_w > 0.001:
		arm_l.rotation.x = lerpf(arm_l.rotation.x, idle_arm_l.x, idle_w)
		arm_l.rotation.z = lerpf(arm_l.rotation.z, idle_arm_l.y, idle_w)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, idle_arm_r.x, idle_w)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, idle_arm_r.y, idle_w)
		upper.rotation = Vector3(lerpf(upper.rotation.x, idle_lean.x, idle_w), lerpf(upper.rotation.y, idle_lean.y, idle_w), lerpf(upper.rotation.z, idle_lean.z, idle_w))
	elif upper.rotation.y != 0.0 or upper.rotation.z != 0.0:
		upper.rotation.y = 0.0
		upper.rotation.z = 0.0
	_apply_selfie(delta)


func _apply_selfie(delta: float) -> void:
	var was := _selfie_k
	_selfie_k = move_toward(_selfie_k, 1.0 if selfie_on else 0.0, delta * 5.0)
	if _selfie_k <= 0.0:
		if was > 0.0:
			leg_l.rotation.z = 0.0
			leg_r.rotation.z = 0.0
			upper.rotation = Vector3.ZERO
		return
	var w := smoothstep(0.0, 1.0, _selfie_k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, selfie_arm_l.x, w)
	arm_l.rotation.z = lerpf(arm_l.rotation.z, selfie_arm_l.y, w)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, selfie_arm_r.x, w)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, selfie_arm_r.y, w)
	leg_l.rotation.x = lerpf(leg_l.rotation.x, selfie_leg_l.x, w)
	knee_l.rotation.x = lerpf(knee_l.rotation.x, selfie_leg_l.y, w)
	leg_l.rotation.z = lerpf(leg_l.rotation.z, selfie_leg_l.z, w)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, selfie_leg_r.x, w)
	knee_r.rotation.x = lerpf(knee_r.rotation.x, selfie_leg_r.y, w)
	leg_r.rotation.z = lerpf(leg_r.rotation.z, selfie_leg_r.z, w)
	upper.rotation = upper.rotation.lerp(selfie_lean, w)
	body.position.y = lerpf(body.position.y, selfie_hop, w)


## Two little fingers in a V on each hand (the peace sign). They hang along the arm, so they point up when the arm is raised.
func set_peace(on: bool) -> void:
	if _peace.is_empty():
		var skin := _plastic(Color(0.95, 0.95, 0.97))
		for arm in [arm_l, arm_r]:
			var v := Node3D.new()
			v.position = Vector3(0.0, -0.60, -0.04)
			arm.add_child(v)
			for sgn in [-1.0, 1.0]:
				var f := _box(v, Vector3(0.035, 0.17, 0.04), Vector3(sgn * 0.035, -0.09, 0.0), skin)
				f.rotation.z = -sgn * 0.22
			_peace.append(v)
	for v in _peace:
		v.visible = on


## Jump-trick poses, blended in and out smoothly on top of the normal pose.
func _apply_tricks(delta: float) -> void:
	var k := 1.0 - exp(-18.0 * delta)
	_tuck_w = lerpf(_tuck_w, 1.0 if trick == &"tuck" else 0.0, k)
	_dive_w = lerpf(_dive_w, 1.0 if trick == &"dive" else 0.0, k)
	_pound_w = lerpf(_pound_w, 1.0 if trick == &"pound" else 0.0, k)
	if _tuck_w + _dive_w + _pound_w < 0.01:
		return
	# lean forward (negative = forward, see DUCK_LEAN) and move the arms
	upper.rotation.x = lerpf(upper.rotation.x, -0.55, _tuck_w)
	upper.rotation.x = lerpf(upper.rotation.x, -1.25, _dive_w)
	upper.rotation.x = lerpf(upper.rotation.x, -0.35, _pound_w)
	var arms_x := arm_l.rotation.x
	arms_x = lerpf(arms_x, 0.9, _tuck_w)          # hugging in
	arms_x = lerpf(arms_x, 2.9, _dive_w)          # superman reach
	arms_x = lerpf(arms_x, 3.1, _pound_w)         # fists overhead
	arm_l.rotation.x = arms_x
	arm_r.rotation.x = lerpf(arm_r.rotation.x, arms_x, maxf(_tuck_w, maxf(_dive_w, _pound_w)))
	var z := maxf(_dive_w, _pound_w)
	arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.0, z)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.0, z)


## Put a tool in the right hand. The tool is built along +Y; it is turned to point forward, like a
## sword held out, and `tip` is a Node3D somewhere inside it that marks the working end.
func equip(new_tool: Node3D, tip: Node3D) -> void:
	if tool != null:
		tool.queue_free()
	tool = new_tool
	tool_tip = tip
	tool.position = Vector3(0.0, -0.56, 0.0)
	tool.rotation_degrees = Vector3(-100.0, 0.0, 0.0)
	arm_r.add_child(tool)


## Overhead swing with the tool: wind up, strike, recover. Emits tool_hit at the strike.
func play_swing() -> bool:
	if _swing_t < 0.0:
		_swing_t = 0.0
		_hit_fired = false
		return true
	return false


## Hold the tool out in front (blowtorch) while true.
## Raise the tool arm (on) or lower it. `angle` is the arm's pitch: 0.55 aims a tool forward and a bit up,
## 0.17 aims it exactly horizontal (used by the scientist's claw, which shoots along the ground).
func set_holding(on: bool, angle := 0.55) -> void:
	_holding_goal = on
	if on:
		_hold_angle = angle


func _apply_tool_arm(delta: float) -> void:
	_holding = move_toward(_holding, 1.0 if _holding_goal else 0.0, delta * 8.0)
	if _holding > 0.0:
		arm_r.rotation.x = lerpf(arm_r.rotation.x, _hold_angle, _holding)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.0, _holding)
	if _swing_t < 0.0:
		return
	_swing_t += delta / SWING_TIME
	var t := _swing_t
	var a: float
	if t < 0.4:
		a = lerpf(arm_r.rotation.x, 2.6, smoothstep(0.0, 0.4, t))       # wind up over the shoulder
	elif t < 0.6:
		a = lerpf(2.6, -0.3, smoothstep(0.4, 0.6, t))                  # strike
	else:
		a = lerpf(-0.3, arm_r.rotation.x, smoothstep(0.6, 1.0, t))     # recover
	arm_r.rotation.x = a
	if not _hit_fired and t >= SWING_HIT_AT:
		_hit_fired = true
		tool_hit.emit()
	if t >= 1.0:
		_swing_t = -1.0


func _crossed(a: float, b: float, t: float) -> bool:
	if a <= b:
		return a < t and b >= t
	return t > a or t <= b           # the phase wrapped past TAU this frame


# Positive rotation.x swings the limb forward (-Z). Returns the vertical foot extent.
func _pose_leg(leg: Node3D, knee: Node3D, phase: float) -> float:
	var a := sin(phase) * SWING * _swing
	var b := maxf(0.0, cos(phase)) * 0.9 * _swing     # knee bends while the leg swings forward
	a = lerpf(a, 0.45, _air)
	b = lerpf(b, 0.8, _air)
	a = lerpf(a, DUCK_HIP, _duck)
	b = lerpf(b, DUCK_KNEE, _duck)
	leg.rotation.x = a
	knee.rotation.x = -b
	return UPPER * cos(a) + LOWER * cos(a - b)


# ---------------------------------------------------------------- builders
func _make_leg(x: float, suit: Material, trim: Material, leg_name: String) -> Node3D:
	var leg := Node3D.new()
	leg.name = leg_name
	leg.position = Vector3(x, HIP_Y, 0.0)
	body.add_child(leg)
	_box(leg, Vector3(0.26, UPPER, 0.28), Vector3(0.0, -UPPER * 0.5, 0.0), suit)
	var knee := Node3D.new()
	knee.name = "knee"
	knee.position = Vector3(0.0, -UPPER, 0.0)
	leg.add_child(knee)
	_box(knee, Vector3(0.24, 0.20, 0.26), Vector3(0.0, -0.10, 0.0), suit)
	_box(knee, Vector3(0.20, 0.17, 0.07), Vector3(0.0, 0.0, -0.15), trim)         # knee pad
	_box(knee, Vector3(0.28, 0.12, 0.36), Vector3(0.0, -0.26, -0.04), trim)       # boot
	return leg


func _make_arm(x: float, suit: Material, trim: Material, pad: Material, arm_name: String) -> Node3D:
	var arm := Node3D.new()
	arm.name = arm_name
	arm.position = Vector3(x, 0.57, 0.0)
	upper.add_child(arm)
	var side := signf(x)
	_box(arm, Vector3(0.16, 0.46, 0.18), Vector3(0.0, -0.23, 0.0), suit)
	_box(arm, Vector3(0.20, 0.07, 0.22), Vector3(0.0, -0.01, 0.0), pad)           # shoulder cap
	_box(arm, Vector3(0.18, 0.05, 0.20), Vector3(0.0, -0.26, 0.0), trim)          # elbow band
	var patch := QuadMesh.new()
	patch.size = Vector2(0.11, 0.11)
	var pm := _mesh(arm, patch, Vector3(side * 0.0815, -0.12, 0.0), _print_material(SuitPrints.patch()))
	pm.rotation_degrees = Vector3(0.0, 90.0 * side, 0.0)
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# C-shaped clip hand, open toward the front (-Z): a wrist, a back bar and two jaws
	_cyl(arm, 0.05, 0.06, Vector3(0.0, -0.49, 0.0), _glove_mat, Vector3.ZERO, 20)
	_box(arm, Vector3(0.08, 0.17, 0.035), Vector3(0.0, -0.56, 0.05), _glove_mat)
	_box(arm, Vector3(0.08, 0.035, 0.13), Vector3(0.0, -0.51, -0.01), _glove_mat)
	_box(arm, Vector3(0.08, 0.035, 0.13), Vector3(0.0, -0.61, -0.01), _glove_mat)
	return arm


## Glossy moulded plastic (ABS): smooth, with a clear-coat so highlights run along the chamfered edges.
func _plastic(color: Color, rough := 0.28) -> StandardMaterial3D:
	var m := _mat(color, rough)
	m.clearcoat_enabled = true
	m.clearcoat = 0.7
	m.clearcoat_roughness = 0.12
	return m


## A printed decal: lit, alpha-blended, drawn just over the surface it sits on.
func _print_material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.3
	m.clearcoat_enabled = true
	m.clearcoat = 0.5
	m.clearcoat_roughness = 0.15
	return m


func _mat(color: Color, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return _mesh(parent, ToyMesh.bevel_box(size, 0.016), pos, mat)


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, segments := 24) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	var mi := _mesh(parent, m, pos, mat)
	mi.rotation_degrees = rot_deg
	return mi


# ---------------------------------------------------------------- face
func _face_material(portrait: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = portrait if portrait != null else _face_texture()
	if portrait != null:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA          # soft edges
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _face_texture() -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_dot(img, 22.0, 26.0, 4.0)
	_dot(img, 42.0, 26.0, 4.0)
	for i in 21:
		var t := deg_to_rad(25.0 + 130.0 * float(i) / 20.0)
		_dot(img, 32.0 + 17.0 * cos(t), 38.0 + 9.0 * sin(t), 1.8)
	return ImageTexture.create_from_image(img)


func _dot(img: Image, cx: float, cy: float, r: float) -> void:
	for y in range(int(cy - r - 1.0), int(cy + r + 2.0)):
		for x in range(int(cx - r - 1.0), int(cx + r + 2.0)):
			if x < 0 or y < 0 or x >= 64 or y >= 64:
				continue
			if Vector2(x - cx, y - cy).length() <= r:
				img.set_pixel(x, y, Color.BLACK)


# Align model's local UP (Y) to surface normal. Call every frame with delta.
func align_to_surface(surface_up: Vector3, delta: float) -> void:
	if body == null:
		return
	# Construct basis with surface_up as Y, and project model's forward onto tangent plane
	var forward = body.global_transform.basis.z
	forward -= surface_up * forward.dot(surface_up)
	if forward.length() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var right = surface_up.cross(forward).normalized()
	forward = right.cross(surface_up)
	
	var target_basis = Basis(right, surface_up, forward)
	var current_basis = body.global_transform.basis
	
	# Smoothly slerp rotation
	var current_rot = Quaternion(current_basis)
	var target_rot = Quaternion(target_basis)
	body.rotation = current_rot.slerp(target_rot, 15.0 * delta).get_euler()


# ---------------------------------------------------------------- cosmetics
## Wear what the wardrobe says (see Cosmetics): a suit colour, glove colour and hat id, "" = standard.
func apply_cosmetics(suit_id: String, gloves_id: String, new_hat_id: String) -> void:
	if _suit_mat == null:
		return
	_suit_mat.albedo_color = Cosmetics.color_of(suit_id, _suit_base)
	_glove_mat.albedo_color = Cosmetics.color_of(gloves_id, _glove_base)
	set_hat(new_hat_id)


func set_hat(id: String) -> void:
	if _hat != null:
		_hat.queue_free()
		_hat = null
		_blades = null
	hat_id = id
	set_process(false)
	if id == "":
		return
	_hat = Node3D.new()
	_hat.name = "hat"
	_hat.position = Vector3(0.0, 0.93, 0.0)
	upper.add_child(_hat)
	_build_hat(id, _hat)
	set_process(_blades != null)


func _process(delta: float) -> void:
	if _blades != null:
		_blades.rotation.y += delta * 18.0


func _hat_part(parent: Node3D, mesh: Mesh, pos: Vector3, c: Color) -> MeshInstance3D:
	mesh.material = _plastic(c, 0.35)
	var mi := _mesh(parent, mesh, pos, mesh.material)
	return mi


func _cyl_mesh(top: float, bottom: float, h: float, seg := 28) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	return m


func _ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 20
	m.rings = 10
	return m


func _build_hat(id: String, root: Node3D) -> void:
	match id:
		"hat_party":
			_hat_part(root, _cyl_mesh(0.0, 0.15, 0.36), Vector3(0, 0.18, 0), Color(1.0, 0.4, 0.75))
			_hat_part(root, _cyl_mesh(0.152, 0.152, 0.04), Vector3(0, 0.06, 0), Color(1.0, 0.9, 0.2))
			_hat_part(root, _cyl_mesh(0.10, 0.11, 0.04), Vector3(0, 0.2, 0), Color(0.3, 0.8, 1.0))
			_hat_part(root, _ball(0.05), Vector3(0, 0.37, 0), Color(1.0, 0.9, 0.2))
		"hat_chef":
			_hat_part(root, _cyl_mesh(0.17, 0.17, 0.09), Vector3(0, 0.04, 0), Color(0.96, 0.96, 0.96))
			_hat_part(root, _ball(0.2), Vector3(0, 0.22, 0), Color(0.98, 0.98, 0.98)).scale = Vector3(1.0, 0.85, 1.0)
			for k in 5:
				var a := TAU * float(k) / 5.0
				_hat_part(root, _ball(0.1), Vector3(cos(a) * 0.16, 0.3, sin(a) * 0.16), Color(0.98, 0.98, 0.98))
		"hat_propeller":
			_hat_part(root, _ball(0.2), Vector3(0, 0.0, 0), Color(0.25, 0.5, 0.95)).scale = Vector3(1.0, 0.7, 1.0)
			_hat_part(root, _cyl_mesh(0.015, 0.015, 0.12), Vector3(0, 0.17, 0), Color(0.6, 0.6, 0.65))
			_blades = Node3D.new()
			_blades.position = Vector3(0, 0.25, 0)
			root.add_child(_blades)
			for sgn in [-1.0, 1.0]:
				var blade := _hat_part(_blades, BoxMesh.new(), Vector3(sgn * 0.13, 0, 0), Color(1.0, 0.85, 0.2) if sgn > 0.0 else Color(1.0, 0.35, 0.35))
				(blade.mesh as BoxMesh).size = Vector3(0.26, 0.015, 0.07)
				blade.rotation.y = sgn * 0.25
			_hat_part(root, _ball(0.03), Vector3(0, 0.26, 0), Color(0.9, 0.9, 0.95))
		"hat_cowboy":
			_hat_part(root, _cyl_mesh(0.36, 0.36, 0.03, 36), Vector3(0, 0.0, 0), Color(0.55, 0.36, 0.2))
			_hat_part(root, _cyl_mesh(0.14, 0.17, 0.2), Vector3(0, 0.11, 0), Color(0.6, 0.4, 0.22))
			_hat_part(root, _cyl_mesh(0.172, 0.172, 0.04), Vector3(0, 0.06, 0), Color(0.85, 0.2, 0.2))
		"hat_crown":
			_hat_part(root, _cyl_mesh(0.17, 0.17, 0.1), Vector3(0, 0.05, 0), Color(1.0, 0.82, 0.2))
			for k in 5:
				var a := TAU * float(k) / 5.0
				_hat_part(root, _cyl_mesh(0.0, 0.05, 0.12, 12), Vector3(cos(a) * 0.14, 0.16, sin(a) * 0.14), Color(1.0, 0.82, 0.2))
				_hat_part(root, _ball(0.025), Vector3(cos(a) * 0.14, 0.23, sin(a) * 0.14), Color(0.95, 0.25, 0.3))
			_hat_part(root, _ball(0.035), Vector3(0, 0.05, -0.17), Color(0.3, 0.6, 1.0))
