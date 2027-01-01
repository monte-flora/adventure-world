class_name StoryCard
extends CanvasLayer
## A story scene over the running screen: black or one charcoal picture (Intro's look), one line at a time.
## The game stands still while it is open. Story.play (rules/story.gd) opens it.
## JUMP / INTERACT / ATTACK: the next line (or the rest of one still fading in). ESC ends the scene, but
## stops at a choice or a hold, which can't be skipped.
## Lines (rules/data/story.json):
##   {"say": "..."}, {"who": "...", "say": "..."}      words, with a speaker or none
##   {"voice": "..."}                                  no speaker; the music dips while it shows
##   {"pic": "name"}                                   the picture from here on (black if it isn't there);
##                                                     "pan": true: a hold moves it from its top to its foot
##                                                     "reach": 0.3: its flame lights only so much of it
##   "shade": [x, y, size] on a line of words          the whisperer fades away and gathers there, in the picture's pixels ([]: it goes)
##   {"wait": 5}                                       seconds of nothing
##   {"choice": ["..."], "do": [["set_flag:x"], ..]}   UP/DOWN picks; effects as in people.json
##     with "then": [[lines], ..] the lines that follow each pick
##   {"hold": "interact", "seconds": 1.4}              hold the key; letting go keeps what is done
##     with "say": "Hold [INTERACT] ..." the prompt, "voices": [[2, "..."], ..] the voice after so many seconds,
##     "words": "..." a line over it, "done": a sound when it is held long enough; with no "seconds" it is
##     the lantern's weight (Story.HOLD)
## A line of words can also have "sfx": a sound, "least": seconds before it can be passed, "key": the only
## action that passes it (its key shows as a prompt), "logo": true for the game's logo above it,
## "if": left out unless this is true, or a list of these are (as in people.json).

signal finished

const LAYER := GloomLight.HUD_LAYER + 30      # over the dialogue box and the pause screen (Memories)
const NEXT := ["jump", "interact", "attack", "shoot"]
const FADE := 0.6                             # s a line takes to fade in
const WORDS := Rect2(60, 396, 840, 108)       # 3 lines of the big font, set from the bottom up
const BAR := Rect2(380, 508, 200, 4)          # a hold's progress
const PROMPT_Y := 514                         # under it: the key to hold or press

var lines: Array = []
var replay := false                           # from Memories: choices change nothing
var over := 1.0                               # how black it is over the map (a picture hides it all)
var quiet := false                            # the music is low all through, not only for the voice
var index := -1
var cursor := 0
var film: Intro                               # draws the picture, dark edges, grain and words
var words: Label
var who: Label
var bar: ColorRect
var prompt: Label
var logo: TextureRect
var clock := 0.0                              # seconds waited or held on this line
var _fade: Tween


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	film = Intro.new()
	add_child(film)
	film.still("")
	film.get_node("Black").color.a = over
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
	prompt = UiStyle.label("", "small", UiStyle.LIGHT0, UiStyle.SMALL * 2)
	prompt.name = "Prompt"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position.y = PROMPT_Y
	prompt.size.x = UiStyle.VIEW.x
	prompt.z_index = 11
	film.add_child(prompt)
	logo = TextureRect.new()
	logo.texture = load(Intro.LOGO)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.scale = Vector2(2, 2)
	logo.position = Vector2(UiStyle.VIEW.x / 2 - logo.texture.get_width(), 170)
	logo.z_index = 11
	film.add_child(logo)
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
		film.still(line()["pic"], line().get("pan", false), line().get("reach", 9.0))
		index += 1
	if index >= lines.size():
		_end()
		return
	var l := line()
	clock = 0.0
	cursor = 0
	bar.size = Vector2(0, BAR.size.y)
	Audio.duck(quiet or l.has("voice"))
	who.text = l.get("who", "")
	words.text = l.get("voice", l.get("words", "") if l.has("hold") else l.get("say", ""))
	Controls.show_words(prompt, _keys(l.get("say", "") if l.has("hold") else ("[%s]" % l["key"].to_upper() if l.has("key") else "")))
	logo.visible = l.has("logo")
	if l.has("sfx"):
		Audio.play_sfx(l["sfx"])
	var late := 0.0
	if l.has("shade"):
		late = film.shade(l["shade"])
	film.get_node("Hint").visible = words.text != "" and not l.has("hold") and not l.has("key") and not l.has("least")   # "SPACE next, ESC skip"
	if l.has("choice"):
		_show_choices()
	_fade_in(late if l.has("voice") else 0.0)              # it speaks once it is there


## "[INTERACT]" -> "[{interact}]", which Controls shows as the key or button that does it now.
static func _keys(text: String) -> String:
	for a in NEXT:
		text = text.replace("[%s]" % a.to_upper(), "[{%s}]" % a)
	return text


func _fade_in(late := 0.0) -> void:
	who.position.y = WORDS.end.y - words.get_line_count() * words.get_line_height() - UiStyle.BODY * 2 - 8
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	for w: CanvasItem in [who, words, logo]:
		w.modulate.a = 0.0
		_fade.tween_property(w, "modulate:a", 1.0, FADE).set_delay(late)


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
			if l.has("then"):
				lines = lines.slice(0, index + 1) + l["then"][cursor] + lines.slice(index + 1)
			next()
	elif action in NEXT and action == l.get("key", action) and not l.has("hold") and not l.has("wait") \
			and clock >= float(l.get("least", 0.0)):
		if _fade.is_running():
			_fade.custom_step(60.0)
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
			film.still(line()["pic"], line().get("pan", false), line().get("reach", 9.0))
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
			_hold(l, delta)
		bar.size.x = BAR.size.x * minf(1.0, clock / float(l["seconds"]))
		if clock >= float(l["seconds"]):
			if l.has("done"):
				Audio.play_sfx(l["done"])
			next()
	elif l.has("least"):
		clock += delta
		film.get_node("Hint").visible = clock >= float(l["least"])


func _hold(l: Dictionary, delta: float) -> void:
	for v in l.get("voices", []):
		if clock < float(v[0]) and clock + delta >= float(v[0]):
			words.text = v[1]
			Audio.duck(true)
			_fade_in()
	clock += delta
	if film.zoom > 1.1:                       # a picture with "pan"
		film.pan(minf(1.0, clock / float(l["seconds"])))


## Every key stops here but M (sound), so nothing behind the card hears it.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action("mute"):
		return
	get_viewport().set_input_as_handled()
	for a in NEXT + ["move_up", "move_down", "pause"]:
		if event.is_action_pressed(a):
			press(a)
			return
