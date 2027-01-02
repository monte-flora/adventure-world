extends TestCase
## The Weepingwold's things, one test a rule, on tiny levels: a web line and its load, a veil, a fall of rock (`falls:`),
## and the robot's three moves for them (v3_webs.gd, robot/v3_webs_moves.gd).

const T := 32.0
const HEAD := "format: 3\nkit: root\n"
const HUNG := "############\n#....Y.....#\n#....Y.....#\n#...LLLL...#\n#..........#\n#..........#\n#.S........#\n############"
const SHAFT := "############\n###..Y..####\n#S...Y..####\n####LLLL####\n####....####\n####....####\n####....####\n####....####\n############"


func _open(rows: String, more := {}) -> HeroSide:
	Game.hearts = Game.max_hearts
	var args := {"text": HEAD + rows}
	args.merge(more)
	Scenes.goto("cave", args)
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


func _line() -> Dictionary:
	return _cave().webs.lines[0]


func _swing(h: HeroSide, side := 1) -> void:
	h.facing = side
	h.attack_pressed = true
	await physics_frames(20)


func test_a_y_over_a_load_is_a_line_and_any_other_is_a_knot() -> void:
	await _open("############\n#....Y..Y..#\n#....Y..Y..#\n#...LLL....#\n#..........#\n#.S........#\n############")
	check_eq(_cave().webs.lines.size(), 1, "one line")
	check_eq(_cave().knots.size(), 1, "one knot")
	check(not _cave().solid(_l(5, 2)) and _cave().solid(_l(8, 2)), "the line is air, the knot is rock to him")


func test_a_dash_does_not_cut_it_the_sword_does() -> void:
	var h := await _open(HUNG, {})
	Game.stones.append("dawn")
	_put(h, 3.6, 2)                                  # on the hung load
	await physics_frames(10)
	check(h.is_on_floor() and absf(h.position.y + h.size.y / 2.0 - 3 * T) < 2.0, "hung it is a ledge")
	h.facing = 1
	h.dash_pressed = true
	var dashed := false
	for i in 30:
		await physics_frames(1)
		dashed = dashed or h.state == HeroSide.DASH
	check(dashed and h.position.x > 6 * T, "a dash through the thread (%.1f)" % (h.position.x / T))
	check(_line().cut == 0 and _l(5, 2) == "y", "and it holds")
	_put(h, 6, 2)
	await physics_frames(4)
	await _swing(h, -1)
	check(_line().cut > 0, "one stroke cuts it")
	check_eq(_l(5, 1) + _l(5, 2), "..", "the thread is gone")
	Game.stones.erase("dawn")


func test_the_load_waits_falls_rests_and_holds_him() -> void:
	var h := await _open(HUNG)
	var load: V3Webs.Load = _line().load
	_cave().webs.cut(Vector2i(5, 2))
	await physics_frames(V3Webs.SNAP - 3)
	check_eq(load.position.y, 3 * T, "the thread snaps first")
	await physics_frames(60)
	check(not load.falling and absf(load.position.y - 6 * T) < 0.1, "it lies on the floor, a square thick (%.2f)" % (load.position.y / T))
	_put(h, 5, 4)
	await physics_frames(30)
	check(load.holds(h), "and holds him")
	h.ix = 1.0
	await physics_frames(40)
	check(h.position.x > 8 * T, "he walks over it and off")
	_cave().rewind()
	await physics_frames(20)
	check(absf(load.position.y - 6 * T) < 0.1 and _l(5, 2) == "." and not load.hung, "after a death it is still down")


func test_he_rides_it_down() -> void:
	for at in [3.3, 3.7, 5.0, 7.3]:                  # half over each end too: the shaft's sides are rock
		var h := await _open(SHAFT)
		_put(h, at, 2)
		await physics_frames(6)
		_cave().webs.cut(Vector2i(5, 2))
		var braced := false
		for i in 80:
			await physics_frames(1)
			braced = braced or (h.riding and h.sprite.animation == "land")
		check(braced == (at != 3.3) and not h.riding, "from %.1f: knees bent on the way, not after" % at)
		var load: V3Webs.Load = _line().load
		if at == 3.3:                                  # mostly on the rock beside it: it goes without him
			check(h.is_on_floor() and h.position.y < 3 * T, "he stays up (%s)" % (h.position / T))
			continue
		check(absf(load.position.y - 7 * T) < 0.1 and load.holds(h), "from %.1f: down with it (%s, load %.2f)" % [at, h.position / T, load.position.y / T])
		check_eq(Game.hearts, Game.max_hearts, "no heart lost")
		var x := h.position.x
		h.ix = 1.0 if x < 6 * T else -1.0
		await physics_frames(20)
		check(absf(h.position.x - x) > 20.0, "and he can walk (%.1f)" % (h.position.x - x))


func test_a_death_on_the_way_down_lets_him_go() -> void:
	var h := await _open(SHAFT)
	_put(h, 5, 2)
	await physics_frames(6)
	_cave().webs.cut(Vector2i(5, 2))
	await physics_frames(20)
	_cave().rewind()
	await physics_frames(60)
	check(_cave().cell_of(h.position).y == 2, "he wakes at the start and stays there (%s)" % (h.position / T))
	check(absf(_line().load.position.y - 7 * T) < 0.1, "the load is down")


func test_it_never_hurts_or_holds_him_under_it() -> void:
	for at in [4.0, 5.5, 7.0]:
		for way in [-1.0, 1.0]:
			var h := await _open(HUNG)
			_put(h, at, 6)
			await physics_frames(4)
			_cave().webs.cut(Vector2i(5, 2))
			await physics_frames(70)
			check_eq(Game.hearts, Game.max_hearts, "no heart lost")
			h.ix = way
			await physics_frames(70)
			check(h.position.x < 3 * T if way < 0.0 else h.position.x > 9 * T, "from %.1f he walks out %d (%.1f)" % [at, way, h.position.x / T])
	var h := await _open(HUNG)
	_put(h, 5.5, 6)
	_cave().webs.cut(Vector2i(5, 2))
	await physics_frames(70)
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(60)
	check(_line().load.holds(h), "or jumps up through it, onto it")


func test_a_foe_under_it_is_hurt() -> void:
	var h := await _open("##############\n#....Y.......#\n#....Y.......#\n#...LLLL.....#\n#............#\n#............#\n#S....z......#\n##############")
	var foe: CaveMonster = _cave().monsters.get_child(0)
	foe.position.x = 6 * T
	foe.hp = 9
	_cave().webs.cut(Vector2i(5, 2))
	for i in 60:
		foe.position.x = 6 * T
		await physics_frames(1)
	check_eq(foe.hp, 9 - V3Webs.CRUSH, "three, once")
	check(h != null and _line().load.position.y == 6 * T, "and the load lies there")


func test_it_breaks_rotten_laths_and_floats_on_water() -> void:
	await _open("############\n#....Y.....#\n#...LLL....#\n#..........#\n#...___....#\n#..........#\n#S.........#\n############")
	_cave().webs.cut(Vector2i(5, 1))
	await physics_frames(70)
	check_eq(_l(4, 4) + _l(5, 4) + _l(6, 4), "...", "through the laths")
	check(absf(_line().load.position.y - 6 * T) < 0.1, "to the floor")
	await _open("############\n#....Y.....#\n#...LLL....#\n#..........#\n#S.........#\n####www#####\n####www#####\n####www#####\n############")
	_cave().webs.cut(Vector2i(5, 1))
	await physics_frames(90)
	var load: V3Webs.Load = _line().load
	check(load.afloat() and absf(load.position.y - (5 * T - V3Props.Log.FLOAT)) < 8.0, "on water it floats (%.2f)" % (load.position.y / T))


func test_a_veil_parts_closes_and_tears() -> void:
	var h := await _open("############\n#....FF....#\n#....FF....#\n#.S..FF....#\n############")
	Game.stones.append("dawn")
	var v: Dictionary = _cave().webs.veils[0]
	check_eq(v.alpha, V3Webs.THICK, "shut")
	_put(h, 5, 3)
	await physics_frames(V3Webs.PART + 2)
	check(absf(v.alpha - V3Webs.THIN) < 0.01, "it parts round him")
	_put(h, 9, 3)
	await physics_frames(V3Webs.CLOSE - 10)
	check(absf(v.alpha - V3Webs.THIN) < 0.01, "stays a while")
	await physics_frames(V3Webs.PART + 15)
	check(absf(v.alpha - V3Webs.THICK) < 0.01, "and closes (%.2f)" % v.alpha)
	h.tool_held = true
	_put(h, 8, 3)
	await physics_frames(50)
	check(absf(v.alpha - V3Webs.LIT) < 0.01, "a lantern held up shows through (%.2f)" % v.alpha)
	h.tool_held = false
	await physics_frames(30)
	_put(h, 8, 3)
	h.facing = -1
	h.dash_pressed = true
	await physics_frames(40)
	check(v.torn, "a dash tears it")
	_put(h, 9, 3)
	await physics_frames(V3Webs.CLOSE + 40)
	check(absf(v.alpha - V3Webs.THIN) < 0.01, "for good (%.2f)" % v.alpha)
	Game.stones.erase("dawn")


const FALL := "falls: 5,1 6,3\n############\n#..........#\n#..........#\n#.S......dw#\n############"

func test_rock_never_falls_on_him() -> void:
	var h := await _open(FALL)
	_put(h, 5.5, 3)
	_cave().webs.dam_broke()
	await physics_frames(120)
	check_eq(_l(5, 3) + _l(6, 1), "..", "it waits while he is there")
	check_eq(Game.hearts, Game.max_hearts, "no heart lost")
	h.ix = -1.0
	await physics_frames(40)
	h.ix = 0.0
	check_eq(_l(5, 1) + _l(6, 3), "##", "he is out: it comes down")
	check(h.position.x < 5 * T and h.is_on_floor(), "beside him, not on him (%.1f)" % (h.position.x / T))


func test_a_broken_dam_brings_it_down() -> void:
	var h := await _open(FALL)
	_put(h, 8, 3)
	for i in 2:
		await _swing(h)
	await physics_frames(60)
	check_eq(_l(9, 3) + _l(5, 3), ".#", "the dam is gone and the way is shut")


func test_words_are_said_once() -> void:
	var h := await _open("at 8,3: Hold fast\n############\n#..........#\n#..........#\n#.S........#\n############")
	check(not _cave().look._label.visible, "not yet")
	_put(h, 8, 3)
	await physics_frames(4)
	check_eq(_cave().look._label.text, "Hold fast", "said")
	check_eq(_cave().webs.said.size(), 1, "once")


func test_the_dash_button_is_shown_once_where_it_is_first_needed() -> void:
	Game.flags.erase("learned:dash")
	var h := await _open("power: 8,3\n############\n#..........#\n#..........#\n#.S........#\n############")
	_put(h, 8, 3)
	await physics_frames(40)
	check_eq(_cave().hints.now, "", "without the power: nothing")
	Game.stones.append("dawn")
	await physics_frames(40)
	check_eq(_cave().hints.now, "dash", "with it: the button")
	_put(h, 2, 3)
	await physics_frames(V3Hints.SHOWN + 10)
	check(V3Hints.learned("dash") and _cave().hints.now == "", "and never again")
	Game.stones.erase("dawn")
	Game.flags.erase("learned:dash")


# ---------------------------------------------------------------- the robot

const GAP := "####################\n#..................#\n#..................#\n#..................#\n#.S..........*....E#\n######......########\n######......########\n######......########\n######......########\n######......########\n######^^^^^^########\n####################"
const LATHS := "####################\n#..................#\n#..................#\n#..................#\n#.S..........*....E#\n#######___##########\n#######...##########\n#######...##########\n#######...##########\n#######...##########\n#######^^^##########\n####################"
const BRIDGE := "###########################\n#...Y.............#########\n#.S.Y.............#########\n#...LLLLLLLLLLLLLL#########\n####......................#\n####......................#\n####..................*..E#\n######..........###########\n######..........###########\n######..........###########\n######..........###########\n######..........###########\n######^^^^^^^^^^###########\n###########################"


func _play(rows: String, dash := true) -> Array:
	Game.stones.erase("dawn")
	if dash:
		Game.stones.append("dawn")
	await _open("needs: dash\n" + rows, {"foes": false})
	var bot := CaveRobot.new(Scenes.screen)
	bot.patience = mini(bot.patience, 900)
	var ok: bool = await bot.run(self)
	Game.stones.erase("dawn")
	return [ok, "\n".join(bot.log)]


func test_the_robot_leaps_a_gap_of_six() -> void:
	var r := await _play(GAP)
	check(r[0] and "dash_leap" in r[1], "over, with a dash\n" + r[1])
	check_eq(Game.hearts, Game.max_hearts, "no heart lost")
	r = await _play(GAP, false)
	check(not r[0], "without the dash it stops there")


func test_the_robot_skims_three_laths() -> void:
	var r := await _play(LATHS)
	check(r[0] and "skim" in r[1], "over in one dash\n" + r[1])


func test_a_skim_leaves_the_laths_and_a_walk_does_not() -> void:
	for dash in [true, false]:
		if dash:
			Game.stones.append("dawn")
		var h := await _open(LATHS.replace("*", "."), {"foes": false})
		var bot := CaveRobot.new(Scenes.screen)
		bot._tc = self
		_put(h, 6, 4)
		await physics_frames(4)
		if dash:
			await bot.v3.did("skim", Vector2i(10, 4))
		else:
			h.ix = 1.0
			await physics_frames(60)
			h.ix = 0.0
		check_eq(_cave().cell_of(h.position).y, 4, "he is over (dash %s, %s)" % [dash, h.position / T])
		await physics_frames(60)
		check_eq(_l(7, 5) + _l(8, 5) + _l(9, 5), "___" if dash else "...", "the laths (dash %s)" % dash)
		Game.stones.erase("dawn")


func test_the_robot_cuts_a_line_for_a_bridge() -> void:
	var r := await _play(BRIDGE)
	check(r[0] and "cut the line" in r[1], "over the fallen load\n" + r[1])
	check_eq(Game.hearts, Game.max_hearts, "no heart lost")
	r = await _play(BRIDGE.replace("Y", ".").replace("L", "."))
	check(not r[0], "with no load there is no way over")
