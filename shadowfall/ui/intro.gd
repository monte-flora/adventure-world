class_name Intro
extends Control
## The opening movie: five short shots, one line of words each (rules/data/main_quest.json
## "story.opening": ["", line, shot]). A prince who basked in the sun is cast out, falls into the dark, and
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
const SHADE := "mem_shade"              # a story still's whisperer: smoke on nothing...
const SHADE_MOUTH := Vector2(428, 284)  # ...its mouth, in its own pixels...
const SHADE_GOES := 2.2                 # ...how long it takes to thin out to nothing, s...
const SHADE_GONE := 0.7                 # ...how long there is nothing at all...
const SHADE_COMES := 3.2                # ...and how long it takes to gather at the next ear
const TUNE := "cave"                    # the quiet, sad tune (slow strings, a lone cello)
## The shots, by the card's shot word: how long each plays by itself, and how much of the music's dark stem it lets in.
const SHOTS := {
	"sun": {"seconds": 7.0, "dark": 0.0},
	"cast": {"seconds": 7.0, "dark": 0.15},
	"fall": {"seconds": 9.5, "dark": 0.3},
	"iron": {"seconds": 10.5, "dark": 0.7},
	"coming": {"seconds": 12.0, "dark": 0.3},
}
## Spots on the paintings: every number that depends on a picture is here (a new painting that moves
## one needs its number checked in game: ui/intro/shots.gd).
const SPOTS := {
	"sun": Vector2(1125, 145),          # prince_sun: the sun
	"prince_back": Vector2(450, 360),   # cast_out: the prince
	"gate": Vector2(1008, 315),         # cast_out: the middle of the lit gate
	"gate_size": Vector2(390, 600),     # cast_out: how wide and tall the light is
	"gem": Vector2(647, 354),           # kneel_2: the gem on his chest
	"eyes": Vector2(679, 165),          # kneel_3: the King's eyes
	"king_gem": Vector2(681, 267),      # kneel_3: the King's gem
	"fire": Vector2(1140, 512),         # lands: where the last fire, Emberhold, burns
	"lantern": Vector2(567, 225),       # hero_lantern: the lantern on the shoulder
	# lands: its villages and farms, west to east (each has a light)
	"lights": [Vector2(245, 502), Vector2(492, 500), Vector2(552, 404), Vector2(590, 492), Vector2(638, 498),
		Vector2(750, 614), Vector2(925, 554), Vector2(1000, 519), Vector2(1058, 515), Vector2(1140, 512),
		Vector2(1215, 478)],
}
const GOLD := Color(1.0, 0.86, 0.5)
const VIOLET := Color(0.7, 0.4, 1.0)
const COLOUR := {"third_morning": 1.0, "mem_eight": 0.4}      # the story pictures that keep more of their colour: all of it, and enough to tell the kings apart
const WINDOWS := "castle_windows"
const ASH := Color(0.62, 0.6, 0.58, 0.5)

## Charcoal: grey with a little brown, but what is gold or violet keeps its colour. `key_black` cuts a
## picture's black background out (the falling prince).
const GRIT := "
shader_type canvas_item;
uniform float colour = 0.1;
uniform float gold = 0.75;
uniform float violet = 0.9;
uniform float key_black = 0.0;
uniform float reach = 9.0;               // how far from the flame at `heart` the light still falls, in picture widths
uniform vec2 heart = vec2(0.5, 0.54);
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
	c.rgb *= 1.0 - smoothstep(reach * 0.75, reach, length((UV - heart) * vec2(1.0, 0.57)));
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

## His shadow: a dark that comes over the land from the west. Its edge is torn, and long points like the
## spikes of a crown reach ahead of it, longer near us than far off. `front` 0..1 is how far it has come.
const SHADOW := "
shader_type canvas_item;
uniform float front = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float near = smoothstep(0.3, 1.0, UV.y);
	float row = pow(UV.y, 1.5) * 7.0;
	float point = pow(1.0 - abs(fract(row) - 0.5) * 2.0, 1.6) * mix(0.05, 0.42, near) * (0.6 + 0.4 * hash(vec2(floor(row), 3.0)));
	float torn = noise(UV * vec2(9.0, 14.0) - vec2(TIME * 0.5, 0.0)) * 0.09 + noise(UV * vec2(28.0, 40.0)) * 0.03;
	float inside = front * 1.55 - 0.42 + point + torn - UV.x;
	COLOR = vec4(0.012, 0.006, 0.025, smoothstep(0.0, 0.07, inside) * mix(0.8, 0.95, smoothstep(0.0, 0.5, inside)));
}"

## The whisperer is smoke with something of a man in it: nearly still where it bends over, and the further from there the more it
## streams, tears and comes back. A pale breath of it hangs in the air behind.
const WISP := "
shader_type canvas_item;
uniform vec2 head = vec2(0.5, 0.29);
uniform float here = 0.0;                        // 0 it isn't, 1 it is; between, it comes and goes in shreds
varying vec4 tint;
void vertex() { tint = COLOR; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float smoke(vec2 p) { return noise(p) * 0.6 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 3.0) * 0.12; }
void fragment() {
	vec2 flow = vec2(TIME * 0.55, TIME * -0.3);      // it streams back from him, and sinks
	float far = smoothstep(0.14, 0.6, length((UV - head) * vec2(0.9, 1.1)));
	vec2 warp = vec2(smoke(UV * 5.0 + flow), smoke(UV * 5.0 + flow + 31.0)) - 0.5;
	vec2 at = UV + warp * mix(0.025, 0.13, far);
	vec4 c = texture(TEXTURE, at);
	float torn = smoke(UV * vec2(7.0, 9.0) + flow * 1.6);
	c.a *= mix(0.97, 0.3 + 0.7 * smoothstep(0.25, 0.6, torn), far);
	float veil = 0.0;                                // the same shape again, blown back and nearly gone
	for (int i = 1; i < 8; i++) {
		float f = float(i);
		veil += texture(TEXTURE, UV + warp * 0.2 + vec2(0.028, 0.02) * f).a * (1.0 - f / 8.0);
	}
	veil = veil / 3.5 * smoothstep(0.2, 0.75, torn) * 0.6;
	float shred = smoothstep(0.0, 0.5, here * 1.5 - smoke(UV * 6.0 + flow * 0.5));
	c.a *= shred;
	veil *= sin(here * 3.14159) * 0.8 + here * 0.6;
	vec3 pale = vec3(0.42, 0.48, 0.57);
	float a = c.a + veil * (1.0 - c.a);
	vec3 rgb = (c.rgb * c.a + pale * veil * (1.0 - c.a)) / max(a, 0.001);
	COLOR = vec4(rgb, a) * tint;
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
var _shade_here := 0.0                  # how much of the whisperer there is, 0..1
var _shade_way: Tween


func _ready() -> void:
	name = "Intro"
	theme = UiStyle.theme()
	size = VIEW
	clip_contents = true
	var bg := ColorRect.new()
	bg.name = "Black"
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
	edge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	edge.z_index = 9
	add_child(edge)
	var foot := TextureRect.new()       # a dark band under the words, so they read over any picture
	var fg := GradientTexture2D.new()
	fg.gradient = Gradient.new()
	fg.gradient.set_color(0, Color(0, 0, 0, 0))
	fg.gradient.set_color(1, Color(0, 0, 0, 0.85))
	fg.fill_to = Vector2(0, 1)
	fg.width = 4
	fg.height = 64
	foot.texture = fg
	foot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foot.position = Vector2(0, VIEW.y - 170)
	foot.size = Vector2(VIEW.x, 170)
	foot.z_index = 9
	foot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(foot)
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
	_words.position = Vector2(60, VIEW.y - 88)
	_words.size = Vector2(VIEW.x - 120, 48)
	_words.add_theme_constant_override("outline_size", 8)
	_words.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint = Controls.show_words(UiStyle.label("", "small", UiStyle.INK5, UiStyle.SMALL * 2), "{jump} next   {pause} skip")
	_hint.name = "Hint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.position = Vector2(0, VIEW.y - 32)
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
	_new_scene("Shot_" + key)
	Audio.intensity = SHOTS[key]["dark"]
	call("_shot_" + key)
	_place()
	_fader.color.a = 1.0                # each shot fades up from black
	_words.modulate.a = 0.0
	var t := _tw()
	t.tween_property(_fader, "color:a", 0.0, 1.0)
	t.tween_property(_words, "modulate:a", 1.0, 1.0).set_delay(1.2)


## An empty shot in place of the last one.
func _new_scene(scene_name: String) -> void:
	if _scene:
		remove_child(_scene)
		_scene.queue_free()
	_scene = Control.new()
	_scene.name = scene_name
	_scene.size = VIEW
	_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR     # soft lights (the game itself is NEAREST)
	add_child(_scene)
	move_child(_scene, 1)               # over the black, under the grain and the words
	world = Node2D.new()
	world.name = "World"
	_scene.add_child(world)
	cam = MID
	zoom = 1.0
	shake = 0.0
	clock = 0.0


## A story card's picture (ui/story_card.gd): one still with a slow push-in, or black when it isn't there.
## `panned`: it starts at the picture's top instead, and pan() moves it down. `reach`: how far its flame
## still lights it (the GRIT shader). The castle's windows are drawn, not painted.
func still(pic: String, panned := false, reach := 9.0) -> void:
	set_process(false)                  # a card waits for the player: no shot clock
	_fader.hide()
	_new_scene("Still")
	if picture(pic) != null:
		var s := _pic(pic)
		s.material.set_shader_parameter("colour", COLOUR.get(pic, 0.1))
		s.material.set_shader_parameter("reach", reach)
	elif pic == WINDOWS:
		_castle_windows()
	_push(1.0)
	_scene.modulate.a = 0.0
	var t := _tw()
	t.tween_property(_scene, "modulate:a", 1.0, 1.2)
	if panned:
		pan(0.0)
	else:
		t.tween_method(_push, 1.0, 1.03, 25.0)


## Over a still: a man's shape in black smoke (the WISP shader) with its mouth at `to` [x, y, size] (the picture's
## pixels). It never crosses the room: it thins out to nothing where it was and gathers again there. [] and it is gone.
## Returns the seconds until it is there.
func shade(to: Array) -> float:
	var s: Sprite2D = world.get_node_or_null("Shade")
	if s == null:
		if to.is_empty() or picture(SHADE) == null:
			return 0.0
		s = Sprite2D.new()
		s.name = "Shade"
		s.texture = picture(SHADE)
		s.centered = false
		s.offset = -SHADE_MOUTH
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = WISP
		s.material = m
		world.add_child(s)
		var still_now: Sprite2D = world.get_child(0)
		if picture(still_now.name + "_front"):           # whoever sits before it
			_pic(still_now.name + "_front").material = still_now.material
	if _shade_way:
		_shade_way.kill()
	_shade_way = create_tween()
	var wait := 0.0
	if _shade_here > 0.0:
		wait = SHADE_GOES * _shade_here + SHADE_GONE
		_shade_way.tween_method(_shade_is.bind(s), _shade_here, 0.0, SHADE_GOES * _shade_here)
		_shade_way.tween_interval(SHADE_GONE)
	if to.is_empty():
		return 0.0
	var at := Vector2(to[0], to[1])
	_shade_way.tween_callback(func() -> void:
		s.position = at
		s.scale = Vector2.ONE * float(to[2]))
	_shade_way.tween_method(_shade_is.bind(s), 0.0, 1.0, SHADE_COMES)
	return wait + SHADE_COMES * 0.7


func _shade_is(here: float, s: Sprite2D) -> void:
	_shade_here = here
	if is_instance_valid(s):
		(s.material as ShaderMaterial).set_shader_parameter("here", here)


## The castle from below, at night: black towers on a violet haze, and a light in every window.
func _castle_windows() -> void:
	_light(world, Vector2(MID.x, 380), Color(0.3, 0.12, 0.55, 0.5), 9.0)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for t: Array in [[400, 340, 70], [870, 300, 80], [500, 230, 110], [760, 180, 100], [612, 150, 140], [330, 440, 640]]:   # left, top, width
		var tower := Polygon2D.new()
		tower.color = Color("040306")
		var spire: float = minf(t[2], 120.0) if t[2] < 300 else 0.0
		tower.polygon = PackedVector2Array([Vector2(t[0], 620), Vector2(t[0], t[1]), Vector2(t[0] + t[2] / 2.0, t[1] - spire),
			Vector2(t[0] + t[2], t[1]), Vector2(t[0] + t[2], 620)])
		world.add_child(tower)
		for at_y in range(int(t[1]) + 14, 580 if spire == 0.0 else 430, 46):
			for at_x in range(int(t[0]) + 16, int(t[0] + t[2]) - 14, 38):
				if dice.randf() < 0.3:
					continue
				var w := ColorRect.new()
				w.color = Color("8a4fd0").darkened(dice.randf() * 0.5)
				w.position = Vector2(at_x + dice.randf_range(-5, 5), at_y + dice.randf_range(-9, 9))
				w.size = Vector2(4, dice.randi_range(9, 16))
				world.add_child(w)
				_light(world, w.position + w.size / 2, Color(0.45, 0.2, 0.8, 0.3), 0.4)


## Down a tall picture: 0 its top, 1 its foot.
func pan(share: float) -> void:
	zoom = 1.4
	var half := VIEW.y / (2.0 * K * zoom)
	cam.y = lerpf(half, BACK.y - half, share)
	_place()


func _push(to: float) -> void:
	zoom = to
	_place()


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

## Once, a prince basked in the glow of the sun: his face in the light, at the edge of a bright city; then
## he looks up and reaches for it. The one warm shot.
func _shot_sun() -> void:
	_pic("prince_sun")
	var reach := _pic("prince_reach")       # he opens his eyes and reaches for it, as if it were his
	reach.modulate.a = 0.0
	for p: Sprite2D in [world.get_child(0), reach]:
		(p.material as ShaderMaterial).set_shader_parameter("colour", 0.3)
	_tw().tween_property(reach, "modulate:a", 1.0, 1.8).set_delay(3.0)
	world.modulate = Color(1.0, 0.94, 0.8)
	var glow := _light(world, SPOTS["sun"], Color(GOLD, 0.6), 4.5)
	glow.material = null                     # laid over, not added: the pale sky would bleach it white
	_pulse(glow, 0.6, 0.4)
	var disc := _light(world, SPOTS["sun"], Color(1.0, 0.98, 0.88, 0.95), 2.4)     # the sun itself
	disc.material = null
	for l: Sprite2D in [glow, disc]:
		l.z_index = 10                       # over the dark corners, which would put the sun out
	_camera(Vector2(700, 340), 1.1, 7.0)     # close, but his face, his hand and the sun all stay in view
	_dust(Color(GOLD, 0.6), 22, Vector2(6, -5))


## They cast him out: the guards in the gate, spears lowered at him, the light behind them closing, his hand held out.
func _shot_cast() -> void:
	_pic("cast_out")
	var gate: Vector2 = SPOTS["gate"]
	var wide: Vector2 = SPOTS["gate_size"]
	var light := _light(world, gate, Color(GOLD, 0.4), 1.0)
	light.material = null
	light.scale = wide / 128.0 * 1.6
	cam = SPOTS["prince_back"]
	zoom = 1.12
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
	man.position = MID + Vector2(0, -60)
	man.scale *= 1.0
	man.rotation = 0.1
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
	var t := _tw()
	t.tween_property(sun, "scale", Vector2(0.1, 0.1), 7.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(sun, "position:y", MID.y - 330, 7.2)
	# he turns head down and gets very small, fast at first and then ever slower: far below, and still falling
	t.tween_property(man, "rotation", -0.55, 7.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for n: Node2D in [man, cloak]:
		t.tween_property(n, "scale", n.scale * 0.11, 7.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(n, "position:y", MID.y + 90, 7.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(streaks, "speed_scale", 0.35, 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(man, "modulate", Color(0.5, 0.5, 0.55), 5.5).set_delay(2.0)   # the light leaves him
	# the landing: dark, one low thud, stone dust in a last faint light
	t.tween_property(man, "modulate:a", 0.0, 0.25).set_delay(7.5)
	t.tween_property(sun, "modulate:a", 0.0, 0.25).set_delay(7.5)
	t.tween_callback(streaks.set_emitting.bind(false)).set_delay(7.3)
	t.tween_callback(cloak.set_emitting.bind(false)).set_delay(4.6)
	t.tween_callback(Audio.play_sfx.bind("land", 0.5)).set_delay(7.7)
	t.tween_callback(set.bind("shake", 9.0)).set_delay(7.7)
	t.tween_callback(_dust_burst).set_delay(7.7)


## In the dark, a voice turned his heart to iron: the same man on his knees; years pass;
## the armour closes over him; an arm out of the dark, whose is never seen, holds out a crown, and he reaches for it: the gem turns
## violet, the eyes light. It ends on the Shadow King as he looks in the game.
func _shot_iron() -> void:
	_pic("kneel_1")
	var half := _pic("kneel_2")
	var king := _pic("kneel_3")
	half.modulate.a = 0.0
	king.modulate.a = 0.0
	var gem := _light(world, SPOTS["gem"], Color(VIOLET, 0.0), 1.4)
	var king_gem := _light(world, SPOTS["king_gem"], Color(VIOLET, 0.0), 1.1)
	var eyes := _light(world, SPOTS["eyes"], Color(VIOLET, 0.0), 0.32)
	eyes.scale.x *= 1.8
	_camera(lerp(MID, SPOTS["eyes"] as Vector2, 0.6), 1.25, 10.0)
	var t := _tw()
	for step: Array in [[half, 2.4], [king, 6.0]]:                 # years pass: it dims, and he has changed
		t.tween_property(world, "modulate", Color(0.45, 0.45, 0.5), 0.9).set_delay(step[1])
		t.tween_property(step[0], "modulate:a", 1.0, 1.8).set_delay(step[1] + 0.3)
		t.tween_property(world, "modulate", Color.WHITE, 1.2).set_delay(step[1] + 1.2)
	t.tween_property(gem, "modulate:a", 0.5, 1.5).set_delay(3.4)
	t.tween_property(gem, "modulate:a", 0.0, 1.0).set_delay(6.2)
	t.tween_property(king_gem, "modulate:a", 0.45, 1.2).set_delay(7.6)
	t.tween_callback(Audio.play_sfx.bind("king")).set_delay(8.4)
	t.tween_property(eyes, "modulate:a", 0.7, 0.5).set_delay(8.4)   # the eyes light
	t.tween_property(eyes, "modulate:a", 0.4, 1.4).set_delay(9.0)
	_dust(ASH, 30, Vector2(-3, 14))


## Now, he seeks to strip the light from the world: his shadow rolls over the lands and their lights go out, one after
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
		t.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(1.4 + at.x / BACK.x * 3.9)   # as the shadow reaches it
	var last := _light(world, fire, Color(GOLD, 0.85), 0.6)
	_pulse(last, 0.85, 0.6)
	var shadow := ColorRect.new()                                   # his shadow, coming from the west
	shadow.name = "Shadow"
	shadow.size = BACK
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = SHADOW
	shadow.material = sm
	world.add_child(shadow)
	world.move_child(shadow, 1)                                     # over the land, under its lights
	t.tween_method(func(f: float) -> void: sm.set_shader_parameter("front", f), 0.0, 1.0, 5.4).set_delay(0.6)
	zoom = 1.06
	_camera(lerp(MID, fire, 0.5), 1.2, 6.6)
	# the hero, far off on a hill, lifts the lantern
	var hero := _pic("hero_lantern")
	hero.hide()
	var lamp := _light(world, SPOTS["lantern"], Color(GOLD, 0.0), 1.2)
	t.tween_property(_fader, "color:a", 1.0, 0.3).set_delay(6.5)     # a short blink of black between the two
	t.tween_callback(_cut_to_hero.bind(hero)).set_delay(6.8)
	t.tween_property(_fader, "color:a", 0.0, 0.8).set_delay(6.85)
	t.tween_callback(Audio.play_sfx.bind("checkpoint")).set_delay(7.4)
	t.tween_property(lamp, "modulate:a", 0.6, 1.0).set_delay(7.4)
	t.tween_property(lamp, "scale", Vector2(4.2, 4.2), 2.4).set_delay(7.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_words, "modulate:a", 0.0, 0.6).set_delay(6.0)
	var logo := TextureRect.new()                                   # then the title
	logo.name = "Logo"
	logo.texture = load(LOGO)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.size = logo.texture.get_size()
	logo.scale = Vector2(2, 2)
	logo.position = Vector2(VIEW.x - logo.size.x * 2 - 40, 300)          # in the dark beside the hero
	logo.z_index = 12                                               # over the dark corners and the grain
	logo.modulate.a = 0.0
	_scene.add_child(logo)
	t.tween_property(logo, "modulate:a", 1.0, 1.2).set_delay(8.4)
	_dust(ASH, 24, Vector2(10, 6))


func _cut_to_hero(hero: Sprite2D) -> void:
	hero.show()
	cam = MID + Vector2(0, 30)
	zoom = 1.04
	_camera(lerp(MID, SPOTS["lantern"] as Vector2, 0.35), 1.14, 5.0)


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


## The landing: far down a faint light lies on bare stone, and dust jumps from it, hangs and settles.
func _dust_burst() -> void:
	var at := Vector2(VIEW.x / 2, VIEW.y - 175)
	var pool := _light(_scene, at + Vector2(0, 6), Color(0.62, 0.6, 0.56, 0.0), 1.0)
	pool.scale = Vector2(5.0, 0.8)
	var beam := _light(_scene, at + Vector2(0, -110), Color(0.5, 0.5, 0.52, 0.0), 1.0)
	beam.scale = Vector2(1.6, 3.4)
	var t := _tw()
	t.tween_property(pool, "modulate:a", 0.4, 0.4)
	t.tween_property(beam, "modulate:a", 0.13, 0.8)
	#          how many, smallest, biggest, slowest, fastest, spread, fall, colour
	for d: Array in [[420, 0.03, 0.12, 15.0, 170.0, 86.0, 14.0, Color(0.5, 0.48, 0.45, 0.22)],     # dust
			[60, 0.4, 1.1, 10.0, 110.0, 88.0, 0.0, Color(0.5, 0.48, 0.45, 0.1)],                     # haze
			[22, 0.02, 0.04, 90.0, 230.0, 50.0, 330.0, Color(0.6, 0.58, 0.55, 0.8)]]:             # chips of stone
		var p := _sparks(_scene, d[7], d[0], 2.6)
		p.material = null                   # dust, not sparks
		p.position = at
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(60, 3)
		p.direction = Vector2.UP
		p.scale_amount_min = d[1]
		p.scale_amount_max = d[2]
		p.initial_velocity_min = d[3]
		p.initial_velocity_max = d[4]
		p.spread = d[5]
		p.gravity = Vector2(0, d[6])
		p.damping_min = 40.0 if d[6] < 100.0 else 0.0
		p.damping_max = 80.0 if d[6] < 100.0 else 0.0
		p.color_ramp.set_offset(1, 0.04)    # there at once
		p.one_shot = true
		p.explosiveness = 0.95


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
