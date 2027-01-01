extends TestCase
## A new game's first minute (Opening): the song, the lamp going out, then Maera.


func _new_game() -> Node:
	Game.reset()
	Quests.start_main()
	Game.flags["opening"] = true
	Scenes.goto("overworld")
	await frames(2)
	return Scenes.screen


func _playing(ow: Node) -> Opening:
	for c in ow.get_children():
		if c is Opening and not c.is_queued_for_deletion():
			return c
	return null


func _person(ow: Node, id: String) -> Person:
	return ow.people.filter(func(p): return p.id == id).front()


func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)


func test_the_lamp_goes_out_in_the_middle_of_the_song_then_he_may_walk() -> void:
	var ow := await _new_game()
	var o := _playing(ow)
	var lamp := RealmProps.dying_lamp(ow.prop_sprites)
	check(o != null and ow.talking, "it plays, and he stands still")
	check(not _person(ow, "maera").mark.visible, "no \"!\" yet")
	check(lamp.has_node("light"), "the lamp burns")
	check(lamp.position.distance_to(_person(ow, "maera").position) < 100.0, "right by Maera")
	check(o.wren.position.distance_to(ow.hero.position) < 200.0, "Wren is at the well, near him")
	var heard := []
	var n := 0
	while ow.talking and n < 900:
		if o.words.text != "" and o.words.text not in heard:
			heard.append(o.words.text)
			check(lamp.has_node("light"), "lit while she sings")
		await frames(1)
		n += 1
	check_eq(heard.slice(0, 2), Opening.SONG, "two lines of the song")
	check(n > 300 and n < 720, "%d frames: 5 to 12 s" % n)
	check(not lamp.has_node("light"), "the lamp is out")
	check_eq(o.words.text, Opening.AFTER, "and Wren has counted them")
	check(ow.hero.is_physics_processing() and _person(ow, "maera").mark.visible, "now he may walk, and Maera waits")
	check(not Game.flags.has("opening"), "it is over for good")
	Game.reset()


func test_a_press_skips_to_the_lamp() -> void:
	var ow := await _new_game()
	await frames(5)
	_press("jump")
	await frames(10)
	check(not ow.talking and Game.flags.has("lamp_out"), "one press, and the lamp is out")
	await frames(200)
	check(_playing(ow) == null, "nothing is left over")
	Game.reset()


func test_the_lamp_stays_dark_until_an_ending_and_old_saves_keep_it() -> void:
	for c in [[{}, true], [{"lamp_out": true}, false], [{"lamp_out": true, "ending:mercy": true}, true]]:
		Game.reset()
		Game.flags.merge(c[0])
		Scenes.goto("overworld")
		await frames(2)
		check(_playing(Scenes.screen) == null, "%s: nothing plays" % [c[0]])
		check_eq(RealmProps.dying_lamp(Scenes.screen.prop_sprites).has_node("light"), c[1], "%s: lit" % [c[0]])
	Game.reset()


func test_every_question_can_be_asked_and_leads_back() -> void:
	Game.reset()
	Quests.start_main()
	var c := Conversation.new("maera")
	while not c.is_last_page():
		c.next_page()
	c.next_page()
	check_eq(c.choice_texts()[0], "Tell me about the dark.", "the first choice")
	c.choose(0)
	var asked := c.choice_texts()
	check_eq(asked.size(), 4, "three questions and a way back")
	for i in 3:
		c.choose(i)
		check(c.page() != "" and c.choices().is_empty(), asked[i])
		for k in 8:
			if c.choices().is_empty():
				c.next_page()
		check_eq(c.choice_texts(), asked, "back to the questions after: " + asked[i])
	c.choose(3)
	check("Farewell." in c.choice_texts(), "and back to the rest")
	Game.reset()
