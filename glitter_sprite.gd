class_name GlitterSprite
extends Node3D
## A harmless glowing sprite of the purple planet. It drifts after the lead astronaut at a polite distance,
## bobbing. It also likes glitter: it swoops down to loose glitter lying nearby, gathers it up, and when it
## next comes close to the lead it tips the glitter out at their feet. Now and then it shakes a little loose too.

const R := 60.35
const DROP_EVERY := 25.0
const MAX_NEARBY := 6
const SEEK_RADIUS := 15.0
const GATHER_RADIUS := 1.6
const GIVE_RADIUS := 4.0
const MAX_CARRY := 4

var carried := 0
var given := 0                     # glitter handed to the crew so far
var gathered := 0                  # glitter picked up so far (for the tests)

var main: Node3D
var _phase := randf() * TAU
var _timer := DROP_EVERY * randf_range(0.3, 1.0)
var _dir := Vector3.UP
var _mat: StandardMaterial3D
var _orb: MeshInstance3D


func setup(m: Node3D, at_dir: Vector3) -> void:
	main = m
	_dir = at_dir.normalized()
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(1.0, 0.8, 1.0)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	sm.radial_segments = 10
	sm.rings = 5
	sm.material = _mat
	orb.mesh = sm
	_orb = orb
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.95)
	l.light_energy = 1.2
	l.omni_range = 7.0
	add_child(l)
	_place(0.0)


func _ready() -> void:
	add_to_group("sprites")


func _place(t: float) -> void:
	global_position = _dir * (R + 1.8 + sin(t * 2.0 + _phase) * 0.4)


func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	var target: Vector3 = main.player.global_position.normalized()
	var side := target.cross(Vector3.UP if absf(target.y) < 0.95 else Vector3.RIGHT).normalized()
	target = (target * 60.0 + side * 3.0 * sin(_phase)).normalized()
	_phase += delta * 0.3
	var glit := _nearest_glitter() if carried < MAX_CARRY else null
	if glit != null:
		target = glit.global_position.normalized()
		_dir = _dir.slerp(target, clampf(delta * 1.2, 0.0, 1.0)).normalized()
		if glit.global_position.distance_to(global_position) < GATHER_RADIUS + 1.8:
			carried += glit.count
			gathered += glit.count
			glit.queue_free()
			_mat.albedo_color = Color(1.0, 0.8, 1.0)
	else:
		_dir = _dir.slerp(target, clampf(delta * 0.6, 0.0, 1.0)).normalized()
		if carried > 0 and main.player.global_position.distance_to(global_position) < GIVE_RADIUS + 1.8:
			var drop := Pickup.spawn(main, "glitter", carried, main.player.global_position.normalized() * 60.35 + _side() * 1.2)
			drop.drop_lock = 0.0
			given += carried
			carried = 0
	_place(Time.get_ticks_msec() / 1000.0)
	_orb.scale = Vector3.ONE * (1.0 + 0.12 * carried)
	_timer -= delta
	if _timer <= 0.0:
		_timer = DROP_EVERY
		if get_tree().get_nodes_in_group("pickups").size() < 60:
			var n := 0
			for p in get_tree().get_nodes_in_group("pickups"):
				if p.item_id == "glitter" and p.global_position.distance_to(global_position) < 20.0:
					n += 1
			if n < MAX_NEARBY:
				Pickup.spawn(main, "glitter", 1, _dir * 60.35)


func _side() -> Vector3:
	var up: Vector3 = main.player.global_position.normalized()
	return up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()


## The closest loose glitter within reach (nothing that is just being dropped by someone).
func _nearest_glitter() -> Pickup:
	var best: Pickup = null
	var bd := SEEK_RADIUS
	for p in get_tree().get_nodes_in_group("pickups"):
		if p.item_id != "glitter" or p.drop_lock > 0.0:
			continue
		if main.player != null and p.global_position.distance_to(main.player.global_position) < 6.0:
			continue                                   # that one is for the crew
		var dd: float = p.global_position.distance_to(global_position)
		if dd < bd:
			bd = dd
			best = p
	return best
