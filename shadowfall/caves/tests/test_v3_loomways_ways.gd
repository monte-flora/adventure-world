extends "res://caves/tests/v3_loomways_run.gd"
## The Loomways: no trap in any state of its threads, and each of its shafts both ways. What is needed: test_v3_loomways.gd.

const Losses := preload("res://caves/tests/test_v3_robot.gd").Losses
const START := Vector2i(5, 56)
const DOOR := Vector2i(2, 56)
const LODE := Vector2i(73, 65)
const THREADS := [SHUTTLE, BALE, LOOM, CLOTH]
const STONE := Vector2i(40, 7)                   # under the loose stone: it goes through the thin floor
const THIN := Vector2i(40, 8)


## Every state he can bring about, from the start on: each thread hung or cut, the thin floor whole or broken, the laths whole or gone, the lode there or
## taken. In each, every square he can get to has a way to the lode (then the door), or to the next thread or the thin floor; and where that leaves him
## is looked at in its turn, until nothing is left to change. So there is no trap.
func test_no_place_in_the_loomways_is_a_trap() -> void:
	var starts := {0: {START: true}}                 # bits: the 4 threads, then the thin floor
	var done := {}
	var all := {}
	var pairs := 0
	while starts.size() > done.size():
		var s: int = starts.keys().filter(func(k): return not done.has(k)).min()
		done[s] = true
		await _open()
		for i in 4:
			if s & 1 << i:
				_cave().webs.cut(THREADS[i])
		if s & 16:
			_cave().break_thin(THIN)
			for st in _cave().stones.duplicate():
				_cave().set_letter(Vector2i(40, 21), "q")
				_cave().stones.erase(st)
				st.queue_free()
			_cave().set_letter(Vector2i(40, 4), ".")
		await physics_frames(170)
		var from: Array = starts[s].keys()
		for gone in [false, true]:
			if gone:
				for c: Vector2i in _cave().level.find("_"):
					_cave().set_letter(c, ".")
			for taken in [false, true]:
				_cave().set_letter(LODE, "." if taken else "*")
				var v := CaveRobot.new(_cave()).v3
				var next := {}                                # a square he changes the cave from: [state after, where he is then]
				for i in 4:
					if s & 1 << i:
						continue
					var l := _line(THREADS[i])
					for cell: Vector2i in l.cells:
						for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, 1)]:
							var c: Vector2i = cell + d
							var on: bool = c.y == l.load.home.y - 1 and c.x >= l.load.home.x and c.x < l.load.home.x + int(l.load.width / T)
							if v.lands(c):
								next[c] = [s | 1 << i, Vector2i(c.x, l.load._rest() - 1) if on else c]
				if not s & 16:
					next[STONE] = [s | 16, Vector2i(40, 20)]
				var ends := next.keys() + ([DOOR] if taken else [LODE + Vector2i.LEFT])
				var got := _trapped(v, from, ends)
				check_eq(got.traps, [], "threads and floor %s, laths %s, lode %s: no trap" % [String.num_int64(s, 2).pad_zeros(5), "gone" if gone else "whole", "taken" if taken else "there"])
				pairs += got.seen.size()
				all.merge(got.seen)
				from = got.seen.keys()
				for c in next:
					if got.seen.has(c):
						starts.get_or_add(next[c][0], {})[next[c][1]] = true
	printerr("    %d states, %d places" % [done.size() * 4, pairs])
	check(done.size() >= 8, "the states he can bring about (%d)" % done.size())
	for c: Vector2i in _cave().level.find("N") + _cave().level.find("C"):
		check(all.has(c), "a way to the niche or chest at %s" % c)


static func _trapped(v: V3Moves, from: Array, ends: Array) -> Dictionary:
	v._lands.clear()
	var seen := {}
	var q := []
	for c: Vector2i in from:                         # what held him may be gone: down to the next floor
		while v.air(c) and not v.lands(c) and not v._root(c):
			c += Vector2i.DOWN
		if v.air(c) and not seen.has(c):
			seen[c] = true
			q.append(c)
	var back := {}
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
	return {"seen": seen, "traps": seen.keys().filter(func(c): return not out.has(c))}


## On real physics, there and back, and there again with the laths gone. (The Racks are one way, down.)
func test_each_shaft_is_walked_both_ways() -> void:
	for m: Array in [["the Walks", START, Vector2i(18, 11), true], ["the Dye Works", Vector2i(25, 63), Vector2i(40, 63), true], ["the Warp", Vector2i(40, 63), Vector2i(47, 17), true],
			["the Heddles", Vector2i(77, 46), Vector2i(70, 7), true], ["the Heddles' floor", Vector2i(77, 46), Vector2i(86, 58), true], ["the vault", Vector2i(70, 54), Vector2i(72, 65), false],
			["the gallery's hole", Vector2i(38, 21), Vector2i(44, 7), true], ["the Racks", Vector2i(38, 21), Vector2i(27, 63), false]]:
		var h := await _open()
		for l in THREADS:
			if l != BALE:
				_cave().webs.cut(l)
		_cave().break_thin(THIN)
		await physics_frames(170)
		h.position = _cave()._cell_spot(m[1])
		await physics_frames(20)
		var bot := CaveRobot.new(_cave())
		bot._tc = self
		var lost := Losses.new()
		for leg in [["there", m[2]], ["back", m[1]], ["there again", m[2]]] if m[3] else [["there", m[2]]]:
			var t := Engine.get_physics_frames()
			var ok: bool = await bot.v3._go([leg[1]])
			printerr("    %s, %s: %s, %.0f s, %d hearts lost" % [m[0], leg[0], ok, (Engine.get_physics_frames() - t) / 60.0, lost.n])
			check(ok, "%s, %s: he is at %s\n%s" % [m[0], leg[0], bot.here(), "\n".join(bot.log.slice(-12))])
		check_eq(lost.n, 0, "%s: no heart lost" % m[0])


## "Back to the last niche" puts no load back: from each lamp, every thread he has passed cut, he still gets the lode and out.
func test_from_every_niche_after_a_death() -> void:
	for n: Array in [[Vector2i(12, 26), []], [Vector2i(34, 11), [SHUTTLE]], [Vector2i(27, 63), [SHUTTLE]], [Vector2i(49, 65), [SHUTTLE]], [Vector2i(46, 46), [SHUTTLE, BALE]], [Vector2i(47, 17), [SHUTTLE]],
			[Vector2i(72, 46), [SHUTTLE, LOOM]], [Vector2i(86, 37), [SHUTTLE, LOOM]], [Vector2i(72, 7), [SHUTTLE, LOOM]]]:
		await _open()
		for l in n[1]:
			_cave().webs.cut(l)
		await physics_frames(170)
		_cave().light_niche(n[0])
		_cave().rewind()
		await physics_frames(20)
		var bot := CaveRobot.new(_cave())
		check(await bot.run(self, 900), "from the lamp at %s: the lode and out\n%s" % [n[0], "\n".join(bot.log.slice(-15))])
