extends TestCase
## People in the realm (rules/data/people.json): each stands on an open square in their land, with
## their own art; pacers pace; face one, press G and the talk runs in the dialogue box.

const TILE := LevelFile.TILE


func _open() -> Node:
	Scenes.goto("overworld")
	await physics_frames(2)
	return Scenes.screen


func _person(ow: Node, id: String) -> Person:
	for p in ow.people:
		if p.id == id:
			return p
	return null


## Clicks through a talk the way a player would, taking choice `pick` (-1: the last, "Farewell").
func _click_through(ow: Node, pick := -1) -> void:
	for i in 300:
		if not ow.talking:
			return
		if not ow.box.choices.is_empty():
			ow.box._pick(pick if pick >= 0 else ow.box.choices.size() - 1)
			pick = -1
		else:
			ow.box.advance()
		await frames(1)


func test_everyone_has_a_place_and_a_look() -> void:
	var ow = await _open()
	var all: Array = RulesData.get_file("people").get("people", [])
	check_eq(ow.people.size(), all.filter(func(d): return d.place.land != "umbral_reach").size(), "everyone of the light realm in people.json is in it")
	var cells := {}
	for p in ow.people:
		check(ow._can_stand(p.cell), "%s stands on an open square" % p.id)
		check(not cells.has(p.cell), "%s has a square to themselves" % p.id)
		cells[p.cell] = true
		check(not ArtSheet.meta("people_" + str(p.data.look)).is_empty(), "%s has art (people_%s)" % [p.id, p.data.look])
		var land := str(p.data.place.land)
		check(Names.LAND.has(land), "%s's land %s is a realm land in rules/names.gd" % [p.id, land])
		check_eq(ow.world.land(p.cell), land, "%s stands in %s" % [p.id, land])
	for role in ["shop", "smith"]:
		check(all.any(func(d): return d.get("role", "") == role), "someone is the " + role)


func test_people_are_as_big_as_the_hero() -> void:
	var ow = await _open()
	for p: Person in ow.people:
		var sheet := "people_" + str(p.data.look)
		var made := float(ArtSheet.meta(sheet).get("scale", 1.0))       # the painted sheets are made bigger, the drawn ones enlarged
		check(is_equal_approx(p.sprite.scale.x * made, 1.3) and p.sprite.scale.x == p.sprite.scale.y, p.id + ": 30% bigger than drawn")
		check_eq(p.sprite.position + p.sprite.offset * p.sprite.scale, Vector2(0, 12) + ArtSheet.offset(sheet) * p.sprite.scale, p.id + ": feet where they were")
		check(absf(ArtSheet.cell(sheet).y * p.sprite.scale.y - 48 * 1.3) < 1.0, p.id + ": the cell is 62 px high")
		for item in p.gear():
			var s: Sprite2D = p._gear[item]
			check(absf(ArtSheet.cell(p.gear_sheet(item)).y * s.scale.y * p.sprite.scale.y - 48 * 1.3) < 1.0, "%s: the %s grew too" % [p.id, item])


func test_pacers_pace_and_stop_for_the_hero() -> void:
	var ow = await _open()
	var p: Person = _person(ow, "wren")
	check(p.paces(), "Wren paces")
	p.hero = null
	var x0: float = p.position.x
	await physics_frames(240)
	check(absf(p.position.x - x0) > 4.0, "and moves")
	p.hero = ow.hero
	ow.hero.drive = Vector2.ZERO
	ow.hero.position = p.position + Vector2(0, TILE)
	await physics_frames(2)
	var x1: float = p.position.x
	await physics_frames(30)
	check_eq(p.position.x, x1, "stands still with the hero beside them")


func test_face_maera_press_talk_and_she_speaks() -> void:
	var ow = await _open()
	var m: Person = _person(ow, "maera")
	ow.hero.place(m.cell + Vector2i(0, 1))
	ow.hero.facing = Vector2.UP
	check(ow.person_in_front() == m, "Maera is in front of the hero")
	ow.hero.facing = Vector2.DOWN
	check(ow.person_in_front() == null, "not with your back to her")
	ow.hero.facing = Vector2.UP
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	ow._unhandled_input(ev)
	check(ow.talking and ow.box.is_open(), "the talk key opens the box")
	check_eq(ow.box.speaker_label.text, "Warden Maera", "with her name")
	check(Audio.ducked, "the music ducks")
	check_eq(m.facing, Vector2.DOWN, "she turns to the hero")
	await _click_through(ow)
	check(not ow.talking and not ow.box.is_open(), "the talk ends")
	check(not Audio.ducked, "the music comes back")
	check(Game.flags.has("met:maera"), "she remembers you")


func test_the_key_to_talk_floats_over_whoever_is_near() -> void:
	var ow = await _open()
	var m: Person = _person(ow, "maera")
	check(not ow.chest_hint.visible, "nothing with nobody near")
	ow.hero.place(m.cell + Vector2i(0, 1))
	ow.hero.facing = Vector2.UP
	await physics_frames(2)
	var row: Node = ow.chest_hint.get_child(0)
	check(ow.chest_hint.visible and row.get_child(1).text == "to talk", "[key] to talk, over Maera")
	check_eq(row.get_child(0).text, "[%s]" % UiSettings.key_name("interact"), "the key or button that does it")
	ow.talk(m)
	await _click_through(ow)
	await physics_frames(2)
	check(ow.chest_hint.visible, "every time, not only the first")
	ow.hero.facing = Vector2.DOWN
	await physics_frames(2)
	check(ow.chest_hint.visible, "with his back to her too")
	ow.talk(ow.person_near())
	await physics_frames(2)
	check(ow.hero.facing == Vector2.UP and not ow.chest_hint.visible, "he turns to her, and it is gone while they talk")
	await _click_through(ow)
	for p: Person in ow.people:
		p.hero = null
		if p.visible:
			ow.hero.position = p.position + Vector2(0, 30)
			check(ow.person_near() != null, p.id + " can be talked to")
	ow.hero.place(m.cell + Vector2i(0, 4))
	await physics_frames(2)
	check(not ow.chest_hint.visible, "gone when he walks away")


func test_talking_from_below_hides_nobody() -> void:
	var ow = await _open()
	for m in ow.monsters:
		m.queue_free()
	ow.monsters.clear()
	var tried := 0
	for p: Person in ow.people:
		if not p.visible or not ow._can_stand(p.cell + Vector2i.DOWN):
			continue
		tried += 1
		ow.hero.position = p.position + Vector2(5, 26)      # as close as a player gets, and a little to one side
		ow.hero.facing = Vector2.UP
		ow.last_cell = ow.hero.cell()
		var stood: Vector2 = ow.hero.position
		ow.talk(p)
		await physics_frames(15)
		var top: float = ow.hero.position.y + ow.hero.sprite.position.y - 52.0     # the tip of his hood, the painted one too
		check(top >= p.position.y + 4.0, "%s: seen from head to knees above the hero" % p.id)
		check(ow.hero.z_index > 0 and p.z_index == ow.hero.z_index, p.id + ": both over roofs and trees")
		check_eq(ow.last_cell, Vector2i((stood / TILE).floor()), p.id + ": the step back is no step on the map")
		await _click_through(ow, 0)
		if ow.screen:
			ow.screen.close()
			await frames(2)
		check_eq([ow.hero.z_index, p.z_index], [0, 0], p.id + ": in their places again")
		check_eq(ow.hero.position, stood, p.id + ": and he is back where he stood")
	check(tried > 10, "most people can be talked to from below (%d)" % tried)
	var m: Person = _person(ow, "maera")
	ow.hero.position = m.position + Vector2(TILE, 0)
	check(ow._step_back(m) == null, "beside her he covers nobody: he stays")


func test_lines_change_with_the_gloom() -> void:
	var c := Conversation.new("bram")
	check(c.page().contains("Maera"), "first time: Bram's greeting")
	Game.flags["met:bram"] = true
	Game.gloom = 0.7
	check(Conversation.new("bram").page().contains("watch-fires"), "deep gloom: the watch-fires line")


func test_hound_shows_only_while_you_look_for_him() -> void:
	var ow = await _open()
	var ash: Person = _person(ow, "ash")
	check(not ash.visible, "Ash is hidden before the quest")
	Quests.start("lost_hound")
	ow._show_people()
	check(ash.visible, "and there once you look for him")


func test_the_pedlar_opens_her_shop_and_the_smith_his_forge() -> void:
	var ow = await _open()
	for who in [["tamsin", "ShopScreen"], ["garrick", "ForgeScreen"]]:
		var p: Person = _person(ow, who[0])
		ow.talk(p)
		await _click_through(ow, 0)
		check(ow.screen != null and ow.screen.get_script().get_global_name() == who[1], "%s opens the %s" % who)
		check(ow.talking and Audio.ducked, "everyone waits while it is open")
		ow.screen.close()
		await frames(2)
		check(not ow.talking and ow.screen == null, "and the walk goes on after")


## A "!" over whoever the main story waits for, and over nobody else.
func test_the_mark_is_over_whoever_the_story_waits_for() -> void:
	Game.reset()
	Quests.start_main()
	var ow = await _open()
	var marked := func() -> Array: return ow.people.filter(func(p): return p.mark.visible).map(func(p): return p.id)
	check_eq(marked.call(), ["maera"], "a new game: Maera")
	var maera := _person(ow, "maera")
	maera.position = ow.hero.position + Vector2(0, -40)
	ow.talk(maera)
	check_eq(marked.call(), [], "none while they speak")
	await _click_through(ow)
	check(not ow.talking, "the talk is over")
	check_eq(marked.call(), [], "she has told you: into the Mine")
	Quests.advance("main_home")
	check_eq(marked.call(), ["maera"], "back to Maera")
	var chapters := 0
	for id in RulesData.get_file("main_quest")["quests"]:                 # every step that sends you to someone marks them
		for n in Quests.steps(id).size():
			Game.flags["quests"] = {id: n}
			var to: String = Quests.step_target(id)
			if to.begins_with("person:"):
				chapters += 1
				ow._show_people()
				check(to.substr(7) in marked.call(), "%s step %d: %s" % [id, n, to])
	check(chapters >= 14, "%d such steps" % chapters)
	Game.flags["quests"] = {"lost_hound": 0}
	ow._show_people()
	check_eq(marked.call(), [], "a side quest marks nobody")
