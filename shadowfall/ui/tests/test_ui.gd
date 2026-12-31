extends TestCase
## UI: every screen opens, the HUD follows Game, the text box pages, the pause tabs, remapping.

const SETTINGS := "user://test_ui_settings.cfg"


func _before() -> void:
	UiSettings.path = SETTINGS
	DirAccess.remove_absolute(SETTINGS)


func _after() -> void:
	UiSettings.reset()
	DirAccess.remove_absolute(SETTINGS)
	UiSettings.path = UiSettings.PATH


func _open_pause() -> Node:
	Scenes.goto("overworld")
	await frames(1)
	Scenes.pause()
	await frames(1)
	return Scenes._pause


## Every visible Control inside the 960×540 view.
func _fits(root: Node, what: String) -> void:
	var view := Rect2(Vector2.ZERO, UiStyle.VIEW)
	for c in root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.is_visible_in_tree() and ctl.size != Vector2.ZERO:
			var r := ctl.get_global_rect()
			check(view.encloses(r.grow(-0.5)), "%s: %s at %s is inside 960x540" % [what, ctl.name, r])


func test_title_opens_and_menu_starts() -> void:
	_before()
	Scenes.goto("title")
	await frames(2)
	var t = Scenes.screen
	check(t != null and t.name == "Title", "title opens")
	check("New journey" in t.items, "New journey in the menu")
	_fits(t, "title")
	t.cursor = t.items.find("New journey")
	t.press("jump")
	check(t.showing_story(), "New journey opens the story cards first")
	var n := 0
	while t.showing_story() and n < 10:
		t.press("jump")                              # SPACE: the next card
		n += 1
	check_eq(n, Quests.story("opening").size(), "one press a card")
	await frames(2)
	check_eq(Scenes.current, "overworld", "New journey goes to the realm")
	_after()


func test_title_has_the_name_and_nothing_under_it() -> void:
	_before()
	Scenes.goto("title")
	await frames(2)
	var texts: Array = Scenes.screen.find_children("*", "Label", true, false).map(func(l): return l.text)
	check_eq(texts.size(), Scenes.screen.items.size() + 1, "only the menu and the key hint: %s" % [texts])
	_after()


func test_the_window_size_is_kept() -> void:
	_before()
	check_eq(UiSettings.screen, "large", "a first run fills the screen")
	UiSettings.step_screen(1)
	check_eq(UiSettings.screen, "full", "the next one is full screen")
	UiSettings.screen = "large"
	UiSettings.load_and_apply()
	check_eq(UiSettings.screen, "full", "saved and read back")
	UiSettings.step_screen(1)
	check_eq(UiSettings.screen, "window", "and round again")
	UiSettings.screen = "large"
	UiSettings.load_screen()
	check_eq(UiSettings.screen, "window", "the start reads it on its own")
	_after()


func test_window_sizes_and_draw_scale() -> void:
	var room := Vector2i(3456, 1930)
	check_eq(GameScreen.window_size("window", room), Vector2i(1920, 1080), "the plain window")
	var large := GameScreen.window_size("large", room)
	check(large.y == 1930 and absf(large.x / float(large.y) - 16.0 / 9.0) < 0.002, "large fills the height at 16:9: %s" % large)
	check_eq(GameScreen.window_size("window", Vector2i(1440, 810)), Vector2i(1440, 810), "never bigger than the display")
	check_eq(GameScreen.draw_scale(Vector2(1920, 1080)), 2, "fits exactly: as it is")
	check_eq(GameScreen.draw_scale(Vector2(3456, 2168)), 4, "3.6x: drawn at 4x, then shrunk")
	check_eq(GameScreen.draw_scale(Vector2(800, 450)), 1, "a tiny window")
	check(not GameScreen.can_change(), "headless: there is no window to change")


func test_full_screen_keys_are_free() -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = KEY_ENTER
	check(not GameScreen.is_full_key(e), "ENTER alone is not it")
	e.alt_pressed = true
	check(GameScreen.is_full_key(e), "ALT+ENTER is")
	e.alt_pressed = false
	e.physical_keycode = GameScreen.FULL_KEY
	check(GameScreen.is_full_key(e), "F11 is")
	for a in Controls.BINDINGS:
		for k in [GameScreen.FULL_KEY, KEY_ENTER]:
			check(k not in Controls.BINDINGS[a][0], "%s doesn't use it" % a)


func test_hud_shows_hearts_stones_gold() -> void:
	var hud = load("res://ui/hud.tscn").instantiate()
	add_child(hud)
	await frames(1)
	check_eq(hud.hearts.text.length(), Game.hearts, "one heart per heart")
	check_eq(hud.stones.text, UiStyle.STONE + " 0/7", "no stones yet")
	Game.hearts = 3
	Game.gold = 120
	Game.take_stone("dawn")
	await frames(1)
	check_eq(hud.hearts.text.length(), 3, "3 full hearts")
	check_eq(hud.lost.text.length(), Game.max_hearts - 3, "the lost hearts show dim")
	check_eq(hud.gold.text, UiStyle.COIN + " 120", "gold")
	check_eq(hud.stones.text, UiStyle.STONE + " 1/7", "1 stone")
	check(hud.layer > 10, "HUD sits above the light layer")
	_fits(hud, "hud")
	hud.queue_free()


func test_dialogue_box_three_lines_and_pages() -> void:
	var box = load("res://ui/dialogue_box.tscn").instantiate()
	add_child(box)
	await frames(1)
	check(not box.visible, "hidden until someone talks")
	var long := "The *Dawnstone* sleeps beneath the Weepingwold, where the old roots drink the dark. ".repeat(6)
	box.say("Warden", long)
	check(box.visible, "shows")
	check(box.pages.size() >= 2, "long talk makes more than one page (%d)" % box.pages.size())
	for p in box.pages:
		check(p.split("\n").size() <= 3, "at most 3 lines a page")
	check("[color=#f7c64a]Dawnstone[/color]" in box.text.text, "the important word is light0")
	_fits(box, "dialogue")
	var done := [false]
	box.finished.connect(func(): done[0] = true)
	for i in box.pages.size() * 2 + 1:
		box.advance()
	check(done[0] and not box.visible, "closes after the last page")
	box.queue_free()


func test_dialogue_says_what_goes_on_once_the_page_is_all_there() -> void:
	var box = load("res://ui/dialogue_box.tscn").instantiate()
	add_child(box)
	box.say("Warden Maera", "Keep your lantern lit, and stay on the road until the last of the lamps is behind you.")
	await frames(2)
	check_eq(box.more.modulate.a, 0.0, "not while the words type")
	box.advance()
	await frames(2)
	check_eq(box.more.modulate.a, 1.0, "once the page is all there")
	check_eq(box.more.text, "Press %s to continue" % Controls.key("jump"), "with the key that does it")
	var r: Rect2 = box.more.get_global_rect()
	check(r.position.y >= box.text.get_global_rect().end.y and box._panel.get_global_rect().encloses(r), "under the words, inside the box")
	box.ask("Warden Maera", PackedStringArray(["Yes", "No"]))
	await frames(2)
	check_eq(box.more.modulate.a, 0.0, "not over a choice")
	box._pick(0)
	box.queue_free()


func test_dialogue_face_beside_the_box() -> void:
	var box = load("res://ui/dialogue_box.tscn").instantiate()
	add_child(box)
	await frames(1)
	check(box.face_for("no_such_look") == null and box.face_for("") == null, "no face picture: none")
	box.say("Warden Maera", "Keep your lantern lit.")
	await frames(1)
	check(not box.face_panel.visible, "no face: no slot")
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("0b0a12"))
	var face := ImageTexture.create_from_image(img)
	box.say("Warden Maera", "Keep your lantern lit.", face)
	await frames(2)
	check(box.face_panel.visible and box.face_rect.texture == face, "the face shows")
	var f: Rect2 = box.face_panel.get_global_rect()
	var b: Rect2 = box._panel.get_global_rect()
	check(f.end.x <= b.position.x and is_equal_approx(f.end.y, b.end.y), "left of the box, bottoms level: %s %s" % [f, b])
	check(is_equal_approx(f.size.y, b.size.y), "as tall as the 3-line box")
	_fits(box, "dialogue with a face")
	box.ask("Warden Maera", PackedStringArray(["Yes", "No"]))
	check(not box.face_panel.visible, "ask with no face hides it")
	box._pick(0)
	box.queue_free()


func test_dialogue_moving_face_plays_while_typing() -> void:
	var box = load("res://ui/dialogue_box.tscn").instantiate()
	add_child(box)
	await frames(1)
	check(box.face_anim_for("no_such_look").is_empty() and box.face_anim_for("").is_empty(), "no moving face: none")
	var img := Image.create(64 * 3, 64, false, Image.FORMAT_RGBA8)
	for i in 3:
		img.fill_rect(Rect2i(i * 64, 0, 64, 64), Color(i / 3.0, 0.2, 0.3))
	var anim: Dictionary = box.face_anim(ImageTexture.create_from_image(img), {"fps": 30, "frames": 3, "size": [64, 64]})
	check_eq(anim["frames"].size(), 3, "3 frames from the strip")
	check_eq(anim["frames"][2].region, Rect2(128, 0, 64, 64), "frame 3's place in the strip")
	box.say("Seer", "The stars are quiet tonight, little one. Listen to them while the lantern burns low and long.", null, anim)
	check(box.face_panel.visible and box.face_rect.texture == anim["frames"][0], "starts on frame 0")
	var seen := {}
	for i in 20:
		await frames(1)
		seen[box.face_rect.texture] = true
	check(seen.size() >= 2, "plays while the words type: %d frames seen" % seen.size())
	box.advance()                                          # the rest of the page shows at once
	await frames(2)
	check(box.face_rect.texture == anim["frames"][0], "rests on frame 0 once typed")
	box.ask("Seer", PackedStringArray(["Yes", "No"]), null, anim)
	await frames(3)
	check(box.face_rect.texture == anim["frames"][0], "still while picking")
	box._pick(0)
	box.say("Warden Maera", "Keep your lantern lit.")
	await frames(2)
	check(not box.face_panel.visible and box.anim_frames.is_empty(), "the next speaker without a face: no slot, no animation")
	box.queue_free()


func test_pause_opens_every_tab() -> void:
	_before()
	Quests.start_main()
	Sigils.gain("keen_edge")
	Sigils.gain("hardy")
	Sigils.wear("hardy")
	Game.flags["map_screen"] = [2, 1]
	Game.take_stone("dawn")
	var p = await _open_pause()
	check(p != null, "pause opens")
	for i in p.TABS.size():
		p.show_tab(i)
		await frames(1)
		check(p._content.get_child_count() > 0, p.TABS[i] + " has content")
		_fits(p, "pause " + p.TABS[i])
	p.show_tab(p.TABS.find("JOURNEY"))
	var log: Array = p.quest_entries()
	check_eq(log.size(), 1, "quest log lists the main quest")
	if log.size() == 1:
		check_eq(log[0].title, "The Dawnstone", "by its title")
		check(log[0].text != "", "with the step you're on")
	check_eq(p.sigil_slots(), 3, "3 sigil slots with 1 stone")
	check_eq(p.sigils_equipped(), ["hardy"], "the worn sigil")
	p.press("map")
	check_eq(p.TABS[p.tab], "MAP", "TAB opens the map")
	p.press("tool")
	check_eq(p.TABS[p.tab], "SIGILS", "E: next tab")
	p.press("heal")
	p.press("heal")
	check_eq(p.TABS[p.tab], "JOURNEY", "Q: back a tab")
	p.press("jump")   # Resume
	await frames(1)
	check(not get_tree().paused, "Resume unpauses")
	_after()


func test_volume_steps_and_saves() -> void:
	_before()
	var p = await _open_pause()
	p.show_tab(p.TABS.find("SETTINGS"))
	var before: float = UiSettings.volume["Master"]
	p.press("move_left")
	check(is_equal_approx(UiSettings.volume["Master"], before - 0.1), "LEFT lowers master 10%")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), before - 0.1), "the Master bus follows")
	UiSettings.volume["Master"] = 1.0
	UiSettings.load_and_apply()
	check(is_equal_approx(UiSettings.volume["Master"], before - 0.1), "saved and read back")
	Scenes.resume()
	_after()


func test_screen_shake_row_toggles_and_saves() -> void:
	_before()
	var p = await _open_pause()
	p.show_tab(p.TABS.find("SETTINGS"))
	p.cursor = UiSettings.BUSES.size()
	check_eq(p.rows[p.cursor].text, "Screen shake", "the row is under the volumes")
	UiSettings.screen_shake = true
	p.press("move_right")
	check(not UiSettings.screen_shake, "RIGHT turns the shake off")
	check_eq(p.rows[p.cursor].value, "OFF", "the row says OFF")
	UiSettings.screen_shake = true
	UiSettings.load_and_apply()
	check(not UiSettings.screen_shake, "saved and read back")
	p.press("jump")
	check(UiSettings.screen_shake, "SPACE turns it back on")
	Scenes.resume()
	_after()


func test_remap_changes_input_map() -> void:
	_before()
	var p = await _open_pause()
	p.show_tab(p.TABS.find("CONTROLS"))
	p.cursor = UiSettings.REMAPPABLE.keys().find("attack")
	p.press("jump")
	check_eq(p.remapping, "attack", "waiting for a key")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_J
	k.pressed = true
	check(p.capture(k), "key taken")
	var r := InputEventKey.new()
	r.physical_keycode = KEY_R
	check(InputMap.action_has_event("attack", k), "J attacks now")
	check(not InputMap.action_has_event("attack", r), "R no longer attacks")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	check(InputMap.action_has_event("attack", pad), "the gamepad button stays")
	# a key moves off the action that had it
	UiSettings.remap_key("jump", KEY_J)
	check(not InputMap.action_has_event("attack", k), "J left attack when it went to jump")
	# ESC cancels without changing anything
	p.cursor = UiSettings.REMAPPABLE.keys().find("dash")
	p.press("jump")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	p.capture(esc)
	check_eq(UiSettings.key_name("dash"), OS.get_keycode_string(KEY_SHIFT), "ESC cancels")
	# saved and applied again on the next run
	Controls.setup()
	UiSettings.load_and_apply()
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	check(InputMap.action_has_event("jump", j), "the remap comes back from the settings file")
	UiSettings.reset()
	check(InputMap.action_has_event("attack", r), "reset: R attacks again")
	Scenes.resume()
	_after()


func test_pixel_font_and_whole_scale() -> void:
	var body := UiStyle.font("body")
	check(body.get_data().size() > 0, "body font loaded")
	check_eq(body.antialiasing, TextServer.FONT_ANTIALIASING_NONE, "no antialiasing")
	check(body.has_char(0xE000) and UiStyle.font("small").has_char(0xE002), "heart and coin glyphs")
	check_eq(get_tree().root.content_scale_size, Vector2i(UiStyle.VIEW), "view is 960x540")
	check_eq(get_tree().root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER, "whole-number scale (×1, ×2)")
	# every label's font size is a whole multiple of its font's line height, so ×1 and ×2 stay sharp
	var hud = load("res://ui/hud.tscn").instantiate()
	add_child(hud)
	var box = load("res://ui/dialogue_box.tscn").instantiate()
	add_child(box)
	await frames(1)
	for root in [hud, box]:
		for l in root.find_children("*", "Label", true, false):
			var s: int = l.get_theme_font_size("font_size")
			check(s % UiStyle.SMALL == 0 or s % UiStyle.BODY == 0, "%s size %d is a whole multiple" % [l.name, s])
	hud.queue_free()
	box.queue_free()


func test_ui_fonts_match_assets() -> void:
	# ui/fonts/ holds copies of assets/fonts/ (the web export can't reach outside res://)
	var src := ProjectSettings.globalize_path("res://").path_join("../assets/fonts").simplify_path()
	if not DirAccess.dir_exists_absolute(src):
		return   # font PR not merged here yet
	for f in ["ShadowfallBody.ttf", "ShadowfallSmall.ttf", "shadowfall_logo.png"]:
		check_eq(FileAccess.get_md5("res://ui/fonts/" + f), FileAccess.get_md5(src.path_join(f)), f + " matches assets/fonts")
