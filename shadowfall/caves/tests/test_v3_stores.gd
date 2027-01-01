extends "res://caves/tests/v3_cellars_run.gd"
## The Root Cellars' lower half as a maze (2027-01-01): the Weigh Room, the Slump, the Lowest Bin, the Undercroft, the
## Weighway, the Lower Vault, the Lode's Bin, the Hoist, the Loft. Same proof as the upper half (test_v3_cellars.gd), in files
## of their own so that they run side by side: here what is needed, the stones and the shortcuts; in test_v3_stores_ways.gd
## no trap, each shaft both ways, the long jumps. The beam itself: test_v3_beam.gd.

const WEIGH := Vector2i(45, 43)
const FOOT := Vector2i(70, 64)
const VAULT := Vector2i(66, 79)
## Where the hammer stone goes over each edge, and where it lies after: the landing, station 1, B, the west ledge.
const FALLS := [[Vector2i(65, 35), Vector2i(65, 46)], [Vector2i(66, 46), Vector2i(66, 55)], [Vector2i(67, 55), Vector2i(67, 61)], [Vector2i(68, 61), Vector2i(68, 79)]]


# ---------------------------------------------------------------- take one thing away

func test_no_capstone() -> void:
	_stops("no capstone", await _run([[44, 26, "."]], Vector2i(34, 32)), 2, 45, 22, 32)


func test_the_chambers_floor_as_rock() -> void:
	_stops("the chamber's floor made rock", await _run([[41, 42, 33, 33, "#"]], Vector2i(34, 32)), 2, 45, 22, 32)


func test_no_stone_in_the_weigh_room() -> void:
	_stops("no stone for the beam", await _run([[39, 43, "."]], WEIGH), 30, 57, 37, 43)


func test_no_beam() -> void:
	_stops("no beam", await _run([[30, 36, 43, 43, "."]], WEIGH), 30, 57, 37, 43)


## Without any one of these the lode is out of reach. (Not the slab: made rock, the stone is rolled round it by the gap in that floor.) (The way out is shut, so that he looks everywhere.)
func test_without_the_stones_road_there_is_no_lode() -> void:
	for m in [["no hammer stone", [[63, 35, "."]]], ["the roof made rock", [[68, 69, 65, 65, "#"]]], ["the vault's floor made rock", [[68, 69, 69, 69, "#"]]]]:
		var bot := await _run(m[1] + [[36, 8, "#"]], FOOT)
		check(not bot.beaten and _cave().letter(Vector2i(53, 81)) == "*", "%s: no lode (at %s)\n%s" % [m[0], bot.here(), "\n".join(bot.log.slice(-12))])


func test_the_lower_vault_needs_its_beam_and_its_rubble() -> void:
	for m in [["no second beam", [[55, 61, 79, 79, "."]]], ["the rubble made rock", [[51, 51, 79, 81, "#"]]]]:
		await _run_from_the_vault(m[0], m[1])


## The stone has come down already: it lies where the roof let it through. (The way out is shut, so that he looks everywhere.)
func _run_from_the_vault(what: String, changes: Array) -> void:
	var bot := await _run(changes + [[36, 8, "#"], [63, 35, "."], [67, 79, "O"]], Vector2i(69, 79))
	check(not bot.beaten and bot.cave.letter(Vector2i(53, 81)) == "*", "%s: no lode (at %s)\n%s" % [what, bot.here(), "\n".join(bot.log.slice(-12))])


# ---------------------------------------------------------------- the stones

func _put(b: V3Props.Boulder, at: Vector2i) -> void:
	b.position = Vector2(at.x * T + T / 2.0, (at.y + 1) * T - V3Props.Boulder.SIZE.y / 2.0)


func _home(at: Vector2i) -> V3Props.Boulder:
	return _cave().boulders.filter(func(b): return _cave().cell_of(b.home) == at)[0]


func _keeper(at: Vector2i) -> V3Foe:
	for m in _cave().monsters.get_children():
		if m is V3Foe and m.kind == "z" and _cave().cell_of(m.position) == at:
			return m
	return null


## Through the shelf, the slab, both roofs, onto the keeper: nobody helps it but the push over each edge.
func test_the_hammer_stone_goes_down_its_four_stations() -> void:
	var h := await _open(true)
	h.position = _cave()._cell_spot(Vector2i(56, 61))
	var b := _home(Vector2i(63, 35))
	var z := _keeper(Vector2i(68, 79))
	check(z != null, "a keeper waits under the roof")
	for f in FALLS:
		_put(b, f[0])
		await physics_frames(10)
		if f == FALLS[0]:
			check(b.falling(), "over the edge")
		for i in 200:
			await physics_frames(1)
			if not b.falling():
				break
		check_eq(_cave().cell_of(b.position), f[1], "from %s it comes to lie at" % f[0])
	check_eq(_cave().letter(Vector2i(66, 51)), ".", "through the slab")
	check_eq(_cave().letter(Vector2i(68, 65)) + _cave().letter(Vector2i(69, 69)), "..", "through both roofs")
	check(not is_instance_valid(z) or z.is_queued_for_deletion(), "and the keeper is under it")


## The same with his own hands, from each station.
func test_he_pushes_it_over_each_edge_himself() -> void:
	for f in [[Vector2i(63, 35), FALLS[0][1]], [FALLS[0][1], FALLS[1][1]], [FALLS[1][1], FALLS[2][1]], [FALLS[2][1], FALLS[3][1]]]:
		var h := await _open()
		var b := _home(Vector2i(63, 35))
		_put(b, f[0])
		h.position = _cave()._cell_spot(f[0] + Vector2i.LEFT)
		await physics_frames(8)
		h.ix = 1.0
		for i in 300:
			await physics_frames(1)
			if b.falling():
				break
		h.ix = 0.0
		await physics_frames(150)
		check_eq(_cave().cell_of(b.position), f[1], "pushed from %s" % f[0])
		check_eq(Game.hearts, 5, "no heart lost")


func test_a_boulder_stops_arrows() -> void:
	for m in [[37, 5, "behind the stone"], [41, 4, "and before it"]]:
		var h := await _open()
		h.position = _cave()._cell_spot(Vector2i(m[0], 43))
		await physics_frames(6)
		_cave().shoot(_cave()._cell_spot(Vector2i(46, 43)), Vector2(-200, 0), null)
		await physics_frames(90)
		check_eq(Game.hearts, m[1], m[2])


## Woken over his head in the Undercroft they carry him into the pit, or back down the way he came: one heart at the most, and he is on his feet again.
func test_the_bats_of_the_undercroft_cost_one_heart_at_most() -> void:
	for x in [37, 40, 43]:
		var h := await _open()
		h.position = _cave()._cell_spot(Vector2i(x, 64))
		await physics_frames(10)
		_cave().roosts.filter(func(b): return b.cell == Vector2i(37, 60))[0].wake()
		await physics_frames(150)
		printerr("    bats, from x %d: to %s, %d hearts" % [x, h.position / T, Game.hearts])
		check(Game.hearts >= 4 and h.is_on_floor(), "from x %d: %d hearts, at %s" % [x, Game.hearts, h.position / T])


# ---------------------------------------------------------------- the two shortcuts

func _walks(from: Vector2i, to: Vector2i) -> bool:
	_cave().hero.position = _cave()._cell_spot(from)
	_cave().hero.velocity = Vector2.ZERO
	_cave().hero.state = HeroSide.NORMAL
	_cave().hero.ix = 0.0
	await physics_frames(20)
	var bot := CaveRobot.new(_cave())
	bot._tc = self
	return await bot.v3._go([to])


func test_shortcut_1_the_step_stone() -> void:
	await _never("up the corridor's wall without the stone", _off(54, 39, 1.0), 1.0, func(_c: CaveV3, h: HeroSide) -> bool: return h.position.y < 36.0 * T)
	var h := await _open()
	check(not await _walks(Vector2i(56, 39), Vector2i(57, 35)), "shut from the corridor")
	h.position = _cave()._cell_spot(Vector2i(60, 35))
	h.ix = -1.0
	var b := _home(Vector2i(59, 35))
	for i in 240:
		await physics_frames(1)
		if b.falling():
			break
	h.ix = 0.0
	await physics_frames(90)
	check_eq(_cave().cell_of(b.position), Vector2i(57, 39), "it lies at the wall's foot")
	check(await _walks(Vector2i(56, 39), Vector2i(58, 35)), "up it")
	check(await _walks(Vector2i(58, 35), WEIGH), "and down, as far as the Weigh Room")
	check(await _walks(WEIGH, Vector2i(58, 35)), "and up again")


## He leans on it from the west, drops on it from the pocket: it stays. Only pulled out on purpose does it leave the wall, and then he pushes it back.
func test_the_step_stone_does_not_shut_shortcut_1() -> void:
	var h := await _open()
	var b := _home(Vector2i(59, 35))
	_put(b, Vector2i(57, 39))
	h.position = _cave()._cell_spot(Vector2i(55, 39))
	h.ix = 1.0
	await physics_frames(200)
	check_eq(_cave().cell_of(b.position), Vector2i(57, 39), "pushed at the wall it stays")
	h.position = _cave()._cell_spot(Vector2i(59, 35))
	h.ix = -1.0
	await physics_frames(25)
	h.ix = 0.0
	await physics_frames(60)
	check_eq(_cave().cell_of(b.position), Vector2i(57, 39), "dropped on it stays")
	_put(b, Vector2i(56, 39))
	h.position = _cave()._cell_spot(Vector2i(55, 39))
	await physics_frames(10)
	h.ix = 1.0
	await physics_frames(200)
	h.ix = 0.0
	check_eq(_cave().cell_of(b.position), Vector2i(57, 39), "pulled out, and pushed home again")


func test_shortcut_2_the_loose_stone() -> void:
	var h := await _open()
	check(not await _walks(Vector2i(61, 34), Vector2i(62, 24)), "shut from below")
	h.position = _cave()._cell_spot(Vector2i(64, 24))
	await physics_frames(10)
	check_eq(_cave().letter(Vector2i(61, 25)), "t", "the floor is whole")
	var bot := CaveRobot.new(_cave())
	bot._tc = self
	await bot.v3._go([Vector2i(61, 24)])
	await bot.v3._bait(_cave().stones.filter(func(s): return s.cell == Vector2i(61, 21))[0])
	await physics_frames(120)
	check_eq(_cave().letter(Vector2i(61, 25)), ".", "the stone went through it")
	check(await _walks(Vector2i(63, 24), Vector2i(61, 34)) or await _walks(Vector2i(63, 24), Vector2i(62, 35)), "down the root")
	check(await _walks(Vector2i(62, 35), Vector2i(63, 24)), "and up it")


# ---------------------------------------------------------------- "Back to the last niche"

## The capstone pushed the wrong way: he is told what to do, and back at the niche it is good again.
func test_the_capstone_pushed_the_wrong_way() -> void:
	Game.flags.erase("learned:stuck")
	var h := await _open()
	h.position = _cave()._cell_spot(Vector2i(34, 32))
	await physics_frames(20)
	h.position = _cave()._cell_spot(Vector2i(43, 26))
	h.ix = 1.0
	await physics_frames(320)
	check_eq(_cave().hints.now, "stuck", "he is told what to do")
	h.ix = 0.0
	await _back_to(Vector2i(34, 32))
	var bot := CaveRobot.new(_cave())
	check(await bot.run(self, 900), "and on he goes\n%s" % "\n".join(bot.log.slice(-25)))
