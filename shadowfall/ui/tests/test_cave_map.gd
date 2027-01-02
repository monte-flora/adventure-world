extends TestCase
## The lantern's memory (cave_map.gd): only what he has seen, where it lies, where he is; and the game waits for it.

const SYSTEM := "underoak"
const TAPROOT := "v3/01_the_taproot.txt"
const WALK := "v3/u1_the_lampless_walk.txt"


func _enter(file: String, args := {}) -> CaveV3:
	args["file"] = file
	args["foes"] = false
	Scenes.goto("cave", args)
	await physics_frames(3)
	return Scenes.screen


func _press(button: int, key := KEY_NONE) -> void:
	for down in [true, false]:
		var e: InputEvent
		if key != KEY_NONE:
			e = InputEventKey.new()
			e.physical_keycode = key
			e.keycode = key
		else:
			e = InputEventJoypadButton.new()
			e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await frames(2)


func _map() -> CaveMap:
	return Scenes._pause as CaveMap


func _area(m: CaveMap, file: String) -> Dictionary:
	for a in m.areas:
		if a.file == file:
			return a
	return {}


## Every room of every area entered.
func _all_seen() -> void:
	for lf in V3Doors.areas(SYSTEM):
		var known := {}
		for i in V3Veil.rooms_of(lf).size():
			known[str(i)] = true
		Game.flags["seen:" + lf.path] = known


func test_only_rooms_he_has_entered() -> void:
	var cave := await _enter(TAPROOT)
	await _press(JOY_BUTTON_BACK)
	var m := _map()
	check_eq(m.areas.map(func(a): return a.file), [TAPROOT], "one area")
	var a := _area(m, TAPROOT)
	var rooms := V3Veil.rooms_of(cave.level)
	check(not a.cells.is_empty() and a.cells.keys().all(func(c): return rooms[0].box.has_point(c)), "the Mouth and no more")
	check(not a.ends.is_empty() and a.ends.size() < 90, "a way on, faint, and short: %d squares" % a.ends.size())
	check(a.cells.keys().all(func(c): return cave.level.at(c.x, c.y) != "#"), "in its true shape")
	check_eq([a.doors.size(), m.lamps(a).size()], [0, 0], "no door, no lamp")
	Scenes.resume()
	for at in [Vector2i(36, 18), Vector2i(50, 13)]:      # the Great Root, never veiled; then the Well Hollow
		cave.hero.position = cave._cell_spot(at)
		await physics_frames(3)
	m = CaveMap.new(cave)
	a = _area(m, TAPROOT)
	check(a.cells.has(Vector2i(50, 13)) and a.cells.has(Vector2i(36, 15)), "two more rooms, once he has stood in them")
	check(not a.cells.has(Vector2i(37, 101)), "and not the vault")
	m.free()


func test_areas_lie_at_their_doors_and_apart() -> void:
	_all_seen()
	var m := CaveMap.new(await _enter(TAPROOT))
	check_eq(m.areas.size(), 5, "the guardian's hall is not on it")
	var rooms := []                                  # [file, box on the whole map]
	for a in m.areas:
		check(a.lf.setting("map") != "", a.file + ": a `map:` line")
		var lost := []
		for y in a.lf.height:
			for x in a.lf.width:
				if m._open(a.lf, Vector2i(x, y)) and not a.cells.has(Vector2i(x, y)):
					lost.append(Vector2i(x, y))
		check_eq(lost, [], a.file + ": all of it, when he has been everywhere")
		for r in V3Veil.rooms_of(a.lf):
			rooms.append([a.file, Rect2i(r.box.position + a.at, r.box.size)])
	for i in rooms.size():
		for j in i:
			check(rooms[i][0] == rooms[j][0] or not rooms[i][1].intersects(rooms[j][1]), "%s over %s" % [rooms[i], rooms[j]])
	for a in m.areas:
		var near := 0
		for d in a.doors.values():
			var b := _area(m, d.file)
			check(b.doors.has(d.to), "%s door %s: both sides on the map" % [a.file, d.n])
			var off: Vector2i = ((d.box.end + a.at) - (b.doors[d.to].box.end + b.at)).abs()
			if mini(off.x, off.y) <= 3:
				near += 1
		check(near > 0, a.file + ": level with the other side of a door, or right under it")
	m.free()


func test_doors_and_lamps() -> void:
	_all_seen()
	var cave := await _enter(WALK)
	var m := CaveMap.new(cave)
	var a := _area(m, WALK)
	check_eq(["1", "2", "3"].map(func(n): return m.door(a, n)), ["lodes", "open", "lodes"], "no lode yet")
	check_eq(m.door(_area(m, "v3/u2_the_low_hearth.txt"), "2"), "roots", "rooted from the other side")
	check_eq(m.lamps(a), [], "no lamp lit")
	m.free()
	Game.flags["cave_done:" + TAPROOT] = true
	cave.light_niche(Vector2i(42, 9))
	m = CaveMap.new(await _enter(WALK, {"door": "1"}))
	a = _area(m, WALK)
	check_eq(["1", "2", "3"].map(func(n): return m.door(a, n)), ["passed", "open", "lodes"], "one lode, and he came by door 1")
	check_eq(m.lamps(a), [Vector2i(42, 9)], "his lamp")
	m.free()
	m = CaveMap.new(await _enter(TAPROOT))
	check_eq(m.lamps(_area(m, WALK)), [Vector2i(42, 9)], "seen from another area too")
	m.free()


func test_the_marker_is_where_he_stands() -> void:
	_all_seen()
	var cave := await _enter(WALK)
	for at in [Vector2i(10, 12), Vector2i(80, 12)]:
		cave.hero.position = cave._cell_spot(at)
		var m := CaveMap.new(cave)
		check_eq(Vector2i(m.where().floor()), at + Vector2i(112, 8), "the square he is on, on the whole map")
		for whole in [false, true]:
			m.show_whole(whole)
			check(Rect2(Vector2.ZERO, CaveMap.SHEET.size).has_point(m.on_sheet(m.where())), "on the sheet")
		m.free()


func test_opens_and_closes_and_the_cave_waits() -> void:
	var cave := await _enter(TAPROOT)
	for way in [[JOY_BUTTON_BACK, KEY_NONE, JOY_BUTTON_B, KEY_NONE], [JOY_BUTTON_TOUCHPAD, KEY_NONE, JOY_BUTTON_TOUCHPAD, KEY_NONE],
			[JOY_BUTTON_BACK, KEY_NONE, JOY_BUTTON_START, KEY_NONE], [0, KEY_TAB, 0, KEY_ESCAPE], [0, KEY_TAB, 0, KEY_TAB]]:
		await _press(way[0], way[1])
		check(_map() != null and get_tree().paused, "%s: open" % [way])
		var t := cave.clock
		await physics_frames(5)
		check_eq(cave.clock, t, "nothing moves")
		await _press(way[2], way[3])
		check(not Scenes.is_paused() and not get_tree().paused, "%s: back in the cave" % [way])
		await physics_frames(3)
		check(cave.clock > t, "and on it goes")
	_all_seen()
	await _press(JOY_BUTTON_BACK)
	check(not _map().whole, "first the area he is in")
	check_eq(_map()._sheet.get_children().filter(func(c): return c is TextureRect)[0].size, CaveMap.SHEET.size, "the dark edge is as large as the sheet")
	check(Controls.key("map") in _map()._hint.text and "TAB" not in _map()._hint.text, "the button's picture: " + _map()._hint.text)
	await _press(JOY_BUTTON_BACK)
	check(_map() != null and _map().whole, "again: all of it")
	await _press(JOY_BUTTON_BACK)
	check(not Scenes.is_paused(), "again: back")


func test_caves_without_a_system_or_rooms() -> void:
	await _enter("v3/03_the_loomways.txt")
	await _press(JOY_BUTTON_BACK)
	check(_map() != null and _map().areas.size() == 1, "the Loomways: a map of its own")
	Scenes.resume()
	for f in ["v3/04_the_dripping_stair.txt", "v3/guardian_1_vargoth.txt"]:
		await _enter(f)
		await _press(JOY_BUTTON_BACK)
		check(not Scenes.is_paused(), f + ": none, and nothing breaks")
	Scenes.goto("cave", {"text": "format: 3\n######\n#S..E#\n######"})
	await physics_frames(3)
	await _press(JOY_BUTTON_BACK)
	check(not Scenes.is_paused(), "nor in a drawing without a file")


func test_the_button_that_closes_it_does_nothing_in_the_cave() -> void:
	var cave := await _enter(TAPROOT)
	for open: Callable in [func(): await _press(JOY_BUTTON_BACK), func(): Scenes.pause()]:
		await open.call()
		check(Scenes.is_paused(), "up")
		var used := false
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_B
		e.pressed = true
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		for i in 4:                                    # what the Hero reads each frame that the cave runs
			cave.hero._read_input()
			used = used or (not get_tree().paused and cave.hero.interact_pressed)
			await get_tree().physics_frame
		check(not Scenes.is_paused(), "circle closes it")
		check(not used, "and is not pressed in the cave as well")
		e.pressed = false
		Input.parse_input_event(e)
		await physics_frames(2)


func test_the_map_is_told_of_once_after_a_few_rooms() -> void:
	for k in ["climb", "look", "lantern", "sleeper", "strike", "dam", "push", "chest"]:
		Game.flags["learned:" + k] = true
	var cave := await _enter(TAPROOT)
	await physics_frames(40)
	check(cave.hints.now == "", "not in the first room: " + cave.hints.now)
	for i in 3:
		cave.veil._note(i)
	await physics_frames(40)
	check(cave.hints.now == "map" and Controls.key("map") in cave.hints.label.text, "then its button: " + cave.hints.label.text)
	await _press(JOY_BUTTON_BACK)
	await _press(JOY_BUTTON_BACK)
	await physics_frames(5)
	check(V3Hints.learned("map") and cave.hints.now == "", "never again")
