extends TestCase
## The whole main quest, from New journey to the throne and Continue after it, moved on only by what a
## player does: talks, Mines walked into and out of, foes cut down, waystones, the Portal, the castle,
## the fight. The quest log is read at every step. The hero is put down beside each place, but only
## where he could have walked from home with the Stones he holds.

const ORDER := ["main_home", "main_woods", "main_ruins", "main_lake", "main_frost", "main_desert", "main_swamp", "main_gate"]


func _map() -> Node:
	if Scenes.current != "overworld":
		Scenes.goto("overworld")
	await frames(2)
	await _cards()
	return Scenes.screen


## Skips every story scene that is open; a choice takes its first.
func _cards() -> void:
	for i in 60:
		var open := Scenes.screen.get_children().filter(func(c): return c is StoryCard and not c.is_queued_for_deletion())
		if open.is_empty():
			return
		var c: StoryCard = open[0]
		c.clock = 100.0                       # a wait or a hold is over
		c._fade.custom_step(9.0)
		if c.is_inside_tree():
			c.press("jump" if c.line().has("choice") else "pause")
		await frames(2)


func _talk(ow: Node, id: String) -> void:
	var p: Person = ow.people.filter(func(q): return q.id == id)[0]
	_reach(ow, p.cell, id)
	ow.talk(p)
	for i in 60:
		if not ow.talking:
			break
		ow.box.text.visible_characters = -1
		if ow.box.choices.is_empty():
			ow.box.advance()
		else:
			ow.box._pick(ow.box.choices.size() - 1)          # Farewell
		await frames(1)
	check(not ow.talking, id + ": the talk ends")
	await frames(1)
	await _cards()


func _reach(ow: Node, at: Vector2i, what: String) -> void:
	check(not ow.world.path(ow.world.home, at).is_empty(), "%s can be reached from home with %s" % [what, Game.stones])


## Down into this cave (as the map names it), takes its treasure, and out.
func _beat(old: String) -> void:
	var ow = await _map()
	var mine: Vector2i = ow.world.cave_of.find_key(old)
	_reach(ow, mine, old)
	if V3Doors.rooted(CaveV3.swap({"file": old}).file, LevelFile.load_file(Paths.level(CaveV3.swap({"file": old}).file))):      # a side mouth: from inside, by the door
		Scenes.goto("cave", {"file": old, "door": "1", "land": "home"})
	else:
		ow._arrive(mine)
	await frames(2)
	check_eq(Scenes.current, "cave", "down the Mine: " + old)
	if Scenes.current == "cave":
		Scenes.screen._take(Scenes.screen.level.find("*")[0], "*")
		if Scenes.screen.get("summons"):                     # a guardian stands before this one: his hall, and its Stone
			await physics_frames(80)
			check(Scenes.screen.guardian != null, "the guardian's hall")
			Scenes.screen._take(Scenes.screen.guardian.stone_to(), "*")
		Scenes.screen.leave()
		await frames(2)


## Does what the step you are on asks for.
func _do(goal: String, to: String) -> void:
	var g := goal.split(":")
	match g[0]:
		"":
			await _talk(await _map(), to.trim_prefix("person:"))
		"done":                                              # that cave: in, its treasure, out
			await _beat(goal.trim_prefix("done:"))
		"stone":
			await _beat("stone/1_the_crumbling_vigil.txt")
		"cave":
			var ow = await _map()
			var mine: Vector2i = ow.world.mines.filter(func(m): return WorldMap.names_id(ow.world.land(m)) == g[1])[0]
			_reach(ow, mine, goal)
			ow._arrive(mine)
			await frames(2)
			check_eq(Scenes.current, "cave", "down the Mine")
			Scenes.screen.leave()
			await frames(2)
		"defeat":
			var ow = await _map()
			for i in int(g[3]):
				var prey: Array = ow.monsters.filter(func(m): return WorldMap.names_id(ow.world.land(m.born)) == g[1] \
					and g[2] in ["any", m.kind] and not ow.world.path(ow.world.home, m.born).is_empty())
				check(not prey.is_empty(), "%s: foe %d is there to be found" % [goal, i + 1])
				if prey.is_empty():
					return
				check(prey[0].hit(99, prey[0].position + Vector2.LEFT), "cut down")
		"lookout":
			var ow = await _map()
			var at: Vector2i = ow.world.waystones.keys().filter(func(p): return WorldMap.names_id(ow.world.land(p)) == g[1])[0]
			_reach(ow, at, goal)
			ow._arrive(at)
			await frames(2)
			await _cards()
		"portal":
			var ow = await _map()
			var at: Vector2i = ow.world._first("P")
			_reach(ow, at, goal)
			ow._arrive(at)
			await frames(2)
			await _cards()                                   # the night at the Gate
			await frames(2)
			check_eq(Scenes.screen.realm, "nightfall", "through the Gate")
		"castle":
			Scenes.screen._arrive(Scenes.screen.world.castle)
			await frames(2)
			check_eq(Scenes.current, "boss", "in the castle")
		"king":
			Scenes.goto("boss")
			await physics_frames(2)
			var screen = Scenes.screen
			screen.set_meta("test", true)
			screen.fight = ThroneFight.new(1)                 # the same fight every time
			var bot := ThroneBot.new()
			for i in 240 * 60:
				bot.drive(screen.fight)
				screen.fight.tick(1.0 / 60.0)
				if screen.fight.state == "finale" or screen.fight.lost:
					break
			check_eq(screen.fight.state, "finale", "the crown is knocked off")
			for i in 60 * 9:
				if screen.fight.won:
					break
				await physics_frames(1)
			await physics_frames(2)


func _log_titles(done: bool) -> Array:
	return Quests.log_entries().filter(func(e): return e.main and e.done == done).map(func(e): return e.title)


func test_the_whole_main_quest_as_it_is_played() -> void:
	Scenes.goto("title")
	await frames(1)
	Scenes.screen.choose("New journey")
	Scenes.screen.movie.finished.emit()
	await frames(2)
	var told := []                                           # the chapters behind you
	for id: String in ORDER:
		for n in Quests.steps(id).size():
			var s := Quests._step_dict(id, n)
			var goal := str(s.get("goal", ""))
			if goal.begins_with("stones:"):                  # done by the Stones you hold
				continue
			var at := "%s step %d" % [id, n + 1]
			check_eq(Quests.step(id), n, at)
			if Quests.step(id) != n:
				return
			check_eq(_log_titles(false), [Quests.quest(id)["title"]], at + ": the one open chapter")
			check_eq(_log_titles(true), told, at + ": those behind you, in order")
			check_eq(Quests.log_entries()[0].text, str(s["text"]).format(Names.WORDS), at + ": its words")
			await _do(goal, s.get("to", ""))
		told.append(Quests.quest(id)["title"])
	check_eq(Game.stones, Array(Game.STONES, TYPE_STRING, "", null), "the 7 Stones, in the story's order")
	check_eq(_log_titles(false), [], "nothing is open once he has fallen")
	check_eq(_log_titles(true), told, "all of it is done")
	await physics_frames(60 * 5)
	await _cards()                                           # Strike, and its ending
	await frames(2)
	check_eq([Scenes.current, Story.ending()], ["title", "kill"], "an ending")
	Scenes.screen.choose("Continue")
	await _cards()
	await frames(2)
	check_eq(Scenes.current, "overworld", "Continue")
	check_eq(_log_titles(false), [], "and still nothing is open")


func test_the_prey_never_runs_out() -> void:
	for s in Game.STONES.slice(0, 4):
		Game.take_stone(s)
	Game.flags["story_queue"] = []
	Game.flags["quests"] = {"wolves_of_the_pass": 0}
	var ow = await _map()
	for m in ow.monsters:
		m.free()
	ow.monsters.clear()
	ow.hero.place(ow.world.waystones.find_key("wintermarch"))
	for i in 5:
		check_eq(Quests.step("wolves_of_the_pass"), 0, "wolf %d" % (i + 1))
		ow._send_prey()
		ow._send_prey()
		check_eq(ow.monsters.size(), 1, "one comes, not more")
		var wolf: MapMonster = ow.monsters[0]
		check(wolf.kind == "frost_wolf" and (wolf.born - ow.hero.cell()).length() > ow.PREY_NEAR, "a wolf, out of sight")
		wolf.hit(99, wolf.position + Vector2.LEFT)
	check_eq(Quests.step("wolves_of_the_pass"), 1, "five")
	check(ow.monsters.is_empty(), "and no more come")


func test_the_dark_realm_moves_no_hunt_on() -> void:
	Game.flags["quests"] = {"main_woods": 1}
	Scenes.goto("overworld", {"realm": "nightfall"})
	await frames(2)
	var m: MapMonster = Scenes.screen.monsters[0]
	m.hit(99, m.position + Vector2.LEFT)
	check(int(Game.flags.get("quest_kills", {}).get("main_woods", 0)) == 0, "not a kill in the Weepingwold")


func test_continue_puts_an_old_log_right() -> void:
	Game.from_dict({"stones": Game.STONES, "flags": {"shadow_king_beaten": true, "ending:mercy": true, "seen:ending_mercy": true,
		"seen:ending_mercy_days": true, "seen:ending_mercy_morning": true, "quests": {"main_home": -1, "main_woods": 1, "epilogue": 1}}})
	Game.save()
	Scenes.goto("title")
	await frames(1)
	Scenes.screen.choose("Continue")
	await frames(2)
	check_eq(_log_titles(false), ["Emberhold"], "only what comes after")
	check("The Shadow King" in _log_titles(true), "he has fallen")
	Game.from_dict({"stones": ["dawn"], "flags": {"story_queue": []}})
	Game.save()
	Scenes.goto("title")
	await frames(1)
	Scenes.screen.choose("Continue")
	await _cards()
	check_eq(Quests.step("main_home"), 0, "a save from before the quest started by itself has it now")
