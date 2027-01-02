extends TestCase
## The Crumbling Vigil's three shafts on real physics: the Sounding (down), the Wick Well (five cells up, each lid held open
## by a cap that burns 11 s) and the Pale Stair (pale stones that a raised lantern takes away).

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const T := 32.0
## Each cell of the Well: the box of its stands, then [cap, one square of its lid] for each lid.
const CELLS := [
	[Rect2i(78, 101, 14, 11), [Vector2i(82, 101), Vector2i(79, 100)]],
	[Rect2i(78, 89, 14, 11), [Vector2i(87, 89), Vector2i(89, 88)]],
	[Rect2i(78, 77, 14, 11), [Vector2i(87, 77), Vector2i(89, 76)], [Vector2i(81, 77), Vector2i(78, 76)]],
	[Rect2i(78, 65, 14, 11), [Vector2i(82, 65), Vector2i(84, 64)]],
	[Rect2i(78, 53, 14, 11), [Vector2i(82, 53), Vector2i(79, 52)]]]
const LIT_FROM := [Vector2i(84, 103), Vector2i(85, 91), Vector2i(84, 79), Vector2i(79, 66), Vector2i(84, 55)]
const PALE := [Vector2i(122, 47), Vector2i(120, 38), Vector2i(122, 33), Vector2i(125, 27), Vector2i(118, 23), Vector2i(119, 19)]
const HARD := [[Vector2i(65, 64), Vector2i(60, 63)], [Vector2i(57, 103), Vector2i(63, 105)], [Vector2i(79, 92), Vector2i(84, 91)],
	[Vector2i(118, 39), Vector2i(123, 38)], [Vector2i(118, 30), Vector2i(123, 29)]]


func _cave() -> CaveV3:
	Game.reset()
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": VIGIL, "foes": false, "guardian": false})
	await physics_frames(2)
	return Scenes.screen


func _put(cave: CaveV3, c: Vector2i) -> HeroSide:
	var h: HeroSide = cave.hero
	h.set_meta("test", true)                        # (the buttons are the test's)
	h.position = cave._cell_spot(c)
	h.velocity = Vector2.ZERO
	h.state = HeroSide.NORMAL
	h.ix = 0.0
	h.jump_held = false
	h.fall_top = h.position.y
	await physics_frames(3)
	return h


func test_it_fits_one_picture_and_keeps_the_join() -> void:
	var lf := LevelFile.load_file(Paths.level(VIGIL))
	check(lf.rows.size() <= 127, "%d rows: one picture holds 4096 px" % lf.rows.size())
	var cave := await _cave()
	var last := Vector2i.ZERO
	for n in cave.niches:
		if n.x > last.x:
			last = n
	check_eq(last, Vector2i(117, 10), "the last lamp is the one by the Stone")
	check_eq(cave.letter(Vector2i(123, 10)), "*", "the Stone stands where it stood")


func test_each_cap_is_lit_from_its_stand_and_burns_long_enough() -> void:
	var cave := await _cave()
	for i in CELLS.size():
		var h := await _put(cave, LIT_FROM[i])
		h.tool_held = true
		await physics_frames(50)
		h.tool_held = false
		for lid in CELLS[i].slice(1):
			check(cave.caps.any(func(c): return c.cell == lid[0] and c.left > 0), "cell %d: the lantern at %s lights %s" % [i + 1, LIT_FROM[i], lid[0]])
		var open := []
		for lid in CELLS[i].slice(1):
			open.append(0)
		for f in 900:
			for k in open.size():
				open[k] += 1 if cave.letter(CELLS[i][k + 1][1]) != "r" else 0
			await physics_frames(1)
		printerr("    cell %d: open %s frames after the lantern is down" % [i + 1, open])
		for o in open:
			check(o >= 600 and o <= 840, "cell %d: its lid stays open 10-14 s, then shuts (%d frames)" % [i + 1, o])


func test_no_lid_opens_to_the_lantern_alone() -> void:
	var cave := await _cave()
	var v3 := CaveRobot.new(cave).v3
	for i in CELLS.size():
		var box: Rect2i = CELLS[i][0]
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				if not v3.lands(Vector2i(x, y)) or cave.solid(cave.letter(Vector2i(x, y - 1))):      # (on a knob there is no room for him)
					continue
				if y == LIT_FROM[i].y:
					continue                            # (there he lights the cap anyway)
				for dx in [-12.0, 0.0, 12.0]:
					var at: Vector2 = cave._cell_spot(Vector2i(x, y)) + Vector2(dx, 0)
					for r in cave.roots:
						if r.cells.any(func(c): return c.y == box.position.y - 1 and c.x >= 78 and c.x <= 91):
							check(not r.cells.any(func(c): return cave.lit_by(c, [[at, CaveV3.REACH_UP]])), "cell %d: the lantern at (%d,%d) alone opens %s" % [i + 1, x, y, r.cells[0]])


func test_a_raised_lantern_takes_the_pale_stone_from_under_him() -> void:
	var cave := await _cave()
	for p in PALE:
		var h := await _put(cave, p)
		await physics_frames(60)
		check_eq(CaveRobot.new(cave).here().y, p.y, "dark, %s holds him" % p)
		var y := h.position.y
		h.tool_held = true
		await physics_frames(70)
		h.tool_held = false
		await physics_frames(50)
		check(h.position.y > y + 1.5 * T, "lit, %s lets him fall" % p)
		check_eq(Game.hearts, 5, "and it costs no heart")
		await _put(cave, Vector2i(117, 51))
		await physics_frames(400)
		check_eq(cave.letter(p + Vector2i.DOWN), "r", "%s grows back in the dark" % p)


func test_what_the_two_lamps_hold_open() -> void:
	var cave := await _cave()
	for n in [[Vector2i(116, 39), [Vector2i(120, 39)]], [Vector2i(117, 10), [Vector2i(113, 10), Vector2i(120, 12)]]]:
		var open := []
		for r in cave.roots:
			if r.cells.any(func(c): return cave.lit_by(c + Vector2i.UP if V3Light.is_floor(r.cells) else c, [[cave.cell_rect(n[0]).get_center(), CaveV3.REACH_NICHE]])):
				open.append(r.cells[0])
		open.sort()
		check_eq(open, n[1], "the lamp %s" % n[0])


func test_each_hard_jump_can_be_made() -> void:
	var cave := await _cave()
	for j in HARD:
		var d := signi(j[1].x - j[0].x)
		var edge: float = (j[0].x + (1 if d > 0 else 0)) * T
		var good := []
		for off in range(-16, 29, 4):
			var h := await _put(cave, j[0] - Vector2i(d, 0))
			var pressed := false
			for i in 100:
				h.ix = d if not pressed or (h.position.x - cave._cell_spot(j[1]).x) * d < 0.0 else 0
				if not pressed and (h.position.x - edge) * d >= off:
					h.jump_pressed = true
					h.jump_held = true
					pressed = true
				await physics_frames(1)
				if pressed and h.is_on_floor() and h.velocity.y >= 0.0 and absf(h.position.x - edge) > T:
					break
			await physics_frames(20)
			var at := CaveRobot.new(cave).here()
			if at.y == j[1].y and (at.x - j[1].x) * d >= 0:
				good.append(off)
		printerr("    %s > %s: pressed %s px past the edge" % [j[0], j[1], good])
		check(good.size() >= 3, "%s > %s: from 3 places or more (%s)" % [j[0], j[1], good])


func test_every_hung_stone_pale_ones_too_is_held_at_both_ends() -> void:
	var all := V3Holds.find(LevelFile.load_file(Paths.level(VIGIL)).rows)
	var pale := all.filter(func(s): return s.pale)
	check_eq(pale.size(), 5, "pale stones that hang free (the sixth grows from the wall)")
	for s in all:
		check(not s.holds.has(Vector2i(-1, -1)), "the stone at %s (%d wide) is held at both ends: %s" % [s.at, s.n, s.holds])


## A root from the wall beside it, a stump under it (a piece of scene.json that stands), or a root from each end like a hung stone.
func test_every_sagging_shelf_is_held_in_every_cave() -> void:
	for f in DirAccess.get_files_at(Paths.level("v3")):
		if not f.ends_with(".txt") or "--" not in "".join(LevelFile.load_file(Paths.level("v3/" + f)).rows):
			continue
		Game.reset()
		Scenes.goto("cave", {"file": "v3/" + f, "foes": false, "guardian": false})
		await physics_frames(2)
		var c: CaveV3 = Scenes.screen
		var layers = c.get_node_or_null("CaveLayers")
		for b in c.brackets:
			if c.look.shelves.has(b):
				var s: Dictionary = c.look.shelves[b]
				check_eq(s.hairs.size(), 2, "%s: the shelf at %s hangs by both ends: %s" % [f, b.cells[0], s.holds])
			else:
				check(c.look._arm_from(b) != Vector3.ZERO or layers.stump_under(b.home, b.width), "%s: the shelf at %s has a root or a stump" % [f, b.cells[0]])


# ---------------------------------------------------------------- no trap

const STONE := Vector2i(123, 10)
const DOOR := Vector2i(127, 10)


## Every place he can stand or hang x every patch of pale root open or shut: a way to the Stone, to the way out, and back to the door he came in by.
## A patch opens where a raised lantern reaches it, or its cap from where that is lit; it shuts again anywhere.
func test_no_place_in_the_vigil_is_a_trap() -> void:
	for lit in [[], [Vector2i(116, 39)], [Vector2i(117, 10)], [Vector2i(116, 39), Vector2i(117, 10)]]:
		for pushed in [false, true]:
			await _no_trap(lit, pushed)


func _no_trap(lit: Array, pushed: bool) -> void:
	var cave := await _cave()
	for n in lit:
		cave.light_niche(n)
	await physics_frames(60)
	if pushed:
		var b: Node2D = cave.boulder_at(Vector2i(68, 58))
		b.position = Vector2(66.5, 64.5) * T
	var v := CaveRobot.new(cave).v3
	var shut: Array = cave.roots.filter(func(r): return cave.letter(r.cells[0]) == "r")
	var back := {}                                   # Vector3i(x, y, which patch is open; 0: none) -> from where
	var on := {}                                     # from where -> to
	var opens := {}                                  # place -> the patches he can open there
	v.back = true                                    # (from over them too)
	for i in shut.size():
		var spots: Array = v._spots(shut[i].cells)
		for c in cave.caps:
			if shut[i].cells.any(func(q): return cave.cell_rect(c.cell).get_center().distance_to(cave.cell_rect(q).get_center()) <= V3Light.Cap.REACH * T and cave.clear_line(cave.cell_rect(c.cell).get_center(), cave.cell_rect(q).get_center())):
				spots = spots + v._spots([c.cell])
		for p in spots:
			opens[p] = opens.get(p, []) + [i + 1]
	for s in shut.size() + 1:
		if s > 0:
			cave._root_letters(shut[s - 1], ".")
			v._lands.clear()
		for y in cave.level.height:
			for x in cave.level.width:
				var p := Vector2i(x, y)
				if cave.solid(cave.letter(p)) or not (v.lands(p) or v._root(p)):
					continue
				var from := Vector3i(x, y, s)
				var to := []
				for b in [false, true]:
					v.back = b
					for m in v.moves(p):
						to.append(Vector3i(m[1].x, m[1].y, s))
				if s == 0:
					for k in opens.get(p, []):
						to.append(Vector3i(x, y, k))
				else:
					to.append(Vector3i(x, y, 0))
				on[from] = to
				for t in to:
					back[t] = back.get(t, []) + [from]
		if s > 0:
			cave._root_letters(shut[s - 1], "r")
			v._lands.clear()
	var can := _spread([Vector3i(cave.level.start().x, cave.level.start().y, 0)], on)
	for goal in [STONE, DOOR, cave.level.start()]:
		var ends := []
		for d in [Vector2i.LEFT, Vector2i.ZERO, Vector2i.RIGHT]:
			if on.has(Vector3i(goal.x + d.x, goal.y, 0)):
				ends.append(Vector3i(goal.x + d.x, goal.y, 0))
		var ok := _spread(ends, back)
		var lost: Array = can.keys().filter(func(p): return on.has(p) and not ok.has(p))
		check(ends.size() > 0 and lost.is_empty(), "lamps %s, stone %s: no way to %s from %s" % [lit, pushed, goal, lost.slice(0, 12)])
	printerr("    lamps %s, stone pushed %s: %d places x patches" % [lit, pushed, can.size()])
	check(can.size() > 3000, "%d looked at" % can.size())


func _spread(from: Array, ways: Dictionary) -> Dictionary:
	var seen := {}
	for p in from:
		seen[p] = true
	var next := from.duplicate()
	while not next.is_empty():
		for p in ways.get(next.pop_back(), []):
			if not seen.has(p):
				seen[p] = true
				next.append(p)
	return seen


# ---------------------------------------------------------------- the two short cuts

func _walks(cave: CaveV3, from: Vector2i, to: Vector2i) -> bool:
	await _put(cave, from)
	var bot := CaveRobot.new(cave)
	bot._tc = self
	return await bot.v3._go([to])


func test_the_torn_roots_open_from_the_last_chamber_only() -> void:
	var cave := await _cave()
	await _put(cave, Vector2i(110, 26))
	var v := CaveRobot.new(cave).v3
	var gulf := Vector2i(113, 23)
	check_eq(cave.letter(Vector2i(113, 10)), "r", "the fist is shut")
	check(not v._reachable().has(Vector2i(115, 9)) and not v._reachable().has(Vector2i(116, 10)), "no way up from the gulf")
	var r: Array = cave.roots.filter(func(q): return Vector2i(113, 10) in q.cells)
	check(v._spots(r[0].cells).all(func(c): return c.x > 114), "and no stand of the gulf's from which a lantern opens it (%s)" % [v._spots(r[0].cells)])
	cave.light_niche(Vector2i(117, 10))
	await physics_frames(90)
	check_eq(cave.letter(Vector2i(113, 10)), ".", "the last lamp opens it")
	check(await _walks(cave, Vector2i(117, 10), gulf), "down by it")
	await physics_frames(1200)
	check_eq(cave.letter(Vector2i(113, 10)), ".", "for good")
	check(await _walks(cave, gulf, Vector2i(117, 10)), "and up")


func test_the_round_stone_opens_from_the_well_only() -> void:
	var cave := await _cave()
	await _put(cave, Vector2i(56, 51))
	var bot := CaveRobot.new(cave)
	var hole := Vector2i(68, 58)
	check(not bot.v3._reachable().has(Vector2i(78, 58)), "from the Sounding the hole is stopped")
	check(bot.v3.plan_push(bot.v3._reachable()).is_empty(), "and nothing there pushes the stone")
	var b: Node2D = cave.boulder_at(hole)
	var h := await _put(cave, Vector2i(78, 58))
	for i in 240:
		h.ix = -1.0
		await physics_frames(1)
		if cave.boulder_at(hole) == null and cave.cell_of(b.position).x < 68:
			break
	h.ix = 0.0
	await physics_frames(90)
	check(cave.cell_of(b.position).y > 60, "pushed from the Well it falls into the Sounding (%s)" % cave.cell_of(b.position))
	check(await _walks(cave, Vector2i(78, 58), Vector2i(66, 64)) or cave.cell_of(cave.hero.position).x < 68, "then he can go west")
	check(await _walks(cave, Vector2i(66, 59), Vector2i(78, 58)), "and back east, off the strand")


## Room 4's sagging shelf has a gap on each side: no rock beside it to hold one who walks on while it sinks.
func test_the_sagging_shelf_of_room_4_lets_him_go() -> void:
	var cave := await _cave()
	for y in cave.level.height:                     # so it is with every sagging shelf of the three shafts, but where it grows from the wall
		for x in range(78, 92):
			if y > 40 and cave.letter(Vector2i(x, y)) == "-":
				for d in [-1, 1]:
					var n := Vector2i(x + d, y)
					check(cave.letter(n) != "#" or cave.solid(cave.letter(n + Vector2i.UP)), "rock to step up on beside the shelf at (%d,%d)" % [x, y])
	for d in [-1, 1]:
		var h := await _put(cave, Vector2i(84 if d > 0 else 85, 44))
		await physics_frames(25)
		h.ix = d
		await physics_frames(6)
		h.jump_pressed = true
		h.jump_held = true
		await physics_frames(40)
		h.ix = 0.0
		h.jump_held = false
		check(h.is_on_floor() and CaveRobot.new(cave).here().y == 44 and absf(h.position.x / T - 85.0) > 1.9, "over the gap to the %s (%s)" % ["east" if d > 0 else "west", h.position / T])
		await physics_frames(250)


# ---------------------------------------------------------------- each shaft, the other way

## Up the Sounding is by its strands (the whole run and the niches go down it); down the Stair with the lantern low.
func test_the_sounding_up_and_the_stair_down() -> void:
	var cave := await _cave()
	for w in [[Vector2i(65, 113), Vector2i(56, 51)], [Vector2i(124, 19), Vector2i(116, 51)], [Vector2i(116, 51), Vector2i(124, 19)]]:
		await _put(cave, w[0])
		var bot := CaveRobot.new(cave)
		bot._tc = self
		bot.v3.back = w[1].y > w[0].y
		for i in 6:
			await bot.v3._go([w[1]])
			if bot.here() == w[1]:
				break
		check_eq(bot.here(), w[1], "%s > %s\n%s" % [w[0], w[1], "\n".join(bot.log.slice(-12))])
		check_eq(Game.hearts, 5, "no heart lost")


## Down the Well: over a lid he raises the lantern, and it lets him down by its roots to the cell below, unhurt.
func test_the_well_down() -> void:
	var cave := await _cave()
	for cell in CELLS:
		for lid in cell.slice(1):
			var h := await _put(cave, lid[1] + Vector2i.UP)
			var y := h.position.y
			h.tool_held = true
			await physics_frames(80)
			h.tool_held = false
			h.iy = 1.0                                 # down the roots under it
			for i in 220:
				await physics_frames(1)
				if lid[1].y == 52 and h.position.y > 56.5 * T:      # shards under these: off them to the step beside, as he came
					break
			h.iy = 0.0
			if lid[1].y == 52:
				var bot := CaveRobot.new(cave)
				bot._tc = self
				await bot.v3._go([Vector2i(87, 63)])
			check(h.position.y > y + 5.0 * T, "through %s (%s)" % [lid[1], h.position / T])
			check_eq(Game.hearts, 5, "and no heart lost")
			await physics_frames(800)                  # until it has shut again


# ---------------------------------------------------------------- the robot

func test_the_robot_knows_a_lid_from_a_stone_and_takes_the_nearest_cap() -> void:
	var cave := await _cave()
	var v := CaveRobot.new(cave).v3
	for p in PALE:
		for r in cave.roots:
			if p + Vector2i.DOWN in r.cells:
				check(v._a_floor(r), "%s is a stone: never lit on purpose" % p)
	for cell in CELLS:
		for lid in cell.slice(1):
			for r in cave.roots:
				if lid[1] in r.cells:
					check(not v._a_floor(r), "%s is a lid" % lid[1])
	await _put(cave, Vector2i(85, 99))                # (the cap of bed 3 and the Well's first come before it in the file)
	var bot := CaveRobot.new(cave)
	bot._tc = self
	await bot.v3.open_way()
	check("light the cap (87, 89)" in bot.log[0] or "light the cap (87, 89)" in "\n".join(bot.log), "the cap of the cell he is in (%s)" % "\n".join(bot.log.slice(0, 3)))


## The whole way with caps that burn half as long: not so tight that one slip ends it. And each word is said once.
func test_he_passes_with_short_caps_and_each_hint_is_said_once() -> void:
	var cave := await _cave()
	var said := {}
	var was := [""]
	var here := [cave]                                # (in a list: the cave is gone before the watch is)
	var watch := func() -> void:
		if not is_instance_valid(here[0]) or here[0].leaving:
			return
		for c in here[0].caps:
			c.left = mini(c.left, 360)
		var up: String = here[0].hints.now if here[0].hints.label.visible else ""
		if up != was[0]:
			was[0] = up
			if was[0] != "":
				said[was[0]] = said.get(was[0], 0) + 1
	get_tree().physics_frame.connect(watch)
	var bot := CaveRobot.new(cave)
	var ok := await bot.run(self)
	get_tree().physics_frame.disconnect(watch)
	check(ok, "with caps of 6 s\n%s" % "\n".join(bot.log.slice(-20)))
	check_eq(Game.hearts, 5, "no heart lost")
	check(not Array(bot.log).any(func(l): return PALE.any(func(p): return "light the roots %s" % str(p + Vector2i.DOWN) in l)), "never lights a pale stone")
	printerr("    hints: %s" % said)
	check(said.values().all(func(n): return n == 1), "each hint once: %s" % said)
