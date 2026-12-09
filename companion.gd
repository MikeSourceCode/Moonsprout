class_name Companion
extends SphereWalker
## An astronaut buddy. Never jumps or ducks. Follows the leader's delayed path
## on a spherical moon surface.

@export var follow_delay: float = 0.6
@export var stop_distance: float = 2.2
@export var lateral_offset: float = -1.0
@export var accent: Color = Color(0.2, 0.45, 0.95)
@export var hair: Color = Color(0.08, 0.08, 0.08)

const GRAVITY := 6.0
const MAX_SPEED := 5.6
const ACCEL := 3.5
const DECEL := 6.0
const REACT_EXTRA := 0.6
const REACT_TIME := 0.35
const HISTORY_SECONDS := 3.0
const RECOVER_DISTANCE := 18.0
const TURN_SPEED := 8.0
const STEER_RATE := 6.0
const CAPSULE_RADIUS := 0.35
const CAPSULE_HEIGHT := 1.8

var leader: Player

var _times: Array[float] = []
var _points: Array[Vector3] = []
var _clock := 0.0
var _following := false
var _react_timer := 0.0
var _edge_blocked := false


func _ready() -> void:
	add_to_group("companions")
	collision_layer = 1 << 2
	collision_mask = 1
	floor_snap_length = 0.2

	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	var col := CollisionShape3D.new()
	col.shape = capsule
	col.position.y = CAPSULE_HEIGHT * 0.5
	add_child(col)

	_setup_model(accent, hair)

	_dust = _make_dust()
	add_child(_dust)

	if leader != null:
		_times.append(0.0)
		_points.append(leader.global_position)


func _update_physics(delta: float) -> void:
	if leader == null:
		return

	# Surface normal
	var up_dir = (global_position - moon_center).normalized()
	if up_dir == Vector3.ZERO:
		up_dir = Vector3.UP

	# Record leader's path (on sphere surface)
	_clock += delta
	_times.append(_clock)
	_points.append(leader.global_position)
	while _times.size() > 2 and _times[0] < _clock - HISTORY_SECONDS:
		_times.pop_front()
		_points.pop_front()

	var to_leader = leader.global_position - global_position
	to_leader -= up_dir * to_leader.dot(up_dir)  # project to tangent plane
	var dist = to_leader.length()

	if dist > RECOVER_DISTANCE and leader.is_on_floor():
		_recover()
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
	var right = leader.model.global_transform.basis.x
	right -= up_dir * right.dot(up_dir)
	right = right.normalized()
	var target = _delayed_leader_pos() + right * lateral_offset
	var to_target = target - global_position
	to_target -= up_dir * to_target.dot(up_dir)

	var move_dir := Vector3.ZERO
	var desired := 0.0
	if _following and to_target.length() > 0.15:
		move_dir = to_target.normalized()
		desired = minf(MAX_SPEED, sqrt(2.0 * DECEL * 0.8 * maxf(dist - stop_distance, 0.0)))

	var horiz = velocity - up_dir * velocity.dot(up_dir)
	var speed = horiz.length()
	var cur_dir = horiz / speed if speed > 0.1 else move_dir

	# Ledge check on sphere
	if move_dir != Vector3.ZERO and is_on_floor():
		var look: float = 0.9 + 1.2 * speed * speed / (2.0 * DECEL)
		if not _floor_at(global_position + cur_dir * look, up_dir):
			_edge_blocked = true
	if _edge_blocked:
		desired = 0.0

	var rate := ACCEL if desired > speed else DECEL
	var new_speed := move_toward(speed, desired, rate * delta)
	var dir: Vector3 = cur_dir
	if move_dir != Vector3.ZERO and not _edge_blocked:
		dir = cur_dir.lerp(move_dir, minf(STEER_RATE * delta, 1.0)).normalized()
	
	velocity = (velocity - up_dir * velocity.dot(up_dir)) + up_dir * velocity.dot(up_dir)
	velocity = dir * new_speed + up_dir * velocity.dot(up_dir)

	# Spherical gravity
	velocity -= up_dir * GRAVITY * delta
	move_and_slide()

	# Facing and pose
	var real = get_real_velocity()
	real -= up_dir * real.dot(up_dir)
	var real_speed = real.length()
	var face = Vector3.ZERO
	if real_speed > 0.4:
		face = real
	elif dist > 0.1:
		face = to_leader
	if face != Vector3.ZERO:
		facing = lerp_angle(facing, atan2(-face.x, -face.z), TURN_SPEED * delta)
	pose_speed = real_speed / MAX_SPEED
	pose_air = false
	pose_duck = 0.0


func call_now() -> void:
	_following = true
	_react_timer = REACT_TIME
	_edge_blocked = false


func _delayed_leader_pos() -> Vector3:
	var wanted := _clock - follow_delay
	var i := _times.size() - 1
	while i > 0 and _times[i] > wanted:
		i -= 1
	return _points[i]


func _floor_at(point: Vector3, up_dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(point + up_dir * 0.5, point - up_dir * 1.5, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _recover() -> void:
	var up_dir = (global_position - moon_center).normalized()
	if up_dir == Vector3.ZERO:
		up_dir = Vector3.UP
		
	var behind = leader.model.global_transform.basis.z
	behind -= up_dir * behind.dot(up_dir)
	behind = behind.normalized()
	var right = leader.model.global_transform.basis.x
	right -= up_dir * right.dot(up_dir)
	right = right.normalized()
	for d in [3.0, 2.0, 1.2]:
		var p = leader.global_position + behind * d + right * lateral_offset * 0.5
		if _floor_at(p, up_dir):
			global_position = p + up_dir * 0.05
			velocity = Vector3.ZERO
			_times.clear()
			_points.clear()
			_times.append(_clock)
			_points.append(leader.global_position)
			_following = false
			_edge_blocked = false
			_react_timer = 0.0
			return
