extends Control
## The title screen: the Shadowfall logo, a line of lore, and the menu
## (Continue when there is a save, New journey, Quit on desktop). UP/DOWN choose, SPACE/G confirm.
## Applies the player's settings (volume, remapped keys) once per run.
## New journey first shows the opening story cards (rules/data/main_quest.json "story.opening",
## Quests.story): SPACE/G the next card, ESC skips them all. (playtest 2026-12-18: they were never shown.)

const LOGO := "res://ui/fonts/shadowfall_logo.png"
const PORTRAIT := "res://art/ui/hero_portrait.png"  # the Lanternbearer (art/src/make_hero.py)

static var _settings_applied := false

var items: PackedStringArray = []
var cursor := 0
var _rows: Array[Label] = []
var cards := []                         # the opening story cards still to show: [[title, words, picture], ...]
var _card: Control                      # the card on screen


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
	var lore := UiStyle.label("The last light gutters. The Shadow King wakes.", "body", UiStyle.INK5)
	_center(lore, 96 + logo.size.y * 2 + 24)
	items = PackedStringArray(["Continue"]) if Game.has_save() else PackedStringArray()
	items.append("New journey")
	if not OS.has_feature("web"):
		items.append("Quit")
	for i in items.size():
		var row := UiStyle.label("", "body", UiStyle.INK6, UiStyle.BODY * 2)
		_center(row, 340 + i * UiStyle.BODY * 2 + i * 4)
		_rows.append(row)
	var hint := UiStyle.label("UP/DOWN choose   SPACE confirm", "small", UiStyle.INK4)
	_center(hint, UiStyle.VIEW.y - 24)
	_draw_menu()


func _center(l: Label, y: float) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size.x = UiStyle.VIEW.x
	add_child(l)


func _draw_menu() -> void:
	for i in _rows.size():
		var on := i == cursor
		_rows[i].text = ("> %s <" if on else "%s") % items[i]
		_rows[i].add_theme_color_override("font_color", UiStyle.LIGHT0 if on else UiStyle.INK5)


func showing_story() -> bool:
	return _card != null


func press(action: String) -> void:
	if showing_story():
		if action == "pause":
			cards.clear()
		if action in ["jump", "interact", "pause"]:
			_next_card()
		return
	match action:
		"move_up":
			cursor = posmod(cursor - 1, items.size())
			_draw_menu()
		"move_down":
			cursor = posmod(cursor + 1, items.size())
			_draw_menu()
		"jump", "interact":
			choose(items[cursor])


func choose(item: String) -> void:
	match item:
		"Continue":
			if not Game.load_save():
				Game.reset()
			Scenes.goto("overworld")
		"New journey":
			Game.reset()
			cards = Quests.story("opening")
			_next_card()
		"Quit":
			get_tree().quit()


## One story card over the title (a dark panel, the card's title in gold, its words), or the realm
## once they are all read.
func _next_card() -> void:
	if _card:
		_card.queue_free()
		_card = null
	if cards.is_empty():
		Scenes.goto("overworld")
		return
	var c: Array = cards.pop_front()
	_card = ColorRect.new()
	_card.color = UiStyle.INK0
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_card)
	var head := UiStyle.label(c[0], "body", UiStyle.LIGHT0, UiStyle.BODY * 2)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.position = Vector2(0, 150)
	head.size.x = UiStyle.VIEW.x
	_card.add_child(head)
	var words := UiStyle.label(c[1], "body", UiStyle.INK6, UiStyle.BODY * 3 / 2)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.position = Vector2(120, 220)
	words.size = Vector2(UiStyle.VIEW.x - 240, 200)
	_card.add_child(words)
	var hint := UiStyle.label("SPACE next   ESC skip", "small", UiStyle.INK4)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, UiStyle.VIEW.y - 24)
	hint.size.x = UiStyle.VIEW.x
	_card.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	for a in ["move_up", "move_down", "jump", "interact", "pause"]:
		if event.is_action_pressed(a):
			press(a)
			get_viewport().set_input_as_handled()
			return
