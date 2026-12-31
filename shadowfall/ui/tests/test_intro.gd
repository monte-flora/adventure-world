extends TestCase
## The opening movie (ui/intro.gd): five shots in the cards' order, one short line each, SPACE moves on
## one shot, ESC skips them all, and left alone it plays to the end by itself in under 50 s.


func _movie() -> Intro:
	Scenes.host = self
	Scenes.goto("title")
	await frames(2)
	var t = Scenes.screen
	t.choose("New journey")
	return t.movie


func _after() -> void:
	Scenes.host = null
	for c in get_children():
		c.queue_free()


func test_shots_in_card_order_with_one_short_line_each() -> void:
	var m := await _movie()
	var cards := Quests.story("opening")
	check_eq(cards.size(), 5, "5 opening shots")
	check_eq(Audio.track, Intro.TUNE, "the quiet tune plays")
	var seen := []
	for i in cards.size():
		check_eq(m.index, i, "shot %d is showing" % i)
		seen.append(m.key)
		var words: Label = m.get_node("Words")
		check_eq(words.text, cards[i][1], "shot %d: the card's line" % i)
		check(cards[i][1].length() <= 50, "shot %d: a short line (%d letters)" % [i, cards[i][1].length()])
		check(m.world.get_child_count() > 0, "shot %d (%s) has its pictures" % [i, m.key])
		await frames(3)
		check_eq(words.get_line_count(), 1, "shot %d: one line on screen" % i)
		check(Rect2(Vector2.ZERO, UiStyle.VIEW).encloses(words.get_global_rect().grow(-0.5)), "shot %d: the words are inside 960x540" % i)
		if i < cards.size() - 1:
			Scenes.screen.press("jump")                  # SPACE: the next shot
	check_eq(seen, ["sun", "cast", "fall", "iron", "coming"], "one shot a card, in story order")
	Scenes.screen.press("jump")
	await frames(2)
	check_eq(Scenes.current, "overworld", "after the last shot: the realm")
	check_eq(Quests.status("main_home"), "active", "the first quest is in the log")
	_after()


## The real key, not press(): the last one takes the title away while it is still handling it.
func test_space_on_the_last_shot_is_no_error() -> void:
	for action in ["jump", "pause"]:
		var m := await _movie()
		var title = Scenes.screen
		while action == "jump" and m.index < 4:
			title.press("jump")
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = true
		title._unhandled_input(ev)                       # a script error here fails the test
		await frames(2)
		check_eq(Scenes.current, "overworld", action + ": on to the realm")
		_after()


func test_esc_skips_the_rest() -> void:
	var m := await _movie()
	Scenes.screen.press("interact")                      # G works like SPACE
	Scenes.screen.press("interact")
	Scenes.screen.press("interact")
	check_eq(m.index, 3, "one press, one shot on")
	await frames(30)                                     # mid-shot
	check(Audio.intensity > 0.0, "the King's shot lets the dark music in")
	Scenes.screen.press("pause")                         # ESC
	check_eq(Audio.intensity, 0.0, "the skip gives the music back")
	await frames(2)
	check_eq(Scenes.current, "overworld", "ESC goes straight to the realm")
	_after()


func test_plays_to_the_end_by_itself() -> void:
	var m := await _movie()
	var total := 0.0
	for k in Intro.SHOTS:
		total += Intro.SHOTS[k]["seconds"]
	check(total >= 35.0 and total <= 50.0, "the whole movie is 35-50 s (%.1f)" % total)
	var n := 0
	var seen := {}
	while Scenes.current == "title" and n < 60 * 60:     # the tests run at a fixed 60 fps
		await frames(1)
		n += 1
		if is_instance_valid(m) and m.index < 5:
			seen[m.index] = true
			check(m.zoom >= 1.0 and m.zoom <= 1.4, "shot %d: a gentle zoom (%.2f)" % [m.index, m.zoom])
	check_eq(seen.size(), 5, "every shot played")
	check(absf(n / 60.0 - total) < 2.0, "it ends by itself after its %.1f s (%.1f)" % [total, n / 60.0])
	check_eq(Scenes.current, "overworld", "then the realm")
	_after()


func test_story_names_the_dark_land_shadowfall() -> void:
	check_eq(Names.land("nightfall"), "Shadowfall", "the dark land's name")
	var text := FileAccess.get_file_as_string("res://rules/data/main_quest.json") + FileAccess.get_file_as_string("res://rules/data/people.json")
	check(not "Umbral" in text and not "the Shadowfall" in text, "no old name, and Shadowfall is only the place")
	for card in Quests.story("opening"):
		for word in ["Reach", "Gate", "Stone", "Maera"]:
			check(not word in card[1], "the movie leaves '%s' for the game to tell" % word)


func test_stand_in_pictures_are_in_the_build() -> void:
	for pic in ["prince_sun", "prince_reach", "cast_out", "prince_fall", "kneel_1", "kneel_2", "kneel_3", "lands", "hero_lantern"]:
		check(ResourceLoader.exists(Intro.DIR + pic + ".png"), pic + ": the stand-in picture")
	check("painted/" in FileAccess.get_file_as_string(Intro.DIR + ".gitignore"), "the real paintings (ui/intro/painted/) are ignored by git")
