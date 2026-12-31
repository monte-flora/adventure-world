extends TestCase
## Quests (main chain, goals, rewards) and dialogue (people.json talk nodes).


func _talk(id: String, picks := []) -> Conversation:
	var c := Conversation.new(id)
	var guard := 0
	while not c.done and guard < 50:
		guard += 1
		if not c.choices().is_empty():
			c.choose(picks.pop_front() if not picks.is_empty() else c.choices().size() - 1)
		else:
			c.next_page()
	return c


func test_main_quest_gives_the_dawnstone() -> void:
	Quests.start_main()
	check_eq(Quests.status("main_home"), "active", "starts")
	check(Quests.step_text("main_home").contains("Mine"), "step 1 is the Mine")
	check_eq(Quests.step_target("main_home"), "mine:home", "the arrow points at the Mine")
	check(not Quests.event("cave:home"), "in and out again is not enough")
	Game.flags["cave_done:caves/01_the_easy_moss_cave.txt"] = true
	check(Quests.event("cave:home"), "beat the cave")
	check_eq(Quests.step("main_home"), 1, "now go back")
	_talk("maera")
	check_eq(Quests.step("main_home"), 2, "she sends you on")
	check(Quests.step_text("main_home").contains("Root Cellars"), "to the Root Cellars")
	check(Game.stones.is_empty(), "with no Stone")
	_talk("maera")
	check_eq(Quests.step("main_home"), 2, "asking again changes nothing")
	Game.flags["cave_done:caves/02_the_vine_garden.txt"] = true
	Quests.event("cave:home")
	check(Quests.step_text("main_home").contains("Vigil"), "then the Vigil")
	Game.take_stone("dawn")
	Quests.event("cave:home")
	check_eq(Quests.step_target("main_home"), "person:maera", "tell her")
	_talk("maera")
	check_eq(Quests.status("main_home"), "done", "Maera ends it")
	check_eq(Game.stones, ["dawn"] as Array[String], "one Dawnstone")
	check(Game.has_ability("dash"), "the Dawnstone gives Wraithstep")
	check_eq(Game.gold, 20, "reward gold")
	check_eq(Quests.status("main_woods"), "active", "the next chapter starts")


func test_defeat_goals_count_kills() -> void:
	Quests.start("main_woods")
	Quests.advance("main_woods")
	for i in 3:
		Quests.event("defeat:woods:slime")
	Quests.event("defeat:lake:slime")
	check_eq(Quests.step("main_woods"), 1, "3 of 4 (the lake doesn't count)")
	Quests.event("defeat:woods:spider")
	check_eq(Quests.step("main_woods"), 2, "4: next step")
	Quests.start("main_ruins")
	Quests.advance("main_ruins")
	for i in 3:
		Quests.event("defeat:ruins:thornling")
	check_eq(Quests.step("main_ruins"), 1, "only the risen dead count")


func test_stone_goal_opens_by_itself() -> void:
	for s in ["dawn", "leaf", "tide", "crown"]:
		Game.take_stone(s)
	Quests.start("main_desert")
	check_eq(Quests.step("main_desert"), 0, "4 stones: gate shut")
	Game.take_stone("frost")
	Quests.check_goals()
	check_eq(Quests.step("main_desert"), 1, "5 stones: through")


func test_whole_main_quest_reaches_the_king() -> void:
	Quests.start_main()
	var guard := 0
	while Quests.status("main_gate") != "done" and guard < 200:
		guard += 1
		for id in Quests.active():
			var g: String = Quests._step_dict(id, Quests.step(id)).get("goal", "")
			if g.begins_with("defeat:"):
				var p := g.split(":")
				Quests.event("defeat:%s:%s" % [p[1], "slime" if p[2] == "any" else p[2]])
			elif g.begins_with("stones:"):
				Quests.check_goals()
			elif g.begins_with("done:"):
				Game.flags["cave_" + g] = true
				Quests.check_goals()
			elif g.begins_with("stone:"):                # the Dawnstone: a cave gives it
				Game.take_stone(g.trim_prefix("stone:"))
				Quests.check_goals()
			elif g != "":
				Quests.event(g)
			else:
				_talk(Quests.step_target(id).trim_prefix("person:"))
	check_eq(Quests.status("main_gate"), "done", "the Shadow King falls")
	check_eq(Game.stones.size(), 7, "all 7 stones on the way")


func test_side_quest_by_dialogue() -> void:
	var c := Conversation.new("wren")
	check(c.page().contains("hound"), "Wren asks")
	c.next_page()
	check_eq(c.choice_texts().size(), 2, "2 choices")
	c.choose(0)
	check_eq(Quests.status("lost_hound"), "active", "accepted")
	check(Conversation.visible("ash"), "now the hound shows")
	_talk("ash")
	check_eq(Quests.step("lost_hound"), 1, "found him")
	check(not Conversation.visible("ash"), "and he's gone home")
	_talk("wren")
	check_eq(Quests.status("lost_hound"), "done", "done")
	check_eq(Vitals.count("shard"), 1, "a heart shard")


func test_smith_opens_the_forge_and_takes_ore() -> void:
	var c := _talk("garrick", [1, 0])
	check_eq(Quests.status("ore_for_the_forge"), "active", "took the work")
	Vitals.give("sun_ore", 3)
	check_eq(Quests.step("ore_for_the_forge"), 0, "giving alone isn't an event")
	Quests.check_goals()
	_talk("garrick")
	check_eq(Quests.status("ore_for_the_forge"), "done", "ore handed over")
	check_eq(Vitals.count("sun_ore"), 0, "ore taken")
	check(Sigils.owned().has("keen_edge"), "a sigil")
	c = Conversation.new("garrick")
	c.next_page()
	c.choose(0)
	check(c.done and c.then == "forge", "the forge opens")


func test_first_time_and_names_fill_in() -> void:
	Game.flags["hero_name"] = "Kael"
	var c := Conversation.new("maera")
	check(c.page().contains("Kael"), "{hero} filled in")
	_talk("maera")
	check(not Conversation.new("maera").first_time, "only the first time")
	check_eq(Conversation.new("tamsin").name(), "Tamsin the Pedlar", "name")


func test_every_person_talks() -> void:
	Quests.start_main()
	for p in RulesData.get_file("people").get("people", []):
		var c := _talk(p["id"])
		check(c.done, p["id"] + " finishes talking")
		for node in p["talk"].values():
			for v in node:
				for cond in v.get("if", []):
					Conversation.check_condition(cond, false)


func test_the_chapters_follow_the_map() -> void:
	var chain := ["main_home"]
	while Quests.quest(chain[-1]).has("next"):
		chain.append(Quests.quest(chain[-1])["next"])
	check_eq(chain, ["main_home", "main_woods", "main_ruins", "main_lake", "main_frost", "main_desert", "main_swamp", "main_gate"], "the map's order")
	check_eq(chain.slice(0, 7).map(func(id): return Quests.quest(id)["relic"]), Game.STONES, "and the Stones'")


func test_every_hunt_is_for_a_foe_of_that_land() -> void:
	for id in Quests._all():
		for s in Quests.steps(id):
			var g: PackedStringArray = (str(s.get("goal", "")) if s is Dictionary else "").split(":")
			if g[0] == "defeat":
				check(g[2] == "any" or g[2] in MapMonster.OF_LAND[WorldMap.realm_id(g[1])], "%s: %s" % [id, g])


## Saves from when the Mere came before Hollowcrown.
func test_a_save_in_the_old_order_still_reaches_the_wintermarch() -> void:
	Game.flags["quests"] = {"main_home": -1, "main_woods": -1, "main_lake": 1}
	Quests.event("cave:lake")
	_talk("corran")
	check_eq(Quests.status("main_ruins"), "active", "Hollowcrown is still to come")
	check_eq(Quests.status("main_frost"), "new", "before the Wintermarch")
	Quests.advance("main_ruins")
	Quests.advance("main_ruins")
	_talk("aldric")
	check_eq(Quests.status("main_frost"), "active", "both done: on to Hrefna")
	Game.flags["quests"] = {"main_home": -1, "main_woods": -1, "main_lake": -1, "main_ruins": 2}
	_talk("aldric")
	check_eq(Quests.status("main_frost"), "active", "or halfway through Hollowcrown")


func test_the_king_closes_what_is_open() -> void:
	Game.flags["quests"] = {"main_home": -1, "main_woods": 1, "lost_hound": 0}
	Quests.king_fell()
	check_eq(Quests.active(), ["lost_hound"], "only the side quest stays open")
	check_eq(Game.gold, 0, "a chapter you never finished pays nothing")
	check_eq(Quests.status("main_ruins"), "new", "and none starts")


const OWN := {"maera": 1, "garrick": 1, "tamsin": 1, "wren": 1, "bram": 1, "isolde": 1, "tollan": 1, "wenna": 2, "oswin": 2,
	"ash": 2, "aldric": 3, "brother_cael": 3, "corran": 4, "nessa": 4, "hrefna": 5, "jorund": 5, "sefa": 6, "vesh": 6,
	"morwen": 7, "grub": 7, "deserter": 7, "brother": 7}


## The line each has at a point of the story: `n` chapters done, then an ending.
func _line(id: String, n: int, ending := "") -> String:
	Game.reset()
	var quests := {}
	for i in n:
		Game.take_stone(Game.STONES[i])
		quests[["main_home", "main_woods", "main_ruins", "main_lake", "main_frost", "main_desert", "main_swamp"][i]] = -1
	if n >= 3:
		Game.flags["aldric_carried"] = true
	Game.flags["quests"] = quests
	Game.flags["met:" + id] = true
	if ending != "":
		Game.flags["ending:" + ending] = true
	return Conversation.new(id).page()


func test_everyone_has_a_line_all_through_the_story() -> void:
	for p in RulesData.get_file("people")["people"]:
		var id: String = p["id"]
		check(OWN.has(id), id + " has a land")
		for when in [[0], [OWN.get(id, 1)], [7], [7, "kill"], [7, "seal"], [7, "mercy"]]:
			check(_line.bindv([id] + when).call() != "", "%s at %s" % [id, when])
		if id not in ["ash", "brother"]:              # nobody meets him before the 7th
			check(_line(id, 0) != _line(id, 7), id + " says something else at 7 Stones")


## Row by row, section 2.11 of the design.
func test_the_lines_move_as_the_story_does() -> void:
	for row in [["maera", 3, "lower than you did"], ["maera", 7, "Seven. I kept one"], ["garrick", 5, "handle's marked you"],
			["tamsin", 4, "Trade's up"], ["wren", 2, "Sing it with me"], ["wren", 6, "Ring the bells"], ["bram", 5, "spire's a castle"],
			["isolde", 7, "sings to things"], ["tollan", 3, "Three Stones"], ["tollan", 6, "Barley's in"], ["wenna", 2, "So do I, now"],
			["oswin", 2, "stopped asking"], ["aldric", 3, "worse habit"], ["brother_cael", 3, "A captain"], ["corran", 4, "No bells"],
			["nessa", 4, "climb up and light it"], ["hrefna", 5, "gone north"], ["jorund", 5, "Still holding"], ["sefa", 6, "Still three"],
			["vesh", 6, "remember more than that"], ["morwen", 7, "Something older"], ["grub", 6, "Fog's been talking"], ["deserter", 7, "Then it closes"]]:
		check(row[2] in _line(row[0], row[1]), "%s at %d: %s" % [row[0], row[1], _line(row[0], row[1])])
		if row[1] < 7 and row[0] != "wren":
			check(not row[2] in _line(row[0], row[1] - 1), "%s: not before" % row[0])


func test_wrens_hound_can_still_be_asked_for() -> void:
	for n in [0, 2, 6]:
		_line("wren", n)
		_talk("wren", [0])
		check_eq(Quests.status("lost_hound"), "active", "with %d Stones" % n)


func test_hrefna_offers_the_wolves_of_the_pass() -> void:
	for ending in ["", "kill", "seal", "mercy"]:
		check(_line("hrefna", 4) != "" and Conversation.new("hrefna").node.get("next", "") == "", "not before her chapter is done")
		_line("hrefna", 5, ending)
		_talk("hrefna", [1])
		check_eq(Quests.status("wolves_of_the_pass"), "new", "'Not now' leaves it open")
		_talk("hrefna", [0])
		check_eq(Quests.step("wolves_of_the_pass"), 0, "taken on %s" % ending)
		if ending == "":
			check(Conversation.new("hrefna").page().begins_with("Five, "), "a reminder")
		for i in 5:
			Quests.event("defeat:frost:frost_wolf")
		check_eq(Quests.step("wolves_of_the_pass"), 1, "five wolves")
		_talk("hrefna")
		check_eq(Quests.status("wolves_of_the_pass"), "done", "back to her")
		check(Game.gold == 40 and Sigils.owned().has("steady"), "her thanks")
		check(Conversation.new("hrefna").node.get("next", "") == "", "and she asks no more")


func test_every_page_fits_the_box() -> void:
	Game.flags["hero_name"] = "Wanderer"
	for p in RulesData.get_file("people")["people"]:
		var c := Conversation.new(p["id"])
		for node in p["talk"].values():
			for v in node:
				for page in v.get("say", []):
					check(page.length() <= 150 and load("res://ui/dialogue_box.gd").paginate(c.fill(page)).size() == 1, "%s: one page: %s" % [p["id"], page])
