class_name Companion
extends CharacterBody3D
## An astronaut buddy. Never jumps or ducks. Follows the leader's delayed path,
## reacts late, runs up to speed slowly, stops at ledges and waits.

@export var follow_delay: float = 0.6
@export var stop_distance: float = 2.2
@export var lateral_offset: float = -1.0
@export var accent: Color = Color(0.2, 0.45, 0.95)
@export var hair: Color = Color(0.08, 0.08, 0.08)

const GRAVITY := 6.0
const MAX_SPEED := 5.6           # slightly faster than the leader (5.0) so they catch up
const ACCEL := 3.5               # slow run-up
const DECEL := 6.0
const REACT_EXTRA := 0.6         # leader must be this far beyond stop_distance...
const REACT_TIME := 0.35         # ...for this long before the companion reacts
const HISTORY_SECONDS := 3.0
const RECOVER_DISTANCE := 18.0   # teleport back to the leader beyond this distance
const TURN_SPEED := 8.0
const STEER_RATE := 6.0
const CAPSULE_RADIUS := 0.35
const CAPSULE_HEIGHT := 1.8

var leader: Player
var model: AstronautModel

var _times: Array[float] = []
var _points: Array[Vector3] = []
var _clock := 0.0
var _following := false
var _react_timer := 0.0
var _edge_blocked := false


func _ready() -> void:
	add_to_group("companions")
	collision_layer = 1 << 2     # layer 3: companions
	collision_mask = 1           # world only (ignores the player and each other)
	floor_snap_length = 0.2

	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	var col := CollisionShape3D.new()
	col.shape = capsule
	col.position.y = CAPSULE_HEIGHT * 0.5
	add_child(col)

	model = AstronautModel.new()
	add_child(model)
	model.build(accent, hair)

	if leader != null:
		_times.append(0.0)
		_points.append(leader.global_position)


func _physics_process(delta: float) -> void:
	if leader == null:
		return

	# Record the leader's path.
	_clock += delta
	_times.append(_clock)
	_points.append(leader.global_position)
	while _times.size() > 2 and _times[0] < _clock - HISTORY_SECONDS:
		_times.pop_front()
		_points.pop_front()

	var to_leader := leader.global_position - global_position
	to_leader.y = 0.0
	var dist := to_leader.length()

	if dist > RECOVER_DISTANCE and leader.is_on_floor():
		_recover()
		return

	# Reaction: only start moving after the leader has been away for a moment.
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

	# Target: where the leader was `follow_delay` seconds ago, shifted sideways.
	var right := leader.model.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var target := _delayed_leader_pos() + right * lateral_offset
	var to_target := target - global_position
	to_target.y = 0.0

	var move_dir := Vector3.ZERO
	var desired := 0.0
	if _following and to_target.length() > 0.15:
		move_dir = to_target.normalized()
		# Braking curve so they ease in at stop_distance instead of overshooting.
		desired = minf(MAX_SPEED, sqrt(2.0 * DECEL * 0.8 * maxf(dist - stop_distance, 0.0)))

	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horiz.length()
	var cur_dir := horiz / speed if speed > 0.1 else move_dir

	# Ledge check: no floor ahead means stop and wait (latched until the leader comes back).
	if move_dir != Vector3.ZERO and is_on_floor():
		var look := 0.9 + 1.2 * speed * speed / (2.0 * DECEL)
		if not _floor_at(global_position + cur_dir * look):
			_edge_blocked = true
	if _edge_blocked:
		desired = 0.0

	# Slow acceleration, never snap the velocity.
	var rate := ACCEL if desired > speed else DECEL
	var new_speed := move_toward(speed, desired, rate * delta)
	var dir := cur_dir
	if move_dir != Vector3.ZERO and not _edge_blocked:
		dir = cur_dir.lerp(move_dir, minf(STEER_RATE * delta, 1.0)).normalized()
	velocity.x = dir.x * new_speed
	velocity.z = dir.z * new_speed

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	# Facing and legs: legs only move as fast as the body actually moves.
	var real := get_real_velocity()
	real.y = 0.0
	var real_speed := real.length()
	var face := Vector3.ZERO
	if real_speed > 0.4:
		face = real
	elif dist > 0.1:
		face = to_leader
	if face != Vector3.ZERO:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-face.x, -face.z), TURN_SPEED * delta)
	model.set_pose(real_speed / MAX_SPEED, false, 0.0, delta)


## Called by the player's "call companions" key: skip the reaction delay and head for the leader.
func call_now() -> void:
	_following = true
	_react_timer = REACT_TIME
	_edge_blocked = false             # re-latches by itself if there is still a ledge ahead


func _delayed_leader_pos() -> Vector3:
	var wanted := _clock - follow_delay
	var i := _times.size() - 1
	while i > 0 and _times[i] > wanted:
		i -= 1
	return _points[i]


func _floor_at(point: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * 1.5, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _recover() -> void:
	var behind := leader.model.global_transform.basis.z
	behind.y = 0.0
	behind = behind.normalized()
	var right := leader.model.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	for d in [3.0, 2.0, 1.2]:
		var p: Vector3 = leader.global_position + behind * d + right * lateral_offset * 0.5
		if _floor_at(p):
			global_position = Vector3(p.x, leader.global_position.y + 0.05, p.z)
			velocity = Vector3.ZERO
			_times.clear()
			_points.clear()
			_times.append(_clock)
			_points.append(leader.global_position)
			_following = false
			_edge_blocked = false
			_react_timer = 0.0
			return
