extends TestCase
## The voice at the waystones, the lantern's weight, Ser Aldric, the Beacon's blue and the night at the
## Gate (rules/story.gd, rules/data/story.json), as a player meets them.

const VOICES := {2: "voice_1", 4: "voice_2", 6: "voice_3"}


func _open() -> Node:
	Scenes.goto("overworld")
	await frames(2)
	return Scenes.screen


func _card() -> StoryCard:
	for c in Scenes.screen.get_children():
		if c is StoryCard and not c.is_queued_for_deletion():
			return c
	return null


## n Stones held, their memories already seen.
func _hold_stones(n: int) -> void:
	for s in Game.STONES.slice(0, n):
		Game.take_stone(s)
		Game.flags["seen:memory_" + s] = true
	Game.flags["story_queue"] = []


## Every line up to the next choice, hold or wait, or the end. Returns what was said.
func _read(c: StoryCard) -> Array:
	var said := []
	while c.is_inside_tree() and not ["choice", "hold", "wait"].any(func(k): return c.line().has(k)):
		said.append(c.words.text)
		c._fade.custom_step(9.0)
		c.press("jump")
	return said


## Any waystone but the Ember Beacon.
func _waystone(ow: Node) -> Vector2i:
	return ow.world.waystones.keys().filter(func(p): return ow.world.land(p) != "emberhold")[0]


## The scene the waystone starts, "" for none.
func _touch(ow: Node, at: Vector2i) -> String:
	ow.light_waystone(at)
	await frames(2)
	return Story.next_due() if _card() else ""


func test_the_voice_speaks_at_2_4_and_6_stones_once() -> void:
	for n in 8:
		Game.reset()
		_hold_stones(n)
		var ow = await _open()
		var at := _waystone(ow)
		check_eq(await _touch(ow, at), VOICES.get(n, ""), "%d Stones" % n)
		if _card() == null:
			continue
		check(_card().film.get_node("Black").color.a < 1.0, "the map shows under it")
		_read(_card())
		_card().press("jump")
		_read(_card())
		check(_card() == null and not get_tree().paused, "the walk goes on")
		check_eq(await _touch(ow, at), "", "%d Stones: once" % n)


func test_a_voice_that_was_missed_waits_unread_in_memories() -> void:
	_hold_stones(3)
	var ow = await _open()
	check_eq(await _touch(ow, _waystone(ow)), "", "its time has gone by")
	var e: Array = Story.entries().filter(func(x): return x.id == "voice_1")
	check(e.size() == 1 and e[0].unread, "unread")
	check(Story.entries().all(func(x): return x.id != "voice_2"), "the next is still to come")


func test_the_first_choice_costs_nothing_and_the_second_gives_and_takes() -> void:
	for n in VOICES:
		for pick in 2:
			Game.reset()
			_hold_stones(n)
			Game.gloom = 0.1
			var ow = await _open()
			var at := _waystone(ow)
			await _touch(ow, at)
			var c := _card()
			Game.hearts = 1
			var gold := Game.gold
			var lumen := Vitals.lumen()
			var gain := Story.lantern_gain()
			_read(c)
			for i in pick:
				c.press("move_down")
			c.press("jump")
			var said := _read(c)
			var what := "voice %s, choice %d: " % [VOICES[n], pick]
			check(said.size() >= 1 and said.size() <= 2, what + "its own answer")
			check(absf(Game.gloom - (0.16 if pick else 0.1)) < 0.001, what + "gloom %f" % Game.gloom)
			check_eq(int(Game.flags.get("voice_heeded", 0)), pick, what + "heeded")
			check_eq(Game.hearts, Game.max_hearts if pick and n == 2 else 1, what + "hearts")
			check_eq(Vitals.lumen(), Vitals.lumen_max() if pick and n == 2 else lumen, what + "Lumen")
			check_eq(Game.gold - gold, 40 if pick and n == 4 else 0, what + "gold")
			check(is_equal_approx(Story.lantern_gain(), gain * (1.1 if pick and n == 6 else 1.0)), what + "the lantern")


func test_the_voice_never_darkens_past_the_cap() -> void:
	_hold_stones(6)
	Game.gloom = Game.gloom_cap() - 0.01
	Conversation.apply("gloom:0.06")
	check_eq(Game.gloom, Game.gloom_cap(), "the cap holds")


func test_the_lantern_burns_wider_with_each_stone() -> void:
	for wide in [false, true]:
		for n in 8:
			Game.reset()
			_hold_stones(n)
			if wide:
				Game.flags["lantern_wide"] = true
			var ow = await _open()
			var want := (1.0 + 0.05 * n) * (1.1 if wide else 1.0)
			var l: LanternLight = ow.hero.light
			check_eq(l.radius, LanternLight.HERO.radius, "the base number stays")
			check(is_equal_approx(l.texture_scale * LanternLight.TEX / 2.0, l.radius * want), "%d Stones on the map" % n)
			var g := GloomLight.new()
			add_child(g)
			g.follow(ow.hero)
			g.lantern.radius = 150.0              # a cave with its own number
			check(g.screen_pools().any(func(p): return is_equal_approx(p[1], 150.0 * want)), "%d Stones in the dark" % n)
			g.free()


## Only the light and the morning know the weight.
func test_the_weight_never_slows_a_step_a_roll_or_a_blow() -> void:
	var walked := []
	for n in [1, 7]:
		Game.reset()
		_hold_stones(n)
		Game.flags["voice_heeded"] = 3
		var ow = await _open()
		var h: HeroTop = ow.hero
		for m in ow.monsters:
			m.queue_free()
		ow.monsters.clear()
		h.place(ow.world.home + Vector2i(0, 2))
		var x := h.position
		h.drive = Vector2.RIGHT
		await physics_frames(12)
		h.drive = Vector2.ZERO
		await physics_frames(6)
		var step := h.position - x
		h.roll()
		await physics_frames(8)
		var speed := h.velocity.length()
		await physics_frames(30)
		h.attack()
		await physics_frames(10)
		walked.append([step, speed, h.attack_frame])
	check(walked[0][0].x > 20.0, "he walks")
	check_eq(walked[1], walked[0], "7 Stones: the same step, roll and blow as with 1")
	var jumps := []
	for n in [1, 7]:
		Game.reset()
		_hold_stones(n)
		Scenes.goto("cave", {"text": "theme: stone\n" + "##############\n" + "#............#\n".repeat(8) + "#S...........#\n##############"})
		await physics_frames(20)
		var h: HeroSide = Scenes.screen.hero
		h.set_meta("test", true)
		h.jump_pressed = true
		h.jump_held = true
		h.ix = 1.0
		var top := h.position.y
		var x0 := h.position.x
		for i in 30:
			await physics_frames(1)
			top = minf(top, h.position.y)
		jumps.append([snappedf(top, 0.01), snappedf(h.position.x - x0, 0.01)])
	check_eq(jumps[1], jumps[0], "and the same run and jump")


func test_the_beacon_burns_blue_once_and_maera_will_not_say() -> void:
	var ow = await _open()
	var at: Vector2i = ow.world.waystones.find_key("emberhold")
	ow.light_waystone(at)
	check_eq(ow._waystone_lights[at].color, ow.BEACON_BLUE, "blue-white")
	check(_card() == null, "for a heartbeat, first")
	await frames(40)
	var c := _card()
	check(c != null and _read(c).size() == 2, "then two lines")
	check(Game.flags.has("beacon_blue"), "Maera can be asked")
	await frames(40)
	check_eq(ow._waystone_lights[at].color, RealmLight.WARM, "then its own colour again")
	ow.light_waystone(at)
	await frames(40)
	check(_card() == null, "once")
	Game.flags["met:maera"] = true
	var talk := Conversation.new("maera")
	talk.go("menu")
	var i := talk.choice_texts().find("The Beacon burned blue.")
	check(i >= 0, "a thing to ask")
	talk.choose(i)
	check_eq(talk.page(), "Old oil. Keep your lantern lit, Wanderer.", "all she says")
	talk.next_page()
	check(not "The Beacon burned blue." in talk.choice_texts(), "asked once")
	_hold_stones(7)
	check(Conversation.new("maera").page().begins_with("Seven."), "with all seven")


func test_the_beacon_and_the_voice_on_the_same_touch() -> void:
	_hold_stones(2)
	var ow = await _open()
	ow.light_waystone(ow.world.waystones.find_key("emberhold"))
	await frames(40)
	check_eq(_read(_card()).size(), 2, "the Beacon first")
	_read(_card())
	check(_card() != null and _card().line().has("choice"), "one after the other")
	_card().press("jump")
	_read(_card())
	check(_card() == null and Story.seen("voice_1") and Story.seen("beacon_blue"), "both told")


func test_aldric_takes_it_then_the_morning_is_the_lightest() -> void:
	_hold_stones(2)
	Game.flags["quests"] = {"main_ruins": 2}
	var ow = await _open()
	var aldric: Person = ow.people.filter(func(p): return p.id == "aldric")[0]
	ow.talk(aldric)
	var pages := []
	while ow.box.is_open() and pages.size() < 9:
		pages.append(ow.box.pages[0])
		ow.box.text.visible_characters = -1
		ow.box.advance()
		await frames(1)
	check_eq(pages.size(), 3, "his three pages")
	check("Give me that." in pages[-1], "the last asks for it")
	check("crown" in Game.stones and Game.flags.has("aldric_carried"), "the Crown is given")
	await frames(2)
	var c := _card()
	check(c != null and c.words.text.begins_with("He looks at what the strap"), "his card first")
	if c == null:
		return
	check(Audio.ducked, "the music low")
	check_eq(_read(c).size(), 4, "four lines")
	check(_card() != null and _card().who.text == "The Crown of Ash", "then the Crown's memory")
	_read(_card())
	check(not Audio.ducked, "and the music is back")
	Game.save()
	for want in [["In the morning the lantern was where he had set it down.", 0.3], ["In the morning the Lanternbearer took up the lantern.", 1.15]]:
		Scenes.goto("title")
		await frames(1)
		Scenes.screen.choose("Continue")
		await frames(1)
		c = _card()
		check(c.words.text.begins_with(want[0]), "Continue: " + c.words.text)
		check(is_equal_approx(c.line()["seconds"], want[1]), "%.2f s" % want[1])
		c.clock = 9.0
		await frames(2)
		check_eq(Scenes.current, "overworld", "then the realm")
		_card_done()
		Game.save()


func _card_done() -> void:
	while _card():
		_card().press("pause")


func test_continue_asks_you_to_take_it_up() -> void:
	for n in 8:
		Game.reset()
		_hold_stones(n)
		Game.save()
		Scenes.goto("title")
		await frames(1)
		Scenes.screen.choose("Continue")
		await frames(2)
		var c := _card()
		check(c != null and Scenes.current == "title", "%d Stones: a morning first" % n)
		if c == null:
			continue
		check(is_equal_approx(float(c.line()["seconds"]), 0.4 + 0.25 * n), "%d Stones: %.2f s" % [n, c.line()["seconds"]])
		check(c.words.text.begins_with("In the morning the Lanternbearer took up the lantern"), "its line")
		check(c.prompt.text.begins_with("Hold ["), "and the key: " + c.prompt.text)
		c.press("pause")
		c.press("jump")
		await frames(30)
		check(_card() == c and c.clock == 0.0, "it has to be held")
		Input.action_press("interact")
		await frames(int((0.4 + 0.25 * n) * 60) + 3)
		Input.action_release("interact")
		await frames(1)
		check_eq(Scenes.current, "overworld", "%d Stones: held long enough" % n)
	check(Story.entries().all(func(e): return not str(e.id).begins_with("morning")), "mornings are not in Memories")


func test_after_mercy_there_is_nothing_to_take_up() -> void:
	Game.flags.merge({"shadow_king_beaten": true, "ending:mercy": true, "seen:ending_mercy": true,
		"seen:ending_mercy_days": true, "seen:ending_mercy_morning": true})
	Game.save()
	Scenes.goto("title")
	await frames(1)
	Scenes.screen.choose("Continue")
	await frames(1)
	check_eq(Scenes.current, "overworld", "straight to the realm")


func test_the_night_at_the_gate_once_then_you_cross() -> void:
	_hold_stones(7)
	check(Conversation.new("deserter").page().begins_with("Seven. Then it closes."), "the Deserter will keep watch")
	var ow = await _open()
	var gate: Vector2i = ow.world._first("P")
	ow.hero.place(gate)
	await physics_frames(3)
	var c := _card()
	check(c != null and ow.realm == "light", "the night first")
	if c == null:
		return
	check_eq(Audio.track, "", "no music")
	c.press("pause")
	check_eq(c.line().get("choice"), ["Ask that it be given to someone else."], "one thing to ask; ESC stops at it")
	c.press("jump")
	_read(c)
	check(c.line().has("wait"), "then nothing")
	var at := c.index
	await frames(60 * 4)
	c.press("jump")
	check(c.index == at and c.words.text == "" and not c.film.get_node("Hint").visible, "no words, no hurrying it")
	await frames(70)
	check_eq(c.words.text, "Nothing answers.", "after 5 s")
	_read(c)
	check_eq(c.line().get("seconds"), 2.4, "the longest hold")
	c.press("pause")
	check(c.is_inside_tree(), "can't be skipped")
	Input.action_press("interact")
	await frames(60 * 2)
	check(c.is_inside_tree(), "2 s isn't enough")
	await frames(30)
	Input.action_release("interact")
	await frames(2)
	check(Scenes.current == "overworld" and Scenes.screen.realm == "nightfall", "then you cross")
	check(not get_tree().paused, "and can walk")
	ow = await _open()
	ow.hero.place(gate)
	await physics_frames(3)
	await frames(2)
	check_eq(Scenes.screen.realm, "nightfall", "the second time straight across")


func test_leaving_the_night_half_way_plays_it_again() -> void:
	_hold_stones(7)
	var ow = await _open()
	ow.hero.place(ow.world._first("P"))
	await physics_frames(3)
	Scenes.goto("title")
	await frames(2)
	check(not Story.seen("night_at_gate") and Scenes.current == "title" and not get_tree().paused, "not seen, not stuck")
