extends SceneTree
## Controller button pictures: every button name used in the hints has an SVG, and the HUD swaps text for pictures.
var fails := 0
func _check(name: String, ok: bool, extra := "") -> void:
	if not ok: fails += 1
	print("%s %s %s" % ["ok  " if ok else "FAIL", name, extra])
func _initialize() -> void:
	for k in Gamepad.GLYPH_NAMES:
		_check("icon for %s" % k, Gamepad.glyph_texture(k) != null)
	_check("RT / X uses RT", Gamepad.glyph_texture("RT / X") == Gamepad.glyph_texture("RT"))
	_check("Back+A uses Back", Gamepad.glyph_texture("Back+A") == Gamepad.glyph_texture("Back"))
	_check("Left stick has no picture", Gamepad.glyph_texture("Left stick") == null)
	for row in Gamepad.CONTROLS:
		var r: Control = Gamepad.hint_row(row[2])
		_check("help cell '%s'" % row[2], r.get_child_count() > 0)
		r.free()
	for act in Gamepad.ACTION_PAD:
		var n: String = Gamepad.ACTION_PAD[act]
		if n.split("/")[0].split("+")[0].strip_edges() in Gamepad.GLYPH_NAMES:
			continue
		_check("action %s has a picture or is a stick" % act, false, n)
	var b := Button.new()
	Gamepad.using_pad = false
	Gamepad.set_hint(b, "interact", "Open")
	_check("keyboard: text hint", b.text == "[E]  Open" and b.icon == null, b.text)
	Gamepad.using_pad = true
	Gamepad.set_hint(b, "interact", "Open")
	_check("pad: picture, plain label", b.text == "Open" and b.icon != null)
	Gamepad.set_hint_from_text(b, "interact", "(Y)  Repair the relay")
	_check("pad: prefix stripped", b.text == "Repair the relay" and b.icon != null, b.text)
	Gamepad.using_pad = false
	Gamepad.set_hint_from_text(b, "interact", "[E]  Repair the relay")
	_check("keyboard again: text", b.text == "[E]  Repair the relay" and b.icon == null, b.text)
	b.free()
	print("RESULT %d failures" % fails)
	quit(1 if fails > 0 else 0)
