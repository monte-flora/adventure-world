extends "res://caves/tests/v3_stair_run.gd"
## The Dripping Stair (cave 5): its water, and that nothing but the water gets him on. No trap and both ways: test_v3_stair_ways.gd.

const SHELF := Rect2i(46, 60, 2, 2)              # the first stone of the Well's chain, over the floating log
const FRAME := Vector2i(80, 57)


# ---------------------------------------------------------------- the water

func test_the_dam_lets_the_pool_into_the_deep() -> void:
	var h := await _open()
	var c := _cave()
	_put(h, 87, 19)
	await physics_frames(20)
	var bed := c.lake()
	check(bed.size() > 1000 and not bed.keys().any(func(p): return c.water.has(p)), "the deep is dry (%d squares)" % bed.size())
	check_eq(bed.keys().map(func(p): return p.y).min(), LINE, "and will fill to the pale line")
	var pool: Array = c.water.keys().filter(func(p): return p.x >= 76 and p.x <= 85 and p.y <= 19)
	for i in 2:
		h.facing = -1
		h.attack_pressed = true
		await physics_frames(20)
	check(c.dams[0].t > 0, "two strokes break it")
	var dry := 0
	var full := 0
	for i in range(1, 700):
		await physics_frames(1)
		if dry == 0 and not pool.any(func(p): return c.water.has(p)):
			dry = i
		if full == 0 and bed.keys().all(func(p): return c.water.has(p)):
			full = i
			break
	printerr("    pool dry after %d frames, the lake full after %d" % [dry, full])
	check(dry > 0 and dry < 160, "the pool runs out (%d)" % dry)
	check(full > 0 and full < 420, "the lake fills (%d)" % full)
	check_eq(Game.hearts, 5, "no heart lost")
	await physics_frames(60)
	for l in c.logs:
		if l.width > 5.5 * T:
			check(absf((l.position.y + V3Props.Log.FLOAT) / T - LINE) < 0.1, "the bed's log has come up with it (%.2f)" % (l.position.y / T))


func test_the_camera_shows_the_lake_once_and_he_waits() -> void:
	var h := await _open(true)
	var c := _cave()
	_put(h, 87, 19)
	await physics_frames(30)
	c.dams[0].t = 1
	await physics_frames(CaveV3.RUMBLE + 1)
	check(c.show_t > 0, "it starts as the dam goes")
	var at := h.position
	var seen := 0
	var n := 0
	while c.show_t > 0 and n < 400:
		h.ix = -1.0
		h.jump_pressed = n % 9 == 0
		h.dash_pressed = n % 7 == 0
		c.hurt_hero(h.position + Vector2(20, 0))
		await physics_frames(1)
		n += 1
		seen += int(absf(c.cam.get_screen_center_position().y / T - 71.0) < 4.0)
	check(seen >= 100 and seen <= 150, "about two seconds of the lake (%d frames)" % seen)
	check(h.position.distance_to(at) < 3.0, "he has not moved (%s)" % (h.position - at))
	check_eq(Game.hearts, 5, "nor been hurt")
	h.ix = 0.0
	await physics_frames(70)
	check(absf(c.cam.get_screen_center_position().y - h.position.y) < 3.0 * T, "and it is back with him")
	check_eq(c.show_t, 0, "once")


func test_pale_roots_hold_under_water_and_open_in_air() -> void:
	var h := await _open()
	var c := _cave()
	_put(h, 75, 14)
	await physics_frames(20)
	h.tool_held = true
	await physics_frames(120)
	check_eq(c.letter(Vector2i(75, 17)), "r", "his lantern on the bank: they do not move")
	await _flood()
	_put(h, 77, 19)
	await physics_frames(20)
	h.tool_held = true
	await physics_frames(120)
	h.tool_held = false
	check_eq(c.letter(Vector2i(75, 17)), ".", "the pool gone: they draw back")


func test_the_frame_floats_with_him_on_it() -> void:
	var h := await _open()
	await _flood()
	_put(h, FRAME.x, FRAME.y)
	await physics_frames(20)
	await _cut()
	var l = _cave().webs.lines[0].load
	check(absf((l.position.y + V3Props.Log.FLOAT) / T - LINE) < 0.4, "it floats (%.2f)" % (l.position.y / T))
	check(l.holds(h) and h.is_on_floor(), "with him on it (%s)" % (h.position / T))
	check_eq(Game.hearts, 5, "no heart lost")
	var bot := CaveRobot.new(_cave())
	bot._tc = self
	check(await bot.v3._go([Vector2i(84, 61)]), "and it is the step to the lode's hollow (%s)" % bot.here())


## [name, x he floats at, way, where he stands then]
const BANKS := [["the Sink, west", 24, -1, Vector2i(21, 63)], ["the Sink, east", 29, 1, Vector2i(31, 63)], ["the window", 40, -1, Vector2i(36, 63)], ["the east window", 50, 1, Vector2i(53, 64)],
	["the Flue's stone", 62, -1, Vector2i(61, 63)], ["under the lode", 86, 1, Vector2i(88, 63)], ["the Flue's ledge", 61, 1, Vector2i(64, 64)]]

func test_out_of_the_lake_at_every_bank_and_onto_nothing_that_floats() -> void:
	var h := await _open()
	await _flood()
	for b: Array in BANKS:
		_put(h, b[1], LINE)
		await physics_frames(50)
		h.ix = b[2]
		h.jump_held = true
		for i in 240:
			await physics_frames(1)
			if h.is_on_floor() and h.state == HeroSide.NORMAL and not _cave().deep(h):
				break
		var at := _cave().cell_of(h.position)
		check(at.y == b[3].y and (at.x - b[3].x) * b[2] >= 0, "%s: out (%s)" % [b[0], at])
	for b in [["the log from the west", 38, 1], ["the log from the east", 49, -1]]:
		_put(h, b[1], LINE)
		await physics_frames(50)
		for i in 240:
			h.ix = b[2]
			h.jump_held = true
			h.jump_pressed = i % 20 == 0
			await physics_frames(1)
			if h.is_on_floor() and h.state == HeroSide.NORMAL:
				break
		check(not h.is_on_floor(), "%s: not out of the water (%s)" % [b[0], h.position / T])


# ---------------------------------------------------------------- what is needed

## Dry, no jump and no dash from any bank gets him onto the chain; nor does it when the lake is there, but from the log.
func test_the_log_is_the_only_step_to_the_chain() -> void:
	await _open()
	var offs := range(-8, 32, 8)
	var lates := range(2, 46, 6)
	for wet in [false, true]:
		if wet:
			await _flood()
		for g: Array in [["the window", Vector2i(34, 63), 37.0, 1], ["the east window", Vector2i(55, 64), 53.0, -1], ["the Flue's stone", Vector2i(61, 63), 59.0, -1]]:
			var got := await _sweep(g[1], g[2], g[3], SHELF, lates, offs)
			check_eq(got[0], 0, "%s, %s: never onto the chain" % [g[0], "flooded" if wet else "dry"])
	var up := await _sweep(Vector2i(42, 63), 46.0, 1, SHELF, [999], range(-60, 10, 10), 14.0)
	check(up[0] * 2 >= up[1], "from the log: up (%d of %d)" % up)


func test_without_the_dam_or_the_dash_he_gets_no_further() -> void:
	await _open()
	var c := _cave()
	c.hero.position = c._cell_spot(Vector2i(71, 14))
	await physics_frames(10)
	var ways := CaveRobot.new(c).v3._reachable()
	check(ways.has(Vector2i(87, 19)), "the dam whole: the pocket")
	check(not ways.has(Vector2i(72, 19)) and not ways.keys().any(func(p): return p.y > 22 and p.y < 58 and p.x > 69), "and nothing under it")
	c.hero.position = c._cell_spot(Vector2i(57, 69))
	Game.stones.erase("dawn")
	await physics_frames(10)
	ways = CaveRobot.new(c).v3._reachable()
	check(ways.has(Vector2i(58, 50)), "no dash: up the Flue to its gap")
	check(not ways.has(Vector2i(71, 14)), "and no further")


# ---------------------------------------------------------------- measured: the long jumps

## [from, edge, way, where]: eight squares of air, 80 % of the ten he clears.
const DASHES := [["flight 4", Vector2i(2, 45), 5.0, 1, Rect2i(13, 44, 2, 2)], ["the Flue", Vector2i(56, 50), 59.0, 1, Rect2i(67, 49, 3, 2)],
	["the Sluice", Vector2i(87, 39), 84.0, -1, Rect2i(72, 38, 4, 2)], ["the Well", Vector2i(37, 50), 40.0, 1, Rect2i(48, 49, 3, 2)]]
## 88 % of a plain jump.
const LEAPS := [["the Flue", Vector2i(56, 41), 59.0, 1, Rect2i(62, 39, 2, 2)], ["the Well, low", Vector2i(52, 56), 50.0, -1, Rect2i(44, 54, 2, 2)], ["the Well, high", Vector2i(37, 38), 40.0, 1, Rect2i(44, 36, 2, 2)]]

func test_every_long_jump_can_be_made() -> void:
	await _open()
	for j: Array in DASHES:
		var got := await _sweep(j[1], j[2], j[3], j[4], [10, 18, 26], range(-12, 9, 4))
		printerr("    %s, dash: %d of %d" % [j[0], got[0], got[1]])
		check(got[0] * 3 >= got[1], "%s: the dash makes it (%d of %d)" % [j[0], got[0], got[1]])
		got = await _sweep(j[1], j[2], j[3], j[4], [999], range(-12, 29, 4))
		check_eq(got[0], 0, "%s: no plain jump does" % j[0])
	for j: Array in LEAPS:
		var got := await _sweep(j[1], j[2], j[3], j[4], [999], range(-12, 9, 4))
		printerr("    %s, jump: %d of %d" % [j[0], got[0], got[1]])
		check(got[0] * 3 >= got[1], "%s: a plain jump makes it (%d of %d)" % [j[0], got[0], got[1]])
