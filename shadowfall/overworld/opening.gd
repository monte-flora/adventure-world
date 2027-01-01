class_name Opening
extends Node
## The first minute of a new game, on the map itself: Wren sings at the well, the lamp over Maera gutters and goes
## out in the middle of the song, and nobody is surprised. Then the walk is the player's, and Maera's "!" shows.
## Nothing is explained here: her talk (people.json) does that, and most of it only if you ask.
##   Game.flags["opening"]   set by New journey (ui/title.gd), gone once this has played: older saves never see it
##   Game.flags["lamp_out"]  that lamp stays dark (RealmProps.build) until the story has an ending
## JUMP / INTERACT / ATTACK goes straight to the lamp going out.

signal _tick

const SONG := ["Seven stones for seven thrones,", "one door left in darkness..."]
const AFTER := "...That's three this week."
const QUIET := 1.6                            # s before she sings
const LINE := 2.6                             # s a line of the song stays
const GUTTER := 1.5                           # s the flame struggles
const SILENCE := 1.4                          # s after it, before anyone speaks
const SPOKEN := 2.4
const OVER := 50.0                            # px over her feet: where her words hang

var ow: Node
var wren: Person
var words: Label
var skip := false
var over := false
var _clock := 0.0


static func due() -> bool:
	return Game.flags.has("opening") and Story.on_map


func _init(overworld: Node) -> void:
	ow = overworld


func _ready() -> void:
	wren = ow.people.filter(func(p): return p.id == "wren").front()
	var layer := CanvasLayer.new()
	layer.layer = GloomLight.HUD_LAYER
	add_child(layer)
	words = UiStyle.label("", "body", UiStyle.LIGHT1)
	words.add_theme_color_override("font_outline_color", UiStyle.INK0)
	words.add_theme_constant_override("outline_size", 6)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.size.x = 400
	layer.add_child(words)
	_play()


func _process(dt: float) -> void:
	_clock -= dt
	words.position = wren.get_global_transform_with_canvas().origin - Vector2(words.size.x / 2.0, OVER)
	_tick.emit()


func _unhandled_input(event: InputEvent) -> void:
	for a in ["jump", "interact", "attack"]:
		if event.is_action_pressed(a) and not over:
			skip = true
			get_viewport().set_input_as_handled()


func _play() -> void:
	ow.talking = true
	ow._freeze(true)
	ow._show_people()
	var lamp := RealmProps.dying_lamp(ow.prop_sprites)
	await _wait(QUIET)
	words.text = SONG[0]
	await _wait(LINE)
	words.text = SONG[1]
	await _wait(LINE - GUTTER)
	var light := lamp.get_node("light") as LanternLight
	_clock = GUTTER
	while _clock > 0.0 and not skip:
		light.visible = fmod(_clock * _clock * 4.0, 1.0) > 0.35       # longer and longer gaps, then none
		await _tick
	RealmProps.put_out(lamp)
	Audio.play_sfx("dash", 0.5)
	Game.flags["lamp_out"] = true
	Game.flags.erase("opening")
	words.text = ""
	await _wait(SILENCE)
	words.add_theme_color_override("font_color", UiStyle.INK7)
	words.text = AFTER
	over = true                               # from here the player may walk; her words hang a little longer
	ow.talking = false
	ow._freeze(false)
	ow._show_people()
	ow.show_banner(ow.world.land_name("emberhold"), ow.world.lands["emberhold"].says)
	skip = false
	await _wait(SPOKEN)
	queue_free()


func _wait(seconds: float) -> void:
	_clock = seconds
	while _clock > 0.0 and not skip:
		await _tick
