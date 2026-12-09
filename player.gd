class_name Player
extends SphereWalker
## The astronaut you control. Low gravity, hold-to-jump height, duck with headroom check.
## Spherical gravity toward moon_center.

# ---------------------------------------------------------------- tuning
const WALK_SPEED := 5.0
const ACCEL := 14.0
const DECEL := 18.0
const DUCK_SPEED_MULT := 0.6
const TURN_SPEED := 12.0

# Low gravity + hold-to-jump height. Gravity stays on during the boost.
const GRAVITY := 6.0
const JUMP_START := 3.0
const JUMP_HOLD_ACCEL := 9.0
const JUMP_HOLD_MAX := 0.5
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.1

const STAND_HEIGHT := 1.8
const DUCK_HEIGHT := 1.0
const CAPSULE_RADIUS := 0.35
const DUCK_RATE := 6.0
const FALL_LIMIT := -50.0
const LAND_DUST_SPEED := 1.5

var camera_rig: CameraRig
var duck_amount := 0.0
var jump_hold_ratio := 0.0
var spawn_point := Vector3.ZERO

var _capsule: CapsuleShape3D
var _col: CollisionShape3D
var _probe: CapsuleShape3D
var _ducking := false
var _coyote := 0.0
var _buffer := 0.0
var _jump_prev := false
var _jumping := false
var _hold_time := 0.0
var _was_on_floor := false


func _ready() -> void:
	collision_layer = 1 << 1
	collision_mask = 1
	floor_snap_length = 0.2

	_capsule = CapsuleShape3D.new()
	_capsule.radius = CAPSULE_RADIUS
	_capsule.height = STAND_HEIGHT
	_col = CollisionShape3D.new()
	_col.shape = _capsule
	_col.position.y = STAND_HEIGHT * 0.5
	add_child(_col)

	_probe = CapsuleShape3D.new()
	_probe.radius = CAPSULE_RADIUS - 0.05
	_probe.height = STAND_HEIGHT

	_setup_model(Color(1.0, 0.45, 0.1), Color(0.85, 0.35, 0.1))

	_dust = _make_dust()
	add_child(_dust)

	spawn_point = global_position


func _update_physics(delta: float) -> void:
	_update_duck(delta)

	# Surface normal (gravity direction)
	var up_dir = (global_position - moon_center).normalized()
	if up_dir == Vector3.ZERO:
		up_dir = Vector3.UP

	# --- horizontal movement, relative to camera ---
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw := camera_rig.get_yaw() if camera_rig != null else 0.0
	
	# Camera-relative directions projected onto tangent plane
	var cam_forward = -Vector3(sin(yaw), 0.0, cos(yaw))
	var cam_right = Vector3(cos(yaw), 0.0, -sin(yaw))
	var cam_forward_tan = (cam_forward - up_dir * cam_forward.dot(up_dir)).normalized()
	var cam_right_tan = (cam_right - up_dir * cam_right.dot(up_dir)).normalized()
	
	# input_dir.y is negative for forward (W), positive for back (S)
	# negate it so forward input moves in cam_forward direction
	var dir = (cam_forward_tan * -input_dir.y + cam_right_tan * input_dir.x).normalized()
	var speed := WALK_SPEED * lerpf(1.0, DUCK_SPEED_MULT, duck_amount)
	
	# Project velocity onto tangent plane
	var horiz = velocity - up_dir * velocity.dot(up_dir)
	var rate := ACCEL if dir.length() > 0.05 else DECEL
	horiz = horiz.move_toward(dir * speed, rate * delta)
	
	# Reconstruct velocity with vertical component
	var vy = velocity.dot(up_dir)
	velocity = horiz + up_dir * vy

	# --- vertical: gravity toward moon center, jump ---
	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)
	var jump_down := Input.is_action_pressed("jump")
	if jump_down and not _jump_prev:
		_buffer = JUMP_BUFFER
	else:
		_buffer = maxf(_buffer - delta, 0.0)
	_jump_prev = jump_down

	# Apply spherical gravity
	velocity -= up_dir * GRAVITY * delta

	if _buffer > 0.0 and _coyote > 0.0:
		velocity = velocity - up_dir * velocity.dot(up_dir) + up_dir * JUMP_START
		_jumping = true
		_hold_time = 0.0
		_buffer = 0.0
		_coyote = 0.0
		_puff()
	elif _jumping:
		if jump_down and velocity.dot(up_dir) > 0.0 and _hold_time < JUMP_HOLD_MAX:
			velocity += up_dir * JUMP_HOLD_ACCEL * delta
			_hold_time += delta
		else:
			_jumping = false

	var pre_vy := velocity.dot(up_dir)
	move_and_slide()

	if is_on_floor() and not _was_on_floor and -velocity.dot(up_dir) > LAND_DUST_SPEED:
		_puff()
	_was_on_floor = is_on_floor()
	jump_hold_ratio = (_hold_time / JUMP_HOLD_MAX) if _jumping else 0.0

	if is_on_ceiling():
		var v_up = velocity.dot(up_dir)
		if v_up > 0.0:
			velocity -= up_dir * v_up
		_jumping = false

	# --- model facing and pose ---
	var flat = velocity - up_dir * velocity.dot(up_dir)
	if flat.length() > 0.3:
		facing = lerp_angle(facing, atan2(-flat.x, -flat.z), TURN_SPEED * delta)
	pose_speed = flat.length() / WALK_SPEED
	pose_air = not is_on_floor()
	pose_duck = duck_amount

	# --- fall-off respawn ---
	if (global_position - moon_center).length() > moon_center.distance_to(spawn_point) + 50.0:
		global_position = spawn_point
		velocity = Vector3.ZERO


func _update_duck(delta: float) -> void:
	if Input.is_action_pressed("duck"):
		_ducking = true
	elif _ducking and _has_headroom():
		_ducking = false
	duck_amount = move_toward(duck_amount, 1.0 if _ducking else 0.0, DUCK_RATE * delta)
	var h := lerpf(STAND_HEIGHT, DUCK_HEIGHT, duck_amount)
	_capsule.height = h
	_col.position.y = h * 0.5


func _has_headroom() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, STAND_HEIGHT * 0.5 + 0.08, 0.0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
