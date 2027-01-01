extends "res://caves/tests/v3_cellars_run.gd"
## The Root Cellars: each thing it is built on is needed (take one away and the robot stops at that beat), and the
## short cuts that would spoil it can't be made. That the robot beats it five times is in test_v3_robot.gd.


func test_without_the_first_boulder_the_wall_holds() -> void:
	_stops("no first boulder", await _run([[31, 22, "."]]), 20, 34, 14, 22)


func test_rubble_as_rock_stops_in_the_deep_cellar() -> void:
	_stops("rubble made rock", await _run([["B", "#"]]), 2, 28, 4, 22)


func test_without_the_second_boulder_the_floor_holds() -> void:
	_stops("no second boulder", await _run([[12, 18, "."]]), 2, 34, 14, 22)


func test_thin_floor_as_rock_stops_there_too() -> void:
	_stops("thin floor made rock", await _run([["t", "#"]]), 2, 34, 14, 22)


## Without its planks both places are still passed: the roots are the sure way.
func test_the_roots_carry_you_where_the_planks_are_gone() -> void:
	var bot := await _run([["_", "."]])
	check(bot.beaten, "roots all the way\n%s" % "\n".join(bot.log.slice(maxi(0, bot.log.size() - 25))))
	check_eq(Game.hearts, 5, "no heart lost")


func test_the_way_out_is_not_reached_from_the_way_in() -> void:
	var out := func(c: CaveV3, h: HeroSide) -> bool: return not is_instance_valid(h) or c.leaving or (h.position.x > 33.6 * T and h.position.y < 9.0 * T)
	await _never("over the stair from the lip", _off(24, 8, 1.0), 1.0, out)
	await _never("over the stair from the top of the roots", _off(26, 8, 1.0), 1.0, out)
	await _never("off the roots", _roots(26, 9, 1.0), 1.0, out)
	await _never("off the broken landing", _off(31, 13, 1.0), 1.0, out)


func test_the_high_floor_is_not_reached_without_the_stone() -> void:
	var up := func(c: CaveV3, h: HeroSide) -> bool: return h.position.x < 20.0 * T and h.position.y < 19.0 * T
	await _never("off the roots", _roots(25, 14, -1.0), -1.0, up)
	await _never("from the floor", _off(20, 22, -1.0), -1.0, up)
