class_name Astronaut
extends SphereWalker
## One crew member. Whoever has `is_lead` is steered by the player (walk, jump, duck, skill);
## the others follow the leader's delayed path like buddies. Switching the lead only flips that flag
## (see Main._cycle_lead), so a character keeps its role, colours and tool whatever it is doing.
##
## What a character CAN DO lives in its Role (roles/*.gd), not here.

# ---------------------------------------------------------------- tuning: lead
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

# Jump tricks (lead only). All of them work along the surface normal, so they behave the same
# anywhere on the round moon. Tweak the feel here.
const AIR_JUMPS := 1                 # extra jumps in mid-air (the "double hop")
const DOUBLE_HOP_SPEED := 3.4        # up-speed of the mid-air hop (a normal jump starts at JUMP_START)
const CHAIN_WINDOW := 0.25           # jump again within this long after landing = chain hop
const CHAIN_BONUS := 0.15            # +15% jump speed per chained hop
const CHAIN_MAX := 3
const LONG_JUMP_UP := 2.2            # duck + jump while moving: low, fast, far
const LONG_JUMP_SPEED := 9.0
const LONG_JUMP_MIN_SPEED := 1.5     # needs a run-up
const POUND_HANG := 0.15             # pause at the top before slamming down
const POUND_SPEED := 20.0
const POUND_RECOVER := 0.3           # can't move for this long after the slam
# Jetpack: the two backpack tanks hold compressed air. After the double hop, HOLD jump to puff upward.
const JET_TIME := 10.0               # seconds of thrust from a full tank
const JET_ACCEL := 15.0              # thrust (gravity still pulls, so the net climb is gentle)
const JET_MAX_UP := 4.6              # it will not make you climb faster than this
const JET_DELAY := 0.15              # hold jump this long before the thrust starts (a tap is just a hop)
const JET_REFILL := 0.5              # tank fraction refilled per second while standing on the ground
const IDLE_AFTER := 6.0               # seconds standing still before the idle action starts
const POUND_RADIUS := 4.0            # shockwave reach (hit by drones, phase 4)
## Portrait faces and suit-front textures from art/ (off: the plain minifigure look).
const USE_CHARACTER_ART := false
const MAX_HEALTH := 3
const INVULN_TIME := 1.5            # seconds of safety after being hurt
const MEAL_BOOST := 1.15             # walking speed while a hot meal lasts
const MEAL_TIME := 60.0
const TUCK_TIME := 0.45              # how long the double-hop pose shows

const STAND_HEIGHT := 1.8
const DUCK_HEIGHT := 1.0
const CAPSULE_RADIUS := 0.35
const DUCK_RATE := 6.0
const FALL_LIMIT := 50.0            # metres beyond the spawn height before we respawn
const LAND_DUST_SPEED := 1.5

# ---------------------------------------------------------------- tuning: follower
const FOLLOW_MAX_SPEED := 5.6
const FOLLOW_ACCEL := 3.5
const FOLLOW_DECEL := 6.0
const REACT_EXTRA := 0.6
const REACT_TIME := 0.35
const HISTORY_SECONDS := 4.0
const RECOVER_DISTANCE := 18.0
const FOLLOW_TURN_SPEED := 8.0
const STEER_RATE := 6.0

## Follower slots: how far behind in time, how close, and on which side of the leader.
const SLOTS := [
	{"delay": 0.6, "stop": 2.2, "lat": -1.0},
	{"delay": 1.1, "stop": 3.6, "lat": 1.0},
]

## Emitted when a ground pound lands: where, and how far the shockwave reaches.
signal ground_pounded(point: Vector3, radius: float)

var role: Role
var health := MAX_HEALTH
var _invuln := 0.0
var buff_time := 0.0                 # seconds of meal boost left
var inventory := Inventory.new(2, 2)   # what this character carries
var is_lead := false
var camera_rig: CameraRig
var leader: Astronaut                 # who this one follows (null while leading)

var duck_amount := 0.0
var jump_hold_ratio := 0.0
var idling := false                  # doing the role's idle action
var _idle_time := 0.0                # seconds spent standing still
var _idle_air := 0.0                 # seconds off the floor (idle check only)
var _idle_t := 0.0                   # seconds into the idle action
var jet_fuel := 1.0                  # 0..1 of the compressed-air tank (JET_TIME seconds when full)
var jetting := false                 # true while the thrust is on
var _jet_hold := 0.0
var _jet_fx: GPUParticles3D
var _jet_loop: AudioStreamPlayer3D
var spawn_point := Vector3.ZERO

var follow_delay := 0.6
var stop_distance := 2.2
var lateral_offset := -1.0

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
var _air_jumps_left := AIR_JUMPS
var _since_land := 99.0              # seconds since the last landing (chain hop window)
var _chain := 0
var _long_jump := false
var _pounding := false
var _pound_wait := 0.0
var _pound_recover := 0.0
var _tuck_timer := 0.0
var _duck_prev := false
var _skill_down := false

var _times: Array[float] = []
var _points: Array[Vector3] = []
var _clock := 0.0
var _following := false
var _react_timer := 0.0
var _edge_blocked := false


func _ready() -> void:
	add_to_group("astronauts")
	add_to_group("saveable")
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

	# Character art is switched off for now (set USE_CHARACTER_ART to bring the portraits back).
	var look := Astronaut.look_for(role)
	_setup_model(role.accent, role.hair, look)
	role.build_tool(model)
	refresh_look()
	model.tool_hit.connect(func() -> void: role.on_tool_hit(self))

	_dust = _make_dust()
	add_child(_dust)
	_jet_fx = _make_jet_fx()
	model.upper.add_child(_jet_fx)
	_jet_loop = Sfx.loop("jet_loop", self)
	_jet_loop.volume_db = -9.0

	spawn_point = global_position


# ---------------------------------------------------------------- lead / follow hand-over
## Become the astronaut the player controls.
func make_lead() -> void:
	is_lead = true
	leader = null
	_following = false
	_edge_blocked = false
	_buffer = 0.0
	_jump_prev = Input.is_action_pressed("jump")
	if camera_rig != null:
		camera_rig.set_target(self)


## Stop being the lead: follow `new_leader` in the given slot (0 = close, 1 = further back).
func make_follower(new_leader: Astronaut, slot: int) -> void:
	if is_lead:
		_release_skill()
	is_lead = false
	leader = new_leader
	var s: Dictionary = SLOTS[clampi(slot, 0, SLOTS.size() - 1)]
	follow_delay = s["delay"]
	stop_distance = s["stop"]
	lateral_offset = s["lat"]
	_ducking = false
	_jumping = false
	_following = false
	_react_timer = 0.0
	_edge_blocked = false
	_times.clear()
	_points.clear()
	if leader != null:
		_times.append(_clock)
		_points.append(leader.global_position)


func call_now() -> void:
	if is_lead:
		return
	_following = true
	_react_timer = REACT_TIME
	_edge_blocked = false


# ---------------------------------------------------------------- physics
## Cutscene control (intro.gd): while `scripted`, the body is put exactly where the cutscene says, with no
## gravity, AI, input or damage. `script_speed` drives the walk animation (1 = walk).
var scripted := false
var script_pos := Vector3.ZERO
var script_face := Vector3.FORWARD
var script_speed := 0.0
var script_visible := true


func _script_step() -> void:
	global_position = script_pos
	velocity = Vector3.ZERO
	var up := get_up()
	_align_to_surface(up)
	var h := tangent(script_face, up)
	heading = h if h != Vector3.ZERO else any_tangent(up)
	pose_speed = script_speed
	pose_air = false
	pose_duck = 0.0
	pose_trick = &""


func _update_physics(delta: float) -> void:
	if scripted:
		_script_step()
		return
	_invuln = maxf(_invuln - delta, 0.0)
	buff_time = maxf(buff_time - delta, 0.0)
	var up := get_up()
	_align_to_surface(up)
	if is_lead:
		_lead_step(delta, up)
	else:
		_follow_step(delta, up)


## Compressed-air jetpack. Jump, jump again (double hop), then hold jump: the tanks puff you upward until the
## air runs out (JET_TIME). Standing on the ground refills them.
func _jetpack_step(delta: float, up: Vector3, jump_down: bool, on_floor: bool, locked: bool) -> void:
	if on_floor:
		jet_fuel = minf(jet_fuel + JET_REFILL * delta, 1.0)
	var can := jump_down and not on_floor and _air_jumps_left == 0 and not _jumping and not _pounding \
			and not locked and jet_fuel > 0.0
	_jet_hold = _jet_hold + delta if can else 0.0
	var want := can and _jet_hold >= JET_DELAY
	if want:
		if velocity.dot(up) < JET_MAX_UP:
			velocity += up * JET_ACCEL * delta
		jet_fuel = maxf(jet_fuel - delta / JET_TIME, 0.0)
	_set_jetting(want)


func _set_jetting(on: bool) -> void:
	if on == jetting:
		return
	jetting = on
	if _jet_fx != null:
		_jet_fx.emitting = on
	if _jet_loop != null:
		if on:
			_jet_loop.play()
		else:
			_jet_loop.stop()


func _make_jet_fx() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.DOWN
	pm.spread = 9.0
	pm.initial_velocity_min = 3.2
	pm.initial_velocity_max = 4.6
	pm.gravity = Vector3.ZERO
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.16, 0.02, 0.03)
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.5))
	swell.add_point(Vector2(1.0, 1.9))
	var swell_tex := CurveTexture.new()
	swell_tex.curve = swell
	pm.scale_curve = swell_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.97, 1.0, 0.95))
	fade.set_color(1, Color(0.75, 0.88, 1.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	var puff := SphereMesh.new()
	puff.radius = 0.075
	puff.height = 0.15
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	puff.material = mat
	var p := GPUParticles3D.new()
	p.amount = 36
	p.lifetime = 0.55
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-3.0, -4.0, -3.0), Vector3(6.0, 6.0, 6.0))
	p.process_material = pm
	p.draw_pass_1 = puff
	p.position = Vector3(0.0, 0.16, 0.39)           # under the two backpack tanks
	return p


func _lead_step(delta: float, up: Vector3) -> void:
	_update_duck(delta)
	_update_skill(delta)

	# --- horizontal movement, relative to where the CAMERA looks (along the ground) ---
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_fwd := tangent(camera_rig.get_heading(), up) if camera_rig != null else Vector3.ZERO
	if cam_fwd == Vector3.ZERO:
		cam_fwd = tangent(heading, up)
	var cam_right := cam_fwd.cross(up)
	# get_vector: W gives y = -1 (and D gives x = +1), so forward is -y.
	var dir := cam_fwd * -input_dir.y + cam_right * input_dir.x
	var speed := WALK_SPEED * lerpf(1.0, DUCK_SPEED_MULT, duck_amount) * (MEAL_BOOST if buff_time > 0.0 else 1.0)
	var vert := velocity.dot(up)
	var horiz := velocity - up * vert
	var rate := (ACCEL if dir.length() > 0.05 else DECEL) * StageDef.grip()       # ice: slow to start, slow to stop
	var locked := _pounding or _pound_recover > 0.0       # slamming: no steering
	if locked:
		dir = Vector3.ZERO
		rate = DECEL * 2.0
	_since_land += delta
	_tuck_timer = maxf(_tuck_timer - delta, 0.0)
	_pound_recover = maxf(_pound_recover - delta, 0.0)
	var duck_down := Input.is_action_pressed("duck")
	var duck_edge := duck_down and not _duck_prev
	_duck_prev = duck_down
	if not (_long_jump and not is_on_floor()):            # a long jump keeps its speed in the air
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
	velocity -= up * GRAVITY * StageDef.gravity_scale() * delta

	if on_floor:
		_air_jumps_left = AIR_JUMPS
	if locked:
		_buffer = 0.0
	if _pounding:
		# Hang for a moment, then slam straight down.
		if _pound_wait > 0.0:
			_pound_wait -= delta
			velocity = Vector3.ZERO
		else:
			velocity = -up * POUND_SPEED
	elif duck_edge and not on_floor and _coyote <= 0.0 and _pound_recover <= 0.0:
		_pounding = true
		_pound_wait = POUND_HANG
		_jumping = false
		_long_jump = false
		velocity = Vector3.ZERO
	elif _buffer > 0.0 and _coyote > 0.0 and not locked:
		var start := JUMP_START
		var strength := 1.0
		var flat_speed := horiz.length()
		if duck_down and flat_speed > LONG_JUMP_MIN_SPEED:
			# Long jump: low and fast.
			_chain = 0
			_long_jump = true
			start = LONG_JUMP_UP
			velocity = horiz.normalized() * LONG_JUMP_SPEED
			strength = 0.8
		else:
			# Chain hop: jumping again right after landing adds a bit more each time.
			_chain = mini(_chain + 1, CHAIN_MAX) if _since_land <= CHAIN_WINDOW else 0
			start = JUMP_START * (1.0 + CHAIN_BONUS * _chain)
			strength = 1.0 + 0.15 * _chain
		velocity += up * (start - velocity.dot(up))       # set the up-speed
		_jumping = not _long_jump
		_hold_time = 0.0
		_buffer = 0.0
		_coyote = 0.0
		_puff(strength)
		Sfx.play("jump", self, global_position, -6.0)
	elif _buffer > 0.0 and not on_floor and _coyote <= 0.0 and _air_jumps_left > 0 and not locked:
		# Double hop: one more jump in mid-air.
		_air_jumps_left -= 1
		velocity += up * (DOUBLE_HOP_SPEED - velocity.dot(up))
		_jumping = false
		_buffer = 0.0
		_tuck_timer = TUCK_TIME
		_puff(0.5)
	elif _jumping:
		if jump_down and velocity.dot(up) > 0.0 and _hold_time < JUMP_HOLD_MAX:
			velocity += up * JUMP_HOLD_ACCEL * delta
			_hold_time += delta
		else:
			_jumping = false

	_jetpack_step(delta, up, jump_down, on_floor, locked)

	var pre_vy := velocity.dot(up)        # speed INTO the ground, before move_and_slide() cancels it
	move_and_slide()

	if is_on_floor() and not _was_on_floor:
		_since_land = 0.0
		_long_jump = false
		if _pounding:
			_pounding = false
			_pound_recover = POUND_RECOVER
			_puff(1.0)
			ground_pounded.emit(global_position, POUND_RADIUS)
			Sfx.play("ground_pound", self, global_position, 2.0)
			if is_lead:
				Gamepad.rumble(0.2, 1.0, 0.25)
			get_tree().call_group("shockwave_listeners", "on_shockwave", global_position, POUND_RADIUS)
		elif pre_vy < -LAND_DUST_SPEED:
			_puff(clampf(-pre_vy / 6.0, 0.35, 1.0))     # landing: dust, bigger for harder landings
			Sfx.play("land_soft", self, global_position, clampf(-pre_vy - 6.0, -10.0, 0.0))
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
	if _pounding:
		pose_trick = &"pound"
	elif _long_jump and not is_on_floor():
		pose_trick = &"dive"
	elif _tuck_timer > 0.0 and not is_on_floor():
		pose_trick = &"tuck"
	else:
		pose_trick = &""

	# --- fall-off respawn ---
	if (global_position - moon_center).length() > moon_center.distance_to(spawn_point) + FALL_LIMIT:
		global_position = spawn_point
		velocity = Vector3.ZERO


func _follow_step(delta: float, up: Vector3) -> void:
	if leader == null:
		return
	duck_amount = move_toward(duck_amount, 0.0, DUCK_RATE * delta)
	jump_hold_ratio = 0.0

	# Record the leader's path (on the sphere surface)
	_clock += delta
	_times.append(_clock)
	_points.append(leader.global_position)
	while _times.size() > 2 and _times[0] < _clock - HISTORY_SECONDS:
		_times.pop_front()
		_points.pop_front()

	var to_leader := leader.global_position - global_position
	to_leader -= up * to_leader.dot(up)  # project to tangent plane
	var dist := to_leader.length()

	if dist > RECOVER_DISTANCE and leader.is_on_floor():
		_recover(up)
		return

	# Reaction delay
	if not _following:
		if dist > stop_distance + REACT_EXTRA:
			_react_timer += delta
			if _react_timer >= REACT_TIME:
				_following = true
		else:
			_react_timer = 0.0
	elif dist < stop_distance:
		_following = false
		_react_timer = 0.0
		_edge_blocked = false

	# Target: delayed leader pos + lateral offset
	var right := leader.model.global_transform.basis.x
	right -= up * right.dot(up)
	right = right.normalized()
	var target := _delayed_leader_pos() + right * lateral_offset
	var to_target := target - global_position
	to_target -= up * to_target.dot(up)

	var move_dir := Vector3.ZERO
	var desired := 0.0
	if _following and to_target.length() > 0.15:
		move_dir = to_target.normalized()
		desired = minf(FOLLOW_MAX_SPEED, sqrt(2.0 * FOLLOW_DECEL * 0.8 * maxf(dist - stop_distance, 0.0)))

	var horiz := velocity - up * velocity.dot(up)
	var speed := horiz.length()
	var cur_dir := horiz / speed if speed > 0.1 else move_dir

	# Ledge check
	if move_dir != Vector3.ZERO and is_on_floor():
		var look: float = 0.9 + 1.2 * speed * speed / (2.0 * FOLLOW_DECEL)
		if not _floor_at(global_position + cur_dir * look, up):
			_edge_blocked = true
	if _edge_blocked:
		desired = 0.0

	var rate := (FOLLOW_ACCEL if desired > speed else FOLLOW_DECEL) * maxf(StageDef.grip(), 0.4)
	var new_speed := move_toward(speed, desired, rate * delta)
	var dir: Vector3 = cur_dir
	if move_dir != Vector3.ZERO and not _edge_blocked:
		dir = cur_dir.lerp(move_dir, minf(STEER_RATE * delta, 1.0)).normalized()

	velocity = dir * new_speed + up * velocity.dot(up)

	# Spherical gravity, every frame (keeps is_on_floor() steady on the curved ground)
	velocity -= up * GRAVITY * StageDef.gravity_scale() * delta
	move_and_slide()

	# Facing and pose
	var real := get_real_velocity()
	real -= up * real.dot(up)
	var real_speed := real.length()
	var face := Vector3.ZERO
	if real_speed > 0.4:
		face = real
	elif dist > 0.1:
		face = to_leader
	if face != Vector3.ZERO:
		_turn_heading(face, up, FOLLOW_TURN_SPEED, delta)
	pose_speed = real_speed / FOLLOW_MAX_SPEED
	pose_air = not is_on_floor()
	pose_duck = 0.0


func _delayed_leader_pos() -> Vector3:
	var wanted := _clock - follow_delay
	var i := _times.size() - 1
	while i > 0 and _times[i] > wanted:
		i -= 1
	return _points[i]


func _floor_at(point: Vector3, up: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(point + up * 0.5, point - up * 1.5, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _recover(up: Vector3) -> void:
	var behind := leader.model.global_transform.basis.z
	behind -= up * behind.dot(up)
	behind = behind.normalized()
	var right := leader.model.global_transform.basis.x
	right -= up * right.dot(up)
	right = right.normalized()
	for d in [3.0, 2.0, 1.2]:
		var p: Vector3 = leader.global_position + behind * d + right * lateral_offset * 0.5
		if _floor_at(p, up):
			global_position = p + up * 0.05
			velocity = Vector3.ZERO
			_times.clear()
			_points.clear()
			_times.append(_clock)
			_points.append(leader.global_position)
			_following = false
			_edge_blocked = false
			_react_timer = 0.0
			return


# ---------------------------------------------------------------- duck and skill (lead only)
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


func _update_skill(delta: float) -> void:
	var down := Input.is_action_pressed("skill")
	if down and not _skill_down:
		_skill_down = true
		role.skill_pressed(self)
	elif not down and _skill_down:
		_release_skill()
	if _skill_down:
		if role.repeat_on_hold:
			role.skill_pressed(self)             # one-shot skills (swing, claw) ignore it until they are ready again
		role.skill_held(self, delta)


func _release_skill() -> void:
	if _skill_down:
		_skill_down = false
		role.skill_released(self)


# ---------------------------------------------------------------- saving (see save_game.gd)
func save_key() -> String:
	return "crew/" + String(role.id)


func save_data() -> Dictionary:
	return {"pos": SaveGame.v3(global_position), "heading": SaveGame.v3(heading), "inventory": inventory.to_array(), "health": health}


func load_data(d: Dictionary) -> void:
	health = clampi(int(d.get("health", MAX_HEALTH)), 1, MAX_HEALTH)
	if d.has("inventory"):
		inventory.from_array(d["inventory"])
	var pos := SaveGame.to_v3(d.get("pos"))
	if pos.length() < 1.0:
		return                                   # no usable position: keep where we are
	teleport_to(pos, SaveGame.to_v3(d.get("heading")))


## Jump to a place on the moon without any interpolation smear, standing still.
func teleport_to(pos: Vector3, new_heading: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	var up := get_up()
	_align_to_surface(up)
	heading = tangent(new_heading, up)
	if heading == Vector3.ZERO:
		heading = any_tangent(up)
	_prev_xf = global_transform
	_curr_xf = global_transform
	_prev_heading = heading
	_curr_heading = heading
	_jumping = false
	_buffer = 0.0
	_coyote = 0.0
	pose_speed = 0.0


# ---------------------------------------------------------------- health
## Returns true if it hurt. Brief invulnerability afterwards. At 0 hearts: faint().
func take_damage(amount: int, from_pos: Vector3) -> bool:
	if scripted:
		return false
	if _invuln > 0.0 or amount <= 0:
		return false
	health = maxi(health - amount, 0)
	_invuln = INVULN_TIME
	var up := get_up()
	var away := tangent(global_position - from_pos, up)
	if away == Vector3.ZERO:
		away = any_tangent(up)
	velocity += away * 7.0 + up * 2.5
	Role.spark_burst(get_parent(), global_position + up, up, Color(1.0, 0.3, 0.2))
	Sfx.play("hurt", self, global_position, -2.0)
	if is_lead:
		Gamepad.rumble(0.6, 0.8, 0.3)
	if health <= 0:
		faint()
	return true


## Knocked out: the bag spills where it fell, and the crew member wakes up at the lander.
func faint() -> void:
	var up := get_up()
	var i := 0
	for slot in inventory.slots:
		if not (slot as Dictionary).is_empty():
			var side := any_tangent(up).rotated(up, float(i) * 1.3) * 1.2
			Pickup.spawn(get_parent(), slot["id"], int(slot["count"]), global_position + side)
			i += 1
	inventory.clear()
	health = MAX_HEALTH
	_invuln = 2.0
	var landers := get_tree().get_nodes_in_group("lander")
	if not landers.is_empty():
		var l: Node3D = landers[0]
		var spot := l.global_position + l.global_transform.basis.z * 4.0
		var lu := (spot - moon_center).normalized()
		teleport_to(moon_center + lu * 60.2, -l.global_transform.basis.z)
	get_tree().call_group("hud", "show_toast", "%s was knocked out and woke up at the lander" % role.title)


func _process(delta: float) -> void:
	_update_idle(delta)
	super(delta)
	if model != null:
		if scripted:
			model.visible = script_visible
		else:
			model.visible = _invuln <= 0.0 or int(_invuln * 14.0) % 2 == 0      # blink while safe-after-hit


## The "look" dictionary AstronautModel.build wants for a role (also used by the wardrobe preview).
static func look_for(r: Role) -> Dictionary:
	var look := {"skin": r.skin, "hair_style": r.hair_style, "eye": r.eye_color,
			"brow_slope": r.brow_slope, "mouth_down": r.mouth_down}
	# Your own face picture, wrapped round the head: art/faces/<role>_wrap.png (384 x 160 or the same shape).
	var wrap_path := r.face_path.replace(".png", "_wrap.png")
	if r.face_path != "" and ResourceLoader.exists(wrap_path):
		look["face_wrap"] = load(wrap_path)
	if USE_CHARACTER_ART:
		if r.face_path != "" and ResourceLoader.exists(r.face_path):
			look["face"] = load(r.face_path)
		if r.chest_path != "" and ResourceLoader.exists(r.chest_path):
			look["chest"] = load(r.chest_path)
	return look


## Put on what the wardrobe says this character wears (Profile / Cosmetics).
func refresh_look() -> void:
	if model == null or role == null:
		return
	var key := String(role.id)
	model.apply_cosmetics(Profile.worn(key, "suit"), Profile.worn(key, "gloves"), Profile.worn(key, "hat"))


## Standing still for IDLE_AFTER seconds starts the role's silly idle action (Role.idle_step); moving, pressing
## anything, using the skill or being in the air ends it. Everyone does it, not only the lead.
func _update_idle(delta: float) -> void:
	if model == null or role == null:
		return
	var flat := velocity - get_up() * velocity.dot(get_up())
	_idle_air = 0.0 if is_on_floor() else _idle_air + delta       # the floor flag flickers for a frame now and then
	var busy := scripted or _idle_air > 0.25 or _skill_down or _pounding or jetting or flat.length() > 0.4 \
			or model._swing_t >= 0.0 or health <= 0
	if is_lead and not busy:
		busy = Input.is_anything_pressed() or Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.05
	if busy:
		_idle_time = 0.0
		if idling:
			idling = false
			role.idle_end(self)
	else:
		_idle_time += delta
		if not idling and _idle_time >= IDLE_AFTER:
			idling = true
			_idle_t = 0.0
			role.idle_begin(self)
	if idling:
		_idle_t += delta
		role.idle_step(self, _idle_t, delta)
	model.idle_w = move_toward(model.idle_w, 1.0 if idling else 0.0, delta * 4.0)


## Eat a hot meal from the bag: one heart back and a speed boost for a minute. True if eaten.
func eat() -> bool:
	if inventory.remove("hot_meal", 1) < 1:
		return false
	health = mini(health + 1, MAX_HEALTH)
	buff_time = MEAL_TIME
	get_tree().call_group("hud", "show_toast", "%s ate a hot meal: heart restored, faster for a minute" % role.title)
	return true
