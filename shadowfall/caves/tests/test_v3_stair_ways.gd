extends "res://caves/tests/v3_stair_run.gd"
## The Dripping Stair: no trap in any state of its water, its thread and its thin floor; air in reach of every flooded square; each
## shaft both ways where it has two; and on from every niche. What is needed: test_v3_stair.gd.

const Losses := preload("res://caves/tests/test_v3_robot.gd").Losses
const Loom := preload("res://caves/tests/test_v3_loomways_ways.gd")
const START := Vector2i(6, 13)
const DOOR := Vector2i(3, 13)
const LODE := Vector2i(85, 61)
const POCKET := Vector2i(87, 19)                 # where he strikes the dam from
const THIN := Vector2i(14, 8)
const BREATH := 24.0                             # squares: 6 of his 10 seconds


func _pale(ch: String) -> void:
	for r in _cave().roots:
		for c in r.cells:
			_cave().set_letter(c, ch)


## Every state he can bring about, from the start on: the dam whole or gone, the frame hung or cut, the thin floor whole or broken, the laths
## whole or gone, the lode there or taken. In each, every square he can get to has a way to the lode (then the door), or to the next thing that
## changes the cave; and where that leaves him is looked at in its turn. So there is no trap.
func test_no_place_in_the_stair_is_a_trap() -> void:
	var starts := {0: {START: true}}                 # bits: dam, line, thin floor
	var done := {}
	var all := {}
	var pairs := 0
	while starts.size() > done.size():
		var s: int = starts.keys().filter(func(k): return not done.has(k)).min()
		done[s] = true
		await _open()
		if s & 1:
			await _flood()
			_pale(".")
		if s & 2:
			await _cut()
		if s & 4:
			_cave().break_thin(THIN)
			for st in _cave().stones.duplicate():
				_cave().set_letter(Vector2i(14, 13), "q")
				_cave().stones.erase(st)
				st.queue_free()
			_cave().set_letter(Vector2i(14, 4), ".")
			await physics_frames(20)
		var from: Array = starts[s].keys()
		var line: Dictionary = _cave().webs.lines[0]
		for gone in [false, true]:
			if gone:
				for c: Vector2i in _cave().level.find("_"):
					_cave().set_letter(c, ".")
			for taken in [false, true]:
				if taken and not s & 1:
					continue                                # (the lode is over the lake: nobody has it before)
				_cave().set_letter(LODE, "." if taken else "*")
				var v := CaveRobot.new(_cave()).v3
				var next := {}                                # a square he changes the cave from: [state after, where he is then]
				if not s & 1:
					next[POCKET] = [s | 1, [POCKET, Vector2i(85, 19)]]
				if not s & 2:
					for x in 3:
						next[line.load.home + Vector2i(x, -1)] = [s | 2, [Vector2i(line.load.home.x + x, LINE - 1)]]
				if not s & 4:
					next[THIN + Vector2i.UP] = [s | 4, [Vector2i(13, 7), Vector2i(16, 7), Vector2i(15, 13)]]
				var ends := next.keys() + ([DOOR] if taken else [LODE + Vector2i.LEFT, LODE + Vector2i.RIGHT])
				var got := Loom._trapped(v, from, ends)
				check_eq(got.traps, [], "dam, line, floor %s, laths %s, lode %s: no trap" % [[s & 1, s & 2, s & 4], "gone" if gone else "whole", "taken" if taken else "there"])
				pairs += got.seen.size()
				all.merge(got.seen)
				from = got.seen.keys()
				for c in next:
					if got.seen.has(c):
						for to in next[c][1]:
							starts.get_or_add(next[c][0], {})[to] = true
						for n: Vector2i in _cave().level.find("N"):      # or he dies there, and wakes at a niche he has passed
							if got.seen.has(n):
								starts[next[c][0]][n] = true
	printerr("    states %s, %d places" % [done.keys(), pairs])
	check(done.size() >= 4, "the states he can bring about (%d)" % done.size())
	for c: Vector2i in _cave().level.find("N") + _cave().level.find("C") + _cave().level.find("T"):
		check(all.has(c), "a way to the niche, chest or pack at %s" % c)


## From every flooded square a swimmer has air in 24 squares: six seconds of his ten.
func test_air_is_in_reach_of_every_flooded_square() -> void:
	await _open()
	await _flood()
	var v := CaveRobot.new(_cave()).v3
	var far := {}
	var q := []
	for c: Vector2i in _cave().water:
		if v.floats(c):
			far[c] = 0
			q.append(c)
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if v._wet(c + d) and not far.has(c + d):
				far[c + d] = far[c] + 1
				q.append(c + d)
	var wet: Array = _cave().water.keys().filter(func(c): return v._wet(c))
	check_eq(wet.filter(func(c): return not far.has(c)), [], "no flooded square is shut in")
	printerr("    farthest from air: %d squares" % far.values().max())
	check(far.values().max() <= BREATH, "and none is further than that (%d)" % far.values().max())


## The water comes up under him wherever he is in the deep: he floats with it, and gets out.
func test_the_flood_drowns_nobody() -> void:
	for at: Vector2i in [Vector2i(24, 79), Vector2i(15, 69), Vector2i(35, 79), Vector2i(43, 79), Vector2i(54, 79), Vector2i(60, 79), Vector2i(74, 79), Vector2i(88, 79)]:
		var h := await _open()
		_cave().hero.position = _cave()._cell_spot(at)
		await physics_frames(10)
		_cave().dams[0].t = 1
		await physics_frames(CaveV3.RUMBLE + CaveV3.SHOW + 190)
		var bot := CaveRobot.new(_cave())
		bot._tc = self
		check(await bot.v3._go([Vector2i(36, 63), Vector2i(61, 63)]), "from %s: out at a bank (%s)" % [at, bot.here()])
		check_eq(Game.hearts, 5, "from %s: no heart lost" % at)


## On real physics, there and back, and there again. (The Stair and the Sluice are one way, down.)
func test_each_shaft_is_walked_both_ways() -> void:
	for m: Array in [["the Stair", START, Vector2i(15, 63), false, false], ["the Sink, dry", Vector2i(18, 63), Vector2i(37, 79), false, true], ["the Flue, dry", Vector2i(60, 79), Vector2i(71, 14), false, true],
			["the Flue", Vector2i(61, 63), Vector2i(71, 14), true, true], ["the Sluice", Vector2i(72, 19), Vector2i(84, 57), true, false], ["the lake", Vector2i(36, 63), Vector2i(86, 64), true, true],
			["the Well", Vector2i(36, 63), Vector2i(34, 7), true, true], ["the gallery", Vector2i(34, 7), Vector2i(17, 7), true, true]]:
		var h := await _open()
		if m[3]:
			await _flood()
			_pale(".")
		h.position = _cave()._cell_spot(m[1])
		await physics_frames(20)
		var bot := CaveRobot.new(_cave())
		bot._tc = self
		var lost := Losses.new()
		for leg in [["there", m[2]], ["back", m[1]], ["there again", m[2]]] if m[4] else [["there", m[2]]]:
			var t := Engine.get_physics_frames()
			var ok: bool = await bot.v3._go([leg[1]])
			printerr("    %s, %s: %s, %.0f s, %d hearts lost" % [m[0], leg[0], ok, (Engine.get_physics_frames() - t) / 60.0, lost.n])
			check(ok, "%s, %s: he is at %s\n%s" % [m[0], leg[0], bot.here(), "\n".join(bot.log.slice(-12))])
		check_eq(lost.n, 0, "%s: no heart lost" % m[0])


## "Back to the last niche" puts no water back: from each lamp he still gets the lode and out.
func test_from_every_niche_after_a_death() -> void:
	await _open()
	var lamps: Array = _cave().level.find("N")
	check(lamps.size() >= 12, "its niches (%d)" % lamps.size())
	for n: Vector2i in lamps:
		for wet in [false, true]:
			if not wet and (n.x > 71 or (n.x < 54 and n != Vector2i(11, 37) and n != Vector2i(20, 63))):
				continue                                   # he has not been there before the flood
			await _open()
			if wet:
				await _flood()
			_cave().light_niche(n)
			_cave().rewind()
			await physics_frames(20)
			var bot := CaveRobot.new(_cave())
			check(await bot.run(self, 900), "from the lamp at %s, %s: the lode and out\n%s" % [n, "flooded" if wet else "dry", "\n".join(bot.log.slice(-15))])
