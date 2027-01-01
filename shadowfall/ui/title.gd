extends Control
## The title screen: the Shadowfall logo and the menu
## (Continue when there is a save, New journey; Screen and Quit on desktop). UP/DOWN choose, SPACE/G confirm.
## Continue first asks you to take up the lantern again: a key to hold (Story.morning).
## Applies the player's settings (volume, remapped keys) once per run.
## New journey first plays the opening movie (ui/intro.gd): five short shots with one line each
## (rules/data/main_quest.json "story.opening", Quests.story). SPACE/G the next shot, ESC skips them all.

const LOGO := "res://ui/fonts/shadowfall_logo.png"
const PORTRAIT := "res://art/ui/hero_portrait.png"  # the Lanternbearer (art/src/make_hero.py)

const GO_ON := ["jump", "interact", "attack", "shoot"]   # any of a pad's four buttons

static var _settings_applied := false

var items: PackedStringArray = []
var cursor := 0
var _rows: Array[Label] = []
var movie: Intro                        # the opening movie while it plays


func _ready() -> void:
	if not _settings_applied:
		UiSettings.load_and_apply()
		_settings_applied = true
	theme = UiStyle.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiStyle.INK0
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var logo := TextureRect.new()
	logo.texture = load(LOGO)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.stretch_mode = TextureRect.STRETCH_KEEP
	logo.size = logo.texture.get_size()
	logo.scale = Vector2(2, 2)
	logo.position = Vector2((UiStyle.VIEW.x - logo.size.x * 2) / 2, 96)
	add_child(logo)
	var hero := TextureRect.new()
	hero.name = "Portrait"
	hero.texture = load(PORTRAIT)
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.size = hero.texture.get_size()
	hero.scale = Vector2(2, 2)
	hero.position = Vector2(24, UiStyle.VIEW.y - hero.size.y * 2 - 12)
	add_child(hero)
	items = PackedStringArray(["Continue"]) if Game.has_save() else PackedStringArray()
	items.append("New journey")
	if GameScreen.can_change():
		items.append("Screen")
	if not OS.has_feature("web"):
		items.append("Quit")
	for i in items.size():
		var row := UiStyle.label("", "body", UiStyle.INK6, UiStyle.BODY * 2)
		_center(row, 340 + i * UiStyle.BODY * 2 + i * 4)
		_rows.append(row)
	var hint := Controls.show_words(UiStyle.label("", "small", UiStyle.INK4), "{move_up}/{move_down} choose   {jump} confirm")
	_center(hint, UiStyle.VIEW.y - 24)
	get_tree().root.size_changed.connect(_draw_menu)     # ALT+ENTER changes the Screen row
	_draw_menu()


func _center(l: Label, y: float) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size.x = UiStyle.VIEW.x
	add_child(l)


func _draw_menu() -> void:
	for i in _rows.size():
		var on := i == cursor
		var text: String = "Screen: " + GameScreen.NAMES[UiSettings.screen] if items[i] == "Screen" else items[i]
		_rows[i].text = ("> %s <" if on else "%s") % text
		_rows[i].add_theme_color_override("font_color", UiStyle.LIGHT0 if on else UiStyle.INK5)


func showing_story() -> bool:
	return movie != null


func press(action: String) -> void:
	if showing_story():
		if action == "pause":
			movie.skip()
		elif action in GO_ON:
			movie.next()
		return
	match action:
		"move_up":
			cursor = posmod(cursor - 1, items.size())
			_draw_menu()
		"move_down":
			cursor = posmod(cursor + 1, items.size())
			_draw_menu()
		"move_left", "move_right":
			if items[cursor] == "Screen":
				UiSettings.step_screen(1 if action == "move_right" else -1)
				_draw_menu()
		"jump", "interact", "attack", "shoot":
			choose(items[cursor])


func choose(item: String) -> void:
	match item:
		"Continue":
			if not Game.load_save():
				Game.reset()
			Quests.catch_up()
			if Story.ending_due() != "":    # he was beaten, but the choice or its ending is still to come
				Scenes.goto("boss", {"choice": true})
			else:
				await Story.morning(self)
				Scenes.goto("overworld")
		"New journey":
			Game.reset()
			Quests.start_main()             # the first quest is in the log from the first step
			Game.flags["opening"] = true    # the lamp goes out (overworld/opening.gd)
			movie = Intro.new()
			add_child(movie)
			movie.finished.connect(_story_done)
			movie.start(Quests.story("opening"))
		"Screen":
			UiSettings.step_screen(1)
			_draw_menu()
		"Quit":
			get_tree().quit()


## The movie is over (its last scene, or ESC): on to the realm.
func _story_done() -> void:
	movie = null
	Scenes.goto("overworld")


func _unhandled_input(event: InputEvent) -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "pause"] + GO_ON:
		if event.is_action_pressed(a):
			get_viewport().set_input_as_handled()    # first: the press may leave this screen, and its viewport with it
			if a == "pause" and event is InputEventJoypadButton and not showing_story():
				a = "jump"                           # OPTIONS starts the game too
			press(a)
			return
