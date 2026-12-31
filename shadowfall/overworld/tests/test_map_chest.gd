extends TestCase
## The realm's chests (T): interact beside one opens it once, pays once, and it stays open after a save and load.


func _open(args := {}) -> Node:
	Scenes.goto("overworld", args)
	await physics_frames(2)
	return Scenes.screen


func _press(ow: Node) -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	ow._unhandled_input(ev)
	await physics_frames(1)


func _chests(w: WorldMap, land := "") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: Vector2i in w.cells:
		if w.at(p) == "T" and (land == "" or w.land(p) == land):
			out.append(p)
	return out


func test_a_chest_opens_once_and_stays_open() -> void:
	Game.reset()
	var ow = await _open()
	var c: Vector2i = _chests(ow.world, "emberhold")[0]
	ow.hero.place(c + Vector2i(3, 0))
	await _press(ow)
	check_eq(Game.gold, 0, "too far away: nothing")
	ow.hero.place(ow._beside(c))
	await _press(ow)
	check_eq(Game.gold, 10, "the first chest holds 10 gold")
	await _press(ow)
	check_eq(Game.gold, 10, "and pays once")
	check(Game.save(), "saved")
	Game.reset()
	check(Game.load_save(), "loaded")
	check_eq(Game.gold, 10, "the gold is in the save")
	ow = await _open()
	check(MapChest.is_open(ow, c), "it is still open after a reload")
	if RealmProps.landmark("T") != "":                 # the painted pictures are local art
		var s: Sprite2D = ow.world.get_meta("chests")[c]
		check(s.texture == RealmProps.texture("chest_open"), "and looks open")
	ow.hero.place(ow._beside(c))
	await _press(ow)
	check_eq(Game.gold, 10, "and stays empty")
	Game.reset()


func test_every_chest_opens_and_later_lands_pay_more() -> void:
	for realm in ["light", "nightfall"]:
		Game.reset()
		var ow = await _open({"realm": realm})
		for m in ow.monsters:
			m.set_physics_process(false)
		for c in _chests(ow.world):
			var before := Game.gold
			ow.hero.place(ow._beside(c))
			await _press(ow)
			var want: int = MapChest.GOLD[WorldMap.realm_id(ow.world.land(c))]
			check_eq(Game.gold - before, want, "the chest at %s (%s)" % [c, ow.world.land(c)])
			check(want >= 10, "at least 10")
	Game.reset()


func test_a_hint_says_which_key_opens_it() -> void:
	Game.reset()
	var ow = await _open()
	for m in ow.monsters:
		m.set_physics_process(false)
	var c: Vector2i = _chests(ow.world, "emberhold")[0]
	ow.hero.place(c + Vector2i(3, 0))
	await physics_frames(2)
	check(not ow.chest_hint.visible, "too far away: no hint")
	ow.hero.place(ow._beside(c))
	await physics_frames(2)
	check(ow.chest_hint.visible, "next to it: the hint")
	var words: Array = ow.chest_hint.get_child(0).get_children().map(func(l): return l.text)
	check_eq(words, ["[%s]" % UiSettings.key_name("interact"), "Open"], "the key and what it does")
	await _press(ow)
	await physics_frames(2)
	check(not ow.chest_hint.visible, "open: no hint any more")
	Game.reset()
