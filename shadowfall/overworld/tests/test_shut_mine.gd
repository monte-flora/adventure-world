extends TestCase
## The Crumbling Vigil's Mine stays shut until the Taproot and the Root Cellars are done (`opens after:` in its new
## file), and says so. Only with the new caves on (flag caves_v3): the old Vigil is never shut.

const VIGIL := "stone/1_the_crumbling_vigil.txt"
const TAPROOT := "caves/01_the_easy_moss_cave.txt"
const CELLARS := "caves/02_the_vine_garden.txt"


## Steps onto the Vigil's Mine. True when its cave opened.
func _step_in() -> bool:
	Scenes.goto("overworld", {})
	await physics_frames(2)
	var ow = Scenes.screen
	ow._arrive(ow.world.cave_of.find_key(VIGIL))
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


func test_a_mine_waits_for_the_powers_its_cave_needs() -> void:
	var shaft := "caves/04_the_old_stone_cave.txt"
	check_eq(CaveV3.swap({"file": shaft}).file, "v3/04_the_old_shaft.txt", "Hollowcrown plays its new caves")
	Game.stones.append("dawn")
	check_eq(CaveV3.shut_by(shaft), PackedStringArray(["stone/2_the_weeping_deep.txt"]), "no climb yet: the Stone that gives it")
	Game.stones.append("leaf")
	check(CaveV3.shut_by(shaft).is_empty(), "with both it is open")
