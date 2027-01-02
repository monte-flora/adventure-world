extends "v3_cellars_run.gd"
## Forwards and backwards: from the top of the way out he can go down again two ways (the stair's hole, the old shaft), and from the landings of the lower half.
## Wherever that leaves him he gets out again, with the cave as he left it and after "Back to the last niche".

const DOOR := Vector2i(36, 8)
const DIVES := {"down the stair's hole": Vector2i(31, 8), "down the old shaft": Vector2i(63, 9), "onto the shaft's old floor": Vector2i(63, 26), "down the capstone's hole": Vector2i(44, 32), "down the Hoist": Vector2i(118, 24), "down the Weighway": Vector2i(80, 35)}


class ToTheTop extends CaveRobot:
	func _done() -> bool:
		return super() or (h.position.y < 9.0 * 32.0 and h.position.x > 40.0 * 32.0)


func _tail(bot: CaveRobot) -> String:
	return "\n".join(bot.log.slice(-25))


## The cave as a player leaves it: every wall down, every stone where he pushed it, the lode taken.
func _played() -> void:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": CELLARS, "foes": false})
	await physics_frames(2)
	var bot := ToTheTop.new(Scenes.screen)
	await bot.run(self)
	check(is_instance_valid(bot.cave) and not bot.cave.leaving and bot.h.position.y < 9.0 * T, "up to the doorstep\n%s" % _tail(bot))


func _dive(at: Vector2i) -> void:
	var h: HeroSide = _cave().hero
	h.ix = 0.0
	h.iy = 0.0
	h.jump_held = false
	h.state = HeroSide.NORMAL
	h.velocity = Vector2.ZERO
	h.position = _cave()._cell_spot(at)
	h.fall_top = h.position.y
	await physics_frames(150)
	Game.hearts = 5


## Every square he can get to from here, and which of them have a way to `goal`.
func _traps(goal: Vector2i) -> Array:
	var v = CaveRobot.new(_cave()).v3
	var back := {}
	var seen := {}
	for c in v._reachable():
		seen[c] = true
		for m in v.moves(c):
			back.get_or_add(m[1], []).append(c)
	var out := {goal: true}
	var q := [goal]
	while not q.is_empty():
		for c in back.get(q.pop_front(), []):
			if not out.has(c):
				out[c] = true
				q.append(c)
	check(seen.has(goal), "the goal is among the %d squares" % seen.size())
	return seen.keys().filter(func(c): return not out.has(c) and _cave().letter(c + Vector2i.DOWN) != "^")


func test_down_again_with_the_cave_as_he_left_it() -> void:
	await _played()
	for d in DIVES:
		await _dive(DIVES[d])
		printerr("    %s: to %s" % [d, _cave().cell_of(_cave().hero.position)])
		check_eq(_traps(DOOR), [], "%s: no square he can get to is a trap" % d)
		var bot := ToTheTop.new(_cave())
		await bot.run(self)
		check(_cave().hero.position.y < 9.0 * T, "%s, and out again\n%s" % [d, _tail(bot)])


func test_down_again_after_back_to_the_last_niche() -> void:
	await _played()
	for d in DIVES:
		_cave().rewind()                             # every stone home, every thin floor whole; the walls stay down
		await physics_frames(10)
		await _dive(DIVES[d])
		var bot := ToTheTop.new(_cave())
		await bot.run(self)
		check(_cave().hero.position.y < 9.0 * T, "%s, and out again\n%s" % [d, _tail(bot)])
	var last := CaveRobot.new(_cave())
	check(await last.run(self), "and out by the door\n%s" % _tail(last))
