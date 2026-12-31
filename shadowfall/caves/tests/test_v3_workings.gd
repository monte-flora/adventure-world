extends TestCase
## What Hollowcrown's caves stand on: the climb between two walls (2, 3 or 4 apart, not 5, and never up one wall), the
## leap, and the kibbles (v3_kibbles.gd).

const T := 32.0
const HEAD := "format: 3\nkit: workings\nneeds: dash, climb\n"


func _open(text: String) -> HeroSide:
	Game.reset()
	Game.stones.append_array(["dawn", "leaf"])
	Scenes.goto("cave", {"text": HEAD + text})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	return h


## Two walls so many squares apart that begin `over` the floor, 12 high, a floor to stand on at their top.
static func shaft(wide: int, over := 0, one := false) -> String:
	var w := wide + 10
	var rows := PackedStringArray(["#".repeat(w)])
	for i in 5:
		rows.append("#" + ".".repeat(w - 2) + "#")
	for i in 12:
		rows.append("#####" + ".".repeat(wide) + ("#####" if not one else "....#"))
	for i in over:
		rows.append("#" + ".".repeat(w - 2) + "#")
	var last := rows[-1]
	rows[-1] = last.substr(0, 5) + "S" + last.substr(6)
	rows.append("#".repeat(w))
	return "\n".join(rows)


## Holds on to a wall, jumps when he slides, to the other wall or (one) back to the same: how high his feet get, in squares.
func _climb(h: HeroSide, frames := 700, one := false) -> float:
	var y0 := h.position.y
	var best := y0
	var side := -1
	h.jump_pressed = true
	for i in frames:
		h.jump_held = true
		h.ix = float(side)
		if h.wall_dir != 0:
			h.jump_pressed = true
			side = h.wall_dir if one else -h.wall_dir
		await physics_frames(1)
		best = minf(best, h.position.y)
	return (y0 - best) / T


func test_he_climbs_between_walls_2_to_4_apart_and_not_5() -> void:
	for wide in [2, 3, 4, 5]:
		var h := await _open(shaft(wide))
		var up := await _climb(h)
		printerr("    %d apart: %.1f up" % [wide, up])
		check(up > 11.5 if wide < 5 else up < 6.0, "%d squares apart: %.1f up" % [wide, up])


func test_one_wall_is_no_way_up() -> void:
	for wide in [6, 12]:
		var h := await _open(shaft(wide, 0, wide == 12))
		var up := await _climb(h, 700, true)
		printerr("    one wall: %.1f up" % up)
		check(up < 6.0, "one wall alone: %.1f up" % up)


func test_a_standing_jump_catches_walls_3_over_the_floor_not_5() -> void:
	for over in [3, 5]:
		await _open(shaft(3, over))
		var bot := CaveRobot.new(Scenes.screen)
		bot._tc = self
		await bot.v3.far._chimney(Vector2i(4, 5))
		check(bot.here() == Vector2i(4, 5) if over == 3 else bot.here().y > 15, "%d over the floor: he ends at %s" % [over, bot.here()])


func test_no_climb_without_the_leaf() -> void:
	var h := await _open(shaft(3))
	Game.stones.erase("leaf")
	check(await _climb(h, 200) < 4.0, "he only slides")


# ---------------------------------------------------------------- the kibbles

const PAIR := """##############
#.........####
#........C####
#......#######
#......#######
#......#######
#....UU#######
#....UU...####
#....UU...####
#S...UUO..####
###UUUU#######
###UU#########
###UU#########
###UU#########
###UU#########
##############"""


func _pair() -> HeroSide:
	return await _open(PAIR)


func _kib() -> V3Kibbles:
	return Scenes.screen.kibbles[0]


func _push_it(h: HeroSide) -> void:
	h.position = Vector2(8 * T + 16, 9 * T + 6)
	await physics_frames(5)
	h.ix = -1.0
	for i in 200:
		await physics_frames(1)
		if _kib().state != V3Kibbles.REST:
			break
	h.ix = 0.0


func test_a_kibble_does_not_move_for_a_man() -> void:
	var h := await _pair()
	for x in [6, 4]:
		h.position = Vector2(x * T, 9 * T + 4)
		await physics_frames(120)
		check(h.is_on_floor() and _kib().state == V3Kibbles.REST and _kib().near.position.y == 10 * T, "he stands on it, at %d" % x)
	check(Scenes.screen.letter(Vector2i(5, 8)) == ".", "and there is no rope to climb yet")


func test_stone_on_the_far_one_lifts_him_on_the_near_one() -> void:
	var h := await _pair()
	await _push_it(h)
	check(_kib().state == V3Kibbles.MOVING, "the stone is in it and it goes")
	var hearts := Game.hearts
	var y := h.position.y
	await physics_frames(60)
	check(absf((y - h.position.y) / T - 2.0) < 0.15, "2 squares a second (%.2f)" % ((y - h.position.y) / T))
	await physics_frames(90)
	check(_kib().state == V3Kibbles.DONE and h.is_on_floor() and Scenes.screen.cell_of(h.position).y == 5, "he is up (%s)" % str(h.position / T))
	check_eq(Game.hearts, hearts, "unhurt")
	check(Scenes.screen.boulder_at(Vector2i(4, 13)) != null, "and the stone down")
	h.position = Vector2(2 * T, 9 * T + 4)
	await physics_frames(20)
	var bot := CaveRobot.new(Scenes.screen)
	bot._tc = self
	check(await bot.v3._go([Vector2i(5, 5)]), "from the floor he climbs its rope, up through it\n" + "\n".join(bot.log))
	Scenes.screen.rewind()
	await physics_frames(5)
	check(_kib().state == V3Kibbles.REST and Scenes.screen.letter(Vector2i(5, 8)) == "." and _kib().near.position.y == 10 * T, "back to the last niche puts them back")
	await _push_it(Scenes.screen.hero)
	check(_kib().state == V3Kibbles.MOVING, "and they work again")


func test_a_stone_that_falls_on_the_far_one_counts() -> void:
	await _pair()
	Scenes.screen._add_boulder(Vector2i(4, 4))
	await physics_frames(200)
	check(_kib().state == V3Kibbles.DONE, "it sank")


func test_bad_kibbles_are_told() -> void:
	for t in [["##UU##\n##UU##", "no partner"], ["#UU####\n#UU####\n#UUUU##\n###UU##", "not equal"], ["#U#", "2 wide"]]:
		var bad := PackedStringArray()
		await _pair()
		var c := Scenes.screen
		var was: LevelFile = c.level
		c.level = LevelFile.from_text(HEAD + t[0])
		V3Kibbles.find(c, bad)
		c.level = was
		check(t[1] in "\n".join(bad), "%s: %s" % [t[1], bad])
	for f in Paths.level_files("v3"):
		Scenes.goto("cave", {"file": f, "foes": false})
		await physics_frames(2)
		var bad := PackedStringArray()
		V3Kibbles.find(Scenes.screen, bad)
		check(bad.is_empty(), "%s: %s" % [f, bad])
