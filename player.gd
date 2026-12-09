class_name Player
extends SphereWalker
## The astronaut you control. Low gravity, hold-to-jump height, duck with headroom check.
## Gravity points at the moon centre; "up" below always means the surface normal under the feet.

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
const FALL_LIMIT := 50.0            # metres beyond the spawn height before we respawn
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
	collision_mask = 1 | (1 << 3)      # world + the shadow wall
	floor_snap_length = 0.2

	_capsule = CapsuleShape3D.new()
	_capsule.radius = CAPSULE_RADIUS
	_capsule.height = STAND_HEIGHT
	_col = CollisionShape3D.new()
	_col.shape = _capsule
	_col.position.y = STAND_HEIGHT * 0.5
	add_child(_col)

	# Standing-height probe used to check headroom before standing up.
	_probe = CapsuleShape3D.new()
	_probe.radius = CAPSULE_RADIUS - 0.05
	_probe.height = STAND_HEIGHT

	_setup_model(Color(1.0, 0.45, 0.1), Color(0.85, 0.35, 0.1))   # orange suit, ginger hair

	_dust = _make_dust()
	add_child(_dust)

	spawn_point = global_position


func _update_physics(delta: float) -> void:
	var up := get_up()
	_align_to_surface(up)
	_update_duck(delta)

	# --- horizontal movement, relative to where the CAMERA looks (along the ground) ---
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_fwd := tangent(camera_rig.get_heading(), up) if camera_rig != null else Vector3.ZERO
	if cam_fwd == Vector3.ZERO:
		cam_fwd = tangent(heading, up)
	var cam_right := cam_fwd.cross(up)
	# get_vector: W gives y = -1 (and D gives x = +1), so forward is -y.
	var dir := cam_fwd * -input_dir.y + cam_right * input_dir.x
	var speed := WALK_SPEED * lerpf(1.0, DUCK_SPEED_MULT, duck_amount)
	var vert := velocity.dot(up)
	var horiz := velocity - up * vert
	var rate := ACCEL if dir.length() > 0.05 else DECEL
	horiz = horiz.move_toward(dir * speed, rate * delta)
	velocity = horiz + up * vert

	# --- vertical: gravity toward the moon, coyote time, jump buffer, hold-to-jump-higher ---
	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)
	var jump_down := Input.is_action_pressed("jump")
	if jump_down and not _jump_prev:
		_buffer = JUMP_BUFFER
	else:
		_buffer = maxf(_buffer - delta, 0.0)
	_jump_prev = jump_down

	# Gravity is applied every frame, also on the ground: being pressed into the floor is what keeps
	# is_on_floor() steady on a curved surface (move_and_slide cancels the part that goes into it).
	velocity -= up * GRAVITY * delta

	if _buffer > 0.0 and _coyote > 0.0:
		velocity += up * (JUMP_START - velocity.dot(up))      # set the up-speed to JUMP_START
		_jumping = true
		_hold_time = 0.0
		_buffer = 0.0
		_coyote = 0.0
		_puff()
	elif _jumping:
		if jump_down and velocity.dot(up) > 0.0 and _hold_time < JUMP_HOLD_MAX:
			velocity += up * JUMP_HOLD_ACCEL * delta
			_hold_time += delta
		else:
			_jumping = false

	var pre_vy := velocity.dot(up)        # speed INTO the ground, before move_and_slide() cancels it
	move_and_slide()

	if is_on_floor() and not _was_on_floor and pre_vy < -LAND_DUST_SPEED:
		_puff(clampf(-pre_vy / 6.0, 0.35, 1.0))     # landing: dust, bigger for harder landings
	_was_on_floor = is_on_floor()
	jump_hold_ratio = (_hold_time / JUMP_HOLD_MAX) if _jumping else 0.0

	if is_on_ceiling():
		var v_up := velocity.dot(up)
		if v_up > 0.0:
			velocity -= up * v_up
		_jumping = false

	# --- model facing and pose ---
	var flat := velocity - up * velocity.dot(up)
	if flat.length() > 0.3:
		_turn_heading(flat, up, TURN_SPEED, delta)
	pose_speed = flat.length() / WALK_SPEED
	pose_air = not is_on_floor()
	pose_duck = duck_amount

	# --- fall-off respawn ---
	if (global_position - moon_center).length() > moon_center.distance_to(spawn_point) + FALL_LIMIT:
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
	# The probe stands along the surface normal like the body does (global_transform carries the tilt).
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, STAND_HEIGHT * 0.5 + 0.08, 0.0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
