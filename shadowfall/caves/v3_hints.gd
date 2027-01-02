class_name V3Hints
extends CanvasLayer
## What to press, said over the Hero's head beside the first thing that needs it (`format: 3` caves). Each is said
## once in a game, the first time it helps, or never if he has done it already; the save remembers (`learned:<name>` in
## Game.flags). He wants to find things out alone (user, 2027-01-01). Only a guardian's hall says its own.

const NEAR := {"climb": 1.6, "lantern": 4.0, "dam": 2.5, "strike": 2.5, "knot": 2.5, "push": 1.5, "sleeper": 5.0}     # tiles
const DEEP := 6                                  # rows of air under an edge worth a look down
const STUCK := 70                                # frames of leaning on a stone that won't go
const READ := 150                                # frames the words on the first sleeper stay
const SHOWN := 90                                # frames any words stay at least, so what is said once can be read
const ROOMS := 3                                 # he has been in: now a map is worth a look
const WAIT := 20                                 # frames beside it before it is said: no flicker as you run past

var cave                                         # CaveV3
var label := Label.new()
var now := ""
var _t := 0
var _said := 0                                   # frames the words have been up


func _init(c) -> void:
	cave = c
	layer = GloomLight.HUD_LAYER
	label.size = Vector2(420, 26)
	label.add_theme_font_override("font", UiStyle.plain())
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("f0dcae"))
	label.add_theme_color_override("font_outline_color", Color("120a08"))
	label.add_theme_constant_override("outline_size", 8)
	label.visible = false
	add_child(label)


func _exit_tree() -> void:
	if _said > 0 and cave.guardian == null:          # he left with the words still up: they were said
		Game.flags["learned:" + now] = true


func words(what: String) -> String:
	match what:
		"climb": return "%s to climb" % Controls.key("move_up")
		"lantern": return "Hold %s to raise your lantern" % Controls.key("tool")
		"dive": return "%s to dive" % Controls.key("move_down")
		"dam", "strike", "knot": return "%s to strike it" % Controls.key("attack")
		"push": return "Push it. Hold %s and step back to pull it" % Controls.key("interact")
		"look": return "Hold %s to look down" % Controls.key("move_down")
		"stuck": return "Hold %s and step back to pull it" % Controls.key("interact")
		"chest": return "%s to open" % Controls.key("interact")
		"sleeper": return "Asleep. Light wakes it"
		"map": return "%s for your map" % Controls.key("map")
		"dash": return "%s, then %s to dash across" % [Controls.key("jump"), Controls.key("dash")]
	return what                                      # a guardian says it in full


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
	if cave.rubble.any(func(b): return b.hits > 0):
		Game.flags["learned:strike"] = true
	if cave.knots.any(func(k): return k.cut):
		Game.flags["learned:knot"] = true
	if cave.boulders.any(func(b): return absf(b.position.x - b.home.x) > 16.0):
		Game.flags["learned:push"] = true
	if cave.down_t > 20:
		Game.flags["learned:look"] = true
	if h.state == HeroSide.DASH:
		Game.flags["learned:dash"] = true
	var want := wanted()
	if now == "lantern" and h.raised >= 1.0 and _opening():
		Game.flags["learned:lantern"] = true
	if cave.guardian == null:
		if _said > 0 and not learned(now):           # up: it stays long enough to read, then goes for good
			if (_said < SHOWN and now != "push") or (want == now and (now != "sleeper" or _said < READ)):
				want = now
			else:                                       # (the stone's words go as soon as he leaves it, and come back if they were not read)
				Game.flags["learned:" + now] = _said >= SHOWN
				want = ""
		if learned(want):
			want = ""
	_t = _t + 1 if want == now and want != "" else 0
	now = want
	label.visible = now != "" and (_t >= WAIT or cave.guardian != null)
	_said = _said + 1 if label.visible else 0
	if label.visible:
		label.text = words(now)
		label.position = h.get_global_transform_with_canvas().origin + Vector2(-label.size.x / 2.0, -96.0)


func wanted() -> String:
	if cave.guardian:                                # no tips in his hall: it shows what to do
		return cave.guardian.hint()
	if not learned("stuck") and cave.boulders.any(func(b): return b.stuck > STUCK and cave.beam_at(b.position, 2.0 * 32.0) == null and absf(b.position.x - b.home.x) > 16.0 and absf(b.position.y - b.home.y) < 4.0):
		return "stuck"                              # not one that has fallen: that did its work
	if cave.chests.values().has(true):
		Game.flags["learned:chest"] = true
	if not learned("chest") and cave.chest_near().x >= 0:
		return "chest"
	if cave.deep(cave.hero):
		if cave.hero.diving:
			return ""
		return "" if learned("dive") else "dive"
	if not learned("lantern") and cave.roots.any(func(r): return cave.letter(r.cells[0]) == "r" and not cave.drowned(r) and _near(r.cells, "lantern")):
		return "lantern"
	if not learned("sleeper") and cave.monsters.get_children().any(func(m): return m is V3Foe and m.asleep and _near([cave.cell_of(m.position)], "sleeper")):
		return "sleeper"
	if not learned("dam") and cave.dams.any(func(d): return d.t == 0 and _near(d.cells, "dam")):
		return "dam"
	if not learned("strike") and cave.rubble.any(func(b): return b.hits == 0 and _near(b.cells, "strike")):
		return "strike"
	if not learned("knot") and cave.knots.any(func(k): return not k.cut and cave.hero.position.y > cave.cell_rect(cave.knot_foot(k)).position.y and _near([cave.knot_foot(k)], "knot")):
		return "knot"
	if not learned("push") and cave.hero.is_on_floor() and cave.boulders.any(func(b): return _beside(b)):
		return "push"
	if not learned("dash") and Game.has_ability("dash") and cave.hero.position.distance_to(cave._cell_spot(V3Webs._cell(cave.level.setting("power")))) < 64.0:
		return "dash"
	if not learned("climb") and cave.hero.state == HeroSide.NORMAL and _near(_climbs(), "climb"):
		return "climb"
	if not learned("look") and _over_a_drop():
		return "look"
	if not learned("map") and CaveMap.can_open(cave) and Game.flags.get("seen:" + cave.file, {}).size() >= ROOMS:
		return "map"
	return ""


func _beside(b: V3Props.Boulder) -> bool:
	return absf(b.rect().end.y - cave.hero.rect().end.y) < 5.0 and absf(b.position.x - cave.hero.position.x) <= NEAR.push * 32.0


## He stands still by the edge of a deep drop.
func _over_a_drop() -> bool:
	var h: HeroSide = cave.hero
	if not h.is_on_floor() or absf(h.velocity.x) > 5.0:
		return false
	var at: Vector2i = cave.cell_of(h.position)
	for d in [-1, 1]:
		for x in [1, 2]:
			var c := at + Vector2i(d * x, 0)
			if cave.solid(cave.letter(c)):
				break
			if range(1, DEEP + 2).all(func(y): return cave.letter(c + Vector2i(0, y)) in ".$"):
				return true
	return false


func _opening() -> bool:
	return cave.roots.any(func(r): return r.open > 0.0 and r.open < 1.0)


func _near(cells: Array, what: String) -> bool:
	var at: Vector2 = cave.hero.position
	return cells.any(func(c):
		var to: Vector2 = cave.cell_rect(c).get_center()
		return at.distance_to(to) <= NEAR[what] * 32.0 and cave.clear_line(at, to + (at - to).limit_length(24.0)))      # to its near side: it may be solid


## The squares of root round the Hero.
func _climbs() -> Array:
	var c: Vector2i = cave.cell_of(cave.hero.position)
	var out := []
	for y in range(-2, 2):
		for x in range(-1, 2):
			if cave.letter(c + Vector2i(x, y)) == "H":
				out.append(c + Vector2i(x, y))
	return out
