extends "res://caves/tests/v3_loomways_run.gd"
## The Loomways (cave 4): what hangs on its four threads, and that nothing but cutting them gets him over.
## No trap and both ways: test_v3_loomways_ways.gd.

## [thread, the row it comes to lie in, places to ride it from, then walks over it: from, to]. Flush with both floors: no hop, and nobody walks through it into the bed under it.
const LOADS := [[SHUTTLE, 12, [20.2, 27.0, 33.2], Vector2i(18, 11), Vector2i(34, 11)], [BALE, 63, [], Vector2i.ZERO, Vector2i.ZERO],
	[LOOM, 47, [55.2, 61.0, 68.2], Vector2i(53, 46), Vector2i(71, 46)], [CLOTH, 66, [56.2, 62.0, 68.2], Vector2i(54, 65), Vector2i(70, 65)]]

func test_each_load_lies_flush_and_is_ridden_down() -> void:
	for l: Array in LOADS:
		for x in l[2]:
			var h := await _open()
			_put(h, x, _line(l[0]).load.home.y - 1)
			await physics_frames(8)
			await _cut(l[0])
			check(_line(l[0]).load.holds(h) and h.is_on_floor(), "%s ridden from %.1f: he lies on it with it (%s)" % [l[0], x, h.position / T])
			check_eq(Game.hearts, 5, "%s: no heart lost on the way down" % l[0])
		var h := await _open()
		await _cut(l[0])
		check(absf(_line(l[0]).load.position.y / T - l[1]) < 0.05, "%s comes to lie in row %d (%.2f)" % [l[0], l[1], _line(l[0]).load.position.y / T])
		for way in [[l[3], l[4]], [l[4], l[3]]] if l[3] != Vector2i.ZERO else []:
			_put(h, way[0].x, way[0].y)
			await physics_frames(6)
			h.ix = signf(way[1].x - way[0].x)
			await physics_frames(190)
			h.ix = 0.0
			check((h.position.x / T - way[1].x - 0.3) * signf(way[1].x - way[0].x) > -0.5, "%s: walked from %s to %s with no jump (%s)" % [l[0], way[0], way[1], h.position / T])


# ---------------------------------------------------------------- with no thread cut nothing gets him over

## Jump at any moment of the last stride or after it, dash at any moment of the flight: does he ever get into `there`?
func _never(what: String, from: Vector2i, last: int, there: Rect2i, lates: Array, offs: Array) -> void:
	var c := _cave()
	var h := c.hero
	var over := []
	for off in offs:
		for late in lates:
			_put(h, from.x, from.y)
			await physics_frames(24)
			var pressed := -1
			for i in 260:
				h.ix = 1.0
				if pressed < 0 and h.position.x - (last + 1) * T >= (off if off < 900 else 10):
					h.jump_pressed = off < 900          # (900: he walks off)
					h.jump_held = off < 900
					pressed = i
				if pressed >= 0 and i - pressed >= late and h.state != HeroSide.DASH:
					h.facing = 1
					h.dash_pressed = true
				await physics_frames(1)
				if there.has_point(c.cell_of(h.position)):
					over.append([off, late])
					break
				if pressed >= 0 and i > pressed + 12 and h.state == HeroSide.NORMAL and h.is_on_floor():
					break
	check_eq(over, [], "%s: never over, [jump, px past the edge; dash, frames after it]" % what)


func test_the_beds_are_too_wide_for_any_dash() -> void:
	await _open()
	Game.max_hearts = 999
	Game.hearts = 999
	var offs := range(0, 31, 5)
	var lates := range(3, 48, 4)
	await _never("the Shuttle Room", Vector2i(16, 11), 19, Rect2i(34, 9, 4, 3), lates, offs)
	await _never("from the top of its root", Vector2i(21, 12), 21, Rect2i(34, 9, 4, 3), lates, offs)
	await _never("from rim to rim", Vector2i(51, 46), 54, Rect2i(69, 40, 6, 7), lates, offs)
	await _never("from the root between them", Vector2i(56, 47), 56, Rect2i(69, 40, 6, 7), lates, offs)
	await _never("over the vault's fangs", Vector2i(52, 65), 55, Rect2i(69, 60, 5, 6), lates, offs)


## The leap off the balcony can't be flown past the loom, down into the hall. Missed, it ends 5 down, and he climbs out.
func test_the_hall_is_not_reached_from_the_balcony() -> void:
	var h := await _open()
	await _never("under the hung loom", Vector2i(45, 17), 48, Rect2i(69, 40, 6, 7), range(3, 120, 8), [900, 0, 10, 20])
	_put(h, 51, 22)
	await physics_frames(20)
	check_eq(Game.hearts, 5, "the pocket is bare")
	var bot := CaveRobot.new(_cave())
	bot._tc = self
	check(await bot.v3._go([Vector2i(47, 17)]), "and he climbs back to the balcony")


## By his plain moves and the dash, no cut: as far as each thread, no further.
func test_each_thread_is_needed() -> void:
	for m: Array in [["no thread cut", [], Vector2i(5, 56), [Vector2i(19, 5), Vector2i(19, 11)], [Vector2i(34, 11), Vector2i(38, 21)]],
			["the loom hung", [SHUTTLE, BALE], Vector2i(38, 21), [Vector2i(47, 17), Vector2i(53, 46), Vector2i(61, 17)], [Vector2i(72, 46), Vector2i(77, 46), Vector2i(70, 7), Vector2i(72, 65)]],
			["the cloth beam hung", [SHUTTLE, BALE, LOOM], Vector2i(72, 46), [Vector2i(70, 7), Vector2i(70, 54), Vector2i(62, 57)], [Vector2i(70, 65)]]]:
		await _open()
		for l in m[1]:
			await _cut(l)
		_cave().hero.position = _cave()._cell_spot(m[2])
		await physics_frames(10)
		var v := CaveRobot.new(_cave()).v3
		var ways := v._reachable()
		for c in m[3]:
			check(ways.has(c), "%s: he gets to %s" % [m[0], c])
		for c in m[4]:
			check(not ways.has(c), "%s: and not to %s" % [m[0], c])


func test_without_the_dash_he_stops_at_the_first_wide_gap() -> void:
	await _open()
	Game.stones.erase("dawn")
	var ways := CaveRobot.new(_cave()).v3._reachable()
	check(ways.has(Vector2i(5, 16)), "up to walk E")
	_cave().hero.position = _cave()._cell_spot(Vector2i(47, 17))
	await physics_frames(10)
	check(not CaveRobot.new(_cave()).v3._reachable().has(Vector2i(54, 17)), "and not from the balcony onto the loom")


func test_a_fall_down_the_gulf_costs_no_heart() -> void:
	var h := await _open()
	await _cut(LOOM)
	_put(h, 60, 17)
	await physics_frames(130)
	check(h.is_on_floor() and _line(LOOM).load.holds(h), "29 rows down onto the loom (%s)" % (h.position / T))
	check_eq(Game.hearts, 5, "no heart lost")


# ---------------------------------------------------------------- measured: the long jumps

## Dash gaps: he clears 10 squares (measured), these are 5 and 6. The two plain ones are 88 % of a jump.
const DASHES := [[Vector2i(5, 16), Vector2i(12, 16)], [Vector2i(35, 51), Vector2i(41, 51)], [Vector2i(48, 17), Vector2i(54, 17)], [Vector2i(85, 37), Vector2i(79, 37)], [Vector2i(85, 20), Vector2i(79, 20)]]
const LEAPS := [[Vector2i(78, 46), Vector2i(83, 45)], [Vector2i(79, 29), Vector2i(84, 28)]]

func test_every_long_jump_can_be_made() -> void:
	var h := await _open()
	for j: Array in DASHES + LEAPS:
		var d := signi(j[1].x - j[0].x)
		var edge: float = (j[0].x + (1 if d > 0 else 0)) * T
		var good := 0
		var all := 0
		for off in range(-12, 29, 4):
			for late in [10, 18, 26] if j in DASHES else [999]:
				all += 1
				_put(h, j[0].x, j[0].y)
				await physics_frames(24)
				var pressed := -1
				for i in 110:
					h.ix = d if (h.position.x - _cave()._cell_spot(j[1]).x) * d < -6.0 or h.state == HeroSide.DASH else 0
					if pressed < 0 and (h.position.x - edge) * d >= off:
						h.jump_pressed = true
						h.jump_held = true
						pressed = i
					if pressed >= 0 and i == pressed + late:
						h.facing = d
						h.dash_pressed = true
					await physics_frames(1)
					if pressed >= 0 and i > pressed + 10 and h.state == HeroSide.NORMAL and h.is_on_floor():
						break
				var at := _cave().cell_of(h.position)
				good += int(at.y == j[1].y and (at.x - j[1].x) * d >= 0)
		printerr("    %s > %s: %d of %d" % [j[0], j[1], good, all])
		check(good * 3 >= all, "%s > %s can be made (%d of %d)" % [j[0], j[1], good, all])
