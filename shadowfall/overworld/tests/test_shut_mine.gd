extends TestCase
## The Crumbling Vigil's Mine stays shut until the Taproot and the Root Cellars are done (`opens after:` in its new
## file), and says so. Only with the new caves on (flag caves_v3): the old Vigil is never shut.

const VIGIL := "stone/1_the_crumbling_vigil.txt"
const TAPROOT := "caves/01_the_easy_moss_cave.txt"
const CELLARS := "caves/02_the_vine_garden.txt"
const LOOMWAYS := "caves/03_blue_lvl_1.txt"
const STAIR := "caves/05_green_lvl_1.txt"


## Steps onto a Mine, the Vigil's if not said. True when its cave opened.
func _step_in(mine := VIGIL) -> bool:
	Scenes.goto("overworld", {})
	await physics_frames(2)
	var ow = Scenes.screen
	ow._arrive(ow.world.cave_of.find_key(mine))
	await physics_frames(2)
	return Scenes.current == "cave"


func test_old_caves_are_never_shut() -> void:
	Game.flags["caves_v3"] = false
	check(await _step_in(), "the switch is off: open")
	check_eq(Scenes.screen.file, VIGIL, "and it is the old cave")


func test_shut_until_both_are_done() -> void:
	Game.flags["caves_v3"] = true
	check(not await _step_in(), "neither done: shut")
	var ow = Scenes.screen
	check_eq(ow.banner.text, "THE CRUMBLING VIGIL", "it says whose door this is")
	var line: String = ow.banner_line.text
	check("Taproot" in line and "Root Cellars" in line and "roots" in line, "why, and where to go: " + line)
	printerr("    " + line)
	Game.flags["cave_done:" + TAPROOT] = true
	check(not await _step_in(), "one done: shut")
	line = Scenes.screen.banner_line.text
	check(not "Taproot" in line and "Root Cellars" in line, "only the one that is left: " + line)
	Game.flags["cave_done:" + CELLARS] = true
	check(await _step_in(), "both done: open")
	check_eq(Scenes.screen.file, "v3/stone_1_the_crumbling_vigil.txt", "the new Vigil")


func test_a_save_that_finished_it_keeps_it_open() -> void:
	Game.flags["caves_v3"] = true
	Game.flags["cave_done:" + VIGIL] = true
	check(await _step_in(), "done before: open")
	Game.reset()
	Game.flags["caves_v3"] = true
	Game.stones.append("dawn")
	check(not await _step_in(), "Maera's Dawnstone alone, after one cave, does not open it")


func test_the_other_mines_are_open() -> void:
	Game.flags["caves_v3"] = true
	for f in [TAPROOT, CELLARS, "caves/03_the_great_mushroom_hall.txt"]:
		check(CaveV3.shut_by(f).is_empty(), f)


## Of the Weepingwold's Mines only these have their new caves so far, and nobody gets through them without the Dawnstone's dash.
func test_the_new_caves_of_the_weepingwold_wait_for_the_dawnstone() -> void:
	for m: Array in [[LOOMWAYS, "THE LOOMWAYS", "v3/03_the_loomways.txt"], [STAIR, "THE DRIPPING STAIR", "v3/04_the_dripping_stair.txt"]]:
		Game.stones.erase("dawn")
		check(not await _step_in(m[0]), "%s, no Dawnstone: shut" % m[1])
		var ow = Scenes.screen
		check_eq(ow.banner.text, m[1], "it says whose door this is")
		check("Crumbling Vigil" in ow.banner_line.text, "and where the Stone is: " + ow.banner_line.text)
		var at: Vector2i = ow.world.cave_of.find_key(m[0])
		check(RealmProps._shut_mine(ow.world, Vector2(at) * 32.0 + Vector2(16, 16)), "and its mouth is drawn shut")
		Game.stones.append("dawn")
		check(await _step_in(m[0]), "with it: open")
		check_eq(Scenes.screen.file, m[2], "the new cave")


func test_the_other_mines_of_the_weepingwold_keep_their_old_caves() -> void:
	var world := WorldMap.load_realm()
	var n := 0
	for c: Vector2i in world.cave_of:
		if world.land(c) == "weepingwold" and world.cave_of[c] not in [LOOMWAYS, STAIR]:
			n += 1
			check_eq(CaveV3.swap({"file": world.cave_of[c]})["file"], world.cave_of[c], "the old one plays")
			check(CaveV3.shut_by(world.cave_of[c]).is_empty(), "and it is open: " + world.cave_of[c])
	check(n > 0, "there are others (%d)" % n)
