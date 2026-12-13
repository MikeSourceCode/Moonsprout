class_name GlitterSprite
extends Node3D
## A harmless glowing sprite of the purple planet. It drifts after the lead astronaut at a polite distance,
## bobbing, and every so often shakes a little glitter loose onto the ground.

const R := 60.35
const DROP_EVERY := 25.0
const MAX_NEARBY := 6

var main: Node3D
var _phase := randf() * TAU
var _timer := DROP_EVERY * randf_range(0.3, 1.0)
var _dir := Vector3.UP
var _mat: StandardMaterial3D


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
	_dir = _dir.slerp(target, clampf(delta * 0.6, 0.0, 1.0)).normalized()
	_place(Time.get_ticks_msec() / 1000.0)
	_mat.albedo_color.a = 1.0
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
