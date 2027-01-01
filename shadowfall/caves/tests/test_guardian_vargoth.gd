extends TestCase
## Vargoth: he can be beaten by the plain plan, on both sides of the hall, with every sword; light is needed; each of his
## moves can be answered in every way the design names, and costs what it says when it is not.

const HALL := "v3/guardian_1_vargoth.txt"
const T := 32.0


func hall(met := true) -> CaveV3:
	Game.max_hearts = 5
	Game.hearts = 5
	if met:
		Game.flags["guardian_met:vargoth"] = true
	Scenes.goto("cave", {"file": HALL})
	await physics_frames(2)
	return Scenes.screen


func _fight(how: Dictionary, longest := 18000) -> GuardianBot:
	var bot := GuardianBot.new(await hall(false), how)
	var won: bool = await bot.run(self, longest)
	bot.set_meta("won", won)
	printerr("    %s: %s, %.0f s, %d rushes, %d blows, %d times hurt, his strength %d" % [how, "won" if won else "not won", bot.frames / 60.0, bot.rushes, bot.given, bot.hits, bot.g.hp])
	return bot


func _tier(n: int) -> void:
	Game.flags["forge_tier"] = n


func test_west_plan_wins_unhurt() -> void:
	var bot := await _fight({"site": "west"})
	check(bot.get_meta("won"), "beaten from the roots")
	check_eq(bot.hits, 0, "not once hurt")
	check_eq(bot.given, 18, "blows at tier 0")
	check(bot.frames < 130 * 60, "within 130 s (%d)" % (bot.frames / 60))


func test_east_plan_wins_unhurt() -> void:
	var bot := await _fight({"site": "east"})
	check(bot.get_meta("won"), "beaten from the brackets")
	check_eq(bot.hits, 0, "not once hurt")
	check(bot.frames < 95 * 60, "quicker (%d)" % (bot.frames / 60))


func test_better_swords_need_fewer_blows() -> void:
	for tier in [[1, 12], [2, 10], [3, 8], [4, 6]]:
		Game.reset()
		_tier(tier[0])
		var bot := await _fight({"site": "east"})
		check(bot.get_meta("won"), "tier %d wins" % tier[0])
		check(absi(bot.given - tier[1]) <= 1, "tier %d: about %d blows (%d)" % [tier[0], tier[1], bot.given])
	Game.flags.erase("forge_tier")


func test_the_lantern_alone_is_enough() -> void:
	var bot := await _fight({"site": "west", "light": "lantern"})
	check(bot.get_meta("won"), "no cap lit: it can still be won")
	check(bot.frames < 300 * 60, "within 300 s")


func test_no_light_no_harm_to_him() -> void:
	Game.flags["learned:guardian"] = true               # the caps are dark from the start
	var bot := await _fight({"site": "west", "light": "none", "patience": 90 * 60}, 90 * 60)
	check_eq(bot.g.hp, 36, "90 s of sword alone does nothing")


func test_standing_still_is_death() -> void:
	var cave := await hall(false)
	cave.hero.set_meta("test", true)
	cave.hero.position.x = 9.0 * T
	var n := 0
	while cave.guardian.losses() == 0 and n < 3600:
		n += 1
		await physics_frames(1)
	printerr("    no input: knocked out after %.0f s" % (n / 60.0))
	check_eq(cave.guardian.losses(), 1, "knocked out within a minute")


func test_the_hall() -> void:
	var cave := await hall()
	var g: Vargoth = cave.guardian
	check_eq([g.home, g.line, g.feet], [23.0, 5.0, 13.0 * T], "his post, the line, the floor")
	for c in range(2, 26):
		check(cave.letter(Vector2i(c, 13)) == "#" and cave.letter(Vector2i(c, 12)) != "#", "flat floor at %d" % c)


func test_he_waits_while_you_are_out_of_reach() -> void:
	var cave := await hall()
	var g: Vargoth = cave.guardian
	cave.hero.set_meta("test", true)
	g.awake = true
	for spot in [["west of the line", Vector2(4.2, 12.3)], ["on the low bracket", Vector2(16.0, 10.3)], ["far off, watching", Vector2(17.0, 12.3)]]:
		cave.hero.position = spot[1] * T
		for i in 50:
			await physics_frames(1)
			check(g.state == "rest", "%s: he waits (%s)" % [spot[0], g.state])
	var bot := GuardianBot.new(cave)
	cave.hero.position = Vector2(8.0, 12.3) * T
	for i in 120:
		bot.up_the_roots()
		await physics_frames(1)
		check(g.state == "rest", "on the roots: he waits")


# ---------------------------------------------------------------- each move, each answer

## One move of his with you on the floor at x; from frame `at` of the warning you do `answer`. What it cost, and how far
## you were moved: [hearts, squares].
func _meet(move: String, x: float, at := 9999, answer := Callable()) -> Array:
	var cave := await hall()
	var g: Vargoth = cave.guardian
	var bot := GuardianBot.new(cave)
	cave.hero.position.x = x * T
	cave.hero.facing = 1
	await physics_frames(3)
	g.awake = true
	var over := ""
	match move:
		"rush":
			g.go("rush_tell")
			over = "spent"
		"sweep":
			g.go("sweep_tell")
			over = "sweep_rest"
		"thorns":
			g.phase = 2
			g.hp = 18
			g.place(maxf(5.0, x - 3.0))
			g.go("thorn_tell")
			over = "turn"
		"bats":
			g.phase = 2
			g.hp = 18
			g.bellows = 1
			g.go("bellow_tell")
			over = "none"
	var was := Game.hearts
	var n := 0
	while g.state != over and n < 230:
		cave.hero.ix = 0.0
		cave.hero.iy = 0.0
		if n >= at:
			answer.call(bot, n - at)
		await physics_frames(1)
		n += 1
		if move == "thorns" and g.state == "thorns" and g.t > Vargoth.THORNS:
			break
	return [was - Game.hearts, absf(cave.hero.position.x / T - x)]


func _roots(bot: GuardianBot, _n: int) -> void:
	bot.up_the_roots()


func _brackets(bot: GuardianBot, _n: int) -> void:
	bot.up_the_brackets()


func _jump(bot: GuardianBot, n: int) -> void:
	bot.h.jump_held = true
	if n == 0:
		bot.jump()


func _west(bot: GuardianBot, _n: int) -> void:
	bot.h.ix = -1.0


func _east(bot: GuardianBot, _n: int) -> void:
	bot.h.ix = 1.0


## Up on to the low bracket and no further.
func _low(bot: GuardianBot, n: int) -> void:
	bot.h.jump_held = true
	if n == 0:
		bot.jump()


## [what, move, x, answer, earliest, latest]
const ANSWERS := [
	["the rush, up the roots", "rush", 8.0, "_roots", 0, 88],
	["the rush, up the brackets", "rush", 15.4, "_brackets", 0, 39],
	["the rush from the line, up the roots", "rush", 5.1, "_roots", 15, 60],
	["the rush from the middle, up the roots", "rush", 11.0, "_roots", 15, 61],
	["the rush from 14.5, up the brackets", "rush", 14.5, "_brackets", 15, 31],
	["the rush from 16.5, up the brackets", "rush", 16.5, "_brackets", 15, 34],
	["the antlers, a jump", "sweep", 20.0, "_jump", 19, 33],
	["the antlers, walk out", "sweep", 18.6, "_west", 0, 25],
	["the antlers from close by, walk out", "sweep", 21.0, "_west", 0, 9],
	["the thorns, run out east", "thorns", 8.0, "_east", 0, 22],
	["the thorns, run out west", "thorns", 14.0, "_west", 0, 22],
	["the thorns, up the roots", "thorns", 8.0, "_roots", 0, 30],
	["the thorns, up on the low bracket", "thorns", 15.6, "_low", 0, 17],
	["the bats, on the roots", "bats", 8.0, "_roots", 0, 40],
]


func test_every_answer_at_its_first_and_last_frame() -> void:
	for a in ANSWERS:
		for at in [a[4], a[5]]:
			var got := await _meet(a[1], a[2], at, Callable(self, a[3]))
			check(got[0] == 0, "%s, begun at frame %d: %d hearts" % [a[0], at, got[0]])
			if a[1] == "bats":
				check(got[1] < 1.0, "%s, begun at frame %d: thrown %.1f squares" % [a[0], at, got[1]])


func test_every_move_is_real() -> void:
	for a in [["rush", 8.0, 2], ["rush", 15.4, 2], ["sweep", 20.0, 1], ["thorns", 12.0, 1]]:
		check_eq((await _meet(a[0], a[1]))[0], a[2], "%s at %.1f, standing still" % [a[0], a[1]])
	var got := await _meet("bats", 9.5)
	check_eq(got[0], 0, "the bats cost no heart")
	check(got[1] > 2.5, "but throw you (%.1f squares)" % got[1])
	got = await _meet("bats", 4.0)
	check(got[1] < 2.0, "by the door the wall stops you (%.1f)" % got[1])


func test_the_roost_goes_for_good_when_he_falls() -> void:
	var cave := await hall()
	var g: Vargoth = cave.guardian
	g.awake = true
	g.phase = 2
	g.hp = 0
	await physics_frames(Vargoth.STAND + Vargoth.FALL + 5)
	check_eq(g.state, "fallen", "felled")
	check_eq(cave.roosts[0].state, V3Light.Roost.LEFT, "gone")


## Every hurt box comes after half a second or more of its warning.
func test_warnings() -> void:
	for n in [Vargoth.RUSH_TELL, Vargoth.SWEEP_TELL, Vargoth.THORN_TELL]:
		check(n >= 30, "%d frames" % n)


## A report, not a gate: the design hopes for 2 to 5 tries.
func test_a_human_hand() -> void:
	for run in [["west", 1], ["west", 2], ["west", 3], ["east", 1], ["east", 2], ["east", 3]]:
		var s: int = run[1]
		Game.reset()
		var tries := 0
		var won := false
		var last: GuardianBot
		var hands := KidHands.new("avg", s)
		while not won and tries < 6:
			tries += 1
			hands.deaths = tries - 1
			last = await _fight({"site": run[0], "hands": hands})
			won = last.get_meta("won")
		printerr("    average hands, %s, seed %d: %s after %d tries, the last %.0f s" % [run[0], s, "won" if won else "not won", tries, last.frames / 60.0])
