extends TestCase
## What light does in `format: 3` caves beyond opening roots, one test a rule: glow caps, sleeping bats, a floor of
## pale roots, the deep dark (docs/teen/redesign/caves_v3.md 3.1).

const T := 32.0
const HEAD := "format: 3\nkit: workings\n"


func _open(rows: String, head := "") -> HeroSide:
	Game.hearts = Game.max_hearts
	Scenes.goto("cave", {"text": HEAD + head + rows, "foes": false})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	return h


func _cave() -> CaveV3:
	return Scenes.screen


func _put(h: HeroSide, c: float, r: float) -> void:
	h.position = Vector2(c * T + 16, (r + 1) * T - h.rect().size.y / 2.0 - 0.2)
	h.velocity = Vector2.ZERO
	h.fall_top = h.position.y


func _l(c: int, r: int) -> String:
	return _cave().letter(Vector2i(c, r))


func _raise(h: HeroSide, n: int) -> void:
	h.tool_held = true
	await physics_frames(n)
	h.tool_held = false


# ---------------------------------------------------------------- glow caps

const CAP := "################\n#..............#\n#..........r...#\n#.S.....g..r...#\n################"


func test_a_cap_opens_roots_your_lantern_does_not_reach_for_ten_seconds() -> void:
	var h := await _open(CAP)
	_put(h, 6, 3)
	await physics_frames(60)
	check(not _cave().caps[0].burning(), "carried, the lantern lights nothing")
	await _raise(h, 24)
	check(_cave().caps[0].burning(), "held up, it lights the cap")
	await physics_frames(34)
	check(h.raised == 0.0, "the lantern is down again")
	check_eq(_l(11, 3) + _l(11, 2), "..", "and the cap has opened the roots, 5 squares from the hero")
	await physics_frames(500)
	check_eq(_l(11, 3), ".", "9 seconds on: still open")
	await physics_frames(330)
	check(not _cave().caps[0].burning(), "it has burnt down")
	check_eq(_l(11, 3), "r", "and the roots are back")


func test_the_lantern_alone_is_too_far_from_those_roots() -> void:
	var h := await _open(CAP.replace("g", "."))
	_put(h, 6, 3)
	await _raise(h, 90)
	check_eq(_l(11, 3), "r", "no cap, no way")


func test_a_cap_does_not_light_the_next_and_rock_stops_it() -> void:
	var h := await _open("################\n#..............#\n#.........#r...#\n#.S...g..g#r...#\n################")
	_put(h, 3, 3)
	await _raise(h, 60)
	check(_cave().caps[0].burning() and not _cave().caps[1].burning(), "the first only")
	_put(h, 8, 3)
	await _raise(h, 60)
	check(_cave().caps[1].burning(), "now the second")
	check_eq(_l(11, 3), "r", "but there is rock between it and the roots")


func test_a_lit_niche_keeps_a_cap_alight() -> void:
	var h := await _open("################\n#..............#\n#..............#\n#.S.N..g..r....#\n################")
	_put(h, 4, 3)
	await physics_frames(60)
	_put(h, 1, 3)
	await physics_frames(900)
	check(_cave().caps[0].burning() and _l(10, 3) == ".", "for good")


# ---------------------------------------------------------------- bats

const BATS := "################\n#......b.......#\n#..............#\n#..............#\n#.S............#\n################"


func test_bats_sleep_until_the_lantern_goes_up_then_shove_you_four_squares() -> void:
	var h := await _open(BATS)
	var b: V3Light.Roost = _cave().roosts[0]
	_put(h, 7, 4)
	h.facing = 1
	await physics_frames(120)
	check_eq(b.state, V3Light.Roost.ASLEEP, "you may walk under them")
	h.tool_held = true
	await physics_frames(24)
	check_eq(b.state, V3Light.Roost.STIR, "they stir")
	await physics_frames(30)
	check(b.state == V3Light.Roost.STIR and absf(h.position.x / T - 7.5) < 0.1, "40 frames of warning")
	await physics_frames(60)
	h.tool_held = false
	check(absf(h.position.x / T - 3.5) < 0.4, "thrown back the way he came, 4 squares (%.2f)" % (h.position.x / T))
	check_eq(Game.hearts, Game.max_hearts, "it costs no heart")
	await physics_frames(60)
	check_eq(b.state, V3Light.Roost.GONE, "they are off")
	await physics_frames(500)
	check_eq(b.state, V3Light.Roost.ASLEEP, "and come home")


func test_bats_do_not_see_a_lantern_far_off_or_behind_rock() -> void:
	var h := await _open(BATS)
	_put(h, 2, 4)
	await _raise(h, 80)
	check_eq(_cave().roosts[0].state, V3Light.Roost.ASLEEP, "5 squares off")
	h = await _open("################\n#......b.......#\n#.....###......#\n#..............#\n#.S............#\n################")
	_put(h, 7, 4)
	await _raise(h, 80)
	check_eq(_cave().roosts[0].state, V3Light.Roost.ASLEEP, "rock between")


func test_a_crash_wakes_bats_too() -> void:
	await _open(BATS)
	_cave().loud(Vector2(10.0, 3.0) * T, 5.0)
	check_eq(_cave().roosts[0].state, V3Light.Roost.STIR, "3 squares off they hear it")
	await _open(BATS)
	_cave().loud(Vector2(13.5, 4.5) * T, 9.0)
	check_eq(_cave().roosts[0].state, V3Light.Roost.ASLEEP, "7 squares off they don't")


func test_a_wall_stops_the_shove() -> void:
	var h := await _open("################\n#......b.......#\n#..............#\n#.....#........#\n#.S...#........#\n################")
	_put(h, 7, 4)
	h.facing = 1
	await _raise(h, 120)
	check(h.position.x > 7 * T and _cave().cell_of(h.position).x == 7, "against the rock, not in it (%s)" % (h.position / T))


# ---------------------------------------------------------------- a floor of pale roots

const BRIDGE := "################\n#..............#\n#..............#\n#..............#\n#.S.........N..#\n#####rrrr#######\n#####^^^^#######\n################"


func test_a_root_floor_carries_you_and_the_far_niche_takes_it_away() -> void:
	var h := await _open(BRIDGE)
	_put(h, 3, 4)
	h.ix = 1.0
	await physics_frames(95)
	h.ix = 0.0
	check(h.position.x > 11.5 * T, "over it (%.1f)" % (h.position.x / T))
	await physics_frames(60)
	check_eq(_l(5, 5) + _l(8, 5), "..", "its light takes the bridge")
	check_eq(Game.hearts, Game.max_hearts, "no harm done")


func test_the_lantern_held_up_on_a_root_floor_drops_you() -> void:
	var h := await _open(BRIDGE)
	h.ix = 1.0
	await physics_frames(20)
	h.ix = 0.0
	_put(h, 7, 4)
	await _raise(h, 90)
	check_eq(Game.hearts, Game.max_hearts - 1, "one heart")
	check(h.position.x < 5 * T, "and back on the bank (%s)" % (h.position / T))
	await physics_frames(240)
	check_eq(_l(7, 5), "r", "in the dark it grows back")


# ---------------------------------------------------------------- the dark, the ore, and every kind drawn

func test_a_dark_cave_is_darker() -> void:
	await _open(CAP)
	var dim := _cave().light.darkness()
	await _open(CAP, "dark: yes\n")
	check(_cave().light.darkness() > dim + 0.2, "%.2f against %.2f" % [_cave().light.darkness(), dim])


func test_two_pieces_of_sun_ore_are_two_for_good() -> void:
	const ROWS := "##########\n#........#\n#........#\n#.S..s..s#\n##########"
	var h := await _open(ROWS)
	_put(h, 4, 3)
	h.ix = 1.0
	await physics_frames(20)
	h.ix = 0.0
	check_eq(Vitals.count("sun_ore"), 1, "one")
	await _open(ROWS)
	check_eq(_l(5, 3) + _l(8, 3), ".s", "the first is gone, the second waits")
