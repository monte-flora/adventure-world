extends TestCase
## Playing with a gamepad: a held stick is one press, and what the screen says to press is what you hold.


func after_each() -> void:
	Controls.pad = false
	Controls.sony = false
	Controls._held.clear()


func _stick(v: float, axis := JOY_AXIS_LEFT_Y) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _button(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame


func test_every_action_has_a_button() -> void:
	Controls.pad = true
	for action in Controls.BINDINGS:
		if action != "mute":
			check(Controls.key(action) != "-", action + " can be done with a pad")
	Controls.sony = true
	check_eq([Controls.key("jump"), Controls.key("attack"), Controls.key("tool"), Controls.key("heal"), Controls.key("pause")], ["\uE020", "\uE022", "\uE02A", "\uE028", "\uE02C"], "a PlayStation pad's own pictures")
	for action in Controls.BINDINGS:
		if action != "mute":
			for f in [UiStyle.font("body"), UiStyle.font("small"), UiStyle.plain()]:
				check(f.has_char(Controls.key(action).unicode_at(0)), "a picture for " + action)
	check_eq(Controls.words("[{interact}] Talk, {back} back"), "\uE021 Talk, \uE021 back", "no brackets round a picture")
	after_each()
	check_eq([Controls.key("jump"), Controls.key("pause"), Controls.key("tool")], ["SPACE", "ESC", "E"], "and the keys without one")


func test_a_held_stick_moves_a_menu_one_row() -> void:
	Scenes.goto("title")
	await frames(3)
	var t = Scenes.screen
	var at: int = t.cursor
	for v in [0.3, 0.6, 0.7, 0.9, 1.0, 0.95, 0.8]:       # one push, as a pad sends it
		await _stick(v)
	check_eq(t.cursor, at + 1, "one row")
	var hint: Label = get_tree().get_nodes_in_group(Controls.WORDS).filter(func(l): return t.is_ancestor_of(l))[0]
	check_eq(hint.text, "\uE024/\uE025 choose   \uE020 confirm" if Controls.sony else "UP/DOWN choose   A confirm", "the title now names the button")
	await _stick(0.0)
	await _stick(1.0)
	check(t.cursor != at + 1, "the next push moves again")
	await _stick(0.0)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_M
	k.pressed = true
	Controls._input(k)
	check_eq(hint.text, "UP/DOWN choose   SPACE confirm", "back at the keyboard")
	after_each()


func test_the_stick_and_the_cross_play_a_cave() -> void:
	Scenes.goto("cave", {"text": "format: 3\nkit: earth\n##############\n#............#\n#............#\n#.S..........#\n##############"})
	await physics_frames(15)
	var h: HeroSide = Scenes.screen.hero
	var x := h.position.x
	await _stick(1.0, JOY_AXIS_LEFT_X)
	await physics_frames(20)
	check(h.position.x > x + 40.0, "the stick runs")
	await _stick(0.0, JOY_AXIS_LEFT_X)
	var jumps := h.jumps
	await _button(JOY_BUTTON_A)
	await physics_frames(4)
	check(h.jumps > jumps, "the lower button jumps")
	after_each()


func test_a_pad_starts_the_game_from_the_title() -> void:
	Controls._plugged(0, true)
	Scenes.goto("title")
	await frames(3)
	var t = Scenes.screen
	var hint: Label = get_tree().get_nodes_in_group(Controls.WORDS).filter(func(l): return t.is_ancestor_of(l))[0]
	check("SPACE" not in hint.text, "a pad that is on is named before the first press")
	t.cursor = t.items.find("New journey")
	await _button(JOY_BUTTON_START)
	check(t.showing_story(), "OPTIONS starts a journey")
	var shots: int = t.movie.cards.size()
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		var at: int = t.movie.index
		await _button(b)
		check_eq(t.movie.index, at + 1, "button %d shows the next shot" % b)
	check_eq(t.movie.index, shots - 1, "the last shot")
	await _button(JOY_BUTTON_A)
	await frames(5)
	check(Scenes.screen.scene_file_path.ends_with("overworld.tscn"), "and then the realm")
	after_each()


func test_a_pad_skips_the_intro() -> void:
	Scenes.goto("title")
	await frames(3)
	Scenes.screen.choose("New journey")
	await frames(2)
	await _button(JOY_BUTTON_START)
	await frames(5)
	check(Scenes.screen.scene_file_path.ends_with("overworld.tscn"), "OPTIONS skips the film")
	after_each()


func test_a_pad_that_goes_off_lets_go() -> void:
	await _stick(1.0, JOY_AXIS_LEFT_X)
	check(Input.is_action_pressed("move_right"), "held")
	Controls._plugged(0, false)
	check(not Input.is_action_pressed("move_right") and Controls.move_vector() == Vector2.ZERO, "he stops")
	check(not Controls.pad, "the keys are named again")
	await _stick(0.0, JOY_AXIS_LEFT_X)
	after_each()


func test_circle_goes_back_in_menus() -> void:
	Scenes.goto("overworld")
	await physics_frames(3)
	Scenes.pause()
	await frames(2)
	check(Scenes.is_paused(), "paused")
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	check_eq(Scenes._pause.tab, 1, "R1: the next tab")
	await _button(JOY_BUTTON_LEFT_SHOULDER)
	check_eq(Scenes._pause.tab, 0, "L1: back")
	await _button(JOY_BUTTON_B)
	await frames(2)
	check(not Scenes.is_paused(), "CIRCLE closes the pause menu")
	var shop := ShopScreen.new()
	shop.trader = "pedlar"
	add_child(shop)
	var left := [false]
	shop.closed.connect(func(): left[0] = true)
	await _button(JOY_BUTTON_B)
	check(left[0], "and leaves a shop")
	after_each()


func test_a_button_put_elsewhere_swaps_and_is_kept() -> void:
	var was: String = UiSettings.path
	UiSettings.path = "user://test_pad_settings.cfg"
	UiSettings.reset()
	UiSettings.remap_button("attack", JOY_BUTTON_A)
	check_eq([UiSettings.button_of("attack"), UiSettings.button_of("jump")], [JOY_BUTTON_A, JOY_BUTTON_X], "they swap: nothing is left without a button")
	UiSettings.remap_button("shoot", UiSettings.TRIGGER + JOY_AXIS_TRIGGER_LEFT)
	check_eq([UiSettings.button_of("shoot"), UiSettings.button_of("tool")], [UiSettings.TRIGGER + JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_Y], "a trigger too")
	UiSettings.save()
	UiSettings.load_and_apply()
	check_eq([UiSettings.button_of("attack"), UiSettings.button_of("jump"), UiSettings.button_of("shoot"), UiSettings.button_of("tool")],
		[JOY_BUTTON_A, JOY_BUTTON_X, UiSettings.TRIGGER + JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_Y], "after a restart")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(UiSettings.path))
	UiSettings.path = was
	UiSettings.reset()
	check_eq(UiSettings.button_of("attack"), JOY_BUTTON_X, "and back")
