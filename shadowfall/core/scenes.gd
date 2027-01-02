extends Node
## Switches between the game's screens (autoload `Scenes`), and opens the pause screen.
##   Scenes.goto("cave", {"file": "caves/01_the_easy_moss_cave.txt"})
## The screen reads its arguments from Scenes.args in _ready(). Owned by core (B0).

signal switched(name: String)

## Each screen's scene. A worker owns the scene in its own folder; add a new screen here (ask B0).
const SCENES := {
	"boot": "res://core/boot.tscn",
	"title": "res://ui/title.tscn",
	"overworld": "res://overworld/overworld.tscn",
	"cave": "res://caves/cave.tscn",
	"boss": "res://boss/boss.tscn",
}
const CAVE_V3 := "res://caves/cave_v3.tscn"
const PAUSE_SCENE := "res://ui/pause.tscn"
const PAUSABLE := ["overworld", "cave", "boss"]

var current := ""
var args := {}
var screen: Node                       # the screen now showing
## Tests set a host node: screens then go inside it instead of replacing the whole scene.
var host: Node
var _pause: Node
var _resumed := -9                               # the physics frame a screen was closed in


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func goto(scene_name: String, scene_args := {}) -> void:
	assert(SCENES.has(scene_name), "no such screen: " + scene_name)
	resume()
	current = scene_name
	args = CaveV3.swap(scene_args) if scene_name == "cave" else scene_args
	var path: String = CAVE_V3 if scene_name == "cave" and CaveV3.wants(args) else SCENES[scene_name]
	if host:
		for c in host.get_children():
			host.remove_child(c)       # gone this frame, not the next
			c.queue_free()
		screen = load(path).instantiate()
		host.add_child(screen)
	else:
		get_tree().change_scene_to_file(path)
		screen = null
	Game.gloom_running = scene_name in PAUSABLE
	switched.emit(scene_name)


func is_paused() -> bool:
	return _pause != null


## The pause screen, or another that the game waits for (ui/cave_map.gd).
func pause(with: Node = null) -> void:
	if _pause or current not in PAUSABLE:
		return
	_pause = with if with else load(PAUSE_SCENE).instantiate()
	_pause.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	add_child(_pause)
	get_tree().paused = true


func resume() -> void:
	if _pause:
		_resumed = Engine.get_physics_frames()
		_pause.queue_free()
		_pause = null
	get_tree().paused = false


## The button that closed a screen is not pressed in the game as well.
func just_resumed() -> bool:
	return Engine.get_physics_frames() <= _resumed + 1


## F11 / ALT+ENTER: full screen and back, anywhere (before a key put on ENTER can act).
func _input(event: InputEvent) -> void:
	if GameScreen.can_change() and GameScreen.is_full_key(event):
		GameScreen.toggle_full()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):            # M: sound off / on, anywhere
		Audio.toggle_mute()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		if _pause:
			resume()
		else:
			pause()
		get_viewport().set_input_as_handled()
