extends SceneTree
## Idle actions: after standing still the characters act silly; any input stops it.
var fails := 0
var main: Node
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _f(n: int) -> void:
	for i in n:
		await physics_frame
func _initialize() -> void:
	_run()
func _by_role(id: StringName) -> Astronaut:
	for a in get_nodes_in_group("astronauts"):
		if a.role.id == id:
			return a
	return null
func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _f(40)
	for d in get_nodes_in_group("drones"):
		d.remove_from_group("drones"); d.remove_from_group("hittable"); d.remove_from_group("shockwave_listeners"); d.queue_free()
	await _f(60)
	var all := get_nodes_in_group("astronauts")
	_check("nobody idles right at the start", all.all(func(a): return not a.idling))
	for a in all:
		a._idle_time = Astronaut.IDLE_AFTER - 0.05
	await _f(20)
	for a in all:
		_check("%s starts idling after standing still" % a.role.title, a.idling, "t=%.1f" % a._idle_time)
	# scientist: butterflies
	var sci: Astronaut = _by_role(&"scientist")
	await _f(260)
	_check("scientist catches butterflies", sci.role.idle_catches >= 1 and sci.model.idle_w > 0.9, "%d catches" % sci.role.idle_catches)
	# explorer: axes
	var exp_: Astronaut = _by_role(&"explorer")
	_check("explorer throws axes", exp_.role.axes_thrown >= 1, "%d axes" % exp_.role.axes_thrown)
	var fx := get_nodes_in_group("idle_fx")
	_check("there are idle effects in the world (notes or axes)", fx.size() > 0, "%d" % fx.size())
	# engineer: notes
	var eng: Astronaut = _by_role(&"engineer")
	_check("engineer sings (notes float up)", eng.role.notes_sung >= 2, "%d notes" % eng.role.notes_sung)
	_check("the torch is held up like a microphone", eng.model.tool.rotation_degrees.x < -140.0, str(eng.model.tool.rotation_degrees))
	# thrown axes fade away
	await _f(400)
	var axes := 0
	for n in get_nodes_in_group("idle_fx"):
		if not (n is IdleFx):
			axes += 1
	_check("thrown axes fade away instead of piling up", axes <= 2, "%d around" % axes)
	# any input ends it
	Input.action_press("move_forward")
	await _f(4)
	var lead: Astronaut = main.player
	_check("the lead stops idling when you press a key", not lead.idling)
	Input.action_release("move_forward")
	eng.scripted = true                      # anything that takes control ends the idle too
	await _f(3)
	eng.scripted = false
	_check("the engineer's torch goes back to its holster pose", not eng.idling and absf(eng.model.tool.rotation_degrees.x + 100.0) < 1.0, str(eng.model.tool.rotation_degrees))
	await _f(30)
	_check("the idle pose blends out", lead.model.idle_w < 0.6, "%.2f" % lead.model.idle_w)
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
