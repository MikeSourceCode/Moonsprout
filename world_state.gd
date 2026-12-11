class_name WorldState
extends Node
## Owns what lives on the moon besides the crew: drones and loose items. Saves and restores them.
## spawn_defaults() lays out the starting population: harvester sites on the lit side, guard patrols
## between the spawn and the shadow wall.

const R := 60.35


func _ready() -> void:
	add_to_group("saveable")


## dir_from_up: unit vector on the ground plane; arc_m: distance in metres from the north pole.
static func spot(bearing: Vector3, arc_m: float) -> Vector3:
	var a := arc_m / 60.0
	return (Vector3.UP * cos(a) + bearing.normalized() * sin(a)).normalized() * R


func spawn_defaults(sun_dir: Vector3) -> void:
	var dark := Vector3(sun_dir.x, 0.0, sun_dir.z).normalized()       # the way the light travels
	var side := dark.cross(Vector3.UP).normalized()
	var parent := get_parent()
	var sites := [
		[-dark, 24.0], [-dark.rotated(Vector3.UP, 0.7), 30.0], [side, 30.0],
	]
	for s in sites:
		var centre: Vector3 = spot(s[0], s[1])
		var up := centre.normalized()
		var t := SphereWalker.any_tangent(up)
		for i in 3 if sites.find(s) < 2 else 2:
			var p := centre + t.rotated(up, TAU * float(i) / 3.0) * 2.5
			Drone.spawn(parent, Drone.Kind.HARVESTER, p)
	Drone.spawn(parent, Drone.Kind.GUARD, spot(dark, 17.0))
	Drone.spawn(parent, Drone.Kind.GUARD, spot(dark.rotated(Vector3.UP, -1.0), 24.0))


func save_key() -> String:
	return "world"


func save_data() -> Dictionary:
	var drones: Array = []
	for d in get_tree().get_nodes_in_group("drones"):
		drones.append({"kind": int(d.kind), "hp": d.hp, "pos": SaveGame.v3(d.global_position), "home": SaveGame.v3(d.home)})
	var items: Array = []
	for p in get_tree().get_nodes_in_group("pickups"):
		items.append({"id": p.item_id, "count": p.count, "pos": SaveGame.v3(p.global_position)})
	return {"drones": drones, "pickups": items}


func load_data(d: Dictionary) -> void:
	for n in get_tree().get_nodes_in_group("drones"):
		n.remove_from_group("drones")
		n.remove_from_group("hittable")
		n.remove_from_group("shockwave_listeners")
		n.queue_free()
	for n in get_tree().get_nodes_in_group("pickups"):
		n.remove_from_group("pickups")
		n.queue_free()
	var parent := get_parent()
	var drones: Variant = d.get("drones", [])
	if drones is Array:
		for e in drones:
			if not (e is Dictionary):
				continue
			var k := int(e.get("kind", 0))
			var pos := SaveGame.to_v3(e.get("pos"))
			if pos.length() < 1.0 or k < 0 or k > 1:
				continue
			var dr := Drone.spawn(parent, k as Drone.Kind, pos, maxf(float(e.get("hp", 1.0)), 0.1))
			var h := SaveGame.to_v3(e.get("home"))
			if h.length() > 1.0:
				dr.home = h
			dr.global_position = pos
	var items: Variant = d.get("pickups", [])
	if items is Array:
		for e in items:
			if e is Dictionary and Items.is_valid(str(e.get("id", ""))) and int(e.get("count", 0)) > 0:
				var pos := SaveGame.to_v3(e.get("pos"))
				if pos.length() > 1.0:
					Pickup.spawn(parent, str(e["id"]), int(e["count"]), pos)
