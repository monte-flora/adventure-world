extends TestCase
## Every file in levels/v3 can be finished, on real physics, by buttons alone: a cave with foes left out and no heart lost,
## then again with its foes in; a guardian's hall by winning the fight. A new file is picked up by itself. And each mechanic of The Taproot is needed: take one away and it stops at that beat.

const TAPROOT := "v3/01_the_taproot.txt"


func _run(args: Dictionary, feel := {}, dives := true) -> CaveRobot:
	args["foes"] = false
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", args)
	await physics_frames(2)
	if not feel.is_empty():
		Scenes.screen.hero.feel = feel
	var bot := CaveRobot.new(Scenes.screen)
	bot.v3.dives = dives
	bot.beaten = await bot.run(self)
	return bot


## Hearts lost since, one by one: a lantern shrine fills them up again, so what is left at the end says little.
class Losses:
	var n := 0
	var _last := Game.hearts
	func _init() -> void:
		Game.changed.connect(_look)
	func _look() -> void:
		n += maxi(0, _last - Game.hearts)
		_last = Game.hearts


func _log(bot: CaveRobot) -> String:
	return "\n".join(bot.log.slice(maxi(0, bot.log.size() - 25)))


func test_every_v3_file_can_be_finished() -> void:
	var files := Paths.level_files("v3")
	check(files.size() >= 4, "the caves are found (%d)" % files.size())
	for f in files:
		Game.reset()
		CaveV3.lend_powers(f)
		_open_doors(f)
		Game.max_hearts = 5
		Game.hearts = 5
		if "guardian_" in f:
			await _finish_hall(f)
			continue
		var t := Engine.get_physics_frames()
		var lost := Losses.new()
		var bot := await _run({"file": f})
		printerr("    %s: %s, %.0f s, %d hearts lost, longest wait %.0f s" % [f, bot.beaten, (Engine.get_physics_frames() - t) / 60.0, lost.n, bot.longest_wait / 60.0])
		check(bot.beaten, "%s: the lode and out\n%s" % [f, _log(bot)])
		check_eq(lost.n, 0, "%s: no heart lost" % f)
		if bot.beaten:
			await _finish_with_foes(f)


## An area with neither lode nor way out of its own (v3_doors.gd): as he finds it with the lodes of the others.
func _open_doors(f: String) -> void:
	var lf := LevelFile.load_file(Paths.level(f))
	if lf.find("*").is_empty() and lf.setting("stone") == "":
		for other in V3Doors.areas(lf.setting("system")):
			Game.flags["cave_done:" + other.path] = other.setting("stone") == ""


## As if for the first time, its foes in, hearts to spare: can he fight his way through?
func _finish_with_foes(f: String) -> void:
	Game.reset()
	CaveV3.lend_powers(f)
	_open_doors(f)
	Game.max_hearts = 99
	Game.hearts = 99
	Scenes.goto("cave", {"file": f, "guardian": false})
	await physics_frames(2)
	var t := Engine.get_physics_frames()
	var bot := PlayRobot.new(Scenes.screen, KidHands.new("route", 1))
	var lost := Losses.new()
	V3Flyer.bumps = 0
	var ok := await bot.run(self, 600)
	printerr("    %s, foes in: %s, %.0f s, %d hearts lost, %d bumps, longest wait %.0f s" % [f, ok, (Engine.get_physics_frames() - t) / 60.0, lost.n, V3Flyer.bumps, bot.longest_wait / 60.0])
	check(ok, "%s: the lode and out, foes in\n%s" % [f, _log(bot)])


func _finish_hall(f: String) -> void:
	Scenes.goto("cave", {"file": f})
	await physics_frames(2)
	var bot := GuardianBot.new(Scenes.screen, {"site": "east"})
	check(await bot.run(self), "%s: he is beaten and the Stone taken (his strength %d)" % [f, bot.g.hp])


## Nowhere to go: it gives up after a minute, not after ten.
func test_the_robot_gives_up_when_nothing_is_new() -> void:
	Scenes.goto("cave", {"text": "theme: stone\n##########\n#........#\n#S......E#\n##########"})
	await physics_frames(2)
	var bot := CaveRobot.new(Scenes.screen)
	bot._tc = self
	var n := 0
	while not bot._done() and n < 5000:
		await bot._frames()
		n += 1
	check(bot.stalled and absi(n - CaveRobot.PATIENCE) < 60, "gave up after %d frames" % n)
	check(not await bot.run(self), "and that is no win")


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
	_stops("roots made rock", await _run(_without("r", "#")), 9, 39, 0, 18)


## The great root comes down far enough to jump for: nobody has to find the loose stone first (user, 2026-12-31).
func test_the_great_root_needs_no_stone_to_stand_on() -> void:
	var bot := await _run(_square([Vector2i(45, 3)], "."))
	check(bot.beaten, "no first stalactite: still beaten\n" + _log(bot))


func test_dam_as_rock_stops_at_the_well_hollow() -> void:
	_stops("dam made rock", await _run(_without("d", "#")), 62, 83, 0, 21)


func test_no_stone_over_the_hall_stops_before_the_trench() -> void:
	_stops("no first stone in the hall", await _run(_square([Vector2i(81, 26)], ".")), 62, 127, 0, 66)


func test_the_lid_as_rock_stops_under_the_first_pit() -> void:
	_stops("the lid made rock", await _run(_square([Vector2i(16, 19), Vector2i(17, 19)], "#")), 16, 28, 20)


# ---- under the water: each thing down there is needed too

func test_without_diving_it_stops_over_the_throat() -> void:
	_stops("no dive", await _run({"file": TAPROOT}, {}, false), 39, 66, 21, 73)


func test_the_curtain_as_rock_stops_in_the_last_camp() -> void:
	_stops("the camp's curtain made rock", await _run(_square(_box(87, 88, 75, 79), "#")), 77, 86, 75, 82)


## (The robot goes back as far as the camp to look for another way.)
func test_the_lode_plugs_the_only_way_west() -> void:
	_stops("a rock where the lode is, the lode behind it", await _run(_changed(func(rows):
		rows[101][37] = "#"
		rows[97][30] = "*")), 36, 95, 75, 104)


func test_the_risers_roots_as_rock_stop_at_the_west_bell() -> void:
	_stops("the riser's roots made rock", await _run(_square(_box(27, 28, 91, 92), "#")), 28, 95, 75, 104)


## (He reaches the last bank, then goes back as far as the camp to look for another way.)
func test_the_last_roots_as_rock_stop_at_the_last_bank() -> void:
	var bot := await _run(_square(_box(23, 24, 82, 83), "#"))
	_stops("the chimney's roots made rock", bot, 5, 95, 75, 104)
	check(not bot._has("*"), "with the lode in hand")


## The roots under water (the user, 2026-12-31: a lantern down there is weird): it can't be raised in a dive, and they let go
## by themselves once the light is taken. Until then the chimney is shut from above: he is never let in at the back.
func test_the_drowned_roots_let_go_when_the_light_is_taken() -> void:
	Scenes.goto("cave", {"file": TAPROOT, "foes": false})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	var h: HeroSide = cave.hero
	h.position = cave._cell_spot(Vector2i(23, 80))
	h.diving = true
	h.tool_held = true
	h.set_meta("test", true)
	for i in 90:
		h.tool_held = true
		h.iy = 1.0
		await physics_frames(1)
	check(h.diving, "he is under water")
	check_eq(h.raised, 0.0, "no lantern goes up under water")
	var wet := cave.roots.filter(func(r): return cave.drowned(r))
	check_eq(wet.size(), 2, "the riser and the chimney")
	check(wet.all(func(r): return cave.letter(r.cells[0]) == "r" and r.open == 0.0), "both shut before")
	cave.set_letter(cave.level.find("*")[0], ".")
	await physics_frames(CaveV3.ROOT_OPEN + 5)
	check(wet.all(func(r): return cave.letter(r.cells[0]) == "."), "both let go")
	await physics_frames(CaveV3.ROOT_DARK + CaveV3.ROOT_CREEP + 10)
	check(wet.all(func(r): return cave.letter(r.cells[0]) == "."), "and stay open in the dark")


## From wherever he can stand, float or hang: a way to the lode, and once it is his, a way out (roots drawn back, the water up, a stub in each pit).
func test_no_place_in_the_taproot_is_a_trap() -> void:
	for taken in [false, true]:
		for cut in [false, true]:
			await _no_trap(taken, cut)


func _no_trap(taken: bool, cut: bool) -> void:
	Scenes.goto("cave", {"file": TAPROOT, "foes": false})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	for d in cave.dams:
		d.hits = CaveV3.DAM_HITS
		d.t = 1
	await physics_frames(900)
	for s in cave.stones.duplicate():
		if s.cell.y > 20 and s.cell.y < 28 and s.cell.x > 69:            # the hall's trench
			var y: int = s.cell.y
			while not cave.solid(cave.letter(Vector2i(s.cell.x, y + 1))):
				y += 1
			cave.set_letter(s.cell, ".")
			cave.set_letter(Vector2i(s.cell.x, y), "q")
	for r in cave.roots:
		if taken or not cave.drowned(r):
			cave._root_letters(r, ".")
	if taken:
		cave.set_letter(cave.level.find("*")[0], ".")
	if cut:
		for k in cave.knots:
			cave._untie(k)
	var v := CaveRobot.new(cave).v3
	var back := {}
	var places := []
	var near := v._reachable()                       # before the lode: only where he can get to at all
	for y in cave.level.height:
		for x in cave.level.width:
			var p := Vector2i(x, y)
			if not cave.solid(cave.letter(p)) and (v.lands(p) or v._root(p) or v.floats(p)) and (taken or near.has(p)):
				places.append(p)
				for m in v.moves(p):
					back[m[1]] = back.get(m[1], []) + [p]
	var out: Vector2i = cave.level.find("E")[0]
	var ok := {out: true, out + Vector2i.RIGHT: true}
	if not taken:
		ok = {}
		for c in v.wet_beside(cave.level.find("*")[0]):
			ok[c] = true
	for k in cave.knots:                            # one stroke from beside it, and he is in the cave with the knot cut: looked at by itself
		for c: Vector2i in k.cells if not cut else []:
			for x in [-1, 1]:
				if c.y == cave.knot_foot(k).y:
					ok[c + Vector2i(x, 0)] = true
					ok[c + Vector2i(x, 1)] = true
	var next := ok.keys()
	while not next.is_empty():
		for p in back.get(next.pop_front(), []):
			if not ok.has(p):
				ok[p] = true
				next.append(p)
	printerr("    light %s, knots %s: %d places" % ["taken" if taken else "there", "cut" if cut else "uncut", places.size()])
	check(places.size() > 450, "%d places looked at" % places.size())
	check_eq(places.filter(func(p): return not ok.has(p)), [], "no way %s from here" % ("out" if taken else "to the lode"))


## In at the bottom of the lid (the short cut of the built cave): down the climb as far as its pool, and no further than the roots under it.
func test_no_way_down_from_the_low_hall() -> void:
	Scenes.goto("cave", {"file": TAPROOT, "foes": false})
	await physics_frames(3)
	var bot := CaveRobot.new(Scenes.screen)
	Scenes.screen.hero.position = Scenes.screen._cell_spot(Vector2i(23, 29))
	await physics_frames(20)
	var ways := bot.v3._reachable()
	check(ways.has(Vector2i(24, 72)), "the stair pool is in reach")
	check(not ways.keys().any(func(c): return c.y > 83), "and nothing under its roots")


## Out of breath: one heart, and he stands on the last bank. Every place he can float has a way out within a dive.
func test_out_of_breath_puts_him_on_the_last_bank() -> void:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": TAPROOT, "foes": false})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	var h: HeroSide = cave.hero
	h.set_meta("test", true)
	h.position = cave._cell_spot(Vector2i(65, 90))
	await physics_frames(20)
	h.position = Vector2(45, 100) * 32.0
	cave.breath.air = 0.2
	h.iy = 1.0
	await physics_frames(40)
	h.iy = 0.0
	check_eq(Game.hearts, 4, "one heart")
	var at := cave.cell_of(h.position)
	check(at.x in [64, 65, 66] and at.y in [89, 90], "back on the east bell's bank (%s)" % at)


func test_every_pocket_of_air_has_a_way_out() -> void:
	Scenes.goto("cave", {"file": TAPROOT, "foes": false})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	var bot := CaveRobot.new(cave)
	var n := 0
	for w: Vector2i in cave.water:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var beside := cave.letter(w + d)
			check(w.y < 25 or cave.water.has(w + d) or cave.solid(beside), "no water stands beside or over air (%s)" % w)
		if bot.v3.floats(w) and w.y > 73:
			n += 1
			check(not bot.v3.moves(w).is_empty(), "a way on from %s" % w)
	check(n > 20, "there is air down there (%d)" % n)


func _box(x0: int, x1: int, y0: int, y1: int) -> Array:
	var out := []
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			out.append(Vector2i(x, y))
	return out


## Dry, you can climb about in the hollow, but the east shelf is out of reach: not from the island, not from the
## step under it, not even with the last coyote frame, the well rope or a pull-up at the far lip.
func test_the_dry_hollow_is_too_wide() -> void:
	for from: Vector2i in [Vector2i(74, 15), Vector2i(77, 18)]:
		var edge := 77.0 if from.y == 15 else 79.0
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
			check(at.x < 84 and h.state not in [HeroSide.MANTLE, HeroSide.ROPE], "from %s, %d frames late: got across dry (%s)" % [from, late, h.position / 32.0])


## Fall into any of the three waters near a bank: out again. Do nothing at all: he floats, and nothing is lost.
func test_every_water_lets_you_out() -> void:
	for spot: Array in [[Vector2i(23, 72), 1.0, 5], [Vector2i(52, 72), -1.0, 5], [Vector2i(44, 72), 1.0, 5], [Vector2i(23, 72), 0.0, 5]]:
		Game.max_hearts = 5
		Game.hearts = 5
		Scenes.goto("cave", {"file": TAPROOT, "foes": false})
		await physics_frames(3)
		var cave: CaveV3 = Scenes.screen
		var h: HeroSide = cave.hero
		h.set_meta("test", true)
		h.position = cave._cell_spot(Vector2i(26, 71) if spot[0].x < 30 else Vector2i(50, 65))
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
			out = h.state == HeroSide.CLIMB or (cave.deep(h) and not cave.under(h))      # he floats, or has the roots that hang there
		check(out and Game.hearts >= spot[2], "from %s: out %s, %d hearts, at %s" % [spot[0], out, Game.hearts, h.position / 32.0])
