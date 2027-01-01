extends TestCase
## The pack: what OPTIONS opens on, and the things he can use anywhere (user, 2026-12-31).


func _press(p: Node, actions: Array) -> void:
	for a in actions:
		p.press(a)


func test_options_opens_on_the_pack_with_the_gold() -> void:
	Scenes.goto("overworld")
	await frames(1)
	Game.gold = 143
	Vitals.give("tonic", 2)
	Vitals.give("oil", 1)
	Game.hearts = 1
	Scenes.pause()
	await frames(1)
	var p = Scenes._pause
	check_eq(p.TABS[p.tab], "PACK", "the first page")
	var words: Array = p.pack.find_children("*", "Label", true, false).map(func(l): return l.text)
	check("143" in words, "his gold")
	check_eq(p.pack.ids[p.pack.at], "tonic", "on the tonic")
	p.press("jump")
	check_eq([Game.hearts, Vitals.count("tonic")], [3, 1], "X drinks it, the game still paused")
	p.press("move_right")
	check_eq(p.pack.ids[p.pack.at], "oil", "the stick goes along")
	p.press("attack")
	check_eq(Pack.quick(), "oil", "SQUARE puts it on R2")
	_press(p, ["move_down", "move_down", "move_right", "move_right", "move_right", "move_left", "move_up", "move_up", "move_up"])
	check(p.pack.at >= 0 and p.pack.at < p.pack.ids.size(), "never off the slots")
	Scenes.resume()


func test_oil_makes_the_sword_bite_for_a_minute() -> void:
	var before := Forge.sword_damage()
	check(not Pack.use("oil"), "none to use")
	Vitals.give("oil", 2)
	check(Pack.use("oil"), "oiled")
	check_eq(Forge.sword_damage(), before + 1, "+1")
	check(not Pack.use("oil"), "not twice at once")
	check_eq(Vitals.count("oil"), 1, "and that one is kept")
	Game.tick(Pack.OIL_SECONDS - 1.0)
	check_eq(Forge.sword_damage(), before + 1, "still, at 59 seconds")
	Game.tick(1.5)
	check_eq(Forge.sword_damage(), before, "worn off")


func test_a_tonic_is_not_wasted() -> void:
	Vitals.give("tonic", 1)
	check(not Pack.use("tonic"), "not when he is whole")
	check_eq(Vitals.count("tonic"), 1, "kept")


func test_the_trigger_drinks_in_a_cave() -> void:
	Scenes.goto("cave", {"text": "format: 3\nkit: earth\n##############\n#............#\n#.S.........C#\n##############"})
	await physics_frames(5)
	var hud: Node = Scenes.screen.find_children("*", "CanvasLayer", true, false).filter(func(n): return "stones" in n and "item" in n)[0]
	check_eq(hud.item.get_child_count(), 0, "nothing shows when he has nothing to use")
	Vitals.give("tonic", 2)
	Game.hearts = 2
	await frames(2)
	check(hud.item.get_child_count() > 0, "the tonic shows under the stones")
	for v in [1.0, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_TRIGGER_RIGHT
		e.axis_value = v
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)
	check_eq([Game.hearts, Vitals.count("tonic")], [4, 1], "R2 drinks one")
	Scenes.screen.hero.position = Scenes.screen._cell_spot(Vector2i(11, 1))
	await physics_frames(3)
	Scenes.screen.dig()
	check_eq(Vitals.count("tonic"), 2, "a cave's first chest holds one")
	Controls._plugged(0, false)
