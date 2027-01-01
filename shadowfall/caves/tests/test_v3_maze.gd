extends TestCase
## The Taproot as a maze (2026-12-31): its long jumps, its two knots of dead root, its new shafts. The rest of the cave: test_v3_robot.gd.

const TAPROOT := "v3/01_the_taproot.txt"
const T := 32.0
## From, to. The widest are 4 squares over and 1 up: 88 % of his reach.
const JUMPS := [
	[Vector2i(83, 61), Vector2i(87, 60)], [Vector2i(91, 57), Vector2i(87, 56)], [Vector2i(83, 53), Vector2i(88, 52)], [Vector2i(91, 49), Vector2i(87, 48)],
	[Vector2i(83, 45), Vector2i(87, 44)], [Vector2i(91, 41), Vector2i(86, 40)], [Vector2i(83, 37), Vector2i(88, 36)], [Vector2i(91, 33), Vector2i(86, 32)],
	[Vector2i(28, 64), Vector2i(23, 63)], [Vector2i(21, 60), Vector2i(25, 59)], [Vector2i(28, 56), Vector2i(24, 55)], [Vector2i(21, 52), Vector2i(26, 51)],
	[Vector2i(28, 48), Vector2i(23, 47)], [Vector2i(17, 42), Vector2i(22, 41)], [Vector2i(23, 38), Vector2i(19, 37)], [Vector2i(17, 34), Vector2i(22, 33)],
]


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
		for off in range(-12, 29, 4):
			h.position = cave._cell_spot(j[0])
			h.velocity = Vector2.ZERO
			h.state = HeroSide.NORMAL
			h.ix = 0.0
			h.jump_held = false
			cave.hero.fall_top = h.position.y
			await physics_frames(6)
			var pressed := false
			for i in 90:
				h.ix = d
				if not pressed and (h.position.x - edge) * d >= off:
					h.jump_pressed = true
					h.jump_held = true
					pressed = true
				await physics_frames(1)
				if pressed and h.state == HeroSide.NORMAL and h.is_on_floor() and (h.position.x - edge) * d > 40.0:
					break
			await physics_frames(6)                   # (he may land with his heels over the lip: a step on)
			if bot.here().y == j[1].y and (bot.here().x - j[1].x) * d >= 0:
				good.append(off)
		printerr("    %s > %s: pressed %s px past the edge" % [j[0], j[1], good])
		check(good.size() >= 3, "%s > %s can be made, pressed at %s px past the edge" % [j[0], j[1], good])
		h.jump_held = false


func _hit(h: HeroSide, side: int) -> void:
	h.facing = side
	h.attack_pressed = true
	await physics_frames(25)


## Rock from above; from below one blow on its foot makes it a root to climb, and it stays cut.
func test_a_knot_is_cut_from_below_for_good() -> void:
	for k: Array in [[Vector2i(31, 24), Vector2i(30, 18), Vector2i(30, 23), -1], [Vector2i(80, 20), Vector2i(78, 15), Vector2i(79, 19), -1]]:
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
	var ways := await _ways(cave, Vector2i(80, 15))
	check(ways.has(Vector2i(85, 65)) and ways.has(Vector2i(81, 29)), "by the Rift he gets to the Underway")
	check(ways.get(Vector2i(79, 21), 0) > ways.get(Vector2i(85, 65), 999), "and to the root under the knot only through it")
	for k in cave.knots:
		cave._untie(k)
	ways = await _ways(cave, Vector2i(80, 15))
	check(ways.get(Vector2i(79, 21), 999) < 12, "cut: straight down")
	ways = await _ways(cave, Vector2i(81, 29))
	check(ways.get(Vector2i(80, 15), 999) < 30, "and straight up")


## Without the long jumps the climb out of the Rift ends at its third.
func test_short_jumps_stop_in_the_rift() -> void:
	var cave := await _cave()
	cave.hero.position = cave._cell_spot(Vector2i(85, 65))
	await physics_frames(20)
	var v := CaveRobot.new(cave).v3
	v.leaps = false
	check(not v._reachable().keys().any(func(c): return c.y < 50), "nothing over the third jump")
	v.leaps = true
	check(v._reachable().has(Vector2i(82, 29)), "with them: out at the top")


## The chain's sagging shelf is needed: without it the rest is in reach, the low hall is not.
func test_the_chain_needs_its_sagging_shelf() -> void:
	var cave := await _cave()
	for there in [true, false]:
		if not there:
			for c in [Vector2i(18, 38), Vector2i(19, 38)]:
				cave.set_letter(c, ".")
		var ways := await _ways(cave, Vector2i(25, 71))
		check(ways.has(Vector2i(23, 38)) and ways.has(Vector2i(18, 45)), "up to the last jump before it")
		check_eq(ways.has(Vector2i(22, 29)), there, "and to the low hall only with it")


## The rotten span only costs time: under it he lands beside the shards' trench or in it, and walks on.
func test_through_the_rotten_span_the_way_goes_on() -> void:
	var cave := await _cave()
	for x in range(37, 42):
		cave.set_letter(Vector2i(x, 46), ".")
	var ways := await _ways(cave, Vector2i(35, 45))
	check(ways.has(Vector2i(38, 65)), "down to the strand")
