extends TestCase
## The story card (ui/story_card.gd): over the map after a Stone, from Memories, and its kinds of line.


func _card(host: Node = null) -> StoryCard:
	for c in (host if host else Scenes.screen).get_children():
		if c is StoryCard:
			return c
	return null


func _key(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## A card with these lines, opened by hand.
func _open(lines: Array, replay := false) -> StoryCard:
	var c := StoryCard.new()
	c.lines = lines
	c.replay = replay
	add_child(c)
	return c


func test_a_new_stone_plays_its_memory_on_the_map_once() -> void:
	Game.take_stone("dawn")
	Scenes.goto("overworld")
	await frames(2)
	var c := _card()
	check(c != null, "the card is over the map")
	if c == null:
		return
	check(get_tree().paused, "the game stands still")
	check_eq(Audio.track, "cave", "the sad tune")
	check_eq(c.who.text, "The Dawnstone", "the relic card first")
	var said := []
	while is_instance_valid(c) and c.is_inside_tree() and said.size() < 20:
		said.append(c.words.text)
		_key("jump")                          # the whole line at once
		_key("jump")                          # the next line
	check_eq(said.size(), 12, "the relic card, the lantern's weight and 10 lines, one at a time")
	check("There is not enough for eight. One must go." in said[-3], "all of them say it")
	check("You are in the hall again" in said[-1], "to the end: back where he stood")
	check(_card() == null and not get_tree().paused, "then the game goes on")
	check_eq(Audio.track, "overworld", "with the map's tune")
	check(Story.seen("memory_dawn") and Game.flags["memory:dawn"] is bool, "marked as seen")
	Scenes.goto("overworld")
	await frames(2)
	check(_card() == null, "it doesn't play again")


func test_esc_ends_the_scene_and_sets_the_flag() -> void:
	Game.take_stone("dawn")
	Game.take_stone("leaf")
	Scenes.goto("overworld")
	await frames(2)
	_key("pause")
	check(Story.seen("memory_dawn"), "ESC: seen")
	check(not Scenes.is_paused(), "ESC doesn't open the pause screen")
	check(_card() != null and get_tree().paused, "the second Stone's memory follows")
	_key("pause")
	check(Story.seen("memory_leaf") and not get_tree().paused, "and is skipped too")


func test_leaving_half_way_plays_it_again() -> void:
	Game.take_stone("dawn")
	Scenes.goto("overworld")
	await frames(2)
	Scenes.goto("title")
	await frames(2)
	check(not get_tree().paused, "the title isn't frozen")
	check(not Story.seen("memory_dawn"), "not seen yet")
	check_eq(Story.next_due(), "memory_dawn", "so it is still to come")


func test_every_line_fits_the_card() -> void:
	for id in RulesData.get_file("story")["scenes"]:
		var c := _open(Story.lines(id))
		while c.is_inside_tree() and c.index < c.lines.size():
			check(c.words.get_line_count() <= maxi(2, c.line().get("choice", []).size()), "%s: two caption lines at most: %s" % [id, c.words.text])
			check(Rect2(Vector2.ZERO, UiStyle.VIEW).encloses(c.words.get_global_rect()), id + ": inside the view")
			c.next()
		for l in Story.lines(id):
			for after in l.get("then", []):
				c = _open(after)
				while c.is_inside_tree() and c.index < c.lines.size():
					check(c.words.get_line_count() <= 2, "%s: two caption lines at most: %s" % [id, c.words.text])
					c.next()


func test_voice_ducks_the_music_and_has_no_name() -> void:
	var c := _open([{"who": "A", "say": "a"}, {"voice": "b"}, {"say": "c"}])
	check(not Audio.ducked, "a speaker doesn't")
	c.next()
	check(Audio.ducked and c.who.text == "" and c.words.text == "b", "the voice does, with no label")
	c.next()
	check(not Audio.ducked, "then the music is back")
	c.next()


func test_a_missing_picture_is_black() -> void:
	var c := _open([{"pic": "no_such_picture"}, {"say": "a"}, {"pic": "cast_out"}, {"say": "b"}])
	check_eq(c.film.world.get_child_count(), 0, "black")
	c.next()
	check_eq(c.film.world.get_child_count(), 1, "then the picture")
	c.next()


func test_choices_holds_and_waits() -> void:
	var lines := [{"say": "a"}, {"choice": ["one", "two"], "do": [["set_flag:one"], ["set_flag:two"]]}, {"say": "b"},
		{"hold": "interact", "seconds": 0.5}, {"wait": 0.2}, {"say": "c"}]
	var c := _open(lines)
	c.press("pause")
	check_eq(c.index, 1, "ESC stops at the choice")
	c.press("pause")
	check_eq(c.index, 1, "and can't skip it")
	c.press("move_down")
	c.press("jump")
	check(Game.flags.has("two") and not Game.flags.has("one"), "the picked choice's effects")
	c.press("pause")
	check_eq(c.index, 3, "ESC stops at the hold")
	Input.action_press("interact")
	await frames(10)
	Input.action_release("interact")
	var held := c.clock
	await frames(10)
	check(held > 0.1 and is_equal_approx(c.clock, held), "letting go keeps what is done")
	Input.action_press("interact")
	await frames(25)
	Input.action_release("interact")
	check_eq(c.index, 4, "held long enough: on to the wait")
	await frames(20)
	check_eq(c.index, 5, "the wait ends by itself")
	c.press("pause")
	check(not c.is_inside_tree(), "ESC ends it")
	Game.flags.erase("two")
	c = _open(lines, true)
	c.next()
	c.press("jump")
	check(not Game.flags.has("one"), "a replay's choice changes nothing")
	c.queue_free()
	await frames(2)


func test_a_choice_has_its_own_lines_after_it() -> void:
	var lines := [{"choice": ["one", "two"], "then": [[{"say": "a"}], [{"say": "b"}, {"say": "c"}]]}, {"say": "d"}]
	for pick in 2:
		var c := _open(lines, true)
		for i in pick:
			c.press("move_down")
		c.press("jump")
		var said := []
		while c.is_inside_tree():
			said.append(c.words.text)
			c.next()
		check_eq(said, [["a", "d"], ["b", "c", "d"]][pick], "the pick's lines, then the rest")


func test_memories_page_replays_a_missed_scene() -> void:
	Game.from_dict({"stones": ["dawn", "leaf", "crown"], "flags": {}})
	Scenes.goto("overworld")
	await frames(2)
	Scenes.pause()
	await frames(1)
	var p = Scenes._pause
	p.show_tab(p.TABS.find("JOURNEY"))
	check_eq(p.rows[2].text, "Memories", "a row on the JOURNEY tab")
	check_eq(p.rows[2].value, "4 unread", "3 Stones and a voice")
	p.cursor = 2
	_key("jump")
	check_eq(p.rows.map(func(r): return r.text), ["The Dawnstone", "Thornheart", "By the fire", "The Crown of Ash", "Back"], "by title")
	_key("move_down")
	_key("jump")
	var c := _card(p)
	check(c != null, "picking one plays it")
	if c:
		check_eq(c.who.text, "Thornheart", "the one picked")
		_key("pause")
	check(Scenes.is_paused() and get_tree().paused, "ESC ends the scene, not the pause")
	check_eq(p.rows[1].value, "", "it is read now")
	check_eq(p.rows[0].value, "unread", "the others aren't")
	_key("pause")
	check(Scenes.is_paused() and not p.memories, "ESC: back to the journey")
	_key("pause")
	check(not Scenes.is_paused() and not get_tree().paused, "ESC: back to the game")


func test_the_whisperer_never_crosses_the_room() -> void:
	if Intro.picture(Intro.SHADE) == null:
		return                                # its picture isn't in the repo
	var c := _open([{"pic": "mem_eight"}, {"say": "a", "shade": [150, 280, 0.8]}, {"voice": "b", "shade": [400, 280, 0.8]}, {"say": "c", "shade": []}])
	var s: Sprite2D = c.film.world.get_node("Shade")
	c.film._shade_way.custom_step(60.0)
	check_eq(c.film._shade_here, 1.0, "it has gathered by the first king")
	_key("jump")
	_key("jump")
	check_eq(c.words.text, "b", "the next king")
	c.film._shade_way.custom_step(Intro.SHADE_GOES * 0.5)
	check(c.film._shade_here > 0.2 and c.film._shade_here < 0.8 and s.position.x == 150.0, "it thins out where it was")
	check_eq(c.words.modulate.a, 0.0, "nobody speaks while it is away")
	c.film._shade_way.custom_step(Intro.SHADE_GOES * 0.5 + Intro.SHADE_GONE * 0.5)
	check_eq(c.film._shade_here, 0.0, "then there is nothing")
	c.film._shade_way.custom_step(60.0)
	check(c.film._shade_here == 1.0 and s.position.x == 400.0, "and it gathers by the second")
	_key("jump")
	_key("jump")
	c.film._shade_way.custom_step(60.0)
	check_eq(c.film._shade_here, 0.0, "and it is gone")
	c.skip()
