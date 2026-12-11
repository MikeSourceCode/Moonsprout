class_name Combat
extends RefCounted
## Shared fighting helpers: tool strikes and loot tables.


## Hit everything "hittable" near the working end of `user`'s tool. Returns how many were hit.
## Anything in group "hittable" needs take_hit(damage, source), hit_center() and hit_radius.
static func strike(user: Astronaut, damage: float, reach := 1.4) -> int:
	if user == null or user.model == null or user.model.tool_tip == null:
		return 0
	var tip: Vector3 = user.model.tool_tip.global_position
	var hits := 0
	for n in user.get_tree().get_nodes_in_group("hittable"):
		if not n.has_method("take_hit"):
			continue
		if n.hit_center().distance_to(tip) <= reach + float(n.hit_radius):
			n.take_hit(damage, user)
			hits += 1
	return hits


## What a broken drone leaves behind: an Array of {"id", "count"}.
static func roll_loot(guard: bool) -> Array:
	var out: Array = []
	if guard:
		out.append({"id": "scrap", "count": randi_range(3, 5)})
		if randf() < 0.4:
			out.append({"id": "battery", "count": 1})
		if randf() < 0.5:
			out.append({"id": _rare(), "count": 1})
	else:
		out.append({"id": "scrap", "count": randi_range(1, 3)})
		if randf() < 0.45:
			out.append({"id": "sprout", "count": 1})
		if randf() < 0.10:
			out.append({"id": _rare(), "count": 1})
	return out


static func _rare() -> String:
	return "glow_crystal" if randf() < 0.5 else "ancient_chip"
