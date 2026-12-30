extends TestCase
## The opening movie (ui/intro.gd): its scenes come in the cards' order with the cards' own words,
## SPACE moves on one scene, ESC skips them all, and every scene has its pictures and fits the screen.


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


func test_scenes_in_card_order_with_the_cards_words() -> void:
	var m := await _movie()
	var cards := Quests.story("opening")
	check_eq(cards.size(), 5, "5 opening cards")
	var seen := []
	for i in cards.size():
		check_eq(m.index, i, "scene %d is showing" % i)
		seen.append(m.key)
		check_eq(m.get_node("Head").text, cards[i][0], "scene %d: the card's title" % i)
		check_eq(m.get_node("Words").text, cards[i][1], "scene %d: the card's words, unchanged" % i)
		var back = m.world.get_node_or_null("Back")
		check(back != null and back.texture != null, "scene %d (%s) has its back picture" % [i, m.key])
		await frames(3)
		check(m.get_node("Words").get_line_count() <= 4, "scene %d: the caption is at most 4 lines" % i)
		for l in ["Head", "Words", "Hint"]:
			var r: Rect2 = m.get_node(l).get_global_rect()
			check(Rect2(Vector2.ZERO, UiStyle.VIEW).encloses(r.grow(-0.5)), "scene %d: %s is inside 960x540" % [i, l])
		if i < cards.size() - 1:
			Scenes.screen.press("jump")                  # SPACE: the next scene
	check_eq(seen, ["hollow", "king", "portal", "monsters", "light"], "one scene a card, in story order")
	check_eq(Scenes.current, "title", "the last scene waits for the player")
	Scenes.screen.press("jump")
	await frames(2)
	check_eq(Scenes.current, "overworld", "after the last scene: the realm")
	_after()


func test_esc_skips_the_rest() -> void:
	var m := await _movie()
	Scenes.screen.press("interact")                      # G works like SPACE
	check_eq(m.index, 1, "one press, one scene on")
	await frames(30)                                     # mid-scene
	check(Audio.intensity > 0.0, "the King's scene lets the dark music in")
	Scenes.screen.press("pause")                         # ESC
	check_eq(Audio.intensity, 0.0, "the skip gives the music back")
	await frames(2)
	check_eq(Scenes.current, "overworld", "ESC goes straight to the realm")
	_after()


func test_every_scene_plays_to_its_end() -> void:
	var m := await _movie()
	for i in 5:
		await frames(60 * 10)                            # 10 s at the tests' fixed 60 fps: past every cue
		check(m.world.get_child_count() > 0, "scene %d still has its world" % i)
		check(m.zoom >= 0.85 and m.zoom <= 1.35, "scene %d: a gentle zoom (%.2f)" % [i, m.zoom])
		if i < 4:
			m.next()
	_after()


func test_stand_in_pictures_are_in_the_build() -> void:
	for layer in ["lands_back", "reach_back", "wold_back", "emberhold_back", "gate"]:
		check(ResourceLoader.exists(Intro.DIR + layer + ".png"), layer + ": the stand-in picture")
	check("painted/" in FileAccess.get_file_as_string(Intro.DIR + ".gitignore"), "the real paintings (ui/intro/painted/) are ignored by git")
