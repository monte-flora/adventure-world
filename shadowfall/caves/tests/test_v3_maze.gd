extends TestCase
## The Taproot as a maze (2026-12-31): its long jumps, its two knots of dead root, its new shafts. The rest of the cave: test_v3_robot.gd.

const TAPROOT := "v3/01_the_taproot.txt"
const T := 32.0
const Losses := preload("res://caves/tests/test_v3_robot.gd").Losses
## From, to: every jump of the three shafts (maze round 2, 2027-01-01), mostly onto stones 2 wide that hang free. The widest are 4 squares over and 1 up: 88 % of his reach.
const JUMPS := [
	[Vector2i(94, 61), Vector2i(98, 60)], [Vector2i(99, 60), Vector2i(102, 58)], [Vector2i(100, 55), Vector2i(96, 53)], [Vector2i(95, 53), Vector2i(93, 51)],
	[Vector2i(93, 51), Vector2i(98, 50)], [Vector2i(99, 50), Vector2i(102, 48)], [Vector2i(100, 45), Vector2i(96, 43)], [Vector2i(95, 43), Vector2i(93, 41)],
	[Vector2i(93, 41), Vector2i(98, 40)], [Vector2i(99, 40), Vector2i(102, 38)], [Vector2i(101, 35), Vector2i(102, 33)], [Vector2i(102, 33), Vector2i(98, 31)],
	[Vector2i(97, 31), Vector2i(94, 29)],
	[Vector2i(28, 64), Vector2i(23, 63)], [Vector2i(19, 59), Vector2i(23, 58)], [Vector2i(26, 51), Vector2i(22, 49)], [Vector2i(20, 46), Vector2i(25, 45)],
	[Vector2i(26, 45), Vector2i(27, 43)], [Vector2i(27, 43), Vector2i(23, 41)], [Vector2i(24, 37), Vector2i(19, 36)],
]
## From, to, by pulling up onto a lip or by catching roots overhead.
const PULL_UPS := [[Vector2i(102, 58), Vector2i(101, 55)], [Vector2i(102, 48), Vector2i(101, 45)], [Vector2i(102, 38), Vector2i(101, 35)], [Vector2i(21, 49), Vector2i(20, 46)]]
const CATCHES := [[Vector2i(19, 62), Vector2i(19, 60)], [Vector2i(24, 58), Vector2i(26, 55)], [Vector2i(23, 41), Vector2i(24, 40)], [Vector2i(19, 36), Vector2i(21, 33)]]


func _cave() -> CaveV3:
	Scenes.goto("cave", {"file": TAPROOT, "foes": false})
	await physics_frames(3)
	Scenes.screen.hero.set_meta("test", true)
	return Scenes.screen


## Each is made from a run that starts in the middle of the last square, and may be pressed anywhere in a stretch before and behind the edge.
func test_every_long_jump_can_be_made() -> void:
	var cave := await _cave()
	var h: HeroSide = cave.hero
	var bot := CaveRobot.new(cave)
	for j in JUMPS:
		var d := signi(j[1].x - j[0].x)
		var edge: float = (j[0].x + (1 if d > 0 else 0)) * T
		var good := []
		var wall: bool = cave.solid(cave.letter(j[1] + Vector2i.DOWN)) and absi(j[1].x - j[0].x) == 1      # a step up right beside him: he can't run past its edge
		for off in range(-37 if wall else -12, -12 if wall else 29, 4):
			for b in cave.brackets:
				b.mend()
			h.position = cave._cell_spot(j[0])
			h.velocity = Vector2.ZERO
			h.state = HeroSide.NORMAL
			h.ix = 0.0
			h.jump_held = false
			cave.hero.fall_top = h.position.y
			await physics_frames(6)
			var pressed := false
			for i in 90:
				h.ix = d if not pressed or (h.position.x - cave._cell_spot(j[1]).x) * d < 0.0 else 0      # over the stone he lets go: most are 2 wide
				if not pressed and (h.position.x - edge) * d >= off:
					h.jump_pressed = true
					h.jump_held = true
					pressed = true
				await physics_frames(1)
				if pressed and h.state == HeroSide.NORMAL and h.is_on_floor() and h.velocity.y >= 0.0 and bot.here().y != j[0].y:
					break
			await physics_frames(6)                   # (he may land with his heels over the lip: a step on)
			if bot.here().y == j[1].y and (bot.here().x - j[1].x) * d >= 0:
				good.append(off)
		printerr("    %s > %s: pressed %s px past the edge" % [j[0], j[1], good])
		check(good.size() >= 3, "%s > %s can be made, pressed at %s px past the edge" % [j[0], j[1], good])
		h.jump_held = false


func test_every_pull_up_and_catch_can_be_made() -> void:
	var cave := await _cave()
	var h: HeroSide = cave.hero
	var bot := CaveRobot.new(cave)
	bot._tc = self
	for m: Array in PULL_UPS.map(func(p): return ["mantle"] + p) + CATCHES.map(func(p): return ["catch"] + p):
		var made := 0
		for off in [-8.0, 0.0, 8.0]:
			h.state = HeroSide.NORMAL
			h.velocity = Vector2.ZERO
			h.position = cave._cell_spot(m[1]) + Vector2(off, 0)
			h.fall_top = h.position.y
			await physics_frames(6)
			await bot.v3.did(m[0], m[2])
			made += int(bot.here().y <= m[2].y and (m[0] == "mantle" or h.state == HeroSide.CLIMB))
		printerr("    %s %s > %s: %d of 3" % [m[0], m[1], m[2], made])
		check_eq(made, 3, "%s %s > %s" % m)


func _hit(h: HeroSide, side: int) -> void:
	h.facing = side
	h.attack_pressed = true
	await physics_frames(25)


## Rock from above; from below one blow on its foot makes it a root to climb, and it stays cut.
func test_a_knot_is_cut_from_below_for_good() -> void:
	for k: Array in [[Vector2i(40, 24), Vector2i(39, 18), Vector2i(39, 23), -1], [Vector2i(91, 20), Vector2i(89, 15), Vector2i(90, 19), -1]]:
		var cave := await _cave()
		var h: HeroSide = cave.hero
		h.position = cave._cell_spot(k[1])
		await physics_frames(20)
		check_eq(cave.cell_of(h.position), k[1], "he stands on it")
		h.iy = 1.0
		h.attack_pressed = true
		await physics_frames(25)
		await _hit(h, 1)
		h.iy = 0.0
		check_eq(cave.letter(k[2]), "Y", "from above nothing cuts it")
		h.position = cave._cell_spot(k[0])
		await physics_frames(20)
		await _hit(h, k[3])
		check_eq(cave.letter(k[2]), "H", "from below it is cut")
		var bot := CaveRobot.new(cave)
		bot._tc = self
		check(await bot.v3._go([k[1]]), "up it, to the top\n" + "\n".join(bot.log.slice(-6)))
		check(await bot.v3._go([k[0]]), "and down again: %s, %s, state %d\n" % [bot.here(), h.position / T, h.state] + "\n".join(bot.log.slice(-6)))
		cave = await _cave()
		check_eq(cave.letter(k[2]), "H", "the next visit too")


func _ways(cave: CaveV3, from: Vector2i) -> Dictionary:
	cave.hero.position = cave._cell_spot(from)
	cave.hero.state = HeroSide.NORMAL
	await physics_frames(20)
	return CaveRobot.new(cave).v3._reachable()


## The knots close the old roots: from the hollow the way down is the Rift.
func test_uncut_the_way_down_is_the_rift() -> void:
	var cave := await _cave()
	for r in cave.roots:
		if not cave.drowned(r):
			cave._root_letters(r, ".")
	var ways := await _ways(cave, Vector2i(91, 15))
	check(ways.has(Vector2i(96, 65)) and ways.has(Vector2i(92, 29)), "by the Rift he gets to the Underway")
	check(ways.get(Vector2i(90, 21), 0) > ways.get(Vector2i(96, 65), 999), "and to the root under the knot only through it")
	for k in cave.knots:
		cave._untie(k)
	ways = await _ways(cave, Vector2i(91, 15))
	check(ways.get(Vector2i(90, 21), 999) < 12, "cut: straight down")
	ways = await _ways(cave, Vector2i(92, 29))
	check(ways.get(Vector2i(91, 15), 999) < 30, "and straight up")


## Without the long jumps the climb out of the Rift ends at its shoulder.
func test_short_jumps_stop_in_the_rift() -> void:
	var cave := await _cave()
	cave.hero.position = cave._cell_spot(Vector2i(96, 65))
	await physics_frames(20)
	var v := CaveRobot.new(cave).v3
	v.leaps = false
	check(not v._reachable().keys().any(func(c): return c.y < 60), "nothing over the shoulder")
	v.leaps = true
	check(v._reachable().has(Vector2i(93, 29)), "with them: out at the top")


## The Climb Out's sagging shelf is needed: without it the stone beside it is in reach, the low hall is not.
func test_the_chain_needs_its_sagging_shelf() -> void:
	var cave := await _cave()
	for there in [true, false]:
		if not there:
			for c in [Vector2i(27, 44), Vector2i(28, 44)]:
				cave.set_letter(c, ".")
		var ways := await _ways(cave, Vector2i(25, 71))
		check(ways.has(Vector2i(25, 45)) and ways.has(Vector2i(18, 46)), "up to the stone beside it")
		check_eq(ways.has(Vector2i(22, 29)), there, "and to the low hall only with it")
		if not there:
			check_eq(_highest(ways, 17, 28, 30), 45, "he stops on the stone at row 45")


## The highest row he gets to in these columns, from row `top` down.
func _highest(ways: Dictionary, left: int, right: int, top: int) -> int:
	return ways.keys().filter(func(c): return c.x >= left and c.x <= right and c.y >= top).map(func(c): return c.y).min()


## Step 7 of maze round 2: each of these is the only way up its step. Taken out, he stops one step lower.
func test_each_stone_and_bough_of_the_climbs_is_needed() -> void:
	for m: Array in [
			["no stone A in the Rift", Rect2i(98, 61, 2, 1), Vector2i(96, 65), [93, 102, 30], 61, Vector2i(93, 29)],
			["no bough E1 in the Climb Out", Rect2i(26, 52, 3, 4), Vector2i(25, 71), [17, 28, 30], 58, Vector2i(22, 29)],
			["no bough E2 in the Climb Out", Rect2i(24, 38, 5, 3), Vector2i(25, 71), [17, 28, 30], 41, Vector2i(22, 29)]]:
		var cave := await _cave()
		check((await _ways(cave, m[2])).has(m[5]), "with everything there he gets out at the top")
		for y in range(m[1].position.y, m[1].end.y):
			for x in range(m[1].position.x, m[1].end.x):
				cave.set_letter(Vector2i(x, y), ".")
		var ways := await _ways(cave, m[2])
		printerr("    %s: up to row %d" % [m[0], _highest(ways, m[3][0], m[3][1], m[3][2])])
		check_eq(_highest(ways, m[3][0], m[3][1], m[3][2]), m[4], "%s: he stops at row %d" % [m[0], m[4]])
		check(not ways.has(m[5]), "%s: no way out at the top" % m[0])


## ...and the clock is not a lock: a shelf that bears him for ever, or for 20 frames, and sextons that no blow kills: the robot gets the lode and out.
func test_he_passes_with_another_clock_and_with_sextons_that_never_die() -> void:
	for m: Array in [["shelves that never tip", 1 << 30, false], ["shelves that bear him for 20 frames", 20, false], ["sextons that never die", 54, true]]:
		Game.reset()
		Game.max_hearts = 5
		Game.hearts = 5
		Scenes.goto("cave", {"file": TAPROOT, "foes": m[2]})
		await physics_frames(3)
		var cave: CaveV3 = Scenes.screen
		for b in cave.brackets:
			b.holds_for = m[1]
		var flyers := []
		var dead := cave.buried
		for f in cave.monsters.get_children():
			if f is V3Flyer:
				f.hp = 1000
				flyers.append(f)
			else:
				f.queue_free()
		check_eq(flyers.size(), 3 if m[2] else 0, "three sextons, or none")
		var t := Engine.get_physics_frames()
		var lost := Losses.new()
		var bot := CaveRobot.new(cave)
		var ok: bool = await bot.run(self)
		printerr("    %s: %s, %.0f s, %d hearts lost" % [m[0], ok, (Engine.get_physics_frames() - t) / 60.0, lost.n])
		check(ok, "%s: the lode and out\n%s" % [m[0], "\n".join(bot.log.slice(-25))])
		check_eq(lost.n, 0, "%s: no heart lost" % m[0])
		check(dead.is_empty(), "and no sexton died")


## The Rootfall is a way down only: whichever side of a stone he steps off, he gets to the strand.
func test_the_rootfall_goes_down_only() -> void:
	var cave := await _cave()
	for top in [Vector2i(51, 39), Vector2i(46, 44), Vector2i(43, 54), Vector2i(46, 57), Vector2i(53, 59), Vector2i(53, 50)]:
		var ways := await _ways(cave, top)
		check(ways.has(Vector2i(47, 65)), "from %s down to the strand" % top)
	var ways := await _ways(cave, Vector2i(50, 65))
	check(not ways.keys().any(func(c): return c.x > 41 and c.x < 55 and c.y > 36 and c.y < 51), "and nothing over its teeth from its foot")
	printerr("    from the Rootfall's foot: up to row %d" % _highest(ways, 42, 54, 30))


## Both ways (step 8): the Rift and the Climb Out each walked down and up again, on real physics, no heart lost.
func test_the_two_climbs_are_walked_down_and_up_again() -> void:
	for m: Array in [["Rift", Vector2i(93, 29), Vector2i(96, 65)], ["Climb Out", Vector2i(22, 29), Vector2i(25, 71)]]:
		Game.max_hearts = 5
		Game.hearts = 5
		var cave := await _cave()
		cave.hero.position = cave._cell_spot(m[1])
		await physics_frames(20)
		var bot := CaveRobot.new(cave)
		bot._tc = self
		var lost := Losses.new()
		for leg in [["down", m[2]], ["up", m[1]]]:
			var t := Engine.get_physics_frames()
			var ok: bool = await bot.v3._go([leg[1]])
			printerr("    %s, %s: %s, %.0f s, %d hearts lost" % [m[0], leg[0], ok, (Engine.get_physics_frames() - t) / 60.0, lost.n])
			check(ok, "%s, %s: he is at %s\n%s" % [m[0], leg[0], bot.here(), "\n".join(bot.log.slice(-12))])
		check_eq(lost.n, 0, "%s: no heart lost" % m[0])


## The foot of the Climb Out (a player was stuck there, 2027-01-01): off the bank or out of the water, with UP held, he has the roots however he comes.
func test_the_foot_of_the_climb_out_forgives() -> void:
	var cave := await _cave()
	var h: HeroSide = cave.hero
	for way: String in ["jump", "step off", "swim"]:
		var made := 0
		var tries := 0
		for off in range(0, 56, 8):
			h.state = HeroSide.NORMAL
			h.velocity = Vector2.ZERO
			h.iy = 0.0
			h.ix = 0.0
			h.jump_held = false
			h.diving = false
			h.position = cave._cell_spot(Vector2i(25, 71)) + Vector2(off, 0) if way != "swim" else cave._cell_spot(Vector2i(20, 72)) + Vector2(off, 0)
			h.fall_top = h.position.y
			await physics_frames(20)
			h.iy = -1.0
			h.ix = -1.0 if way != "swim" else 1.0
			if way == "jump":
				h.jump_pressed = true
				h.jump_held = true
			tries += 1
			for i in 90:
				await physics_frames(1)
				if h.state == HeroSide.CLIMB:
					h.ix = 0.0
					var top := h.position.y
					for k in 60:
						await physics_frames(1)
						top = minf(top, h.position.y)
					made += int(top < 69.0 * T)
					break
		h.iy = 0.0
		h.ix = 0.0
		printerr("    %s: %d of %d" % [way, made, tries])
		check_eq(made, tries, "%s: he has the roots" % way)


## Nothing floats: each stone that hangs free, in every cave, has hairs up to both sides, and each hair ends in rock or a root.
func test_every_hung_stone_is_held() -> void:
	for f in Paths.level_files("v3"):
		var rows := LevelFile.load_file(Paths.level(f)).rows
		for s in V3Holds.find(rows):
			check(Vector2i(-1, -1) not in s.holds, "%s: the stone at %s is held on both sides %s" % [f, s.at, s.holds])
			for h in V3Holds.hairs(rows, s):
				var c := Vector2i((h[1] / T).floor())
				check(rows[c.y][c.x] in "#H" and c.y < s.at.y, "%s: a hair of %s ends in rock or a root (%s)" % [f, s.at, c])
	var cave := await _cave()
	check_eq(cave.look.hung.size(), 16, "the Taproot's stones")


## The hairs are no rope: with UP held he falls through them.
func test_the_hairs_cannot_be_climbed() -> void:
	var cave := await _cave()
	var h: HeroSide = cave.hero
	var n := 0
	for s in cave.look.hung:
		for hair in s.hairs:
			var p: Vector2 = hair[0].lerp(hair[1], 0.5)
			if hair[2] or cave.letter_at(p) != "." or cave.letter_at(p + Vector2(0, 21)) != "." or cave.letter_at(p - Vector2(0, 21)) != ".":
				continue
			h.position = p
			h.velocity = Vector2.ZERO
			h.state = HeroSide.NORMAL
			h.iy = -1.0
			await physics_frames(4)
			n += 1
			check(h.state == HeroSide.NORMAL and h.position.y > p.y, "he falls past the hair at %s" % (p / T))
	h.iy = 0.0
	check(n > 12, "%d hairs tried" % n)


## Seven Stones are counted where one can be found; here the prize is gold.
func test_the_stones_are_counted_only_where_one_lies() -> void:
	for f: Array in [[TAPROOT, false], ["v3/stone_1_the_crumbling_vigil.txt", true]]:
		Scenes.goto("cave", {"file": f[0], "foes": false})
		await physics_frames(3)
		var hud = Scenes.screen.get_children().filter(func(c): return "counts_stones" in c)[0]
		check_eq(hud.stones.visible, f[1], f[0])
