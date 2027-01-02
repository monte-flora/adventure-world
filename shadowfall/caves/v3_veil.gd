class_name V3Veil
extends Node2D
## No peeking: a room he has not been in is plain dark rock, and opens in a third of a second when he steps in. An area's header:
##   room: The Warp, 34-47, 24-63              its columns and rows; rooms may overlap (a landing he jumps for is in both)
##   room: The Well, 10-20, 5-60, seen         meant to be seen from afar: never veiled
## Rock goes with the room it is nearest to, so nothing gives away the shape of what is behind. Round a room he is in, two
## squares show: the walls, and the start of each way on. Lamps, glows and foes in the dark are hidden too, and the foes wait.
## One picture, a pixel a square, drawn once over everything but the words: it costs the same however big the cave.
## The rooms he has been in: Game.flags["seen:" + file] = {"0": true, ...}.

const T := 32.0
const LIFT := 18                                 # frames
const PEEK := 2                                  # squares
const AROUND := 24                               # squares of dark round the drawing
const SHADER := "shader_type canvas_item;
uniform sampler2D veil : filter_linear, repeat_disable;
uniform vec2 squares;
uniform vec3 rock : source_color;
varying vec2 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { at = VERTEX / 32.0; }
void fragment() { float n = 0.65 * noise(at * 0.7) + 0.35 * noise(at * 2.3);
	COLOR = vec4(rock * (0.55 + 0.6 * n), smoothstep(0.08, 0.92, texture(veil, at / squares).r)); }"

var cave                                         # CaveV3
var rooms: Array = []                            # {name, box, seen, squares: what is clear when he has been in it}
var been := {}                                   # room -> true
var size := Vector2i.ZERO
var _dark := PackedByteArray()                   # a square's veil now, 0..255
var _going := {}                                 # squares that are clearing -> true
var _last := Vector2i(-99, -99)
var _image: Image
var _texture: ImageTexture


## The veil of a cave whose file names its rooms, else null.
static func make(c) -> V3Veil:
	var lines: PackedStringArray = c.level.all("room")
	if lines.is_empty():
		return null
	var v := V3Veil.new()
	v.cave = c
	v._read(lines)
	return v


static func rooms_of(lf: LevelFile) -> Array:
	var out := []
	for line in lf.all("room"):
		var p := line.split(",")
		if p.size() < 3:
			continue
		var x := p[1].split_floats("-")
		var y := p[2].split_floats("-")
		out.append({"name": p[0].strip_edges(), "box": Rect2i(int(x[0]), int(y[0]), int(x[1] - x[0]) + 1, int(y[1] - y[0]) + 1),
			"seen": p.size() > 3 and p[3].strip_edges() == "seen"})
	return out


func _read(_lines: PackedStringArray) -> void:
	size = Vector2i(cave.level.width, cave.level.height)
	rooms = rooms_of(cave.level)
	_dark.resize(size.x * size.y)
	_dark.fill(255)
	var of := {}                                     # square -> true once some room has it
	var edge: Array = []                             # [square, room]: to spread over the rock that is nobody's
	for i in rooms.size():
		var r: Dictionary = rooms[i]
		var mine := {}
		var open: Array[Vector2i] = []
		for y in range(maxi(0, r.box.position.y), mini(size.y, r.box.end.y)):
			for x in range(maxi(0, r.box.position.x), mini(size.x, r.box.end.x)):
				var c := Vector2i(x, y)
				if not _rock(c):
					open.append(c)
					mine[c] = true
		var step: Array[Vector2i] = open
		for n in PEEK:                                # the start of each way on
			var next: Array[Vector2i] = []
			for c in step:
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if not mine.has(c + d) and not _rock(c + d):
						mine[c + d] = true
						next.append(c + d)
			step = next
		for c in open:                                # and the walls
			for y in range(-PEEK, PEEK + 1):
				for x in range(-PEEK, PEEK + 1):
					var q := c + Vector2i(x, y)
					if not mine.has(q) and _inside(q) and _rock(q):
						mine[q] = true
		r["squares"] = mine
		for c in mine:
			if not of.has(c):
				of[c] = true
				edge.append([c, i])
	var at := 0
	while at < edge.size():
		var c: Vector2i = edge[at][0]
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not of.has(c + d) and _inside(c + d):
				of[c + d] = true
				rooms[edge[at][1]].squares[c + d] = true
				edge.append([c + d, edge[at][1]])
		at += 1
	_image = Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, _dark)
	_texture = ImageTexture.create_from_image(_image)
	var s := Shader.new()
	s.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("veil", _texture)
	m.set_shader_parameter("squares", Vector2(size))
	m.set_shader_parameter("rock", Color(V3Look.KITS.get(cave.level.setting("kit"), V3Look.KITS["earth"])[0]))
	material = m
	var known: Dictionary = Game.flags.get("seen:" + cave.file, {})
	for i in rooms.size():
		if rooms[i].seen or known.has(str(i)):
			_enter(i, true)


func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y


## Bare rock, whatever is shut or broken now.
func _rock(c: Vector2i) -> bool:
	return cave.level.at(c.x, c.y) == "#"


func _draw() -> void:
	draw_rect(Rect2(Vector2(-AROUND, -AROUND) * T, Vector2(size + Vector2i.ONE * AROUND * 2) * T), Color.WHITE)


## Is this square still hidden?
func hides(c: Vector2i) -> bool:
	return _inside(c) and _dark[c.y * size.x + c.x] > 127


## Once a physics frame: the rooms he is in. `at_once`: he has only just come into the cave.
func step(at_once := false) -> void:
	var c: Vector2i = cave.cell_of(cave.hero.position)
	if c != _last:
		_last = c
		for i in rooms.size():
			if rooms[i].box.has_point(c):
				_note(i)
				if not been.has(i):
					_enter(i, at_once)
	if _going.is_empty():
		return
	for q: Vector2i in _going.keys():
		var n := q.y * size.x + q.x
		_dark[n] = maxi(0, _dark[n] - ceili(255.0 / LIFT))
		if _dark[n] == 0:
			_going.erase(q)
	_show()


## He has stood in it: it is on his map (ui/cave_map.gd).
func _note(i: int) -> void:
	if cave.file != "":
		var known: Dictionary = Game.flags.get("seen:" + cave.file, {})
		known[str(i)] = true
		Game.flags["seen:" + cave.file] = known


func _enter(i: int, at_once: bool) -> void:
	been[i] = true
	for q: Vector2i in rooms[i].squares:
		if _dark[q.y * size.x + q.x] == 0:
			continue
		if at_once:
			_dark[q.y * size.x + q.x] = 0
		else:
			_going[q] = true
	if at_once:
		_show()


func _show() -> void:
	_image.set_data(size.x, size.y, false, Image.FORMAT_R8, _dark)
	_texture.update(_image)
