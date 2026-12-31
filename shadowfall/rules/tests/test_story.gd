extends TestCase
## The story scenes as data and flags (rules/story.gd, rules/data/story.json).


func test_every_stone_has_a_memory_and_every_line_fits() -> void:
	for s in Game.STONES:
		check(not Story.scene("memory_" + s).is_empty(), s + " has a memory")
	for id in RulesData.get_file("story")["scenes"]:
		check(str(Story.scene(id).get("title", "")) != "", id + " has a title")
		var all := Story.lines(id)
		for l in all.duplicate():
			for after in l.get("then", []):
				all.append_array(after)
		for l in all:
			check(["say", "voice", "pic", "wait", "choice", "hold"].any(func(k): return l.has(k)), "%s: a known kind of line %s" % [id, l])
			var text: String = l.get("words", l.get("say", l.get("voice", "")))
			check(text.length() <= 110, "%s: at most 110 characters: %s" % [id, text])
			check(not "{" in text + str(l.get("who", "")), "%s: every name filled in: %s" % [id, text])


func test_the_first_and_the_fifth_stone_say_what_it_weighs() -> void:
	for i in Game.STONES.size():
		Game.take_stone(Game.STONES[i])
		var second: String = Story.lines("memory_" + Game.STONES[i])[1].get("say", "")
		check_eq("lantern, with a Stone hung" in second or "mark across your palm" in second, i in [0, 4], "Stone %d" % (i + 1))


func test_names_fill_in_everywhere() -> void:
	check_eq(Story.fill("{hero} {blade} {prince} {evening}"), "Wanderer Emberwake Hesperon Vesperane", "story cards")
	check_eq(Conversation.new("maera").fill("{blade} {prince} {evening}"), "Emberwake Hesperon Vesperane", "talks")
	Game.flags["quests"] = {"main_gate": 1}
	check("Emberwake" in Quests.step_text("main_gate"), "the quest log names the blade")
	var relic: Dictionary = Story.lines("memory_dawn")[0]
	check_eq(relic["who"], "The Dawnstone", "the relic card's title")
	check_eq(relic["say"], "Wanderer raises the Dawnstone. For a heartbeat the land remembers the sun. 1 of 7.", "and words")
	check("raises Thornheart." in Story.lines("memory_leaf")[0]["say"], "Thornheart takes no 'the'")


func test_each_stone_queues_its_memory_once() -> void:
	for s in Game.STONES:
		Game.take_stone(s)
		Game.take_stone(s)
	check_eq(Game.flags["story_queue"], Game.STONES.map(func(s): return "memory_" + s), "one each, in the order taken")
	Game.flags["story_queue"] = []
	Game.flags["seen:memory_dawn"] = true
	Story.queue("memory_dawn")
	check_eq(Story.next_due(), "", "a scene already seen isn't queued again")


func test_old_save_gets_unread_memories_and_plays_nothing() -> void:
	Game.from_dict({"version": 1, "stones": ["dawn", "leaf", "crown"], "flags": {}})
	check_eq(Story.next_due(), "", "nothing plays")
	check_eq(Story.entries().map(func(e): return e.unread), [true, true, true, true], "3 Stones and a voice unread")
	Scenes.goto("overworld")
	await frames(3)
	check(not get_tree().paused, "the map is free")


func test_a_queued_memory_survives_a_save() -> void:
	Game.take_stone("dawn")
	Game.save()
	Game.reset()
	Game.load_save()
	check_eq(Story.next_due(), "memory_dawn", "still to play, not missed")
	check_eq(Story.entries(), [], "and not in Memories yet")
