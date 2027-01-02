extends "res://caves/tests/v3_cellars_run.gd"
## The Root Cellars' lower half: no trap in any state of its stones, each shaft both ways, the long jumps and pull-ups.
## What is needed, the stones and the shortcuts: test_v3_stores.gd.

const Losses := preload("res://caves/tests/test_v3_robot.gd").Losses
const DOOR := Vector2i(36, 8)
const LODE := Vector2i(71, 81)
## One square in every room and on every landing: whatever state the stones are in, he may be there.
const ROOMS := [Vector2i(48, 43), Vector2i(74, 39), Vector2i(32, 38), Vector2i(28, 38), Vector2i(26, 64), Vector2i(21, 64), Vector2i(23, 81), Vector2i(40, 81),
	Vector2i(40, 64), Vector2i(53, 63), Vector2i(79, 61), Vector2i(88, 64), Vector2i(82, 61), Vector2i(89, 60), Vector2i(82, 47), Vector2i(81, 35), Vector2i(76, 35),
	Vector2i(84, 79), Vector2i(70, 74), Vector2i(64, 74), Vector2i(71, 81), Vector2i(67, 81), Vector2i(113, 68), Vector2i(116, 79), Vector2i(122, 79), Vector2i(113, 46), Vector2i(114, 24),
	Vector2i(101, 24), Vector2i(99, 11), Vector2i(82, 11), Vector2i(84, 24), Vector2i(76, 24), Vector2i(63, 32)]
## Each stone: [where it lies, the square he moves it on from (-1: it has done its work)].
const DONE := Vector2i(-1, -1)
const HAMMER := [[Vector2i(81, 35), Vector2i(80, 35)], [Vector2i(83, 46), Vector2i(82, 46)], [Vector2i(84, 55), Vector2i(83, 55)], [Vector2i(85, 61), Vector2i(84, 61)],
	[Vector2i(86, 79), Vector2i(87, 79)], [Vector2i(78, 79), DONE]]
const STEP := [[Vector2i(77, 35), Vector2i(78, 35)], [Vector2i(75, 39), DONE], [Vector2i(55, 43), DONE]]
const WEIGHT := [[Vector2i(42, 43), Vector2i(43, 43)], [Vector2i(38, 43), DONE], [Vector2i(53, 43), Vector2i(52, 43)]]


func _stone(home: Vector2i) -> V3Props.Boulder:
	return _cave().boulders.filter(func(b): return _cave().cell_of(b.home) == home)[0]


func _lay(home: Vector2i, at: Vector2i) -> void:
	var b := _stone(home)
	b.position = Vector2(at.x * T + T / 2.0, (at.y + 1) * T - V3Props.Boulder.SIZE.y / 2.0)
	for beam in _cave().beams:
		if beam.spans(b.position):
			beam.side = 1
			beam.tilt = 1.0
			beam._lie()
			b._lie()


## Every state of the three stones, the thin floor of the second shortcut and the last rubble. In each, from every room, every square he can get to has
## a way to the door, or to the next thing to do in that state. Each of those leads to the next state, the last has only the door: so there is no trap.
## (The upper half has stones of its own to move: test_v3_cellars_back.gd.)
func test_no_place_is_a_trap_in_any_state_of_the_stones() -> void:
	var pairs := 0
	var states := 0
	var all := {}
	for hm in HAMMER.size():
		for st in STEP.size():
			for w in WEIGHT.size():
				for open in [false, true]:
					if (hm + st + w + int(open)) % 2 == 1 and hm in [1, 2, 3]:      # of the three halfway stations every second one
						continue
					await _open()
					var cave := _cave()
					_lay(HAMMER[0][0], HAMMER[hm][0])
					_lay(STEP[0][0], STEP[st][0])
					_lay(WEIGHT[0][0], WEIGHT[w][0])
					if hm > 0:
						cave.brackets.filter(func(b): return Vector2i(83, 42) in b.cells)[0].mend()
					if hm > 1:
						cave.break_thin(Vector2i(84, 51))
					if hm > 3:
						cave.break_thin(Vector2i(86, 65))
						cave.break_thin(Vector2i(86, 69))
					for c in [Vector2i(44, 33), Vector2i(79, 25)] if open else [Vector2i(44, 33)]:
						cave.break_thin(c)
					_lay(Vector2i(47, 26), Vector2i(45, 43) if w != 2 else Vector2i(46, 43))
					for b in cave.rubble:
						if b.cells[0].y < 40 or open:
							for c in b.cells:
								cave.set_letter(c, ".")
					var ends: Array = [DOOR] + [HAMMER[hm][1], STEP[st][1], WEIGHT[w][1]].filter(func(c): return c != DONE)
					if not open:
						ends += [Vector2i(79, 24), Vector2i(68, 81)]
					var got := _trapped(ends)
					check_eq(got.traps, [], "stones at %s, %s, %s, floor and rubble %s: no trap" % [HAMMER[hm][0], STEP[st][0], WEIGHT[w][0], "open" if open else "whole"])
					pairs += got.seen.size()
					states += 1
					all.merge(got.seen)
	printerr("    %d states, %d places" % [states, pairs])
	for r in _cave().level.height:
		for c in _cave().level.width:
			if (r > 35 or c > 55) and _cave().level.at(c, r) in "NC":
				check(all.has(Vector2i(c, r)), "a way to the niche or chest at %d, %d" % [c, r])


func _trapped(ends: Array) -> Dictionary:
	var v = CaveRobot.new(_cave()).v3
	v._lands.clear()
	var q := ROOMS.filter(func(c): return v.lands(c))
	var seen := {}
	var back := {}
	for c in q:
		seen[c] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for m in v.moves(c):
			back.get_or_add(m[1], []).append(c)
			if not seen.has(m[1]):
				seen[m[1]] = true
				q.append(m[1])
	var out := {}
	for e in ends:
		if seen.has(e):
			out[e] = true
			q.append(e)
	while not q.is_empty():
		for c in back.get(q.pop_back(), []):
			if not out.has(c):
				out[c] = true
				q.append(c)
	return {"seen": seen, "traps": seen.keys().filter(func(c): return (c.y > 35 or c.x > 67) and not out.has(c) and _cave().letter(c + Vector2i.DOWN) != "^")}


## "Back to the last niche" puts every stone home: from each niche of the new rooms he still gets the lode and out, and out with the lode in hand.
func test_from_every_niche_with_all_stones_home() -> void:
	for n in [Vector2i(51, 43), Vector2i(44, 64), Vector2i(113, 68), Vector2i(113, 46), Vector2i(100, 24)]:
		for lode in [false, true] if n == Vector2i(113, 68) else [false]:
			var h := await _open()
			h.position = _cave()._cell_spot(n)
			await physics_frames(20)
			if lode:
				_cave()._take(LODE, "*")
			await _back_to(n)
			var bot := CaveRobot.new(_cave())
			check(await bot.run(self, 900), "from %s, the lode %s: out\n%s" % [n, "in hand" if lode else "to get", "\n".join(bot.log.slice(-15))])


# ---------------------------------------------------------------- both ways

## Back from the Slump, with its stone at home: he only walks on, over the loose beam, in either room.
func test_he_walks_over_the_loose_beam_from_the_ledge_side() -> void:
	for m in [[Vector2i(34, 42), 41], [Vector2i(74, 78), 81]]:
		var h := await _open()
		h.position = _cave()._cell_spot(m[0])
		await physics_frames(20)
		h.ix = 1.0
		await physics_frames(100)
		check(h.position.x > m[1] * T, "from %s: he is at %s" % [m[0], h.position / T])


func test_each_shaft_is_walked_both_ways() -> void:
	for m: Array in [["Slump", Vector2i(32, 38), Vector2i(26, 64)], ["Lowest Bin", Vector2i(26, 64), Vector2i(40, 64)], ["Weighway", Vector2i(80, 35), Vector2i(88, 64)],
			["Hoist", Vector2i(114, 24), Vector2i(116, 79)], ["Loft", Vector2i(101, 24), Vector2i(84, 24)]]:
		var h := await _open()
		h.position = _cave()._cell_spot(m[1])
		await physics_frames(20)
		var bot := CaveRobot.new(_cave())
		bot._tc = self
		var lost := Losses.new()
		for leg in [["there", m[2]], ["back", m[1]], ["there again", m[2]]]:      # again: with the rotten planks gone
			var t := Engine.get_physics_frames()
			var ok: bool = await bot.v3._go([leg[1]])
			printerr("    %s, %s: %s, %.0f s, %d hearts lost" % [m[0], leg[0], ok, (Engine.get_physics_frames() - t) / 60.0, lost.n])
			check(ok, "%s, %s: he is at %s\n%s" % [m[0], leg[0], bot.here(), "\n".join(bot.log.slice(-12))])
		check_eq(lost.n, 0, "%s: no heart lost" % m[0])


## Without the long jumps the pit with its planks gone and the Hoist can't be passed.
func test_the_long_jumps_are_needed() -> void:
	for m: Array in [["the pit", Vector2i(44, 64), Vector2i(53, 63)], ["the Hoist", Vector2i(116, 79), Vector2i(114, 24)]]:
		await _open()
		for x in range(47, 51):
			_cave().set_letter(Vector2i(x, 65), ".")
		for leaps in [false, true]:
			_cave().hero.position = _cave()._cell_spot(m[1])
			await physics_frames(10)
			var v = CaveRobot.new(_cave()).v3
			v.leaps = leaps
			check_eq(v._reachable().has(m[2]), leaps, "%s, long jumps %s" % [m[0], leaps])


## Without its two sagging shelves there is no way over the Loft.
func test_the_loft_needs_its_sagging_shelves() -> void:
	for x in [0, 107, 111]:
		await _open()
		if x > 0:
			for c in [Vector2i(x, 12), Vector2i(x + 1, 12)]:
				_cave().set_letter(c, ".")
		_cave().hero.position = _cave()._cell_spot(Vector2i(101, 24))
		await physics_frames(10)
		check_eq(CaveRobot.new(_cave()).v3._reachable().has(Vector2i(84, 24)), x == 0, "the shelf at %d away (0: none)" % x)


# ---------------------------------------------------------------- measured: the long jumps, the pull-ups

const LEAPS := [[Vector2i(46, 64), Vector2i(51, 63)], [Vector2i(90, 37), Vector2i(85, 36)], [Vector2i(81, 43), Vector2i(85, 41)], [Vector2i(88, 56), Vector2i(83, 55)],
	[Vector2i(115, 68), Vector2i(120, 67)], [Vector2i(115, 57), Vector2i(120, 56)], [Vector2i(115, 46), Vector2i(120, 45)], [Vector2i(115, 35), Vector2i(120, 34)],
	[Vector2i(121, 73), Vector2i(117, 71)], [Vector2i(121, 62), Vector2i(117, 60)], [Vector2i(121, 51), Vector2i(117, 49)], [Vector2i(122, 40), Vector2i(118, 38)], [Vector2i(121, 29), Vector2i(117, 27)],
	[Vector2i(39, 73), Vector2i(43, 71)], [Vector2i(42, 71), Vector2i(38, 69)], [Vector2i(36, 66), Vector2i(40, 64)], [Vector2i(28, 80), Vector2i(32, 78)],
	[Vector2i(62, 78), Vector2i(66, 76)], [Vector2i(66, 76), Vector2i(68, 74)], [Vector2i(98, 21), Vector2i(102, 19)], [Vector2i(102, 11), Vector2i(97, 11)]]
const PULL_UPS := [[Vector2i(116, 71), Vector2i(115, 68)], [Vector2i(116, 60), Vector2i(115, 57)], [Vector2i(116, 49), Vector2i(115, 46)], [Vector2i(116, 38), Vector2i(115, 35)], [Vector2i(116, 27), Vector2i(115, 24)],
	[Vector2i(123, 76), Vector2i(122, 73)], [Vector2i(123, 65), Vector2i(122, 62)], [Vector2i(123, 54), Vector2i(122, 51)], [Vector2i(124, 43), Vector2i(123, 40)], [Vector2i(123, 32), Vector2i(122, 29)],
	[Vector2i(82, 46), Vector2i(81, 43)], [Vector2i(85, 50), Vector2i(86, 47)], [Vector2i(87, 59), Vector2i(88, 56)], [Vector2i(81, 53), Vector2i(82, 50)], [Vector2i(86, 64), Vector2i(85, 61)],
	[Vector2i(37, 69), Vector2i(36, 66)], [Vector2i(43, 78), Vector2i(42, 75)], [Vector2i(63, 81), Vector2i(62, 78)], [Vector2i(99, 24), Vector2i(98, 21)], [Vector2i(102, 19), Vector2i(103, 16)]]
const CATCHES := [[Vector2i(68, 24), Vector2i(66, 22)], [Vector2i(79, 34), Vector2i(79, 33)]]


func _set_down(at: Vector2i, off := 0.0) -> HeroSide:
	var h: HeroSide = _cave().hero
	for b in _cave().brackets:
		b.mend()
	h.state = HeroSide.NORMAL
	h.velocity = Vector2.ZERO
	h.ix = 0.0
	h.iy = 0.0
	h.jump_held = false
	h.position = _cave()._cell_spot(at) + Vector2(off, 0)
	h.fall_top = h.position.y
	await physics_frames(6)
	return h


## At a run from the middle of the last square, pressed from 12 px before the edge to 28 past it.
func test_every_long_jump_can_be_made() -> void:
	await _open()
	var bot := CaveRobot.new(_cave())
	for x in range(98, 102):                          # the rotten span is gone: the leap over its gap
		_cave().set_letter(Vector2i(x, 12), ".")
	for p in _cave().planks.duplicate():
		if p.cell.x > 78:
			p.snap()
	for j in LEAPS:
		var d := signi(j[1].x - j[0].x)
		var edge: float = (j[0].x + (1 if d > 0 else 0)) * T
		var good := []
		for off in range(-12, 29, 4):
			var h := await _set_down(j[0])
			var pressed := false
			for i in 90:
				h.ix = d if not pressed or (h.position.x - _cave()._cell_spot(j[1]).x) * d < 0.0 else 0
				if not pressed and (h.position.x - edge) * d >= off:
					h.jump_pressed = true
					h.jump_held = true
					pressed = true
				await physics_frames(1)
				if pressed and i > 20 and h.state == HeroSide.NORMAL and h.is_on_floor() and h.velocity.y >= 0.0:
					break
			await physics_frames(6)
			if bot.here().y == j[1].y and (bot.here().x - j[1].x) * d >= 0:
				good.append(off)
		printerr("    %s > %s: pressed %s px past the edge" % [j[0], j[1], good])
		check(good.size() >= 3, "%s > %s can be made, pressed at %s px past the edge" % [j[0], j[1], good])


func test_every_pull_up_and_catch_can_be_made() -> void:
	await _open()
	_cave().break_thin(Vector2i(79, 25))
	var bot := CaveRobot.new(_cave())
	bot._tc = self
	for m: Array in PULL_UPS.map(func(p): return ["mantle"] + p) + CATCHES.map(func(p): return ["catch"] + p):
		var made := 0
		for off in [-8.0, 0.0, 8.0]:
			var h := await _set_down(m[1], off)
			await bot.v3.did(m[0], m[2])
			made += int(bot.here().y <= m[2].y and (m[0] == "mantle" or h.state == HeroSide.CLIMB))
		check_eq(made, 3, "%s %s > %s: times of 3" % m)
