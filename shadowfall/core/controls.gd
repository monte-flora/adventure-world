extends Node
## The input map (autoload `Controls`), keyboard + gamepad, from docs/teen/gameplay/README.md section 3.
## R attacks everywhere. Actions are made in code so tests and the remap screen (ui/) share one list.
## Owned by core (B0).

signal touched                                   # the pad was picked up or put down: what screens say to press changes

const DEADZONE := 0.25

## action -> [keys], [gamepad buttons], [gamepad axis, direction]
const BINDINGS := {
	"move_left": [[KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [[KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [JOY_AXIS_LEFT_X, 1.0]],
	"move_up": [[KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [JOY_AXIS_LEFT_Y, -1.0]],
	"move_down": [[KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [JOY_AXIS_LEFT_Y, 1.0]],
	"jump": [[KEY_SPACE], [JOY_BUTTON_A], []],
	"attack": [[KEY_R], [JOY_BUTTON_X], []],
	"dash": [[KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"use": [[KEY_T], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],            # the tonic or oil set in the pack
	"shoot": [[KEY_F], [JOY_BUTTON_Y], []],
	"interact": [[KEY_G], [JOY_BUTTON_B], []],
	"heal": [[KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], []],
	"tool": [[KEY_E], [], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"map": [[KEY_TAB], [JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD], []],
	"pause": [[KEY_ESCAPE], [JOY_BUTTON_START], []],
	"mute": [[KEY_M], [], []],
}


func _enter_tree() -> void:
	setup()
	Input.joy_connection_changed.connect(_plugged)
	for device in Input.get_connected_joypads():
		_plugged(device, true)


## A pad that is on names its buttons from the title on, before the first press. One that goes off (a flat battery,
## out of reach) lets go of all it held, or he would run on by himself.
func _plugged(device: int, on: bool) -> void:
	_touched(on, device)
	if on:
		return
	for id in _held.keys():
		if id[0] == device:
			_held.erase(id)
	for action in BINDINGS:
		Input.action_release(action)


func setup() -> void:
	for action in BINDINGS:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, DEADZONE)
		var b: Array = BINDINGS[action]
		for key in b[0]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			InputMap.action_add_event(action, e)
		for button in b[1]:
			var e := InputEventJoypadButton.new()
			e.button_index = button
			InputMap.action_add_event(action, e)
		if b[2].size() == 2:
			var e := InputEventJoypadMotion.new()
			e.axis = b[2][0]
			e.axis_value = b[2][1]
			InputMap.action_add_event(action, e)


## The move stick/keys as a vector (length <= 1).
func move_vector() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


# ---------------------------------------------------------------- what to press, in words

## A gamepad's buttons by name. PlayStation pads have their own.
const BUTTONS := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_START: "START", JOY_BUTTON_BACK: "BACK", JOY_BUTTON_DPAD_UP: "UP", JOY_BUTTON_DPAD_DOWN: "DOWN", JOY_BUTTON_DPAD_LEFT: "LEFT", JOY_BUTTON_DPAD_RIGHT: "RIGHT"}
## They are pictures: symbols in the game's own fonts (assets/fonts/README.md; other fonts need UiStyle.plain()).
const SONY := {JOY_BUTTON_A: "\uE020", JOY_BUTTON_B: "\uE021", JOY_BUTTON_X: "\uE022", JOY_BUTTON_Y: "\uE023",
	JOY_BUTTON_DPAD_UP: "\uE024", JOY_BUTTON_DPAD_DOWN: "\uE025", JOY_BUTTON_DPAD_LEFT: "\uE026", JOY_BUTTON_DPAD_RIGHT: "\uE027",
	JOY_BUTTON_LEFT_SHOULDER: "\uE028", JOY_BUTTON_RIGHT_SHOULDER: "\uE029", JOY_BUTTON_START: "\uE02C", JOY_BUTTON_BACK: "\uE02D"}
const SONY_L2 := "\uE02A"
const SONY_R2 := "\uE02B"
const PRESS := 0.5                               # a stick this far over is a press for menus...
const LET_GO := 0.35                             # ...until it is back here
const WORDS := "key_words"                       # labels that say keys (show_words)

var pad := true                                  # the last thing touched was a gamepad. It is played with a PS5 pad (user,
var sony := true                                 # 2026-12-31): PlayStation buttons from the start, keys once a key is pressed
var _held := {}                                  # [device, axis] -> -1, 0 or 1


## Menus read presses as events, and a held stick or trigger sends one with every tremble: only the first gets through.
## (Running and climbing ask Input, which this doesn't touch.)
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		var id := [event.device, event.axis]
		var was: int = _held.get(id, 0)
		var far := absf(event.axis_value)
		var now := int(signf(event.axis_value)) if far > (PRESS if was == 0 else LET_GO) else 0
		_held[id] = now
		if now != 0:
			_touched(true, event.device)
		if now == was:
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		_touched(true, event.device)
	elif event is InputEventKey:
		_touched(false)


func _touched(by_pad: bool, device := 0) -> void:
	var make := Input.get_joy_name(device).to_lower() if by_pad else ""
	var is_sony := ["dualsense", "dualshock", "playstation", "sony", "ps5", "ps4", "wireless controller"].any(func(n): return n in make)
	if by_pad == pad and (is_sony == sony or not by_pad):
		return
	pad = by_pad
	sony = is_sony
	for l in get_tree().get_nodes_in_group(WORDS):
		l.text = words(l.get_meta(WORDS))
	touched.emit()


## The key or button for an action, as it is now ("SPACE", "RB", or the picture of a PlayStation button).
func key(action: String) -> String:
	for e in InputMap.action_get_events(action):
		if pad and e is InputEventJoypadButton:
			return SONY.get(e.button_index, BUTTONS.get(e.button_index, "BUTTON %d" % e.button_index)) if sony else BUTTONS.get(e.button_index, "BUTTON %d" % e.button_index)
		if pad and e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			var left: bool = e.axis == JOY_AXIS_TRIGGER_LEFT
			return (SONY_L2 if left else SONY_R2) if sony else ("LT" if left else "RT")
		if not pad and e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode).to_upper().replace("ESCAPE", "ESC")
	return "-"


## The same to stand by itself: "[G]", or the bare picture.
func cap(action: String) -> String:
	return key(action) if pad and sony else "[%s]" % key(action)


## Back, in a menu: CIRCLE, as on any PlayStation game, or the pause key. "{back}" in words(), and "{next_tab}".
func is_back(event: InputEvent) -> bool:
	return event.is_action_pressed("pause") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)


## "{jump} confirm" with the key or button in place of each action.
func words(text: String) -> String:
	text = text.replace("{back}", (SONY if sony else BUTTONS)[JOY_BUTTON_B] if pad else key("pause"))
	text = text.replace("{next_tab}", key("dash" if pad else "tool"))       # L1/R1, as on any PlayStation game; Q/E
	for action in BINDINGS:
		if "{" + action + "}" in text:
			text = text.replace("[{" + action + "}]", cap(action)).replace("{" + action + "}", key(action))
	return text


## A label that says keys: it changes when you pick up the gamepad, or put it down.
func show_words(l: Label, text: String) -> Label:
	l.set_meta(WORDS, text)
	l.add_to_group(WORDS)
	l.text = words(text)
	return l
