class_name WorldState
extends Node
## Owns what lives on the moon besides the crew: drones and loose items. Saves and restores them.
## spawn_defaults() lays out the starting population: harvester sites on the lit side, guard patrols
## between the spawn and the shadow wall.

const R := 60.35


## Blueprints the crew may build. Everything not marked "locked" in Station.RECIPES starts unlocked.
var unlocked: Dictionary = {}
var research_points := 0


func _ready() -> void:
	add_to_group("saveable")
	add_to_group("world_state")
	for k in Station.RECIPES:
		unlocked[k] = not bool(Station.RECIPES[k].get("locked", false))


func is_unlocked(kind: String) -> bool:
	return bool(unlocked.get(kind, false))


func unlock(kind: String) -> void:
	if Station.RECIPES.has(kind):
		unlocked[kind] = true


func place_station(kind: String, at: Vector3, face: Vector3) -> Station:
	var st := Station.create(kind)
	if st == null:
		return null
	get_parent().add_child(st)
	st.place_at(at, face)
	return st


## dir_from_up: unit vector on the ground plane; arc_m: distance in metres from the north pole.
static func spot(bearing: Vector3, arc_m: float) -> Vector3:
	var a := arc_m / 60.0
	return (Vector3.UP * cos(a) + bearing.normalized() * sin(a)).normalized() * R


var _dark := Vector3(0.0, 0.0, -1.0)


## Put the five mission beacons out on the lit side (skips any mission that already has one).
func spawn_beacons() -> void:
	var have := {}
	for b in get_tree().get_nodes_in_group("beacons"):
		have[b.mission] = true
	var lit := -_dark
	for id in Beacon.order():
		if have.has(id):
			continue
		var s: Array = Beacon.MISSIONS[id]["spot"]
		var bearing := lit.rotated(Vector3.UP, float(s[0]))
		var st := Station.create("beacon") as Beacon
		st.mission = id
		get_parent().add_child(st)
		st.place_at(spot(bearing, float(s[1])), bearing)


func spawn_defaults(sun_dir: Vector3) -> void:
	var dark := Vector3(sun_dir.x, 0.0, sun_dir.z).normalized()       # the way the light travels
	_dark = dark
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
	var rovers := int(StageDef.current_def().get("rovers", 0))
	if rovers == 0:
		Drone.spawn(parent, Drone.Kind.GUARD, spot(dark, 17.0))
		Drone.spawn(parent, Drone.Kind.GUARD, spot(dark.rotated(Vector3.UP, -1.0), 24.0))
	spawn_beacons()
	for i in rovers:                       # Mars: the red rovers keep watch over the ridges
		var spot_v := Vector3.ZERO
		var ang := 0.9 + float(i) * 1.25
		var arc := 26.0 + float(i % 3) * 7.0
		for tries in 8:
			spot_v = spot(dark.rotated(Vector3.UP, ang), arc)
			var clear := true
			for b in get_tree().get_nodes_in_group("beacons"):
				if b.global_position.distance_to(spot_v) < 9.0:
					clear = false
			if clear:
				break
			arc += 6.0
		Drone.spawn(parent, Drone.Kind.ROVER, spot_v)


func save_key() -> String:
	return "world"


func save_data() -> Dictionary:
	var drones: Array = []
	for d in get_tree().get_nodes_in_group("drones"):
		drones.append({"kind": int(d.kind), "hp": d.hp, "pos": SaveGame.v3(d.global_position), "home": SaveGame.v3(d.home)})
	var items: Array = []
	for p in get_tree().get_nodes_in_group("pickups"):
		items.append({"id": p.item_id, "count": p.count, "pos": SaveGame.v3(p.global_position)})
	var studs: Array = []
	for s in get_tree().get_nodes_in_group("studs"):
		studs.append([snappedf(s._home.x, 0.01), snappedf(s._home.y, 0.01), snappedf(s._home.z, 0.01), s.value])
	var stations: Array = []
	for st in get_tree().get_nodes_in_group("stations"):
		stations.append({"kind": st.kind, "pos": SaveGame.v3(st.global_position), "facing": SaveGame.v3(st.facing), "state": st.save_state()})
	var open_kinds: Array = []
	for k in unlocked:
		if unlocked[k]:
			open_kinds.append(k)
	return {"drones": drones, "pickups": items, "studs": studs, "stations": stations, "unlocked": open_kinds, "points": research_points}


func load_data(d: Dictionary) -> void:
	for n in get_tree().get_nodes_in_group("drones"):
		n.remove_from_group("drones")
		n.remove_from_group("hittable")
		n.remove_from_group("shockwave_listeners")
		n.queue_free()
	for n in get_tree().get_nodes_in_group("pickups"):
		n.remove_from_group("pickups")
		n.queue_free()
	for n in get_tree().get_nodes_in_group("stations"):
		n.remove_from_group("stations")
		n.remove_from_group("beacons")
		n.remove_from_group("floodlights")
		n.queue_free()
	if d.has("unlocked") and d["unlocked"] is Array:
		for k in unlocked:
			unlocked[k] = not bool(Station.RECIPES[k].get("locked", false))
		for k in d["unlocked"]:
			unlock(str(k))
	research_points = maxi(int(d.get("points", research_points)), 0)
	var parent := get_parent()
	var stations: Variant = d.get("stations", [])
	if stations is Array:
		for e in stations:
			if not (e is Dictionary):
				continue
			var pos := SaveGame.to_v3(e.get("pos"))
			if pos.length() < 1.0 or not Station.PATHS.has(str(e.get("kind", ""))):
				continue
			var st := place_station(str(e["kind"]), pos, SaveGame.to_v3(e.get("facing"), Vector3.FORWARD))
			if st != null and e.get("state") is Dictionary:
				st.load_state(e["state"])
	spawn_beacons()                      # saves from before the missions existed get fresh beacons
	var drones: Variant = d.get("drones", [])
	if drones is Array:
		for e in drones:
			if not (e is Dictionary):
				continue
			var k := int(e.get("kind", 0))
			var pos := SaveGame.to_v3(e.get("pos"))
			if pos.length() < 1.0 or k < 0 or k > 2:
				continue
			var dr := Drone.spawn(parent, k as Drone.Kind, pos, maxf(float(e.get("hp", 1.0)), 0.1))
			var h := SaveGame.to_v3(e.get("home"))
			if h.length() > 1.0:
				dr.home = h
			dr.global_position = pos
	var studs: Variant = d.get("studs", null)
	if studs is Array:
		for n in get_tree().get_nodes_in_group("studs"):       # the saved list replaces the fresh scatter
			n.remove_from_group("studs")
			n.queue_free()
		for e in studs:
			if e is Array and (e as Array).size() >= 4:
				var sp := Vector3(float(e[0]), float(e[1]), float(e[2]))
				if sp.length() > 1.0:
					Stud.spawn(parent, sp, int(e[3]), false)
	var items: Variant = d.get("pickups", [])
	if items is Array:
		for e in items:
			if e is Dictionary and Items.is_valid(str(e.get("id", ""))) and int(e.get("count", 0)) > 0:
				var pos := SaveGame.to_v3(e.get("pos"))
				if pos.length() > 1.0:
					Pickup.spawn(parent, str(e["id"]), int(e["count"]), pos)
