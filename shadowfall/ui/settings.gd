class_name UiSettings
## Player settings the pause screen changes: the 3 volumes, remapped keys, screen shake on/off and the window's size.
## Kept in user://shadowfall_settings.cfg (per machine, not per save file), applied on the title.
## Volumes in steps of 10% (docs/teen/audio/README.md). A bus that doesn't exist yet is skipped.

const PATH := "user://shadowfall_settings.cfg"
const BUSES := ["Master", "Music", "SFX"]
const DEFAULT_VOLUME := {"Master": 1.0, "Music": 0.35, "SFX": 0.8}

## Actions the player may remap, in menu order, with their menu label. Pause stays on ESC/Start.
const REMAPPABLE := {
	"move_left": "Move left", "move_right": "Move right", "move_up": "Move up", "move_down": "Move down",
	"jump": "Jump", "attack": "Attack", "dash": "Dash", "shoot": "Shoot", "interact": "Interact",
	"heal": "Heal", "use": "Use an item", "tool": "Tool", "map": "Map",
}

static var volume := DEFAULT_VOLUME.duplicate()
static var keys := {}     # action -> physical keycode the player chose
static var buttons := {}  # action -> gamepad button the player chose, or TRIGGER + a trigger's axis
const TRIGGER := 100
static var screen_shake := true   # accessibility: false = the camera never shakes (overworld/juice.gd)
static var screen := "large"        # GameScreen.MODES; boot.gd reads it before the title applies the rest
static var path := PATH   # tests point this elsewhere


static func set_volume(bus: String, v: float) -> void:
	volume[bus] = clampf(snappedf(v, 0.1), 0.0, 1.0)
	_apply_bus(bus)


static func _apply_bus(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(volume[bus]))
		AudioServer.set_bus_mute(i, volume[bus] <= 0.0)


## Puts `keycode` on `action` in place of its keyboard keys (gamepad stays). The key is taken
## off any other action that had it, so one key never does two things.
static func remap_key(action: String, keycode: Key) -> void:
	for other in REMAPPABLE:
		if other != action:
			for e in InputMap.action_get_events(other):
				if e is InputEventKey and e.physical_keycode == keycode:
					InputMap.action_erase_event(other, e)
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			InputMap.action_erase_event(action, e)
	var k := InputEventKey.new()
	k.physical_keycode = keycode
	InputMap.action_add_event(action, k)
	keys[action] = keycode


## Puts `button` (or TRIGGER + a trigger's axis) on `action` in place of its gamepad buttons (keys and sticks stay).
## The action that had it takes the old one, so nothing is ever left without a button.
static func remap_button(action: String, button: int) -> void:
	var old := button_of(action)
	for other in REMAPPABLE:
		if other != action and _has_button(other, button):
			_set_button(other, old)
	_set_button(action, button)


## The first button (or TRIGGER + axis) that does it; -1: none.
static func button_of(action: String) -> int:
	for e in InputMap.action_get_events(action):
		if _button(e) >= 0:
			return _button(e)
	return -1


static func _button(e: InputEvent) -> int:
	if e is InputEventJoypadButton:
		return e.button_index
	return TRIGGER + e.axis if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] else -1


static func _has_button(action: String, button: int) -> bool:
	return InputMap.action_get_events(action).any(func(e): return _button(e) == button)


static func _set_button(action: String, button: int) -> void:
	for e in InputMap.action_get_events(action):
		if _button(e) >= 0:
			InputMap.action_erase_event(action, e)
	if button < 0:
		return
	var b: InputEvent
	if button >= TRIGGER:
		b = InputEventJoypadMotion.new()
		b.axis = button - TRIGGER
		b.axis_value = 1.0
	else:
		b = InputEventJoypadButton.new()
		b.button_index = button
	InputMap.action_add_event(action, b)
	buttons[action] = button


## The key shown in menus for an action ("R", "Space", "Left"), or the button when you hold a gamepad ("SQUARE").
static func key_name(action: String) -> String:
	if Controls.pad:
		return Controls.key(action)
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode)
	return "-"


static func reset_controls() -> void:
	keys.clear()
	buttons.clear()
	Controls.setup()


static func reset() -> void:
	volume = DEFAULT_VOLUME.duplicate()
	screen_shake = true
	keys.clear()
	buttons.clear()
	Controls.setup()
	for b in BUSES:
		_apply_bus(b)


## Window, large window or full screen: at once, and kept.
static func set_screen(mode: String) -> void:
	screen = mode
	save()
	GameScreen.apply(mode)


static func step_screen(dir: int) -> void:
	set_screen(GameScreen.MODES[posmod(GameScreen.MODES.find(screen) + dir, GameScreen.MODES.size())])


## The saved window size ("large" on a first run), without applying anything.
static func load_screen() -> void:
	var c := ConfigFile.new()
	c.load(path)
	var mode := str(c.get_value("screen", "mode", "large"))
	screen = mode if mode in GameScreen.MODES else "large"


static func save() -> bool:
	var c := ConfigFile.new()
	for b in BUSES:
		c.set_value("volume", b, volume[b])
	for a in keys:
		c.set_value("keys", a, int(keys[a]))
	for a in buttons:
		c.set_value("buttons", a, int(buttons[a]))
	c.set_value("access", "screen_shake", screen_shake)
	c.set_value("screen", "mode", screen)
	return c.save(path) == OK


## Reads the file and applies it: bus volumes and remapped keys. No file: defaults.
static func load_and_apply() -> void:
	reset()
	load_screen()
	var c := ConfigFile.new()
	if c.load(path) != OK:
		return
	for b in BUSES:
		set_volume(b, float(c.get_value("volume", b, DEFAULT_VOLUME[b])))
	screen_shake = bool(c.get_value("access", "screen_shake", true))
	if c.has_section("keys"):
		for a in c.get_section_keys("keys"):
			if REMAPPABLE.has(a):
				remap_key(a, int(c.get_value("keys", a)) as Key)
	if c.has_section("buttons"):
		for a in c.get_section_keys("buttons"):
			if REMAPPABLE.has(a):
				_set_button(a, int(c.get_value("buttons", a)))
