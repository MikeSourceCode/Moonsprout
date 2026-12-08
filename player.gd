class_name Player
extends CharacterBody3D
## The astronaut you control. Low gravity, hold-to-jump height, duck with headroom check.

# ---------------------------------------------------------------- tuning
const WALK_SPEED := 5.0
const ACCEL := 14.0
const DECEL := 18.0
const DUCK_SPEED_MULT := 0.6
const TURN_SPEED := 12.0

# Low gravity + hold-to-jump height. Gravity stays on during the boost, so the
# net upward acceleration while held is JUMP_HOLD_ACCEL - GRAVITY = 3.
#   tap  ~100 ms  -> about 1.2 m
#   hold ~200 ms  -> about 1.7 m
#   hold ~500 ms  -> about 3.5 m (maximum, boost stops at JUMP_HOLD_MAX)
const GRAVITY := 6.0
const JUMP_START := 3.0
const JUMP_HOLD_ACCEL := 9.0
const JUMP_HOLD_MAX := 0.5
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.1

const STAND_HEIGHT := 1.8
const DUCK_HEIGHT := 1.0
const CAPSULE_RADIUS := 0.35
const DUCK_RATE := 6.0           # duck_amount units per second
const FALL_LIMIT := -20.0
const LAND_DUST_SPEED := 1.5     # minimum downward speed (m/s) that kicks up dust on landing

var camera_rig: CameraRig
var model: AstronautModel
var duck_amount := 0.0           # 0 = standing, 1 = fully ducked (read by the camera)
var jump_hold_ratio := 0.0       # 0..1 while the jump boost is active (read by the HUD)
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
var _dust: GPUParticles3D
var _was_on_floor := false


func _ready() -> void:
	collision_layer = 1 << 1     # layer 2: player
	collision_mask = 1           # collides with layer 1: world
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

	model = AstronautModel.new()
	add_child(model)
	model.build(Color(1.0, 0.45, 0.1), Color(0.85, 0.35, 0.1))   # orange suit, ginger hair

	_dust = _make_dust()
	add_child(_dust)

	spawn_point = global_position


func _physics_process(delta: float) -> void:
	_update_duck(delta)

	# --- horizontal movement, relative to the camera ---
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw := camera_rig.get_yaw() if camera_rig != null else 0.0
	var dir := Vector3(input_dir.x, 0.0, input_dir.y).rotated(Vector3.UP, yaw)
	var speed := WALK_SPEED * lerpf(1.0, DUCK_SPEED_MULT, duck_amount)
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var rate := ACCEL if dir.length() > 0.05 else DECEL
	horiz = horiz.move_toward(dir * speed, rate * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z

	# --- vertical: gravity, coyote time, jump buffer, hold-to-jump-higher ---
	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)
	var jump_down := Input.is_action_pressed("jump")
	if jump_down and not _jump_prev:
		_buffer = JUMP_BUFFER
	else:
		_buffer = maxf(_buffer - delta, 0.0)
	_jump_prev = jump_down

	if not on_floor:
		velocity.y -= GRAVITY * delta

	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_START
		_jumping = true
		_hold_time = 0.0
		_buffer = 0.0
		_coyote = 0.0
		_puff()
	elif _jumping:
		if jump_down and velocity.y > 0.0 and _hold_time < JUMP_HOLD_MAX:
			velocity.y += JUMP_HOLD_ACCEL * delta
			_hold_time += delta
		else:
			_jumping = false

	var pre_vy := velocity.y
	move_and_slide()

	if is_on_floor() and not _was_on_floor and pre_vy < -LAND_DUST_SPEED:
		_puff()                       # landing: dust
	_was_on_floor = is_on_floor()
	jump_hold_ratio = (_hold_time / JUMP_HOLD_MAX) if _jumping else 0.0

	if is_on_ceiling():
		velocity.y = minf(velocity.y, 0.0)
		_jumping = false

	# --- model facing and pose ---
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > 0.3:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat.x, -flat.z), TURN_SPEED * delta)
	model.set_pose(flat.length() / WALK_SPEED, not is_on_floor(), duck_amount, delta)

	# --- fall-off respawn ---
	if global_position.y < FALL_LIMIT:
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
	_col.position.y = h * 0.5      # feet stay where they are


func _has_headroom() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, STAND_HEIGHT * 0.5 + 0.08, 0.0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# One-shot dust burst at the feet. Particles stay in world space and hang around in low gravity.
func _make_dust() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 80.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0.0, -1.5, 0.0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.85, 0.83, 0.6))
	fade.set_color(1, Color(0.85, 0.85, 0.83, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp

	var puff := SphereMesh.new()
	puff.radius = 0.08
	puff.height = 0.16
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat

	var p := GPUParticles3D.new()
	p.amount = 16
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.process_material = pm
	p.draw_pass_1 = puff
	p.position = Vector3(0.0, 0.08, 0.0)
	return p


func _puff() -> void:
	_dust.restart()
