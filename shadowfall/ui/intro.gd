class_name Intro
extends Control
## The opening movie: five short shots, one line of words each (rules/data/main_quest.json
## "story.opening": ["", line, shot]). A prince who loved the sun is cast out, falls into the dark, and
## becomes the Shadow King; then his shadow comes for the lands. Where he came from and why is left for
## the game to tell. The title screen (ui/title.gd) plays it on New journey: SPACE/G the next shot, ESC
## skips them all; left alone, each shot moves on by itself after its SHOTS seconds.
##   var m := Intro.new(); add_child(m); m.finished.connect(...); m.start(Quests.story("opening"))
## A shot is still pictures moved by code: a slow camera, lights, ash, fades. The pictures are
## ui/intro/<name>.png (plain stand-ins), or the real paintings in ui/intro/painted/ when they are on
## this computer (ui/intro/intro_art.py makes both). The look is charcoal: a shader takes the colour
## out of every picture but gold (the sun, the lantern) and violet (the King), and grain lies over it all.
## A sombre short film for teens and adults: restraint over gore, silence over explanation.

signal finished

const DIR := "res://ui/intro/"
const LOGO := "res://ui/fonts/shadowfall_logo.png"
const VIEW := Vector2(960, 540)
const BACK := Vector2(1344, 768)        # a picture; the spots below are in its pixels
const MID := BACK / 2
const K := 0.75                         # picture pixels -> screen pixels at zoom 1 (the picture just fills the view)
const TUNE := "cave"                    # the quiet, sad tune (slow strings, a lone cello)
## The shots, by the card's shot word: how long each plays by itself, and how much of the music's dark stem it lets in.
const SHOTS := {
	"sun": {"seconds": 7.0, "dark": 0.0},
	"cast": {"seconds": 7.0, "dark": 0.15},
	"fall": {"seconds": 9.5, "dark": 0.3},
	"iron": {"seconds": 10.5, "dark": 0.7},
	"coming": {"seconds": 11.0, "dark": 0.3},
}
## Spots on the paintings: every number that depends on a picture is here (a new painting that moves
## one needs its number checked in game: ui/intro/shots.gd).
const SPOTS := {
	"sun": Vector2(1125, 145),          # prince_sun: the sun
	"face": Vector2(430, 140),          # prince_sun: his face
	"prince_back": Vector2(450, 390),   # cast_out: the prince
	"gate": Vector2(1035, 330),         # cast_out: the middle of the lit gate
	"gate_size": Vector2(390, 600),     # cast_out: how wide and tall the light is
	"gem": Vector2(672, 384),           # kneel_2: the gem on his chest
	"crown": Vector2(672, 90),          # kneel_2: the crown held over him
	"eyes": Vector2(681, 186),          # kneel_3: the King's eyes
	"king_gem": Vector2(681, 267),      # kneel_3: the King's gem
	"fire": Vector2(1050, 486),         # lands: where the last fire, Emberhold, burns
	"lantern": Vector2(567, 225),       # hero_lantern: the lantern on the shoulder
	# lands: its villages and farms, west to east (each has a light)
	"lights": [Vector2(150, 520), Vector2(296, 480), Vector2(420, 560), Vector2(560, 470), Vector2(640, 610),
		Vector2(736, 580), Vector2(840, 450), Vector2(930, 540), Vector2(1016, 486), Vector2(1086, 480),
		Vector2(1180, 560), Vector2(1260, 470)],
}
const GOLD := Color(1.0, 0.86, 0.5)
const VIOLET := Color(0.7, 0.4, 1.0)
const ASH := Color(0.62, 0.6, 0.58, 0.5)

## Charcoal: grey with a little brown, but what is gold or violet keeps its colour. `key_black` cuts a
## picture's black background out (the falling prince).
const GRIT := "
shader_type canvas_item;
uniform float colour = 0.1;
uniform float gold = 0.75;
uniform float violet = 0.9;
uniform float key_black = 0.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float is_gold = smoothstep(0.12, 0.4, c.r - c.b) * smoothstep(-0.05, 0.1, c.g - c.b);
	float is_violet = smoothstep(0.06, 0.25, min(c.r, c.b) - c.g);
	float keep = max(colour, max(is_gold * gold, is_violet * violet));
	c.rgb = mix(g * vec3(1.0, 0.96, 0.9), c.rgb, keep);
	c.a *= mix(1.0, smoothstep(0.03, 0.16, g), key_black);
	COLOR = c * tint;
}"
const GRAIN := "
shader_type canvas_item;
uniform float amount = 0.1;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = floor(FRAGCOORD.xy / 2.0) + floor(TIME * 12.0) * 7.13;
	COLOR = vec4(vec3(hash(p) * 0.6), amount);
}"

static var _glow: GradientTexture2D
static var _add: CanvasItemMaterial
static var _grit: Shader

var cards := []                         # [["", line, shot], ...]
var index := -1                         # the card on screen
var key := ""                           # its shot: a key of SHOTS
var cam := MID                          # the picture spot at the middle of the screen
var zoom := 1.0
var shake := 0.0                        # a small camera shake, fading (the landing)
var clock := 0.0                        # seconds this shot has played
var world: Node2D                       # the pictures and all that lies on them
var _scene: Control                     # all of the shot on screen; freeing it stops its tweens
var _fader: ColorRect
var _words: Label
var _hint: Label


func _ready() -> void:
	name = "Intro"
	theme = UiStyle.theme()
	size = VIEW
	clip_contents = true
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = VIEW
	add_child(bg)
	var edge := TextureRect.new()       # dark corners, and a darker foot for the words
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0, 0, 0, 0))
	g.gradient.set_color(1, Color(0, 0, 0, 0.85))
	g.gradient.set_offset(0, 0.45)
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.42)
	g.fill_to = Vector2(1.08, 0.42)
	g.width = 96
	g.height = 54
	edge.texture = g
	edge.stretch_mode = TextureRect.STRETCH_SCALE
	edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	edge.size = VIEW
	edge.z_index = 9
	add_child(edge)
	var grain := ColorRect.new()
	grain.name = "Grain"
	grain.size = VIEW
	grain.z_index = 10
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = Shader.new()
	gm.shader.code = GRAIN
	grain.material = gm
	add_child(grain)
	_words = UiStyle.label("", "body", UiStyle.INK7, UiStyle.BODY * 2)   # one line, big, centred low
	_words.name = "Words"
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.position = Vector2(60, VIEW.y - 104)
	_words.size = Vector2(VIEW.x - 120, 72)
	_words.add_theme_constant_override("outline_size", 8)
	_words.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint = UiStyle.label("SPACE next   ESC skip", "small", UiStyle.INK4)
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.position = Vector2(0, VIEW.y - 20)
	_hint.size.x = VIEW.x - 16
	for l: Label in [_words, _hint]:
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
	Audio.play_music(TUNE)
	next()


## SPACE (or the shot's time is up): the next shot, or the end after the last one.
func next() -> void:
	index += 1
	if index >= cards.size():
		_end()
		return
	var card: Array = cards[index]
	key = card[2] if SHOTS.has(card[2]) else SHOTS.keys()[index % SHOTS.size()]
	_words.text = card[1]
	if _scene:
		remove_child(_scene)
		_scene.queue_free()
	_scene = Control.new()
	_scene.name = "Shot_" + key
	_scene.size = VIEW
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scene)
	move_child(_scene, 1)               # over the black, under the grain and the words
	world = Node2D.new()
	world.name = "World"
	_scene.add_child(world)
	cam = MID
	zoom = 1.0
	shake = 0.0
	clock = 0.0
	Audio.intensity = SHOTS[key]["dark"]
	call("_shot_" + key)
	_place()
	_fader.color.a = 1.0                # each shot fades up from black
	_words.modulate.a = 0.0
	var t := _tw()
	t.tween_property(_fader, "color:a", 0.0, 1.0)
	t.tween_property(_words, "modulate:a", 1.0, 1.0).set_delay(1.2)


## ESC: straight to the end.
func skip() -> void:
	index = cards.size()
	_end()


func _end() -> void:
	Audio.intensity = 0.0
	finished.emit()


func _process(delta: float) -> void:
	if _scene == null or index >= cards.size():
		return
	clock += delta
	shake = move_toward(shake, 0.0, delta * 14.0)
	_place()
	if clock >= SHOTS[key]["seconds"]:
		next()


## The camera: the world takes the zoom and always fills the view.
func _place() -> void:
	var s := K * zoom
	var jolt := Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	world.scale = Vector2(s, s)
	world.position = (VIEW / 2 - cam * s).clamp(VIEW - BACK * s, Vector2.ZERO) + jolt


# ---- the five shots ----

## Once, there was a prince who loved the sun: his face in the light, at the edge of a bright city; then
## his hand closing on it. The one warm shot.
func _shot_sun() -> void:
	_pic("prince_sun")
	var reach := _pic("prince_reach")       # he opens his eyes and reaches for it, as if it were his
	reach.modulate.a = 0.0
	for p: Sprite2D in [world.get_child(0), reach]:
		(p.material as ShaderMaterial).set_shader_parameter("colour", 0.3)
	_tw().tween_property(reach, "modulate:a", 1.0, 1.8).set_delay(3.0)
	_pulse(_light(world, SPOTS["sun"], Color(GOLD, 0.5), 7.0), 0.5, 0.32)
	_camera(lerp(MID, SPOTS["face"] as Vector2, 0.5), 1.22, 7.0)
	_dust(Color(GOLD, 0.6), 22, Vector2(6, -5))


## They cast him out: the wall of guards in the gate, the light behind them closing, his hand held out.
func _shot_cast() -> void:
	_pic("cast_out")
	var gate: Vector2 = SPOTS["gate"]
	var wide: Vector2 = SPOTS["gate_size"]
	var light := _light(world, gate, Color(GOLD, 0.45), 1.0)
	light.scale = wide / 128.0 * 1.6
	cam = lerp(MID, SPOTS["prince_back"] as Vector2, 0.6)
	zoom = 1.18
	_camera(lerp(MID, gate, 0.5), 1.1, 6.5)
	var t := _tw()
	t.tween_property(light, "scale:x", 0.0, 3.2).set_delay(2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)   # the gate shuts
	t.tween_property(world, "modulate", Color(0.5, 0.5, 0.52), 3.2).set_delay(2.6)
	t.tween_callback(Audio.play_sfx.bind("door_locked")).set_delay(5.6)
	_dust(ASH, 18, Vector2(-8, 4))


## He fell: down through endless dark, the sun shrinking to a dot, his cloak tearing away into sparks. Then the landing.
func _shot_fall() -> void:
	var sun := _light(world, MID + Vector2(0, -250), Color(GOLD, 0.9), 2.6)
	var core := _light(sun, Vector2.ZERO, Color(1, 1, 1, 0.9), 0.35)
	core.material = null
	var man := _pic("prince_fall")
	(man.material as ShaderMaterial).set_shader_parameter("key_black", 1.0)
	man.centered = true
	man.position = MID + Vector2(0, -40)
	man.scale *= 0.95
	man.rotation = -0.12
	var streaks := _sparks(world, Color(0.7, 0.7, 0.72, 0.35), 40, 1.1)      # the dark rushing up past him
	streaks.position = MID + Vector2(0, 460)
	streaks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	streaks.emission_rect_extents = Vector2(700, 10)
	streaks.direction = Vector2.UP
	streaks.spread = 2.0
	streaks.initial_velocity_min = 700.0
	streaks.initial_velocity_max = 1100.0
	streaks.scale_amount_min = 0.03
	streaks.scale_amount_max = 0.06
	streaks.preprocess = 1.0
	var cloak := _sparks(world, Color(1.0, 0.93, 0.75, 0.9), 34, 1.8)        # his bright cloak, torn away
	cloak.position = MID
	cloak.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cloak.emission_rect_extents = Vector2(170, 150)
	cloak.direction = Vector2.UP
	cloak.spread = 25.0
	cloak.initial_velocity_min = 120.0
	cloak.initial_velocity_max = 260.0
	_camera(MID + Vector2(0, 30), 1.12, 7.5)
	var t := _tw()
	t.tween_property(sun, "scale", Vector2(0.12, 0.12), 7.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(sun, "position:y", MID.y - 330, 7.2)
	t.tween_property(man, "rotation", 0.2, 7.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(man, "scale", man.scale * 0.72, 7.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(man, "position:y", MID.y + 30, 7.5).set_trans(Tween.TRANS_SINE)
	t.tween_property(man, "modulate", Color(0.55, 0.55, 0.6), 6.0).set_delay(1.5)   # the light leaves him
	# the landing: dark, one low thud, dust
	t.tween_property(man, "modulate:a", 0.0, 0.25).set_delay(7.5)
	t.tween_property(sun, "modulate:a", 0.0, 0.25).set_delay(7.5)
	t.tween_callback(streaks.set_emitting.bind(false)).set_delay(7.3)
	t.tween_callback(cloak.set_emitting.bind(false)).set_delay(7.3)
	t.tween_callback(Audio.play_sfx.bind("land", 0.5)).set_delay(7.7)
	t.tween_callback(set.bind("shake", 9.0)).set_delay(7.7)
	t.tween_callback(_dust_burst).set_delay(7.7)


## In the dark, his heart turned to iron: the same man on his knees; years pass; the armour closes over
## him; something behind him, never clearly seen, holds out the crown, and he takes it: the gem turns
## violet, the eyes light. It ends on the Shadow King as he looks in the game.
func _shot_iron() -> void:
	_pic("kneel_1")
	var half := _pic("kneel_2")
	var king := _pic("kneel_3")
	half.modulate.a = 0.0
	king.modulate.a = 0.0
	var giver := Sprite2D.new()             # what holds out the crown: only a taller dark behind him
	giver.texture = _glow_texture()
	giver.modulate = Color(0.0, 0.0, 0.02, 0.0)
	giver.position = SPOTS["crown"] + Vector2(70, 150)
	giver.scale = Vector2(3.4, 8.0)
	world.add_child(giver)
	world.move_child(giver, 1)              # behind the later pictures, over the first
	var gem := _light(world, SPOTS["gem"], Color(VIOLET, 0.0), 1.4)
	var king_gem := _light(world, SPOTS["king_gem"], Color(VIOLET, 0.0), 1.6)
	var eyes := _light(world, SPOTS["eyes"], Color(VIOLET, 0.0), 1.5)
	eyes.scale.x *= 1.8
	_camera(lerp(MID, SPOTS["eyes"] as Vector2, 0.6), 1.25, 10.0)
	var t := _tw()
	for step: Array in [[half, 2.4], [king, 6.0]]:                 # years pass: it dims, and he has changed
		t.tween_property(world, "modulate", Color(0.45, 0.45, 0.5), 0.9).set_delay(step[1])
		t.tween_property(step[0], "modulate:a", 1.0, 1.8).set_delay(step[1] + 0.3)
		t.tween_property(world, "modulate", Color.WHITE, 1.2).set_delay(step[1] + 1.2)
	t.tween_property(giver, "modulate:a", 0.8, 2.0).set_delay(1.0)
	t.tween_property(gem, "modulate:a", 0.5, 1.5).set_delay(3.4)
	t.tween_property(gem, "modulate:a", 0.0, 1.0).set_delay(6.2)
	t.tween_property(king_gem, "modulate:a", 0.45, 1.2).set_delay(7.6)
	t.tween_callback(Audio.play_sfx.bind("king")).set_delay(8.4)
	t.tween_property(eyes, "modulate:a", 0.7, 0.5).set_delay(8.4)   # the eyes light
	t.tween_property(eyes, "modulate:a", 0.4, 1.4).set_delay(9.0)
	_dust(ASH, 30, Vector2(-3, 14))


## Now he is coming for the sun: his shadow rolls over the lands and their lights go out, one after
## another, until one small fire is left: Emberhold. The hero heaves the heavy lantern onto a shoulder,
## the only light left. Then the title.
func _shot_coming() -> void:
	_pic("lands")
	var fire: Vector2 = SPOTS["fire"]
	var t := _tw()
	for at: Vector2 in SPOTS["lights"]:                             # the lands' lights
		if at.distance_to(fire) < 50:
			continue
		var l := _light(world, at, Color(GOLD, 0.75), 0.36)
		t.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.9 + at.x / BACK.x * 4.6)   # as the shadow reaches it
	var last := _light(world, fire, Color(GOLD, 0.85), 0.6)
	_pulse(last, 0.85, 0.6)
	var shadow := Sprite2D.new()                                    # his shadow: a soft dark edge rolling east
	var sg := GradientTexture2D.new()
	sg.gradient = Gradient.new()
	sg.gradient.set_color(0, Color(0.02, 0.01, 0.04, 0.82))
	sg.gradient.set_color(1, Color(0.02, 0.01, 0.04, 0.0))
	sg.gradient.set_offset(0, 0.75)
	sg.width = 256
	sg.height = 4
	shadow.texture = sg
	shadow.centered = false
	shadow.scale = Vector2(BACK.x * 1.35 / 256.0, BACK.y / 4.0)
	shadow.position = Vector2(-BACK.x * 1.35, 0)
	world.add_child(shadow)
	world.move_child(shadow, 1)                                     # over the land, under its lights
	t.tween_property(shadow, "position:x", 0.0, 6.0).set_delay(0.6)
	_camera(lerp(MID, fire, 0.7), 1.3, 6.4)
	# the hero, far off on a hill, lifts the lantern
	var hero := _pic("hero_lantern")
	hero.modulate.a = 0.0
	var lamp := _light(world, SPOTS["lantern"], Color(GOLD, 0.0), 1.2)
	t.tween_property(hero, "modulate:a", 1.0, 1.4).set_delay(6.2)
	t.tween_property(last, "modulate:a", 0.0, 0.8).set_delay(6.2)
	t.tween_callback(_cut_to_hero).set_delay(6.2)
	t.tween_callback(Audio.play_sfx.bind("checkpoint")).set_delay(7.4)
	t.tween_property(lamp, "modulate:a", 0.6, 1.0).set_delay(7.4)
	t.tween_property(lamp, "scale", Vector2(4.2, 4.2), 2.4).set_delay(7.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_words, "modulate:a", 0.0, 0.8).set_delay(7.6)
	var logo := TextureRect.new()                                   # then the title
	logo.name = "Logo"
	logo.texture = load(LOGO)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.size = logo.texture.get_size()
	logo.scale = Vector2(2, 2)
	logo.position = Vector2((VIEW.x - logo.size.x * 2) / 2, VIEW.y - 150)
	logo.modulate.a = 0.0
	_scene.add_child(logo)
	t.tween_property(logo, "modulate:a", 1.0, 1.2).set_delay(8.6)
	_dust(ASH, 24, Vector2(10, 6))


func _cut_to_hero() -> void:
	cam = MID + Vector2(0, 30)
	zoom = 1.04
	_camera(lerp(MID, SPOTS["lantern"] as Vector2, 0.35), 1.14, 4.6)


# ---- the parts ----

## A picture: the real painting when it is on this computer, else the committed stand-in.
static func picture(pic: String) -> Texture2D:
	for path: String in [DIR + "painted/" + pic + ".png", DIR + pic + ".png"]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _tw() -> Tween:
	return _scene.create_tween().set_parallel(true)


## A picture filling the world, in charcoal (the GRIT shader).
func _pic(pic: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = pic
	s.texture = picture(pic)
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if s.texture:
		s.scale = BACK / s.texture.get_size()
	if _grit == null:
		_grit = Shader.new()
		_grit.code = GRIT
	var m := ShaderMaterial.new()
	m.shader = _grit
	s.material = m
	world.add_child(s)
	return s


func _camera(to: Vector2, to_zoom: float, seconds: float) -> void:
	var t := _tw()
	t.tween_property(self, "cam", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "zoom", to_zoom, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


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
func _pulse(n: CanvasItem, a: float, b: float) -> void:
	var t := _scene.create_tween().set_loops()
	t.tween_property(n, "modulate:a", b, 1.6).set_trans(Tween.TRANS_SINE)
	t.tween_property(n, "modulate:a", a, 1.6).set_trans(Tween.TRANS_SINE)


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


## Ash or dust drifting over the whole screen, in front of the picture.
func _dust(colour: Color, amount: int, drift: Vector2) -> void:
	var p := _sparks(_scene, colour, amount, 7.0)
	p.position = VIEW / 2
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = VIEW / 2
	p.gravity = drift
	p.preprocess = 7.0


## The landing: a low cloud of dust spreading along the bottom of the dark.
func _dust_burst() -> void:
	var p := _sparks(_scene, Color(0.6, 0.58, 0.56, 0.5), 46, 2.4)
	p.position = Vector2(VIEW.x / 2, VIEW.y - 150)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(120, 8)
	p.direction = Vector2.UP
	p.spread = 80.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 150.0
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.6
	p.one_shot = true
	p.explosiveness = 0.9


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
