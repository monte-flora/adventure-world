extends TestCase
## The Crumbling Vigil's three lower acts (the Sleepers' Row, the Wick Garden, the Watch Stair): from each niche he
## finishes, and what each beat is built on is needed: take it away and he never gets past it.

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const NICHES := [[33, 11], [54, 20], [58, 10], [93, 37], [63, 37], [18, 51], [56, 44], [70, 44], [93, 44], [98, 27], [99, 10]]      # in the order he comes to them


## The robot from one niche, those before it lit; `changes`: [x0, x1, y0, y1, letter].
func _from(at: Vector2i, changes := [], mantle := true, lit := true) -> CaveRobot:
	var rows := LevelFile.load_file(Paths.level(VIGIL)).rows
	for c in changes:
		for r in range(c[2], c[3] + 1):
			check(rows[r].substr(c[0], c[1] - c[0] + 1) != c[4].repeat(c[1] - c[0] + 1), "the change changes row %d" % r)
			rows[r] = rows[r].substr(0, c[0]) + c[4].repeat(c[1] - c[0] + 1) + rows[r].substr(c[1] + 1)
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"text": "format: 3\nkit: workings\ndark: yes\nstone: dawn\n" + "\n".join(rows), "foes": false})
	await physics_frames(2)
	var c: CaveV3 = Scenes.screen
	for n in NICHES:
		if Vector2i(n[0], n[1]) == at or not lit:
			break
		c.light_niche(Vector2i(n[0], n[1]))
	c.hero.position = c._cell_spot(at)
	if not mantle:
		c.hero.feel = c.hero.feel.duplicate()
		c.hero.feel["mantle"] = 0
	await physics_frames(10)
	return CaveRobot.new(c)


## `past`: where he would stand had he got through.
func _stops(what: String, at: Vector2i, changes: Array, past: Rect2i, mantle := true) -> void:
	var bot := await _from(at, changes, mantle)
	bot.patience = 900
	var got := [false]
	var watch := func() -> void:
		if is_instance_valid(bot.h) and past.has_point(Vector2i((bot.h.position / 32.0).floor())):
			got[0] = true
	get_tree().physics_frame.connect(watch)
	var ok := await bot.run(self)
	get_tree().physics_frame.disconnect(watch)
	check(not ok and not got[0], "%s: he does not get past (beaten %s, past %s)\n%s" % [what, ok, got[0], "\n".join(bot.log.slice(-30))])


func test_he_finishes_from_every_niche() -> void:
	for n in NICHES:
		var bot := await _from(Vector2i(n[0], n[1]))
		check(await bot.run(self), "from the niche %s\n%s" % [n, "\n".join(bot.log.slice(-30))])
		check_eq(Game.hearts, 5, "from %s: no heart lost" % [n])


## Every curtain, lid and drop works from its far side too: from the last niche back to the door he came in by, nothing
## lit, the Stone gone and the way out past it closed.
func test_the_whole_way_back() -> void:
	var bot := await _from(Vector2i(99, 10), [[109, 109, 9, 10, "#"], [105, 105, 10, 10, "."]], true, false)
	bot.v3.back = true
	check(await bot.run(self), "out by the first door\n%s" % "\n".join(bot.log.slice(-40)))
	check_eq(Game.hearts, 5, "no heart lost")


func test_the_row_needs_its_lantern_its_bridge_and_its_cap() -> void:
	var a := Vector2i(93, 37)
	await _stops("no hole in the gulf's floor", Vector2i(58, 10), [[95, 96, 28, 31, "#"]], Rect2i(0, 30, 110, 25))
	await _stops("the first curtain made rock", a, [[86, 87, 32, 37, "#"]], Rect2i(0, 30, 86, 25))
	await _stops("the thicket by the Mess made rock", a, [[66, 69, 32, 37, "#"]], Rect2i(0, 30, 66, 25))
	var b := Vector2i(63, 37)
	await _stops("no roots up to the high bunks", b, [[58, 59, 34, 37, "."]], Rect2i(0, 30, 58, 25))
	await _stops("the root bridge gone", b, [[50, 54, 34, 34, "."]], Rect2i(0, 30, 46, 25))
	await _stops("no cap in the low vault", b, [[33, 33, 37, 37, "."]], Rect2i(0, 30, 30, 25))
	await _stops("the last thicket made rock", b, [[22, 26, 32, 37, "#"]], Rect2i(0, 30, 22, 25))


func test_the_garden_needs_its_caps_and_its_mound() -> void:
	var c := Vector2i(18, 51)
	await _stops("bed 1: no cap", c, [[31, 31, 44, 44, "."]], Rect2i(34, 42, 60, 12))
	await _stops("bed 1: the crack made rock", c, [[30, 30, 44, 44, "#"]], Rect2i(34, 42, 60, 12))
	await _stops("bed 2: no cap", c, [[50, 50, 44, 44, "."]], Rect2i(53, 42, 50, 12))
	await _stops("the dead bed: no mound", Vector2i(56, 44), [[64, 65, 49, 51, "."]], Rect2i(68, 42, 40, 12))
	await _stops("bed 3: no cap", Vector2i(70, 44), [[87, 87, 44, 44, "."]], Rect2i(90, 42, 20, 12))


func test_the_stair_needs_its_roots_its_ledges_and_its_cap() -> void:
	var f := Vector2i(93, 44)
	await _stops("no roots from the well's foot", f, [[103, 104, 46, 51, "."], [103, 104, 45, 45, "#"]], Rect2i(98, 10, 12, 35))
	await _stops("the first lid made rock", f, [[102, 103, 38, 38, "#"]], Rect2i(98, 10, 12, 28))
	await _stops("no knob under the second", f, [[103, 105, 32, 32, "."]], Rect2i(98, 10, 12, 18))
	var g := Vector2i(98, 27)
	await _stops("no block under the third", g, [[106, 108, 20, 22, "."]], Rect2i(98, 10, 12, 6))
	await _stops("no cap in the last watch", g, [[105, 105, 15, 15, "."]], Rect2i(97, 10, 5, 6))
	await _stops("no pull-up", f, [], Rect2i(105, 38, 3, 4), false)
