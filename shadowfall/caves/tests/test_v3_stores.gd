extends "res://caves/tests/v3_cellars_run.gd"
## The Root Cellars' lower half (the Shut Stores, the Still Room, the First Store, the Last Road): the same proof, in a
## file of its own so that both can run side by side. Set down at an act's first niche, the rest as it is.

const BAY := Vector2i(44, 41)
const LANDING := Vector2i(4, 56)
const STORE := Vector2i(45, 60)
const ROAD := Vector2i(15, 68)


func _cave() -> CaveV3:
	return Scenes.screen


func _open(foes := false) -> HeroSide:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": CELLARS, "foes": foes})
	await physics_frames(3)
	_cave().hero.set_meta("test", true)
	return _cave().hero


# ---------------------------------------------------------------- take one thing away

func test_no_capstone() -> void:
	_stops("no capstone", await _run([[44, 26, "."]], Vector2i(34, 32)), 2, 45, 22, 32)


func test_the_chambers_floor_as_rock() -> void:
	_stops("the chamber's floor made rock", await _run([[41, 42, 33, 33, "#"]], Vector2i(34, 32)), 2, 45, 22, 32)


func test_door_1_as_rock() -> void:
	_stops("door 1 made rock", await _run([[39, 41, "#"]], BAY), 40, 46, 37, 42)


func test_door_2_as_rock() -> void:
	_stops("door 2 made rock", await _run([[29, 43, "#"]], BAY), 30, 46, 37, 43)


func test_no_road_stone() -> void:
	_stops("no road stone", await _run([[22, 46, "."]], BAY), 2, 46, 37, 49)


func test_rubble_3_as_rock() -> void:
	_stops("rubble 3 made rock", await _run([[11, 11, 45, 46, "#"]], BAY), 11, 46, 37, 46)


func test_the_sumps_floor_as_rock() -> void:
	_stops("the sump's floor made rock", await _run([[6, 7, 50, 50, "#"]], BAY), 2, 46, 37, 49)


func test_the_dome_without_its_roots() -> void:
	_stops("no roots in the dome", await _run([[27, 30, 50, 58, "."]], LANDING), 2, 25, 52, 56)


func test_no_stone_over_the_wall() -> void:
	_stops("no stone over the loft's wall", await _run([[36, 50, "."]], LANDING), 2, 36, 50, 56)


func test_no_stone_over_the_lofts_floor() -> void:
	_stops("no stone over the loft's floor", await _run([[43, 48, "."]], LANDING), 2, 47, 48, 56)


func test_rubble_4_as_rock() -> void:
	_stops("rubble 4 made rock", await _run([[37, 37, 58, 60, "#"]], STORE), 38, 47, 53, 60)


func test_no_last_stone() -> void:
	_stops("no last stone", await _run([[17, 68, "."], [36, 60, "."]], ROAD), 14, 49, 62, 68)


func test_rubble_5_as_rock() -> void:
	_stops("rubble 5 made rock", await _run([[41, 41, 64, 68, "#"]], ROAD), 14, 49, 62, 68)


## Over the old shaft floor and down the hoist with nothing done: the lode is not to be had that way, and he is not shut in.
func test_down_the_hoist_first_finds_no_lode_and_a_way_back() -> void:
	var h := await _open()
	h.position = _cave()._cell_spot(Vector2i(51, 32))
	await physics_frames(10)
	var ways := CaveRobot.new(_cave()).v3._reachable()
	check(ways.has(Vector2i(48, 68)), "the Last Road is open to him")
	check(not ways.keys().any(func(c): return c.x < 48 and c.y >= 37 and c.y <= 60), "the stores are not")


func test_from_the_road_the_last_stone_brings_him_out() -> void:
	var bot := await _run([["*", "."], [20, 68, "*"]], ROAD)
	check(bot.beaten, "out by the hoist\n%s" % "\n".join(bot.log.slice(-25)))


# ---------------------------------------------------------------- short cuts that can't be made

func test_the_dome_the_loft_and_the_hoist_cannot_be_jumped() -> void:
	await _never("over the dome", _off(25, 54, 1.0), 1.0, func(_c: CaveV3, h: HeroSide) -> bool: return h.position.x > 32.2 * T and h.position.y < 56.0 * T)
	await _never("up the loft's wall", _off(33, 55, 1.0), 1.0, func(_c: CaveV3, h: HeroSide) -> bool: return h.position.x > 37.0 * T and h.position.y < 52.0 * T)
	await _never("up to the hoist", _off(46, 68, 1.0), 1.0, func(_c: CaveV3, h: HeroSide) -> bool: return h.position.x > 50.0 * T and h.position.y < 65.0 * T)


# ---------------------------------------------------------------- the stones in the doors

func test_what_was_pushed_through_a_door_lies_still_and_blocks_nothing() -> void:
	for d in [[Vector2i(40, 41), Vector2i(36, 43)], [Vector2i(30, 43), Vector2i(26, 46)]]:
		var h := await _open()
		h.position = _cave()._cell_spot(d[0])
		h.ix = -1.0
		var b: V3Props.Boulder = _cave().boulder_at(d[0] + Vector2i.LEFT)
		for i in 240:
			await physics_frames(1)
			if b.falling():
				break
		h.ix = 0.0
		await physics_frames(60)
		check_eq(_cave().cell_of(b.position), d[1], "it lies under the door")
		h.position = _cave()._cell_spot(d[1] + Vector2i(-1, 0))
		h.ix = 1.0
		await physics_frames(120)
		check_eq(_cave().cell_of(b.position), d[1], "and there it stays")


func test_a_stone_out_of_the_door_kills_what_waits_under_it() -> void:
	var h := await _open(true)
	var z: V3Foe = null
	for m in _cave().monsters.get_children():
		if m is V3Foe and m.kind == "z" and _cave().cell_of(m.position) == Vector2i(24, 46):
			z = m
	h.position = _cave()._cell_spot(Vector2i(30, 43))
	h.ix = -1.0
	await physics_frames(200)
	check(not is_instance_valid(z) or z.is_queued_for_deletion(), "it waited where the stone came down")
	check_eq(Game.hearts, 5, "no heart lost")


func test_a_boulder_stops_arrows() -> void:
	var h := await _open()
	h.position = _cave()._cell_spot(Vector2i(23, 46))
	for i in 2:
		_cave().shoot(_cave()._cell_spot(Vector2i(17, 46)), Vector2(200, 0), null)
		await physics_frames(90)
	check_eq(Game.hearts, 5, "behind the stone")
	h.position = _cave()._cell_spot(Vector2i(20, 46))
	_cave().shoot(_cave()._cell_spot(Vector2i(17, 46)), Vector2(200, 0), null)
	await physics_frames(40)
	check_eq(Game.hearts, 4, "and before it")


# ---------------------------------------------------------------- bats

func _gallery_bats() -> V3Light.Roost:
	return _cave().roosts.filter(func(b): return b.cell == Vector2i(13, 53))[0]


func test_the_bats_carry_him_to_the_step_and_no_further() -> void:
	var h := await _open()
	h.position = _cave()._cell_spot(Vector2i(15, 55))
	await physics_frames(10)
	_gallery_bats().wake()
	await physics_frames(150)
	check(h.position.x > 16.0 * T and h.position.x < 23.0 * T, "carried, and stopped (%s)" % (h.position / T))
	check_eq(Game.hearts, 5, "no heart lost")
	h = await _open()
	h.position = _cave()._cell_spot(Vector2i(24, 54))
	await physics_frames(10)
	var x := h.position.x
	_gallery_bats().wake()
	await physics_frames(150)
	check(absf(h.position.x - x) < 2.0, "the lip is out of their way (%s)" % (h.position / T))


# ---------------------------------------------------------------- never stuck

## The stone pushed the wrong way, as far as it goes: "Back to the last niche" makes it good, at every new niche.
func test_back_to_the_last_niche_from_every_wrong_push() -> void:
	for d in [["the capstone", Vector2i(34, 32), Vector2i(43, 26), 1.0], ["the road stone", Vector2i(45, 41), Vector2i(21, 46), 1.0], ["the last stone", Vector2i(14, 68), Vector2i(18, 68), -1.0],
			["the Still Room", Vector2i(3, 56), Vector2i(12, 55), 0.0], ["the First Store", Vector2i(46, 60), Vector2i(45, 60), 0.0]]:
		Game.flags.erase("learned:stuck")             # each is said once in a game
		var h := await _open()
		h.position = _cave()._cell_spot(d[1])
		await physics_frames(20)
		h.position = _cave()._cell_spot(d[2])
		h.ix = d[3]
		await physics_frames(320)
		if d[3] != 0.0:
			check_eq(_cave().hints.now, "stuck", "%s: he is told what to do" % d[0])
		h.ix = 0.0
		if d[0] == "the last stone":                   # the lode he took on the way
			_cave()._take(Vector2i(36, 60), "*")
		_cave().rewind()
		await physics_frames(10)
		var bot := CaveRobot.new(_cave())
		check(await bot.run(self), "%s: and on he goes\n%s" % [d[0], "\n".join(bot.log.slice(-25))])


## The dead end past the last niche pays, and is guarded.
func test_the_dead_end_has_a_chest_and_a_spider() -> void:
	var h := await _open()
	h.position = _cave()._cell_spot(Vector2i(14, 68))
	await physics_frames(10)
	h.ix = -1.0
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(70)
	h.jump_held = false
	h.ix = 0.0
	var at: Vector2i = _cave().cell_of(h.position)
	check(h.is_on_floor() and at.y == 67 and at.x <= 10, "at the chest (%s)" % at)
	Game.gold = 0
	h.interact_pressed = true
	await physics_frames(2)
	check_eq(Game.gold, 20, "it is opened")
	check_eq(_cave().level.at(10, 65), "x", "a spider hangs before it")
	Game.flags.erase(_cave()._chest_flag(Vector2i(9, 67)))
