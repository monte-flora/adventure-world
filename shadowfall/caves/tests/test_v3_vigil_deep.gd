extends TestCase
## The Crumbling Vigil under its first hall (the Sleepers' Row, the Wick Garden, the Sounding, the Wick Well, the Pale
## Stair): from each niche he comes to the next, and what each beat is built on is needed: take it away and he never
## gets past it. Gone with their rooms: the dead bed's mound, and the Watch Stair's roots, lid, knob and block.

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const NICHES := [[33, 11], [54, 20], [58, 10], [93, 37], [63, 37], [18, 51], [56, 44], [55, 77], [68, 111], [77, 44], [93, 44], [98, 39], [99, 10]]      # in the order he comes to them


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
func _stops(what: String, at: Vector2i, changes: Array, past: Rect2i, mantle := true, leaps := true) -> void:
	var bot := await _from(at, changes, mantle)
	bot.v3.leaps = leaps
	bot.patience = 900
	var got := [false]
	var watch := func() -> void:
		if is_instance_valid(bot.h) and past.has_point(Vector2i((bot.h.position / 32.0).floor())):
			got[0] = true
	get_tree().physics_frame.connect(watch)
	var ok := await bot.run(self)
	get_tree().physics_frame.disconnect(watch)
	check(not ok and not got[0], "%s: he does not get past (beaten %s, past %s)\n%s" % [what, ok, got[0], "\n".join(bot.log.slice(-30))])


## Back at a niche after a knockout he can always go on: to the next one, and from the last to the Stone and out.
func test_from_every_niche_he_comes_to_the_next() -> void:
	for i in NICHES.size():
		var bot := await _from(Vector2i(NICHES[i][0], NICHES[i][1]))
		var got := [i == NICHES.size() - 1]
		if not got[0]:
			var next := Vector2i(NICHES[i + 1][0], NICHES[i + 1][1])
			if i == 0:                                   # (the second is the false lamp's: he may pass it by)
				next = Vector2i(58, 10)
			var watch := func() -> void:
				if is_instance_valid(bot.h) and (bot.here() == next):
					got[0] = true
					bot._left = true                       # far enough
			get_tree().physics_frame.connect(watch)
			var out := await bot.run(self)
			got[0] = got[0] or out                       # (past the last lamp he may go straight out)
			get_tree().physics_frame.disconnect(watch)
		else:
			got[0] = await bot.run(self)
		check(got[0], "from the niche %s\n%s" % [NICHES[i], "\n".join(bot.log.slice(-30))])
		check_eq(Game.hearts, 5, "from %s: no heart lost" % [NICHES[i]])


## Every curtain, lid and drop of the kept cave works from its far side too: from the lamp over the Sounding back to the
## door he came in by, nothing lit, the Stone gone, the way out past it and the way down closed. The shafts: test_v3_vigil_maze.gd.
func test_the_way_back_from_the_garden() -> void:
	var bot := await _from(Vector2i(56, 44), [[109, 109, 9, 10, "#"], [105, 105, 10, 10, "."], [57, 58, 45, 45, "#"],
		[0, 0, 7, 7, "."], [0, 0, 8, 8, "E"]], true, false)       # (the first door, as a way out to the map)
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


func test_the_garden_needs_its_caps() -> void:
	var c := Vector2i(18, 51)
	await _stops("bed 1: no cap", c, [[31, 31, 44, 44, "."]], Rect2i(34, 42, 60, 12))
	await _stops("bed 1: the crack made rock", c, [[30, 30, 44, 44, "#"]], Rect2i(34, 42, 60, 12))
	await _stops("bed 2: no cap", c, [[50, 50, 44, 44, "."]], Rect2i(53, 42, 50, 12))
	await _stops("bed 3: no cap", Vector2i(77, 44), [[87, 87, 44, 44, "."]], Rect2i(90, 42, 20, 12))


func test_the_sounding_needs_its_long_jumps() -> void:
	await _stops("no long jumps", Vector2i(56, 44), [], Rect2i(54, 75, 28, 40), true, false)
	await _stops("the foot's door made rock", Vector2i(55, 77), [[67, 67, 109, 111, "#"]], Rect2i(68, 60, 14, 53))


func test_each_cell_of_the_well_needs_its_cap() -> void:
	var foot := Vector2i(68, 111)
	await _stops("cell 1: no cap", foot, [[72, 72, 101, 101, "."]], Rect2i(68, 50, 14, 49))
	await _stops("cell 2: no cap", foot, [[77, 77, 89, 89, "."]], Rect2i(68, 50, 14, 37))
	await _stops("cell 3: no caps", foot, [[77, 77, 77, 77, "."], [71, 71, 77, 77, "."]], Rect2i(68, 50, 14, 25))
	await _stops("cell 4: no cap", foot, [[72, 72, 65, 65, "."]], Rect2i(68, 50, 14, 13))
	await _stops("cell 4: no roots to cross by", foot, [[74, 75, 65, 70, "."]], Rect2i(68, 50, 14, 13))
	await _stops("cell 5: no cap", foot, [[72, 72, 53, 53, "."]], Rect2i(68, 40, 30, 12))


func test_the_stair_needs_its_pale_stones_and_lid() -> void:
	var f := Vector2i(93, 44)
	await _stops("no pale stone in lap 1", f, [[104, 105, 48, 48, "."]], Rect2i(98, 10, 12, 30))
	await _stops("nor in lap 3", f, [[107, 108, 28, 28, "."]], Rect2i(98, 10, 12, 12))
	await _stops("lid d made rock", f, [[107, 108, 16, 16, "#"]], Rect2i(97, 8, 12, 7))
	await _stops("no cap in the last watch", f, [[105, 105, 15, 15, "."]], Rect2i(97, 8, 5, 3))
