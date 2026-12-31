extends "v3_cellars_run.gd"
## Forwards and backwards: from the top of the way out he can go down again two ways (the stair's hole, the old shaft).
## Wherever that leaves him he gets out again, with the cave as he left it and after "Back to the last niche".

const DOORSTEP := Vector2i(52, 8)                 # the top of the shaft; the door is at (36, 8)
const DIVES := {"down the stair's hole": Vector2i(31, 8), "down the old shaft": Vector2i(51, 9), "onto the shaft's old floor": Vector2i(51, 26), "down the hoist": Vector2i(52, 40)}


class ToTheTop extends CaveRobot:
	func _done() -> bool:
		return super() or (h.position.y < 9.0 * 32.0 and h.position.x > 40.0 * 32.0)


func _cave() -> CaveV3:
	return Scenes.screen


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
	for d in DIVES:
		await _played()
		await _dive(DIVES[d])
		printerr("    %s: to %s" % [d, _cave().cell_of(_cave().hero.position)])
		if d == "down the stair's hole":
			check_eq(_traps(Vector2i(36, 8)), [], "no square he can get to is a trap")
		var bot := CaveRobot.new(_cave())
		check(await bot.run(self), "%s, and out again\n%s" % [d, _tail(bot)])


func test_down_again_after_back_to_the_last_niche() -> void:
	for d in DIVES:
		await _played()
		_cave().rewind()                             # every stone home, every thin floor whole; the walls stay down
		await physics_frames(10)
		await _dive(DIVES[d])
		var bot := CaveRobot.new(_cave())
		check(await bot.run(self), "%s, and out again\n%s" % [d, _tail(bot)])


## Even with the last wall still up: it breaks from the hoist's side as well.
func test_the_last_wall_breaks_from_behind() -> void:
	var bot := await _run([["*", "."], [47, 68, "*"]], Vector2i(48, 68))
	check(bot.beaten, "through it, and the stone brought back\n%s" % _tail(bot))
