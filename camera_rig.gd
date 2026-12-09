class_name CameraRig
extends Node3D
## Yaw pivot -> pitch pivot -> SpringArm3D -> Camera3D.
## Follows player on spherical surface. Hold right mouse to look around.

signal mode_changed(shoulder: bool)

const FOLLOW_HEIGHT := 1.5
const FOLLOW_SMOOTH := 12.0
const DUCK_DROP := 0.4
const MOUSE_SENS := 0.003
const LEFT_DRAG_LOOK := true
const PITCH_MIN := -1.0472   # -60 deg
const PITCH_MAX := 0.6981    # +40 deg
const BLEND_RATE := 6.0
const SHOULDER := {"length": 2.2, "h": 0.7, "v": 0.3, "fov": 65.0}
const THIRD := {"length": 6.0, "h": 0.0, "v": 1.0, "fov": 75.0}

var target: Player
var moon_center: Vector3 = Vector3.ZERO
var shoulder_mode := true

var yaw_pivot: Node3D
var pitch_pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D

var _yaw := 0.0
var _pitch := -0.3
var _looking := false


func _ready() -> void:
	yaw_pivot = Node3D.new()
	add_child(yaw_pivot)
	pitch_pivot = Node3D.new()
	yaw_pivot.add_child(pitch_pivot)

	spring = SpringArm3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	spring.shape = sphere
	spring.margin = 0.2
	spring.collision_mask = 1
	spring.spring_length = float(SHOULDER["length"])
	pitch_pivot.add_child(spring)

	camera = Camera3D.new()
	camera.fov = float(SHOULDER["fov"])
	camera.h_offset = float(SHOULDER["h"])
	camera.v_offset = float(SHOULDER["v"])
	spring.add_child(camera)
	camera.make_current()

	if target != null:
		spring.add_excluded_object(target.get_rid())
		_update_pivot_position()


func get_yaw() -> float:
	return _yaw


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
			_looking = mb.pressed
	elif event is InputEventMouseMotion and _looking:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * MOUSE_SENS
		_pitch = clampf(_pitch - mm.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	elif event.is_action_pressed("toggle_camera"):
		toggle_mode()
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		_looking = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if target == null:
		return

	# Surface normal
	var up_dir = (target.global_position - moon_center).normalized()
	if up_dir == Vector3.ZERO:
		up_dir = Vector3.UP

	# Follow with smoothing on tangent plane
	var goal = target.global_position + up_dir * (FOLLOW_HEIGHT - DUCK_DROP * target.duck_amount)
	yaw_pivot.global_position = yaw_pivot.global_position.lerp(goal, 1.0 - exp(-FOLLOW_SMOOTH * delta))

	# Yaw around surface normal, pitch relative to tangent plane
	yaw_pivot.global_transform = Transform3D(Basis(up_dir, _yaw), yaw_pivot.global_position)
	var pitch_axis = up_dir.cross(pitch_pivot.global_transform.basis.z).normalized()
	pitch_pivot.global_transform = Transform3D(Basis(pitch_axis, _pitch), pitch_pivot.global_position)

	# Blend perspectives
	var m: Dictionary = SHOULDER if shoulder_mode else THIRD
	var w := 1.0 - exp(-BLEND_RATE * delta)
	spring.spring_length = lerpf(spring.spring_length, float(m["length"]), w)
	camera.h_offset = lerpf(camera.h_offset, float(m["h"]), w)
	camera.v_offset = lerpf(camera.v_offset, float(m["v"]), w)
	camera.fov = lerpf(camera.fov, float(m["fov"]), w)


func _update_pivot_position() -> void:
	if target == null:
		return
	var up_dir = (target.global_position - moon_center).normalized()
	if up_dir == Vector3.ZERO:
		up_dir = Vector3.UP
	yaw_pivot.global_position = target.global_position + up_dir * FOLLOW_HEIGHT
	yaw_pivot.global_transform = Transform3D(Basis(up_dir, _yaw), yaw_pivot.global_position)
	var pitch_axis = up_dir.cross(pitch_pivot.global_transform.basis.z).normalized()
	pitch_pivot.global_transform = Transform3D(Basis(pitch_axis, _pitch), pitch_pivot.global_position)
