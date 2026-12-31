extends TestCase
## The Root Cellars: each thing it is built on is needed (take one away and the robot stops at that beat), and the
## short cuts that would spoil it can't be made. That the robot beats it five times is in test_v3_robot.gd.

const CELLARS := "v3/02_the_root_cellars.txt"
const T := 32.0


func _run(changes: Array) -> CaveRobot:
	var lf := LevelFile.load_file(Paths.level(CELLARS))
	var text := "format: 3\nkit: earth\n"
	var rows := lf.rows
	for c in changes:                                # [col, row, letter] or [from, to]
		if c.size() == 3:
			check(rows[c[1]][c[0]] != c[2], "the change changes something")
			rows[c[1]] = rows[c[1]].substr(0, c[0]) + c[2] + rows[c[1]].substr(c[0] + 1)
		else:
			for r in rows.size():
				rows[r] = rows[r].replace(c[0], c[1])
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"text": text + "\n".join(rows), "foes": false})
	await physics_frames(2)
	var bot := CaveRobot.new(Scenes.screen)
	bot.beaten = await bot.run(self)
	return bot


func _stops(what: String, bot: CaveRobot, x0: int, x1: int, y0: int, y1: int) -> void:
	var at := bot.here()
	check(not bot.beaten and at.x >= x0 and at.x <= x1 and at.y >= y0 and at.y <= y1,
		"%s: stops in (%d-%d, %d-%d) (beaten %s, at %s)\n%s" % [what, x0, x1, y0, y1, bot.beaten, at, "\n".join(bot.log.slice(maxi(0, bot.log.size() - 25)))])


func test_without_the_first_boulder_the_wall_holds() -> void:
	_stops("no first boulder", await _run([[31, 22, "."]]), 20, 34, 14, 22)


func test_rubble_as_rock_stops_in_the_deep_cellar() -> void:
	_stops("rubble made rock", await _run([["B", "#"]]), 2, 28, 4, 22)


func test_without_the_second_boulder_the_floor_holds() -> void:
	_stops("no second boulder", await _run([[12, 18, "."]]), 2, 34, 14, 22)


func test_thin_floor_as_rock_stops_there_too() -> void:
	_stops("thin floor made rock", await _run([["t", "#"]]), 2, 34, 14, 22)


## Without its planks both places are still passed: the roots are the sure way.
func test_the_roots_carry_you_where_the_planks_are_gone() -> void:
	var bot := await _run([["_", "."]])
	check(bot.beaten, "roots all the way\n%s" % "\n".join(bot.log.slice(maxi(0, bot.log.size() - 25))))
	check_eq(Game.hearts, 5, "no heart lost")


## Jump at every late frame, holding on: he never gets there.
func _never(what: String, from: Callable, d: float, there: Callable) -> void:
	for late in range(0, 10):
		Scenes.goto("cave", {"file": CELLARS, "foes": false})
		await physics_frames(3)
		var c: CaveV3 = Scenes.screen
		var h: HeroSide = c.hero
		h.set_meta("test", true)
		await from.call(c, h, late)
		h.ix = d
		h.iy = 0.0
		h.jump_pressed = true
		h.jump_held = true
		for i in 110:
			await physics_frames(1)
			if there.call(c, h):
				break
		check(not there.call(c, h), "%s, %d frames late (%s)" % [what, late, h.position / T])


## Off the edge at a run (col: the last square of floor), the jump `late` frames after the ground ends.
func _off(col: int, row: int, d: float) -> Callable:
	return func(c: CaveV3, h: HeroSide, late: int) -> void:
		h.position = c._cell_spot(Vector2i(col - int(d) * 3, row))
		await physics_frames(6)
		h.ix = d
		for i in 90:
			await physics_frames(1)
			if (h.position.x + d * 8.0 - (col * T + (T if d > 0 else 0.0))) * d > 0.0:
				break
		await physics_frames(late)


func _roots(col: float, row: int, d: float) -> Callable:
	return func(c: CaveV3, h: HeroSide, late: int) -> void:
		h.position = Vector2(col * T + 16.0, (row + late * 0.4) * T + 16.0)
		h.iy = -1.0
		await physics_frames(3)
		h.iy = 0.0
		h.ix = d
		await physics_frames(20)


func test_the_way_out_is_not_reached_from_the_way_in() -> void:
	var out := func(c: CaveV3, h: HeroSide) -> bool: return not is_instance_valid(h) or c.leaving or (h.position.x > 33.6 * T and h.position.y < 9.0 * T)
	await _never("over the stair from the lip", _off(24, 8, 1.0), 1.0, out)
	await _never("over the stair from the top of the roots", _off(26, 8, 1.0), 1.0, out)
	await _never("off the roots", _roots(26, 9, 1.0), 1.0, out)
	await _never("off the broken landing", _off(31, 13, 1.0), 1.0, out)


func test_the_high_floor_is_not_reached_without_the_stone() -> void:
	var up := func(c: CaveV3, h: HeroSide) -> bool: return h.position.x < 20.0 * T and h.position.y < 19.0 * T
	await _never("off the roots", _roots(25, 14, -1.0), -1.0, up)
	await _never("from the floor", _off(20, 22, -1.0), -1.0, up)
