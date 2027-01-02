class_name CaveMap
extends CanvasLayer
## The lantern's memory: the map of the cave he is in. CREATE, the touchpad or TAB opens it (CaveV3); the game waits.
## A dark sheet on which only the rooms he has been in glow (`room:` lines, Game.flags["seen:" + file]), in their own shape.
## A way on he has not taken fades out after a few squares. A system's areas lie where their `map: x, y` lines put them; a
## door he has been through is a thread of light to its other side. First the area he is in, large; again: all of it; again:
## back to the game. CIRCLE: back at any time.

const SHEET := Rect2(0, 52, 960, 440)            # where the cave is drawn: the title over it, the buttons under it
const BIGGEST := 7.0                             # pixels a square
const AROUND := 7                                # squares of dark round an area's picture
const WAY_ON := 4                                # squares of a way on that still show
const WARM := Color("a98a66")
const DARK := Color("0a0809")
const STONE := Color("8f8a86")
const SHADER := "shader_type canvas_item;
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec2 squares;
uniform vec3 warm : source_color;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() { vec2 at = UV * squares;
	vec2 shake = vec2(noise(at * 0.8), noise(at * 0.8 + 40.0)) - 0.5;
	vec3 here = texture(seen, (at + shake) / squares).rgb;
	float glow = 0.0;
	for (int i = 0; i < 12; i++) { float a = float(i) * 0.5236; glow += texture(seen, (at + vec2(cos(a), sin(a)) * (1.2 + float(i % 3))) / squares).r / 12.0; }
	float chalk = 0.72 + 0.28 * noise(vec2(at.x + at.y, at.y - at.x) * vec2(0.7, 3.5)) - 0.18 * noise(at * 0.35);
	float body = smoothstep(0.3, 0.6, here.r);
	float light = max(body * chalk * (0.72 + 0.28 * here.b), here.g * 0.55 * chalk) + glow * 0.2 * (1.0 - body);
	vec3 tone = warm * (0.45 + 0.65 * light);
	COLOR = vec4(mix(tone, tone * light, body), mix(clamp(light, 0.0, 1.0), 1.0, body)); }"

var cave: CaveV3
var areas: Array = []                            # {file, lf, at, cells: squares he knows, ends: square -> how faint, box, doors}
var here: Dictionary                             # the one he is in
var whole := false
var scale_now := 1.0
var clock := 0.0
var _mid := Vector2.ZERO                         # the square in the middle of the sheet
var _have := 0                                   # lodes he carries
var _sheet := Control.new()
var _under := Node2D.new()
var _over := Node2D.new()
var _hint: Label
var _glow := GradientTexture2D.new()


## Is there anything to show? (A cave without `room:` lines has no map.)
static func can_open(c: CaveV3) -> bool:
	return c.file != "" and not c.leaving and not c.level.all("room").is_empty()


func _init(c: CaveV3) -> void:
	cave = c
	layer = GloomLight.HUD_LAYER + 20
	var system: String = cave.doors.system
	_have = V3Doors.lodes(system)
	for lf: LevelFile in V3Doors.areas(system) if system != "" else [cave.level]:
		var a := _read(cave.file if system == "" else lf.path, lf)
		if not a.is_empty():
			areas.append(a)
			if a.file == cave.file:
				here = a
	for a in areas:                                  # its name goes over it where another lies close under it
		a["up"] = areas.any(func(b): return b != a and Rect2i(b.at + b.box.position, b.box.size).intersects(Rect2i(a.at + Vector2i(a.box.get_center().x - 24, a.box.end.y), Vector2i(48, 14))))
	_glow.width = 128
	_glow.height = 128
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var back := ColorRect.new()
	back.color = DARK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_sheet.position = SHEET.position
	_sheet.size = SHEET.size
	_sheet.clip_contents = true
	add_child(_sheet)
	_sheet.add_child(_under)
	for a in areas:
		_sheet.add_child(_blot(a))
	var edge := TextureRect.new()                    # what goes on past the sheet sinks into the dark
	edge.texture = GradientTexture2D.new()
	edge.texture.fill_to = Vector2(0, 1)
	edge.texture.height = 1760                      # (no steps to be seen on a large screen)
	edge.texture.gradient = Gradient.new()
	edge.texture.gradient.colors = PackedColorArray([DARK, Color(DARK, 0), Color(DARK, 0), DARK])
	edge.texture.gradient.offsets = PackedFloat32Array([0.0, 0.1, 0.84, 1.0])
	edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	edge.size = SHEET.size
	_sheet.add_child(edge)
	_sheet.add_child(_over)
	_under.draw.connect(_draw_threads)
	_over.draw.connect(_draw_marks)
	var title := _words("The " + system.capitalize() if system != "" else cave.level.setting("name"), 24)
	title.position = Vector2(0, 14)
	title.size.x = UiStyle.VIEW.x
	add_child(title)
	_hint = _words("", 18)
	_hint.position = Vector2(0, 502)
	_hint.size.x = UiStyle.VIEW.x
	add_child(_hint)
	show_whole(false)


func _words(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiStyle.plain())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("b8ad98"))
	l.add_theme_color_override("font_outline_color", DARK)
	l.add_theme_constant_override("outline_size", 6)
	return l


# ---------------------------------------------------------------- what he knows

## An area as far as he has seen it, or {}.
func _read(file: String, lf: LevelFile) -> Dictionary:
	var known: Dictionary = Game.flags.get("seen:" + file, {})
	var rooms := V3Veil.rooms_of(lf)
	var cells := {}
	for i in rooms.size():
		if known.has(str(i)):
			cells.merge(_room(lf, rooms, rooms[i].box))
	if cells.is_empty():
		return {}
	var ends := {}
	var step: Array = cells.keys()
	var box := Rect2i(step[0], Vector2i.ONE)
	for c: Vector2i in step:
		box = box.merge(Rect2i(c, Vector2i.ONE))
	for n in WAY_ON:
		var next := []
		for c: Vector2i in step:
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if _open(lf, c + d) and not cells.has(c + d) and not ends.has(c + d):
					ends[c + d] = 1.0 - float(n) / WAY_ON
					next.append(c + d)
		step = next
	var doors := {}
	var all := lf.doors()
	for n: String in all:
		var d: Dictionary = all[n]
		for c: Vector2i in d.cells:
			for side in [-1, 1]:
				if cells.has(c + Vector2i(side, 0)):
					d["side"] = side
					doors[n] = d
	var p := lf.setting("map", "0, 0").split_floats(",")
	return {"file": file, "lf": lf, "at": Vector2i(int(p[0]), int(p[1])), "cells": cells, "ends": ends, "box": box, "doors": doors}


## A room's squares, without the slivers of its neighbours that are inside its box.
func _room(lf: LevelFile, rooms: Array, box: Rect2i) -> Dictionary:
	var pieces := []
	var done := {}
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			if done.has(Vector2i(x, y)) or not _open(lf, Vector2i(x, y)):
				continue
			var piece: Array[Vector2i] = [Vector2i(x, y)]
			done[piece[0]] = true
			for c in piece:                              # (it grows as it goes)
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if box.has_point(c + d) and not done.has(c + d) and _open(lf, c + d):
						done[c + d] = true
						piece.append(c + d)
			pieces.append(piece)
	var most: int = pieces.reduce(func(n, p): return maxi(n, p.size()), 0)
	var out := {}
	for p in pieces:
		if p.size() * 5 >= most or p.any(func(c): return rooms.all(func(r): return r.box == box or not r.box.has_point(c))):
			for c in p:
				out[c] = true
	return out


## Air, or what can be broken or moved: all but rock and doors.
func _open(lf: LevelFile, c: Vector2i) -> bool:
	return lf.at(c.x, c.y) not in "#123456789"


## A door he knows: "passed", "open", "lodes" (it waits for them) or "roots".
func door(a: Dictionary, n: String) -> String:
	var d: Dictionary = a.doors[n]
	if Game.flags.get("area:" + a.file, {}).has("door " + n):
		return "passed"
	if d.cut != "" and not Game.flags.get(V3Doors.cut_flag(a.file, d), false):
		return "roots"
	return "open" if _have >= d.lodes else "lodes"


func lamps(a: Dictionary) -> Array:
	return a.lf.find("N").filter(func(c): return a.cells.has(c) and (cave.niches.get(c, false) if a == here
			else Game.flags.get("area:" + a.file, {}).has("lamp %d,%d" % [c.x, c.y])))


## Where he stands, in squares of the whole map.
func where() -> Vector2:
	return Vector2(here.get("at", Vector2i.ZERO)) + cave.hero.position / 32.0


# ---------------------------------------------------------------- the sheet

func show_whole(on: bool) -> void:
	whole = on
	var box := Rect2()
	for a in areas if whole or here.is_empty() else [here]:
		var b := Rect2(a.at + a.box.position, a.box.size)
		box = b if not box.has_area() else box.merge(b)
	box = box.grow(AROUND)
	_mid = box.get_center()
	scale_now = minf(BIGGEST, minf(SHEET.size.x / box.size.x, (SHEET.size.y - 24.0) / box.size.y))      # (30: the name under it)
	for a in areas:
		var b: Rect2i = a.box.grow(AROUND)
		a.blot.position = on_sheet(Vector2(a.at + b.position))
		a.blot.size = Vector2(b.size) * scale_now
		if a.has("name"):
			a.name.visible = whole or a == here
			a.name.position = on_sheet(Vector2(a.at) + Vector2(a.box.get_center().x, a.box.position.y if a.up else a.box.end.y)) + Vector2(-150, -28 if a.up else 4)
	Controls.show_words(_hint, ("{map} all of it     " if not whole and areas.size() > 1 else "") + "{back} back")
	_under.queue_redraw()
	_over.queue_redraw()


## From squares of the whole map to the sheet.
func on_sheet(p: Vector2) -> Vector2:
	return (p - _mid) * scale_now + SHEET.size / 2.0 - Vector2(0, 10)


## Its picture, a pixel a square: red what he knows, green the ways on, blue the room he is in.
func _blot(a: Dictionary) -> Control:
	var b: Rect2i = a.box.grow(AROUND)
	var image := Image.create_empty(b.size.x, b.size.y, false, Image.FORMAT_RGB8)
	var mine: Array = V3Veil.rooms_of(a.lf).filter(func(r): return r.box.has_point(cave.cell_of(cave.hero.position))) if a == here else []
	for c: Vector2i in a.cells:
		image.set_pixelv(c - b.position, Color(1, 0, 1.0 if mine.any(func(r): return r.box.has_point(c)) else 0.0))
	for c: Vector2i in a.ends:
		if b.has_point(c):
			image.set_pixelv(c - b.position, Color(0, a.ends[c], 0))
	var s := Shader.new()
	s.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("seen", ImageTexture.create_from_image(image))
	m.set_shader_parameter("squares", Vector2(b.size))
	m.set_shader_parameter("warm", WARM)
	var r := ColorRect.new()
	r.material = m
	a["blot"] = r
	if cave.doors.system != "":
		a["name"] = _words(a.lf.setting("name"), 15)
		a.name.size.x = 300
		_over.add_child(a.name)
	return r


func _spot(a: Dictionary, n: String) -> Vector2:
	return on_sheet(Vector2(a.at) + Rect2(a.doors[n].box).get_center())


## A door he has been through, to its other side. It goes behind what lies between.
func _draw_threads() -> void:
	for a in areas:
		for n in a.doors:
			var d: Dictionary = a.doors[n]
			for b in areas:
				if b.file == d.file and a.file < b.file and b.doors.has(d.to) and door(a, n) == "passed":
					var from := _spot(a, n)
					var to := _spot(b, d.to)
					var bend := minf(from.distance_to(to) * 0.4, 20.0 * scale_now)
					var line := Curve2D.new()
					line.add_point(from, Vector2.ZERO, Vector2(-d.side * bend, 0))
					line.add_point(to, Vector2(-b.doors[d.to].side * bend, 0))
					_under.draw_polyline(line.tessellate(), Color(WARM, 0.25), 5.0, true)
					_under.draw_polyline(line.tessellate(), Color(WARM, 0.8), 1.5, true)


func _draw_marks() -> void:
	for a in areas:
		for n in a.doors:
			_door(_spot(a, n), a.doors[n], door(a, n))
		for c in lamps(a):
			var at := on_sheet(Vector2(a.at + c) + Vector2(0.5, 0.5))
			_shine(at, 11.0, Color(UiStyle.LIGHT0, 0.45))
			_over.draw_circle(at, 1.8, UiStyle.LIGHT0)
	_far_stone()
	var p := on_sheet(where())
	var k := 0.5 + 0.5 * sin(clock * 2.2)               # his lantern breathes
	_shine(p, 34.0 + 5.0 * k, Color(UiStyle.LIGHT0, 0.75))
	var flame := PackedVector2Array()
	for i in 13:
		var t := i / 12.0 * TAU
		flame.append(p + Vector2(sin(t) * 7.0 * (0.55 - 0.45 * cos(t)), cos(t) * -11.0 - 1.0 - 3.0 * k * maxf(0.0, cos(t))))
	_over.draw_colored_polygon(flame, UiStyle.LIGHT0)
	_over.draw_circle(p + Vector2(0, 4), 3.5, UiStyle.LIGHT1)


func _shine(p: Vector2, r: float, color: Color) -> void:
	_over.draw_texture_rect(_glow, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


## Open: an ember. Waiting: a slab, with a socket for each lode. Rooted: a tangle.
func _door(p: Vector2, d: Dictionary, how: String) -> void:
	match how:
		"open":
			_shine(p, 15.0, Color(UiStyle.EMBER3, 0.6))
			_over.draw_circle(p, 3.5, UiStyle.EMBER3)
		"lodes":
			_over.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 8), p + Vector2(-6, -3), p + Vector2(-2, -8), p + Vector2(4, -7), p + Vector2(6, 8)]), STONE.darkened(0.3))
			for i in int(d.lodes):
				var at := p + Vector2((i - (d.lodes - 1) / 2.0) * 11.0, -15)
				_over.draw_circle(at, 4.0, DARK)
				_over.draw_arc(at, 4.0, 0, TAU, 12, STONE, 1.5, true)
				if i < _have:
					_over.draw_circle(at, 2.5, V3Doors.COLD)
		"roots":
			for i in 3:
				var line := PackedVector2Array()
				for s in 9:
					line.append(p + Vector2((i - 1) * 4.5 + 2.5 * sin(s * 0.9 + i * 2.0), s * 2.5 - 10.0))
				_over.draw_polyline(line, V3Doors.PALE.darkened(0.15 * i), 2.5, true)


## The Stone, until he has it: a slow pale pulse far off in the dark. Which way is plain, the road is not.
func _far_stone() -> void:
	for lf: LevelFile in V3Doors.areas(cave.doors.system):
		if lf.setting("stone") == "" or lf.setting("map") == "" or lf.setting("stone") in Game.stones:
			continue
		var at := lf.setting("map").split_floats(",")
		var p := on_sheet(Vector2(at[0], at[1]) + Vector2(lf.find("*")[0])).clamp(Vector2(30, 30), SHEET.size - Vector2(30, 30))
		_shine(p, 30.0, Color(V3Doors.COLD, 0.35 + 0.2 * sin(clock * 1.1)))


func _process(dt: float) -> void:
	clock += dt
	_over.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not whole and areas.size() > 1:
		show_whole(true)
	elif event.is_action_pressed("map") or Controls.is_back(event):
		Scenes.resume()
	else:
		return
	get_viewport().set_input_as_handled()
