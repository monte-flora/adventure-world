extends TestCase
## Hollowcrown's three caves: the robot's time, the way back from every place (V3Ways), every chest, and that what each
## cave teaches is needed: take the move away and the robot stops there.

const SHAFT := "v3/04_the_old_shaft.txt"
const T := 32.0

var ways: V3Ways
var high := 0                                     # the highest row he stood in


## changes: [col, row, letters]. without: powers he hasn't got. setup: called with the cave before he starts.
func _run(file: String, changes := [], without := [], setup := Callable()) -> CaveRobot:
	Game.reset()
	Game.max_hearts = 5
	Game.hearts = 5
	CaveV3.lend_powers(file)
	for w in without:
		Game.stones.erase(Game.ABILITY_OF.find_key(w))
	var args := {"file": file, "foes": false}
	if not changes.is_empty():
		var lines := FileAccess.get_file_as_string(Paths.level(file)).split("\n")
		var first := range(lines.size()).filter(func(i): return lines[i].begins_with("####"))[0] as int
		for c in changes:
			var l := lines[first + c[1]]
			lines[first + c[1]] = l.substr(0, c[0]) + c[2] + l.substr(c[0] + c[2].length())
		args = {"text": "\n".join(lines), "foes": false}
	Scenes.goto("cave", args)
	await physics_frames(2)
	if setup.is_valid():
		setup.call(Scenes.screen)
	var bot := CaveRobot.new(Scenes.screen)
	ways = V3Ways.on(bot)
	high = 999
	var took := [false]
	var watch := func() -> void:
		if is_instance_valid(bot.h) and bot.h.is_on_floor():
			high = mini(high, bot.here().y)
			if not took[0] and not bot._has("*"):          # everything has run and fallen: is all of it still two-way?
				took[0] = true
				ways.look()
	get_tree().physics_frame.connect(watch)
	bot.beaten = await bot.run(self)
	get_tree().physics_frame.disconnect(watch)
	return bot


func _last(bot: CaveRobot, n := 12) -> String:
	return "\n" + "\n".join(bot.log.slice(maxi(0, bot.log.size() - n)))


## One clean run: in time, unhurt, no square he can't get back from, and every chest open to him.
func _whole(file: String) -> void:
	var t := Engine.get_physics_frames()
	var bot := await _run(file)
	var s := (Engine.get_physics_frames() - t) / 60.0
	printerr("    %s: %s in %.0f s" % [file, bot.beaten, s])
	check(bot.beaten and Game.hearts == 5, "%s: the lode and out, unhurt%s" % [file, _last(bot)])
	check(s > 105.0 and s < 140.0, "%s takes the robot %.0f s" % [file, s])
	check(ways.traps.is_empty(), "%s: nothing he can get into and not out of: %s" % [file, ways.traps])
	var lf := LevelFile.load_file(Paths.level(file))
	for c in lf.find("C"):
		check(ways.chests.has(c), "%s: the chest at %s can be had, and he comes back" % [file, c])


func test_the_old_shaft() -> void:
	await _whole(SHAFT)


func test_shaft_no_dash_stops_at_the_fallen_floor() -> void:
	var bot := await _run(SHAFT, [], ["dash"])
	check(not bot.beaten and high >= 97, "row %d%s" % [high, _last(bot)])


func test_shaft_no_climb_stops_at_the_first_chimney() -> void:
	var bot := await _run(SHAFT, [], ["climb"])
	check(not bot.beaten and high >= 95, "row %d%s" % [high, _last(bot)])


## No stone, no lift: with the first, second, ... stone gone he gets that far up and no further.
func test_shaft_every_kibble_needs_its_stone() -> void:
	for s in [[[[33, 85, "."]], 84], [[[67, 68, "."], [65, 62, "."]], 61], [[[51, 32, "."]], 29], [[[34, 41, "."]], 29], [[[17, 33, "."]], 29]]:
		var bot := await _run(SHAFT, s[0])
		check(not bot.beaten and high >= s[1], "without the stone at %s: row %d%s" % [s[0][0], high, _last(bot)])

