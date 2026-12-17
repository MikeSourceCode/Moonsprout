class_name CameraRig
extends Node3D
## Yaw pivot -> pitch pivot -> SpringArm3D -> Camera3D, orbiting an astronaut on a round moon.
## Hold the right mouse button (or drag with the left one) to look around.
##
##  - The camera keeps a world-space HEADING: a unit vector along the ground that it looks along.
##    Mouse yaw turns it around the surface normal; walking round the moon carries it along
##    (parallel transport), so "forward" keeps meaning "away from the camera" everywhere on the moon.
##    The player reads get_heading() to turn WASD into a direction.
##  - Pitch is a plain LOCAL rotation of the pitch pivot. Do not set pitch_pivot.global_transform
##    here: that throws away the yaw the pivot inherits from its parent.

signal mode_changed(shoulder: bool)

const FOLLOW_HEIGHT := 1.5
const FOLLOW_SMOOTH := 12.0
const GLIDE_SMOOTH := 4.0          # slower follow while gliding to a newly selected character
const GLIDE_TIME := 0.7
const DUCK_DROP := 0.4
const MOUSE_SENS := 0.003
const LEFT_DRAG_LOOK := true      # left-drag on empty space also looks (needed for touch); false = right mouse only
const PITCH_MIN := -1.0472       # -60 degrees (looking down)
const PITCH_MAX := 0.6981        # +40 degrees (looking up)
const BLEND_RATE := 6.0
const SHOULDER := {"length": 2.2, "h": 0.7, "v": 0.3, "fov": 65.0}
const THIRD := {"length": 6.0, "h": 0.0, "v": 1.0, "fov": 75.0}

var target: SphereWalker
var moon_center := Vector3.ZERO
var shoulder_mode := true

var yaw_pivot: Node3D
var pitch_pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D

var _heading := Vector3.ZERO     # where the camera looks along the ground (world space, unit, tangent)
var _up := Vector3.UP            # surface normal the heading was last made flat against
var _pitch := -0.3
var _looking := false
var _glide := 0.0
var _shake := 0.0
var stick_look := true           # right-stick free-look; the intro turns it off


func _ready() -> void:
	add_to_group("camera_rig")
	yaw_pivot = Node3D.new()
	add_child(yaw_pivot)
	pitch_pivot = Node3D.new()
	yaw_pivot.add_child(pitch_pivot)

	spring = SpringArm3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	spring.shape = sphere
	spring.margin = 0.2
	spring.collision_mask = 1                      # world only
	spring.spring_length = float(SHOULDER["length"])
	pitch_pivot.add_child(spring)

	camera = Camera3D.new()
	camera.fov = float(SHOULDER["fov"])
	camera.h_offset = float(SHOULDER["h"])
	camera.v_offset = float(SHOULDER["v"])
	spring.add_child(camera)
	camera.make_current()

	_up = _surface_up()
	_heading = SphereWalker.tangent(Vector3.FORWARD, _up)
	if _heading == Vector3.ZERO:
		_heading = SphereWalker.any_tangent(_up)
	if target != null:
		spring.add_excluded_object(target.get_rid())
		yaw_pivot.global_position = target.global_position + _up * FOLLOW_HEIGHT
	_apply_pivots(yaw_pivot.global_position, _up)


## Where the camera looks, along the ground (unit vector, world space).
func get_heading() -> Vector3:
	return _heading


func get_pitch() -> float:
	return _pitch


## Put the camera exactly behind the target, looking along `look` with `pitch` (used when loading
## a save: no glide across the moon).
func restore(look: Vector3, pitch: float) -> void:
	if target == null:
		return
	_up = _surface_up()
	_heading = SphereWalker.tangent(look, _up)
	if _heading == Vector3.ZERO:
		_heading = SphereWalker.any_tangent(_up)
	_pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
	_glide = 0.0
	_apply_pivots(target.global_position + _up * FOLLOW_HEIGHT, _up)


## Follow somebody else; the camera glides over to them instead of cutting.
func set_target(new_target: SphereWalker) -> void:
	if target != null:
		spring.remove_excluded_object(target.get_rid())
	target = new_target
	if target != null:
		spring.add_excluded_object(target.get_rid())
	_glide = GLIDE_TIME


func toggle_mode() -> void:
	shoulder_mode = not shoulder_mode
	mode_changed.emit(shoulder_mode)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_looking = mb.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mb.pressed else Input.MOUSE_MODE_VISIBLE
		elif mb.button_index == MOUSE_BUTTON_LEFT and LEFT_DRAG_LOOK:
			_looking = mb.pressed       # left-drag on empty space also looks (touch friendly)
	elif event is InputEventMouseMotion and _looking:
		var mm := event as InputEventMouseMotion
		# Mouse right = turn right = clockwise seen from above = negative angle around the normal.
		_heading = _heading.rotated(_up, -mm.relative.x * MOUSE_SENS)
		_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	elif event.is_action_pressed("toggle_camera"):
		toggle_mode()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		_looking = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A short rumble (the boss stomping). Adds up to a cap and fades on its own.
func shake(amount: float) -> void:
	_shake = minf(maxf(_shake, amount), 0.6)


func _process(delta: float) -> void:
	if camera != null:
		_shake = maxf(_shake - delta * 1.2, 0.0)
		camera.h_offset = randf_range(-1.0, 1.0) * _shake
		camera.v_offset = randf_range(-1.0, 1.0) * _shake
	if target == null:
		return

	var up := _surface_up()
	_carry_heading(up)
	if stick_look:
		var look := Gamepad.look_delta(delta)
		if look != Vector2.ZERO:
			# Same signs as the mouse: right = clockwise seen from above, down = pitch down.
			_heading = _heading.rotated(_up, -look.x)
			_pitch = clampf(_pitch - look.y, PITCH_MIN, PITCH_MAX)

	# Follow with smoothing; lower the pivot while ducking.
	var smooth := FOLLOW_SMOOTH
	if _glide > 0.0:
		_glide -= delta
		smooth = GLIDE_SMOOTH
	var duck := 0.0
	if "duck_amount" in target:
		duck = target.duck_amount
	var goal := target.global_position + up * (FOLLOW_HEIGHT - DUCK_DROP * duck)
	var pos := yaw_pivot.global_position.lerp(goal, 1.0 - exp(-smooth * delta))
	_apply_pivots(pos, up)

	# Blend between the two perspectives.
	var m: Dictionary = SHOULDER if shoulder_mode else THIRD
	var w := 1.0 - exp(-BLEND_RATE * delta)
	spring.spring_length = lerpf(spring.spring_length, float(m["length"]), w)
	camera.h_offset = lerpf(camera.h_offset, float(m["h"]), w)
	camera.v_offset = lerpf(camera.v_offset, float(m["v"]), w)
	camera.fov = lerpf(camera.fov, float(m["fov"]), w)


func _surface_up() -> Vector3:
	if target == null:
		return Vector3.UP
	var u := target.global_position - moon_center
	if u.length_squared() < 0.0001:
		return Vector3.UP
	return u.normalized()


## The ground turned under us: rotate the heading the same way (shortest arc) and keep it flat.
func _carry_heading(up: Vector3) -> void:
	if _up.dot(up) < 0.999999:
		_heading = Quaternion(_up, up) * _heading
		_up = up
	_heading = SphereWalker.tangent(_heading, _up)
	if _heading == Vector3.ZERO:
		_heading = SphereWalker.any_tangent(_up)


## Yaw pivot: +Y = surface normal, -Z = heading (set globally). Pitch is local, as it always was.
func _apply_pivots(pos: Vector3, up: Vector3) -> void:
	var right := _heading.cross(up).normalized()
	yaw_pivot.global_transform = Transform3D(Basis(right, up, -_heading), pos)
	pitch_pivot.rotation.x = _pitch
