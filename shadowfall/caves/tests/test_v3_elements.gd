extends TestCase
## The natural elements of `format: 3` caves, one test a rule (docs/teen/redesign/caves_v3.md section 3).

const T := 32.0
const HEAD := "format: 3\nkit: earth\n"


func _open(rows: String) -> HeroSide:
	Game.hearts = Game.max_hearts
	Scenes.goto("cave", {"text": HEAD + rows})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	return h


func _cave() -> CaveV3:
	return Scenes.screen


func _put(h: HeroSide, c: float, r: float) -> void:
	h.position = Vector2(c * T + 16, (r + 1) * T - h.size.y / 2.0 - 0.2)
	h.velocity = Vector2.ZERO
	h.fall_top = h.position.y


func _l(c: int, r: int) -> String:
	return _cave().letter(Vector2i(c, r))


func test_lantern_raised_after_20_frames_opens_pale_roots_in_30() -> void:
	var h := await _open("###########\n#....r....#\n#.S..r....#\n###########")
	_put(h, 3, 2)
	await physics_frames(100)
	check_eq(_l(5, 2), "r", "carried, the lantern opens nothing")
	h.tool_held = true
	await physics_frames(18)
	check(h.raised < 1.0, "not up yet")
	await physics_frames(36)
	check_eq(_l(5, 2) + _l(5, 1), "..", "held up, the whole curtain draws back")
	h.ix = 1.0
	await physics_frames(20)
	check(absf(h.velocity.x / T - 3.25) < 0.1, "half speed (%.2f)" % (h.velocity.x / T))
	h.jump_pressed = true
	h.attack_pressed = true
	await physics_frames(3)
	check(h.is_on_floor() and h.attack_t < 0, "no jump, no sword")
	h.ix = 0.0
	_put(h, 1, 2)
	h.tool_held = false
	await physics_frames(110)
	check_eq(_l(5, 2), ".", "dark for less than 120 frames: still open")
	await physics_frames(50)
	check_eq(_l(5, 2), "r", "then they are back")


func test_pale_roots_wait_while_you_stand_in_them() -> void:
	var h := await _open("###########\n#....r....#\n#.S..r....#\n###########")
	_put(h, 3, 2)
	h.tool_held = true
	await physics_frames(60)
	h.tool_held = false
	_put(h, 5, 2)
	await physics_frames(260)
	check_eq(_l(5, 2), ".", "never closed on you")


func test_rock_stops_the_light() -> void:
	var h := await _open("###########\n#...#r....#\n#.S.#r....#\n###########")
	_put(h, 3, 2)
	h.tool_held = true
	await physics_frames(90)
	check_eq(_l(5, 2), "r", "no clear line")


func test_niche_lights_saves_heals_and_opens_roots_for_good() -> void:
	var h := await _open("############\n#......r...#\n#.S.N..r...#\n############")
	Game.hearts = 1
	_put(h, 4, 2)
	await physics_frames(40)
	check_eq(Game.hearts, Game.max_hearts, "hearts full")
	check(_cave().checkpoint == _cave()._cell_spot(Vector2i(4, 2)), "you wake here")
	check_eq(_l(7, 2), ".", "3 squares away: open")
	_put(h, 1, 2)
	await physics_frames(240)
	check_eq(_l(7, 2), ".", "and it stays open")


func test_bracket_sags_54_frames_then_tips_and_comes_back() -> void:
	var h := await _open("##########\n#........#\n#S.......#\n##.--....#\n#........#\n#........#\n##########")
	_put(h, 3.5, 2)
	await physics_frames(40)
	check(h.is_on_floor() and _cave().cell_of(h.position).y == 2, "it holds a while")
	check(h.position.y > 3 * T - h.size.y / 2.0 + 2.0, "and sags under you")
	await physics_frames(30)
	check(_cave().cell_of(h.position).y > 2, "then tips you off (%s, load %.0f, gone %d, floor %s)" % [h.position / T, _cave().brackets[0].load_t, _cave().brackets[0].gone_t, h.is_on_floor()])
	check_eq(_l(3, 3), ".", "gone")
	await physics_frames(200)
	check_eq(_l(3, 3), "-", "back after 180 frames")


func test_shards_cost_a_heart_and_put_you_back() -> void:
	var h := await _open("########\n#......#\n#.S..^.#\n########")
	await physics_frames(5)
	h.ix = 1.0
	await physics_frames(45)
	h.ix = 0.0
	await physics_frames(12)
	check_eq(Game.hearts, Game.max_hearts - 1, "one heart")
	check(h.position.x < 5 * T, "back on safe ground")


func test_loose_stalactite_warns_falls_and_leaves_a_step() -> void:
	var h := await _open("##########\n#.....!..#\n#........#\n#........#\n#........#\n#.S......#\n##########")
	await physics_frames(60)
	check_eq(_cave().stones.size(), 1, "it hangs while you are not under it")
	_put(h, 6, 5)
	await physics_frames(38)
	check(not _cave().stones[0].falling, "40 frames of warning")
	_put(h, 3, 5)
	await physics_frames(60)
	check_eq(_l(6, 5), "q", "its stub stays")
	check_eq(Game.hearts, Game.max_hearts, "you walked away: no heart")
	_put(h, 6, 4)
	await physics_frames(10)
	check(h.is_on_floor() and _cave().cell_of(h.position).y == 4, "you can stand on it")


func test_loose_stalactite_hits_whoever_stays() -> void:
	var h := await _open("##########\n#.....!..#\n#........#\n#........#\n#........#\n#.S......#\n##########")
	_put(h, 6, 5)
	await physics_frames(110)
	check_eq(Game.hearts, Game.max_hearts - 1, "one heart")
	check(not _cave().cell_rect(Vector2i(6, 5)).grow(-2).intersects(h.rect()), "beside the stub, not in it")


func test_a_falling_stone_kills_a_zombie_and_wakes_its_neighbour() -> void:
	var h := await _open("############\n#...!..!...#\n#..........#\n#..........#\n#.S.z......#\n############")
	_cave().monsters.get_child(0).set_physics_process(false)
	_cave().stones[0].loose()
	_put(h, 1, 4)
	await physics_frames(90)
	check_eq(_cave().monsters.get_child_count(), 0, "3 damage: dead")
	await physics_frames(100)
	check_eq(_l(7, 4), "q", "the crash (5 squares) shook the next one loose")


func test_root_tangle_climbs_any_shape_at_5() -> void:
	var h := await _open("#........#\n#........#\n#..HHH...#\n#..HHH...#\n#....H...#\n#....H...#\n#.S..H...#\n##########")
	_put(h, 5, 6)
	h.iy = -1.0
	await physics_frames(10)
	var y := h.position.y
	await physics_frames(30)
	check(absf((y - h.position.y) / T - 2.5) < 0.1, "5 squares a second (%.2f in half of one)" % ((y - h.position.y) / T))
	h.iy = 0.0
	h.ix = -1.0
	await physics_frames(60)
	check(h.state == HeroSide.CLIMB and _cave().cell_of(h.position).x == 3, "sideways to the end of the roots and no further")
	h.ix = 0.0
	h.iy = -1.0
	await physics_frames(60)
	h.iy = 0.0
	await physics_frames(30)
	check(h.is_on_floor() and _cave().cell_of(h.position).y == 1, "stands on the top")


func test_hanging_root_swings_gives_and_can_be_climbed() -> void:
	var h := await _open("##########\n#...R....#\n#...R....#\n#...R....#\n#...R....#\n#...R....#\n#........#\n#........#\n#........#\n#.S......#\n##########")
	h.position = Vector2(4 * T + 16, 4.5 * T)
	await physics_frames(12)
	check(h.state == HeroSide.ROPE, "you catch it")
	var rope = h.rope
	check(absf(rope.give - 8.0) < 0.1, "it gives 8 px")
	var g: float = rope.grip
	h.iy = -1.0
	await physics_frames(20)
	check(rope.grip < g - 20.0, "UP moves your grip")
	h.iy = 0.0
	h.ix = 1.0
	await physics_frames(30)
	check(rope.angle > 0.05, "LEFT and RIGHT swing it")




func test_dam_two_blows_drains_the_pool_and_fills_the_bed() -> void:
	var h := await _open("################\n#.....dwww######\n#.S...dww*######\n######.#########\n######,#########\n######.#########\n######.#########\n######.#########\n################")
	await _strike(h)
	check_eq(_l(6, 2), "d", "one blow cracks it")
	await _strike(h)
	check_eq(_l(6, 2), "d", "30 frames of rumble")
	check(_cave().water.has(Vector2i(7, 1)), "the pool is still there")
	await physics_frames(32)
	check_eq(_l(6, 2) + _l(6, 1), "..", "it goes")
	await physics_frames(50)
	check(not _cave().water.has(Vector2i(7, 1)) and not _cave().water.has(Vector2i(7, 2)), "two rows drained")
	await physics_frames(60)
	check(_cave().water.has(Vector2i(6, 4)) and not _cave().water.has(Vector2i(6, 3)), "the bed filled to the mark")


func _strike(h: HeroSide) -> void:
	_put(h, 5, 2)
	h.facing = 1
	h.attack_pressed = true
	await physics_frames(20)


func test_log_floats_up_and_carries_you() -> void:
	var h := await _open("#..........#\n#.S........#\n#####,,,####\n#####...####\n#####...####\n#####LL.####\n############")
	var l = _cave().logs[0]
	check(absf(l.position.y - (6 * T - 20.0)) < 1.0, "it lies on the dry bed")
	_put(h, 5.5, 4)
	await physics_frames(20)
	check(h.is_on_floor(), "you can stand on it")
	for r in [5, 4, 3, 2]:
		for c in [5, 6, 7]:
			_cave().water[Vector2i(c, r)] = true
		await physics_frames(20)
	await physics_frames(30)
	check(absf(l.position.y - (2 * T - 8.0 + 6.0)) < 1.0, "its top 8 px over the water, 6 lower under you (%.1f)" % (l.position.y - 2 * T))
	check(h.is_on_floor() and h.position.y < 2 * T, "you rose with it")


func test_wading_is_slow_and_jumps_low() -> void:
	var h := await _open("#..................#\n#..................#\n#..................#\n#.S.wwwwwwwwwwwwwww#\n####################")
	_put(h, 5, 3)
	h.ix = 1.0
	await physics_frames(20)
	check(absf(h.velocity.x / T - 3.9) < 0.1, "0.6 of your run (%.2f)" % (h.velocity.x / T))
	h.ix = 0.0
	var y := h.position.y
	h.jump_pressed = true
	h.jump_held = true
	var top := y
	for i in 30:
		await physics_frames(1)
		top = minf(top, h.position.y)
	check(absf((y - top) / T - 2.02) < 0.12, "0.75 of your jump (%.2f)" % ((y - top) / T))


const POOL := "############\n#.S........#\n####wwwwwww#\n####wwwwwww#\n####wwwwwww#\n####wwwwwww#\n############"


func test_he_floats_at_the_top_for_ever() -> void:
	var h := await _open(POOL)
	_put(h, 6, 2)
	await physics_frames(900)                        # 15 seconds, hands off
	check(absf(h.position.y - (2 * T + HeroSide.FLOAT_DEEP)) < 4.0, "head and shoulders out (%.1f)" % (h.position.y - 2 * T))
	check(Game.hearts == Game.max_hearts and _cave().breath.air == V3Breath.DOTS, "no heart, no breath lost")
	check_eq(h.sprite.animation, "tread", "upright")
	h.ix = 1.0
	await physics_frames(20)
	check(absf(h.velocity.x / T - 3.0) < 0.1 and h.sprite.animation == "swim" and not h.diving, "he swims along the top")


func test_down_dives_and_five_dots_go_one_by_one() -> void:
	var h := await _open(POOL)
	await physics_frames(10)
	var safe := h.position
	var b: V3Breath = _cave().breath
	_put(h, 6, 2)
	await physics_frames(40)
	h.iy = 1.0
	await physics_frames(4)
	check(h.diving and h.sprite.animation == "dive", "he folds forward (%s)" % h.sprite.animation)
	await physics_frames(30)
	check(h.position.y > 4 * T and h.sprite.animation == "swim" and h.sprite.rotation > 0.4, "and goes down head first (%.2f)" % h.sprite.rotation)
	await physics_frames(V3Breath.DOT_FRAMES)
	check(b.row.visible and b.left(4) == 0.0 and b.left(3) > 0.0 and b.left(3) < 1.0 and b.left(2) == 1.0, "2 seconds a dot, the last first (%.2f)" % b.air)
	h.iy = 0.0
	await physics_frames(150)
	check(not h.diving and absf(h.position.y - (2 * T + HeroSide.FLOAT_DEEP)) < 6.0, "hands off he comes up")
	await physics_frames(60)
	check(b.air == V3Breath.DOTS and not b.row.visible and Game.hearts == Game.max_hearts, "and has his breath again")
	h.iy = 1.0
	await physics_frames(V3Breath.DOTS * V3Breath.DOT_FRAMES - 10)
	check_eq(Game.hearts, Game.max_hearts, "ten seconds")
	h.iy = 0.0
	await physics_frames(20)
	check_eq(Game.hearts, Game.max_hearts - 1, "then a heart")
	await physics_frames(20)
	check(h.position.distance_to(safe) < 40.0, "and he is back on the bank")


func test_no_air_under_a_roof_and_none_needed_with_tidebinder() -> void:
	var h := await _open("############\n#.S...######\n####wwwwwww#\n####wwwwwww#\n####wwwwwww#\n############")
	_put(h, 9, 2)
	await physics_frames(60)
	check(_cave().under(h) and _cave().breath.air < 5.0, "rock over the water: no breath there")
	Game.stones.append("tide")
	await physics_frames(60)
	check_eq(_cave().breath.air, float(V3Breath.DOTS), "Tidebinder: no breath needed")
	Game.stones.erase("tide")


func test_the_dim_and_the_lantern() -> void:
	var h := await _open("########\n#......#\n#......#\n#.S....#\n########")
	check_eq(_cave().light.darkness(), 0.30, "every new cave is dim")
	check_eq(_cave().light.lantern.radius, 150.0, "the lantern at your side")
	h.tool_held = true
	await physics_frames(24)
	check(absf(_cave().light.lantern.radius - 240.0) < 1.0, "held up")


func test_pack_and_lode_and_the_way_out() -> void:
	var h := await _open("replaces: caves/01_the_easy_moss_cave.txt\n############\n#..........#\n#..........#\n#.S..T.*..E#\n############")
	Game.gold = 0
	Game.flags.erase("cave_done:caves/01_the_easy_moss_cave.txt")
	h.ix = 1.0
	await physics_frames(60)
	check_eq(Game.gold, 10 + 25, "pack 10, lode 25")
	check(Game.flags.get("cave_done:caves/01_the_easy_moss_cave.txt", false), "the old cave counts as done")
	Game.flags.erase("cave_done:caves/01_the_easy_moss_cave.txt")
	var left := [false]
	_cave().left_cave.connect(func(_f): left[0] = true)
	await physics_frames(60)
	check(left[0], "E is the way out")


func test_a_chest_opens_once_for_good() -> void:
	const ROOM := "########\n#......#\n#......#\n#.S.C..#\n########"
	var h := await _open(ROOM)
	var c := _cave()
	var chest := Vector2i(4, 3)
	Game.flags.erase(c._chest_flag(chest))
	c.chests[chest] = false
	Game.gold = 0
	h.interact_pressed = true
	await physics_frames(2)
	check_eq(Game.gold, 0, "too far away")
	h.position.x = c.cell_rect(chest).get_center().x - 20.0
	await physics_frames(V3Hints.WAIT + 5)
	check(c.hints.now == "chest" and c.hints.label.visible, "beside it: what to press")
	check_eq(Game.gold, 0, "touching it takes nothing")
	h.interact_pressed = true
	await physics_frames(2)
	check_eq(Game.gold, 20, "opened: twice a map chest of the first land")
	h.interact_pressed = true
	await physics_frames(2)
	check_eq(Game.gold, 20, "once")
	check(c.hints.now != "chest", "and nothing more to press")
	await _open(ROOM)
	check(_cave().chests[chest], "still open when you come back")
	Game.flags.erase(_cave()._chest_flag(chest))


func test_the_new_cave_waits_for_its_flag() -> void:
	var a := {"file": "caves/01_the_easy_moss_cave.txt", "mine": Vector2i(3, 4)}
	Game.flags["caves_v3"] = false
	check_eq(CaveV3.swap(a), a, "off: the old cave")
	Game.flags.erase("caves_v3")                    # as the game ships: on in Emberhold and for the NEW_CAVES, off everywhere else
	check_eq(CaveV3.swap(a).file, "v3/01_the_taproot.txt", "on: the new one")
	check_eq(CaveV3.swap(a).mine, a.mine, "with the same arguments")
	for f in Array(Paths.level_files("caves")).slice(2) + Array(Paths.level_files("stone")).slice(1):
		check_eq(CaveV3.swap({"file": f}).file, {"caves/03_blue_lvl_1.txt": "v3/03_the_loomways.txt", "caves/05_green_lvl_1.txt": "v3/04_the_dripping_stair.txt"}.get(f, f), "another land's cave stays the old one")


func test_each_pack_has_its_own_words_and_a_chest_in_a_pool_is_wet() -> void:
	Game.hearts = Game.max_hearts
	Scenes.goto("cave", {"text": HEAD + "pack: one\npack 2: two\n\n##########\n#........#\n#........#\n#S.T..T..#\n####wCw###\n##########"})
	await physics_frames(5)
	var cave := _cave()
	check(cave.water.has(Vector2i(5, 4)), "the chest lies under water")
	check_eq(cave.packs, [Vector2i(3, 3), Vector2i(6, 3)] as Array[Vector2i], "packs in reading order")
	cave._take(Vector2i(6, 3), "T")
	check_eq(cave.look._label.text, "two", "the second pack, though it is taken first")
	cave._take(Vector2i(3, 3), "T")
	check_eq(cave.look._label.text, "one", "the first")


## Under The Taproot lies the village well: do the cave, and it holds water (either cave file sets the flag).
func test_the_taproot_fills_the_village_well() -> void:
	Game.reset()
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt", "foes": false})
	await physics_frames(3)
	check(not Game.flags.has(RealmProps.WELL_FILLS), "dry before")
	_cave()._take(_cave().level.find("*")[0], "*")
	check(Game.flags.get(RealmProps.WELL_FILLS, false), "the lode taken: the flag the well and the people look at")


# ---------------------------------------------------------------- The Taproot's two swings: no robot does these

## From a stand at (from): a run and a jump at the hanging root, swing with it, let go on the way out to `dir`.
## The squares he landed on after each try, until he lands on one of `on`.
func _swing(h: HeroSide, from: Vector2, dir: int, on: Array) -> Array:
	var landed := []
	for let_go in [0.45, 0.6, 0.75, 0.9]:
		_put(h, from.x, from.y)
		h.state = HeroSide.NORMAL
		await physics_frames(20)
		h.ix = signf(43.0 - from.x if from.x < 59.0 else 81.0 - from.x)
		await physics_frames(5)
		h.jump_pressed = true
		h.jump_held = true
		for i in 60:
			await physics_frames(1)
			if h.state == HeroSide.ROPE or (i > 10 and h.is_on_floor()):
				break
		h.jump_held = false
		if h.state != HeroSide.ROPE:
			landed.append("missed the root")
			continue
		for i in 600:
			h.ix = signf(h.rope.spin) if absf(h.rope.spin) > 0.05 else float(dir)
			await physics_frames(1)
			if h.rope.angle * dir > let_go and h.rope.spin * dir > 0.0:
				break
		h.ix = float(dir)
		h.jump_pressed = true
		h.jump_held = true
		for i in 90:
			await physics_frames(1)
			if h.is_on_floor():
				break
		h.jump_held = false
		h.ix = 0.0
		landed.append(_cave().cell_of(h.position))
		if landed[-1] in on:
			break
	return landed


func test_the_swing_to_the_first_pack() -> void:
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt", "foes": false})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	var landed := await _swing(h, Vector2(46, 6), -1, range(37, 41).map(func(x): return Vector2i(x, 7)))      # 40: his heels over the lip
	print("  the pack's swing: ", landed)
	check(landed[-1] is Vector2i and landed[-1].y == 7 and landed[-1].x < 41, "into the alcove: %s" % [landed])


## The rope asks to be climbed, so it leads somewhere: a hollow in the side of the shaft, a chest, and what guards it.
func test_the_well_rope_leads_up_to_a_chest() -> void:
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt", "foes": false})
	await physics_frames(20)
	var c := _cave()
	var h: HeroSide = c.hero
	h.set_meta("test", true)
	_put(h, 62, 13)
	h.facing = -1
	await _break_dam(h)
	_put(h, 79, 14)
	h.state = HeroSide.NORMAL
	await physics_frames(20)
	h.ix = 1.0
	await physics_frames(5)
	h.jump_pressed = true
	h.jump_held = true
	for i in 60:
		await physics_frames(1)
		if h.state == HeroSide.ROPE:
			break
	check_eq(h.state, HeroSide.ROPE, "on the rope")
	h.jump_held = false
	h.ix = 0.0
	h.iy = -1.0
	await physics_frames(330)
	h.iy = 0.0
	h.ix = 1.0
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(50)
	h.jump_held = false
	var at := c.cell_of(h.position)
	check(h.is_on_floor() and at.x >= 83 and at.y <= 3, "in the hollow over the well (%s)" % at)
	await physics_frames(60)
	Game.gold = 0
	h.ix = 0.0
	h.interact_pressed = true
	await physics_frames(2)
	check_eq(Game.gold, 20, "the chest at its back")
	check_eq(c.level.at(86, 1), "x", "a spider hangs before it")
	h.ix = -1.0
	for i in 150:
		await physics_frames(1)
		if h.state == HeroSide.ROPE:
			break
	h.ix = 0.0
	h.iy = 1.0
	await physics_frames(330)
	check(c.cell_of(h.position).y > 12, "and down the rope again (%s)" % c.cell_of(h.position))
	Game.flags.erase(c._chest_flag(Vector2i(89, 3)))


func test_the_swing_on_the_well_rope() -> void:
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt", "foes": false})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	h.jump_held = false
	_put(h, 62, 13)
	h.facing = -1
	await _break_dam(h)
	var logs: Array = _cave().logs
	print("  the logs: ", logs.map(func(l): return _cave().cell_of(l.position)))
	var landed := await _swing(h, Vector2(79, 14), 1, range(85, 93).map(func(x): return Vector2i(x, 15)))
	print("  the well rope's swing: ", landed)
	check(landed[-1] is Vector2i and landed[-1].y == 15 and landed[-1].x > 84, "onto the east shelf: %s" % [landed])


func _break_dam(h: HeroSide) -> void:
	for i in 3:
		h.attack_pressed = true
		await physics_frames(25)
	await physics_frames(400)
