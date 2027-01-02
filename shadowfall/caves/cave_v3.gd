class_name CaveV3
extends CaveScene
## A `format: 3` cave (levels/v3/, docs/teen/redesign/caves_v3.md): the heavier Hero (HeroSide.FEEL_3), a dim
## cave the lantern opens, and the natural elements: pale roots that draw back from light, a fungus that sags,
## loose stalactites, a silt dam with water behind it, a floating log. Letters: CaveTiles.V3.
## Old caves never come here: Scenes.goto("cave") picks this scene for a file that says `format: 3`.

const CHEST_PAYS := 2                            # times what a chest on its land's map pays: these are hidden, and few
const DIM := 0.30                                # ink over the whole cave, before the lights
const LANTERN := 150.0
const LANTERN_UP := 240.0
const NICHE_LIGHT := 190.0
const REACH_UP := 4.0                            # tiles: how far a raised lantern moves things...
const REACH_NICHE := 5.0                         # ...and a lit niche
const ROOT_OPEN := 30                            # frames for pale roots to curl away
const ROOT_DARK := 120                           # unlit this long...
const ROOT_CREEP := 30                           # ...they creep back this long, then stop you again
const DAM_HITS := 2
const RUBBLE_HITS := 2
const RUMBLE := 30                               # the dam trickles and shakes, then goes
const SHOW := 140                                # frames the camera is away at the filling lake (`shows:`), the way there and a moment there
const WATER_ROW := 20                            # frames for a row of water to drain or fill
const SPIKE_BOX := Rect2(4, 16, 24, 16)
const LOUD := 5.0                                # tiles a falling stone is heard
const LOOK_AHEAD := 1.5 * 32.0
const LOOK_DOWN := 2.0 * 32.0
const FLOOR_LOW := 5.2 * 32.0                    # on a floor with only rock under it the camera stands this much higher: the floor is near the foot of the screen
const DROP := 6.0                                # squares of air under or beside him with which he is in the middle again
const WALL := 4                                  # squares of a wall to show beside a room
const ASIDE := 5.0                               # squares the camera goes off a wall at most

var brackets: Array = []
var stones: Array = []
var logs: Array = []
var _lodes: Array = []                           # where the lode was when he came in
var roots: Array = []                            # {cells, open 0..1, dark}
var niches := {}                                 # Vector2i -> lit?
var show_t := 0                                  # frames left of the look at the filling lake
var dams: Array = []                             # {cells, hits, t}
var water := {}                                  # wet squares (the letters stay as they are)
var marks: Array[Vector2i] = []                  # where the flood rises to
var draining: Array = []                         # rows of squares still to dry, top first
var filling: Array = []                          # rows still to fill, bottom first
var water_t := 0
var stubs: Array[Vector2i] = []
var breath: V3Breath
var chests := {}                                 # cell: opened, for good (a flag in the save)
var packs: Array[Vector2i] = []                  # every pack in reading order: the second says `pack 2:`
var planks: Array = []
var boulders: Array = []
var beams: Array = []
var thin: Array = []                             # patches of thin floor (t)
var rubble: Array = []                           # {cells, hits}
var knots: Array = []                            # {cells, cut}: dead root, cut from below (Y)
var caps: Array = []                             # glow caps (g) and sleeping bats (b): v3_light.gd
var roosts: Array = []
var webs: V3Webs                                 # web lines and their loads (Y L), veils (F): v3_webs.gd
var guardian: Guardian                           # a guardian's hall (guardian.gd), else null
var summons: Guardian.Summons                    # the moment before it: you have reached for the Stone
var buried := {}                                 # posts of the sextons he has killed: they stay dead for this visit
var doors: V3Doors                               # the ways into the other areas of its system, and its memory: v3_doors.gd
var veil: V3Veil                                 # the rooms he has been in (v3_veil.gd), or null
var frame_to := Vector2.ZERO                      # where the camera wants to be from him, off the bare rock (_frame)
var _framed := Vector2i(-99, -99)
var _ahead_was := 0.0
var look: V3Look
var hints: V3Hints
var down_t := 0
var ahead := 0.0


## Does this cave file (or test text) say `format: 3`?
static func wants(a: Dictionary) -> bool:
	if a.has("text"):
		return CaveTiles.is_v3(LevelFile.from_text(a["text"]))
	return str(a.get("file", "")).begins_with("v3/")


## The lands whose Mines play their new caves. The flag `caves_v3` in a save overrules it: true = every new cave there
## is, false = only old ones.
const NEW_LANDS := ["emberhold"]
## New caves that play already in a land whose other Mines still have their old ones.
const NEW_CAVES := ["v3/03_the_loomways.txt", "v3/04_the_dripping_stair.txt"]


## The powers a cave counts on (`needs:`), for a robot or a test that walks in without the game before it.
static func lend_powers(from_file: String) -> void:
	for power in LevelFile.load_file(Paths.level(from_file)).needs():
		var stone = Game.ABILITY_OF.find_key(power)
		if stone != null and stone not in Game.stones:
			Game.stones.append(stone)


## The new cave in place of the old one it replaces, where new caves are on.
static func swap(a: Dictionary) -> Dictionary:
	if not a.has("file"):
		return a
	for f in Paths.level_files("v3"):
		var lf := LevelFile.load_file(Paths.level(f))
		if lf.setting("replaces") == a["file"] and Game.flags.get("caves_v3", lf.setting("land") in NEW_LANDS or f in NEW_CAVES):
			var b := a.duplicate()
			b["file"] = f
			return b
	return a


## Which caves must be done before this Mine opens: the files (as the map knows them) that are not. A side mouth of a system
## (v3_doors.gd) names the system's mouth, until he has come out of it. Whoever has finished the cave already keeps its Mine open.
## (Its Stone in hand is no key: in old saves Maera gave it after one cave.) Nothing is shut where the old caves play.
static func shut_by(old_file: String) -> PackedStringArray:
	var out := PackedStringArray()
	var f: String = swap({"file": old_file})["file"]
	if f == old_file or Game.flags.get("cave_done:" + old_file, false):
		return out
	var lf := LevelFile.load_file(Paths.level(f))
	if V3Doors.rooted(f, lf):
		out.append(LevelFile.load_file(Paths.level(V3Doors.mouth(lf.setting("system")))).setting("replaces"))
	for power in lf.needs():                        # and a cave he could not get through without a power waits for the Stone that gives it
		if not Game.has_ability(power):
			for s in Paths.level_files("stone"):
				if LevelFile.load_file(Paths.level(s)).setting("stone") == Game.ABILITY_OF.find_key(power) and s not in out:
					out.append(s)
	return out


func build(lf: LevelFile, from_file := "") -> void:
	V3Webs.sort_out(lf)
	super(lf, from_file)
	hero.grow()
	checkpoint = _cell_spot(lf.start())
	hero.position = checkpoint
	hero.safe_spot = checkpoint
	light.dim = DIM
	light.gold = false
	light.lantern.radius = LANTERN
	min_tell = 30
	juice.stop_hit = 4
	cam.position_smoothing_speed = 8.0
	for p in parallax:
		p.visible = false                             # the old themes' backdrops
	for side in [-1.0, 1.0]:                        # the sides of the drawing are rock: only E is a way out
		var wall := StaticBody2D.new()
		var s := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(32, lf.height * TILE + 400)
		s.shape = r
		wall.position = Vector2(-16.0 if side < 0 else lf.width * TILE + 16.0, lf.height * TILE / 2.0)
		wall.add_child(s)
		add_child(wall)
	_find_things()
	look = V3Look.new()
	look.setup(self)
	doors.say_name()
	hints = V3Hints.new(self)
	add_child(hints)
	breath = V3Breath.new(self)
	add_child(breath)
	if guardian:
		add_child(guardian)
		move_child(guardian, hero.get_index())
		guardian.reset()
	elif _came_in():
		pass
	elif Guardian.waits(self) != "" and Game.flags.get(Guardian.flag("_met", lf.setting("guardian")), false):
		var last: Vector2i = niches.keys().reduce(func(a, b): return a if a.x > b.x else b)
		light_niche(last)                             # you know the way: you start at the last niche
		hero.position = checkpoint
		hero.safe_spot = checkpoint
	veil = V3Veil.make(self)
	if veil:
		veil.step()
	_look_about()
	cam.position = frame_to
	cam.reset_smoothing()


## Hidden: in a room he has not been in.
func veiled(p: Vector2) -> bool:
	return veil != null and veil.hides(cell_of(p))


## Where he comes to stand in an area of a system: out of a door, at a side mouth, or at the last lamp he lit. False: at the start.
func _came_in() -> bool:
	if doors.system == "":
		return false
	buried = Scenes.args.get("buried", {}).get(file, {})
	for m in monsters.get_children():
		if m is V3Flyer and buried.has(m.post):
			m.queue_free()
	if level.setting("mouth") == "side" and Scenes.args.get("side", false):
		checkpoint = _cell_spot(doors.by_the_exit())
	elif niches.has(Scenes.args.get("lamp")):
		light_niche(Scenes.args["lamp"])
	elif doors.list.has(Scenes.args.get("door")):
		var n: String = Scenes.args["door"]
		checkpoint = _cell_spot(doors.front(n))
		hero.facing = doors.list[n].side
		hero.velocity.x = doors.list[n].side * absf(Scenes.args.get("speed", 0.0))
		doors.held = n
		doors.keep("door " + n)
	else:
		return false
	hero.position = checkpoint
	hero.safe_spot = checkpoint
	hero.fall_top = checkpoint.y
	return true


## Into a door: the fade, and out of the other one.
func pass_door(n: String) -> void:
	if leaving or is_instance_valid(V3Doors.Passage.now):      # (the black has not lifted yet)
		return
	leaving = true
	left_cave.emit(file)
	doors.keep("door " + n)
	var a := _on_from_here()
	a["file"] = doors.list[n].file
	a["door"] = doors.list[n].to
	a["speed"] = hero.velocity.x
	Game.save()
	V3Doors.Passage.open(a)


## The arguments of the next area: the map's Mine and land go with him, and the flyers he has killed stay dead.
func _on_from_here() -> Dictionary:
	var a := Scenes.args.duplicate()
	for k in ["text", "door", "lamp", "side", "speed"]:
		a.erase(k)
	var dead: Dictionary = a.get("buried", {}).duplicate()
	dead[file] = buried
	a["buried"] = dead
	return a


## "Climb out" in the pause menu: from anywhere in a system to its mouth on the map.
func climb_out() -> void:
	_to_the_map(V3Doors.mouth(doors.system))


## `E`. In a system it opens a side mouth for good, and he stands by that Mine.
func leave() -> void:
	if doors == null or doors.system == "":
		super()
		return
	var from := level.setting("from", file)          # (a guardian's hall: the cave it belongs to)
	if LevelFile.load_file(Paths.level(from)).setting("mouth") == "side":
		Game.flags["side_open:" + from] = true
	_to_the_map(from)


func _to_the_map(by: String) -> void:
	if leaving:
		return
	Scenes.args = Scenes.args.duplicate()
	Scenes.args.erase("mine")                        # he may come out of another one
	var was := file
	file = by
	super.leave()
	file = was
	Game.save()


func _find_things() -> void:
	_lodes = level.find("*")
	var seen := {}
	for r in level.height:
		for c in level.width:
			var cell := Vector2i(c, r)
			if seen.has(cell):
				continue
			match level.at(c, r):
				"-", "L":
					var run: Array[Vector2i] = []
					while level.at(c + run.size(), r) == level.at(c, r):
						run.append(cell + Vector2i(run.size(), 0))
						seen[run[-1]] = true
					var shelf: V3Props.Shelf
					if level.at(c, r) == "-":
						shelf = V3Props.Bracket.new()
						shelf.setup(self, run)
						brackets.append(shelf)
					else:
						shelf = V3Webs.Load.new() if V3Webs.hangs(level, c, r, run.size()) else V3Props.Log.new()
						shelf.setup(self, cell, run.size())
						logs.append(shelf)
						for x in run:
							set_letter(x, ".")
							if "w" in [level.at(c - 1, r), level.at(c + run.size(), r)]:      # it lies in a pool: the water is under it too
								water[x] = true
					props.add_child(shelf)
				"=":
					var b := V3Props.Beam.new()
					for x in b.setup(self, cell):
						seen[x] = true
					beams.append(b)
					props.add_child(b)
				"!":
					var s := V3Props.Stone.new()
					s.setup(self, cell)
					stones.append(s)
					props.add_child(s)
				"r":
					roots.append({"cells": _patch(cell, "r", seen), "open": 0.0, "dark": 0})
				"d":
					dams.append({"cells": _patch(cell, "d", seen), "hits": 0, "t": 0})
				"N":
					niches[cell] = false
				"w":
					water[cell] = true
					set_letter(cell, ".")
				",":
					marks.append(cell)
					set_letter(cell, ".")
				"T":
					packs.append(cell)
				"_":
					_add_plank(cell)
				"t":
					thin.append(_patch(cell, "t", seen))
				"Y":
					knots.append({"cells": _patch(cell, "Y", seen), "cut": false})
				"B":
					rubble.append({"cells": _patch(cell, "B", seen), "hits": 0})
				"O":
					_add_boulder(cell)
				"g":
					caps.append(V3Light.Cap.new(self, cell))
				"b":
					roosts.append(V3Light.Roost.new(self, cell))
				"G":
					guardian = Guardian.make(self, cell)
					set_letter(cell, ".")
				"C":
					chests[cell] = Game.flags.has(_chest_flag(cell))
				"s":
					if Game.flags.has(_ore_flag(cell)):      # one piece a cave, however often you come
						set_letter(cell, ".")
	for i in knots.size():
		if Game.flags.has(_knot_flag(i)):
			_untie(knots[i])
	webs = V3Webs.new(self)
	doors = V3Doors.new(self)
	_restore()
	var in_pools: Array[Vector2i] = []               # what lies, hangs, grows or stands in a pool is under water too
	for ch in "*CHrs" + CaveTiles.MONSTER:
		in_pools.append_array(level.find(ch))
	var wetter := true
	while wetter:
		wetter = false
		for cell in in_pools:
			if not water.has(cell) and [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP].any(func(d): return water.has(cell + d)):
				water[cell] = true
				wetter = true


## What his hands did here before is done (v3_doors.gd): at once, without a sound.
func _restore() -> void:
	if doors.system == "":
		return
	for i in dams.size():
		if doors.kept("dam %d" % i):
			dams[i].hits = DAM_HITS
			dams[i].t = RUMBLE + 1
			_burst(dams[i], true)
	for i in thin.size():
		if doors.kept("thin %d" % i):
			break_thin(thin[i][0], true)
	for i in rubble.size():
		if doors.kept("rubble %d" % i):
			_clear_rubble(rubble[i], true)
	for i in webs.lines.size():
		if doors.kept("line %d" % i):
			webs.cut_before(i)
	for i in packs.size():
		if doors.kept("pack %d" % i):
			set_letter(packs[i], ".")
	for n: Vector2i in niches:
		if doors.system != "" and V3Doors.lamp_known(file, level, n):
			niches[n] = true
			light.add_crystal(self, cell_rect(n).get_center() - Vector2(0, 8), NICHE_LIGHT)
	if V3Doors.finished(file, level):
		for c in _lodes:
			set_letter(c, ".")


## Each piece of sun ore is taken once: the first of a cave, the second, ...
func _ore_flag(cell: Vector2i) -> String:
	var n := level.find("s").find(cell)
	return "ore_taken:" + file + (":%d" % (n + 1) if n > 0 else "")


## A knot stays cut, whoever comes back.
func _knot_flag(i: int) -> String:
	return "knot_cut:%s:%d" % [file, i + 1]


## The lowest square of a knot: the only one a blade gets through.
func knot_foot(k: Dictionary) -> Vector2i:
	return k.cells.reduce(func(a, b): return b if b.y > a.y else a)


func _hit_knot(cell: Vector2i) -> void:
	for i in knots.size():
		var k: Dictionary = knots[i]
		if k.cut or cell not in k.cells or cell.y < knot_foot(k).y:
			continue
		Game.flags[_knot_flag(i)] = true
		_untie(k)
		for c in k.cells:
			juice.chips(cell_rect(c).get_center(), Color("4a3a2a"))
		juice.dust(cell_rect(cell).get_center(), 14)
		juice.shake.add(3, 10)
		CaveSound.play("creak")
		CaveSound.play("rock_break")
		Game.save()


## The knot lets go: its roots hang straight down, to the floor.
func _untie(k: Dictionary) -> void:
	k.cut = true
	var cells: Array = k.cells.duplicate()
	cells.sort_custom(func(a, b): return a.y < b.y)
	for c: Vector2i in cells:
		set_letter(c, "H")
	for c: Vector2i in cells:
		var n := c + Vector2i.DOWN
		while letter(n) in ".H":
			set_letter(n, "H")                          # (a root that was there has lost its top: you climb on through)
			n += Vector2i.DOWN


## A chest is opened once, like the chests on the map.
func _chest_flag(cell: Vector2i) -> String:
	return "chest_opened:%s:%d" % [file, level.find("C").find(cell) + 1]


## The shut chest in the Hero's reach, or (-1, -1).
func chest_near() -> Vector2i:
	for cell: Vector2i in chests:
		if not chests[cell] and cell_rect(cell).grow(12.0).intersects(hero.rect()):
			return cell
	return Vector2i(-1, -1)


func _open_chest() -> void:
	var cell := chest_near()
	if cell.x < 0:
		return
	chests[cell] = true
	Game.flags[_chest_flag(cell)] = true
	var got := Vitals.pick_up_gold(CHEST_PAYS * int(MapChest.GOLD.get(level.setting("land"), 10)))
	Audio.play_sfx("coin")
	Juice.burst(self, cell_rect(cell).get_center(), Color("e8a04a"), 18, 50.0, 0.6, 2.0, 80.0)
	var tonic: bool = level.find("C").find(cell) == 0 and Pack.room("tonic")      # each cave's first chest holds one
	if tonic:
		Vitals.give("tonic", 1)
	look.say("%d gold%s" % [got, ", and a Bitter Tonic" if tonic else ""])
	Game.save()
	Game.changed.emit()


## All squares of one letter that touch.
func _patch(from: Vector2i, ch: String, seen: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if seen.has(p) or level.at(p.x, p.y) != ch:
			continue
		seen[p] = true
		out.append(p)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(p + d)
	return out


# ---------------------------------------------------------------- the grid

func letter(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length():
		return "#"
	return grid[cell.y][cell.x]


func solid(ch: String) -> bool:
	return ch != "" and ch in CaveTiles.V3_SOLID


func _set_tile(cell: Vector2i, ch: String) -> void:
	if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length():
		return
	if solid(ch):
		map.set_cell(cell, 0, Vector2i(0, 0))
	elif ch == "H" and letter(cell + Vector2i.UP) != "H":
		map.set_cell(cell, 0, Vector2i(1, 0))          # stand on the top of the roots
	else:
		map.erase_cell(cell)


## Two tiles, neither drawn: rock, and the top of a root tangle. v3_look.gd draws everything.
func _tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(1, LADDER_LAYER)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(Image.create(TILE * 2, TILE, false, Image.FORMAT_RGBA8))
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	const H := TILE / 2.0
	for i in 2:
		src.create_tile(Vector2i(i, 0))
		var td := src.get_tile_data(Vector2i(i, 0), 0)
		td.add_collision_polygon(i)
		var low := H if i == 0 else -H + 8
		td.set_collision_polygon_points(i, 0, PackedVector2Array([Vector2(-H, -H), Vector2(H, -H), Vector2(H, low), Vector2(-H, low)]))
		td.set_collision_polygon_one_way(i, 0, i == 1)
	return ts


## "foes": false in the scene's arguments leaves them out (the robot proves the ground, the playtester the fights).
func _spawn_monsters() -> void:
	if not Scenes.args.get("foes", true):
		return
	for r in level.height:
		for c in level.width:
			var ch := level.at(c, r)
			if ch in CaveTiles.MONSTER + "Z":
				var m := V3Foe.new()
				m.setup(ch, Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - V3Foe.box_of(ch).y / 2.0), self)
				monsters.add_child(m)
			elif ch == "f" and not buried.has(Vector2i(c, r)):
				var m := V3Flyer.new()
				m.setup(ch, Vector2(c + 0.5, r + 0.5) * TILE, self)
				monsters.add_child(m)


func _add_platforms(_col: Color) -> void:
	pass


func _add_ropes() -> void:
	for c in level.width:
		for r in level.height:
			if level.at(c, r) == "R" and level.at(c, r - 1) != "R":
				var n := 0
				while level.at(c, r + n) == "R":
					n += 1
				var rope := V3Props.Root.new()
				rope.setup(Vector2(c * TILE + TILE / 2.0, r * TILE), n * TILE)
				props.add_child(rope)


# ---------------------------------------------------------------- what the Hero asks

## Rock you can pull up onto: solid, with room to stand over it.
func lip_at(cell: Vector2i) -> bool:
	return letter(cell) in "#qd" and not solid(letter(cell + Vector2i.UP)) and not solid(letter(cell + Vector2i(0, -2)))


## UP takes hold when your hands are in the roots.
func ladder_at(h: HeroSide) -> bool:
	return _holds(h, h.position)


func _holds(h: HeroSide, p: Vector2) -> bool:
	for dy in [-h.size.y / 2.0 + 3.0, 0.0, h.size.y / 2.0 - 2.0]:
		if letter_at(p + Vector2(0, dy)) == "H":
			return true
	return false


## Where the roots he climbs end above him, and what is there: `y`, `roof` (rock: no way on), or the edge of a ledge beside
## them on `side` (0: none). `left`, `right`: how wide they are at his chest.
func roots_top(h: HeroSide) -> Dictionary:
	var c := Vector2i.ZERO
	for dy in [h.size.y / 2.0 - 2.0, 0.0, -h.size.y / 2.0 + 3.0]:
		c = cell_of(h.position + Vector2(0, dy))
		if letter(c) == "H":
			break
	if letter(c) != "H":
		return {}
	var l := c.x
	var r := c.x
	while letter(Vector2i(l - 1, c.y)) == "H":
		l -= 1
	while letter(Vector2i(r + 1, c.y)) == "H":
		r += 1
	while letter(c + Vector2i.UP) == "H":
		c.y -= 1
	var out := {"y": c.y * TILE, "roof": solid(letter(c + Vector2i.UP)), "side": 0, "left": l * TILE, "right": (r + 1) * TILE}
	if not out.roof:
		for dy in [0, 1, -1]:
			for side in [-1, 1]:
				var n := c + Vector2i(side, dy)
				if solid(letter(n)) and not solid(letter(n + Vector2i.UP)):
					out.y = n.y * TILE
					out.side = side
					return out
	return out


func ladder_x(h: HeroSide) -> float:
	return h.position.x


## Climbing keeps you on the roots, whatever their shape.
func climb_limit(h: HeroSide, v: Vector2) -> Vector2:
	if v.x != 0.0 and not _holds(h, h.position + Vector2(v.x / 60.0 + signf(v.x) * 4.0, 0)):
		v.x = 0.0
	return v


func is_safe_ground(h: HeroSide) -> bool:
	var y := h.position.y + h.size.y / 2.0 + 2
	for x in [h.position.x - h.size.x / 2.0, h.position.x + h.size.x / 2.0]:
		var under := letter_at(Vector2(x, y))
		if under != "H" and (not solid(under) or under == "r"):
			return false
	for cell in cells_in(h.rect().grow(TILE)):
		if letter(cell) == "^" or water.has(cell):
			return false
	for cell in cells_in(h.rect()):                 # where roots grow: they would close over him
		if level.at(cell.x, cell.y) == "r":
			return false
	return true


func landed_on(_h: HeroSide) -> void:
	pass


func heavy_landing(h: HeroSide, fell: float) -> void:
	juice.dust(h.position + Vector2(0, h.size.y / 2.0), 10 if fell < 9.0 else 16)
	juice.shake.add(3, 6)


func creak(at: Vector2, n := 4) -> void:
	Juice.burst(self, at, Color("b7ab8c"), n, 24.0, 0.8, 2.0, 60.0)      # spores


## The top of the water over a point (its square or the ones over it), INF when it is dry there.
func surface(p: Vector2) -> float:
	var cell := cell_of(p)
	if not water.has(cell):
		cell.y += 1                                   # just over it (a log, a floating Hero)
		if not water.has(cell):
			return INF
	while water.has(cell + Vector2i.UP):
		cell.y -= 1
	return cell.y * TILE


## Feet in the water and chest out.
func _wading(h: HeroSide) -> bool:
	return water.has(cell_of(h.position + Vector2(0, h.size.y / 2.0 - 4)))


func wade(h: HeroSide) -> float:
	return 0.6 if _wading(h) else 1.0


func wade_jump(h: HeroSide) -> float:
	return sqrt(0.75) if _wading(h) else 1.0


## Over your head: two squares of water or more, and you are in it.
func deep(h: HeroSide) -> bool:
	if h.is_on_floor() and h.position.y + h.size.y / 2.0 - surface(h.position) < TILE + 2.0:
		return false                                  # standing in the shallows, or on the log
	var cell := cell_of(h.position + Vector2(0, 8))
	return water.has(cell) and (water.has(cell + Vector2i.DOWN) or water.has(cell + Vector2i.UP))


## Is there air over this water? Not under a roof that comes down into it.
func air_over(p: Vector2) -> bool:
	return not solid(letter_at(Vector2(p.x, surface(p) - 4.0)))


## His head is under water.
func under(h: HeroSide) -> bool:
	return deep(h) and (h.diving or h.position.y - surface(h.position) > HeroSide.FLOAT_DEEP + 20.0 or not air_over(h.position))


# ---------------------------------------------------------------- light

## Everything that throws light now: [point, reach in tiles].
func lights() -> Array:
	return lamps() + caps.filter(func(c): return c.burning()).map(func(c): return [cell_rect(c.cell).get_center(), c.reach()])


## What the Hero lit himself: his lantern held up, and the niches. (A glow cap doesn't light another.)
func lamps() -> Array:
	var out := []
	for n in niches:
		if niches[n]:
			out.append([cell_rect(n).get_center(), REACH_NICHE])
	if hero.raised >= 1.0:
		out.append([hero.position, REACH_UP])
	return out


func lit(cell: Vector2i) -> bool:
	return lit_by(cell, lights())


func lit_by(cell: Vector2i, from: Array) -> bool:
	var to := cell_rect(cell).get_center()
	for l in from:
		if to.distance_to(l[0]) <= l[1] * TILE and clear_line(l[0], to):
			return true
	return false


## No rock between: pale roots let light through.
func clear_line(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 6.0) + 1
	for i in range(1, n):
		var ch := letter_at(a.lerp(b, float(i) / n))
		if solid(ch) and ch != "r":
			return false
	return true


## Roots under water: no lantern burns down there. They let go for good once the cave's light is taken.
func drowned(r: Dictionary) -> bool:
	return water.has(r.cells[0])


func _tick_roots() -> void:
	for r in roots:
		if drowned(r):
			if not _lodes.any(func(c): return letter(c) == "*"):
				r.open = minf(1.0, r.open + 1.0 / ROOT_OPEN)
				if r.open >= 1.0:
					_root_letters(r, ".")
			continue
		if r.cells.any(func(c): return lit(c + Vector2i.UP if V3Light.is_floor(r.cells) else c)):      # a floor: light along its top
			r.dark = 0
			r.open = minf(1.0, r.open + 1.0 / ROOT_OPEN)
			if r.open >= 1.0:
				_root_letters(r, ".")
			continue
		if r.open <= 0.0:
			continue
		r.dark += 1
		if r.dark <= ROOT_DARK:
			continue
		if r.open > 0.7 and r.cells.any(func(c): return cell_rect(c).grow(2.0).intersects(hero.rect())):
			r.open = maxf(0.7, r.open - 1.0 / ROOT_CREEP)      # the tips tremble; they wait for you to go
			continue
		if r.open <= 0.7 and r.cells.any(func(c): return cell_rect(c).grow(2.0).intersects(hero.rect())):
			r.open = 0.7
			continue
		r.open = maxf(0.0, r.open - 1.0 / ROOT_CREEP)
		if r.open <= 0.0:
			_root_letters(r, "r")


func _root_letters(r: Dictionary, ch: String) -> void:
	if letter(r.cells[0]) != ch:
		for c in r.cells:
			set_letter(c, ch)


func light_niche(cell: Vector2i) -> void:
	if not niches[cell]:
		niches[cell] = true
		_carved(cell)
		light.add_crystal(self, cell_rect(cell).get_center() - Vector2(0, 8), NICHE_LIGHT)
		Juice.burst(self, cell_rect(cell).get_center(), Color("e8a04a"), 10, 40.0, 0.7, 2.0, -40.0)
	if checkpoint != _cell_spot(cell):
		checkpoint = _cell_spot(cell)
		doors.lamp_lit(cell)
		Game.hearts = Game.max_hearts
		Game.changed.emit()
		Game.save()


# ---------------------------------------------------------------- falling rock and sound

func loud(at: Vector2, tiles: float) -> void:
	look.ring(at, tiles)
	for s in stones:
		if s.position.distance_to(at) <= tiles * TILE:
			s.loose()
	for p in planks:
		if p.position.distance_to(at) <= tiles * TILE:
			p.shaken()
	for b in roosts:
		if b.at().distance_to(at) <= V3Light.Roost.HEARS * TILE:
			b.wake()
	for m in monsters.get_children():
		if m is V3Foe and m.position.distance_to(at) <= V3Light.Roost.HEARS * TILE:
			m.wake()


func stone_landed(s: V3Props.Stone, cell: Vector2i) -> void:
	stones.erase(s)
	s.queue_free()
	set_letter(cell, "q")
	stubs.append(cell)
	var r := cell_rect(cell)
	if r.intersects(hero.rect()):                    # it fell on you: beside it, not inside it
		var side := 1.0 if hero.position.x >= r.get_center().x else -1.0
		if solid(letter(cell + Vector2i(int(side), 0))):
			side = -side
		hero.position.x = r.get_center().x + side * (TILE / 2.0 + hero.size.x / 2.0 + 1.0)
	juice.chips(Vector2(r.get_center().x, r.position.y + 8), Color("8f7350"))
	juice.dust(Vector2(r.get_center().x, r.end.y), 14)
	juice.shake.add(4, 8)
	loud(r.get_center(), LOUD)


# ---------------------------------------------------------------- the dam and the water

func _hit_dam(cell: Vector2i) -> void:
	for d in dams:
		if cell in d.cells and d.t == 0 and "dam" not in hero.attack_hits:
			hero.attack_hits.append("dam")
			d.hits += 1
			juice.chips(cell_rect(cell).get_center(), Color("6b4e33"))
			juice.shake.add(2, 5)
			if d.hits >= DAM_HITS:
				d.t = 1


func _tick_water() -> void:
	for d in dams:
		if d.t == 0 or d.t > RUMBLE:
			continue
		d.t += 1
		if d.t % 6 == 0:
			juice.shake.add(1, 4)
		if d.t > RUMBLE:
			_burst(d)
	if draining.is_empty() and filling.is_empty():
		return
	water_t += 1
	if water_t < WATER_ROW:
		return
	water_t = 0
	if not draining.is_empty():
		for c in draining.pop_front():
			water.erase(c)
	if not filling.is_empty():
		for c in filling.pop_front():
			water[c] = true


func _burst(d: Dictionary, at_once := false) -> void:
	var low := 0
	for c in d.cells:
		low = maxi(low, c.y)
		set_letter(c, ".")
		if not at_once:
			juice.chips(cell_rect(c).get_center(), Color("4a3423"))
	if not at_once:
		juice.shake.add(5, 14)
	doors.keep("dam %d" % dams.find(d))
	webs.dam_broke()
	var pool := {}
	var todo: Array[Vector2i] = []
	for c in d.cells:
		for n in [Vector2i.LEFT, Vector2i.RIGHT]:
			todo.append(c + n)
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if water.has(p) and not pool.has(p) and p.y <= low:
			pool[p] = true
			for n in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(p + n)
	draining = _rows(pool, false)
	var bed := lake()
	filling = _rows(bed, true)
	water_t = 0
	if at_once:
		for row in draining:
			for c in row:
				water.erase(c)
		for row in filling:
			for c in row:
				water[c] = true
		draining = []
		filling = []
	elif not bed.is_empty() and level.setting("shows") != "" and look:
		show_t = SHOW


## The lake is far from its dam: the camera goes to `shows:` (a square) while it fills, once. He waits, and nothing hurts him.
func _show_lake() -> void:
	show_t -= 1
	hero.hurt_lock = maxi(hero.hurt_lock, 2)
	hero.waits = show_t > 0
	hero.velocity.x = 0.0
	cam.position = _cell_spot(V3Webs._cell(level.setting("shows"))) - hero.position


func hurt_hero(from: Vector2, amount := 1) -> void:
	if show_t == 0:
		super(from, amount)


## Every square the water will fill once a dam breaks: what is joined to the marks (,), no higher than they are.
func lake() -> Dictionary:
	var bed := {}
	var todo := marks.duplicate()
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if p.y >= marks[0].y and not bed.has(p) and not solid(letter(p)):
			bed[p] = true
			for n in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(p + n)
	return bed


func _rows(cells: Dictionary, bottom_first: bool) -> Array:
	var by := {}
	for c in cells:
		by.get_or_add(c.y, []).append(c)
	var ys := by.keys()
	ys.sort()
	if bottom_first:
		ys.reverse()
	return ys.map(func(y): return by[y])


func _tick_breath() -> void:
	if breath.step():
		hero.diving = false
		_hazard(hero.position)


# ---------------------------------------------------------------- weight: spans, thin floors, rubble, boulders

func _add_plank(cell: Vector2i) -> void:
	var p := V3Props.Plank.new()
	p.setup(self, cell)
	planks.append(p)
	props.add_child(p)


func _add_boulder(cell: Vector2i) -> void:
	var b := V3Props.Boulder.new()
	b.setup(self, cell)
	boulders.append(b)
	props.add_child(b)
	set_letter(cell, ".")


## The round stone he can hold on to: beside him, the one he faces first. Not with a chest there: the key opens that.
func stone_in_reach(h: HeroSide) -> V3Props.Boulder:
	if h.stone and is_instance_valid(h.stone) and absf(h.stone.gap(h)) <= V3Props.Boulder.REACH:
		return h.stone
	if chest_near().x >= 0:
		return null
	var best: V3Props.Boulder = null
	for b in boulders:
		if absf(b.gap(h)) <= V3Props.Boulder.REACH and (best == null or signf(b.position.x - h.position.x) == h.facing):
			best = b
	return best


## The boulder that rests in a square, or null.
func boulder_at(cell: Vector2i, but: V3Props.Boulder = null) -> V3Props.Boulder:
	for b in boulders:
		if b != but and cell_of(b.position) == cell:
			return b
	return null


## The tally beam over or under this point, or null.
func beam_at(p: Vector2, more := 0.0) -> V3Props.Beam:
	for b in beams:
		if b.spans(p, more):
			return b
	return null


## Something heavy comes down on a square. True when that gave way (then it goes on falling).
func smash(cell: Vector2i, fell: float) -> bool:
	match letter(cell):
		"t":
			if fell < 2.0:
				return false
			break_thin(cell)
		"_":
			for p in planks.duplicate():
				if p.cell == cell:
					p.snap()
		"d":
			for d in dams:
				if cell in d.cells and d.t == 0:
					d.t = 1
			return false                                  # it bursts by its own clock
		_:
			return false
	return true


func break_thin(cell: Vector2i, at_once := false) -> void:
	for patch in thin:
		if cell in patch and letter(cell) == "t":
			for c in patch:
				set_letter(c, ".")
				if not at_once:
					juice.chips(cell_rect(c).get_center(), Color("6b4e33"))
					juice.dust(cell_rect(c).get_center(), 14)
			if not at_once:
				juice.shake.add(4, 10)
			doors.keep("thin %d" % thin.find(patch))


func _hit_rubble(cell: Vector2i) -> void:
	for b in rubble:
		if cell in b.cells and "rubble" not in hero.attack_hits:
			hero.attack_hits.append("rubble")
			b.hits += 1
			juice.dust(cell_rect(cell).get_center(), 10)
			juice.shake.add(2, 5)
			if b.hits >= RUBBLE_HITS:
				_clear_rubble(b)


func _clear_rubble(b: Dictionary, at_once := false) -> void:
	doors.keep("rubble %d" % rubble.find(b))
	for c in b.cells:
		if letter(c) == "B":
			set_letter(c, ".")
			if at_once:
				continue
			juice.chips(cell_rect(c).get_center(), Color("8f7350"))
			juice.dust(cell_rect(c).get_center(), 8)


## Kingsfall landed: thin floors and rubble under the Hero go at one blow.
func pounded(h: HeroSide) -> void:
	var r := h.rect()
	juice.slam(Vector2(h.position.x, r.end.y))
	for x in [r.position.x, h.position.x, r.end.x]:
		var cell := cell_of(Vector2(x, r.end.y + 2.0))
		if letter(cell) == "t":
			break_thin(cell)
		for b in rubble:
			if cell in b.cells:
				_clear_rubble(b)


## A boulder stops arrows: behind it you are safe.
func arrow_moved(a) -> void:
	for b in boulders:
		if b.rect().intersects(a.rect()):
			juice.dust(a.position, 3)
			a.queue_free()
			return
	super(a)


func boulder_landed(b: V3Props.Boulder, fell: float) -> void:
	var under := cell_of(b.position)
	if letter(under) == "^":
		set_letter(under, ".")                        # crushed flat
	juice.chips(b.position + Vector2(0, V3Props.Boulder.SIZE.y / 2.0), Color("8f7350"))
	juice.dust(b.position + Vector2(0, V3Props.Boulder.SIZE.y / 2.0), 16)
	juice.shake.add(3 + int(minf(fell, 5.0)), 12)
	loud(b.position, LOUD)


## "Back to the last niche" in the pause menu: everything loose is where it was when you came in, and you stand at
## the niche. No heart lost. What light, water and your sword opened stays open.
func rewind() -> void:
	for s in stones + boulders + planks:
		s.queue_free()
	stones.clear()
	boulders.clear()
	planks.clear()
	for c in stubs:
		set_letter(c, ".")
	stubs.clear()
	for i in thin.size():
		if not doors.kept("thin %d" % i):
			for c in thin[i]:
				set_letter(c, "t")
	for b in brackets + beams:
		b.mend()
	for b in roosts:
		b.sleep()
	if guardian:
		for c in caps:
			c.left = 0
		guardian.reset()
	for r in level.height:
		for c in level.width:
			var cell := Vector2i(c, r)
			match level.at(c, r):
				"!":
					set_letter(cell, "!")
					var s := V3Props.Stone.new()
					s.setup(self, cell)
					stones.append(s)
					props.add_child(s)
				"_":
					set_letter(cell, "_")
					_add_plank(cell)
				"O":
					_add_boulder(cell)
				"^":
					set_letter(cell, "^")
	if hero.rope and is_instance_valid(hero.rope):
		hero.rope.release()
	hero.rope = null
	hero.state = HeroSide.NORMAL
	hero.position = checkpoint
	hero.velocity = Vector2.ZERO
	hero.safe_spot = checkpoint
	hero.fall_top = checkpoint.y
	for m in monsters.get_children():
		m.queue_free()
	_spawn_monsters()
	cam.reset_smoothing()


func _wake_at_checkpoint() -> void:
	super()
	if guardian:
		guardian.knocked_out()
		hero.hurt_lock = 0
		rewind()


## 1, 2, ... from the left.
func niche_number(cell: Vector2i) -> int:
	var order := niches.keys()
	order.sort()
	return order.find(cell) + 1


## Words cut in the rock by niche N (`says N:`, counted from the left): shown once, when it is lit.
func _carved(cell: Vector2i) -> void:
	var words := level.setting("says %d" % niche_number(cell))
	if words != "":
		look.say(words)


# ---------------------------------------------------------------- every frame

## The map of what he has seen (ui/cave_map.gd).
func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event.is_action_pressed("map") and CaveMap.can_open(self):
		get_viewport().set_input_as_handled()
		Game.flags["learned:map"] = true
		Scenes.pause(CaveMap.new(self))


func _physics_process(dt: float) -> void:
	super(dt)
	if hero == null or leaving:
		return
	if not juice.stopped():
		for s in brackets + beams + logs + planks + boulders + stones.duplicate() + caps + roosts:
			s.tick()
		webs.tick()
		if guardian:
			guardian.tick()
		if summons:
			summons.tick()
			return                                    # the lantern's light is the summons' now
		_tick_roots()
		_tick_water()
		_tick_breath()
	var r := lerpf(LANTERN, LANTERN_UP, hero.raised)
	if breath.air < 1.5 and under(hero):
		r *= 0.55 + 0.15 * sin(clock * 0.9)              # the lantern gutters: get out
	light.lantern.radius = r * look.prize.lantern_gain()
	_look_about()
	hints.step()
	if veil:
		veil.step()
	if look:
		look.step()


## The camera leans the way you face; hold DOWN on the ground to look down.
func _look_about() -> void:
	if level.width * TILE <= 960:                    # all of it is on the screen
		cam.position = Vector2.ZERO
		return
	down_t = down_t + 1 if hero.iy > 0.5 and hero.is_on_floor() and absf(hero.velocity.x) < 5.0 else 0
	ahead = lerpf(ahead, hero.facing * LOOK_AHEAD, 0.08)
	if show_t > 0:
		_show_lake()
		if show_t == 0:                              # and back to him
			cam.position = frame_to + Vector2(ahead, 0)
			_ahead_was = ahead
		return
	var c := cell_of(hero.position)
	if c != _framed:
		_framed = c
		frame_to = _frame(c)
	cam.position = Vector2(lerpf(cam.position.x - _ahead_was, frame_to.x, 0.04) + ahead, lerpf(cam.position.y, LOOK_DOWN if down_t > 20 else frame_to.y, 0.06))
	_ahead_was = ahead


## Bare rock is no view: the camera stands off it. Up, where there is only rock under his floor; aside, at a wall.
func _frame(c: Vector2i) -> Vector2:
	var air := 0.0                                   # how far down it is open near him, the nearer the more it counts
	for dx in range(-8, 9):
		var n := 0
		while n < 9 and not _bare(c + Vector2i(dx, n + 1)):
			n += 1
		air = maxf(air, n * (1.0 - absi(dx) / 9.0))
	var side := [0, 0]                               # squares to the rock left and right, where the room is widest
	for dy in range(-6, 2):
		if _bare(c + Vector2i(0, dy)):
			continue
		for k in 2:
			var n := 0
			while n < 15 and not _bare(c + Vector2i((n + 1) * (k * 2 - 1), dy)):
				n += 1
			side[k] = maxi(side[k], n)
	var left: int = mini(side[0] + WALL, 15)
	var right: int = mini(side[1] + WALL, 15)
	return Vector2(clampf((right - left) / (2.0 if left < 15 and right < 15 else 1.0), -ASIDE, ASIDE) * TILE, -FLOOR_LOW * (1.0 - smoothstep(1.0, DROP, air)))


func _bare(c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= level.width or c.y >= level.height or solid(letter(c))


func _touch() -> void:
	var r := hero.rect()
	var inner := r.grow(-3.0)
	var ll := lost_light_spot()
	if ll.x < INF and inner.intersects(Rect2(ll - Vector2.ONE * TILE / 2.0, Vector2.ONE * TILE)):
		Vitals.recover_lost_light()
	var way := doors.walked_in(inner)
	if way != "":
		pass_door(way)
		return
	for cell in cells_in(r.grow(2.0)):
		var ch := letter(cell)
		var cr := cell_rect(cell)
		if ch in "*s":
			if r.grow(1.0).intersects(cr):
				_take(cell, ch)
			continue
		if not inner.intersects(cr):
			continue
		match ch:
			"E":
				leave()
				return
			"N":
				light_niche(cell)
			"T":
				_take(cell, ch)
			"u":
				if Game.hearts < Game.max_hearts and not springs.has(cell):
					Game.hearts = Game.max_hearts
					springs[cell] = SPRING_REFILL
					Game.changed.emit()
			"^":
				if inner.intersects(Rect2(cr.position + SPIKE_BOX.position, SPIKE_BOX.size)):
					_hazard(cr.get_center())
					return
	for m in monsters.get_children():
		if m is CaveMonster and m.rect().intersects(inner):
			if m is V3Flyer:
				m.met(hero)
			elif m is V3Foe and m.down():               # asleep, or still getting up: it hurts nobody
				m.wake()
			else:
				hurt_hero(m.position, 1)


## Gold lost in the old cave this one replaces waits at the way in: the old spot is not on this map.
func lost_light_spot() -> Vector2:
	var w: Dictionary = Vitals.lost_light().get("where", {})
	if w.get("scene", "") == "cave" and w.get("file", "") != "" and w.get("file") == level.setting("replaces"):
		return _cell_spot(level.start() + Vector2i(1, 0))
	return super()


func _take(cell: Vector2i, ch: String) -> void:
	if ch == "*" and Guardian.waits(self) != "":
		if summons == null:
			summons = Guardian.Summons.new(self, Guardian.waits(self))
			add_child(summons)
		return
	super(cell, ch)
	if ch == "*":
		look.prize.taken(cell)
		doors._have.clear()
		doors.look_again()
		if guardian:
			guardian.stone_taken()
		_see_what_it_saw()
	var at := cell_rect(cell).get_center()
	if ch != "*":                                     # the prize has its own way (V3Prize)
		Juice.burst(self, at, Color("e8a04a"), 18, 50.0, 0.6, 2.0, 80.0)
	if ch == "T":
		var n := packs.find(cell)
		doors.keep("pack %d" % n)
		var words := level.setting("pack" if n <= 0 else "pack %d" % (n + 1), level.setting("pack"))
		if words != "":
			look.say(words)
	if ch == "s":
		Vitals.give("sun_ore", 1)                    # what the forge counts
		Game.flags[_ore_flag(cell)] = true
		Game.save()


func _attack() -> void:
	if guardian and hero.attacking() and guardian.struck(hero.attack_rect()) and hero.attack_dir == Vector2i(0, 1) and "pogo" not in hero.attack_hits:
		hero.attack_hits.append("pogo")
		hero.pogo()
	super()


## A Light Stone in his hand: its card and what it remembers, here and now, once its light has gone into him.
func _see_what_it_saw() -> void:
	if stone_id() == "":
		return
	await get_tree().create_timer(V3Prize.CARD, false, true).timeout
	if is_inside_tree() and not leaving:
		Story.play_due(self)


func win_treasure() -> void:
	if level.setting("replaces") != "":
		Game.flags["cave_done:" + level.setting("replaces")] = true      # a save moves between the old cave and this one
	super()


func _strike(cell: Vector2i) -> bool:
	match letter(cell):
		"d":
			_hit_dam(cell)
		"*", "s":
			if cell not in hero.attack_hits:
				hero.attack_hits.append(cell)
				_take(cell, letter(cell))
		"B":
			_hit_rubble(cell)
		"Y":
			_hit_knot(cell)
		"y":
			webs.cut(cell)
		"!":
			for s in stones:
				if s.cell == cell:
					s.loose()
		"#":
			doors.struck(cell)
		"^":
			return true
	return false


## G: open the chest beside you.
func dig() -> void:
	_open_chest()


func flare() -> void:
	pass


func _draw_overlay() -> void:
	pass


## What is seen through the dark: v3_look.gd's rim draws it here, not the old tiles.
func _draw_dark_show() -> void:
	pass
