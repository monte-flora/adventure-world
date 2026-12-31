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
