class_name V3Hints
extends CanvasLayer
## What to press, said over the Hero's head beside the first thing that needs it (`format: 3` caves). Each is said
## until you have done it once; the save remembers (`learned:<name>` in Game.flags).

const PADS := {"move_up": "UP", "move_down": "DOWN", "tool": "LT", "attack": "X"}
const NEAR := {"climb": 1.6, "lantern": 4.0, "dam": 2.5}     # tiles
const WAIT := 20                                 # frames beside it before it is said: no flicker as you run past

var cave                                         # CaveV3
var label := Label.new()
var pad := false                                 # the last thing touched was a gamepad
var now := ""
var _t := 0


func _init(c) -> void:
	cave = c
	layer = GloomLight.HUD_LAYER
	label.size = Vector2(320, 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("f0dcae"))
	label.add_theme_color_override("font_outline_color", Color("120a08"))
	label.add_theme_constant_override("outline_size", 8)
	label.visible = false
	add_child(label)


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		pad = false
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		pad = true


func key(action: String) -> String:
	return PADS[action] if pad else OS.get_keycode_string(Controls.BINDINGS[action][0][0]).to_upper()


func words(what: String) -> String:
	match what:
		"climb": return "%s to climb" % key("move_up")
		"lantern": return "Hold %s to raise your lantern" % key("tool")
		"dive": return "%s to dive" % key("move_down")
		"dam": return "%s to strike it" % key("attack")
	return ""


static func learned(what: String) -> bool:
	return Game.flags.get("learned:" + what, false)


## Once a physics frame, from the cave.
func step() -> void:
	var h: HeroSide = cave.hero
	if h.state == HeroSide.CLIMB:
		Game.flags["learned:climb"] = true
	if h.diving and h.iy > 0.5:
		Game.flags["learned:dive"] = true
	if cave.dams.any(func(d): return d.hits > 0):
		Game.flags["learned:dam"] = true
	var want := wanted()
	if now == "lantern" and h.raised >= 1.0 and _opening():
		Game.flags["learned:lantern"] = true
	_t = _t + 1 if want == now and want != "" else 0
	now = want
	label.visible = now != "" and _t >= WAIT
	if label.visible:
		label.text = words(now)
		label.position = h.get_global_transform_with_canvas().origin + Vector2(-label.size.x / 2.0, -96.0)


func wanted() -> String:
	if cave.deep(cave.hero):
		return "" if learned("dive") or cave.hero.diving else "dive"
	if not learned("lantern") and cave.roots.any(func(r): return cave.letter(r.cells[0]) == "r" and _near(r.cells, "lantern")):
		return "lantern"
	if not learned("dam") and cave.dams.any(func(d): return d.t == 0 and _near(d.cells, "dam")):
		return "dam"
	if not learned("climb") and cave.hero.state == HeroSide.NORMAL and _near(_climbs(), "climb"):
		return "climb"
	return ""


func _opening() -> bool:
	return cave.roots.any(func(r): return r.open > 0.0 and r.open < 1.0)


func _near(cells: Array, what: String) -> bool:
	var at: Vector2 = cave.hero.position
	return cells.any(func(c):
		var to: Vector2 = cave.cell_rect(c).get_center()
		return at.distance_to(to) <= NEAR[what] * 32.0 and cave.clear_line(at, to))


## The squares of root round the Hero.
func _climbs() -> Array:
	var c: Vector2i = cave.cell_of(cave.hero.position)
	var out := []
	for y in range(-2, 2):
		for x in range(-1, 2):
			if cave.letter(c + Vector2i(x, y)) == "H":
				out.append(c + Vector2i(x, y))
	return out
