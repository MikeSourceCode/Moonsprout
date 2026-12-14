class_name InventoryPanel
extends PanelContainer
## The inventory screen. Two modes:
##   open_lander(): the ship's 8x8 grid on the left, the three crew bags (2x2) on the right.
##   open_personal(): only the lead's own 2x2 bag, available anywhere (key I).
##
## Moving things (all of it goes through Inventory.move / quick_transfer / split_half):
##   - drag a stack onto another slot (empty: moves, same item: merges, other item: swaps)
##   - or click a stack, then click where it should go (works with touch too)
##   - Shift+click: send the stack to the other side (ship <-> the leading character's bag)
##   - right-click: split a stack in half into a free slot of the same inventory
## The HUD owns pausing the game; this panel only shows and edits inventories.

signal closed

const SLOT := 48.0
const GAP := 2.0
const CREW_ORDER := [&"explorer", &"engineer", &"scientist"]

var ship: Inventory
var lead: Astronaut
var crew: Array = []
var held: Dictionary = {}                # click-to-move: {"inv": Inventory, "index": int}

var _title: Label
var _body: HBoxContainer
var _hint: Label
var _name_l: Label                       # the full name of the hovered / focused / carried item
var _cursor: Dictionary = {}             # {"inv", "index"} of the slot under the mouse or focus
var _slots: Array = []                   # every InventorySlot currently shown


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	var bg := StyleBoxFlat.new()                      # solid, so the world behind never fights the text
	bg.bg_color = Color(0.06, 0.07, 0.10, 0.97)
	bg.border_color = Color(0.4, 0.45, 0.55)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", bg)


func is_open() -> bool:
	return visible


func open_lander(ship_inv: Inventory, astronauts: Array, lead_astronaut: Astronaut) -> void:
	ship = ship_inv
	lead = lead_astronaut
	crew = _ordered(astronauts)
	_rebuild("Lander cargo bay")
	_show()


func open_personal(lead_astronaut: Astronaut) -> void:
	ship = null
	lead = lead_astronaut
	crew = [lead_astronaut]
	_rebuild("%s's bag" % lead_astronaut.role.title)
	_show()


func close() -> void:
	if not visible:
		return
	held = {}
	visible = false
	closed.emit()


func _show() -> void:
	held = {}
	visible = true
	_center()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Gamepad.using_pad and not _slots.is_empty():
		(_slots[0] as Control).grab_focus.call_deferred()      # the D-pad / stick moves from here


func _ordered(astronauts: Array) -> Array:
	var out: Array = []
	for id in CREW_ORDER:
		for a in astronauts:
			if a.role.id == id:
				out.append(a)
	for a in astronauts:
		if not out.has(a):
			out.append(a)
	return out


# ---------------------------------------------------------------- actions (also used by tests)
## Click on a slot: pick up a stack, or put the picked-up stack down here.
func click(inv: Inventory, index: int) -> void:
	if held.is_empty():
		if not inv.is_slot_empty(index):
			held = {"inv": inv, "index": index}
	else:
		var from_inv: Inventory = held["inv"]
		var from_i: int = held["index"]
		held = {}
		Inventory.move(from_inv, from_i, inv, index)
	_refresh()


## The full item name for whatever is carried, focused or under the mouse (the tile only shows two letters).
func item_name_text() -> String:
	var src: Dictionary = {}
	var prefix := ""
	if not held.is_empty():
		var hs: Dictionary = (held["inv"] as Inventory).get_slot(held["index"])
		if not hs.is_empty():
			src = hs
			prefix = "Carrying: "
	if src.is_empty() and not _cursor.is_empty():
		var s: Dictionary = (_cursor["inv"] as Inventory).get_slot(_cursor["index"])
		if not s.is_empty():
			src = s
	if src.is_empty():
		return "Point at an item to see its name"
	return "%s%s  x%d   (%s)" % [prefix, Items.display_name(src["id"]), int(src["count"]), Items.category(src["id"])]


func _update_name() -> void:
	if _name_l != null:
		_name_l.text = item_name_text()


func point_at(inv: Inventory, index: int) -> void:
	_cursor = {"inv": inv, "index": index}
	_update_name()


func point_away(inv: Inventory, index: int) -> void:
	if not _cursor.is_empty() and _cursor["inv"] == inv and _cursor["index"] == index:
		_cursor = {}
		_update_name()


## Shift-click: the stack goes to the other side. Returns how many moved.
func quick_move(inv: Inventory, index: int) -> int:
	var target := partner_of(inv)
	held = {}
	var n := inv.quick_transfer(index, target) if target != null else 0
	_refresh()
	return n


## Drop a stack on the ground beside whoever owns the bag (beside the lander for the ship's cargo).
## Returns the Pickup, or null when the slot is empty. It cannot be picked up again for a few seconds.
func drop(inv: Inventory, index: int) -> Pickup:
	held = {}
	if inv.is_slot_empty(index):
		return null
	var owner_a: Astronaut = null
	for a in crew:
		if a.inventory == inv:
			owner_a = a
	if owner_a == null and inv != ship:
		owner_a = lead
	var parent: Node = (lead if lead != null else owner_a).get_parent()
	var spot: Vector3
	if inv == ship and lead != null:
		var lander_node: Node3D = null
		for l in lead.get_tree().get_nodes_in_group("lander"):
			lander_node = l
		var base: Vector3 = lander_node.global_position if lander_node != null else lead.global_position
		var up := base.normalized()
		var side := SphereWalker.any_tangent(up).cross(up)
		spot = (base + side * 4.5 + SphereWalker.any_tangent(up) * randf_range(-1.5, 1.5)).normalized() * 60.35
	else:
		var up2 := owner_a.get_up()
		var ahead := owner_a.heading * 2.4 + owner_a.heading.cross(up2) * randf_range(-0.8, 0.8)
		spot = (owner_a.global_position + ahead).normalized() * 60.35
	var got := inv.take_slot(index)
	var p := Pickup.spawn(parent, str(got["id"]), int(got["count"]), spot)
	p.drop_lock = 4.0
	Sfx.play("pickup", p, p.global_position, -6.0, 0.8, 0.0)
	_refresh()
	return p


func split(inv: Inventory, index: int) -> bool:
	held = {}
	var ok := inv.split_half(index)
	_refresh()
	return ok


## Where shift-click sends things: ship <-> the lead's bag. Other bags go to the ship.
func partner_of(inv: Inventory) -> Inventory:
	if ship == null or lead == null:
		return null
	if inv == ship:
		return lead.inventory
	if inv == lead.inventory:
		return ship
	return ship


func sort_ship() -> void:
	if ship != null:
		ship.sort_items()


func _refresh() -> void:
	for s in _slots:
		if is_instance_valid(s):
			s.refresh()


# ---------------------------------------------------------------- building the screen
func _rebuild(title: String) -> void:
	for c in get_children():
		remove_child(c)               # out of the tree now, so the size below ignores them
		c.queue_free()
	_slots.clear()

	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	pad.add_child(col)

	_title = Label.new()
	_title.text = title
	_title.add_theme_font_size_override("font_size", 24)
	col.add_child(_title)

	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 16)
	col.add_child(_body)

	if ship != null:
		var left := VBoxContainer.new()
		left.add_theme_constant_override("separation", 6)
		var head := HBoxContainer.new()
		var name_l := Label.new()
		name_l.text = "Ship storage"
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_l)
		var sort_b := Button.new()
		sort_b.text = "Sort"
		sort_b.focus_mode = Control.FOCUS_NONE
		sort_b.pressed.connect(sort_ship)
		head.add_child(sort_b)
		left.add_child(head)
		left.add_child(_make_grid(ship))
		_body.add_child(left)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	_body.add_child(right)
	for a in crew:
		right.add_child(_make_card(a))

	_name_l = Label.new()
	_name_l.add_theme_font_size_override("font_size", 24)
	_name_l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	_name_l.custom_minimum_size = Vector2(0.0, 34.0)
	col.add_child(_name_l)
	_cursor = {}
	_update_name()
	_hint = Label.new()
	if ship != null:
		_hint.text = "Drag or click to move  |  Shift+click: send to ship/bag  |  Right-click: split  |  G: drop  |  Esc or E: close"
		if Gamepad.using_pad:
			_hint.text = "D-pad: choose  |  A: pick up / put down  |  Y: send  |  L3: split  |  R3: drop  |  B: close"
	else:
		_hint.text = "Drag or click to move  |  Right-click: split  |  G: drop  |  Esc or I: close"
		if Gamepad.using_pad:
			_hint.text = "D-pad: choose  |  A: pick up / put down  |  L3: split  |  R3: drop  |  B: close"
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.modulate = Color(1, 1, 1, 0.7)
	col.add_child(_hint)


func _make_card(a: Astronaut) -> Control:
	var card := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.custom_minimum_size = Vector2(120.0, 0.0)
	var name_l := Label.new()
	name_l.text = (a.role.person if a.role.person != "" else a.role.title) + ("  (lead)" if a == lead else "")
	name_l.add_theme_color_override("font_color", a.role.accent.lightened(0.35))
	info.add_child(name_l)
	var tool_l := Label.new()
	tool_l.text = "%s, %s" % [a.role.title, a.role.tool_name.capitalize()]
	tool_l.add_theme_font_size_override("font_size", 16)
	info.add_child(tool_l)
	row.add_child(info)
	row.add_child(_make_grid(a.inventory))
	return card


func _make_grid(inv: Inventory) -> GridContainer:
	var g := GridContainer.new()
	g.columns = inv.width
	g.add_theme_constant_override("h_separation", int(GAP))
	g.add_theme_constant_override("v_separation", int(GAP))
	for i in inv.size():
		var s := InventorySlot.new()
		s.panel = self
		s.inv = inv
		s.index = i
		g.add_child(s)
		_slots.append(s)
	return g


# ================================================================ one slot
class InventorySlot extends Control:
	var panel: InventoryPanel
	var inv: Inventory
	var index := 0

	func _ready() -> void:
		custom_minimum_size = Vector2(InventoryPanel.SLOT, InventoryPanel.SLOT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL                 # so a controller (or the arrow keys) can reach it
		focus_entered.connect(func() -> void:
			queue_redraw()
			panel.point_at(inv, index))
		focus_exited.connect(func() -> void:
			queue_redraw()
			panel.point_away(inv, index))
		mouse_entered.connect(func() -> void: panel.point_at(inv, index))
		mouse_exited.connect(func() -> void: panel.point_away(inv, index))
		inv.changed.connect(refresh)
		refresh()

	func refresh() -> void:
		var s: Dictionary = inv.get_slot(index)
		panel._update_name()
		tooltip_text = "" if s.is_empty() else "%s x%d\n%s" % [Items.display_name(s["id"]), int(s["count"]), Items.category(s["id"])]
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.08, 0.09, 0.12, 0.9))
		var picked: bool = not panel.held.is_empty() and panel.held["inv"] == inv and panel.held["index"] == index
		draw_rect(r, Color(1.0, 0.85, 0.3) if picked else Color(0.35, 0.38, 0.45), false, 2.0 if picked else 1.0)
		if has_focus():
			draw_rect(r.grow(-1.0), Color(0.45, 0.85, 1.0), false, 3.0)
		var s: Dictionary = inv.get_slot(index)
		if s.is_empty():
			return
		var id: String = s["id"]
		var font := ThemeDB.fallback_font
		var tex := Items.icon(id)
		if tex != null:
			draw_texture_rect(tex, r.grow(-3.0), false)
		else:
			draw_rect(r.grow(-5.0), Items.color(id))
			draw_string(font, Vector2(0.0, size.y * 0.5 + 7.0), Items.glyph(id), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(0.05, 0.05, 0.08))
		var cnt := str(int(s["count"]))
		draw_string(font, Vector2(2.0, size.y - 3.0), cnt, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4.0, 13, Color.BLACK)
		draw_string(font, Vector2(1.0, size.y - 4.0), cnt, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4.0, 13, Color.WHITE)

	func _gui_input(event: InputEvent) -> void:
		# Controller / keyboard: A picks up and puts down, X sends across, Y splits.
		if event.is_action_pressed("ui_accept"):
			panel.click(inv, index)
			accept_event()
			return
		if event.is_action_pressed("inv_quick"):
			panel.quick_move(inv, index)
			accept_event()
			return
		if event.is_action_pressed("inv_split"):
			panel.split(inv, index)
			accept_event()
			return
		if event.is_action_pressed("inv_drop"):
			panel.drop(inv, index)
			accept_event()
			return
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			panel.split(inv, index)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			panel.drop(inv, index)
			accept_event()

	# Left button is handled on release so that it never fights with starting a drag.
	func _input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or not is_visible_in_tree():
			return
		if not get_global_rect().has_point(get_global_mouse_position()):
			return
		if get_viewport().gui_is_drag_successful():
			return
		if Input.is_key_pressed(KEY_SHIFT):
			panel.quick_move(inv, index)
		else:
			panel.click(inv, index)

	func _get_drag_data(_at: Vector2) -> Variant:
		var s: Dictionary = inv.get_slot(index)
		if s.is_empty():
			return null
		var preview := ColorRect.new()
		preview.color = Items.color(s["id"])
		preview.custom_minimum_size = Vector2(InventoryPanel.SLOT - 8.0, InventoryPanel.SLOT - 8.0)
		preview.size = preview.custom_minimum_size
		var l := Label.new()
		l.text = "%s %d" % [Items.glyph(s["id"]), int(s["count"])]
		l.add_theme_color_override("font_color", Color.BLACK)
		preview.add_child(l)
		set_drag_preview(preview)
		panel.held = {}
		return {"inv": inv, "index": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if not (data is Dictionary) or not data.has("inv") or not data.has("index"):
			return false
		var src: Inventory = data["inv"]
		var from: int = data["index"]
		if src == null or src.is_slot_empty(from):
			return false
		if src == inv and from == index:
			return false
		return true

	func _drop_data(_at: Vector2, data: Variant) -> void:
		Inventory.move(data["inv"], data["index"], inv, index)
		panel._refresh()


## Put the panel in the middle of the screen. (Done by hand: its size changes with the mode.)
func _center() -> void:
	var host := get_parent_control()
	if host == null:
		return
	size = get_combined_minimum_size()
	position = ((host.size - size) * 0.5).floor()
