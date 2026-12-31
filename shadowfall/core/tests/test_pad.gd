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
	check_eq([Controls.key("jump"), Controls.key("attack"), Controls.key("tool"), Controls.key("heal"), Controls.key("pause")], ["CROSS", "SQUARE", "L2", "L1", "OPTIONS"], "by the names on a PlayStation pad")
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
	check_eq(hint.text, "UP/DOWN choose   A confirm", "the title now names the button")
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
