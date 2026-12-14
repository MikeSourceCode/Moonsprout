class_name BuildMode
extends CanvasLayer
## Engineer-only. B toggles it; a see-through preview of the chosen station follows the engineer
## (green = can be built here, red = not). [ and ] (or the list) choose, Enter or the PLACE button builds.
## The cost is paid from the ship's inventory.

signal toggled(on: bool)

const AHEAD := 5.0            # metres in front of the engineer
const MIN_FROM_LANDER := 6.0
const MIN_FROM_STATION := 4.0
const MAX_FROM_LANDER := 45.0   # keep the base compact

var active := false
var index := 0
var main_node: Node            # the Main scene (has .player, .lander, .world)

var _ghost: Station
var _panel: PanelContainer
var _rows: Array[Button] = []
var _info: Label
var _place_btn: Button
var _ids: Array = Station.recipe_ids()
var _refresh_t := 0.0


func _ready() -> void:
	add_to_group("build_mode")
	layer = 12
	_build_ui()
	_panel.visible = false


func lead() -> Astronaut:
	return main_node.player if main_node != null else null


func toggle() -> void:
	set_active(not active)


func set_active(on: bool) -> void:
	if on:
		var p := lead()
		if p == null or not p.role.can(&"build"):
			get_tree().call_group("hud", "show_toast", "Only the Engineer can build. Switch character (%s)." % Gamepad.hint("switch_character"))
			return
	if on == active:
		return
	active = on
	_panel.visible = on
	if not on:
		_clear_ghost()
	else:
		_make_ghost()
		_refresh_ui()
	toggled.emit(on)


func select(i: int) -> void:
	index = posmod(i, _ids.size())
	if active:
		_make_ghost()
		_refresh_ui()


func selected_kind() -> String:
	return _ids[index]


## "" when the selected thing can be built at the preview spot, otherwise why not.
func problem() -> String:
	var kind := selected_kind()
	var w: WorldState = main_node.world
	if not w.is_unlocked(kind):
		return "Locked: research a rare find in the Lab"
	var ship: Inventory = main_node.lander.inventory
	var cost: Dictionary = Station.RECIPES[kind]["cost"]
	for id in cost:
		if ship.count_of(id) < int(cost[id]):
			return "Missing %d x %s in the ship" % [int(cost[id]) - ship.count_of(id), Items.display_name(id)]
	var at := spot()
	var lander: Node3D = main_node.lander
	var d := at.distance_to(lander.global_position)
	if d < MIN_FROM_LANDER:
		return "Too close to the lander"
	if d > MAX_FROM_LANDER:
		return "Too far from the lander"
	for st in get_tree().get_nodes_in_group("stations"):
		if at.distance_to(st.global_position) < MIN_FROM_STATION:
			return "Too close to another station"
	return ""


## Where the preview stands: in front of the engineer, on the ground.
func spot() -> Vector3:
	var p := lead()
	var up := p.get_up()
	var f := SphereWalker.tangent(p.heading, up)
	if f == Vector3.ZERO:
		f = SphereWalker.any_tangent(up)
	var at: Vector3 = p.global_position + f * AHEAD
	return at.normalized() * Station.GRID_R


## Build it. Returns the new station, or null with a toast saying why not.
func place() -> Station:
	if not active:
		return null
	var why := problem()
	if why != "":
		get_tree().call_group("hud", "show_toast", why)
		return null
	var kind := selected_kind()
	var ship: Inventory = main_node.lander.inventory
	var cost: Dictionary = Station.RECIPES[kind]["cost"]
	for id in cost:
		ship.remove(id, int(cost[id]))
	var p := lead()
	var st: Station = main_node.world.place_station(kind, spot(), -SphereWalker.tangent(p.heading, p.get_up()))
	if st is Floodlight:
		(st as Floodlight).charge(2)                       # arrives lit: two batteries' worth (10 minutes)
	p.model.play_swing()
	Gamepad.rumble(0.3, 0.5, 0.15)
	Sfx.play("build_place", self, st.global_position if st != null else p.global_position, 0.0)
	get_tree().call_group("hud", "show_toast", "Built: %s" % Station.RECIPES[kind]["name"])
	_refresh_ui()
	return st


func _process(delta: float) -> void:
	if not active:
		return
	var p := lead()
	if p == null or not p.role.can(&"build"):
		set_active(false)                    # the lead changed: leave build mode
		return
	if _ghost != null and is_instance_valid(_ghost):
		var why := problem()
		_ghost.place_at(spot(), -SphereWalker.tangent(p.heading, p.get_up()))
		var ok := why == ""
		if _ghost.has_meta("ok") == false or _ghost.get_meta("ok") != ok:
			_ghost.set_meta("ok", ok)
			_ghost.set_ghost_look(ok)
		_info.text = "%s\nCost: %s\n%s" % [Station.RECIPES[selected_kind()]["blurb"], _cost_text(), "Ready to build." if ok else why]
		var gate := get_tree().get_first_node_in_group("dark_gate")
		if selected_kind() == "floodlight" and gate != null:
			var dist: float = spot().distance_to(gate.gate_point())
			_info.text += "\nGate pylons: %d m from the preview. Lights within %d m count%s" % [roundi(dist), int(DarkGate.LIGHT_RADIUS), "  [close enough]" if dist <= DarkGate.LIGHT_RADIUS else ""]
		_place_btn.disabled = not ok
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.4
		_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("build_mode"):
		toggle()
		get_viewport().set_input_as_handled()
	elif not active:
		return
	elif event.is_action_pressed("build_next"):
		select(index + 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("build_prev"):
		select(index - 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("build_place"):
		place()
		get_viewport().set_input_as_handled()


func _make_ghost() -> void:
	_clear_ghost()
	_ghost = Station.create(selected_kind())
	_ghost.ghost = true
	main_node.add_child(_ghost)
	_ghost.set_ghost_look(false)
	_ghost.set_meta("ok", false)


func _clear_ghost() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


# ---------------------------------------------------------------- the little panel
func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -12.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.07, 0.10, 0.92)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_panel.add_child(col)
	var title := Label.new()
	title.text = "BUILD MODE    [ ] choose   Enter place   B leave"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
	col.add_child(title)
	var row := HBoxContainer.new()
	col.add_child(row)
	for i in _ids.size():
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110.0, 34.0)
		b.pressed.connect(select.bind(i))
		row.add_child(b)
		_rows.append(b)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 17)
	_info.custom_minimum_size = Vector2(460.0, 40.0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_info)
	_place_btn = Button.new()
	_place_btn.text = "PLACE"
	_place_btn.focus_mode = Control.FOCUS_NONE
	_place_btn.pressed.connect(place)
	col.add_child(_place_btn)


func _cost_text() -> String:
	var parts: Array[String] = []
	var cost: Dictionary = Station.RECIPES[selected_kind()]["cost"]
	for id in cost:
		parts.append("%d %s" % [cost[id], Items.display_name(id)])
	return ", ".join(parts)


func _refresh_ui() -> void:
	var w: WorldState = main_node.world if main_node != null else null
	for i in _rows.size():
		var kind: String = _ids[i]
		var open: bool = w == null or w.is_unlocked(kind)
		_rows[i].text = Station.RECIPES[kind]["name"] if open else "%s (locked)" % Station.RECIPES[kind]["name"]
		_rows[i].set_pressed_no_signal(i == index)
