extends TestCase
## What every guardian shares (guardian.gd): the way in from the Stone's cave, shut and open, the phase lines, a knockout,
## longer warnings after three, the release, the Stone, and saves. Tried on Vargoth, the first.

const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const OLD := "stone/1_the_crumbling_vigil.txt"
const HALL := "v3/guardian_1_vargoth.txt"
const LODE := Vector2i(13, 12)


func _in(file: String) -> CaveV3:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": file})
	await physics_frames(3)
	return Scenes.screen


## The hall, him waiting, and you at x.
func _hall(x := 8.0) -> CaveV3:
	Game.flags["guardian_met:vargoth"] = true
	Game.flags["learned:guardian"] = true               # the caps are dark
	var cave := await _in(HALL)
	cave.hero.set_meta("test", true)
	cave.hero.position.x = x * 32.0
	await physics_frames(2)
	return cave


## Tired out at x, as after a rush.
func _spent(g: Vargoth, x := 11.0) -> void:
	g.awake = true
	g.place(x)
	g.spent = true
	g.go("spent")


func _swing(cave: CaveV3, n: int) -> void:
	for i in n:
		cave.hero.attack_pressed = true
		await physics_frames(24)


func test_the_stone_leads_to_the_hall_the_first_time_only() -> void:
	var v := await _in(VIGIL)
	v._take(v.level.find("*")[0], "*")
	check_eq(Game.stones.size(), 0, "it does not come to you")
	await physics_frames(80)
	check_eq(Scenes.screen.file, HALL, "you stand in the hall")
	check(Scenes.screen.guardian is Vargoth, "and he is there")
	check_eq(Scenes.screen.guardian.state, "mound", "asleep")
	v = await _in(VIGIL)
	check(v.checkpoint.x < 38 * 32, "not met: the Vigil from its start")
	Game.flags["guardian_met:vargoth"] = true
	v = await _in(VIGIL)
	check(v.checkpoint.x > 90 * 32, "met: from its last niche")
	Game.flags["cave_done:" + OLD] = true
	v = await _in(VIGIL)
	check(v.checkpoint.x < 38 * 32, "finished: from its start")
	v._take(v.level.find("*")[0], "*")
	await physics_frames(80)
	check_eq(Scenes.screen.file, VIGIL, "finished on an earlier day: no hall")


func test_shut_he_cannot_be_hurt() -> void:
	var cave := await _hall(19.8)
	var g: Vargoth = cave.guardian
	g.awake = true
	cave.hero.facing = 1
	for i in 5:
		g.go("rest")
		g.near = 0
		await _swing(cave, 1)
	check_eq([g.hp, Vitals.lumen_charges()], [36, 0], "at rest: nothing")
	cave = await _hall(14.2)
	g = cave.guardian
	_spent(g)
	cave.hero.facing = -1
	await _swing(cave, 3)
	check_eq([g.hp, g.open], [36, 0.0], "tired out, in the dark: nothing")
	cave = await _hall(19.5)
	g = cave.guardian
	g.awake = true
	for i in 70:
		g.go("rest")
		g.near = 0
		cave.hero.tool_held = true
		await physics_frames(1)
	check(cave.hero.raised >= 1.0 and g.in_light(), "the lantern is on him")
	check_eq(g.open, 0.0, "in light, not tired: shut")


func test_light_opens_him() -> void:
	var cave := await _hall(14.2)
	var g: Vargoth = cave.guardian
	cave.caps[1].left = 600
	await physics_frames(2)
	_spent(g)
	await physics_frames(28)
	check(g.open < 1.0, "not yet")
	await physics_frames(4)
	check_eq(g.open, 1.0, "open after 30 frames in a cap's light")
	cave.hero.facing = -1
	await _swing(cave, 1)
	check_eq(g.hp, 36 - Forge.sword_damage(), "and the sword bites")
	await physics_frames(Vargoth.SPENT)
	check_eq(g.open, 0.0, "then he shuts")


func test_one_blow_never_crosses_a_line() -> void:
	Game.flags["forge_tier"] = 4
	var cave := await _hall(14.2)
	var g: Vargoth = cave.guardian
	_spent(g)
	g.hp = 20
	g.open = 1.0
	cave.hero.facing = -1
	await _swing(cave, 1)
	check_eq([g.hp, g.phase], [18, 2], "7 off 20 leaves 18, and he changes")
	Game.flags.erase("forge_tier")


func test_a_knockout_starts_it_again() -> void:
	var cave := await _hall(12.0)
	var g: Vargoth = cave.guardian
	g.awake = true
	g.phase = 2
	g.hp = 9
	g.place(14.0)
	cave.caps[0].left = 500
	cave.brackets[0].tip()
	Game.hearts = 1
	cave.hurt_hero(Vector2.ZERO, 1)
	await physics_frames(2)
	check_eq([g.hp, g.phase, g.x, g.state], [36, 1, 23.0, "rest"], "he is whole again, at his post")
	check_eq([Game.hearts, g.losses(), cave.caps[0].left], [5, 1, 0], "hearts full, counted, the caps dark")
	check(cave.brackets[0].up(), "the brackets are up")
	check(cave.hero.position.x < 5 * 32, "and you are at the door")
	check_eq(g.warn(40), 40, "warnings as ever")
	Game.flags["guardian_losses:vargoth"] = 3
	check_eq(g.warn(40), 50, "a quarter longer from three knockouts on")


func test_the_last_blow_fells_him_where_he_is_and_the_stone_is_given_once() -> void:
	var cave := await _hall(12.2)
	var g: Vargoth = cave.guardian
	_spent(g, 9.0)
	g.phase = 2
	g.hp = 2
	g.open = 1.0
	cave.caps[0].left = 600
	cave.hero.facing = -1
	await _swing(cave, 1)
	check_eq([g.hp, g.done, g.x], [0, true, 9.0], "dead at once, where he stands")
	check(g.state in ["stand", "fall"], "no walk home (%s)" % g.state)
	check(Game.flags.get("guardian:vargoth", false), "and it is written down at once")
	var given := []
	var count := func(stone: String) -> void: given.append(stone)
	Game.stone_taken.connect(count)
	await physics_frames(Vargoth.STAND + Vargoth.FALL + Vargoth.STONE_ROLLS + 20)
	check_eq(Game.hearts, 5, "his fall hurts nobody")
	check_eq([g.x, g.f], [9.0, 1.0], "he fell with the room in front of him")
	var lode := g.stone_to()
	check(lode.x > 15 and lode.x < 23, "the Stone lies past his head (%d)" % lode.x)
	if cave.letter(lode) == "*":
		cave.hero.position = cave.cell_rect(lode).get_center()
	await physics_frames(4)
	cave.win_treasure()
	Game.stone_taken.disconnect(count)
	check_eq(given, ["dawn"], "given once")
	check_eq(Game.stones, ["dawn"] as Array[String], "the Dawnstone")
	for f in [VIGIL, OLD]:
		check(Game.flags.get("cave_done:" + f, false), f + " is done")
	check("memory_dawn" in Game.flags.get("story_queue", []) or Story.seen("memory_dawn"), "its memory waits")
	for i in 120:
		await get_tree().process_frame
		if cave.get_children().any(func(c): return c is StoryCard):
			break
	var card = cave.get_children().filter(func(c): return c is StoryCard)
	check(not card.is_empty(), "and he sees it here, before he leaves")
	if not card.is_empty():
		check_eq(card[0].who.text, "The Dawnstone", "the Stone's card first")
		card[0].skip()
	g = (await _hall(4.0)).guardian
	check_eq([g.x, g.f, g.state], [9.0, 1.0, "fallen"], "another day he still lies where he fell")


## Left (or quit) after he fell, before the Stone was in hand.
func test_fallen_on_an_earlier_day() -> void:
	Game.flags["guardian:vargoth"] = true
	var cave := await _hall(4.0)
	var g: Vargoth = cave.guardian
	check_eq(g.state, "fallen", "he lies there")
	check_eq(cave.letter(LODE), "*", "with the Stone")
	await physics_frames(60)
	check_eq([g.state, Game.hearts], ["fallen", 5], "and stays there")
	cave.hero.position = cave.cell_rect(LODE).get_center()
	await physics_frames(4)
	check_eq(Game.stones, ["dawn"] as Array[String], "the Dawnstone")
	var v := await _in(VIGIL)
	check_eq(Guardian.waits(v), "", "and the Vigil is finished")


## Maera used to give the Stone after the first cave: those saves meet him too, and get no second one.
func test_a_save_with_maeras_stone_still_meets_him() -> void:
	Game.take_stone("dawn")
	var v := await _in(VIGIL)
	check_eq(Guardian.waits(v), HALL, "the hall is still there")
	Game.flags["guardian:vargoth"] = true
	var cave := await _hall()
	cave._take(LODE, "*")
	check_eq(Game.stones, ["dawn"] as Array[String], "one Dawnstone")


func test_a_blow_shows_on_him() -> void:
	var cave := await _hall(14.2)
	var g: Vargoth = cave.guardian
	cave.caps[1].left = 600
	await physics_frames(2)
	_spent(g)
	await physics_frames(33)
	check_eq(g.rig.tint, Color.WHITE, "unhurt: his own colours")
	cave.hero.facing = -1
	cave.hero.attack_pressed = true
	for i in 24:
		await physics_frames(1)
		if g.hp < g.full:
			break
	await physics_frames(3)
	check(g.rig.tint.r > 1.5 and g.rig.tint.g < 0.9, "struck: he shows red")
	check(g.rig.position.x < 0.0, "and is knocked away from you")
	await physics_frames(Guardian.HURT + 12)
	check_eq(g.rig.tint, Color.WHITE, "and it passes")
	check_eq(g.rig.position.x, 0.0, "he stands where he is")


func test_the_hall_shows_how() -> void:
	Game.flags.erase("learned:guardian")
	var cave := await _hall(12.0)
	Game.flags.erase("learned:guardian")
	var g: Vargoth = cave.guardian
	g.reset()
	await physics_frames(3)
	check(cave.caps.all(func(c): return c.burning()), "the first time both caps burn")
	check_eq(g.hint(), "", "no words")
	_spent(g, 9.0)
	await physics_frames(35)
	check_eq(g.open, 1.0, "he stops in their light: open")
	await physics_frames(Vargoth.SPENT + 70)
	check(cave.caps.all(func(c): return c.left == 0), "then they die")
	g.place(g.home)
	g.go("rest")
	g.watch = 0
	await physics_frames(60)
	check_eq(g.state, "rest", "in the dark he holds back")
	cave.caps[1].left = 600
	await physics_frames(3)
	check_eq(g.state, "rush_tell", "a light, and he comes for it")
	_spent(g, 11.0)
	await physics_frames(Vargoth.SPENT + 80)
	check(cave.caps.all(func(c): return c.left == 0), "and every time it has opened him, it is used up")
	Game.flags.erase("learned:lantern")
	cave.hero.position.x = 3.0 * 32.0
	await physics_frames(40)
	check(not cave.hints.label.visible, "no tip by the door either")


func test_a_barred_blow_throws_you_back() -> void:
	var cave := await _hall(19.8)
	var g: Vargoth = cave.guardian
	g.awake = true
	g.go("rest")
	cave.hero.facing = 1
	cave.hero.attack_pressed = true
	await physics_frames(24)
	check_eq(g.hp, 36, "no harm")
	check(cave.hero.position.x / 32.0 < 19.3, "thrown back off him (%.2f)" % (cave.hero.position.x / 32.0))


## On the roots both hands are busy: no blow, and so no blow without a picture (the user found it, 2027-01-01).
func test_no_blow_from_the_roots() -> void:
	var cave := await _hall(8.0)
	var g: Vargoth = cave.guardian
	cave.hero.position = Vector2(8.0, 10.2) * 32.0
	for i in 30:
		cave.hero.iy = -1.0 if cave.hero.state != HeroSide.CLIMB else 0.0
		await physics_frames(1)
	check_eq(cave.hero.state, HeroSide.CLIMB, "he hangs on the lowest rungs")
	_spent(g, 8.0)
	g.open = 1.0
	cave.caps[0].left = 600
	cave.hero.iy = 0.0
	await _swing(cave, 3)
	check_eq([cave.hero.state, cave.hero.attack_t, g.hp], [HeroSide.CLIMB, -1, 36], "square does nothing up there")
