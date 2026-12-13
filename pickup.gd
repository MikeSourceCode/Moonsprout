class_name Pickup
extends Node3D
## An item lying on the moon. Any crew member who walks close picks it up (if the bag has room).
## Saved with the world (see world_state.gd).

const COLLECT_RADIUS := 1.7
const GRACE := 0.5                   # seconds before it can be picked up (so loot visibly pops out)

var item_id := "scrap"
var count := 1
var moon_center := Vector3.ZERO
var drop_lock := 0.0                 # seconds nobody may pick it up (a dropped item must not jump straight back)

var _mesh: MeshInstance3D
var _t := 0.0
var _age := 0.0
var _full_msg := 0.0


## Drop `count` of `id` at a world position (it is moved onto the ground).
static func spawn(parent: Node, id: String, n: int, at: Vector3) -> Pickup:
	var p := Pickup.new()
	p.item_id = id
	p.count = n
	parent.add_child(p)
	var up := (at - p.moon_center).normalized()
	var fwd := SphereWalker.any_tangent(up)
	p.global_transform = Transform3D(Basis(fwd.cross(up), up, -fwd), p.moon_center + up * 60.0)
	p.global_position = p.moon_center + up * (at - p.moon_center).length()
	return p


func _ready() -> void:
	add_to_group("pickups")
	_t = randf() * TAU
	var m := BoxMesh.new()
	m.size = Vector3(0.28, 0.28, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Items.color(item_id)
	mat.emission_enabled = true
	mat.emission = Items.color(item_id)
	mat.emission_energy_multiplier = 0.8
	_mesh = MeshInstance3D.new()
	_mesh.mesh = m
	_mesh.material_override = mat
	_mesh.position.y = 0.4
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	_t += delta
	_age += delta
	drop_lock = maxf(drop_lock - delta, 0.0)
	_full_msg = maxf(_full_msg - delta, 0.0)
	_mesh.position.y = 0.4 + 0.08 * sin(_t * 3.0)
	_mesh.rotation.y = _t * 1.5
	if _age < GRACE or drop_lock > 0.0:
		return
	for a in get_tree().get_nodes_in_group("astronauts"):
		if a.global_position.distance_to(global_position) <= COLLECT_RADIUS:
			if _collect(a):
				return


## Hand the item to this astronaut (also used by the scientist's claw). True when it is all taken.
func collect_by(a: Astronaut) -> bool:
	return _collect(a)


func _collect(a: Astronaut) -> bool:
	var left: int = a.inventory.add(item_id, count)
	var taken := count - left
	if taken > 0:
		Sfx.play("pickup", self, global_position, -4.0, 1.0, 0.1)
		get_tree().call_group("hud", "show_toast", "+%d %s" % [taken, Items.display_name(item_id)])
	count = left
	if count <= 0:
		queue_free()
		remove_from_group("pickups")
		return true
	if taken == 0 and _full_msg <= 0.0:
		_full_msg = 4.0
		get_tree().call_group("hud", "show_toast", "%s's bag is full" % a.role.title)
	return false
