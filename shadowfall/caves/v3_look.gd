class_name V3Look
extends Node
## Draws the natural elements of a `format: 3` cave. An element is a run, not a square: a bed of shards, a
## curtain of roots, a bank of silt. Pieces overlap, sink into the rock and never end on a square's edge.
## Pictures: levels/polish/_kit_<kit>/pieces/<name>.webp or <name>_1.webp, _2, ... (painted here, not in git).
## A piece without a picture is drawn as a plain shape in the kit's earth colours, so tests and the web run.
## Layers, back to front: `behind` (under the rock's edge), rock, `over` (behind the Hero), `front` (water),
## and `rim` over the dark, so what hurts, what helps and foes are always seen.

const SPIKE_IN := 15.0                            # half a spike: a bed ends where it starts to hurt
const CHEST_SIZE := 1.25                         # he is drawn bigger down here than on the map
const T := 32.0
const KITS := {"earth": ["120a08", "2a1c12", "4a3423", "6b4e33", "8f7350", "b79a6c"],
	"root": ["0b100c", "18241a", "2b3a27", "46553a", "6d7a52", "9aa37a"],
	"workings": ["0e0e11", "23232a", "3f3d42", "5e5850", "85796a", "b3a48c"]}
const BONE := Color("cfc3a4")
const RUNG := 20.0                               # px from rung to rung of a climbing root: half of his climb's 8 pictures
const RUNG_AT := 11.5                            # ...and where they lie, so that his hands are on them (HeroSide._animate)
const PALE := Color("a89c84")                    # pale roots: bloodless, against the dark
const EMBER := Color("e8a04a")
const DAY := Color("9fb0b8")
const WATER := Color("0e1512")
const SHALLOW := Color("34413a")
const RIM := 0.7
const UNDER := 9.0                               # px the still water runs on under the rock's edge
const DARKEST := 4.0                             # squares from the air: water gets no thicker beyond this, so you can see in it

var cave                                         # CaveV3
var ramp: Array[Color] = []
var behind := Node2D.new()
var over := Node2D.new()
var front := Node2D.new()
var rim := Node2D.new()
var still_behind := Node2D.new()                  # the parts that never move (tangles, shards), drawn once and kept
var still_over := Node2D.new()
var view := Rect2()                              # what the camera sees: nothing else is drawn
var _stale := true                               # a step has passed since the last drawing
var _runs := {}                                  # letter -> its runs, until the grid changes
var _runs_of := PackedStringArray()                       # the grid they were read from
var _still_of: Array = []                        # the runs the still parts were drawn from
var _lies := {true: [], false: []}               # the lying roots, hung ones and others: [square, width, depth]
var painted := false                             # CaveLayers shows the rock
var clock := 0
var _tex := {}                                   # name -> [textures]
var _dir := ""
var _rings: Array = []                           # [point, px, age]
var _label: Label
var _label_t := 0
var _level := {}                                 # water square -> how full it looks, 0..1
var _far := {}                                   # water square -> squares of water between it and the air
var _corner := {}                                # water square -> the same at its four corners: tl, tr, bl, br
var _shut_in := {}                               # water that no air touches: it is given a hand of air under its roof
var _moving := true                              # water is rising or falling
var deep_behind := Node2D.new()                  # the water no surface runs through: drawn once and kept
var deep_front := Node2D.new()
var _curls: Array = []                           # one entry per root patch: its strands
var prize: V3Prize
var hung: Array = []                             # the stones that hang free, each with its hairs (V3Holds)
var _patches: Array = []                         # the climbing roots: an item for each patch, so that one off the screen costs nothing
var _kept := {}                                  # what moves now and then (pale roots, a shelf's hairs) -> [its own item, how it was when last drawn]
var shelves := {}                                # a sagging shelf that hangs free -> the same for it
var _scum: Array = []                            # [from, to]: how high water once stood, on both walls of every gap


func setup(c) -> void:
	cave = c
	name = "V3Look"
	prize = V3Prize.new(c, self)
	add_child(prize)
	for h in KITS.get(c.level.setting("kit"), KITS["earth"]):
		ramp.append(Color(h))
	_dir = (CaveArt.polish_root if CaveArt.polish_root != "" else Paths.level("polish")).path_join("_kit_" + c.level.setting("kit", "earth")).path_join("pieces")
	hung = V3Holds.find(c.grid)
	for s in hung:
		s.hairs = V3Holds.hairs(c.grid, s)
	var layers = c.get_node_or_null("CaveLayers")
	painted = layers != null
	for b in c.brackets:
		if _arm_from(b) == Vector3.ZERO and not (painted and layers.stump_under(b.home, b.width)):
			shelves[b] = V3Holds.shelf(c.grid, b.cells[0], b.cells.size())
	for n in [behind, over, front]:
		n.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED      # bark runs on along a root
		n.material = c.light.painted_material
	behind.draw.connect(_draw_behind)
	over.draw.connect(_draw_over)
	front.draw.connect(_draw_front)
	rim.draw.connect(_draw_rim)
	for s in [[still_behind, behind, _draw_still_behind], [still_over, over, _draw_still_over]]:
		s[0].show_behind_parent = true
		s[0].use_parent_material = true
		s[0].draw.connect(s[2])
		s[1].add_child(s[0])
	for s in hung:                                    # each stone's hairs are an item of their own: what is off the screen costs nothing
		for d: Array in [[still_behind, V3Holds.draw_hairs, true], [still_over, V3Holds.draw_grip, false]]:
			if s.pale and not d[2]:                     # pale root knots round its strands by itself, and lets go of them in the light
				continue
			var n := Node2D.new()
			n.show_behind_parent = d[2]
			n.use_parent_material = true
			n.draw.connect(d[1].bind(n, [s], self))
			d[0].add_child(n)
	for b in shelves:                                 # where a shelf's roots leave the rock (the rest of them moves: _bracket)
		var n := Node2D.new()
		n.use_parent_material = true
		n.draw.connect(V3Holds.draw_grip.bind(n, [shelves[b]], self))
		still_over.add_child(n)
	for s in [[deep_behind, behind, 0.62], [deep_front, front, 0.22]]:      # after what else its layer shows
		s[0].use_parent_material = true
		s[0].draw.connect(_deep_water.bind(s[0], s[2]))
		s[1].add_child(s[0])
	if painted and layers._rock:
		layers.back.add_child(behind)
		layers.back.move_child(behind, layers._rock.get_index())
	else:
		c.add_child(behind)
		c.move_child(behind, c.map.get_index())
		var bare := Node2D.new()                        # no painting: the plain ground is a node of its own, or it hides what shows behind `behind` (the hairs)
		bare.material = behind.material
		bare.draw.connect(func(): bare.draw_rect(Rect2(-800, -800, c.level.width * T + 1600, c.level.height * T + 1600), ramp[0].lerp(ramp[1], 0.35)))
		c.add_child(bare)
		c.move_child(bare, behind.get_index())
	c.add_child(over)
	c.move_child(over, c.overlay.get_index())
	c.add_child(front)
	c.move_child(front, c.hero.get_index() + 1)
	var above := CanvasLayer.new()
	above.layer = GloomLight.LAYER + 1
	above.follow_viewport_enabled = true
	above.add_child(rim)
	c.add_child(above)
	var words := CanvasLayer.new()
	words.layer = GloomLight.HUD_LAYER
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_label.offset_left = -360
	_label.offset_right = 360
	_label.offset_top = -92
	_label.offset_bottom = -50
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_label.add_theme_color_override("font_color", Color("d8c8a8"))
	_label.add_theme_color_override("font_outline_color", Color("120a08"))
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	words.add_child(_label)
	c.add_child(words)
	for r in c.roots:
		_curls.append(_strands(r.cells))
	for w in c.water:
		_level[w] = 1.0
	if not c.marks.is_empty():
		var row: int = c.marks.map(func(m): return m.y).min()
		var lake: Dictionary = c.lake()
		var from := 0
		for x in c.level.width:
			if not lake.has(Vector2i(x, row)):
				if x > from:
					_scum.append([Vector2(from * T, row * T + 2.0), Vector2(x * T, row * T + 2.0)])
				from = x + 1
	c.add_child(self)


func say(words: String) -> void:
	_label.text = words
	_label.visible = true
	_label_t = 300


func ring(at: Vector2, tiles: float) -> void:
	_rings.append([at, tiles * T, 0])


## Once a physics frame, from the cave.
func step() -> void:
	clock += 1
	_label_t = maxi(0, _label_t - 1)
	_label.visible = _label_t > 0
	_label.modulate.a = minf(1.0, _label_t / 40.0)
	for r in _rings:
		r[2] += 1
	prize.step()
	_rings = _rings.filter(func(r): return r[2] < 24)
	_fill()
	if DisplayServer.get_name() == "headless" and clock % 30 != 0:      # tests: nobody looks, so draw now and then
		return
	_stale = true


## The water's looks follow the water, only while it moves.
func _fill() -> void:
	if not _moving and _level.size() == cave.water.size() and cave.draining.is_empty() and cave.filling.is_empty():
		return
	_moving = false
	for w in cave.water:
		var full: float = _level.get(w, 0.0)
		if full < 1.0:
			_level[w] = minf(1.0, full + 1.0 / CaveV3.WATER_ROW)
			_moving = true
	for w in _level.keys():
		if not cave.water.has(w):
			_moving = true
			_level[w] -= 1.0 / CaveV3.WATER_ROW
			if _level[w] <= 0.0:
				_level.erase(w)
	_measure()


## How far every square of water is from the air, through the water: that is how dark it looks.
func _measure() -> void:
	_far.clear()
	_shut_in.clear()
	_corner.clear()
	var todo: Array[Vector2i] = []
	for w: Vector2i in _level:
		if not _level.has(w + Vector2i.UP) and not cave.solid(cave.letter(w + Vector2i.UP)):
			_far[w] = 0
			todo.append(w)
	_spread(todo)
	for w: Vector2i in _level:                        # behind a dam, under rock
		if not _far.has(w):
			_shut_in[w] = true
			if not _level.has(w + Vector2i.UP):
				_far[w] = 0
				todo.append(w)
	_spread(todo)
	for w: Vector2i in _level:
		var out := PackedFloat32Array()
		for c: Vector2i in [w, w + Vector2i.RIGHT, w + Vector2i.DOWN, w + Vector2i.ONE]:      # the square right below each corner
			var sum := 0.0
			var n := 0
			for q in [[c, 0], [c + Vector2i.LEFT, 0], [c + Vector2i.UP, 1], [c + Vector2i(-1, -1), 1]]:
				if _far.has(q[0]):
					sum += _far[q[0]] + q[1]
					n += 1
			out.append(sum / n)
		_corner[w] = out
	deep_behind.queue_redraw()
	deep_front.queue_redraw()


func _spread(todo: Array[Vector2i]) -> void:
	var i := 0
	while i < todo.size():
		var w := todo[i]
		i += 1
		for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			if _level.has(w + d) and not _far.has(w + d):
				_far[w + d] = _far[w] + 1
				todo.append(w + d)
	todo.clear()


## Drawn once a frame that is shown, however many steps it took: drawing in every step makes a slow computer fall
## further and further behind.
func _process(_dt: float) -> void:
	if not _stale:
		return
	_stale = false
	view = behind.get_viewport().get_canvas_transform().affine_inverse() * behind.get_viewport_rect()
	for n in [behind, over, front, rim]:
		n.queue_redraw()
	var now := [runs("H"), runs("^"), runs("Y")]
	if now != _still_of:
		_still_of = now
		_plant()
		still_behind.queue_redraw()
		still_over.queue_redraw()


## Is any of this on the screen? `far`: how far it reaches from its point.
func seen(at: Vector2, far := 100.0) -> bool:
	return view.grow(far).has_point(at)


func seen_run(r: Array, far := 100.0) -> bool:
	return view.grow(far).intersects(Rect2(Vector2(r[0]) * T, Vector2(r[1] * T, T)))


# ---------------------------------------------------------------- pictures

func pics(n: String) -> Array:
	if not _tex.has(n):
		var out := _load(_dir, n)
		if out.is_empty():                             # the kits share what looks the same in all (bark, planks, ore)
			out = _load(_dir.get_base_dir().get_base_dir().path_join("_kit_earth/pieces"), n)
		_tex[n] = out
	return _tex[n]


func _load(dir: String, n: String) -> Array:
	var out := []
	for f in [n + ".webp"] + range(1, 7).map(func(i): return "%s_%d.webp" % [n, i]):
		var p := dir.path_join(f)
		if FileAccess.file_exists(p):
			var img := Image.new()
			if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(p)) == OK:
				out.append(ImageTexture.create_from_image(img))
	return out


## 0..1, always the same for a square: it picks a variant, a flip, a small shift.
static func rnd(c: Vector2i, k := 0) -> float:
	return fposmod(sin(c.x * 12.9898 + c.y * 78.233 + k * 37.719) * 43758.5453, 1.0)


## A piece standing on (or `hang`ing from) a point. False when it has no picture yet.
func stamp(ci: CanvasItem, n: String, at: Vector2, key: Vector2i, o := {}) -> bool:
	var p := pics(n)
	if p.is_empty():
		return false
	var tex: Texture2D = p[int(rnd(key, 3) * 97.0) % p.size()]
	var size := tex.get_size() * float(o.get("scale", 1.0))
	var flip: bool = o.get("flip", rnd(key, 5) > 0.5)
	ci.draw_set_transform(at, float(o.get("turn", 0.0)), Vector2(-1.0 if flip else 1.0, float(o.get("squash", 1.0))))
	ci.draw_texture_rect(tex, Rect2(Vector2(-size.x / 2.0, 0.0 if o.get("hang", false) else -size.y), size), false, o.get("tint", Color.WHITE))
	ci.draw_set_transform(Vector2.ZERO)
	return true


## A root or rope along points: a bark picture bent along it, or a shaded band. w0, w1: width at each end.
## lead: the part of it over which it swells from a thread to w0, where its start is in sight.
func strip(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, tint: Color, pic := "bark", shift := 0.0, lead := 0.0) -> void:
	if pts.size() < 2:
		return
	var tex: Texture2D = pics(pic)[0] if not pics(pic).is_empty() else null
	var size := tex.get_size() if tex else Vector2(32, 256)
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var run := shift
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var n := Vector2(-d.y, d.x)
		var w := lerpf(w0, w1, float(i) / (pts.size() - 1)) / 2.0
		if lead > 0.0:
			w *= lerpf(0.12, 1.0, smoothstep(0.0, lead, float(i) / (pts.size() - 1)))
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		for k in 4:                                   # across: dark edge, light, body, dark edge
			var s: float = [1.0, 0.45, -0.35, -1.0][k]
			v.append(pts[i] + n * w * s)
			uv.append(Vector2(0.5 - s * w / size.x, run / size.y))      # a picture's pixel is a game pixel
			col.append(tint.darkened([0.6, 0.0, 0.18, 0.7][k]))
		if i > 0:
			var a := (i - 1) * 4
			for k in 3:
				idx.append_array([a + k, a + k + 1, a + k + 4, a + k + 1, a + k + 5, a + k + 4])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, v, col, uv, PackedInt32Array(), PackedFloat32Array(),
		tex.get_rid() if tex else RID())


func runs(ch: String) -> Array:                   # each run of a letter along a row: [first, length]
	if _runs_of != cave.grid:
		_runs_of = cave.grid.duplicate()
		_runs.clear()
	if _runs.has(ch):
		return _runs[ch]
	var out := []
	for r in cave.grid.size():
		var c := 0
		while c < cave.grid[r].length():
			var n := 0
			while c + n < cave.grid[r].length() and cave.grid[r][c + n] == ch:
				n += 1
			if n > 0:
				out.append([Vector2i(c, r), n])
			c += maxi(1, n)
	_runs[ch] = out
	return out


# ---------------------------------------------------------------- behind the rock's edge

func _draw_still_behind() -> void:
	_shards(still_behind, Color.WHITE)
	for b in cave.brackets:
		_arm(b)


func _draw_still_over() -> void:                    # over the taproot's picture: you climb the root itself
	for k in cave.knots:
		if not k.cut:
			_knot(k)


## A knot of dead root, grown into the rock on both sides: thick dark ropes wound round each other, a clenched fist of
## them at its foot, where a blade gets in.
func _knot(k: Dictionary) -> void:
	var foot: Vector2i = cave.knot_foot(k)
	var x0: int = k.cells.map(func(c): return c.x).min()
	var x1: int = k.cells.map(func(c): return c.x).max() + 1
	var y0: int = k.cells.map(func(c): return c.y).min()
	var mid := (x0 + x1) * T / 2.0
	var w := (x1 - x0) * T
	var long := (foot.y + 1 - y0) * T
	still_over.draw_rect(Rect2(x0 * T - 2, y0 * T + 3, w + 4, long - 14), ramp[0])
	for i in 7:
		var key := Vector2i(x0 * 5 + i, y0)
		var pts := PackedVector2Array()
		for s in 25:
			var t := s / 24.0
			pts.append(Vector2(mid + sin(t * long / 34.0 + i * TAU / 7.0 + rnd(key)) * (w * 0.5 - 2.0), y0 * T + 5.0 + t * (long - 12.0)))
		strip(still_over, pts, 17.0, 13.0, ramp[3].lerp(ramp[2], rnd(key, 1)), "bark", i * 41.0)
	for i in 6:                                       # wound across it, out of the rock on one side into the other
		var key := Vector2i(x0 * 7 + i, foot.y)
		var y := (foot.y + 1) * T - 10.0 - i * minf(13.0, (long - 20.0) / 6.0)
		var tilt := (rnd(key) - 0.5) * 26.0
		var pts := PackedVector2Array()
		for s in 13:
			var t := s / 12.0
			pts.append(Vector2(lerpf(x0 * T - 9.0, x1 * T + 9.0, t), y + tilt * (t - 0.5) + sin(t * PI) * (7.0 if i < 3 else 3.0)))
		strip(still_over, pts, 12.0, 9.0, ramp[3].lerp(ramp[4], 0.5 * rnd(key, 2)), "bark", i * 29.0)


func _draw_behind() -> void:
	for n in cave.niches:
		if seen(_floor(n)):
			_niche(n)
	for r in runs("u"):
		if not seen_run(r):
			continue
		var at := _floor(r[0])
		if not stamp(behind, "seep", at + Vector2(0, 6), r[0], {"flip": false}):
			_blob(behind, at + Vector2(0, -8), Vector2(18, 14), ramp[2])
			behind.draw_line(at + Vector2(0, -30), at + Vector2(0, -6), Color("5e7a78"), 2.0)
	for d in cave.dams:
		if seen(_floor(d.cells[0]), 260.0):
			_dam(d)
	for b in cave.brackets:
		if seen(b.position):
			_bracket(b)
	for b in cave.beams:
		if seen(b.position, 260.0):
			_beam(b)
	_weights()
	_rootlets(behind, true)
	for i in cave.roots.size():
		if cave.water.has(cave.roots[i].cells[0]) or not cave.roots[i].cells.any(func(c): return seen(_floor(c))):
			continue
		if V3Light.is_floor(cave.roots[i].cells) or _pale_stone(cave.roots[i].cells):
			_keep(i, cave.roots[i].open, V3Light.draw_root_floor.bind(self, cave.roots[i]))
		else:
			var shy := _shy(cave.roots[i])
			var still: bool = shy <= 0.05 and cave.roots[i].open in [0.0, 1.0]
			_keep(i, [shy, cave.roots[i].open, 0.0 if still else clock], _pale.bind(cave.roots[i], _curls[i]))
	for b in cave.roosts:
		if b.state != V3Light.Roost.FLY and seen(b.at(), 200.0):
			V3Light.draw_roost(self, behind, b, 1.0)
	for s in cave.stones:
		if seen(s.position, 260.0):
			_stone(behind, s, Color.WHITE)
	_water(behind, 0.62, false)


## Something with an item of its own in `behind`, drawn again only when `state` is another. draw: func(item).
func _keep(what, state, draw: Callable) -> Node2D:
	if not _kept.has(what):
		var n := Node2D.new()
		n.use_parent_material = true
		n.draw.connect(func(): _kept[what][2].call(n))
		behind.add_child(n)
		_kept[what] = [n, null, draw]
	var k: Array = _kept[what]
	if typeof(k[1]) != typeof(state) or k[1] != state:
		k[1] = state
		k[2] = draw
		k[0].queue_redraw()
	return k[0]


func _floor(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * T + T / 2.0, (cell.y + 1) * T)


func _blob(ci: CanvasItem, at: Vector2, r: Vector2, c: Color, seed_n := 0) -> void:
	var p := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		p.append(at + Vector2(cos(a), sin(a)) * r * (0.85 + 0.3 * rnd(Vector2i(int(at.x), i), seed_n)))
	ci.draw_colored_polygon(p, c)


## A bed of spikes: thick fangs of thorn or rock, foot to foot, pale at the points. It must look deadly at a glance
## (nobody may take it for a plant), so they are knee-high, stand close and show through the dark.
func _shards(ci: CanvasItem, tint: Color) -> void:
	for r in runs("^"):
		var x0: float = r[0].x * T + SPIKE_IN
		var wide: float = r[1] * T - 2.0 * SPIKE_IN
		var y: float = (r[0].y + 1) * T
		var n := maxi(1, roundi(wide / 30.0))
		for i in n + 1:
			var key := Vector2i(i, r[0].x)
			var big := 0.8 + 0.35 * rnd(key, 1)
			var x := x0 + wide * i / n + (rnd(key, 4) - 0.5) * (6.0 if i > 0 and i < n else 0.0)
			if not stamp(ci, "shard", Vector2(x, y + 6.0), key, {"scale": big, "tint": tint, "turn": (rnd(key, 2) - 0.5) * 0.16}):
				var h := 40.0 * big
				var lean := (rnd(key, 2) - 0.5) * 14.0
				var c: Color = [ramp[4], ramp[3], BONE.darkened(0.35)][i % 3]
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 11, y + 6), Vector2(x + lean, y - h), Vector2(x + 11, y + 6)]), Color(c, tint.a))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 4 + lean * 0.6, y - h * 0.6), Vector2(x + lean, y - h), Vector2(x + 4 + lean * 0.6, y - h * 0.6)]), Color(BONE, tint.a))


## The tally beam: one grey plank, worn hollow in the middle, lying on a round stone. What you see is how it lies.
func _beam(b: V3Props.Beam) -> void:
	var foot := b.position + Vector2(0, V3Props.Beam.MIDDLE)
	if not pics("boulder").is_empty():               # a round stone, bigger than the ones he rolls and sunk in the floor
		behind.draw_texture_rect(pics("boulder")[-1], Rect2(foot + Vector2(-27, -37), Vector2(54, 50)), false)
	else:
		var stone := PackedVector2Array()
		for k in 15:                                     # a low boulder, flat under the plank, its foot in the floor
			var a := PI * k / 14.0
			stone.append(foot + Vector2(-cos(a) * 25.0, 2.0 - minf(31.0, 35.0 * sin(a)) + 1.5 * sin(k * 2.3)))
		behind.draw_colored_polygon(stone, ramp[3])
		behind.draw_polyline(stone.slice(2, 13), ramp[5], 2.0)
		behind.draw_line(foot + Vector2(-9, -20), foot + Vector2(-3, -5), ramp[2], 1.5)
	var long := b.width / 2.0
	var oak := Color("6b5641")
	behind.draw_set_transform(b.position, b.rotation)      # split oak: worn hollow in the middle, its ends broken
	behind.draw_colored_polygon(PackedVector2Array([Vector2(-long, 0), Vector2(-22, 0), Vector2(0, 2), Vector2(22, 0), Vector2(long, 0), Vector2(long - 5, 5), Vector2(long - 2, 11), Vector2(0, 13), Vector2(-long + 6, 11), Vector2(-long + 2, 6)]), oak)
	behind.draw_polyline(PackedVector2Array([Vector2(-long, 0.5), Vector2(-22, 0.5), Vector2(0, 2.5), Vector2(22, 0.5), Vector2(long, 0.5)]), oak.lightened(0.28), 2.0)
	for k: Array in [[-long + 9, -18.0, 5.0], [-8.0, long - 30, 6.0], [-long + 34, 26.0, 9.0], [40.0, long - 8, 9.0]]:
		behind.draw_line(Vector2(k[0], k[2]), Vector2(k[1], k[2] + 0.8), oak.darkened(0.42), 1.2)
	for x in [-62.0, 55.0]:
		behind.draw_arc(Vector2(x, 6.5), 2.6, 0.0, TAU, 10, oak.darkened(0.5), 1.2)
	behind.draw_set_transform(Vector2.ZERO)


func _bracket(b: V3Props.Bracket) -> void:
	var mid: Vector2 = b.position + Vector2(b.width / 2.0, 0)
	var k: float = b.sag()
	var turn := k * 0.10
	var squash := 1.0
	if not b.up():                                 # tipped: it hangs folded against its root, then springs back
		var back := clampf(1.0 - float(b.gone_t) / V3Props.Bracket.BACK, 0.0, 1.0)
		turn = lerpf(1.15, 0.0, back)
		squash = lerpf(0.8, 1.0, back)
	var shake := sin(clock * 1.7) * k * 1.2
	var at := mid + Vector2(shake, 0)
	var o := {"hang": true, "turn": turn, "squash": squash}
	if shelves.has(b):                             # its two roots stay in the rock above and follow its ends
		var s: Dictionary = shelves[b].duplicate()
		s.hairs = s.hairs.map(func(h): return [at + (h[0] - b.home - Vector2(b.width / 2.0, 0)).rotated(turn), h[1], h[2]])
		_keep(b, [at, turn], V3Holds.draw_hairs.bind([s], self)).show_behind_parent = true
	if pics("bracket").is_empty():
		behind.draw_set_transform(at, turn, Vector2(1, squash))
		behind.draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(34, 0), Vector2(26, 9), Vector2(8, 18), Vector2(-14, 17), Vector2(-30, 8)]), ramp[4])
		behind.draw_line(Vector2(-33, 1), Vector2(33, 1), ramp[5], 2.0)
		behind.draw_set_transform(Vector2.ZERO)
	else:
		var n := maxi(1, b.cells.size() / 2)           # one growth for every two squares: no air under his feet
		for i in n:
			stamp(behind, "bracket", at + Vector2((i - (n - 1) / 2.0) * b.width / n, -11), b.cells[0] + Vector2i(i, 0), o)      # you stand among the caps


## A shelf fungus with no floor under it (or one far below) grows on a root that comes out of the nearest wall.
## Where that root leaves the wall: [x, y, side], or zero: no wall is near, or a stump from the floor can hold it (scene.json).
func _arm_from(b: V3Props.Bracket) -> Vector3:
	var under: Vector2 = b.home + Vector2(b.width / 2.0, 6.0)
	var cell := Vector2i((under / T).floor())
	for dy in range(1, 7):
		if [-12.0, 0.0, 12.0].all(func(x): return cave.letter(Vector2i(int((under.x + x) / T), cell.y + dy)) == "#"):
			return Vector3.ZERO
	var best := Vector2.INF
	var side := 0.0
	for way in [-1, 1]:
		for dx in range(1, 5):
			for dy in [1, 2, 0]:
				var c := cell + Vector2i(way * dx, dy)
				if cave.solid(cave.letter(c)) and not hung.any(func(s): return c.y == s.at.y and c.x >= s.at.x and c.x < s.at.x + s.n):
					var at := Vector2((c.x + (1 if way < 0 else 0)) * T, c.y * T + 14.0)
					if best == Vector2.INF or absf(at.x - under.x) < absf(best.x - under.x):
						best = at
						side = float(way)
					break
	return Vector3(best.x, best.y, side) if side != 0.0 else Vector3.ZERO


func _arm(b: V3Props.Bracket) -> void:
	var a := _arm_from(b)
	if a == Vector3.ZERO:
		return
	var best := Vector2(a.x, a.y)
	var side := a.z
	var under: Vector2 = b.position + Vector2(b.width / 2.0, 6.0)
	var key: Vector2i = b.cells[0]
	for i in 3:                                       # one thick, two thin that cling to it
		var from := best + Vector2(side * 12.0, i * 7.0 - 3.0)
		var to := under + Vector2(-side * [16.0, 4.0, 22.0][i], [3.0, 7.0, 6.0][i])
		var low := Vector2(lerpf(from.x, to.x, 0.6), maxf(from.y, to.y) + [10.0, 18.0, 5.0][i])
		var pts := PackedVector2Array()
		for k in 15:
			var t := k / 14.0
			pts.append(from.lerp(low, t).lerp(low.lerp(to, t), t) + Vector2(0, sin(t * 9.0 + rnd(key, i) * TAU) * 1.5))
		strip(still_behind, pts, [19.0, 9.0, 7.0][i], [11.0, 3.0, 2.5][i], _wood(0.25 + 0.15 * i), "bark", i * 37.0)


## Pale roots hang from the roof of their gap to its floor, and curl up out of the light.
func _strands(cells: Array) -> Array:
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for c in cells:
		x0 = minf(x0, c.x * T)
		x1 = maxf(x1, (c.x + 1) * T)
		y0 = minf(y0, c.y * T)
		y1 = maxf(y1, (c.y + 1) * T)
	var out := []
	var n := int((x1 - x0) / 6.5)
	for i in n:
		var key := Vector2i(i * 7 + int(x0), int(y0))
		out.append({"x": lerpf(x0 + 3.0, x1 - 3.0, (i + rnd(key)) / n), "top": y0 - 10.0, "len": (y1 - y0 + 14.0) * (0.86 + 0.18 * rnd(key, 1)),
			"w": 4.0 + 7.0 * pow(rnd(key, 2), 1.6), "wave": 4.0 + 6.0 * rnd(key, 3), "phase": rnd(key, 4) * TAU,
			"side": 1.0 if rnd(key, 5) > 0.5 else -1.0, "shade": rnd(key, 6), "late": rnd(key, 7) * 0.25})
	var under: Vector2i = cells[0] + Vector2i.UP
	var row: int = int(y0 / T)
	if not cave.solid(cave.letter(under)) and cave.solid(cave.letter(Vector2i(int(x0 / T) - 1, row))) and cave.solid(cave.letter(Vector2i(int(x1 / T), row))):
		out.clear()                                   # nothing to hang from: they reach across, from wall to wall
		n = maxi(6, int((y1 - y0) / 4.5))
		for i in n:
			var key := Vector2i(i * 7 + int(x0), int(y0))
			var y := lerpf(y0 + 3.0, y1 - 5.0, (i + rnd(key)) / n)
			var from := 1.0 if i % 2 == 0 else -1.0
			if not cave.solid(cave.letter(Vector2i(int((x0 if from > 0.0 else x1) / T) - (1 if from > 0.0 else 0), int(y / T)))):
				from = -from                               # no wall on this side here
			out.append({"x": x0 - 11.0 if from > 0.0 else x1 + 11.0, "top": y, "len": (x1 - x0 + 16.0) * (0.92 + 0.12 * rnd(key, 1)),
				"w": 5.0 + 6.0 * pow(rnd(key, 2), 1.6), "wave": 4.0 + 5.0 * rnd(key, 3), "phase": rnd(key, 4) * TAU, "way": 0.0 if from > 0.0 else PI,
				"side": from, "shade": rnd(key, 6), "late": rnd(key, 7) * 0.25})
	elif not cave.solid(cave.letter(under)):            # no roof and one wall: a fist of them comes out of that wall
		for way in [1.0, -1.0]:
			var x: float = x0 - 11.0 if way > 0.0 else x1 + 11.0
			var held := range(row, int(y1 / T)).filter(func(y): return cave.letter(Vector2i(int(x / T), y)) == "#")
			if held.is_empty():
				continue
			out.clear()
			for i in 16:
				var key := Vector2i(i * 7 + int(x0), int(y0))
				var up := lerpf(0.75, -0.35, (i + rnd(key)) / 16.0)     # some reach up, some down: round what climbs here
				out.append({"x": x, "top": lerpf(held[0] * T + 5.0, (held[-1] + 1) * T - 7.0, (i + rnd(key)) / 16.0), "len": (x1 - x0 + 10.0) * (0.75 + 0.3 * rnd(key, 1)),
					"w": 5.0 + 6.0 * pow(rnd(key, 2), 1.6), "wave": 4.0 + 5.0 * rnd(key, 3), "phase": rnd(key, 4) * TAU, "way": -up if way > 0.0 else PI + up,
					"side": way, "shade": rnd(key, 6), "late": rnd(key, 7) * 0.25})
			break
	out.sort_custom(func(a, b): return a.shade < b.shade)
	return out


## Two squares of pale root side by side with nothing under them: he stands on it, so it is drawn level, not hanging.
func _pale_stone(cells: Array) -> bool:
	return cells.size() == 2 and cells[0].y == cells[1].y and cells.all(func(c): return cave.letter(c + Vector2i.DOWN) == ".")


## How far pale roots shrink from the lantern at your belt: more light would open them.
func _shy(r: Dictionary) -> float:
	if cave.drowned(r):                             # not for his lantern: dark, and still (_pale)
		return 0.0
	var from: float = absf(cave.hero.position.x - (r.cells[0].x + 1) * T) + absf(cave.hero.position.y - cave.cell_rect(r.cells[-1]).position.y) * 0.5
	return 0.22 * (1.0 - smoothstep(2.0 * T, 5.0 * T, from))


func _pale(ci: CanvasItem, r: Dictionary, strands: Array) -> void:
	var shy := _shy(r)
	for s in strands:
		var k := maxf(shy * (0.4 + s.shade), smoothstep(s.late, s.late + 0.75, r.open))          # each lets go in its own time
		var tremble: float = sin(clock * 0.9 + s.phase) * 1.5 if (r.open > 0.0 and r.open < 1.0) or shy > 0.05 else 0.0
		var length: float = lerpf(s.len, s.len * 0.2, k)
		var pts := PackedVector2Array()
		var n := 16
		var p := Vector2(s.x, s.top)
		var a: float = s.get("way", PI / 2.0)
		for i in n + 1:
			pts.append(p + Vector2(tremble * i / n, 0))
			var t := float(i) / n
			var bend: float = sin(t * 9.0 + s.phase) * 0.055 * s.wave / 4.0
			a += bend * (1.0 - k) + k * s.side * 0.42 * t             # a curl: the bend grows to the tip
			p += Vector2(cos(a), sin(a)) * length / n
		var c := PALE.lerp(Color("5c5347"), 0.75 - 0.75 * s.shade)
		if cave.drowned(r):                          # drowned roots are no lock for a lantern, and don't look like one
			c = c.lerp(ramp[0], 0.7)
		elif ci == over:
			c = c.lerp(SHALLOW, 0.4)
		if s.has("way") or ci == over:                               # seen on the rock: it thins out where it goes in
			strip(ci, pts.slice(0, 4), 1.5, s.w, c, "pale")
			strip(ci, pts.slice(3), s.w, s.w * 0.45, c, "pale", length * 3.0 / n)
		else:
			strip(ci, pts, s.w, s.w * 0.45, c, "pale")
		if s.w > 6.0 and k < 0.6:                                    # fine hairs
			for i in [4, 8, 12]:
				var q := pts[i]
				ci.draw_line(q, q + Vector2(s.side * (7.0 + 5.0 * s.shade), 6.0), Color(c, 0.6), 1.0)


func _stone(ci: CanvasItem, s: V3Props.Stone, tint: Color) -> void:
	var shake := (1.0 if (clock / 3) % 2 == 0 else -1.0) if s.warn > 0 and not s.falling else 0.0
	var top := s.position + Vector2(shake, -V3Props.Stone.SIZE.y / 2.0 - (8.0 if not s.falling else 2.0))
	if not stamp(ci, "stalactite", top, s.cell, {"hang": true, "tint": tint}):
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-10, 0), top + Vector2(10, 0), top + Vector2(5, 20), top + Vector2(1, 38), top + Vector2(-5, 18)]), Color(ramp[4], tint.a))
		ci.draw_line(top + Vector2(-8, 11), top + Vector2(7, 14), ramp[0], 1.0)
	if ci != behind:
		return
	if s.warn == 0:                                 # a slow drip marks the loose one
		var k := fposmod(clock / 90.0 + s.cell.x * 0.3, 1.0)
		behind.draw_rect(Rect2(s.position + Vector2(-1, 16 + k * k * 220.0), Vector2(2, 3)), Color(DAY, 0.35 * (1.0 - k)))
	elif not s.falling:                             # a thread of dust, thicker as it goes
		for i in 14:
			var k := fposmod(clock * 0.03 + i / 14.0, 1.0)
			behind.draw_rect(Rect2(s.position + Vector2(sin(i * 5.1) * 5.0, 10 + k * 150.0), Vector2(2, 2)), Color(ramp[5], (1.0 - k) * (0.4 + 0.5 * s.warn / V3Props.Stone.WARN)))


## What gives under weight, behind the rock's edge: planks, thin floors, and rubble in a gap.
func _weights() -> void:
	for p in cave.planks:
		if not seen(p.position):
			continue
		var k: float = float(p.creak) / p.life
		var at: Vector2 = p.position + Vector2(T / 2.0, k * 4.0 - 3.0) + Vector2(sin(clock * 2.3) * k * 1.5, 0)
		var turn: float = (rnd(p.cell, 1) - 0.5) * 0.05 + (0.09 * k if rnd(p.cell, 2) > 0.5 else -0.09 * k)
		if not stamp(behind, "plank", at, p.cell, {"hang": true, "turn": turn, "tint": Color(0.84, 0.76, 0.67)}):
			behind.draw_set_transform(at, turn)
			behind.draw_rect(Rect2(-17, 0, 34, 10), ramp[3])
			behind.draw_rect(Rect2(-17, 0, 34, 3), ramp[5])
			behind.draw_line(Vector2(-12, 6), Vector2(14, 7), ramp[1], 1.0)
			behind.draw_set_transform(Vector2.ZERO)
		var split := at + Vector2(-6.0 + 12.0 * rnd(p.cell, 4), 0)
		if k > 0.0:                                     # the split that opens under your feet
			behind.draw_polyline(PackedVector2Array([split, split + Vector2(3, 4), split + Vector2(-1, 7), split + Vector2(2, 11)]), ramp[0], 1.0 + 2.5 * k)
		if p.creak > 0:
			for i in 5:
				var q := fposmod(clock * 0.05 + i / 5.0, 1.0)
				behind.draw_rect(Rect2(at + Vector2((rnd(p.cell, i) - 0.5) * 26.0, 12.0 + q * 40.0), Vector2(2, 2)), Color(ramp[5], 0.7 * (1.0 - q)))
	for r in runs("t"):
		if not seen_run(r):
			continue
		var a := Vector2(r[0]) * T
		var w: float = r[1] * T
		var drawn := true
		for i in r[1]:
			drawn = stamp(behind, "thin", a + Vector2(i * T + T / 2.0, -4), r[0] + Vector2i(i, 0), {"hang": true}) and drawn
		if not drawn:
			var pts := PackedVector2Array([a + Vector2(-4, 0), a + Vector2(w + 4, 0)])
			for i in range(int(w / 8.0), -1, -1):
				pts.append(a + Vector2(i * 8.0, 9.0 + 9.0 * rnd(r[0] + Vector2i(i, 0), 3)))
			behind.draw_colored_polygon(pts, ramp[3])
			behind.draw_line(a, a + Vector2(w, 0), ramp[4], 3.0)
		var x := a.x + w * 0.5                          # a hairline crack, and dust that sifts through it
		behind.draw_polyline(PackedVector2Array([Vector2(x - 13, a.y), Vector2(x - 4, a.y + 4), Vector2(x + 3, a.y + 2), Vector2(x + 12, a.y + 7)]), ramp[0], 1.5)
		for i in 3:
			var q := fposmod(clock * 0.012 + i / 3.0, 1.0)
			behind.draw_rect(Rect2(x - 6 + 6 * i, a.y + 14 + q * q * 60.0, 1.5, 2.5), Color(ramp[5], 0.5 * (1.0 - q)))
	for b in cave.rubble:
		for c in b.cells:
			if cave.letter(c) != "B" or not seen(_floor(c)):
				continue
			var at: Vector2 = _floor(c) + Vector2((rnd(c, 1) - 0.5) * 6.0 + b.hits * 3.0, 5.0)
			if not stamp(behind, "rubble", at, c, {"turn": (rnd(c, 2) - 0.5) * 0.4 * (1 + b.hits)}):
				_blob(behind, at + Vector2(0, -20), Vector2(20, 21), ramp[2])
				for i in 4:
					_blob(behind, at + Vector2(-9 + 18 * (i % 2), -10 - 18 * (i / 2)), Vector2(9, 8), ramp[3 + i % 2], i)
			if b.hits > 0:
				behind.draw_line(at + Vector2(-12, -30), at + Vector2(6, -6), ramp[0], 2.5)


func _boulder(b: V3Props.Boulder) -> void:
	var p := pics("boulder")
	if not b.falling():
		over.draw_set_transform(b.position + Vector2(0, 15), 0.0, Vector2(1, 0.25))
		over.draw_circle(Vector2.ZERO, 17.0, Color(ramp[0], 0.5))
	over.draw_set_transform(b.position, b.turn)
	if p.is_empty():
		_blob(over, Vector2.ZERO, Vector2(16, 16), ramp[3], 2)
		over.draw_circle(Vector2(-4, -5), 7.0, ramp[4])
		over.draw_line(Vector2(-9, 6), Vector2(8, 9), ramp[1], 2.0)
	else:
		var tex: Texture2D = p[int(b.get_index()) % p.size()]
		over.draw_texture_rect(tex, Rect2(-17, -17, 34, 34), false)
	over.draw_set_transform(Vector2.ZERO)


## Sun ore: a pale warm vein in black rock. The only thing down here that is warm by itself.
func _sun_ore(ci: CanvasItem, cell: Vector2i, alpha: float) -> void:
	var at := _floor(cell)
	var glow := 0.7 + 0.3 * sin(clock * 0.05)
	for g in 5:
		ci.draw_circle(at + Vector2(0, -15), 40.0 - g * 7.0, Color(EMBER, 0.04 * glow * alpha))
	if not stamp(ci, "sun_ore", at + Vector2(0, 5), cell, {"flip": false, "tint": Color(1, 1, 1, alpha)}):
		_blob(ci, at + Vector2(0, -13), Vector2(18, 17), Color(ramp[1], alpha))
		ci.draw_polyline(PackedVector2Array([at + Vector2(-10, -4), at + Vector2(-3, -14), at + Vector2(4, -12), at + Vector2(10, -25)]), Color(Color("ffd98a"), alpha), 3.0)


## A plank goes: grey splinters.
func splinters(at: Vector2) -> void:
	Juice.burst(cave, at, Color("8f8371"), 9, 60.0, 0.6, 3.0, 420.0)


func _dam(d: Dictionary) -> void:
	if d.t > CaveV3.RUMBLE:
		return
	var top := INF
	var low := 0.0
	for c in d.cells:
		top = minf(top, c.y * T)
		low = maxf(low, (c.y + 1) * T)
	var x: float = d.cells[0].x * T + T / 2.0
	var shake := sin(clock * 2.1) * 1.5 if d.t > 0 else 0.0
	var tall: float = minf(1.0, (low - top + 12.0) / pics("dam")[0].get_height()) if not pics("dam").is_empty() else 1.0      # a low dam: the picture is no taller than it
	if not stamp(behind, "dam", Vector2(x + shake, low + 8.0), d.cells[0], {"flip": false, "squash": tall}):
		behind.draw_colored_polygon(PackedVector2Array([Vector2(x - 20, top - 8), Vector2(x + 14, top - 8), Vector2(x + 18, low - 40), Vector2(x + 24, low + 6), Vector2(x - 20, low + 6)]), ramp[2])
		for i in 9:
			var y := lerpf(top, low - 6.0, i / 9.0)
			behind.draw_line(Vector2(x - 14 + rnd(Vector2i(i, 1)) * 10, y + 6), Vector2(x + 6 + rnd(Vector2i(i, 2)) * 12, y + 2 + rnd(Vector2i(i, 3)) * 8), ramp[3], 3.0)
	for i in 5:                                     # it weeps at the foot; more with every blow
		var y := low - 14.0 - i * 9.0
		if i > 1 + d.hits * 2:
			break
		var k := fposmod(clock * 0.02 + i * 0.37, 1.0)
		behind.draw_line(Vector2(x + 14, y), Vector2(x + 18, minf(low, y + 4 + k * 22.0)), Color(DAY, 0.55), 1.0 + d.hits)
	if d.hits > 0:
		behind.draw_polyline(PackedVector2Array([Vector2(x + 12, low - 92), Vector2(x + 4, low - 74), Vector2(x + 13, low - 56), Vector2(x + 2, low - 38), Vector2(x + 9, low - 16)]), ramp[0], 2.5)


func _niche(cell: Vector2i) -> void:
	var at := _floor(cell)
	var words: bool = cave.level.setting("says %d" % (cave.niche_number(cell))) != ""
	if words and stamp(behind, "niche_carved", at + Vector2(0, 5), cell, {"flip": false}):      # a carved lamp someone burnt for years
		if cave.niches[cell]:
			_flame(behind, at + Vector2(0, -24))
		return
	if not stamp(behind, "niche", at + Vector2(0, 4), cell, {"flip": false}):
		_blob(behind, at + Vector2(0, -26), Vector2(17, 22), ramp[0])
		_blob(behind, at + Vector2(0, -8), Vector2(15, 5), ramp[3])
		behind.draw_rect(Rect2(at + Vector2(-3, -18), Vector2(6, 8)), BONE.darkened(0.3))
	if cave.niches[cell]:
		_flame(behind, at + Vector2(0, -20))


func _flame(ci: CanvasItem, at: Vector2) -> void:
	var f := sin(clock * 0.31) * 1.2 + sin(clock * 0.77) * 0.8
	for g in 5:
		ci.draw_circle(at + Vector2(0, -5), 26.0 - g * 5.0, Color(EMBER, 0.05))
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-3, -6), at + Vector2(f, -15 - absf(f)), at + Vector2(3, -6), at + Vector2(4, 0)]), EMBER)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-2, 0), at + Vector2(f * 0.5, -8), at + Vector2(2, 0)]), Color("ffe6b0"))


## Root tangles (H): roots that run down through every square of the patch, cross, and knot together.
func _plant() -> void:
	for n in _patches:
		n.queue_free()
	_patches.clear()
	_lies = {true: [], false: []}
	var done := {}
	for r in runs("H"):
		if done.has(r[0]):
			continue
		var cell: Vector2i = r[0]
		var n := 0
		while range(r[1]).all(func(x): return cave.letter(cell + Vector2i(x, n)) == "H"):      # a strand that hangs from a bough is a patch of its own
			for x in r[1]:
				done[cell + Vector2i(x, n)] = true
			n += 1
		var x0 := cell.x * T
		var w: float = r[1] * T
		var over_it: String = cave.letter(cell + Vector2i.UP)
		var hung: bool = cave.solid(over_it) and (w > 2.0 * n * T or over_it != "r")   # it comes out of the rock above: drawn behind its edge
		if w > 2.0 * n * T:
			_lies[hung].append([cell, w, n * T])
		var ci := Node2D.new()
		ci.use_parent_material = true
		ci.show_behind_parent = not hung                 # under the knots and the stones' grips
		ci.draw.connect(_tangle.bind(ci, cell, r[1], n))
		(still_behind if hung else still_over).add_child(ci)
		_patches.append(ci)


func _tangle(ci: CanvasItem, cell: Vector2i, wide: int, n: int) -> void:
	var x0 := cell.x * T
	var w: float = wide * T
	if w > 2.0 * n * T:
		_lying(ci, cell, w, n * T)
		return
	var y0 := cell.y * T - 8.0
	var long := n * T + 6.0
	var above: String = cave.letter(cell + Vector2i.UP)
	var loose: bool = above != "H" and not cave.solid(above) or above == "r"      # no rock above (pale roots let go): they grow out of what is beside them
	var sides := [_hold_of(cell, -1), _hold_of(cell + Vector2i(wide - 1, 0), 1)]
	var many := int(w / 13.0) + (1 if w > T else 2)
	for i in many:                                # its ropes: each wanders, crosses the others and ends on its own
		var key := Vector2i(cell.x * 3 + i, cell.y)
		var pts := PackedVector2Array()
		var mid := x0 + w * (i + 0.5) / many
		var ends := long * (0.84 + 0.2 * rnd(key, 1))
		var steps := int(ends / 9.0)
		for k in steps + 1:
			var t := float(k) / steps
			pts.append(Vector2(mid + sin(t * (4.0 + long / 70.0) + rnd(key) * TAU) * (6.0 + w * 0.16) + sin(t * 17.0 + i) * 2.0, y0 - 14.0 * rnd(key, 6) + t * ends))
		var thick := 8.0 + 6.0 * rnd(key, 2)
		var wood := _wood(0.35 + 0.65 * rnd(key, 7))
		if loose:
			pts = _rooted(ci, pts, sides, x0 + w / 2.0, thick, wood, key)
		strip(ci, pts, thick, 2.5, wood, "bark", rnd(key, 3) * 90.0)
		for j in 3:                                  # hairs
			var at := pts[int(pts.size() * (0.25 + 0.25 * j))]
			ci.draw_line(at, at + Vector2((rnd(key, j) - 0.5) * 26.0, 9.0), ramp[3], 1.0)
	var y := ceilf((y0 + (30.0 if loose else 10.0) - RUNG_AT) / RUNG) * RUNG + RUNG_AT
	while y < (cell.y + n) * T - 20.0:             # its rungs: a root grown across, wherever a climbing hand comes down
		var key := Vector2i(cell.x, int(y))
		var pts := PackedVector2Array()
		var left := x0 - 1.0 - 5.0 * rnd(key)
		var right := x0 + w + 1.0 + 5.0 * rnd(key, 1)
		var tilt := (rnd(key, 2) - 0.5) * 4.0
		for k in 9:
			var t := k / 8.0
			pts.append(Vector2(lerpf(left, right, t), y + tilt * (t - 0.5) + sin(t * PI) * 2.5 + sin(t * 9.0 + rnd(key, 3) * TAU) * 0.8))
		if rnd(key, 4) < 0.5:
			pts.reverse()
		strip(ci, pts, 8.0, 5.5, _wood(0.75 + 0.35 * rnd(key, 5)), "bark", rnd(key, 6) * 90.0)
		y += RUNG


## The rock beside the top of a root patch: where its edge is, and whether its top is open (a ledge) or it goes on up
## (a wall). Empty when there is none.
func _hold_of(cell: Vector2i, side: int) -> Dictionary:
	for dy in [0, 1, -1]:
		var c := cell + Vector2i(side, dy)
		if cave.solid(cave.letter(c)):
			return {"at": Vector2((c.x + (1 if side < 0 else 0)) * T, c.y * T), "side": float(side), "ledge": not cave.solid(cave.letter(c + Vector2i.UP))}
	return {}


## A rope of roots with no rock above it: it comes over the ledge beside it, out of the soil, or out of the wall.
## With neither it thins out upwards along what it grows on. Draws that part; returns the rest, which starts where it ends.
func _rooted(ci: CanvasItem, pts: PackedVector2Array, sides: Array, middle: float, thick: float, wood: Color, key: Vector2i) -> PackedVector2Array:
	var hold: Dictionary = sides[0] if pts[0].x < middle else sides[1]
	if hold.is_empty():
		hold = sides[1] if pts[0].x < middle else sides[0]
	var up := PackedVector2Array()
	if hold.is_empty():
		for k in 5:
			up.append(pts[0] + Vector2(sin(k * 0.9 + rnd(key, 8) * TAU) * k, -7.0 * k))
		strip(ci, up, thick, 1.0, wood, "bark", 40.0)
		return pts
	var edge: Vector2 = hold.at
	var out: float = hold.side                       # towards the rock
	var lip: float = edge.y + (1.0 - thick * 0.25 if hold.ledge else 8.0 + 26.0 * rnd(key, 8))
	var first := 0
	while first < pts.size() - 4 and pts[first].y < lip + 14.0 + 0.35 * absf(pts[first].x - edge.x):
		first += 1
	var rest := pts.slice(first)
	var corner := Vector2(edge.x - out * 3.0, lip)
	var pull := Vector2(lerpf(corner.x, rest[0].x, 0.75), lip + 1.0)
	for k in 9:
		var t := k / 8.0
		up.append(rest[0].lerp(pull, t).lerp(pull.lerp(corner, t), t))
	var far := 26.0 + 44.0 * rnd(key, 9) if hold.ledge else 12.0
	for k in 7:                                       # along the ledge, thinner, down into the soil
		var t := (k + 1) / 7.0
		up.append(corner + Vector2(out * far * t, sin(t * 7.0 + rnd(key, 4) * TAU) * 1.5 + 7.0 * t * t))
	strip(ci, up, thick, 1.5 if hold.ledge else thick * 0.8, wood, "bark", 40.0)
	return rest


## Roots that lie across a gap: you walk on them and climb about in them. The topmost is thick and nearly level,
## and one root from end to end: two that met in the middle looked sawn through (2027-01-01).
func _lying(ci: CanvasItem, cell: Vector2i, w: float, deep: float) -> void:
	var at := Vector2(cell) * T
	var under: bool = cave.solid(cave.letter(cell + Vector2i.UP))   # rock right above: they come down out of it
	var from_right: bool = _hold_of(cell, -1).is_empty()      # thickest where the rock holds it
	for i in range(5, -1, -1):                       # two on top, all the way across; the rest from the middle outward, thinner and thinner
		var key := Vector2i(cell.x + i * 5, cell.y)
		var out := 1.0 if i % 2 == 0 else -1.0
		var thick: float = [26.0, 23.0, 19.0, 17.0, 12.0, 10.0][i]
		var top: float = [0.0, 1.0, 17.0, 20.0, 36.0, 40.0][i] * deep / 64.0
		var from := w * (0.5 - out * (0.14 + 0.1 * rnd(key, 1)))
		var to := (w + 14.0 if out > 0.0 else -14.0) - out * (0.0 if i < 2 else 70.0 * rnd(key, 2))
		var whole := i < 2 and not under
		if whole:
			from = w + 14.0 if from_right else -14.0
			to = w - from
		var pts := PackedVector2Array()
		for k in 25:
			var t := k / 24.0
			var half := lerpf(thick, thick * 0.38, t) / 2.0
			var wave := sin(t * 11.0 + rnd(key, 3) * TAU) * (2.0 if i < 2 else 6.0) + sin(t * 27.0 + i) * 1.2
			pts.append(at + Vector2(lerpf(from, to, t), top + half + maxf(wave, -1.0 if i < 2 else -6.0) + 10.0 * smoothstep(0.93, 1.0, t) - (70.0 * (1.0 - smoothstep(0.0, 0.16, t)) if under else 0.0)))
		strip(ci, pts, thick, thick * 0.38, _wood(0.85 - 0.1 * i), "bark", rnd(key, 5) * 90.0, 0.0 if under else (0.14 if whole else 0.5))


## Rootlets that hang out of the lying roots, and stir.
func _rootlets(ci: CanvasItem, hung_ones: bool) -> void:
	for l in _lies[hung_ones]:
		var cell: Vector2i = l[0]
		var at := Vector2(cell) * T
		var deep: float = l[2]
		var under: bool = cave.solid(cave.letter(cell + Vector2i.UP))
		for i in int(l[1] / 22.0):
			var key := Vector2i(cell.x + i, cell.y + 9)
			var p := at + Vector2(i * 22.0 + 14.0 * rnd(key), deep * (0.15 if under else 0.6))
			if not seen(p):
				continue
			var pts := PackedVector2Array()
			for k in 7:
				pts.append(p + Vector2(sin(k * 1.1 + rnd(key, 1) * TAU + clock * 0.012) * 2.5, k * (4.0 + 5.0 * rnd(key, 2))))
			strip(ci, pts, 4.0, 1.5, _wood(0.35), "bark", i * 17.0)


## What your hands can hold is warmer and lighter than the wall (the bark picture darkens it).
func _wood(k: float) -> Color:
	var c := ramp[4].lerp(ramp[5], k)
	return Color(c.r * 1.3, c.g * 1.36, c.b * 1.45) if not pics("bark").is_empty() else c


# ---------------------------------------------------------------- over the rock, behind the Hero

func _draw_over() -> void:
	if not painted:
		_plain_rock()
	cave.doors.draw(self, over)
	_rootlets(over, false)
	for i in cave.roots.size():                      # pale roots under water, or its dark would hide what bars the way
		if cave.water.has(cave.roots[i].cells[0]) and cave.roots[i].cells.any(func(c): return seen(_floor(c))):
			_pale(over, cave.roots[i], _curls[i])
	for r in cave.props.get_children():
		if r is V3Props.Root and seen(r.position + Vector2(0, r.length / 2.0), r.length + 60.0):
			_hanging(r)
	var long := 16 if cave.level.setting("shows") != "" else 5      # far into the rock where the whole cave is about it
	for s in _scum:                                 # a pale, crusted line in the rock on both sides
		if not view.grow(20.0).intersects(Rect2(s[0], s[1] - s[0]).grow(1.0)):
			continue
		for side in [[s[0], -1.0], [s[1], 1.0]]:
			for i in long:
				var y: float = side[0].y + rnd(Vector2i(int(side[0].x), i)) * 2.0 - 1.0
				over.draw_line(Vector2(side[0].x + side[1] * (i * 3.0 - 4.0), y), Vector2(side[0].x + side[1] * (i * 3.0 + 0.5), y), Color(BONE, 0.7 - 0.5 * i / long), 3.0)
	for c in cave.stubs:
		var at := _floor(c)
		if seen(at) and not stamp(over, "stub", at + Vector2(0, 5), c, {}):
			over.draw_colored_polygon(PackedVector2Array([at + Vector2(-19, 4), at + Vector2(-16, -31), at + Vector2(15, -32), at + Vector2(20, 4)]), ramp[3])
			over.draw_line(at + Vector2(-16, -31), at + Vector2(15, -31), ramp[5], 2.0)
	for r in runs("T"):
		if seen_run(r) and not stamp(over, "pack", _floor(r[0]) + Vector2(0, 4), r[0], {"flip": false}):
			_blob(over, _floor(r[0]) + Vector2(0, -10), Vector2(16, 12), ramp[3])
	prize.draw_body(over)
	for c in cave.caps:
		if seen(_floor(c.cell), 160.0):
			V3Light.draw_cap(self, over, c, 1.0)
	for b in cave.boulders:
		if seen(b.position):
			_boulder(b)
	for r in runs("s"):
		if seen_run(r):
			_sun_ore(over, r[0], 1.0)
	_draw_chests()
	for l in cave.logs:
		if l is V3Webs.Load:
			cave.webs.draw_load(self, over, l)
	cave.webs.draw_lines(self, over, 1.0)
	for r in _rings:                                # how far a crash is heard: a ring of dust
		var k: float = r[2] / 24.0
		for i in 40:
			var a := TAU * i / 40.0 + rnd(Vector2i(i, 9))
			over.draw_rect(Rect2(r[0] + Vector2(cos(a), sin(a)) * r[1] * sqrt(k), Vector2(2, 2)), Color(ramp[5], 0.5 * (1.0 - k)))
	var ll: Vector2 = cave.lost_light_spot()
	if ll.x < INF:
		over.draw_circle(ll, 10.0 + (clock / 10) % 2 * 2, Color(1.0, 0.85, 0.4, 0.35))
		over.draw_circle(ll, 5.0, Color("ffe08a"))


func _hanging(r: V3Props.Root) -> void:
	var pts := PackedVector2Array([Vector2(0, -12) + r.position])
	var long := r.length + r.give
	for i in 15:                                    # it bends a little behind the swing
		var t := (i + 1) / 15.0
		var a: float = r.angle * (0.75 + 0.25 * t) + sin(clock * 0.02 + t * 2.0) * 0.012 * t
		pts.append(r.position + Vector2(sin(a), cos(a)) * long * t + Vector2(sin(t * 14.0) * 2.0, 0))
	var tip := pts[-1]
	if cave.level.setting("well") == str(int(r.position.x / T)):      # the village well: a rope, and its bucket
		over.draw_polyline(pts, ramp[1], 6.0)
		over.draw_polyline(pts, Color("a08a62"), 4.0)
		for i in int(long / 7.0):
			var p := pts[0].lerp(tip, (i + 0.5) * 7.0 / long) if absf(r.angle) < 0.02 else pts[mini(15, i * 7 / int(long / 15.0 + 1.0))]
			over.draw_line(p + Vector2(-2, -1.5), p + Vector2(2, 1.5), ramp[2], 1.0)
		if not stamp(over, "bucket", tip + Vector2(0, -6), Vector2i(1, 1), {"hang": true, "flip": false, "turn": -r.angle}):
			over.draw_colored_polygon(PackedVector2Array([tip + Vector2(-15, 6), tip + Vector2(15, 6), tip + Vector2(11, 34), tip + Vector2(-11, 34)]), ramp[3])
			over.draw_line(tip + Vector2(-15, 12), tip + Vector2(15, 12), ramp[4], 2.0)
			over.draw_polyline(PackedVector2Array([tip + Vector2(-14, 6), tip, tip + Vector2(14, 6)]), ramp[4], 2.0)
		return
	strip(over, pts, 11.0, 6.0, _wood(0.6), "bark")
	for i in 3:
		over.draw_line(tip, tip + Vector2((i - 1) * 5.0, 9.0 + i * 2.0), ramp[3], 1.5)


## A chest, shut or opened: the same painted chest as on the map. A shut one glints now and then.
func _draw_chests() -> void:
	for cell: Vector2i in cave.chests:
		var at := _floor(cell)
		if not seen(at):
			continue
		_chest(over, cell, Color(0.36, 0.5, 0.46) if cave.water.has(cell) else Color(0.68, 0.55, 0.42))   # old and dull; green under water
		var k: int = (cave.clock + cell.x * 23) % 90
		if k < 14 and not cave.chests[cell]:
			for q in [Rect2(-1, -1, 3, 2), Rect2(1, -3, 2, 2), Rect2(-3, 1, 2, 1), Rect2(3, -4, 1, 1)]:   # a lopsided fleck, never a plus sign
				over.draw_rect(Rect2(at + Vector2(2, -20) + q.position, q.size), Color(1, 0.93, 0.7, sin(k / 14.0 * PI)))


var _chest_pics := [RealmProps.texture("chest"), RealmProps.texture("chest_open")]   # kept: a picture let go before it is shown is a white box


func _chest(ci: CanvasItem, cell: Vector2i, tint: Color) -> void:
	var tex: Texture2D = _chest_pics[int(cave.chests[cell])]
	var at := _floor(cell) + Vector2(0, 3)
	if tex == null:
		ci.draw_rect(Rect2(at + Vector2(-18, -24), Vector2(36, 24)), Color(ramp[3], tint.a))
		return
	var size := tex.get_size() * CHEST_SIZE
	ci.draw_texture_rect(tex, Rect2(at - Vector2(size.x / 2.0, size.y), size), false, tint)


## No painting yet: the rock as one dark mass with an uneven, lighter skin.
func _plain_rock() -> void:
	for r in cave.grid.size():
		for c in cave.grid[r].length():
			var cell := Vector2i(c, r)
			if cave.letter(cell) != "#":
				continue
			var p := Vector2(cell) * T
			over.draw_rect(Rect2(p, Vector2(T, T)).grow(0.5), ramp[1].lerp(ramp[0], 0.4))
			for i in 4:
				var x := p.x + i * 8.0
				var e := 4.0 + 5.0 * rnd(Vector2i(c * 4 + i, r))
				if cave.letter(cell + Vector2i.UP) != "#":
					over.draw_rect(Rect2(x, p.y, 8.5, e), ramp[3])
				if cave.letter(cell + Vector2i.DOWN) != "#":
					over.draw_rect(Rect2(x, p.y + T - e * 0.5, 8.5, e), ramp[2])
				if cave.letter(cell + Vector2i.LEFT) != "#":
					over.draw_rect(Rect2(p.x, p.y + i * 8.0, e * 0.7, 8.5), ramp[2])
				if cave.letter(cell + Vector2i.RIGHT) != "#":
					over.draw_rect(Rect2(p.x + T - e * 0.7, p.y + i * 8.0, e * 0.7, 8.5), ramp[2])


# ---------------------------------------------------------------- water, in front of the Hero

func _draw_front() -> void:
	_logs()
	for b in cave.roosts:
		if b.state == V3Light.Roost.FLY:
			V3Light.draw_roost(self, front, b, 1.0)
	_water(front, 0.22, true)
	cave.webs.draw_veils(self, front)
	_spill()


func _logs() -> void:
	for l in cave.logs:
		if l is V3Webs.Load:
			continue                                    # behind the Hero: _draw_over
		var at: Vector2 = l.position + Vector2(l.width / 2.0, 0)
		var roll: float = sin(clock * 0.03) * 0.025 if l.afloat() else 0.02
		if not stamp(front, "log", at + Vector2(0, V3Props.Log.THICK + 3.0), Vector2i(3, 1), {"flip": false, "turn": roll, "scale": l.width / 64.0, "squash": 64.0 / l.width}):
			front.draw_set_transform(at, roll, Vector2(l.width / 64.0, 1.0))
			front.draw_rect(Rect2(-32, 0, 64, 20), ramp[2])
			front.draw_rect(Rect2(-32, 0, 64, 4), ramp[4])
			front.draw_circle(Vector2(31, 10), 9.0, ramp[3])
			front.draw_set_transform(Vector2.ZERO)


func surface_shown(w: Vector2i) -> float:
	while _level.has(w + Vector2i.UP):
		w.y -= 1
	return w.y * T + T * (1.0 - _level[w])


## No surface runs through this square: water over it, or a roof that comes down into it (a closed pool, and water one
## square deep, have a hand of air under theirs, so they read as water).
func _inside(w: Vector2i) -> bool:
	return _level.has(w + Vector2i.UP) or (cave.solid(cave.letter(w + Vector2i.UP)) and not _shut_in.has(w) and _level.has(w + Vector2i.DOWN))


func _tint(deep: float, alpha: float) -> Color:
	return Color(SHALLOW.lerp(WATER, clampf(deep / 4.0, 0.0, 1.0)), minf(alpha + minf(deep, DARKEST) * alpha * 0.10, 1.0))


## Beside open air the water's top stays level with the surface next to it.
func _bank(w: Vector2i) -> bool:
	return [Vector2i(-1, -1), Vector2i(1, -1)].any(func(d): return not cave.water.has(w + d) and not cave.solid(cave.letter(w + d)))


## All the still water in one piece: hundreds of squares, one drawing, made when the water has moved.
func _deep_water(ci: CanvasItem, alpha: float) -> void:
	if _moving:
		return
	var v := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for w: Vector2i in _level:
		if not _inside(w):
			continue
		var n := v.size()
		var p := Vector2(w) * T
		var k: PackedFloat32Array = _corner[w]
		var to := p + Vector2(T, T)
		if ci == deep_behind:                          # on into the rock, whose edge is ragged and lies over it
			p -= Vector2(UNDER if cave.letter(w + Vector2i.LEFT) == "#" else 0.0, UNDER if cave.letter(w + Vector2i.UP) == "#" and not _bank(w) else 0.0)
			to += Vector2(UNDER if cave.letter(w + Vector2i.RIGHT) == "#" else 0.0, UNDER if cave.letter(w + Vector2i.DOWN) == "#" else 0.0)
		v.append_array([p, Vector2(to.x, p.y), Vector2(p.x, to.y), to])
		for i in 4:
			col.append(_tint(k[i], alpha))
		idx.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, v, col)


## Drawn twice: under the rock's edge, so the bank cuts it off, and thinly over what is in it.
func _water(ci: CanvasItem, alpha: float, lines: bool) -> void:
	var threads := PackedVector2Array()
	var from := Vector2i((view.position / T).floor()) - Vector2i.ONE
	var to := Vector2i((view.end / T).ceil()) + Vector2i.ONE
	for r in range(from.y, to.y):
		for c in range(from.x, to.x):
			var w := Vector2i(c, r)
			if not _level.has(w):
				continue
			var inside := _inside(w)
			var y := r * T
			if not inside or _moving:
				y = _surface_square(ci, w, alpha, lines, inside)
			if not lines:
				continue
			for i in 2:                                # slow threads of light in it
				var q := Vector2(w) * T + Vector2(fposmod(w.x * 19.0 + i * 15.0 + sin(clock * 0.011 + w.y + i) * 9.0, T - 10.0), 6.0 + 15.0 * i)
				if q.y > y + 4.0:
					threads.append_array([q, q + Vector2(7.0 + 3.0 * sin(clock * 0.03 + w.x), 0.5)])
	if not threads.is_empty():
		ci.draw_multiline(threads, Color(0.55, 0.62, 0.52, 0.10), 1.0)


## A square the surface runs through, or any square while the water moves. Returns where its water begins.
func _surface_square(ci: CanvasItem, w: Vector2i, alpha: float, lines: bool, inside: bool) -> float:
	var full: float = _level[w]
	var p := Vector2(w) * T
	var open := not _level.has(w + Vector2i.UP) and not inside
	var y := p.y + T * (1.0 - full) if open else p.y
	if open and cave.solid(cave.letter(w + Vector2i.UP)):
		y = maxf(y, p.y + 7.0)
	var up: Vector2i = w
	for i in 12:
		if not _level.has(up + Vector2i.UP):
			break
		up += Vector2i.UP
	var top := PackedVector2Array()
	for i in 5:
		var x := p.x + i * 8.0
		top.append(Vector2(x, y + (sin(x * 0.07 + clock * 0.045) * 1.6 if open else 0.0)))
	if _moving:
		var end: Vector2i = up                         # the dam is gone: the pool falls away toward its mouth
		while _level.has(end) and end.x < up.x + 3:
			end.x += 1
		if not _level.has(end) and not cave.solid(cave.letter(end)) and cave.letter(end) != "*":
			var low: Vector2i = w
			while _level.has(low):
				low.y += 1
			var pool_top := surface_shown(w)
			for i in 5:
				var near := clampf(1.0 - (end.x * T - top[i].x) / (3.0 * T), 0.0, 1.0)
				top[i].y = clampf(maxf(top[i].y, lerpf(pool_top, low.y * T, near * near)), p.y, p.y + T)
			open = open or top[4].y > p.y + 0.5
	if top[0].y > p.y + T - 1.0:
		return p.y + T
	var pts := top.duplicate()
	if not lines and not _moving:
		pts[0].x -= UNDER if cave.letter(w + Vector2i.LEFT) == "#" else 0.0
		pts[4].x += UNDER if cave.letter(w + Vector2i.RIGHT) == "#" else 0.0
	pts.append(Vector2(pts[4].x, p.y + T))
	pts.append(Vector2(pts[0].x, p.y + T))
	var k: PackedFloat32Array = _corner.get(w, PackedFloat32Array([0, 0, 1, 1]))
	var colours := PackedColorArray()
	for i in 5:
		colours.append(_tint(lerpf(k[0], k[1], i / 4.0), alpha))
	colours.append(_tint(k[3], alpha))
	colours.append(_tint(k[2], alpha))
	ci.draw_polygon(pts, colours)
	if open and lines:
		for i in 4:
			var m := (top[i].y + top[i + 1].y) / 2.0
			if m > p.y + T - 0.5 or (m < p.y + 0.5 and _level.has(w + Vector2i.UP)):
				continue                                   # the slope is in the square above or below here
			ci.draw_line(top[i], top[i + 1], Color("8d9a84", 0.7), 2.0)
			ci.draw_line(top[i] + Vector2(0, 4), top[i + 1] + Vector2(0, 4), Color("6d7a64", 0.22), 5.0)
	return y


## While the pool drains and the bed fills, water runs from the dam's mouth over the lip and down.
func _spill() -> void:
	if cave.draining.is_empty() and cave.filling.is_empty():
		return
	for d in cave.dams:
		if d.t <= CaveV3.RUMBLE or cave.marks.is_empty():
			continue
		var low: Vector2i = d.cells[0]
		for c in d.cells:
			low = c if c.y > low.y else low
		var y := (low.y + 1) * T
		var lip: Vector2i = low
		while cave.solid(cave.letter(lip + Vector2i(0, 1))) and lip.x < cave.level.width:
			lip.x += 1
		var strong := 1.0 if not cave.draining.is_empty() else 0.45
		for i in 5:
			var pts := PackedVector2Array()
			var x := low.x * T - 10.0
			while x < lip.x * T + 6.0:
				pts.append(Vector2(x, y - 2.0 - i * 3.0 * strong + sin(x * 0.09 - clock * 0.35 + i) * 2.0))
				x += 10.0
			front.draw_polyline(pts, Color(Color("6f8a84"), 0.22 * strong), 5.0)
		var fall := 0.0
		var under := lip
		while not cave.solid(cave.letter(under)) and not cave.water.has(under):
			under.y += 1
		fall = under.y * T - y
		for i in 12:
			var x := lip.x * T + 1.0 + i * 2.4
			var pts := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				pts.append(Vector2(x + 14.0 * sqrt(t) + sin(clock * 0.4 + i + t * 7.0) * 1.5, y - 8.0 + t * (fall + 8.0)))
			front.draw_polyline(pts, Color(Color("8aa49d"), (0.07 + 0.10 * rnd(Vector2i(i, clock / 5))) * strong), 5.0 + 4.0 * rnd(Vector2i(i, 8)))
		for i in 12:                                  # foam where it lands
			var q := Vector2(lip.x * T + 6.0 + rnd(Vector2i(i, clock / 3)) * 46.0, y + fall - rnd(Vector2i(i, clock / 3), 1) * 12.0)
			front.draw_circle(q, 1.5 + 2.0 * rnd(Vector2i(i, 4)), Color(0.75, 0.82, 0.78, 0.5 * strong))


# ---------------------------------------------------------------- seen through the dark

## Where a sprite draws its picture. Turned round it stays there (it is the picture that turns), so its rim turns about
## this box's middle, not about the sprite's feet: else a foe that looks left is seen twice.
static func rim_box(s: AnimatedSprite2D, size: Vector2) -> Rect2:
	return Rect2(s.offset - (size / 2.0 if s.centered else Vector2.ZERO), size)


func _draw_rim() -> void:
	prize.draw_light(rim)
	if cave.light == null or cave.light.darkness() <= 0.0:
		return
	var pools: Array = cave.light.screen_pools()
	var xf: Transform2D = cave.map.get_global_transform_with_canvas()
	for cell: Vector2i in cave.chests:
		if not cave.chests[cell] and seen(_floor(cell)):
			var a := RIM * GloomLight.dark_share(xf * _floor(cell), pools)
			if a > 0.02:
				_chest(rim, cell, Color(0.85, 0.68, 0.5, a * 0.7))
	for m in cave.monsters.get_children():
		if m is CaveMonster and m.sprite and m.sprite.sprite_frames and seen(m.position, 160.0):
			var a := RIM * GloomLight.dark_share(xf * m.position, pools)
			var tex: Texture2D = m.sprite.sprite_frames.get_frame_texture(m.sprite.animation, m.sprite.frame)
			if a > 0.02 and tex:
				var box := rim_box(m.sprite, tex.get_size())
				var at: Vector2 = m.position - m.get_position_delta() * (1.0 - Engine.get_physics_interpolation_fraction())      # where it is shown, between two steps
				rim.draw_set_transform(at + m.sprite.position + Vector2(box.get_center().x, 0).rotated(m.sprite.rotation), m.sprite.rotation, Vector2(-1.0 if m.sprite.flip_h else 1.0, 1.0))
				rim.draw_texture_rect(tex, Rect2(Vector2(-box.size.x / 2.0, box.position.y), box.size), false, Color(m.sprite.modulate, a * 0.7))
				rim.draw_set_transform(Vector2.ZERO)
	for r in runs("^"):
		if not seen_run(r):
			continue
		var a := RIM * GloomLight.dark_share(xf * (_floor(r[0]) + Vector2(r[1] * T / 2.0, -10)), pools)
		if a > 0.02:
			_shards(rim, Color(1, 1, 1, a))
	for r in runs("s"):
		if not seen_run(r):
			continue
		var a := RIM * GloomLight.dark_share(xf * _floor(r[0]), pools)
		if a > 0.02:
			_sun_ore(rim, r[0], a * 0.7)
	for c in cave.caps:
		if not seen(_floor(c.cell), 160.0):
			continue
		var a := RIM * GloomLight.dark_share(xf * _floor(c.cell), pools)
		if a > 0.02:
			V3Light.draw_cap(self, rim, c, a * 0.6)
	for b in cave.roosts:
		if not seen(b.pos if b.state == V3Light.Roost.FLY else b.at(), 200.0):
			continue
		var a := RIM * GloomLight.dark_share(xf * (b.pos if b.state == V3Light.Roost.FLY else b.at()), pools)
		if a > 0.02:
			V3Light.draw_roost(self, rim, b, a * 0.6)
	cave.webs.draw_lines(self, rim, 0.3)
	if cave.guardian:
		cave.guardian.draw_rim(rim, GloomLight.dark_share(xf * cave.guardian.position, pools))
	for s in cave.stones:
		if not seen(s.position):
			continue
		var a := RIM * GloomLight.dark_share(xf * s.position, pools)
		if a > 0.02:
			_stone(rim, s, Color(1, 1, 1, a * 0.6))
