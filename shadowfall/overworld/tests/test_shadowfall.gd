extends TestCase
## Shadowfall: what each shrine shows, Isolde's brother and the Last Forge (rules/story.gd, story.json,
## people.json), as a player meets them.

const MINES := ["shadow/1_the_whisper_hollow.txt", "shadow/2_the_hollow_stair.txt", "shadow/3_the_shadow_throne_stairs.txt"]


func _open(realm := "nightfall") -> Node:
	Scenes.goto("overworld", {"realm": realm})
	await frames(3)
	return Scenes.screen


func _card() -> StoryCard:
	for c in Scenes.screen.get_children():
		if c is StoryCard and not c.is_queued_for_deletion():
			return c
	return null


## Every line of the open card, to its end.
func _read() -> Array:
	var c := _card()
	var said := []
	while c != null and c.is_inside_tree():
		said.append(c.words.text)
		c._fade.custom_step(9.0)
		c.press("jump")
	await frames(2)
	return said


func _stones() -> void:
	for s in Game.STONES:
		Game.take_stone(s)
	Game.flags["story_queue"] = []


func _brother(ow: Node) -> Person:
	for p in ow.people:
		if p.id == "brother":
			return p
	return null


func test_each_shrine_shows_the_next_vision_in_any_order() -> void:
	for order in [[0, 1, 2], [2, 1, 0], [1, 2, 0]]:
		Game.reset()
		await _open()
		check(_card() == null, "nothing before the first")
		for i in 3:
			Game.flags["cave_done:" + MINES[order[i]]] = true
			await _open("light")
			check(_card() == null, "not in the light realm")
			await _open()
			check_eq(Story.next_due(), "vision_%d" % (i + 1), "Mines %s" % [order])
			var said := await _read()
			check(said[0].begins_with(["The shrine catches", "The same people. Fewer.", "Fewer again."][i]), said[0])
			check(_card() == null and not get_tree().paused, "one only, and the walk goes on")
			await _open()
			check(_card() == null, "once")
	check_eq(Story.entries().map(func(e): return e.title), ["The first shrine", "The second shrine", "The third shrine"], "in Memories")


func test_other_mines_show_nothing() -> void:
	Game.flags["cave_done:caves/01_the_easy_moss_cave.txt"] = true
	await _open()
	check(_card() == null, "only a shadow Mine that is done")


func test_esc_ends_a_vision_and_a_quit_in_the_middle_plays_it_again() -> void:
	Game.flags["cave_done:" + MINES[1]] = true
	await _open()
	check(not Story.seen("vision_1"), "not seen until it ends")
	await _open()
	check(_card() != null, "left half way: again")
	_card().press("pause")
	await frames(2)
	check(_card() == null and Story.seen("vision_1"), "ESC ends it")


func test_the_light_shrinks_and_the_castle_has_windows() -> void:
	var reach := []
	for i in 3:
		reach.append(Story.lines("vision_%d" % (i + 1))[0].get("reach", 9.0))
	check(reach[0] > reach[1] and reach[1] > reach[2], "less of the picture each time: %s" % [reach])
	var film := Intro.new()
	add_child(film)
	film.still("castle_windows")
	check(film.world.get_child_count() > 20, "windows")
	film.free()


func test_after_the_king_the_shrines_and_the_forge_wait_in_memories() -> void:
	_stones()
	for m in MINES:
		Game.flags["cave_done:" + m] = true
	Game.flags["shadow_king_beaten"] = true
	Game.flags["ending:mercy"] = true
	Game.flags["sunfang"] = true
	await _open()
	check(_card() == null, "an old save: nothing is told late")
	var unread := Story.entries().filter(func(e): return e.unread).map(func(e): return e.id)
	for id in ["vision_1", "vision_2", "vision_3", "last_forge"]:
		check(id in unread, id + " is unread")


func test_isoldes_brother_stands_by_the_first_mine_in_the_dark_realm_only() -> void:
	check(_brother(await _open("light")) == null, "not in the light")
	var ow = await _open()
	check_eq(ow.people.map(func(p): return p.id), ["brother"], "he alone")
	var p := _brother(ow)
	check(ow.world.at(p.cell) != "M" and ow._can_stand(p.cell), "on an open square")
	check_eq(p.cell - ow.world.cave_of.find_key(MINES[0]), Vector2i(2, 1), "beside the first Mine")
	check(p.has_gear("candle") and p.lit == "candle", "his candle burns")
	check(ow.world.cells.keys().any(func(q): return (q - p.cell).length() == 1.0 and ow.world.walkable(q)), "room to talk to him")
	ow.hero.place(p.cell + Vector2i.DOWN)
	ow.hero.facing = Vector2.UP
	check(ow.person_in_front() == p, "face him")
	var said := []
	for i in 2:
		var c := Conversation.new("brother")
		while not c.done:
			said.append(c.page())
			c.next_page()
	check_eq(said, ["Don't. It's the only one.", "I went into the Mine with a torch and a song. I kept the song.",
		"They come and sit round it. As you would round a hearth. I can't leave them.", "Tell Isolde the torch was a poor one."], "his words")


func test_after_mercy_he_is_home_with_isolde() -> void:
	Game.flags["ending:mercy"] = true
	check(_brother(await _open()) == null, "gone from the dark")
	var ow = await _open("light")
	var p := _brother(ow)
	var isolde: Person = ow.people.filter(func(q): return q.id == "isolde")[0]
	check((p.cell - isolde.cell).length() < 3.0, "beside Isolde: %s, %s" % [p.cell, isolde.cell])
	check(p.lit == "", "the candle is out")
	check(Conversation.new("brother").page().begins_with("It went out on the stair"), "his line")


func test_the_last_forge_is_told_once_at_the_gate() -> void:
	_stones()
	Scenes.goto("boss", {"castle": 1})
	await frames(3)
	check_eq(Story.next_due(), "last_forge", "at castle 1")
	var said := await _read()
	check_eq(said.size(), 6, "6 lines")
	check_eq(said[2], "They run into one blade. Emberwake.", "the blade")
	check(Game.flags.has("sunfang") and _card() == null and not get_tree().paused, "forged, and the gate is yours to play")
	Scenes.goto("boss", {"castle": 1})
	await frames(3)
	check(_card() == null, "once")


func test_no_forge_without_seven_stones_or_past_the_gate() -> void:
	Scenes.goto("boss", {"castle": 1})
	await frames(3)
	check(_card() == null and not Game.flags.has("sunfang"), "no Stones")
	_stones()
	Scenes.goto("boss", {"castle": 2})
	await frames(3)
	check(_card() == null, "castle 2")
