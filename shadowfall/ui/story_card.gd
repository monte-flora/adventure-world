class_name StoryCard
extends CanvasLayer
## A story scene over the running screen: black or one charcoal picture (Intro's look), one line at a time.
## The game stands still while it is open. Story.play (rules/story.gd) opens it.
## JUMP / INTERACT / ATTACK: the next line (or the rest of one still fading in). ESC ends the scene, but
## stops at a choice or a hold, which can't be skipped.
## Lines (rules/data/story.json):
##   {"say": "..."}, {"who": "...", "say": "..."}      words, with a speaker or none
##   {"voice": "..."}                                  no speaker; the music dips while it shows
##   {"pic": "name"}                                   the picture from here on (black if it isn't there)
##   {"wait": 5}                                       seconds of nothing
##   {"choice": ["..."], "do": [["set_flag:x"], ..]}   UP/DOWN picks; effects as in people.json
##   {"hold": "interact", "seconds": 1.4}              hold the key; letting go keeps what is done

signal finished

const LAYER := GloomLight.HUD_LAYER + 30      # over the dialogue box and the pause screen (Memories)
const NEXT := ["jump", "interact", "attack"]
const FADE := 0.6                             # s a line takes to fade in
const WORDS := Rect2(60, 396, 840, 108)       # 3 lines of the big font, set from the bottom up
const BAR := Rect2(380, 470, 200, 6)          # a hold's progress

var lines: Array = []
var replay := false                           # from Memories: choices change nothing
var index := -1
var cursor := 0
var film: Intro                               # draws the picture, dark edges, grain and words
var words: Label
var who: Label
var bar: ColorRect
var clock := 0.0                              # seconds waited or held on this line
var _fade: Tween


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	film = Intro.new()
	add_child(film)
	film.still("")
	words = film.get_node("Words")
	words.position = WORDS.position
	words.size = WORDS.size
	words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	who = UiStyle.label("", "body", UiStyle.LIGHT0, UiStyle.BODY * 2)
	who.name = "Who"
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.size.x = UiStyle.VIEW.x
	who.z_index = 11
	film.add_child(who)
	bar = ColorRect.new()
	bar.color = UiStyle.LIGHT0
	bar.position = BAR.position
	bar.z_index = 11
	film.add_child(bar)
	next()


## However it closes (the last line, or the screen under it goes), the game and the music go on.
func _exit_tree() -> void:
	Audio.duck(false)
	get_tree().paused = Scenes.is_paused()


func line() -> Dictionary:
	return lines[index] if index >= 0 and index < lines.size() else {}


func next() -> void:
	index += 1
	while line().has("pic"):
		film.still(line()["pic"])
		index += 1
	if index >= lines.size():
		_end()
		return
	var l := line()
	clock = 0.0
	cursor = 0
	bar.size = Vector2(0, BAR.size.y)
	Audio.duck(l.has("voice"))
	who.text = l.get("who", "")
	words.text = l.get("say", l.get("voice", ""))
	film.get_node("Hint").visible = l.has("say") or l.has("voice")      # "SPACE next, ESC skip"
	if l.has("choice"):
		_show_choices()
	who.position.y = WORDS.end.y - words.get_line_count() * words.get_line_height() - UiStyle.BODY * 2 - 8
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for w: Label in [who, words]:
		w.modulate.a = 0.0
		_fade.tween_property(w, "modulate:a", 1.0, FADE)


func _show_choices() -> void:
	var out := PackedStringArray()
	for i in line()["choice"].size():
		out.append(("> %s <" if i == cursor else "%s") % line()["choice"][i])
	words.text = "\n".join(out)


func press(action: String) -> void:
	var l := line()
	if action == "pause":
		skip()
	elif l.has("choice"):
		if action in ["move_up", "move_down"]:
			cursor = posmod(cursor + (1 if action == "move_down" else -1), l["choice"].size())
			_show_choices()
		elif action in NEXT:
			var effects: Array = l.get("do", [])
			if not replay and cursor < effects.size():
				for e in effects[cursor]:
					Conversation.apply(e)
			next()
	elif action in NEXT and not l.has("hold") and not l.has("wait"):
		if _fade.is_running():
			_fade.custom_step(FADE)
		else:
			next()


## ESC: on to the next choice or hold, or the end.
func skip() -> void:
	if line().has("choice") or line().has("hold"):
		return
	while index < lines.size():
		if index + 1 < lines.size() and (lines[index + 1].has("choice") or lines[index + 1].has("hold")):
			next()
			return
		index += 1
		if line().has("pic"):
			film.still(line()["pic"])
	_end()


func _end() -> void:
	get_parent().remove_child(self)           # gone before the next scene opens
	queue_free()
	finished.emit()


func _process(delta: float) -> void:
	var l := line()
	if l.has("wait"):
		clock += delta
		if clock >= float(l["wait"]):
			next()
	elif l.has("hold"):
		if Input.is_action_pressed(l["hold"]):
			clock += delta
		bar.size.x = BAR.size.x * minf(1.0, clock / float(l["seconds"]))
		if clock >= float(l["seconds"]):
			next()


## Every key stops here but M (sound), so nothing behind the card hears it.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action("mute"):
		return
	get_viewport().set_input_as_handled()
	for a in NEXT + ["move_up", "move_down", "pause"]:
		if event.is_action_pressed(a):
			press(a)
			return
