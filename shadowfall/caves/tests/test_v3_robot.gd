extends TestCase
## The robot takes the lode of every `format: 3` cave and gets out, on real physics, foes left out, with no
## heart lost. And each mechanic of The Taproot is needed: take one away and it stops at that beat.

const TAPROOT := "v3/01_the_taproot.txt"


func _run(args: Dictionary, feel := {}) -> CaveRobot:
	args["foes"] = false
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", args)
	await physics_frames(2)
	if not feel.is_empty():
		Scenes.screen.hero.feel = feel
	var bot := CaveRobot.new(Scenes.screen)
	bot.beaten = await bot.run(self)
	return bot


func _log(bot: CaveRobot) -> String:
	return "\n".join(bot.log.slice(maxi(0, bot.log.size() - 25)))


func test_every_v3_cave_beaten_five_times_without_a_scratch() -> void:
	for f in Paths.level_files("v3"):
		for i in 5:
			var t := Engine.get_physics_frames()
			var bot := await _run({"file": f})
			printerr("    %s run %d: %s, %.0f s, %d hearts" % [f, i + 1, bot.beaten, (Engine.get_physics_frames() - t) / 60.0, Game.hearts])
			check(bot.beaten, "%s: the lode and out\n%s" % [f, _log(bot)])
			check_eq(Game.hearts, 5, "%s: no heart lost" % f)
			if not bot.beaten:
				break


func _without(from: String, to: String, once := false, cave := TAPROOT) -> Dictionary:
	var text := FileAccess.get_file_as_string(Paths.level(cave))
	var cut := text.find("\n\n")
	var grid := text.substr(cut)
	if once:
		var i := grid.find(from)
		grid = grid.substr(0, i) + to + grid.substr(i + 1)
	else:
		grid = grid.replace(from, to)
	return {"text": text.substr(0, cut) + grid}


func _stops(what: String, bot: CaveRobot, x0: int, x1: int) -> void:
	var at := bot.here()
	check(not bot.beaten and at.x >= x0 and at.x <= x1, "%s: stops between columns %d and %d (beaten %s, at %s)\n%s" % [what, x0, x1, bot.beaten, at, _log(bot)])


func test_no_mantle_stops_at_the_first_step() -> void:
	var f := HeroSide.FEEL_3.duplicate()
	f.mantle = 0
	_stops("no mantle", await _run({"file": TAPROOT}, f), 0, 8)


func test_roots_as_rock_stop_at_the_tunnel() -> void:
	_stops("roots made rock", await _run(_without("r", "#")), 9, 26)


func test_no_first_stalactite_stops_in_the_chamber() -> void:
	_stops("no first stalactite", await _run(_without("!", ".", true)), 31, 43)


func test_dam_as_rock_stops_on_the_ledge() -> void:
	_stops("dam made rock", await _run(_without("d", "#")), 53, 61)


## The dry sump can't be jumped, not even with the last coyote frame and a mantle at the far lip.
func test_the_dry_sump_is_too_wide() -> void:
	for late in range(0, 8):
		Scenes.goto("cave", {"file": TAPROOT, "foes": false})
		await physics_frames(3)
		var h: HeroSide = Scenes.screen.hero
		h.set_meta("test", true)
		h.position = Scenes.screen._cell_spot(Vector2i(53, 13))
		await physics_frames(10)
		h.ix = 1.0
		for i in 120:
			await physics_frames(1)
			if h.position.x > 57 * 32.0 + 6.0 or not h.is_on_floor():
				break
		await physics_frames(late)
		h.jump_pressed = true
		h.jump_held = true
		for i in 70:
			await physics_frames(1)
			if h.state == HeroSide.MANTLE or not is_instance_valid(h):
				break
		check(h.state != HeroSide.MANTLE and Scenes.screen.cell_of(h.position).y > 13, "jump %d frames late: got across dry (%s)" % [late, h.position / 32.0])
