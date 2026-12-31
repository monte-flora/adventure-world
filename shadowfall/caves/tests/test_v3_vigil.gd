extends TestCase
## The Crumbling Vigil: what it is built on is needed (take it away and the robot stops at that beat), the way back
## west holds without the Stone, and its bats and caps do what the cave needs of them. That the robot beats it five
## times is in test_v3_robot.gd.

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const T := 32.0


func _open(changes := []) -> CaveV3:
	var lf := LevelFile.load_file(Paths.level(VIGIL))
	var rows := lf.rows
	for c in changes:                                # [col, row, letters]
		rows[c[1]] = rows[c[1]].substr(0, c[0]) + c[2] + rows[c[1]].substr(c[0] + c[2].length())
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"text": "format: 3\nkit: workings\ndark: yes\nstone: dawn\n" + "\n".join(rows), "foes": false})
	await physics_frames(2)
	return Scenes.screen


var _far := 0                                     # the furthest column the robot stood in


func _run(changes: Array) -> CaveRobot:
	var bot := CaveRobot.new(await _open(changes))
	_far = 0
	var watch := func() -> void:
		if is_instance_valid(bot.h):
			_far = maxi(_far, int(bot.h.position.x / T))
	get_tree().physics_frame.connect(watch)
	bot.beaten = await bot.run(self)
	get_tree().physics_frame.disconnect(watch)
	return bot


## It never gets past that beat (it may walk back to look for another way, or see from the last niche that there is none).
func _stops(what: String, changes: Array, x0: int, x1: int) -> void:
	var bot := await _run(changes)
	check(not bot.beaten and _far >= x0 and _far <= x1, "%s: gets to columns %d-%d and no further (beaten %s, got to %d)\n%s"
		% [what, x0, x1, bot.beaten, _far, "\n".join(bot.log.slice(maxi(0, bot.log.size() - 90)))])


func _column(cols: String, x: int, y0: int, y1: int) -> Array:
	return range(y0, y1 + 1).map(func(y): return [x, y, cols])


func test_the_first_roots_hold() -> void:
	await _stops("first door made rock", _column("##", 9, 5, 8), 0, 8)


func test_without_the_bridge_the_near_side_holds() -> void:
	await _stops("no bridge, no brackets", [[46, 21, "......."], [47, 19, "....."]], 33, 45)


func test_without_the_roots_from_the_roof_the_true_lamp_is_out_of_reach() -> void:
	await _stops("no roots", _column("..", 54, 4, 14), 53, 58)


func test_the_true_lamps_door_is_the_way_on() -> void:
	await _stops("door made rock", _column("##", 59, 6, 10), 53, 58)


## No cap: a lantern that opens the last curtain wakes the bats.
func test_the_last_curtain_needs_its_cap() -> void:
	await _stops("no cap on the pier", [[77, 10, "."]], 58, 78)


## The whole way back to the door you came in by, with the Stone in hand and the way out past it closed.
func test_there_is_a_way_back_west() -> void:
	var bot := await _run([[109, 10, "#"], [109, 9, "#"]])
	check(bot.beaten, "out by the first door\n%s" % "\n".join(bot.log.slice(maxi(0, bot.log.size() - 90))))
	check_eq(Game.hearts, 5, "no heart lost")


func _at(c: CaveV3, x: float, y: int, facing := 1) -> HeroSide:
	var h := c.hero
	h.set_meta("test", true)
	h.position = Vector2(x * T, (y + 1) * T - h.rect().size.y / 2.0 - 0.2)
	h.velocity = Vector2.ZERO
	h.fall_top = h.position.y
	h.facing = facing
	return h


func _hold_up(h: HeroSide, n: int) -> void:
	h.tool_held = true
	await physics_frames(n)
	h.tool_held = false


func test_the_exam() -> void:
	var c := await _open()
	var h := _at(c, 74.6, 10)
	await _hold_up(h, 40)
	await physics_frames(50)
	check_eq(c.letter(Vector2i(79, 10)), ".", "from the edge of the pier the cap opens the curtain")
	check(c.roosts.all(func(b): return b.state == V3Light.Roost.ASLEEP), "and the bats sleep on")
	c = await _open()
	h = _at(c, 75.6, 10)
	for i in 10:
		c.smash(Vector2i(64 + i, 11), 9.0)              # the planks are behind him
	await _hold_up(h, 80)
	await physics_frames(100)
	check(h.position.y > 20 * T and Game.hearts == 5, "under them they throw him off the pier (%s)" % (h.position / T))


func test_bats_over_the_piers_and_the_false_lamp() -> void:
	var c := await _open()
	var h := _at(c, 25.6, 11)
	await _hold_up(h, 90)
	await physics_frames(90)
	check(c.cell_of(h.position).y >= 13 or h.position.x < 22 * T, "off the middle pier (%s)" % (h.position / T))
	c = await _open()
	h = _at(c, 57.5, 16)
	await _hold_up(h, 90)
	await physics_frames(60)
	check(h.position.y > 18 * T and Game.hearts == 5, "off the shelf of the false lamp, unhurt (%s)" % (h.position / T))


func test_the_true_lamp_speaks() -> void:
	var c := await _open()
	c.level.settings["says 3"] = "words"
	c.light_niche(Vector2i(58, 10))
	check_eq(c.look._label.text, "words", "its line")
	await physics_frames(60)
	check_eq(c.letter(Vector2i(59, 10)) + c.letter(Vector2i(60, 6)), "..", "and its light opens the door")


## A pit right behind roots: he comes back on open ground, never inside them.
func test_no_safe_spot_where_roots_grow() -> void:
	var c := await _open()
	var h := _at(c, 19.5, 11)
	await _hold_up(h, 90)
	check_eq(c.letter(Vector2i(17, 11)), ".", "they are open")
	h.position.x = 17.6 * T
	await physics_frames(8)
	check(h.is_on_floor() and not c.is_safe_ground(h), "not between the roots")


func test_the_far_niche_takes_the_bridge() -> void:
	var c := await _open()
	c.light_niche(Vector2i(54, 20))
	await physics_frames(90)
	check_eq(c.letter(Vector2i(46, 21)) + c.letter(Vector2i(52, 21)), "..", "its light takes the bridge")
