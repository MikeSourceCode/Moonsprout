class_name Inventory
extends RefCounted
## A grid of item slots: the lander has 8 x 8, each astronaut 2 x 2. No UI in here (see
## inventory_panel.gd), so it can be tested headless and used by anything (loot, building costs...).
##
## A slot is {} (empty) or {"id": String, "count": int}. The rules every method keeps:
##   - 1 <= count <= Items.stack_max(id)  (a slot is never zero, never over a full stack)
##   - ids are valid items (see items.gd)
## The static move() is the one place that moves stacks between slots and inventories, so the
## total number of any item can only change through add() and remove().

signal changed

var width: int
var height: int
var slots: Array = []


func _init(w := 2, h := 2) -> void:
	width = w
	height = h
	slots.resize(w * h)
	for i in slots.size():
		slots[i] = {}


func size() -> int:
	return slots.size()


func get_slot(i: int) -> Dictionary:
	return slots[i] if _valid(i) else {}


func is_slot_empty(i: int) -> bool:
	return not _valid(i) or (slots[i] as Dictionary).is_empty()


func _valid(i: int) -> bool:
	return i >= 0 and i < slots.size()


# ---------------------------------------------------------------- adding and removing
## Put items in: tops up existing stacks first, then uses empty slots.
## Returns how many did NOT fit (0 = everything went in).
func add(id: String, count: int) -> int:
	if count <= 0 or not Items.is_valid(id):
		return maxi(count, 0)
	var left := count
	var stack_max := Items.stack_max(id)
	for s: Dictionary in slots:
		if left <= 0:
			break
		if not s.is_empty() and s["id"] == id and int(s["count"]) < stack_max:
			var put := mini(left, stack_max - int(s["count"]))
			s["count"] = int(s["count"]) + put
			left -= put
	for i in slots.size():
		if left <= 0:
			break
		if (slots[i] as Dictionary).is_empty():
			var put := mini(left, stack_max)
			slots[i] = {"id": id, "count": put}
			left -= put
	if left != count:
		changed.emit()
	return left


## How many of `id` would fit right now.
func room_for(id: String) -> int:
	if not Items.is_valid(id):
		return 0
	var stack_max := Items.stack_max(id)
	var room := 0
	for s: Dictionary in slots:
		if s.is_empty():
			room += stack_max
		elif s["id"] == id:
			room += stack_max - int(s["count"])
	return room


## Take items out. Returns how many were actually removed (less than asked if there were fewer).
func remove(id: String, count: int) -> int:
	if count <= 0:
		return 0
	var left := count
	for i in range(slots.size() - 1, -1, -1):
		if left <= 0:
			break
		var s: Dictionary = slots[i]
		if not s.is_empty() and s["id"] == id:
			var take := mini(left, int(s["count"]))
			_take(i, take)
			left -= take
	if left != count:
		changed.emit()
	return count - left


func count_of(id: String) -> int:
	var n := 0
	for s: Dictionary in slots:
		if not s.is_empty() and s["id"] == id:
			n += int(s["count"])
	return n


## id -> total count, for everything inside.
func totals() -> Dictionary:
	var t := {}
	for s: Dictionary in slots:
		if not s.is_empty():
			t[s["id"]] = int(t.get(s["id"], 0)) + int(s["count"])
	return t


func clear() -> void:
	for i in slots.size():
		slots[i] = {}
	changed.emit()


## Take up to `n` (all when n < 0) out of one slot and return what came out: {id, count}, or {} if empty.
func take_slot(i: int, n := -1) -> Dictionary:
	if not _valid(i) or is_slot_empty(i):
		return {}
	var s: Dictionary = slots[i]
	var got := int(s["count"]) if n < 0 else mini(n, int(s["count"]))
	var id: String = s["id"]
	_take(i, got)
	changed.emit()
	return {"id": id, "count": got}


func _take(i: int, n: int) -> void:
	var s: Dictionary = slots[i]
	s["count"] = int(s["count"]) - n
	if int(s["count"]) <= 0:
		slots[i] = {}


# ---------------------------------------------------------------- moving (drag and drop)
## Move part or all of a stack from one slot to another, in the same or in another inventory.
##   - into an empty slot: the stack (or `amount` of it) goes there
##   - onto the same item: they merge up to a full stack, the rest stays where it was
##   - onto a different item: the two swap, but only when moving the WHOLE stack
## amount < 0 means "the whole stack". Returns false when nothing happened.
static func move(src: Inventory, from: int, dst: Inventory, to: int, amount := -1) -> bool:
	if src == null or dst == null or not src._valid(from) or not dst._valid(to):
		return false
	if src == dst and from == to:
		return false
	var a: Dictionary = src.slots[from]
	if a.is_empty():
		return false
	var n := int(a["count"]) if amount < 0 else mini(amount, int(a["count"]))
	if n <= 0:
		return false
	var b: Dictionary = dst.slots[to]
	if b.is_empty():
		dst.slots[to] = {"id": a["id"], "count": n}
		src._take(from, n)
	elif b["id"] == a["id"]:
		var moved := mini(n, Items.stack_max(b["id"]) - int(b["count"]))
		if moved <= 0:
			return false
		b["count"] = int(b["count"]) + moved
		src._take(from, moved)
	else:
		if n != int(a["count"]):
			return false                              # no partial swaps
		src.slots[from] = b
		dst.slots[to] = a
	src.changed.emit()
	if dst != src:
		dst.changed.emit()
	return true


## Shift-click: move as much of slot `i` as fits into `target`. Returns how many moved.
func quick_transfer(i: int, target: Inventory) -> int:
	if not _valid(i) or target == null or target == self:
		return 0
	var s: Dictionary = slots[i]
	if s.is_empty():
		return 0
	var before := int(s["count"])
	var left := target.add(s["id"], before)
	var moved := before - left
	if moved > 0:
		_take(i, moved)
		changed.emit()
	return moved


## Right-click: put half of a stack (rounded down) into the first empty slot of this inventory.
func split_half(i: int) -> bool:
	if not _valid(i):
		return false
	var s: Dictionary = slots[i]
	if s.is_empty() or int(s["count"]) < 2:
		return false
	for j in slots.size():
		if (slots[j] as Dictionary).is_empty():
			return Inventory.move(self, i, self, j, int(s["count"]) / 2)
	return false


## Merge half-full stacks and order the contents by category, then name. Totals never change.
func sort_items() -> void:
	var t := totals()
	var ids: Array = t.keys()
	ids.sort_custom(func(x: String, y: String) -> bool:
		var cx := Items.CATEGORIES.find(Items.category(x))
		var cy := Items.CATEGORIES.find(Items.category(y))
		if cx != cy:
			return cx < cy
		return Items.display_name(x) < Items.display_name(y))
	for i in slots.size():
		slots[i] = {}
	var next := 0
	for id: String in ids:
		var left: int = t[id]
		var stack_max := Items.stack_max(id)
		while left > 0 and next < slots.size():
			var put := mini(left, stack_max)
			slots[next] = {"id": id, "count": put}
			next += 1
			left -= put
	changed.emit()


# ---------------------------------------------------------------- saving
## A plain array for JSON: one entry per slot, null for an empty slot.
func to_array() -> Array:
	var out: Array = []
	for s: Dictionary in slots:
		out.append(null if s.is_empty() else {"id": s["id"], "count": s["count"]})
	return out


## Restore from to_array() output. Unknown items, bad counts and extra entries are dropped.
func from_array(arr: Variant) -> void:
	for i in slots.size():
		slots[i] = {}
	if arr is Array:
		for i in mini((arr as Array).size(), slots.size()):
			var e: Variant = arr[i]
			if e is Dictionary:
				var id := str((e as Dictionary).get("id", ""))
				var n := int((e as Dictionary).get("count", 0))
				if Items.is_valid(id) and n > 0:
					slots[i] = {"id": id, "count": mini(n, Items.stack_max(id))}
	changed.emit()
