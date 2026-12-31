extends TestCase
## The throne's choice, its three endings and the Emberhold epilogue (rules/story.gd ENDINGS, boss/boss.gd
## _ending, story.json, people.json), as a player meets them.


func _card(host: Node = null) -> StoryCard:
	for c in (host if host else Scenes.screen).get_children():
		if c is StoryCard and not c.is_queued_for_deletion():
			return c
	return null


## Every line up to the next choice or hold, or the end of this scene. Returns what was said.
func _read(c: StoryCard) -> Array:
	var said := []
	while c.is_inside_tree() and not c.line().has("choice") and not c.line().has("hold"):
		said.append(c.words.text)
		c.clock = 100.0                       # a card that has to be waited for has been
		c._fade.custom_step(9.0)
		c.press(c.line().get("key", "jump"))
	return said


## At the throne with the fight already won; picks choice i.
func _choose(i: int) -> void:
	Game.flags["shadow_king_beaten"] = true
	Scenes.goto("boss", {"choice": true})
	await frames(2)
	var c := _card()
	_read(c)
	for k in i:
		c.press("move_down")
	c.press("jump")
	await frames(1)


func _endings() -> Array:
	return Story.ENDINGS.keys().filter(func(e): return Game.flags.has("ending:" + e))


func _mercy_to_emberhold() -> void:
	await _choose(2)
	var c := _card()
	_read(c)
	c.clock = 12.0
	await frames(2)
	_read(c)
	await frames(1)
	_read(_card())
	await frames(1)
	_read(_card())
	await frames(3)


func test_the_robot_wins_and_lands_on_the_choice() -> void:
	Scenes.goto("boss")
	await physics_frames(2)
	var screen = Scenes.screen
	screen.set_meta("test", true)
	var bot := ThroneBot.new()
	screen.fight = ThroneFight.new(1)
	for i in 240 * 60:
		bot.drive(screen.fight)
		screen.fight.tick(1.0 / 60.0)
		if screen.fight.state == "finale" or screen.fight.lost:
			break
	check_eq(screen.fight.state, "finale", "the robot knocks the crown off")
	await physics_frames(60 * 9)
	var c := _card()
	check(c != null, "the choice's scene plays")
	if c == null:
		return
	check(get_tree().paused, "over a still hall")
	check_eq(Audio.track, "", "in silence")
	check_eq(c.lines[0], {"pic": "kneel_old"}, "with the kneeling old man")
	c.press("pause")
	check_eq(c.line().get("choice"), ["Strike.", "Seal the Gate.", "Take up the crown."], "ESC goes to the choice")
	c.press("pause")
	check(c.is_inside_tree(), "which can't be skipped")
	check_eq(Story.ending(), "", "nothing is chosen yet")


func test_strike_and_seal() -> void:
	for i in 2:
		Game.reset()
		await _choose(i)
		var id: String = ["kill", "seal"][i]
		check_eq(_endings(), [id], "exactly one ending")
		var said := _read(_card())
		check("Return to the throne from the Journey page" in said[-1], id + ": says how to choose again")
		await frames(2)
		check_eq(Scenes.current, "title", id + ": then the title")
		check_eq(Story.ending_due(), "", id + ": told")
		Game.reset()
		Scenes.screen.choose("Continue")
		_card().clock = 9.0                   # the morning's hold
		await frames(2)
		check_eq(Scenes.current, "overworld", id + ": Continue is the realm")
		check_eq(Story.ending(), id, id + ": saved")


func test_mercy_the_stair() -> void:
	await _choose(2)
	check_eq(_endings(), ["mercy"], "exactly one ending")
	var c := _card()
	c.press("pause")
	check(c.line().has("hold"), "ESC goes to the stair")
	check(c.prompt.text.begins_with("Hold [") and not "INTERACT" in c.prompt.text, "with the key's name: " + c.prompt.text)
	Input.action_press("interact")
	await frames(60 * 3)
	Input.action_release("interact")
	var at := c.clock
	check(at > 2.5 and at < 3.5, "3 s down")
	check(c.words.text == "You'd use it well." and Audio.ducked, "the voice at 2 s")
	await frames(30)
	check_eq(c.clock, at, "letting go keeps the way down")
	c.press("pause")
	check_eq(c.clock, at, "and it can't be skipped")
	Input.action_press("interact")
	await frames(int((11.0 - at) * 60))
	check_eq(c.words.text, "There is not enough.", "the voice's last at 10 s")
	await frames(62)
	Input.action_release("interact")
	check(not c.line().has("hold"), "12 s of holding is the bottom")
	c._fade.custom_step(9.0)
	c.press("jump")
	check_eq(c.line().get("key"), "attack", "only the blade goes on")
	c.press("attack")
	check_eq(c.words.text, "You break Emberwake across the lantern.", "it breaks")


func test_the_dark_days_can_not_be_hurried() -> void:
	for id in ["ending_mercy", "throne_choice"]:
		Game.flags["seen:" + id] = true
	Game.flags["ending:mercy"] = true
	Game.flags["shadow_king_beaten"] = true
	Scenes.goto("boss", {"choice": true})
	await frames(2)
	var c := _card()
	c._fade.custom_step(9.0)
	c.press("jump")
	check_eq(c.index, 0, "not yet")
	await frames(60 * 4 + 2)
	c.press("jump")
	check_eq(c.index, 1, "after 4 s it can be passed")
	c.press("pause")
	await frames(1)
	check("On the third morning" in _card().words.text, "ESC: the third morning still comes")


func test_mercy_to_the_end() -> void:
	await _mercy_to_emberhold()
	check_eq(Scenes.current, "overworld", "Emberhold")
	var ow = Scenes.screen
	check_eq(ow.world.land(ow.hero.cell()), "emberhold", "at home")
	check_eq(Audio.track, "overworld", "the realm's tune")
	check_eq(Game.gloom, 0.0, "no gloom")
	Game.tick(600.0)
	check_eq(Game.gloom, 0.0, "and none comes back")
	check(ow.monsters.all(func(m): return ow.world.land(Vector2i(m.position / LevelFile.TILE)) != "emberhold"), "no monsters at home")
	check_eq(Quests.step_text("epilogue"), "Warm your hands at the watch-fire.", "the log")
	var stone: Vector2i = ow.world.waystones.find_key("emberhold")
	ow.light_waystone(stone)
	await frames(2)
	check(_card() == null, "the Beacon waits for Maera's word")
	var maera: Person = ow.people.filter(func(p): return p.id == "maera")[0]
	ow.talk(maera)
	var pages := []
	while ow.box.is_open() and pages.size() < 20:
		pages.append([ow.box.speaker_label.text, ow.box.pages[0]])
		ow.box.text.visible_characters = -1
		ow.box.advance()
		await frames(1)
	check_eq(pages.size(), 6, "her six pages")
	check_eq(pages[4][0], "", "the fifth is nobody's")
	check(Game.flags.has("epilogue_maera"), "told")
	check_eq(Quests.step_text("epilogue"), "Go up to the Ember Beacon.", "the log moves on")
	ow.light_waystone(stone)
	await frames(2)
	var c := _card()
	check(c != null, "the last scene, at the Beacon")
	if c == null:
		return
	check_eq(_read(c)[-1], "THE END", "to the end")
	await frames(2)
	check(Game.flags.has("the_end") and Quests.status("epilogue") == "done", "the end")
	check(not get_tree().paused and Scenes.current == "overworld", "and the realm is free to walk")
	ow.light_waystone(stone)
	await frames(2)
	check(_card() == null, "once")


func test_continue_goes_on_from_where_it_was() -> void:
	Game.from_dict({"stones": Game.STONES, "flags": {"shadow_king_beaten": true}})
	Game.save()
	for step in [["throne_choice", "boss"], ["ending_mercy_days", "boss"], ["", "overworld"]]:
		Scenes.goto("title")
		await frames(1)
		Game.reset()
		Scenes.screen.choose("Continue")
		await frames(2)
		check_eq(Scenes.current, step[1], "Continue: " + step[1])
		check_eq(Story.ending_due(), step[0], "due: " + step[0])
		if step[1] == "boss":
			check(_card() != null and Scenes.screen.fight == null, "a card, no fight")
		if step[0] == "throne_choice":
			Game.flags.merge({"ending:mercy": true, "seen:throne_choice": true, "seen:ending_mercy": true})
		else:
			Game.flags.merge({"seen:ending_mercy_days": true, "seen:ending_mercy_morning": true})
		Game.save()


func test_return_to_the_throne() -> void:
	Game.flags.merge({"shadow_king_beaten": true, "ending:mercy": true, "seen:throne_choice": true, "seen:ending_mercy": true,
		"seen:ending_mercy_days": true, "seen:ending_mercy_morning": true, "seen:ending_mercy_final": true,
		"epilogue_maera": true, "the_end": true})
	for id in RulesData.get_file("story")["scenes"]:
		Game.flags["seen:" + id] = not id in ["ending_kill", "ending_seal"]
	Quests.start("epilogue")
	Scenes.goto("overworld")
	await frames(2)
	Scenes.pause()
	await frames(2)
	var p = Scenes._pause
	p.show_tab(p.TABS.find("JOURNEY"))
	p.show_memories(true)
	await frames(2)
	for i in p.rows.size():
		p.cursor = i
		p._draw_rows()
		await frames(1)
		check(p.rows[i].label.is_visible_in_tree() and p.rows[i].label.get_global_rect().end.y <= p._hint.position.y, "every memory can be seen: " + p.rows[i].text)
	var row: Array = p.rows.filter(func(r): return r.text == "Return to the throne")
	check_eq(row.size(), 1, "in Memories")
	row[0].ok.call()
	await frames(2)
	check(_endings().is_empty() and not Game.flags.has("epilogue_maera") and not Game.flags.has("the_end"), "the ending is taken back")
	check_eq(Quests.status("epilogue"), "new", "and its quest")
	check(Scenes.current == "boss" and _card() != null and Story.ending_due() == "throne_choice", "the choice again")


func test_everyone_has_a_line_after_mercy() -> void:
	Game.flags["ending:mercy"] = true
	for p in RulesData.get_file("people")["people"]:
		if not Conversation.visible(p["id"]):
			continue
		var c := Conversation.new(p["id"])
		check("flag:ending:mercy" in c.node.get("if", []), p["id"] + " speaks of it")
	check(not Conversation.visible("grub"), "Old Grub is gone")
	Scenes.goto("overworld")
	await frames(2)
	var aldric: Person = Scenes.screen.people.filter(func(p): return p.id == "aldric")[0]
	check_eq(Scenes.screen.world.land(aldric.cell), "shadowgate", "Ser Aldric keeps the open Gate")


func test_every_ending_page_fits_the_box() -> void:
	for p in RulesData.get_file("people")["people"]:
		for node in p["talk"]:
			for v in p["talk"][node]:
				if not str(v.get("if", "")).contains("ending:") and node not in ["not_an_apology", "go_and_see"]:
					continue
				for page in v["say"]:
					check(page.length() <= 150 and load("res://ui/dialogue_box.gd").paginate(page).size() == 1, "%s: one page: %s" % [p["id"], page])
