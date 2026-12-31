extends TestCase
## Emberhold with its three new caves, from the map: New journey, Maera, the Taproot, the well, the Root Cellars,
## Tollan's cellar, the Vigil shut and then open, the Dawnstone. The robot plays each cave for real (foes left out:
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


func test_emberhold_from_new_journey_to_the_dawnstone() -> void:
	Scenes.goto("title")
	await frames(1)
	Scenes.screen.choose("New journey")
	Scenes.screen.movie.finished.emit()
	await frames(2)
	var ow := await _map()
	check(_says("maera").begins_with("So. You are the one"), "Maera sends you down")
	check(not _has(ow, RealmProps.WellWater), "the well is dry")
	check(not await _down(VIGIL), "the Vigil is shut")
	check("Taproot" in Scenes.screen.banner_line.text, "and says where to go: " + Scenes.screen.banner_line.text)
	check(await _down(TAPROOT), "the Taproot opens")
	await _beat()
	check(_has(await _map(), RealmProps.WellWater), "the well holds water")
	check(_says("tollan").begins_with("Water in the well"), "Tollan has seen it")
	check(not await _down(VIGIL), "one cave done: the Vigil is still shut")
	check(await _down(CELLARS), "the Root Cellars open")
	await _beat()
	check(_says("tollan").begins_with("A cellar again"), "Tollan has his cellar")
	check(not _says("tollan").begins_with("A cellar again"), "and says so once")
	check(not Game.stones.has("dawn"), "no Stone yet")
	check(await _down(VIGIL), "both done: the Vigil opens")
	await _beat()
	check(Game.stones.has("dawn"), "the Dawnstone")
	check(Game.has_ability(Game.ABILITY_OF["dawn"]), "and what it gives")
	check(_says("maera").begins_with("You came back"), "Maera has a word for it")
	for f in NEW:
		check(Game.flags.get("cave_done:" + f, false), f + " counts as done")


## The order most play: back to Maera after the first cave. Her Stone does not open the Vigil.
func test_maeras_stone_is_not_the_key() -> void:
	Quests.start_main()
	Game.flags["cave_done:" + TAPROOT] = true
	Quests.event("cave:home")
	_says("maera")
	check(Game.stones.has("dawn"), "she gives the first Stone")
	check(not await _down(VIGIL), "the Vigil stays shut")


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
	check(not await _down(VIGIL), "the Vigil waits for the Root Cellars")
	check(not "Taproot" in Scenes.screen.banner_line.text and "Root Cellars" in Scenes.screen.banner_line.text, "only for those")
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
	await _beat()
	check_eq(Game.stones, ["dawn"] as Array[String], "one Dawnstone, not two")
	for f in [TAPROOT, CELLARS]:
		check(await _down(f), f + " is open too")
		Scenes.goto("overworld")
