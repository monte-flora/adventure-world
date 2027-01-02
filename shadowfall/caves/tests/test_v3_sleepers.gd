extends TestCase
## The sleepers (`Z`, v3_foe.gd): the dead who lie still in the Crumbling Vigil until light, a blow, a touch or a crash
## wakes them, and what each light in the cave's three lower acts reaches.

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const T := 32.0
const HALL := "format: 3\nkit: workings\n####################\n#..................#\n#..................#\n#..................#\n#.S...N..g...Z.....#\n####################"


func _hall() -> CaveV3:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"text": HALL})
	await physics_frames(10)
	Scenes.screen.hero.set_meta("test", true)
	return Scenes.screen


func _put(c: CaveV3, x: float) -> void:
	c.hero.position = Vector2(x * T, 5 * T - c.hero.size.y / 2.0 - 0.2)
	c.hero.velocity = Vector2.ZERO


func _foe(c: CaveV3) -> V3Foe:
	return c.monsters.get_child(0)


func test_it_sleeps_beside_the_lantern_you_carry() -> void:
	var c := await _hall()
	var f := _foe(c)
	_put(c, 12.2)
	var was := f.position.x
	await physics_frames(300)
	check(f.asleep and absf(f.position.x - was) < 0.5, "five seconds and it has not moved")
	check_eq(Game.hearts, 5, "and hurt nobody")
	check(f.rect().size.y < T and absf(f.rect().end.y - 5 * T) < 1.0, "it lies on the floor, low enough to jump")


func test_the_raised_lantern_wakes_it_and_it_needs_its_time() -> void:
	var c := await _hall()
	var f := _foe(c)
	_put(c, 11.0)
	c.hero.tool_held = true
	for i in 90:
		await physics_frames(1)
		if not f.asleep:
			break
	check(not f.asleep and f.down(), "awake, not yet up")
	c.hero.tool_held = false
	_put(c, 13.5)                                    # right on it
	await physics_frames(V3Foe.STAND - 6)
	check_eq(Game.hearts, 5, "it hurts nobody while it gets up")
	_put(c, 8.0)
	await physics_frames(10)
	check(not f.down() and f.rect().size.y > T, "then it stands")
	check_eq(f.sprite.rotation, 0.0, "upright")


func test_a_cap_a_niche_a_blow_a_touch_and_a_crash_wake_it() -> void:
	var c := await _hall()
	c.caps[0].left = 600
	await physics_frames(3)
	check(_foe(c).asleep, "a cap 4 squares off does not")
	c = await _hall()
	c.light_niche(Vector2i(6, 4))
	await physics_frames(3)
	check(_foe(c).asleep, "nor a niche 7 off")
	c = await _hall()
	_foe(c).position.x = 11.5 * T
	c.caps[0].left = 600
	await physics_frames(3)
	check(not _foe(c).asleep, "a cap 2 squares off does")
	c = await _hall()
	_foe(c).position.x = 10.0 * T
	c.light_niche(Vector2i(6, 4))
	await physics_frames(3)
	check(not _foe(c).asleep, "and a niche within 5")
	c = await _hall()
	var hp := _foe(c).hp
	_foe(c).hit(Vector2(11 * T, 4 * T))
	check(not _foe(c).asleep and _foe(c).hp == hp - 1, "a blow wakes it, and counts")
	c = await _hall()
	_put(c, 13.5)
	await physics_frames(3)
	check(not _foe(c).asleep and Game.hearts == 5, "so does stepping on it, and that costs nothing yet")
	c = await _hall()
	c.loud(Vector2(11 * T, 4 * T), 5.0)
	check(not _foe(c).asleep, "and a crash within 3.5")


func _reaches(c: CaveV3, at: Vector2, tiles: float, cell: Vector2i, over := true) -> bool:
	return c.lit_by(cell, [[at, tiles]]) or (over and c.lit_by(cell + Vector2i.UP, [[at, tiles]]))


## The table of the design, in the game: from where the lantern (4), a cap (3) or a niche (5) reaches whom.
func test_who_each_light_reaches_in_the_vigil() -> void:
	Scenes.goto("cave", {"file": VIGIL, "foes": false})
	await physics_frames(3)
	var c: CaveV3 = Scenes.screen
	for q in [["1, from before the first curtain", 106, 37, 101, 39, false], ["1, from the rim of its pit", 103, 37, 101, 39, true],
			["2, from the rim of the pit", 103, 37, 96, 37, false], ["3, from the furthest spot that opens the thicket", 90, 37, 89, 37, true],
			["4, from the mark", 36, 37, 41, 37, false], ["4, two squares short of it", 38, 37, 41, 37, true],
			["5, from before the thicket", 28, 37, 19, 37, false], ["5, from its far end", 22, 37, 19, 37, true],
			["8, from the ledge", 124, 19, 126, 19, true]]:
		check_eq(_reaches(c, c._cell_spot(Vector2i(q[1], q[2])), CaveV3.REACH_UP, Vector2i(q[3], q[4])), q[5], "lantern, sleeper " + q[0])
	for q in [["4", 33, 37, 41, 37, false], ["6", 97, 44, 96, 51, false], ["9", 123, 15, 122, 15, true]]:
		check_eq(_reaches(c, c.cell_rect(Vector2i(q[1], q[2])).get_center(), V3Light.Cap.REACH, Vector2i(q[3], q[4])), q[5], "cap, sleeper " + q[0])
	for n in c.niches:
		for z in c.level.find("Z"):
			check(not _reaches(c, c.cell_rect(n).get_center(), CaveV3.REACH_NICHE, z), "niche %s wakes nobody (%s)" % [n, z])
		for g in c.caps:
			check(not _reaches(c, c.cell_rect(n).get_center(), CaveV3.REACH_NICHE, g.cell, false), "niche %s keeps no cap lit (%s)" % [n, g.cell])
	for q in [["the mark in the low vault", 36, 37, 32, 34, false], ["its curtain", 33, 37, 32, 34, true], ["where he comes up", 126, 15, 122, 12, false], ["the last curtain", 123, 15, 122, 12, true]]:
		var eye := c._cell_spot(Vector2i(q[1], q[2]))
		var bat := c.cell_rect(Vector2i(q[3], q[4])).get_center()
		check_eq(eye.distance_to(bat) <= V3Light.Roost.NEAR * T and c.clear_line(eye, bat), q[5], "bats, from " + q[0])
	for q in [["bed 1", 29, 44, 32, 45], ["bed 2", 49, 44, 52, 45], ["bed 3", 95, 44, 98, 45], ["the dead bed, from the gallery", 65, 44, 76, 45], ["the dead bed, from the floor", 67, 51, 76, 45],
			["the first lid, from the floor", 120, 44, 120, 38], ["the second, from the top shelf", 118, 33, 118, 28], ["the last curtain", 125, 15, 121, 15]]:
		for r in c.roots:
			if Vector2i(q[3], q[4]) in r.cells:
				check(not r.cells.any(func(x): return _reaches(c, c._cell_spot(Vector2i(q[1], q[2])), CaveV3.REACH_UP, x, false)), "the lantern alone does not open " + q[0])
