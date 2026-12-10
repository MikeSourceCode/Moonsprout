extends SceneTree
## Items + Inventory rules, a random fuzz, and the drag/drop UI paths.
var fails := 0
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _id(inv: Inventory, i: int) -> String:
	return String(inv.get_slot(i).get("id", ""))
func _n(inv: Inventory, i: int) -> int:
	return int(inv.get_slot(i).get("count", 0))

func _initialize() -> void:
	_run()
	print("RESULT %d failures" % fails)
	quit()

func _run() -> void:
	# registry
	var bad := 0
	for id in Items.ids():
		var d := Items.def(id)
		if Items.display_name(id) == "" or not Items.CATEGORIES.has(Items.category(id)) or Items.stack_max(id) < 1 or Items.glyph(id) == "":
			bad += 1
	_check("every item has name, known category, stack, glyph", bad == 0 and Items.ids().size() >= 14)
	_check("unknown id invalid", not Items.is_valid("nope") and Items.is_valid("battery"))

	# add / remove
	var inv := Inventory.new(2, 2)
	_check("new bag is 4 empty slots", inv.size() == 4 and inv.totals().is_empty())
	_check("add 10 rations fits one stack", inv.add("ration_pack", 10) == 0 and _n(inv, 0) == 10)
	_check("add 10 more fills 16 then spills", inv.add("ration_pack", 10) == 0 and _n(inv, 0) == 16 and _n(inv, 1) == 4)
	_check("unknown id refused", inv.add("nope", 3) == 3)
	_check("add 0 or negative is a no-op", inv.add("battery", 0) == 0 and inv.add("battery", -4) == 0 and inv.count_of("battery") == 0)
	var full := Inventory.new(1, 2)
	_check("full bag returns leftover", full.add("battery", 40) == 8 and full.count_of("battery") == 32)
	_check("remove partial", inv.remove("ration_pack", 5) == 5 and inv.count_of("ration_pack") == 15)
	_check("remove more than held returns what it could", inv.remove("ration_pack", 99) == 15 and inv.totals().is_empty())

	# move
	var a := Inventory.new(2, 2)
	var b := Inventory.new(2, 2)
	a.add("battery", 5)
	_check("move to empty slot", Inventory.move(a, 0, b, 2) and _id(b, 2) == "battery" and _n(b, 2) == 5 and a.is_slot_empty(0))
	a.add("battery", 14)
	_check("merge up to stack max, rest stays", Inventory.move(a, 0, b, 2) and _n(b, 2) == 16 and _n(a, 0) == 3)
	a.add("water_tank", 2)
	_check("swap different items (whole stack)", Inventory.move(a, 1, b, 2) and _id(b, 2) == "water_tank" and _id(a, 1) == "battery" and _n(a, 1) == 16)
	_check("partial move onto a different item fails", not Inventory.move(a, 0, b, 2, 1))
	_check("same slot is a no-op", not Inventory.move(a, 0, a, 0))
	_check("moving an empty slot fails", not Inventory.move(a, 3, b, 0))
	_check("out-of-range fails", not Inventory.move(a, 9, b, 0) and not Inventory.move(a, 0, b, -1))
	_check("partial move to empty slot", Inventory.move(a, 1, b, 0, 4) and _n(b, 0) == 4 and _n(a, 1) == 12)
	_check("full merge blocked", not Inventory.move(a, 1, a, 1))

	# quick transfer + split
	var src := Inventory.new(2, 2)
	var dst := Inventory.new(1, 1)
	src.add("seed_tray", 12)
	dst.add("seed_tray", 10)
	_check("quick_transfer moves what fits", src.quick_transfer(0, dst) == 6 and dst.count_of("seed_tray") == 16 and src.count_of("seed_tray") == 6)
	_check("quick_transfer into self does nothing", src.quick_transfer(0, src) == 0)
	_check("split_half", src.split_half(0) and _n(src, 0) == 3 and _n(src, 1) == 3)
	var one := Inventory.new(2, 2)
	one.add("battery", 1)
	_check("cannot split a single item", not one.split_half(0))

	# sort
	var s := Inventory.new(8, 8)
	for id in ["water_tank", "ration_pack", "battery", "ration_pack", "solar_panel"]:
		s.add(id, 3)
	s.add("ration_pack", 20)
	var before := s.totals()
	s.sort_items()
	_check("sort keeps totals", s.totals() == before)
	var cats: Array = []
	for i in s.size():
		if not s.is_slot_empty(i): cats.append(Items.CATEGORIES.find(Items.category(_id(s, i))))
	var sorted_cats := cats.duplicate(); sorted_cats.sort()
	_check("sort groups by category and packs to the front", cats == sorted_cats and not s.is_slot_empty(cats.size() - 1) and (cats.size() == s.size() or s.is_slot_empty(cats.size())))

	# save format
	var arr := s.to_array()
	var s2 := Inventory.new(8, 8)
	s2.from_array(JSON.parse_string(JSON.stringify(arr)))     # through real JSON, like a save file
	_check("array round trip through JSON", s2.totals() == s.totals())
	var g := Inventory.new(2, 2)
	g.from_array([{"id": "nope", "count": 3}, {"id": "battery", "count": -2}, {"id": "battery", "count": 9999}, 5, null, {"id": "water_tank"}, {}])
	_check("garbage entries dropped, counts clamped", g.count_of("nope") == 0 and g.count_of("battery") == Items.stack_max("battery"))
	g.from_array("not an array")
	_check("non-array input leaves a valid bag", g.size() == 4)

	# fuzz
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var invs := [Inventory.new(8, 8), Inventory.new(2, 2), Inventory.new(2, 2)]
	var ids := Items.ids()
	var total := {}
	for i in 60:
		var id: String = ids[rng.randi() % ids.size()]
		var q := rng.randi_range(1, 20)
		var left: int = (invs[rng.randi() % 3] as Inventory).add(id, q)
		if q - left > 0:
			total[id] = int(total.get(id, 0)) + q - left
	var invariant_ok := true
	for step in 2000:
		var x: Inventory = invs[rng.randi() % 3]
		var y: Inventory = invs[rng.randi() % 3]
		var op := rng.randi() % 5
		match op:
			0, 1: Inventory.move(x, rng.randi() % x.size(), y, rng.randi() % y.size(), [-1, 1, 3][rng.randi() % 3])
			2: x.quick_transfer(rng.randi() % x.size(), y)
			3: x.split_half(rng.randi() % x.size())
			4: if rng.randi() % 20 == 0: x.sort_items()
		var sum := {}
		for inv2 in invs:
			for i in inv2.size():
				var sl: Dictionary = inv2.get_slot(i)
				if sl.is_empty(): continue
				var c := int(sl["count"])
				if c < 1 or c > Items.stack_max(sl["id"]):
					invariant_ok = false
					print("  bad stack at step %d: %s x%d" % [step, sl["id"], c])
				sum[sl["id"]] = int(sum.get(sl["id"], 0)) + c
		if sum != total:
			invariant_ok = false
			print("  broke at step %d op %s\n   sum=%s\n   total=%s" % [step, op, sum, total])
			break
	_check("fuzz: 2000 random operations never create/lose items or break stacks", invariant_ok)

	# UI paths
	var ship := Inventory.new(8, 8)
	ship.add("battery", 10)
	var bag := Inventory.new(2, 2)
	var fake := Astronaut.new()
	fake.role = ExplorerRole.new()
	fake.inventory = bag
	var panel := InventoryPanel.new()
	root.add_child(panel)
	panel.open_lander(ship, [fake], fake)
	_check("panel opens", panel.is_open() and panel._slots.size() == 64 + 4)
	panel.click(ship, 0)
	_check("click picks up", panel.held.get("index", -1) == 0)
	panel.click(bag, 1)
	_check("second click puts it down", panel.held.is_empty() and _n(bag, 1) == 10 and ship.is_slot_empty(0))
	_check("shift-click ship<-bag", panel.quick_move(bag, 1) == 10 and ship.count_of("battery") == 10)
	_check("shift-click ship->bag", panel.quick_move(ship, 0) == 10 and bag.count_of("battery") == 10)
	_check("right-click splits", panel.split(bag, 0) or panel.split(bag, 1))
	# drag and drop through the same callbacks the engine uses
	var slot_from = null
	var slot_to = null
	for sl in panel._slots:
		if sl.inv == bag and sl.index == 0 and not bag.is_slot_empty(0): slot_from = sl
		if sl.inv == ship and sl.index == 5: slot_to = sl
	if slot_from == null:
		for sl in panel._slots:
			if sl.inv == bag and not bag.is_slot_empty(sl.index): slot_from = sl
	var data = slot_from._get_drag_data(Vector2.ZERO)
	_check("drag data from a full slot", data is Dictionary)
	_check("can drop on another slot", slot_to._can_drop_data(Vector2.ZERO, data))
	_check("cannot drop on itself", not slot_from._can_drop_data(Vector2.ZERO, data))
	_check("cannot drop junk", not slot_to._can_drop_data(Vector2.ZERO, "hello") and not slot_to._can_drop_data(Vector2.ZERO, {"x": 1}))
	var held_n: int = bag.count_of("battery") + ship.count_of("battery")
	slot_to._drop_data(Vector2.ZERO, data)
	_check("drop moves the stack, nothing lost", _id(ship, 5) == "battery" and bag.count_of("battery") + ship.count_of("battery") == held_n)
	ship.add("solar_panel", 2)
	panel.sort_ship()
	_check("sort button works", ship.count_of("solar_panel") == 2)
	var closed := [false]
	panel.closed.connect(func(): closed[0] = true)
	panel.close()
	_check("close emits closed", closed[0] and not panel.is_open())
	panel.open_personal(fake)
	_check("personal mode: only the bag", panel._slots.size() == 4 and panel.partner_of(bag) == null)
	_check("personal: shift-click does nothing", panel.quick_move(bag, 0) == 0)
