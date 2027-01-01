extends TestCase
## What a new player is told in a `format: 3` cave (v3_hints.gd), and that the drawing keeps up (v3_look.gd).

const HEAD := "format: 3\nkit: earth\n"


func _open(text: String) -> CaveV3:
	for k in Game.flags.keys():
		if str(k).begins_with("learned:"):
			Game.flags.erase(k)
	Scenes.goto("cave", {"text": HEAD + text})
	await physics_frames(20)
	Scenes.screen.hero.set_meta("test", true)
	return Scenes.screen


func test_pale_roots_say_hold_e_until_you_have_done_it() -> void:
	var c := await _open("################\n#.S..........r.#\n#............r.#\n################")
	await physics_frames(30)
	check(not c.hints.label.visible, "nothing to say far from them")
	c.hero.position = c._cell_spot(Vector2i(10, 2))
	await physics_frames(30)
	check(c.hints.label.visible and c.hints.label.text == "Hold E to raise your lantern", "beside them (%s)" % c.hints.label.text)
	c.hero.tool_held = true
	await physics_frames(60)
	check_eq(c.letter(Vector2i(13, 2)), ".", "they open")
	check(V3Hints.learned("lantern") and not c.hints.label.visible, "learned, and gone")


func test_a_root_says_up_until_you_climb() -> void:
	var c := await _open("########\n#....H.#\n#....H.#\n#....H.#\n#.S..H.#\n########")
	c.hero.position = c._cell_spot(Vector2i(4, 4))
	await physics_frames(30)
	check_eq(c.hints.label.text, "UP to climb", "beside a root")
	c.hero.position = c._cell_spot(Vector2i(5, 4))
	c.hero.iy = -1.0
	await physics_frames(5)
	check(V3Hints.learned("climb") and c.hints.now != "climb", "and not once you have")


func test_water_says_down_until_you_dive() -> void:
	var c := await _open("#########\n#.S.....#\n####wwww#\n####wwww#\n####wwww#\n#########")
	c.hero.position = c._cell_spot(Vector2i(6, 2))
	await physics_frames(40)
	check_eq(c.hints.label.text, "DOWN to dive", "afloat")
	c.hero.iy = 1.0
	await physics_frames(5)
	check(V3Hints.learned("dive") and not c.hints.label.visible, "learned")


## A pocket of air says nothing: you see it (user, 2026-12-31). Nor is anything said twice.
func test_a_bell_of_air_says_nothing_however_long_he_floats() -> void:
	var c := await _open("#########\n#.S..#..#\n####wwww#\n####wwww#\n####wwww#\n#*......#\n#########")
	Game.flags["learned:dive"] = true
	c.hero.position = c._cell_spot(Vector2i(6, 2))
	await physics_frames(360)
	check(not c.hints.label.visible and c.hints.now == "", "nothing in the bell")


## He wants to find things out alone (user, 2027-01-01): each is said the first time it helps, and never again, done or not.
func test_each_hint_is_said_once_though_he_never_does_it() -> void:
	var c := await _open("########\n#....H.#\n#....H.#\n#....H.#\n#.S..H.#\n########")
	var at := [c._cell_spot(Vector2i(4, 4)), c._cell_spot(Vector2i(1, 4))]
	c.hero.position = at[0]
	await physics_frames(30)
	check(c.hints.label.visible, "beside the root, the first time")
	c.hero.position = at[1]
	await physics_frames(20)
	check(c.hints.label.visible, "he ran on: it stays long enough to read")
	await physics_frames(V3Hints.SHOWN)
	check(not c.hints.label.visible, "then it goes")
	c.hero.position = at[0]
	await physics_frames(60)
	check(not c.hints.label.visible and not c.hints.now == "climb", "and is not said again")
	check(V3Hints.learned("climb"), "the save knows")


func test_a_pad_is_told_its_own_buttons() -> void:
	var c := await _open("########\n#.S....#\n########")
	Controls.pad = true
	check_eq(c.hints.words("lantern"), "Hold LT to raise your lantern", "the trigger")
	Controls.sony = true
	check_eq(c.hints.words("lantern"), "Hold \uE02A to raise your lantern", "a PlayStation one")
	Controls.pad = false
	Controls.sony = false


## The cave ran at 6 frames a second because every step drew everything anew (2026-12-31).
func test_it_draws_once_a_frame_and_only_what_is_seen() -> void:
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt", "foes": false})
	await physics_frames(5)
	var look: V3Look = Scenes.screen.look
	var n := [0, 0]
	look.over.draw.connect(func(): n[0] += 1)
	look.still_over.draw.connect(func(): n[1] += 1)
	for i in 8:                                      # eight steps in one frame: a slow computer catching up
		look.clock = 29
		look.step()
	check_eq(n[0], 0, "a step only marks it")
	for i in 3:
		await get_tree().process_frame
	check(n[0] <= 3, "then at most one drawing a frame (%d)" % n[0])
	check_eq(n[1], 0, "the roots that never move are not drawn again")
	check(look.view.size.x > 0.0 and not look.seen(look.view.end + Vector2(400, 0)), "what is off the screen is left out")


func test_the_first_sleeper_is_told_once() -> void:
	var c := await _open("################\n#.S........Z...#\n################")
	await physics_frames(30)
	check(not c.hints.label.visible, "nothing to say far from it")
	c.hero.position = c._cell_spot(Vector2i(7, 1))
	await physics_frames(30)
	check_eq(c.hints.label.text, "Asleep. Light wakes it", "near it")
	await physics_frames(V3Hints.READ)
	check(V3Hints.learned("sleeper") and not c.hints.label.visible, "read, and gone")


func test_rubble_says_strike_until_it_is_struck() -> void:
	var c := await _open("##########\n#....B...#\n#.S..B...#\n##########")
	c.hero.position = c._cell_spot(Vector2i(4, 2))
	await physics_frames(30)
	check(c.hints.now == "strike" and c.hints.label.text.ends_with("to strike it"), "beside it (%s)" % c.hints.label.text)
	c.hero.facing = 1
	c.hero.attack_pressed = true
	await physics_frames(24)
	check(V3Hints.learned("strike") and not c.hints.label.visible, "learned")


func test_a_boulder_says_push_or_pull_until_it_has_rolled_and_again_at_the_wall() -> void:
	var c := await _open("###########\n#.........#\n#.S...O...#\n###########")
	check_eq(c.hints.now, "", "nothing far from it")
	c.hero.position = c._cell_spot(Vector2i(5, 2))
	await physics_frames(30)
	check(c.hints.label.text.begins_with("Push it. Hold "), "beside it (%s)" % c.hints.label.text)
	c.hero.ix = 1.0
	await physics_frames(50)
	check(V3Hints.learned("push") and c.hints.now == "", "it rolls: learned")
	await physics_frames(220)
	check(c.hints.now == "stuck" and c.hints.label.visible, "against the rock: what to do (%s)" % c.hints.now)
	c.hero.interact_held = true
	c.hero.ix = -1.0
	await physics_frames(60)
	check(c.hints.now == "" and c.boulders[0].position.x < 9.0 * 32.0, "and he does it (%s)" % c.hints.now)


func test_a_deep_drop_says_look_down_to_one_who_stands_still() -> void:
	var c := await _open("#".repeat(40) + ("\n#" + ".".repeat(38) + "#\n#S" + ".".repeat(37) + "#") + ("\n####" + ".".repeat(35) + "#").repeat(9) + "\n" + "#".repeat(40))
	check_eq(c.hints.now, "", "not from here")
	c.hero.position = c._cell_spot(Vector2i(3, 2))
	await physics_frames(30)
	check(c.hints.label.visible and c.hints.label.text.ends_with("to look down"), "at the edge (%s)" % c.hints.label.text)
	c.hero.iy = 1.0
	await physics_frames(24)
	check(V3Hints.learned("look"), "learned")
