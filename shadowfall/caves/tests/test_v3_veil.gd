extends TestCase
## No peeking (v3_veil.gd): a room he has not been in is dark until he steps in, and never one he has to see to jump.


func _with_rooms() -> Array:
	return Array(Paths.level_files("v3")).filter(func(f): return not V3Veil.rooms_of(LevelFile.load_file(Paths.level(f))).is_empty())


func _enter(args: Dictionary) -> CaveV3:
	args["foes"] = args.get("foes", false)
	Scenes.goto("cave", args)
	await physics_frames(3)
	return Scenes.screen


func test_every_square_of_air_is_in_a_room() -> void:
	check(_with_rooms().size() >= 5, "areas with rooms: %s" % [_with_rooms()])
	for f in _with_rooms():
		var lf := LevelFile.load_file(Paths.level(f))
		var rooms := V3Veil.rooms_of(lf)
		var bare := []
		for y in lf.height:
			for x in lf.width:
				if lf.at(x, y) != "#" and not rooms.any(func(r): return r.box.has_point(Vector2i(x, y))):
					bare.append(Vector2i(x, y))
		check_eq(bare, [], f + ": nobody's squares")


## Wherever he stands, with only the rooms he stands in entered: where a jump, a leap or a drop can take him, he sees.
func test_no_landing_is_behind_the_veil() -> void:
	for f in _with_rooms():
		Game.reset()
		CaveV3.lend_powers(f)
		var cave := await _enter({"file": f})
		for r in cave.roots:
			cave._root_letters(r, ".")
		for k in cave.knots:
			cave._untie(k)
		var v := CaveRobot.new(cave).v3
		var n := 0
		var blind := {}
		for y in cave.level.height:
			for x in cave.level.width:
				var p := Vector2i(x, y)
				if cave.solid(cave.letter(p)) or not (v.lands(p) or v._root(p)):
					continue
				var mine: Array = cave.veil.rooms.filter(func(r): return r.box.has_point(p))
				for m in v.moves(p):
					if m[0] in ["walk", "climb"] or cave.water.has(m[1]):
						continue
					n += 1
					if not mine.any(func(r): return r.squares.has(m[1])):
						var k := "%s: %s" % ["/".join(mine.map(func(r): return r.name)), "/".join(cave.veil.rooms.filter(func(r): return r.box.has_point(m[1])).map(func(r): return r.name))]
						blind[k] = blind.get(k, []) + ["%s %s>%s" % [m[0], p, m[1]]]
		check(n > 20 and blind.is_empty(), "%s: %d jumps and drops looked at, blind: %s" % [f, n, "\n" + "\n".join(blind.keys().map(func(k): return "%s  %d %s" % [k, blind[k].size(), blind[k].slice(0, 3)]))])


func test_it_lifts_when_he_steps_in_and_stays_off() -> void:
	var f := "v3/u1_the_lampless_walk.txt"
	var cave := await _enter({"file": f, "foes": true})
	var sexton: Node2D = cave.monsters.get_children().filter(func(m): return m is V3Flyer)[0]
	var was := sexton.position
	check(not cave.veil.hides(Vector2i(20, 12)), "he sees the hall he is in")
	check(cave.veil.hides(Vector2i(45, 8)) and cave.veil.hides(Vector2i(75, 12)), "and not the two behind it")
	check(cave.veil.hides(Vector2i(48, 2)) and cave.veil.hides(Vector2i(60, 17)), "nor their rock")
	await physics_frames(60)
	check_eq(sexton.position, was, "what is in the dark waits")
	cave.hero.position = cave._cell_spot(Vector2i(68, 12))
	await physics_frames(5)
	check(cave.veil.hides(Vector2i(75, 12)), "not at once...")
	await physics_frames(V3Veil.LIFT)
	check(not cave.veil.hides(Vector2i(75, 12)), "...in a third of a second")
	await physics_frames(60)
	check(sexton.position != was, "and the sexton wakes")
	cave = await _enter({"file": f})
	check(not cave.veil.hides(Vector2i(75, 12)) and cave.veil.hides(Vector2i(50, 5)), "the next time it is still off there")


func test_a_cave_without_rooms_has_none() -> void:
	check((await _enter({"file": "v3/guardian_1_vargoth.txt"})).veil == null, "a hall is one room")
