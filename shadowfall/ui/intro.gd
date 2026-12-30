class_name Intro
extends Control
## The opening movie: one short animated scene for each opening story card (rules/data/main_quest.json
## "story.opening"), with the card's own words as the caption. The title screen (ui/title.gd) plays it
## on New journey: SPACE/G the next scene, ESC skips them all.
##   var m := Intro.new(); add_child(m); m.finished.connect(...); m.start(Quests.story("opening"))
## A scene is still pictures moved by code: a painted back (ui/intro/<name>.png, or the real painting in
## ui/intro/painted/ when it is there; ui/intro/intro_art.py makes both), the game's own sprites walking
## on it, lights, sparks and mist, and a slow camera. Each scene plays for about 8 s, then holds, alive,
## until the player moves on (a young reader sets the pace). The card's picture word picks the scene.
## Calm on purpose: no fights, nothing jumps at the camera.

signal finished

const DIR := "res://ui/intro/"
const VIEW := Vector2(960, 540)
const BACK := Vector2(1344, 768)        # a back painting; world spots below are in its pixels
const K := 0.85                         # back pixels -> screen pixels at zoom 1
const REST := Vector2(672, 365)         # where the camera rests
const CENTRE := Vector2(480, 196)       # the middle of the picture above the caption band
const FOOT_Y := 372.0                   # where _look() puts the ground on screen: just over the caption
## Spots on the paintings (a new painting that moves one needs its number checked in game).
const HILL := 640.0                     # lands_back: the hilltop the Gate stands on
const LEDGE := 700.0                    # reach_back: the stone ledge
const PATH := 690.0                     # wold_back: the forest path
const CAVE := Vector2(1060, 560)        # wold_back: the cave mouth's floor
const SQUARE := 640.0                   # emberhold_back: the cobbles
const LAMP := Vector2(668, 208)         # emberhold_back: the lantern on the lamp post
const SUN := Vector2(668, 124)          # lands_back
const GATE_FOOT := Vector2(672, HILL)
const GATE_SCALE := 0.8
## On the gate picture (512 px): its foot, the middle of its arch and the arch's radius, the doors' middle.
const GATE_BASE := 445.0
const GATE_ARCH := Vector2(256, 215)
const GATE_RING := 100.0
const GATE_DOOR := Vector2(256, 335)
const BAND := 148.0                     # the caption band's height
const STONES: Array[Color] = [Color("ffd24a"), Color("ff8a4a"), Color("7be07a"), Color("5ad0ff"),
	Color("c8f0ff"), Color("b07cff"), Color("ffffff")]
## The figures: every number that depends on a sprite sheet's drawing is here. `size` is its scale in
## the world; the spots are in the sheet's own pixels from the feet (the JSON origin), sheet facing right.
## Tuned to the painted sheets; the drawn stand-in sheets use the same cells, so they work too.
const FIGURES := {
	"shadow_king": {"size": 1.1, "eye": Vector2(-8, -190), "gem": Vector2(0, -150), "orb": Vector2(-58, -215)},
	"hero_side": {"size": 3.0, "lantern": Vector2(14, -27), "lantern_up": Vector2(-14, -46)},
	"people_warden": {"size": 3.0},
	"monster_gloom_slime": {"size": 5.0},
	"monster_cave_bat": {"size": 4.0},
	"monster_shade": {"size": 3.5},
	"monster_umbral_hound": {"size": 3.0},
}
## What each card's picture word plays, and how much of the music's dark stem it lets in.
const SCENES := {
	"hollow": {"dark": 0.0}, "king": {"dark": 0.5}, "portal": {"dark": 0.7},
	"monsters": {"dark": 0.45}, "light": {"dark": 0.0},
}

static var _glow: GradientTexture2D
static var _add: CanvasItemMaterial

var cards := []                         # [[title, words, picture], ...]
var index := -1                         # the card on screen
var key := ""                           # its scene: a key of SCENES
var cam := REST                         # the world spot at the middle of the screen
var zoom := 1.0
var world: Node2D                       # the painting and all that stands on it
var front: Node2D                       # moves more than the world (mist)
var _scene: Control                     # all of the scene on screen; freeing it stops its tweens
var _fader: ColorRect
var _head: Label
var _words: Label
var _hint: Label


func _ready() -> void:
	name = "Intro"
	theme = UiStyle.theme()
	size = VIEW
	clip_contents = true
	var bg := ColorRect.new()
	bg.color = UiStyle.INK0
	bg.size = VIEW
	add_child(bg)
	var band := TextureRect.new()       # the caption band: the picture shows through its top
	band.name = "Band"
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(UiStyle.INK0, 0.0))
	g.gradient.set_color(1, Color(UiStyle.INK0, 0.94))
	g.gradient.set_offset(1, 0.3)
	g.fill_to = Vector2(0, 1)
	g.width = 4
	g.height = 64
	band.texture = g
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.position = Vector2(0, VIEW.y - BAND - 24)
	band.size = Vector2(VIEW.x, BAND + 24)
	band.z_index = 10
	add_child(band)
	_head = UiStyle.label("", "body", UiStyle.LIGHT0, UiStyle.BODY * 2)
	_head.name = "Head"
	_head.position = Vector2(48, VIEW.y - BAND + 4)
	_head.size.x = VIEW.x - 96
	_words = UiStyle.label("", "body", UiStyle.INK7, UiStyle.BODY * 3 / 2)
	_words.name = "Words"
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.position = Vector2(48, VIEW.y - BAND + 40)
	_words.size = Vector2(VIEW.x - 96, BAND - 44)
	_hint = UiStyle.label("SPACE next   ESC skip", "body", UiStyle.INK6)
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.position = Vector2(0, VIEW.y - BAND + 12)
	_hint.size.x = VIEW.x - 48
	for l: Label in [_head, _words, _hint]:
		l.z_index = 11
		add_child(l)
	_fader = ColorRect.new()
	_fader.color = Color.BLACK
	_fader.size = VIEW
	_fader.z_index = 20
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fader)


func start(story_cards: Array) -> void:
	cards = story_cards
	index = -1
	next()


## SPACE: the next scene, or the end after the last one.
func next() -> void:
	index += 1
	if index >= cards.size():
		_end()
		return
	var card: Array = cards[index]
	key = card[2] if SCENES.has(card[2]) else SCENES.keys()[index % SCENES.size()]
	_head.text = card[0]
	_words.text = card[1]
	if _scene:
		remove_child(_scene)
		_scene.queue_free()
	_scene = Control.new()
	_scene.name = "Scene_" + key
	_scene.size = VIEW
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scene)
	move_child(_scene, 1)               # over the black, under the caption
	world = _plane("World")
	front = _plane("Front")
	cam = REST
	zoom = 1.0
	Audio.intensity = SCENES[key]["dark"]
	call("_scene_" + key)
	_place()
	_fader.color.a = 1.0                # each scene fades up from black
	var t := _scene.create_tween().set_parallel(true)
	t.tween_property(_fader, "color:a", 0.0, 0.6)
	for l: Label in [_head, _words]:
		l.modulate.a = 0.0
		t.tween_property(l, "modulate:a", 1.0, 0.8).set_delay(0.3)
	var blink := _scene.create_tween().set_loops()
	blink.tween_property(_hint, "modulate:a", 0.45, 0.8)
	blink.tween_property(_hint, "modulate:a", 1.0, 0.8)


## ESC: straight to the end.
func skip() -> void:
	index = cards.size()
	_end()


func _end() -> void:
	Audio.intensity = 0.0
	finished.emit()


func _process(_delta: float) -> void:
	if _scene:
		_place()


## The camera: both planes take the zoom; the front plane slides more than the world (depth).
func _place() -> void:
	var s := K * zoom
	for p: Array in [[world, 1.0], [front, 1.5]]:
		var n: Node2D = p[0]
		n.scale = Vector2(s, s)
		n.position = CENTRE - (REST + (cam - REST) * p[1]) * s
	# the painting always fills the view (its bottom may end under the caption band)
	world.position = world.position.clamp(Vector2(VIEW.x, VIEW.y - BAND + 34) - BACK * s, Vector2.ZERO)


## The camera spot that shows world x in the middle with the ground line `ground` just over the caption.
func _look(x: float, ground: float, at_zoom: float) -> Vector2:
	return Vector2(x, ground - (FOOT_Y - CENTRE.y) / (K * at_zoom))


# ---- the five scenes ----

## Before the dark: the sunny lands, the sealed Gate, and its seven Light Stones waking one by one.
func _scene_hollow() -> void:
	_back("lands_back")
	_pulse(_light(world, SUN, Color(1.0, 0.92, 0.6, 0.5), 7.0), 0.5, 0.3, 0.0)
	var gate := _gate()
	cam = Vector2(672, 245)                 # the sun first, then down to the Gate
	_camera(_look(672, HILL, 1.2), 1.2, 5.5)
	var t := _tw()
	for i in 7:
		var st := _stone(gate, i)
		st.scale = Vector2.ZERO
		t.tween_property(st, "scale", Vector2.ONE, 0.5).set_delay(3.2 + i * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ring := _light(world, _on_gate(GATE_DOOR), Color(1.0, 0.86, 0.45, 0.0), 5.0)
	t.tween_callback(Audio.play_sfx.bind("stone")).set_delay(6.0)
	t.tween_property(ring, "modulate:a", 0.4, 0.6).set_delay(6.0)
	t.tween_property(ring, "scale", Vector2(9, 9), 2.4).set_delay(6.0)
	t.tween_property(ring, "modulate:a", 0.1, 1.8).set_delay(6.8)
	_motes(Color(1.0, 0.95, 0.6, 0.8), 26, Vector2(8, -6))


## The Shadow King: the prince of the sunless Reach looks up at one beam of sun, and it is shut away.
func _scene_king() -> void:
	_back("reach_back")
	var beam := _light(world, Vector2(900, LEDGE - 330), Color(1.0, 0.9, 0.55, 0.6), 1.0)   # a soft shaft of sun
	beam.scale = Vector2(2.6, 9.0)
	beam.rotation = 0.22
	var pool := _light(world, Vector2(860, LEDGE - 4), Color(1.0, 0.9, 0.55, 0.5), 1.0)
	pool.scale = Vector2(4.6, 1.3)
	var king := _actor("shadow_king", "float", Vector2(250, LEDGE))
	var eye := _spot(king, "eye", Color(0.75, 0.4, 1.0, 0.0), 0.7)
	var gem := _spot(king, "gem", Color(0.75, 0.4, 1.0, 0.0), 0.9)
	var orb := _spot(king, "orb", Color(0.8, 0.45, 1.0, 0.0), 1.3)
	cam = _look(600, LEDGE, 1.0)
	_camera(_look(700, LEDGE, 1.15), 1.15, 8.5)
	var t := _tw()
	t.tween_property(king, "position:x", 610.0, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(king.play.bind("idle")).set_delay(3.4)
	for l: Sprite2D in [beam, pool]:                                # the sun is shut away
		t.tween_property(l, "modulate:a", 0.0, 2.4).set_delay(4.2)
	t.tween_property(beam, "scale:x", 0.5, 2.4).set_delay(4.2)
	t.tween_callback(Audio.play_sfx.bind("king")).set_delay(6.6)
	t.tween_callback(king.play.bind("cast")).set_delay(6.6)        # he takes up his crown of shadow
	t.tween_property(orb, "modulate:a", 0.7, 0.5).set_delay(6.8)
	t.tween_property(eye, "modulate:a", 0.7, 1.2).set_delay(6.8)
	t.tween_property(gem, "modulate:a", 0.6, 1.2).set_delay(6.8)
	t.tween_callback(_wisps.bind(Vector2(610, LEDGE), Color(0.6, 0.35, 0.95, 0.45))).set_delay(6.4)
	t.tween_property(orb, "modulate:a", 0.0, 0.6).set_delay(9.4)
	t.tween_callback(king.play.bind("idle")).set_delay(9.8)
	_motes(Color(0.55, 0.85, 1.0, 0.6), 18, Vector2(-5, -8))
	_mist(Color(0.5, 0.45, 0.9, 0.16), LEDGE)


## Shadowfall: evening comes early, the seals crack, and the light drifts into the Gate.
func _scene_portal() -> void:
	_back("lands_back")
	var gate := _gate()
	var heart := _on_gate(GATE_DOOR)
	var stones: Array[Node2D] = []
	for i in 7:
		stones.append(_stone(gate, i))
	var seam := _light(world, heart, Color(0.66, 0.36, 1.0, 0.0), 3.0)
	seam.scale = Vector2(1.4, 4.2)
	cam = _look(672, HILL, 1.05)
	zoom = 1.05
	_camera(_look(672, HILL, 1.3), 1.3, 9.0)
	var t := _tw()
	t.tween_property(world, "modulate", Color(0.66, 0.6, 0.9), 7.0).set_delay(0.6)    # dusk, still easy to see
	t.tween_property(seam, "modulate:a", 0.75, 5.0).set_delay(1.0)
	for i in 3:                                                                       # three cracks, three dimmed stones
		var crack := Line2D.new()
		crack.width = 3.0
		crack.default_color = Color(0.8, 0.55, 1.0)
		var at := heart + Vector2([-62, 58, -8][i], [-40, 10, -96][i])
		for j in 5:
			crack.add_point(at + Vector2((j % 2) * 14 - 7 + j * [5, -6, 2][i], j * 16))
		crack.modulate.a = 0.0
		world.add_child(crack)
		var when := 2.0 + i * 1.6
		t.tween_property(crack, "modulate:a", 1.0, 0.25).set_delay(when)
		t.tween_callback(Audio.play_sfx.bind("land", 0.6)).set_delay(when)
		t.tween_property(stones[[1, 5, 3][i]], "modulate:a", 0.3, 0.8).set_delay(when)
	for i in 16:                                                                      # the light he drinks
		var m := _light(world, heart, Color(1.0, 0.92, 0.6, 0.0), 0.5)
		var from := Vector2(120 + (i * 331) % 1100, 60 + (i * 137) % 300)
		var d := 0.8 + i * 0.45
		var loop := _scene.create_tween().set_loops()
		loop.tween_property(m, "position", from, 0.0).set_delay(d if i < 8 else d - 3.0)
		loop.tween_property(m, "modulate:a", 0.9, 0.5)
		loop.tween_property(m, "position", heart, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		loop.tween_property(m, "modulate:a", 0.0, 0.3)
	_pulse(seam, 0.75, 1.1, 7.0)
	_mist(Color(0.55, 0.4, 0.9, 0.14), HILL)


## The Stones are scattered: seven lights fall away over the woods, and the gloom's creatures come looking.
func _scene_monsters() -> void:
	_back("wold_back")
	cam = Vector2(672, 250)                 # the sky first, then down to the path
	_camera(_look(760, PATH, 1.12), 1.12, 5.5)
	var t := _tw()
	for i in 7:
		var st := _light(world, Vector2(672, 150), Color(STONES[i], 0.0), 1.0)
		var core := _light(st, Vector2.ZERO, Color(1, 1, 1, 0.9), 0.3)
		core.material = null
		var trail := _sparks(st, Color(STONES[i], 0.8), 14, 0.7)
		trail.local_coords = false
		var to := Vector2(90 + i * 195, 300 + (i * 97) % 150)
		var when := 0.5 + i * 0.4
		t.tween_property(st, "modulate:a", 1.0, 0.3).set_delay(when)
		t.tween_property(st, "position", to, 1.8).set_delay(when).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(st, "scale", Vector2(2.0, 2.0), 0.25).set_delay(when + 1.8)   # a wink where it lands
		t.tween_property(st, "modulate:a", 0.0, 0.7).set_delay(when + 1.9)
		t.tween_callback(trail.set_emitting.bind(false)).set_delay(when + 1.8)
	t.tween_callback(Audio.play_sfx.bind("stone")).set_delay(0.5)
	# the creatures: a slime hops in, a bat loops over, a shade peeks out, a hound trots up and sniffs
	var slime := _actor("monster_gloom_slime", "move", Vector2(440, PATH))
	slime.modulate.a = 0.0
	t.tween_property(slime, "modulate:a", 1.0, 0.6).set_delay(5.2)
	t.tween_property(slime, "position:x", 640.0, 4.5).set_delay(5.2)
	_hop(slime, 22.0, 0.5)
	var bat := _actor("monster_cave_bat", "move", Vector2(1420, 500))
	bat.flip_h = true
	t.tween_property(bat, "position:x", 720.0, 6.0).set_delay(5.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hop(bat, 34.0, 1.1)
	var shade := _actor("monster_shade", "move", CAVE)
	shade.flip_h = true
	shade.modulate.a = 0.0
	t.tween_property(shade, "modulate:a", 0.9, 1.4).set_delay(6.0)
	var hound := _actor("monster_umbral_hound", "move", Vector2(1460, PATH + 20))
	hound.flip_h = true
	t.tween_property(hound, "position:x", 900.0, 3.6).set_delay(6.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(hound.set_speed_scale.bind(0.35)).set_delay(9.8)
	_motes(Color(0.75, 1.0, 0.6, 0.8), 16, Vector2(4, -4))
	_mist(Color(0.6, 0.8, 0.9, 0.16), PATH)


## Emberhold: the last lit village. The hero walks in to Warden Maera at the lantern and lifts the light.
func _scene_light() -> void:
	_back("emberhold_back")
	world.modulate = Color(0.8, 0.84, 1.0)
	var lamp := _light(world, LAMP, Color(1.0, 0.78, 0.4, 0.55), 5.0)
	_pulse(lamp, 0.55, 0.75, 0.0)
	var maera := _actor("people_warden", "idle_side", Vector2(790, SQUARE))
	maera.flip_h = true
	var hero := _actor("hero_side", "run", Vector2(150, SQUARE))
	var shine := _spot(hero, "lantern", Color(1.0, 0.85, 0.5, 0.35), 1.0)
	var up: Vector2 = FIGURES["hero_side"]["lantern_up"]
	cam = _look(600, SQUARE, 0.9)           # the whole square, lantern to cobbles, from the start
	zoom = 0.9
	_camera(_look(680, SQUARE, 0.94), 0.94, 8.0)
	var t := _tw()
	t.tween_property(hero, "position:x", 560.0, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(hero.play.bind("idle")).set_delay(3.6)
	t.tween_callback(hero.play.bind("lantern_raise")).set_delay(5.0)
	t.tween_callback(Audio.play_sfx.bind("checkpoint")).set_delay(5.3)
	t.tween_property(shine, "position", up, 0.3).set_delay(5.0)
	t.tween_property(shine, "scale", shine.scale * 2.6, 1.6).set_delay(5.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(shine, "modulate:a", 0.5, 1.6).set_delay(5.2)
	t.tween_property(world, "modulate", Color(1.0, 0.97, 0.9), 2.4).set_delay(5.2)   # the square warms up
	t.tween_callback(_embers.bind(Vector2(560, SQUARE - 150))).set_delay(5.2)
	_embers(LAMP + Vector2(0, 20))
	_motes(Color(1.0, 0.75, 0.4, 0.7), 14, Vector2(3, -10))


# ---- the parts ----

## A layer's picture: the real painting when it is on this computer, else the committed stand-in.
static func picture(layer: String) -> Texture2D:
	for path: String in [DIR + "painted/" + layer + ".png", DIR + layer + ".png"]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _plane(plane_name: String) -> Node2D:
	var n := Node2D.new()
	n.name = plane_name
	_scene.add_child(n)
	return n


func _tw() -> Tween:
	return _scene.create_tween().set_parallel(true)


func _back(layer: String) -> void:
	var s := Sprite2D.new()
	s.name = "Back"
	s.texture = picture(layer)
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if s.texture:
		s.scale = BACK / s.texture.get_size()
	world.add_child(s)


func _camera(to: Vector2, to_zoom: float, seconds: float) -> void:
	var t := _tw()
	t.tween_property(self, "cam", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "zoom", to_zoom, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The Shadowgate, its foot on GATE_FOOT.
func _gate() -> Sprite2D:
	var g := Sprite2D.new()
	g.name = "Gate"
	g.texture = picture("gate")
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	g.offset = Vector2(0, 256 - GATE_BASE)
	g.scale = Vector2(GATE_SCALE, GATE_SCALE)
	g.position = GATE_FOOT
	world.add_child(g)
	return g


## A spot on the gate picture, in the world.
func _on_gate(spot: Vector2) -> Vector2:
	return GATE_FOOT + (spot - Vector2(256, GATE_BASE)) * GATE_SCALE


## Light Stone i of 7, on the arch over the gate: a small gem in its own colour with a soft light.
func _stone(_gate_sprite: Sprite2D, i: int) -> Node2D:
	var a := PI + 0.35 + (PI - 0.7) * i / 6.0
	var st := Node2D.new()
	st.position = _on_gate(GATE_ARCH + Vector2(cos(a), sin(a)) * GATE_RING)
	world.add_child(st)
	var l := _light(st, Vector2.ZERO, Color(STONES[i], 0.55), 0.6)
	_pulse(l, 0.55, 0.3, i * 0.3)
	var gem := Polygon2D.new()
	gem.polygon = PackedVector2Array([Vector2(0, -13), Vector2(9, 0), Vector2(0, 13), Vector2(-9, 0)])
	gem.color = STONES[i].lerp(Color.WHITE, 0.35)
	st.add_child(gem)
	return st


## One of the game's sprites standing on the world, feet on `at`, at its FIGURES size.
func _actor(sheet: String, anim: String, at: Vector2) -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.name = sheet
	a.sprite_frames = ArtSheet.frames(sheet)
	a.offset = ArtSheet.offset(sheet)
	a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var size: float = FIGURES[sheet]["size"]
	a.scale = Vector2(size, size)
	a.position = at
	world.add_child(a)
	a.play(anim)
	return a


## A light on one of a figure's FIGURES spots (its eye, its lantern); it moves with the figure.
func _spot(actor: AnimatedSprite2D, spot: String, colour: Color, size: float) -> Sprite2D:
	var l := _light(actor, FIGURES[str(actor.name)][spot], colour, 1.0)
	l.scale = Vector2(size, size) / actor.scale
	return l


## A little up-and-down for ever (a hop, a flutter).
func _hop(n: AnimatedSprite2D, height: float, seconds: float) -> void:
	var t := _scene.create_tween().set_loops()
	t.tween_property(n, "offset:y", n.offset.y - height / n.scale.y, seconds / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "offset:y", n.offset.y, seconds / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## A soft round light that adds to what is behind it. `size` 1 = 128 px across.
func _light(parent: Node, at: Vector2, colour: Color, size: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _glow_texture()
	s.material = _additive()
	s.modulate = colour
	s.position = at
	s.scale = Vector2(size, size)
	parent.add_child(s)
	return s


## Breathes a light between two alphas for ever.
func _pulse(n: CanvasItem, a: float, b: float, delay: float) -> void:
	var t := _scene.create_tween().set_loops()
	t.tween_property(n, "modulate:a", b, 1.3).set_delay(delay).set_trans(Tween.TRANS_SINE)
	t.tween_property(n, "modulate:a", a, 1.3).set_trans(Tween.TRANS_SINE)


func _sparks(parent: Node, colour: Color, amount: int, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _glow_texture()
	p.material = _additive()
	p.amount = amount
	p.lifetime = life
	p.color = colour
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.14
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 16.0
	var ramp := Gradient.new()          # fade in, fade out
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color.WHITE)
	ramp.set_color(2, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	parent.add_child(p)
	return p


## Sparks drifting over the whole screen, in front of everything (pollen, fireflies, sparks).
func _motes(colour: Color, amount: int, drift: Vector2) -> void:
	var p := _sparks(_scene, colour, amount, 6.0)
	p.position = Vector2(VIEW.x / 2, (VIEW.y - BAND) / 2)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(VIEW.x / 2, (VIEW.y - BAND) / 2)
	p.gravity = drift
	p.preprocess = 6.0


## Embers rising from a spot in the world.
func _embers(at: Vector2) -> void:
	var p := _sparks(world, Color(1.0, 0.62, 0.25, 0.9), 22, 2.6)
	p.position = at
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(40, 10)
	p.direction = Vector2.UP
	p.spread = 30.0
	p.initial_velocity_min = 26.0
	p.initial_velocity_max = 60.0
	p.gravity = Vector2(0, -12)


## Slow violet wisps curling up around a spot (the King's shadow).
func _wisps(at: Vector2, colour: Color) -> void:
	var p := _sparks(world, colour, 20, 3.2)
	p.position = at + Vector2(0, -40)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(90, 30)
	p.direction = Vector2.UP
	p.spread = 40.0
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 34.0
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.26


## Two wide bands of mist sliding past on the front plane.
func _mist(colour: Color, ground: float) -> void:
	for i in 2:
		var m := _light(front, Vector2(300 + i * 700, ground - 70 + i * 50), colour, 1.0)
		m.scale = Vector2(11, 1.6)
		var t := _scene.create_tween().set_loops()
		t.tween_property(m, "position:x", m.position.x + 240.0 * (1 - 2 * i), 9.0).set_trans(Tween.TRANS_SINE)
		t.tween_property(m, "position:x", m.position.x, 9.0).set_trans(Tween.TRANS_SINE)


static func _glow_texture() -> GradientTexture2D:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.gradient = Gradient.new()
		_glow.gradient.set_color(0, Color.WHITE)
		_glow.gradient.set_color(1, Color(1, 1, 1, 0))
		_glow.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	return _glow


static func _additive() -> CanvasItemMaterial:
	if _add == null:
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add
