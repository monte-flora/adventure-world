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


func test_every_v3_cave_beaten_twice_without_a_scratch() -> void:
	for f in Paths.level_files("v3"):
		if "guardian_" in f:                           # a fight: GuardianBot's (test_guardian_vargoth.gd)
			continue
		for i in 2:                                    # the same every time (5 of 5 on 2026-12-31): twice shows a second visit works
			var t := Engine.get_physics_frames()
			var bot := await _run({"file": f})
			printerr("    %s run %d: %s, %.0f s, %d hearts" % [f, i + 1, bot.beaten, (Engine.get_physics_frames() - t) / 60.0, Game.hearts])
			check(bot.beaten, "%s: the lode and out\n%s" % [f, _log(bot)])
			check_eq(Game.hearts, 5, "%s: no heart lost" % f)
			if not bot.beaten:
				break


## The Taproot's text with one square written over ("at"), or every `from` made `to`.
func _changed(change: Callable) -> Dictionary:
	var text := FileAccess.get_file_as_string(Paths.level(TAPROOT))
	var cut := text.find("\n\n") + 2
	var rows := text.substr(cut).strip_edges().split("\n")
	change.call(rows)
	return {"text": text.substr(0, cut) + "\n".join(rows)}


func _without(from: String, to: String) -> Dictionary:
	return _changed(func(rows): for i in rows.size(): rows[i] = rows[i].replace(from, to))


func _square(cells: Array, to: String) -> Dictionary:
	return _changed(func(rows): for c in cells: rows[c.y][c.x] = to)


func _stops(what: String, bot: CaveRobot, x0: int, x1: int, y0 := 0, y1 := 99) -> void:
	var at := bot.here()
	check(not bot.beaten and Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1).has_point(at),
		"%s: stops in columns %d to %d, rows %d to %d (beaten %s, at %s)\n%s" % [what, x0, x1, y0, y1, bot.beaten, at, _log(bot)])


func test_no_mantle_stops_at_the_first_step() -> void:
	var f := HeroSide.FEEL_3.duplicate()
	f.mantle = 0
	_stops("no mantle", await _run({"file": TAPROOT}, f), 0, 8)


func test_roots_as_rock_stop_at_the_tunnel() -> void:
	_stops("roots made rock", await _run(_without("r", "#")), 9, 30, 0, 18)


## The great root comes down far enough to jump for: nobody has to find the loose stone first (user, 2026-12-31).
func test_the_great_root_needs_no_stone_to_stand_on() -> void:
	var bot := await _run(_square([Vector2i(36, 3)], "."))
	check(bot.beaten, "no first stalactite: still beaten\n" + _log(bot))


func test_dam_as_rock_stops_at_the_well_hollow() -> void:
	_stops("dam made rock", await _run(_without("d", "#")), 53, 74, 0, 21)


func test_no_stone_over_the_hall_stops_before_the_trench() -> void:
	_stops("no first stone in the hall", await _run(_square([Vector2i(72, 26)], ".")), 71, 81)


func test_the_lid_as_rock_stops_under_the_first_pit() -> void:
	_stops("the lid made rock", await _run(_square([Vector2i(16, 19), Vector2i(17, 19)], "#")), 16, 28, 20)


## Dry, you can climb about in the hollow, but the east shelf is out of reach: not from the island, not from the
## step under it, not even with the last coyote frame, the well rope or a pull-up at the far lip.
func test_the_dry_hollow_is_too_wide() -> void:
	for from: Vector2i in [Vector2i(65, 15), Vector2i(68, 18)]:
		var edge := 68.0 if from.y == 15 else 70.0
		for late in range(0, 8):
			Scenes.goto("cave", {"file": TAPROOT, "foes": false})
			await physics_frames(3)
			var h: HeroSide = Scenes.screen.hero
			h.set_meta("test", true)
			h.position = Scenes.screen._cell_spot(from)
			await physics_frames(10)
			h.ix = 1.0
			for i in 120:
				await physics_frames(1)
				if h.position.x > edge * 32.0 + 6.0 or not h.is_on_floor():
					break
			await physics_frames(late)
			h.jump_pressed = true
			h.jump_held = true
			for i in 70:
				await physics_frames(1)
				if h.state in [HeroSide.MANTLE, HeroSide.ROPE] or not is_instance_valid(h):
					break
			var at: Vector2i = Scenes.screen.cell_of(h.position)
			check(at.x < 75 and h.state not in [HeroSide.MANTLE, HeroSide.ROPE], "from %s, %d frames late: got across dry (%s)" % [from, late, h.position / 32.0])


## Fall into any of the three waters near a bank: out again. Do nothing at all: he floats, and nothing is lost.
func test_every_water_lets_you_out() -> void:
	for spot: Array in [[Vector2i(23, 30), 1.0, 5], [Vector2i(43, 30), 1.0, 5], [Vector2i(35, 30), 1.0, 5], [Vector2i(23, 30), 0.0, 5]]:
		Game.max_hearts = 5
		Game.hearts = 5
		Scenes.goto("cave", {"file": TAPROOT, "foes": false})
		await physics_frames(3)
		var cave: CaveV3 = Scenes.screen
		var h: HeroSide = cave.hero
		h.set_meta("test", true)
		h.position = cave._cell_spot(Vector2i(27, 29) if spot[0].x < 30 else Vector2i(47, 29))
		await physics_frames(20)
		h.position = cave._cell_spot(spot[0])
		h.jump_held = true
		h.ix = spot[1]
		h.iy = -1.0                                    # UP: roots that hang to the water are taken hold of
		var out := false
		for i in 200:
			await physics_frames(1)
			if h.state == HeroSide.CLIMB or (h.is_on_floor() and not cave.deep(h) and h.state == HeroSide.NORMAL):
				out = true
				break
		if spot[1] == 0.0:
			out = cave.deep(h) and not cave.under(h)
		check(out and Game.hearts >= spot[2], "from %s: out %s, %d hearts, at %s" % [spot[0], out, Game.hearts, h.position / 32.0])
