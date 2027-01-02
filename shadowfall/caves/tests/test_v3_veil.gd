extends TestCase
## The rooms he has been in (v3_veil.gd), and the camera that keeps off bare rock (CaveV3._frame).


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


func test_foes_wait_till_he_steps_in() -> void:
	var f := "v3/u1_the_lampless_walk.txt"
	var cave := await _enter({"file": f, "foes": true})
	var sexton: Node2D = cave.monsters.get_children().filter(func(m): return m is V3Flyer)[0]
	var was := sexton.position
	check(not cave.veil.hides(Vector2i(20, 12)), "he has been in the hall he is in")
	check(cave.veil.hides(Vector2i(45, 8)) and cave.veil.hides(Vector2i(75, 12)), "and not in the two behind it")
	await physics_frames(60)
	check_eq(sexton.position, was, "what is there waits")
	cave.hero.position = cave._cell_spot(Vector2i(68, 12))
	await physics_frames(60)
	check(not cave.veil.hides(Vector2i(75, 12)) and sexton.position != was, "and wakes when he steps in")
	cave = await _enter({"file": f})
	check(not cave.veil.hides(Vector2i(75, 12)) and cave.veil.hides(Vector2i(50, 5)), "the next time he has still been there")


## The camera: over a floor of solid rock the floor is low on the screen; over a drop he is in the middle; at a wall it stands off.
func test_the_camera_keeps_off_bare_rock() -> void:
	var cave := await _enter({"file": "v3/u1_the_lampless_walk.txt"})
	await physics_frames(90)
	var mid := cave.cam.get_screen_center_position()
	var feet: float = cave.hero.rect().end.y - mid.y + 270.0
	check(feet > 400.0 and feet < 480.0, "his feet are at %d of 540" % feet)
	var tap := await _enter({"file": "v3/01_the_taproot.txt"})
	var high := 0
	var low := 0
	for y in range(1, tap.level.height - 1):
		for x in range(1, tap.level.width - 1):
			var c := Vector2i(x, y)
			if tap._bare(c) or not tap._bare(c + Vector2i.DOWN):
				continue
			var to := tap._frame(c)
			check(absf(to.x) <= CaveV3.ASIDE * 32.0 and to.y <= 0.0 and to.y >= -CaveV3.FLOOR_LOW, "in bounds at %s: %s" % [c, to])
			high += int(to.y < -100.0)
			low += int(to.y > -10.0)
	check(high > 50 and low > 50, "both kinds of floor: %d over rock, %d at a drop" % [high, low])


func test_a_cave_without_rooms_has_none() -> void:
	check((await _enter({"file": "v3/guardian_1_vargoth.txt"})).veil == null, "a hall is one room")
