class_name V3Doors
extends RefCounted
## A land's caves as one system (docs: levels/README.md "Cave systems"): doors from one area (level file) into the next, what is
## remembered of each area, and the way in and out of the whole. Header lines of an area:
##   system: underoak                          the system it belongs to
##   mouth: yes | side                         its `E` goes to the map: the system's one mouth, or a side mouth, shut
##                                             on the map until he has come out of it once (or had finished that cave before)
##   door 1: v3/02_the_root_cellars.txt 2      the squares `1` are an opening: where to, and the door he comes out of
##   door 1 lodes: 2                           shut until he carries this many of the system's lodes (sockets beside it)
##   door 1 cut: here | far                    shut by a knot of root until he strikes it: from this side, or from the other
##   map: 112, 8                               where its top left square lies on the map of the whole (ui/cave_map.gd)
## What his hands did stays done: Game.flags["area:" + file] = {"dam 0": true, "thin 2": true, ...}. Knots, chests, ore and lodes have
## flags of their own. What moves by itself (stones, planks, shelves, foes) is back each time he comes in.

const T := 32.0
const COLD := Color("dfe8ec")                    # a lode's light (V3Prize)
const BARK := Color("3c2e22")
const PALE := Color("a89c84")

var cave                                         # CaveV3
var system := ""
var list := {}                                   # letter -> {n, cells, file, to, lodes, cut, open, side: the way out of the rock}
var held := ""                                   # the door he has just come out of: it waits until he has let go of it


func _init(c) -> void:
	cave = c
	system = cave.level.setting("system")
	for n: String in cave.level.doors():
		var d: Dictionary = cave.level.doors()[n]
		d["side"] = 1 if not cave.solid(cave.level.at(d.box.end.x, d.box.end.y - 1)) else -1
		d["open"] = true
		list[n] = d
		if not can_open(d):
			_shut(d, true)


## Nothing holds this door shut.
func can_open(d: Dictionary) -> bool:
	return lodes(system) >= d.lodes and (d.cut == "" or Game.flags.get(cut_flag(cave.file, d), false))


func _shut(d: Dictionary, shut: bool) -> void:
	d.open = not shut
	for c: Vector2i in d.cells:
		cave.set_letter(c, "#" if shut else d.n)


## Both sides of a door know one flag.
static func cut_flag(file: String, d: Dictionary) -> String:
	var ends := ["%s %s" % [file, d.n], "%s %s" % [d.file, d.to]]
	ends.sort()
	return "door_cut:" + ends[0]


## Has something let go since (a lode in his hand)?
func look_again() -> void:
	for d in list.values():
		if not d.open and can_open(d):
			_shut(d, false)
			var at := Vector2(d.box.get_center()) * T
			cave.juice.dust(at + Vector2(d.side * T, T), 14)
			CaveSound.play("rock_break")
			cave.juice.shake.add(2, 8)


## The sword on a square of rock: a door's knot, from the side it can be cut.
func struck(cell: Vector2i) -> void:
	for d in list.values():
		if not d.open and d.cut == "here" and cell in d.cells:
			Game.flags[cut_flag(cave.file, d)] = true
			for c: Vector2i in d.cells:
				cave.juice.chips(cave.cell_rect(c).get_center(), Color("4a3a2a"))
			CaveSound.play("creak")
			look_again()
			Game.save()


## The door whose opening he has walked into, or "".
func walked_in(r: Rect2) -> String:
	var touching := ""
	for n in list:
		if list[n].open and r.intersects(Rect2(Vector2(list[n].box.position) * T, Vector2(list[n].box.size) * T)):
			touching = n
	if held != "":
		if touching == "" and cave.hero.ix * list[held].side >= 0.0:      # (holding on into the door he came by: not again)
			held = ""
		return ""
	return touching


## The square before a door, on its floor.
func front(n: String) -> Vector2i:
	var d: Dictionary = list[n]
	return Vector2i(d.box.end.x if d.side > 0 else d.box.position.x - 1, d.box.end.y - 1)


## Beside the way out to the map, on the floor.
func by_the_exit() -> Vector2i:
	var e: Vector2i = cave.level.find("E")[-1]
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.ZERO]:
		if not cave.solid(cave.letter(e + d)):
			var c: Vector2i = e + d
			while not cave.solid(cave.letter(c + Vector2i.DOWN)):
				c.y += 1
			if d != Vector2i.ZERO or c != e:
				return c
	return cave.level.start()


## Its name, small, the first time he is in this area.
func say_name() -> void:
	if system == "" or kept("name"):
		return
	keep("name")
	var on := CanvasLayer.new()
	on.layer = GloomLight.HUD_LAYER
	var words := Label.new()
	words.text = cave.level.setting("name")
	words.position = Vector2(28, 492)
	words.add_theme_font_override("font", UiStyle.plain())
	words.add_theme_font_size_override("font_size", 20)
	words.add_theme_color_override("font_color", Color("d8d2bc"))
	words.add_theme_color_override("font_outline_color", Color("120a08"))
	words.add_theme_constant_override("outline_size", 6)
	words.modulate.a = 0.0
	on.add_child(words)
	cave.add_child(on)
	var tw := words.create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(words, "modulate:a", 1.0, 0.4)
	tw.tween_interval(2.0)
	tw.tween_property(words, "modulate:a", 0.0, 0.6)
	tw.tween_callback(on.queue_free)


# ---------------------------------------------------------------- what is remembered

func _area() -> Dictionary:
	return Game.flags.get("area:" + cave.file, {})


func kept(what: String) -> bool:
	return system != "" and _area().has(what)


func keep(what: String) -> void:
	if system == "" or kept(what):
		return
	var a := _area()
	a[what] = true
	Game.flags["area:" + cave.file] = a
	Game.save()


## Lamps that stood on other squares before the walls grew (2027-01-02), for older saves: where one stands now -> where it stood.
##   lamps were: 55,13 > 64,13; 81,15 > 97,15
static func lamps_were(lf: LevelFile) -> Dictionary:
	var out := {}
	for one in lf.setting("lamps were").split(";", false):
		var n := one.replace(">", ",").split_floats(",")
		out[Vector2i(int(n[2]), int(n[3]))] = Vector2i(int(n[0]), int(n[1]))
	return out


## Has he lit this lamp, in this save or before the walls grew?
static func lamp_known(file: String, lf: LevelFile, cell: Vector2i) -> bool:
	var was: Vector2i = lamps_were(lf).get(cell, cell)
	var known: Dictionary = Game.flags.get("area:" + file, {})
	return known.has("lamp %d,%d" % [cell.x, cell.y]) or known.has("lamp %d,%d" % [was.x, was.y])


func lamp_lit(cell: Vector2i) -> void:
	if system != "":
		keep("lamp %d,%d" % [cell.x, cell.y])
		Game.flags["system:" + system] = {"area": cave.file, "lamp": [cell.x, cell.y]}


# ---------------------------------------------------------------- the system as a whole (reads level files)

static func areas(of: String) -> Array[LevelFile]:
	var out: Array[LevelFile] = []
	if of != "":
		for f in Paths.level_files("v3"):
			var lf := LevelFile.load_file(Paths.level(f))
			if lf.setting("system") == of:
				lf.path = f
				out.append(lf)
	return out


## Was this cave finished, under its new name or the old one's?
static func finished(file: String, lf: LevelFile) -> bool:
	return Game.flags.get("cave_done:" + file, false) or Game.flags.get("cave_done:" + lf.setting("replaces"), false)


## How many of the system's lodes he carries. (A Light Stone is no lode.)
static func lodes(of: String) -> int:
	return areas(of).filter(func(lf): return lf.setting("stone") == "" and not lf.find("*").is_empty() and finished(lf.path, lf)).size()


static func mouth(of: String) -> String:
	for lf in areas(of):
		if lf.setting("mouth") == "yes":
			return lf.path
	return ""


## A side mouth nobody has come out of yet. Whoever had finished that cave before, or had met its guardian, finds it open.
static func rooted(file: String, lf: LevelFile) -> bool:
	return lf.setting("mouth") == "side" and not Game.flags.get("side_open:" + file, false) and not finished(file, lf) \
		and not Game.flags.get(Guardian.flag("_met", lf.setting("guardian")), false)


## From the map into a Mine: at a side mouth there and then; at the system's mouth where he lit his last lamp.
static func from_the_map(a: Dictionary) -> Dictionary:
	var b := CaveV3.swap(a)
	var lf := LevelFile.load_file(Paths.level(b["file"]))
	if lf.setting("system") == "":
		return a
	b = b.duplicate()
	if lf.setting("mouth") == "side":
		b["side"] = true
		return b
	var last: Dictionary = Game.flags.get("system:" + lf.setting("system"), {})
	if last.has("lamp") and FileAccess.file_exists(Paths.level(str(last.area))):
		b["file"] = last.area
		var lamp := Vector2i(int(last.lamp[0]), int(last.lamp[1]))
		var now = lamps_were(LevelFile.load_file(Paths.level(str(last.area)))).find_key(lamp)
		b["lamp"] = now if now != null else lamp
	return b


# ---------------------------------------------------------------- drawing (v3_look.gd calls it, behind the Hero)

## A way through the rock: black, uneven, with a little of the next area's air in it. Shut by stone it has sockets for the
## lodes it waits for; shut by roots, a knot that is pale on the side it can be cut from.
func draw(look: V3Look, ci: CanvasItem) -> void:
	for n in list:
		var d: Dictionary = list[n]
		var box := Rect2(Vector2(d.box.position) * T, Vector2(d.box.size) * T)
		if not look.view.grow(90.0).intersects(box):
			continue
		var key: Vector2i = d.box.position
		var mouth_x: float = box.end.x if d.side > 0 else box.position.x
		var deep: float = -d.side * box.size.x
		var hole := PackedVector2Array([Vector2(mouth_x, box.end.y + 1.0)])
		for i in 9:                                   # up the edge, over, and into the rock
			var t := i / 8.0
			var lift := sin(t * PI * 0.5)
			hole.append(Vector2(mouth_x + deep * (0.06 + 0.5 * t * t) + 3.0 * (look.rnd(key, i) - 0.5), lerpf(box.end.y - 20.0, box.position.y + 4.0, lift) + 4.0 * look.rnd(key, i + 20)))
		hole.append(Vector2(mouth_x + deep, box.position.y + 10.0))
		hole.append(Vector2(mouth_x + deep, box.end.y + 1.0))
		ci.draw_colored_polygon(hole, look.ramp[0].darkened(0.55))
		for i in 6:                                   # its lip: worn stone, darker as it goes in
			ci.draw_line(hole[i + 1], hole[i + 2], look.ramp[3].lerp(look.ramp[1], i / 6.0), 4.0 - i * 0.4)
		if d.open:
			for i in 4:
				ci.draw_rect(Rect2(mouth_x + (deep * (0.35 + 0.16 * i) if deep > 0 else deep * (0.35 + 0.16 * i) - 10.0), box.end.y - 50.0 + i * 5.0, 10.0, 48.0 - i * 6.0), Color(look.ramp[4], 0.05 + 0.03 * i))
			ci.draw_line(Vector2(mouth_x, box.end.y), Vector2(mouth_x + deep, box.end.y), look.ramp[2], 2.0)
		elif d.cut != "":
			_knot(look, ci, d, box)
		else:
			_slab(look, ci, d, box, mouth_x, deep)
		if d.lodes > 0:
			_sockets(look, ci, d, box)


func _slab(look: V3Look, ci: CanvasItem, d: Dictionary, box: Rect2, x: float, deep: float) -> void:
	var s := signf(deep)
	var face := PackedVector2Array([Vector2(x + s * 9.0, box.end.y), Vector2(x + s * 7.0, box.end.y - 44.0), Vector2(x + s * 16.0, box.position.y + 22.0), Vector2(x + s * 30.0, box.position.y + 9.0), Vector2(x + deep, box.position.y + 8.0), Vector2(x + deep, box.end.y)])
	var lit := look.ramp[2].lerp(look.ramp[1], 0.45)
	var gone := Color(look.ramp[0].darkened(0.3), 1.0)
	ci.draw_polygon(face, PackedColorArray([lit, lit, lit, lit.lerp(gone, 0.4), gone, gone]))      # its face in the light, its back in the rock
	for i in 3:
		ci.draw_line(face[i], face[i + 1], look.ramp[4].lerp(look.ramp[3], 0.5), 2.5)
	for i in 3:                                       # the grain of the stone
		var y := box.end.y - 16.0 - i * 21.0
		ci.draw_line(Vector2(x + s * 12.0, y), Vector2(x + s * (26.0 + 12.0 * look.rnd(d.box.position, i)), y - 5.0), look.ramp[1], 1.5)


## One hollow in the rock over the opening for each lode: black, or full of its cold light.
func _sockets(look: V3Look, ci: CanvasItem, d: Dictionary, box: Rect2) -> void:
	var have := lodes(system) if d.n not in _have else int(_have[d.n])
	_have[d.n] = have
	for i in int(d.lodes):
		var at := Vector2((box.end.x - 20.0 if d.side > 0 else box.position.x + 20.0) - d.side * i * 26.0, box.position.y - 15.0)
		look._blob(ci, at, Vector2(11, 12), look.ramp[3], i)
		look._blob(ci, at + Vector2(0, 1), Vector2(8, 9), look.ramp[0].darkened(0.4), i + 3)
		if i < have:
			var k := 0.85 + 0.15 * sin(look.clock * TAU / V3Prize.BREATH + i)
			for g in 4:
				ci.draw_circle(at, 22.0 - g * 5.0, Color(COLD, 0.06 * k))
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, 5), at + Vector2(-5, -2), at + Vector2(-1, -7), at + Vector2(4, -3), at + Vector2(5, 4)]), Color(COLD, k))


var _have := {}                                  # letter -> lodes when last counted (files are read for it)


func _knot(look: V3Look, ci: CanvasItem, d: Dictionary, box: Rect2) -> void:
	for i in 9:
		var key := Vector2i(d.box.position.x * 7 + i, d.box.position.y)
		var x := box.position.x + (i + 0.5) * box.size.x / 9.0
		var pts := PackedVector2Array()
		for s in 11:
			var t := s / 10.0
			pts.append(Vector2(x + sin(t * 7.0 + i * 1.7) * 9.0 + (look.rnd(key) - 0.5) * 18.0 * t, lerpf(box.position.y - 2.0, box.end.y + 4.0, t)))
		look.strip(ci, pts, 11.0, 8.0, BARK.lightened(0.12 * look.rnd(key, 1)), "bark", i * 31.0)
	if d.cut == "here":                               # dead and pale where a blade gets through
		var x := box.end.x - 6.0 if d.side > 0 else box.position.x + 6.0
		for i in 5:
			var y := box.end.y - 24.0 - i * 9.0
			look.strip(ci, PackedVector2Array([Vector2(x - 15, y + 9), Vector2(x - 5, y - 2), Vector2(x + 6, y + 4), Vector2(x + 15, y - 7)]), 8.0, 6.0, PALE.darkened(0.15 * look.rnd(d.box.position, i)), "bark", i * 17.0)


# ---------------------------------------------------------------- the fade

## Out of one area and into the next: he walks into the black, the next is built, he walks out of it. It hangs on Scenes, so
## no frame between the two is ever seen.
class Passage extends CanvasLayer:
	const FADE := 12
	var to := {}
	var black := ColorRect.new()
	var t := 0
	var there := false
	var from: Node
	static var now: Passage                          # the one under way

	static func open(args: Dictionary) -> void:
		if is_instance_valid(now):
			return
		now = Passage.new()
		now.to = args
		now.from = now._screen()
		Scenes.add_child(now)

	func _init() -> void:
		layer = GloomLight.HUD_LAYER + 1
		process_physics_priority = 10
		black.color = Color(0, 0, 0, 0)
		black.set_anchors_preset(Control.PRESET_FULL_RECT)
		black.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(black)

	func _screen() -> Node:
		return Scenes.screen if Scenes.screen else Scenes.get_tree().current_scene

	func _physics_process(_dt: float) -> void:
		if get_tree().paused:
			return
		if not there and (not is_instance_valid(from) or _screen() != from):      # gone elsewhere meanwhile (the pause menu)
			queue_free()
		elif not there:
			t += 1
			black.color.a = minf(1.0, float(t) / FADE)
			if t > FADE:
				there = true
				t = -3                                 # black until the area has been drawn
				Scenes.goto("cave", to)
		if not there or is_queued_for_deletion():
			return
		var s := _screen()
		if not (s is CaveV3 and s.hero):
			if Scenes.current != "cave":               # gone elsewhere meanwhile
				queue_free()
			return
		t += 1
		black.color.a = clampf(1.0 - float(t) / FADE, 0.0, 1.0)
		if t >= FADE:
			queue_free()
