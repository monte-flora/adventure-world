extends TestCase
## The Underoak: Emberhold's caves as one system (v3_doors.gd). Every door has its other side, the robot goes through the
## whole of it and through each door both ways, what his hands did is remembered, and from no door is there a trap.

const SYSTEM := "underoak"
const TAPROOT := "v3/01_the_taproot.txt"
const CELLARS := "v3/02_the_root_cellars.txt"
const VIGIL := "v3/stone_1_the_crumbling_vigil.txt"
const WALK := "v3/u1_the_lampless_walk.txt"
const HEARTH := "v3/u2_the_low_hearth.txt"


func _cave() -> CaveV3:
	return Scenes.screen


func _enter(args: Dictionary) -> CaveV3:
	args["foes"] = args.get("foes", false)
	Scenes.goto("cave", args)
	await physics_frames(3)
	return _cave()


## Every door free: both lodes carried, every knot cut.
func _all_open() -> void:
	for f in [TAPROOT, CELLARS]:
		Game.flags["cave_done:" + f] = true
	for lf in V3Doors.areas(SYSTEM):
		for d in lf.doors().values():
			var ends := ["%s %s" % [lf.path, d.n], "%s %s" % [d.file, d.to]]
			ends.sort()
			Game.flags["door_cut:" + ends[0]] = true


## He goes out by `exit`, with the lode first if `take`. "": he did; else what the robot says.
func _out(exit: String, take := false) -> String:
	for m in _cave().monsters.get_children():
		m.queue_free()
	var bot := CaveRobot.new(_cave())
	bot.exit = exit
	bot.take = take
	var t := Engine.get_physics_frames()
	var from := _cave().file
	var ok: bool = await bot.run(self, 900)
	printerr("    %s, out by %s: %s, %.0f s" % [from.get_file(), exit, ok, (Engine.get_physics_frames() - t) / 60.0])
	if not ok:
		return "\n" + "\n".join(bot.log.slice(-15))
	await physics_frames(V3Doors.Passage.FADE * 2 + 8)
	return ""


# ---------------------------------------------------------------- the files

func test_every_door_has_its_other_side() -> void:
	var n := 0
	for f in Paths.level_files("v3"):
		var lf := LevelFile.load_file(Paths.level(f))
		var doors := lf.doors()
		for k: String in lf.settings:
			if k.begins_with("door ") and k.length() == 6:
				check(doors.has(k[5]), "%s: `%s` has squares in the drawing and a file and a door" % [f, k])
		for c in "123456789":
			check(lf.find(c).is_empty() or doors.has(c), "%s: the squares %s have a `door %s:` line" % [f, c, c])
		for d in doors.values():
			n += 1
			var other := LevelFile.load_file(Paths.level(d.file))
			check_eq(other.error, "", "%s door %s: %s is there" % [f, d.n, d.file])
			var back: Dictionary = other.doors().get(d.to, {})
			check(not back.is_empty() and back.file == f and back.to == d.n, "%s door %s: the other side leads back" % [f, d.n])
			check_eq(other.setting("system"), lf.setting("system"), "one system")
			if back.is_empty():
				continue
			check_eq(back.lodes, d.lodes, "%s door %s: the same lodes on both sides" % [f, d.n])
			check([d.cut, back.cut] in [["", ""], ["here", "far"], ["far", "here"]], "%s door %s: cut from one side" % [f, d.n])
			check_eq(d.cells.size(), d.box.get_area(), "%s door %s: one block of squares" % [f, d.n])
	check(n >= 12, "doors were looked at (%d)" % n)


func test_one_mouth_and_its_side_mouths() -> void:
	var mouths := V3Doors.areas(SYSTEM).filter(func(lf): return lf.setting("mouth") == "yes")
	check_eq(mouths.map(func(lf): return lf.path), [TAPROOT], "one mouth")
	for lf in V3Doors.areas(SYSTEM):
		if lf.setting("mouth") != "":
			check(not lf.find("E").is_empty() and lf.setting("replaces") != "", lf.path + ": a way out, and a Mine on the map")


func test_he_comes_out_of_each_door_onto_his_feet() -> void:
	_all_open()
	for lf in V3Doors.areas(SYSTEM):
		for n in lf.doors():
			var cave := await _enter({"file": lf.path, "door": n})
			var d: Dictionary = cave.doors.list[n]
			check(d.open, "%s %s is open" % [lf.path, n])
			await physics_frames(20)
			check(cave.hero.is_on_floor() and cave.cell_of(cave.hero.position) == cave.doors.front(n), "%s %s: on the floor before it, at %s" % [lf.path, n, cave.hero.position / 32.0])
			for x in range(1, 5):                     # nothing of the area shows behind the door
				var c := Vector2i(d.box.position.x - x if d.side > 0 else d.box.end.x - 1 + x, d.box.end.y - 1)
				check(cave.solid(cave.letter(c)) or c.x < 0 or c.x >= cave.level.width, "%s %s: rock behind it" % [lf.path, n])


# ---------------------------------------------------------------- doors

func test_through_a_door_he_walks_on() -> void:
	_all_open()
	Scenes.goto("cave", {"file": TAPROOT, "door": "1", "foes": false, "mine": Vector2i(69, 58), "land": "home"})
	await physics_frames(3)
	var h := _cave().hero
	h.set_meta("test", true)
	var t := 0
	h.ix = -1.0
	await physics_frames(6)
	h.ix = 1.0
	while _cave().file == TAPROOT and t < 200:
		await physics_frames(1)
		t += 1
	check_eq(_cave().file, WALK, "the Walk, after %d frames" % t)
	check(_cave().hero.velocity.x > 60.0 and _cave().hero.facing == 1, "still walking east")
	check_eq(Scenes.args.get("mine"), Vector2i(69, 58), "the map's Mine goes with him")
	check_eq(_cave().checkpoint, _cave()._cell_spot(Vector2i(2, 12)), "and he would wake at this door")
	_cave().hero.set_meta("test", true)
	_cave().hero.ix = -1.0                            # straight back in, and held: not again, until he has let go
	await physics_frames(60)
	check_eq(_cave().file, WALK, "no to and fro")
	_cave().hero.ix = 1.0
	await physics_frames(30)
	_cave().hero.ix = -1.0
	await physics_frames(60)
	check_eq(_cave().file, TAPROOT, "then back")


func test_shut_until_the_lodes_are_carried() -> void:
	for have in [[], [TAPROOT], ["caves/02_the_vine_garden.txt"], [TAPROOT, CELLARS], [TAPROOT, "caves/01_the_easy_moss_cave.txt"]]:
		Game.reset()
		for f in have:
			Game.flags["cave_done:" + f] = true
		var n := 2 if CELLARS in have else 1 if not have.is_empty() else 0      # (an old name and its new one are one lode)
		check_eq(V3Doors.lodes(SYSTEM), n, "%s: %d" % [have, n])
		var cave := await _enter({"file": WALK})
		check_eq([cave.doors.list["1"].open, cave.doors.list["2"].open, cave.doors.list["3"].open], [n >= 1, true, n >= 2], "%s: the Walk's doors" % [have])
		check(cave.solid(cave.letter(Vector2i(94, 12))) == (n < 2), "and rock in the east one or not")


func test_the_lode_opens_the_school_areas_doors() -> void:
	var cave := await _enter({"file": TAPROOT})
	check(not cave.doors.list["1"].open and not cave.doors.list["2"].open, "both shut")
	cave._take(cave.level.find("*")[0], "*")
	check(cave.doors.list["1"].open and cave.doors.list["2"].open, "both open")


func test_a_rooted_door_is_cut_from_its_own_side() -> void:
	Game.flags["cave_done:" + TAPROOT] = true
	for m in [[CELLARS, "2", "2"], [VIGIL, "2", "3"]]:
		var cave := await _enter({"file": HEARTH})
		check(not cave.doors.list[m[2]].open, "shut from the Hearth")
		for c in cave.doors.list[m[2]].cells:
			cave._strike(c)
		check(not cave.doors.list[m[2]].open, "and no blade opens it there")
		cave = await _enter({"file": m[0]})
		var h := cave.hero
		h.set_meta("test", true)
		h.position = cave._cell_spot(cave.doors.front(m[1]))
		await physics_frames(5)
		h.facing = -1
		h.attack_pressed = true
		await physics_frames(30)
		check(cave.doors.list[m[1]].open, m[0] + ": one stroke opens it")
		cave = await _enter({"file": HEARTH})
		check(cave.doors.list[m[2]].open, "on both sides, for good")


# ---------------------------------------------------------------- memory

const ALL := "format: 3\nname: x\nsystem: test\nneeds: none\n" \
	+ "##############################\n#............................#\n#............Y...............#\n#............Y...............#\n#...........LLL..............#\n#............................#\n#.S.N..T..........wwd........#\n###############tt#####.B######\n###############..#####..,,####\n##############################"


func test_what_his_hands_did_stays_done() -> void:
	var cave := await _enter({"text": ALL})
	cave.light_niche(Vector2i(4, 6))
	cave._take(Vector2i(7, 6), "T")
	cave.break_thin(Vector2i(15, 7))
	cave._clear_rubble(cave.rubble[0])
	cave.webs.cut(Vector2i(13, 2))
	cave.dams[0].t = 1
	await physics_frames(400)
	var grid := cave.grid.duplicate()
	var water := cave.water.keys()
	water.sort()
	var load_y: float = cave.logs[0].position.y
	check(cave.letter(Vector2i(15, 7)) == "." and load_y > 5.0 * 32.0, "all of it was done")
	Game.save()
	Game.from_dict(JSON.parse_string(JSON.stringify(Game.to_dict())))      # as a save brings it back
	cave = await _enter({"text": ALL})
	var now := cave.water.keys()
	now.sort()
	check_eq(cave.grid, grid, "the same squares")
	check_eq(now, water, "the same water")
	check_eq(cave.logs[0].position.y, load_y, "the load lies where it fell")
	check(cave.niches[Vector2i(4, 6)], "the lamp burns")
	check_eq(Game.flags["system:test"].lamp.map(func(v): return int(v)), [4, 6], "and is the last one lit")
	cave.rewind()
	check_eq(cave.grid, grid, "`Back to the last niche` leaves it so")
	Game.reset()
	cave = await _enter({"text": ALL.replace("system: test\n", "")})
	cave.break_thin(Vector2i(15, 7))
	cave = await _enter({"text": ALL.replace("system: test\n", "")})
	check_eq(cave.letter(Vector2i(15, 7)), "t", "a cave of no system is whole again each time, as ever")


func test_the_sexton_he_killed_stays_dead_until_he_leaves_the_system() -> void:
	_all_open()
	var flyers := func() -> int: return _cave().monsters.get_children().filter(func(m): return m is V3Flyer and not m.is_queued_for_deletion()).size()
	await _enter({"file": WALK, "door": "3", "foes": true})
	check_eq(flyers.call(), 1, "one over the east gap")
	_cave().buried[Vector2i(77, 8)] = true
	_cave().pass_door("3")
	await physics_frames(40)
	_cave().pass_door("1")
	await physics_frames(40)
	check_eq(_cave().file, WALK, "back in the Walk")
	check_eq(flyers.call(), 0, "still dead")
	await _enter({"file": WALK, "door": "3", "foes": true})
	check_eq(flyers.call(), 1, "another visit: there again")


# ---------------------------------------------------------------- the map, and coming back

func test_climb_out_and_back_to_the_last_lamp() -> void:
	_all_open()
	Scenes.goto("overworld")
	await physics_frames(2)
	var mine: Vector2i = Scenes.screen.world.cave_of.find_key("caves/01_the_easy_moss_cave.txt")
	Scenes.screen._arrive(mine)
	await physics_frames(3)
	check_eq(_cave().file, TAPROOT, "in by the mouth")
	check_eq(_cave().checkpoint, _cave()._cell_spot(_cave().level.start()), "no lamp lit yet: at the start")
	await _enter(V3Doors.from_the_map(Scenes.args).merged({"file": WALK, "door": "1"}, true))
	_cave().light_niche(Vector2i(42, 9))
	_cave().pass_door("3")
	await physics_frames(40)
	check_eq(_cave().file, VIGIL, "on into the Vigil, no lamp lit there")
	Scenes.pause()
	var rows: Array = Scenes._pause.rows
	Scenes._pause.show_tab(1)
	rows = Scenes._pause.rows.filter(func(r): return r.text == "Climb out")
	check_eq(rows.size(), 1, "`Climb out` in the pause menu")
	rows[0].ok.call()
	await physics_frames(3)
	check_eq(Scenes.current, "overworld", "out")
	check(Vector2(Scenes.screen.hero.cell() - mine).length() < 1.5, "by the mouth, at %s" % Scenes.screen.hero.cell())
	Scenes.screen._arrive(mine)
	await physics_frames(3)
	check_eq([_cave().file, _cave().cell_of(_cave().hero.position)], [WALK, Vector2i(42, 9)], "and in again: at the last lamp he lit")


func test_side_mouths_open_from_inside() -> void:
	Game.flags["cave_done:" + TAPROOT] = true
	for m in [[CELLARS, "caves/02_the_vine_garden.txt"], [VIGIL, "stone/1_the_crumbling_vigil.txt"]]:
		check_eq(CaveV3.shut_by(m[1]), PackedStringArray(["caves/01_the_easy_moss_cave.txt"]), m[0] + ": rooted, and it names the mouth")
		await _enter({"file": m[0], "door": "1"})
		_cave().leave()
		await physics_frames(3)
		var mine: Vector2i = Scenes.screen.world.cave_of.find_key(m[1])
		check(Vector2(Scenes.screen.hero.cell() - mine).length() < 1.5, "out by its own Mine")
		check(CaveV3.shut_by(m[1]).is_empty(), "which is open now")
		Scenes.screen._arrive(mine)
		await physics_frames(20)
		check_eq(_cave().file, m[0], "and in again")
		var e: Vector2i = _cave().level.find("E")[-1]
		check(absi(_cave().cell_of(_cave().hero.position).x - e.x) <= 1 and _cave().hero.is_on_floor(), "by the way out, at %s" % _cave().cell_of(_cave().hero.position))


func test_he_wakes_in_the_area_he_died_in() -> void:
	_all_open()
	for lf in V3Doors.areas(SYSTEM):
		if lf.doors().is_empty():
			continue
		await _enter({"file": lf.path, "door": lf.doors().keys()[-1]})
		_cave().hero.set_meta("test", true)
		var at := _cave().checkpoint
		for lamp: Vector2i in _cave().niches:
			Game.gold = 50
			Game.flags["assist_keep_gold"] = false
			_cave().hero.position = _cave()._cell_spot(lamp)
			_cave()._wake_at_checkpoint()
			check_eq([_cave().file, _cave().hero.position], [lf.path, at], "%s: he wakes at the door he came by, or the last lamp" % lf.path)
			check_eq(Vitals.lost_light().get("where", {}).get("file"), lf.path, "the Lost Light waits in this area")
			_cave().light_niche(lamp)
			at = _cave().checkpoint


# ---------------------------------------------------------------- saves from before the caves were one

## Nothing is lost, the doors whose lodes he has are open, and every Mine he could go into lets him in.
func test_old_saves_open_well() -> void:
	var t := "caves/01_the_easy_moss_cave.txt"
	var c := "caves/02_the_vine_garden.txt"
	var v := "stone/1_the_crumbling_vigil.txt"
	for m in [["nothing done", [], []], ["the Taproot", [TAPROOT], []], ["its old name", [t], []], ["the Cellars first", [CELLARS], []],
			["both", [TAPROOT, c], []], ["all, with the Dawnstone", [TAPROOT, CELLARS, VIGIL], ["dawn"]], ["the Dawnstone alone", [VIGIL], ["dawn"]],
			["Vargoth met", [TAPROOT, CELLARS], [], true]]:
		var flags := {"assist_keep_gold": true, "ore_taken:%s:36,8" % TAPROOT: true, "main_home": 1}
		for f in m[1]:
			flags["cave_done:" + f] = true
		if m.size() > 3:
			flags["guardian_met:vargoth"] = true
		var old := {"version": 1, "stones": m[2], "gloom": 0.2, "hearts": 4, "max_hearts": 6, "gold": 77, "flags": flags, "play_seconds": 900.0}
		Game.from_dict(JSON.parse_string(JSON.stringify(old)))
		for f in flags:
			check(Game.flags.has(f), "%s: %s is kept" % [m[0], f])
		check_eq([Game.stones, Game.gold, Game.max_hearts], [m[2], 77, 6], "%s: stones, gold and hearts" % m[0])
		var n := (1 if TAPROOT in m[1] or t in m[1] else 0) + (1 if CELLARS in m[1] or c in m[1] else 0)
		check_eq(V3Doors.lodes(SYSTEM), n, "%s: %d lodes" % [m[0], n])
		for lf in V3Doors.areas(SYSTEM):
			var cave := await _enter({"file": lf.path})
			for d in cave.doors.list.values():
				check_eq(d.open, d.cut == "" and d.lodes <= n, "%s: %s door %s" % [m[0], lf.path, d.n])
		check(CaveV3.shut_by(t).is_empty(), m[0] + ": the mouth is open")
		for side in [[CELLARS, c], [VIGIL, v]]:
			var was_in: bool = side[0] in m[1] or side[1] in m[1] or side[0] == VIGIL and m.size() > 3
			check_eq(CaveV3.shut_by(side[1]).is_empty(), was_in, "%s: %s" % [m[0], side[0]])


## A save from before the walls grew (2027-01-02): its last lamp stands on another square now. He wakes at it, on his feet, and what he had done is done.
func test_a_save_from_before_the_walls_grew() -> void:
	for m: Array in [[TAPROOT, Vector2i(66, 79), Vector2i(81, 79)], [CELLARS, Vector2i(77, 46), Vector2i(113, 46)], [VIGIL, Vector2i(93, 37), Vector2i(111, 37)], [TAPROOT, Vector2i(19, 82), Vector2i(19, 82)]]:
		var area := {"lamp %d,%d" % [m[1].x, m[1].y]: true, "door 1": true, "name": true}
		var flags := {"area:" + m[0]: area, "system:underoak": {"area": m[0], "lamp": [m[1].x, m[1].y]}, "seen:" + m[0]: {"0": true, "3": true},
			"chest_opened:%s:1" % m[0]: true, "ore_taken:" + m[0]: true}
		Game.from_dict(JSON.parse_string(JSON.stringify({"version": 1, "stones": [], "gloom": 0.2, "hearts": 5, "max_hearts": 5, "gold": 7, "flags": flags, "play_seconds": 900.0})))
		var a := V3Doors.from_the_map({"file": TAPROOT})
		check_eq([a.file, a.lamp], [m[0], m[2]], "the map lets him in at that lamp")
		a["foes"] = false
		var cave := await _enter(a)
		await physics_frames(20)
		check_eq([cave.cell_of(cave.hero.position), cave.hero.is_on_floor()], [m[2], true], "%s: he wakes at it, on his feet" % m[0])
		check(cave.niches[m[2]] and V3Doors.lamp_known(m[0], cave.level, m[2]), "and it burns")
		check_eq(cave.niches.values().count(true), 1, "no other does")
		check(cave.chests[cave.level.find("C")[0]], "its first chest is still open")
		check(cave.level.find("s").is_empty() or cave.letter(cave.level.find("s")[0]) == ".", "its sun ore still taken")
		check_eq(Game.flags["seen:" + m[0]].has("3"), true, "the map still knows his rooms")
	for lf in V3Doors.areas(SYSTEM):                 # each moved lamp is named, and no old square is another lamp's new one
		var were := V3Doors.lamps_were(lf)
		for now: Vector2i in were:
			check(lf.at(now.x, now.y) == "N" and lf.at(were[now].x, were[now].y) != "N", "%s: a lamp stands at %s, none at %s" % [lf.path, now, were[now]])


# ---------------------------------------------------------------- the robot

## New journey, foes out: mouth, lode, the Walk, the Cellars and their lode, the Walk, the Vigil, the boss's door, and out.
func test_from_the_mouth_to_the_boss_and_out() -> void:
	Scenes.goto("cave", {"file": TAPROOT, "foes": false, "guardian": false})
	await physics_frames(3)
	for leg in [["1", true], ["2", false], ["1", true], ["3", false]]:
		var said := await _out(leg[0], leg[1])
		check_eq(said, "", "%s by %s" % [_cave().file, leg[0]])
		if said != "":
			return
	check_eq(_cave().file, VIGIL, "both lodes: the Vigil")
	check_eq(await _out("E", true), "", "the Stone's place, and the Beacon")
	check_eq(Scenes.current, "overworld", "out")


## In by each door and out by the next, round and round: so each is used both ways.
func test_each_door_both_ways() -> void:
	_all_open()
	for lf in V3Doors.areas(SYSTEM):
		var ways := lf.doors().keys()
		if lf.setting("mouth") != "":
			ways.append("E")
		for i in ways.size():
			var to: String = ways[(i + 1) % ways.size()]
			var args := {"file": lf.path, "guardian": false}
			if ways[i] != "E":
				args["door"] = ways[i]
			elif lf.setting("mouth") == "side":
				args["side"] = true
			await _enter(args)
			check_eq(await _out(to), "", "%s: in by %s, out by %s" % [lf.path, ways[i], to])
			if to != "E":
				check_eq([_cave().file, str(Scenes.args.get("door"))], [lf.doors()[to].file, lf.doors()[to].to], "he comes out of its other side")
			else:
				check_eq(Scenes.current, "overworld", "on the map")


## No trap in what is remembered: with everything his hands can do already done, and the lode still there, he gets it and gets out.
func test_with_everything_done_before_he_still_gets_through() -> void:
	for m in [[TAPROOT, ""], [CELLARS, "1"], [VIGIL, "1"]]:
		Game.reset()
		_all_open()
		Game.flags.erase("cave_done:" + m[0])
		var cave := await _enter({"file": m[0], "door": m[1], "guardian": false} if m[1] != "" else {"file": m[0], "guardian": false})
		var all := {}
		for what in [["dam", cave.dams], ["thin", cave.thin], ["rubble", cave.rubble]]:
			for i in what[1].size():
				all["%s %d" % [what[0], i]] = true
		for i in cave.knots.size():
			Game.flags["knot_cut:%s:%d" % [m[0], i + 1]] = true
		Game.flags["area:" + m[0]] = all
		await _enter({"file": m[0], "door": m[1], "guardian": false} if m[1] != "" else {"file": m[0], "guardian": false})
		check_eq(await _out("E", true), "", m[0])


## In by the Beacon with no lamp lit (an old save), and west: down the gulf's near side (each run of the robot does that part), then from its foot to the Walk.
func test_from_the_beacon_west_with_no_lamp_lit() -> void:
	_all_open()
	var cave := await _enter({"file": VIGIL, "side": true, "guardian": false})
	cave.hero.position = cave._cell_spot(Vector2i(112, 27))
	await physics_frames(20)
	check_eq(await _out("1"), "", "out by the first door")
