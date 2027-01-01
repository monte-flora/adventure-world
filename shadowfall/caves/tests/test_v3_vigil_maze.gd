extends TestCase
## The Crumbling Vigil's three shafts on real physics: the Sounding (down), the Wick Well (five cells up, each lid held open
## by a cap that burns 11 s) and the Pale Stair (pale stones that a raised lantern takes away).

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const T := 32.0
## Each cell of the Well: the box of its stands, then [cap, one square of its lid] for each lid.
const CELLS := [
	[Rect2i(68, 101, 14, 11), [Vector2i(72, 101), Vector2i(69, 100)]],
	[Rect2i(68, 89, 14, 11), [Vector2i(77, 89), Vector2i(79, 88)]],
	[Rect2i(68, 77, 14, 11), [Vector2i(77, 77), Vector2i(79, 76)], [Vector2i(71, 77), Vector2i(68, 76)]],
	[Rect2i(68, 65, 14, 11), [Vector2i(77, 65), Vector2i(79, 64)]],
	[Rect2i(68, 53, 14, 11), [Vector2i(72, 53), Vector2i(69, 52)]]]
const LIT_FROM := [Vector2i(74, 103), Vector2i(75, 91), Vector2i(74, 79), Vector2i(75, 67), Vector2i(74, 55)]
const PALE := [Vector2i(104, 47), Vector2i(102, 38), Vector2i(104, 33), Vector2i(107, 27), Vector2i(100, 23), Vector2i(101, 19)]
const HARD := [[Vector2i(64, 64), Vector2i(59, 63)], [Vector2i(56, 103), Vector2i(62, 105)], [Vector2i(69, 92), Vector2i(74, 91)],
	[Vector2i(100, 39), Vector2i(105, 38)], [Vector2i(100, 30), Vector2i(105, 29)]]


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
	check_eq(last, Vector2i(99, 10), "the last lamp is the one by the Stone")
	check_eq(cave.letter(Vector2i(105, 10)), "*", "the Stone stands where it stood")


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
						if r.cells.any(func(c): return c.y == box.position.y - 1 and c.x >= 68 and c.x <= 81):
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
		await _put(cave, Vector2i(99, 51))
		await physics_frames(400)
		check_eq(cave.letter(p + Vector2i.DOWN), "r", "%s grows back in the dark" % p)


func test_what_the_two_lamps_hold_open() -> void:
	var cave := await _cave()
	for n in [[Vector2i(98, 39), [Vector2i(102, 39)]], [Vector2i(99, 10), [Vector2i(95, 10), Vector2i(102, 12)]]]:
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
