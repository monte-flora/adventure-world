extends TestCase
## Emberhold and its one cave, the Underoak, from the map: New journey, Maera, the Taproot, the well, on inside to the Root Cellars,
## Tollan's cellar, the Vigil, the Dawnstone, out by the Beacon. (The doors between them: caves/tests/test_underoak.gd.) The robot plays each cave for real (foes left out:
## tools/playtest measures those). And old saves: what they had done stays done.

const TAPROOT := "caves/01_the_easy_moss_cave.txt"
const CELLARS := "caves/02_the_vine_garden.txt"
const VIGIL := "stone/1_the_crumbling_vigil.txt"
const NEW := {TAPROOT: "v3/01_the_taproot.txt", CELLARS: "v3/02_the_root_cellars.txt", VIGIL: "v3/stone_1_the_crumbling_vigil.txt"}


func _map() -> Node:
	if Scenes.current != "overworld":
		Scenes.goto("overworld")
	await physics_frames(2)
	for c in Scenes.screen.get_children():
		if c is StoryCard:
			c.queue_free()
	await physics_frames(1)
	return Scenes.screen


## Onto a Mine's square: it can be walked to from home, and the cave that opens is the new one.
func _down(old: String) -> bool:
	var ow := await _map()
	var mine: Vector2i = ow.world.cave_of.find_key(old)
	check(not ow.world.path(ow.world.home, mine).is_empty(), old + ": a way from home")
	ow._arrive(mine)
	await physics_frames(2)
	if Scenes.current == "cave":
		check_eq(Scenes.screen.file, NEW[old], "the new cave")
	return Scenes.current == "cave"


## Into the next area from inside, by the door the last one leads to. What the doors wait for is carried.
func _on_to(old: String) -> void:
	Scenes.goto("cave", {"file": NEW[old], "door": "1", "land": "home"})
	await physics_frames(3)
	check(Scenes.screen.doors.list["1"].open, old + ": its door is open")


func _beat() -> void:
	for m in Scenes.screen.monsters.get_children():
		m.queue_free()
	await physics_frames(1)
	var bot := CaveRobot.new(Scenes.screen)
	check(await bot.run(self), "beaten\n" + "\n".join(bot.log.slice(-20)))
	for i in 200:
		if Scenes.current == "overworld":
			break
		await physics_frames(1)
	check_eq(Scenes.current, "overworld", "out on the map again")


## The Vigil's Stone leads to Vargoth's hall: beat him there, take it, and out.
func _beat_vigil() -> void:
	var v: CaveV3 = Scenes.screen
	v._take(v.level.find("*")[0], "*")
	await physics_frames(80)
	Game.hearts = Game.max_hearts
	var bot := GuardianBot.new(Scenes.screen, {"site": "east"})
	check(await bot.run(self), "Vargoth is beaten")
	Scenes.screen.leave()
	await physics_frames(2)
	check_eq(Scenes.current, "overworld", "out on the map again")


## What someone says first.
func _says(id: String) -> String:
	var c := Conversation.new(id)
	var line := c.page()
	while not c.done:
		if c.is_last_page() and not c.choices().is_empty():
			c.choose(c.choices().size() - 1)
		else:
			c.next_page()
	return line


func _has(node: Node, type) -> bool:
	return node.find_children("*", "Node2D", true, false).any(func(n): return is_instance_of(n, type))


## Living roots over the Vigil's own mouth (other shut Mines have them too)?
func _vigil_rooted(ow) -> bool:
	var at: Vector2 = Vector2(ow.world.cave_of.find_key(VIGIL)) * 32.0 + Vector2(16, 16)
	return ow.find_children("*", "Node2D", true, false).any(func(n): return n is RealmProps.MineRoots and n.global_position.distance_to(at) < 64.0)


func test_emberhold_from_new_journey_to_the_dawnstone() -> void:
	Scenes.goto("title")
	await frames(1)
	Scenes.screen.choose("New journey")
	Scenes.screen.movie.finished.emit()
	await frames(2)
	var ow := await _map()
	check(_says("maera").begins_with("That one was full."), "Maera sends you down")
	check(not _has(ow, RealmProps.WellWater), "the well is dry")
	check_eq(_step(), "Mine", "first the Mine")
	check(not await _down(VIGIL), "the Vigil is shut")
	check(_vigil_rooted(Scenes.screen), "roots over its mouth")
	check("Taproot" in Scenes.screen.banner_line.text, "and says where to go: " + Scenes.screen.banner_line.text)
	check(await _down(TAPROOT), "the Taproot opens")
	await _beat()
	check(_has(await _map(), RealmProps.WellWater), "the well holds water")
	check(_says("tollan").begins_with("Water in the well"), "Tollan has seen it")
	check_eq(_step(), "Return", "back to Maera")
	check(_says("maera").begins_with("You walked out. Now the Root Cellars"), "she sends you on")
	check(Game.stones.is_empty() and Quests.status("main_woods") == "new", "with no Stone, and no next chapter")
	check_eq(_step(), "Root Cellars", "the Cellars next")
	check(_says("maera").begins_with("The Root Cellars"), "and says it again if you ask")
	check(not await _down(VIGIL), "one cave done: the Vigil is still shut")
	check(_vigil_rooted(Scenes.screen), "the roots are still there")
	check(not await _down(CELLARS), "and so are the Root Cellars, from up here")
	check("Taproot" in Scenes.screen.banner_line.text, "the way is through the Taproot: " + Scenes.screen.banner_line.text)
	await _on_to(CELLARS)
	await _beat()
	check(CaveV3.shut_by(CELLARS).is_empty(), "he came out by Tollan's cellar: that way is open now")
	check(_says("tollan").begins_with("A cellar again"), "Tollan has his cellar")
	check(not _says("tollan").begins_with("A cellar again"), "and says so once")
	check(not Game.stones.has("dawn"), "no Stone yet")
	check_eq(_step(), "Vigil", "then the Vigil")
	check(_vigil_rooted(await _map()), "the Beacon's way opens from inside only")
	await _on_to(VIGIL)
	var given := []
	var count := func(stone: String) -> void: given.append(stone)
	Game.stone_taken.connect(count)
	await _beat_vigil()
	check_eq(Game.stones, ["dawn"] as Array[String], "the Dawnstone, from the cave")
	check(not _vigil_rooted(await _map()), "the roots by the Beacon have let go")
	check("memory_dawn" in Game.flags.get("story_queue", []) or Story.seen("memory_dawn"), "and its memory")
	check_eq(_step(), "Tell", "tell Maera")
	check(Game.has_ability(Game.ABILITY_OF["dawn"]), "and what it gives")
	check(_says("maera").begins_with("You came back"), "Maera has a word for it")
	check_eq(Quests.status("main_home"), "done", "the chapter ends with her")
	check_eq(Quests.status("main_woods"), "active", "and the Weepingwold is next")
	check(not _says("maera").begins_with("You came back"), "once")
	check_eq(given, ["dawn"], "the Stone was given once, by the cave")
	Game.stone_taken.disconnect(count)
	for f in NEW:
		check(Game.flags.get("cave_done:" + f, false), f + " counts as done")


## What the main quest asks, by the word that tells its steps apart.
func _step() -> String:
	var text := Quests.step_text("main_home")
	for w in ["Return", "Tell", "Root Cellars", "Vigil", "Mine"]:
		if w in text:
			return w
	return text


## Down all three without a word to Maera in between: she still ends it, and gives nothing.
func test_never_back_to_maera_until_the_stone() -> void:
	Quests.start_main()
	for f in [TAPROOT, CELLARS]:
		Game.flags["cave_done:" + f] = true
	Quests.event("cave:home")
	check_eq(_step(), "Return", "back to Maera")
	await _on_to(VIGIL)
	Scenes.screen.win_treasure()
	Scenes.screen.win_treasure()
	Scenes.screen.leave()
	check_eq(Game.stones, ["dawn"] as Array[String], "one Stone, however often it is given")
	check_eq(_step(), "Return", "still: back to her")
	check(_says("maera").begins_with("You came back"), "she sees it")
	check_eq(Quests.status("main_woods"), "active", "on to the Weepingwold")


func test_the_cellars_before_maera() -> void:
	Quests.start_main()
	for f in [TAPROOT, CELLARS]:
		Game.flags["cave_done:" + f] = true
	Quests.event("cave:home")
	check(_says("maera").begins_with("You walked out. Now the Vigil"), "she skips what is done")
	check_eq(_step(), "Vigil", "and so does the log")


## Tollan has two things to tell: the newest first.
func test_tollans_newest_news_first() -> void:
	Game.flags["cave_done:" + TAPROOT] = true
	Game.flags["cave_done:" + CELLARS] = true
	check(_says("tollan").begins_with("A cellar again"), "the cellar")
	check(_says("tollan").begins_with("Water in the well"), "then the well")


## A save file as the game wrote it before the new caves.
func _load(stones: Array, flags: Dictionary) -> void:
	var path := "user://old_save_test.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "stones": stones, "gloom": 0.1, "hearts": 4, "max_hearts": 5, "gold": 60, "flags": flags, "play_seconds": 900.0}))
	f.close()
	Game.reset()
	check(Game.load_save(path), "it loads")
	DirAccess.remove_absolute(path)


func test_an_old_save_with_the_first_cave_done() -> void:
	_load([], {"cave_done:" + TAPROOT: true, "quests": {"main_home": 1},
		"lost_light": {"gold": 33, "where": {"scene": "cave", "file": TAPROOT, "x": 1200.0, "y": 300.0}}})
	check(_has(await _map(), RealmProps.WellWater), "the well is full already")
	check(not await _down(VIGIL), "the Vigil's way is rooted")
	check_eq(V3Doors.lodes("underoak"), 1, "the first cave's lode counts")
	check(await _down(TAPROOT), "the first Mine is the Taproot now")
	var cave: CaveV3 = Scenes.screen
	for m in cave.monsters.get_children():
		m.queue_free()
	cave.hero.position = cave.lost_light_spot()
	await physics_frames(2)
	check_eq(Game.gold, 93, "gold lost in the old cave waits at the way in")


func test_an_old_save_that_finished_the_old_vigil() -> void:
	_load(["dawn"], {"cave_done:" + VIGIL: true, "quests": {"main_home": -1, "main_woods": 0}})
	check(await _down(VIGIL), "its door stays open")
	check(Scenes.screen.letter(Scenes.screen._lodes[0]) == "." and Scenes.screen.cell_of(Scenes.screen.hero.position).x > 100, "he stands by the empty place of the Stone")
	check_eq(Game.stones, ["dawn"] as Array[String], "one Dawnstone, not two")
	Scenes.goto("overworld")
	check(await _down(TAPROOT), "the mouth is open too")


## Maera gave the Dawnstone after one Mine, before 2026-12-31: whoever has it keeps it, and the Vigil gives no second.
func test_an_old_save_with_maeras_stone() -> void:
	_load(["dawn"], {"cave_done:" + TAPROOT: true, "met:maera": true, "quests": {"main_home": -1, "main_woods": 1}})
	Quests.catch_up()
	check(Game.has_ability(Game.ABILITY_OF["dawn"]), "the Stone and its gift")
	check_eq([Quests.status("main_home"), Quests.step("main_woods")], ["done", 1], "the quests stand where they stood")
	check(_says("maera").begins_with("Keep your lantern lit"), "she sends nobody back")
	check(not await _down(VIGIL), "the Vigil's way is rooted")
	Game.flags["cave_done:" + CELLARS] = true
	await _on_to(VIGIL)
	Scenes.screen.win_treasure()
	Scenes.screen.leave()
	check_eq(Game.stones, ["dawn"] as Array[String], "one Dawnstone")
	check_eq([Quests.status("main_home"), Quests.step("main_woods")], ["done", 1], "nothing moved")


## Old saves in the middle of the chapter: none is stuck.
func test_old_saves_inside_the_first_chapter() -> void:
	_load([], {"cave_done:" + TAPROOT: true, "quests": {"main_home": 0}})
	Quests.catch_up()
	check_eq(_step(), "Return", "the cave counts, though the log had not heard")
	_load([], {"cave_done:" + TAPROOT: true, "met:maera": true, "quests": {"main_home": 1}})
	Quests.catch_up()
	check(_says("maera").begins_with("You walked out"), "on the way back to her: she sends you on")
	check_eq(_step(), "Root Cellars", "the new steps")
	for n in [0, 1]:                                  # the old Vigil's Stone, before a word to her
		_load(["dawn"], {"cave_done:" + VIGIL: true, "quests": {"main_home": n}})
		Quests.catch_up()
		check(_says("maera").begins_with("You came back"), "step %d with the Stone: she ends it" % n)
		check_eq([Quests.status("main_home"), Quests.status("main_woods")], ["done", "active"], "on to the Weepingwold")


## Straight into a cave (`-- --scene=cave --file=...`), then out: beside its own Mine, not in the village (user, 2026-12-31).
func test_out_of_a_cave_is_beside_its_mine_however_you_came_in() -> void:
	for old in NEW:
		for args: Dictionary in [{"file": NEW[old]}, {"file": old}]:
			Scenes.goto("cave", args)
			await physics_frames(2)
			Scenes.screen.leave()
			await physics_frames(3)
			var mine: Vector2i = Scenes.screen.world.cave_of.find_key(old)
			var at: Vector2i = Scenes.screen.hero.cell()
			check(Vector2(at - mine).length() < 1.5, "%s: %s, the Mine is at %s" % [args.file, at, mine])
