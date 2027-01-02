extends TestCase
## What gives under weight in `format: 3` caves, one test a rule: rotten spans, thin floors, rubble, boulders, sun ore,
## and "Back to the last niche" (docs/teen/redesign/caves_v3.md 3.2 and 8.5).

const T := 32.0
const HEAD := "format: 3\nkit: earth\n"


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


func _row(h: HeroSide) -> int:
	return _cave().cell_of(Vector2(h.position.x, h.rect().end.y - 4.0)).y


func _push(h: HeroSide, d: float, n: int) -> void:
	h.ix = d
	await physics_frames(n)
	h.ix = 0.0


# ---------------------------------------------------------------- rotten spans

const SPAN := "############\n#..........#\n#..........#\n#.S........#\n###_____####\n###.....####\n###.....####\n############"


func test_a_span_carries_whoever_keeps_moving() -> void:
	var h := await _open(SPAN)
	_put(h, 1, 3)
	await _push(h, 1.0, 85)
	check(h.position.x > 8 * T and _row(h) == 3, "over it (%s)" % (h.position / T))
	await physics_frames(50)
	check_eq(_l(3, 4) + _l(7, 4), "..", "and every plank he stepped on is gone")
	await physics_frames(200)
	check_eq(_l(5, 4), ".", "for the visit")


func test_a_plank_creaks_40_frames_then_drops_you() -> void:
	var h := await _open(SPAN)
	_put(h, 5, 3)
	await physics_frames(36)
	check(_row(h) == 3 and h.is_on_floor(), "it holds a while")
	check(_cave().planks.any(func(p): return p.creak > 20), "and creaks")
	await physics_frames(40)
	check_eq(_row(h), 6, "then you are in the pit")
	check_eq(Game.hearts, Game.max_hearts, "unhurt")


# ---------------------------------------------------------------- thin floors, rubble, sun ore

func test_thin_floor_holds_the_hero_but_not_a_boulder() -> void:
	var h := await _open("##########\n#........#\n#........#\n#.S......#\n#....O...#\n####.#####\n####.#####\n####.#####\n###ttt####\n###...####\n###...####\n###...####\n##########")
	_put(h, 4, 7)
	await physics_frames(60)
	check_eq(_l(3, 8) + _l(4, 8) + _l(5, 8), "ttt", "he can stand on it")
	_put(h, 6, 4)
	await _push(h, -1.0, 45)
	await physics_frames(90)
	check_eq(_l(3, 8) + _l(4, 8) + _l(5, 8), "...", "a stone that fell 3 goes through")
	check(_cave().boulder_at(Vector2i(4, 11)) != null, "and lies on the floor below")


func test_a_loose_stalactite_breaks_a_thin_floor() -> void:
	var h := await _open("########\n#...!..#\n#......#\n#......#\n#.S....#\n###tt###\n###..###\n###..###\n########")
	_cave().stones[0].loose()
	_put(h, 1, 4)
	await physics_frames(110)
	check_eq(_l(3, 5) + _l(4, 5) + _l(4, 7), "..q", "through, and its stub is under it")


func test_rubble_takes_two_blows() -> void:
	var h := await _open("##########\n#....B...#\n#....B...#\n#.S..B...#\n##########")
	_put(h, 4, 3)
	for i in 2:
		check_eq(_l(5, 3), "B", "blow %d" % i)
		h.facing = 1
		h.attack_pressed = true
		await physics_frames(24)
	check_eq(_l(5, 1) + _l(5, 2) + _l(5, 3), "...", "the whole plug")


func test_sun_ore_is_struck_once_a_cave() -> void:
	Vitals.take("sun_ore", Vitals.count("sun_ore"))
	Game.flags.erase("ore_taken:")
	var rows := "##########\n#........#\n#........#\n#.S....s.#\n##########"
	var h := await _open(rows)
	_put(h, 6, 3)
	h.facing = 1
	h.attack_pressed = true
	await physics_frames(20)
	check_eq(Vitals.count("sun_ore"), 1, "one piece")
	await _open(rows)
	check_eq(_l(7, 3), ".", "and it is gone when you come again")
	Vitals.take("sun_ore", 1)
	Game.flags.erase("ore_taken:")


# ---------------------------------------------------------------- boulders

const FLAT := "##############\n#............#\n#............#\n#............#\n#.S...O......#\n##############"


func test_boulder_gives_after_12_frames_and_rolls_2_a_second() -> void:
	var h := await _open(FLAT)
	_put(h, 5, 4)
	h.position.x = 6 * T + 2.0 - h.rect().size.x / 2.0 - 0.5
	var b = _cave().boulders[0]
	var x: float = b.position.x
	h.ix = 1.0
	await physics_frames(12)
	check(absf(b.position.x - x) < 2.5, "it takes a shove (%.1f)" % (b.position.x - x))
	await physics_frames(60)
	check(absf((b.position.x - x) / T - 2.0) < 0.2, "2 squares a second (%.2f)" % ((b.position.x - x) / T))
	h.ix = 0.0
	await physics_frames(6)
	x = b.position.x
	await physics_frames(30)
	check(absf(b.position.x - x) < 0.1, "you stop, it stops")
	h.ix = 1.0
	await physics_frames(200)
	check(absf(b.position.x - (12 * T + 18.0)) < 2.5, "a wall stops it (%.1f)" % (b.position.x - 12 * T))


## Held (interact), a stone comes along when he steps back: out of the corner it was pushed into (the user, 2026-12-31).
func test_a_boulder_is_pulled_back_from_a_wall() -> void:
	var h := await _open(FLAT)
	var b = _cave().boulders[0]
	b.position.x = 12 * T + 18.0                       # hard against the right wall
	_put(h, 11, 4)
	h.ix = 1.0
	await physics_frames(40)
	h.ix = -1.0
	await physics_frames(20)
	check(absf(b.position.x - (12 * T + 18.0)) < 2.5, "not held, it stays")
	h.position.x = b.position.x - 26.0
	h.velocity = Vector2.ZERO
	h.ix = 0.0
	h.interact_held = true
	await physics_frames(2)
	check(h.stone == b and h.facing == 1, "he holds on to it")
	h.ix = -1.0
	var x: float = b.position.x
	await physics_frames(60)
	check(absf((x - b.position.x) / T - 2.0) < 0.3, "it follows, 2 squares a second (%.2f)" % ((x - b.position.x) / T))
	check(h.facing == 1 and h.sprite.animation == "drag", "he still faces it (%s)" % h.sprite.animation)
	check(b.gap(h) >= 0.0 and b.gap(h) < 6.0, "close behind (%.1f)" % b.gap(h))
	h.ix = 1.0
	x = b.position.x
	await physics_frames(60)
	check(b.position.x > x + T, "held, he can push it too")
	h.ix = -1.0
	await physics_frames(600)
	check(absf(b.position.x - 3.0 * T) < T and h.position.x < 2.0 * T, "all the way to the other wall (%.1f)" % (b.position.x / T))
	h.interact_held = false
	await physics_frames(2)
	check(h.stone == null, "let go")


func test_he_lets_go_of_a_stone_when_he_jumps_and_never_backs_off_an_edge() -> void:
	var h := await _open("############\n#..........#\n#..........#\n#....O.....#\n#..#########\n#..#########\n#..#########\n############")
	var b = _cave().boulders[0]
	_put(h, 4, 3)
	h.position.x = b.position.x - 26.0
	h.interact_held = true
	h.ix = -1.0
	await physics_frames(200)
	check(h.is_on_floor() and _row(h) == 3, "he stops at the edge (%s)" % (h.position / T))
	check(h.stone == b, "still holding it")
	h.ix = 0.0
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(5)
	check(h.stone == null and not h.is_on_floor(), "a jump lets go")


func test_a_boulder_is_a_step_to_a_ledge_4_up() -> void:
	var rows := "##########\n#........#\n#........#\n#........#\n#........#\n#........#\n###......#\n###......#\n###......#\n###.O..S.#\n##########"
	var h := await _open(rows.replace("O", "."))
	_put(h, 3, 9)
	h.ix = -1.0
	for i in 6:
		h.jump_pressed = true
		h.jump_held = true
		await physics_frames(50)
	check_eq(_row(h), 9, "4 up is too high")
	h.jump_held = false
	h = await _open(rows)
	_put(h, 5, 9)
	await _push(h, -1.0, 60)
	_put(h, 3, 8)
	await physics_frames(10)
	check(h.is_on_floor() and _row(h) == 8, "he stands on the stone (%s)" % (h.position / T))
	h.ix = -1.0
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(80)
	check_eq(_row(h), 5, "and pulls himself up")


func test_a_falling_boulder_hurts_and_does_not_bury_you() -> void:
	var h := await _open("########\n#.O....#\n##.#####\n##.#####\n##.#####\n#......#\n#......#\n#...S..#\n########")
	_put(h, 2, 7)
	_cave().boulders[0].position.y += 1.0
	_cave().boulders[0].from_y = _cave().boulders[0].position.y
	await physics_frames(70)
	check_eq(Game.hearts, Game.max_hearts - 1, "one heart")
	check(not _cave().boulders[0].rect().grow(-2.0).intersects(h.rect()), "beside it, not in it")


func test_a_boulder_flattens_flint_and_breaks_planks() -> void:
	var h := await _open("##########\n#........#\n#........#\n#.S......#\n#....O...#\n####.#####\n####_#####\n####.#####\n####^#####\n##########")
	_put(h, 6, 4)
	await _push(h, -1.0, 45)
	await physics_frames(80)
	check_eq(_l(4, 6) + _l(4, 8), "..", "through the plank, and the flint is flat")
	check(_cave().boulder_at(Vector2i(4, 8)) != null, "there it lies")


# ---------------------------------------------------------------- back to the last niche

func test_back_to_the_last_niche() -> void:
	var h := await _open("##############\n#.........!..#\n#............#\n#............#\n#.SN..O......#\n######__##t###\n######..##.###\n##############")
	Game.hearts = 3
	_put(h, 3, 4)
	await physics_frames(5)
	_put(h, 5, 4)
	Game.hearts = 2
	await _push(h, 1.0, 60)
	check(_cave().boulder_at(Vector2i(6, 4)) == null, "the stone is pushed off")
	_cave().break_thin(Vector2i(10, 5))
	_cave().stones[0].loose()
	await physics_frames(120)
	_put(h, 12, 4)
	Scenes.pause()
	var p = Scenes._pause
	p.show_tab(p.TABS.find("JOURNEY"))
	var i: int = p.rows.map(func(r): return r.text).find("Back to the last niche")
	check(i >= 0, "a row in the pause menu")
	p.rows[i].ok.call()
	check(not Scenes.is_paused(), "and on you go")
	await physics_frames(10)
	check(absf(h.position.x - (3 * T + 16)) < 2.0 and _row(h) == 4, "at the niche (%s)" % (h.position / T))
	check_eq(Game.hearts, 2, "no heart lost, none won")
	check(_cave().boulder_at(Vector2i(6, 4)) != null and _cave().boulders.size() == 1, "the boulder is back")
	check_eq(_l(6, 5) + _l(7, 5) + _l(10, 5) + _l(10, 1), "__t!", "and planks, floor and loose stone")
	check_eq(_cave().planks.size() + _cave().stones.size(), 3, "one of each")
	check(_cave().niches[Vector2i(3, 4)], "the niche still burns")


func test_the_pause_menu_of_an_old_cave_has_no_such_row() -> void:
	Scenes.goto("cave", {"file": "caves/04_the_old_stone_cave.txt"})
	await physics_frames(2)
	Scenes.pause()
	Scenes._pause.show_tab(Scenes._pause.TABS.find("JOURNEY"))
	check(Scenes._pause.rows.all(func(r): return r.text != "Back to the last niche"), "old caves are as they were")
	Scenes.resume()


func test_carved_words_and_a_second_pack() -> void:
	var h := await _open("############\n#..........#\n#..........#\n#SN.T.T..N.#\n############", "pack: \"one\"\npack 2: \"two\"\nsays 2: \"cut in stone\"\n")
	_put(h, 2, 3)
	await physics_frames(4)
	check(not _cave().look._label.visible, "niche 1 says nothing")
	_put(h, 4, 3)
	await physics_frames(4)
	check_eq(_cave().look._label.text, "\"one\"", "the first pack")
	_put(h, 6, 3)
	await physics_frames(4)
	check_eq(_cave().look._label.text, "\"two\"", "the second")
	_put(h, 9, 3)
	await physics_frames(4)
	check_eq(_cave().look._label.text, "\"cut in stone\"", "niche 2 speaks")


## Nothing solid may be unseen: every letter of the table has a picture or a plain shape in v3_look.gd.
func test_every_letter_is_drawn() -> void:
	var src := FileAccess.get_file_as_string("res://caves/v3_look.gd")
	var by_node := {"*": "prize.draw_body", "C": "cave.chests", "-": "cave.brackets", "=": "cave.beams", "_": "cave.planks", "!": "cave.stones", "L": "cave.logs", "O": "cave.boulders", "R": "V3Props.Root",
		"r": "cave.roots", "g": "cave.caps", "G": "cave.guardian", "b": "cave.roosts", "d": "cave.dams", "B": "cave.rubble", "N": "cave.niches", "w": "_level", "q": "cave.stubs", "#": "_plain_rock",
		"y": "webs.draw_lines", "F": "webs.draw_veils", "z": "cave.monsters", "Z": "cave.monsters", "k": "cave.monsters", "c": "cave.monsters", "x": "cave.monsters"}
	for n in "123456789":
		by_node[n] = "cave.doors.draw"
	for ch in CaveTiles.V3:
		if ch in ".SE,f":                              # f: a flyer, drawn by its own sprite (test_v3_flyer.gd)
			continue
		check(by_node.get(ch, "runs(\"%s\")" % ch) in src, "%s is drawn" % ch)


# ---------------------------------------------------------------- a stone in a low door (2 high)

const DOOR := "##############\n#....#########\n#....#########\n#............#\n#.S.O........#\n########.....#\n########.....#\n########.....#\n##############"


## The Root Cellars' shut stores: he rolls it in, crawls after it, and it falls out of the far end.
func test_a_stone_is_pushed_through_a_low_door() -> void:
	var h := await _open(DOOR)
	_put(h, 3, 4)
	var b: V3Props.Boulder = _cave().boulders[0]
	h.ix = 1.0
	for i in 200:
		await physics_frames(1)
		if b.falling():
			break
	h.ix = 0.0
	check(b.falling(), "it rolls through the door (stone %s, he %s)" % [b.position / T, h.position / T])
	await physics_frames(60)
	check(_cave().boulder_at(Vector2i(8, 7)) == b, "and lies under it (%s)" % (b.position / T))
	check_eq(Game.hearts, Game.max_hearts, "no heart lost")


func test_a_stone_in_a_low_door_is_not_jumped() -> void:
	for late in 8:
		var h := await _open(DOOR)
		_cave().boulders[0].position.x = 5.5 * T
		_put(h, 3, 4)
		await physics_frames(3)
		h.ix = 0.2
		await physics_frames(late)
		h.jump_pressed = true
		h.jump_held = true
		h.ix = 1.0
		await physics_frames(60)
		check(h.position.x < 5.0 * T, "he stays behind it (%s)" % (h.position / T))
