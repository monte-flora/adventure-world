class_name CaveLayers
extends Node
## The optional layer system of a cave (caves/LAYERS.md): depth, natural outlines, set pieces, light and life.
##   levels/polish/<cave>/painted.webp    the flat painting, as before (it also hides the # F = tiles)
##   levels/polish/<cave>/scene.json      what to show instead of the flat painting, back to front
##   levels/polish/<cave>/layers/, pieces/   the pictures scene.json names (painted on this Mac, not in git)
## cave.gd calls CaveLayers.dress(self) once, at the end of build(). No scene.json, no painting, a picture
## of a layer missing or a scene made for another size of cave: nothing happens and the cave looks as before.
## Positions in scene.json are in squares (col, row; fractions allowed). Nothing here has collision.

const T := float(LevelFile.TILE)
const VIEW := CaveArt.VIEW
const FADE_ALPHA := 0.3                    # a front piece the Hero walks behind goes this see-through
const SOFT_STEPS := 6                      # of a melting edge
const NEAR := 1.35                         # how much faster the shapes close to the camera go by
const SHOW := 84.0                         # px of a low one over the foot of the screen: only its top, it must not hide his floor
const SHY := 90.0                          # a critter moves off when the Hero is this close (px)
## Drifting specks: kind -> [lifetime s, speed min, speed max, gravity, spread deg, size max, additive]
const MOTES := {
	"dust": [9.0, 2.0, 7.0, Vector2(0, -1), 180.0, 2.0, false],
	"firefly": [6.0, 5.0, 14.0, Vector2.ZERO, 180.0, 2.0, true],
	"ember": [3.5, 6.0, 16.0, Vector2(0, -14), 40.0, 2.0, true],
	"drip": [1.1, 0.0, 2.0, Vector2(0, 420), 5.0, 2.0, false],
}

var cave: CaveScene
var back := Node2D.new()                   # behind the blocks
var front := Node2D.new()                  # in front of the Hero
var clock := 0.0
var _scroll: Array = []                    # [node, base position, scroll, is a whole layer]
var _soft: Array = []                      # [Polygon2D, its corners, scroll]: far views whose edges melt ("soft")
var _sway: Array = []                      # [node, amplitude, speed, phase, kick]
const NONE := Vector2i(-1, -1)
var _dry: Array = []                       # pieces that are gone once the lake stands over them ("dry": a thread of water, whose foot is the lake then)
var _glow: Array = []                      # [node, alpha, flicker, phase, the lode it comes from]
var _fade: Array = []                      # front sprites that fade when the Hero is behind them
var _near: Array = []                      # [front sprite, its spot, bottom edge]: close to the camera, it hugs the edge of the screen
var _shy: Array = []                       # [node, home, run px, offset]
var _feet: Array = []                     # [foot, height] of every piece that stands, in px
var _tex := {}
var _dir := ""
var _material: Material
var _rock: Sprite2D
static var _spot: Texture2D
static var _beam: ImageTexture


## Adds the cave's layers if it has a scene. Returns the CaveLayers, or null when the cave has none.
static func dress(c: CaveScene) -> CaveLayers:
	if c.painting == null or c.file == "":
		return null
	var dir := (CaveArt.polish_root if CaveArt.polish_root != "" else Paths.level("polish")).path_join(c.file.get_file().get_basename())
	var path := dir.path_join("scene.json")
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or data.get("size", []) != [float(c.level.width), float(c.level.height)]:
		return null
	for l in data.get("layers", []):
		if not FileAccess.file_exists(dir.path_join(str(l.get("image", "")))):
			return null
	var out := CaveLayers.new()
	out.cave = c
	out._dir = dir
	out._build(data)
	return out


func _build(data: Dictionary) -> void:
	name = "CaveLayers"
	back.name = "layers_back"
	front.name = "layers_front"
	for n in cave.get_children():
		if n is GloomLight:
			_material = n.painted_material
	cave.painting.visible = false
	cave.parallax[3].visible = false
	cave.add_child(back)
	cave.move_child(back, cave.map.get_index())
	cave.add_child(front)
	cave.move_child(front, cave.parallax[3].get_index())
	for l in data.get("layers", []):
		if l.has("soft"):
			_soft_view(l)
			continue
		var s := _sprite(str(l["image"]), false)
		s.name = str(l["image"]).get_file().get_basename()
		var at := Vector2.ZERO
		if l.has("clip"):                              # a far view of one part of the cave: [col, row, col, row]
			var room := Control.new()
			room.clip_contents = true
			room.mouse_filter = Control.MOUSE_FILTER_IGNORE
			room.position = _px(l["clip"])
			room.size = _px([l["clip"][2], l["clip"][3]]) - room.position
			room.add_child(s)
			_group(l).add_child(room)
			at = -room.position
		else:
			_group(l).add_child(s)
		if float(l.get("scroll", 1.0)) == 1.0 and _group(l) == back:
			_rock = s                                     # the last one: the rock. Set pieces go under its edge
		if float(l.get("scroll", 1.0)) != 1.0:
			_scroll.append([s, at, float(l["scroll"]), true])
	for p in data.get("pieces", []):
		_piece(p)
	for r in data.get("lines", []):                  # a rope, a chain: "from", "to", color, width
		var line := Line2D.new()
		line.points = PackedVector2Array([_px(r["from"]), _px(r["to"])])
		line.width = float(r.get("width", 2.0))
		line.default_color = Color(str(r.get("color", "8a6a3a")))
		line.material = _material
		_group(r).add_child(line)
	for g in data.get("lights", []):
		_light(g)
	for b in data.get("shafts", []):
		_shaft(b)
	for m in data.get("motes", []):
		_motes(m)
	cave.add_child(self)
	_process(0.0)


## Does a standing piece (a stump, a stake) reach up to a shelf that lies at `at`, `wide` px long?
func stump_under(at: Vector2, wide: float) -> bool:
	return _feet.any(func(f): return f[0].x > at.x - 10.0 and f[0].x < at.x + wide + 10.0 and f[0].y > at.y and f[0].y - f[1] < at.y + 20.0)


## A far view of one part of the cave whose edges lie in open air: "soft" [left, top, right, bottom], in squares. It comes
## up out of the layer behind it from that far outside its clip's edge to that far inside (0: a hard edge, in rock).
## The band stays where it is in the cave while the picture slides under it: a mesh whose corners carry the alpha.
func _soft_view(l: Dictionary) -> void:
	var box := [_px(l["clip"]), _px([l["clip"][2], l["clip"][3]])]
	var lines := [[], []]                            # [place, alpha] across and down
	for i in 2:
		var a: float = float(l["soft"][i]) * T
		var b: float = float(l["soft"][i + 2]) * T
		for k in SOFT_STEPS + 1:
			var q := k / float(SOFT_STEPS)
			if a > 0.0 or k == 0:
				lines[i].append([box[0][i] - a + 2.0 * a * q, smoothstep(0.0, 1.0, q) if a > 0.0 else 1.0])
		for k in SOFT_STEPS + 1:
			var q := k / float(SOFT_STEPS)
			if b > 0.0 or k == 0:
				lines[i].append([box[1][i] - b + 2.0 * b * q, smoothstep(1.0, 0.0, q) if b > 0.0 else 1.0])
	var p := Polygon2D.new()
	var corners := PackedVector2Array()
	var colors := PackedColorArray()
	var faces := []
	var wide: int = lines[0].size()
	for y in lines[1].size():
		for x in wide:
			corners.append(Vector2(lines[0][x][0], lines[1][y][0]))
			colors.append(Color(1, 1, 1, lines[0][x][1] * lines[1][y][1]))
			if x > 0 and y > 0:
				var n: int = y * wide + x
				faces.append(PackedInt32Array([n - wide - 1, n - wide, n, n - 1]))
	p.name = str(l["image"]).get_file().get_basename()
	p.texture = _texture(str(l["image"]))
	p.material = _material
	p.polygon = corners
	p.uv = corners
	p.vertex_colors = colors
	p.polygons = faces
	_group(l).add_child(p)
	_soft.append([p, Rect2(corners[0], corners[-1] - corners[0]), float(l.get("scroll", 1.0))])


func _group(d: Dictionary) -> Node2D:
	return front if d.get("z", "back") == "front" else back


func _px(v) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) * T


func _texture(file: String) -> Texture2D:
	if not _tex.has(file):
		var bytes := FileAccess.get_file_as_bytes(_dir.path_join(file))
		var img := Image.new()
		var err: Error = ERR_FILE_NOT_FOUND if bytes.is_empty() else \
			img.load_webp_from_buffer(bytes) if file.ends_with(".webp") else img.load_png_from_buffer(bytes)
		_tex[file] = ImageTexture.create_from_image(img) if err == OK and not img.is_empty() else null
	return _tex[file]


func _sprite(file: String, centered: bool) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _texture(file)
	s.centered = centered
	s.material = _material
	return s


## A set piece. "at": where its bottom middle stands ("hang": yes = its top middle hangs there). It is drawn
## behind the rock ("over": yes = on top of it).
## scale, flip, alpha, z: back | front, scroll (not 1: it slides against the cave as you walk),
## sway (radians; it swings from "at"), brush (a sway that the Hero's passing kicks), fade (front pieces:
## see-through while the Hero is behind; on by default), shy (px a little creature moves off when you come near).
func _piece(p: Dictionary) -> void:
	var tex := _texture(str(p.get("image", "")))
	if tex == null:
		return                                        # a picture not painted yet: skip it
	var s := _sprite(str(p["image"]), false)
	var size := tex.get_size()
	var hang: bool = p.get("hang", false)
	s.offset = Vector2(-size.x / 2.0, 0.0 if hang else -size.y)
	s.position = _px(p["at"])
	s.scale = Vector2.ONE * float(p.get("scale", 1.0))
	s.flip_h = p.get("flip", false)
	if not hang and not p.has("edge") and float(p.get("scroll", 1.0)) == 1.0:      # a shape far off or close to the camera holds nothing up
		_feet.append([s.position, size.y * s.scale.y])
	s.modulate.a = float(p.get("alpha", 1.0))
	if p.get("dry", false):
		_dry.append(s)
		var splash := Splash.new()
		splash.position = s.position
		splash.visible = false
		s.set_meta("splash", splash)
		front.add_child(splash)
	_group(p).add_child(s)
	if _rock and _group(p) == back and not p.get("over", false):
		back.move_child(s, _rock.get_index())         # behind the rock: a root hangs out of it, a barrel stands in the moss
	if p.has("edge"):                              # "top" or "bottom" of the screen: near "at" only
		_near.append([s, s.position, p["edge"] == "bottom"])
		return
	var scroll := float(p.get("scroll", 1.0))
	if scroll != 1.0:
		_scroll.append([s, s.position, scroll, false])
	if p.has("sway"):
		_sway.append([s, float(p["sway"]), float(p.get("speed", 1.0)), s.position.x * 0.013, 0.0, p.get("brush", false)])
	if p.has("shy"):
		_shy.append([s, s.position, float(p["shy"]), 0.0])
	elif p.get("z", "back") == "front" and p.get("fade", true):
		_fade.append(s)


## A pool of light: "at", radius (squares), color, alpha, flicker (0..1), z, "of" [col, row]: the lode it comes from (it goes when that is taken).
func _light(g: Dictionary) -> void:
	if _spot == null:
		_spot = _gradient(GradientTexture2D.FILL_RADIAL, Vector2(0.5, 0.5), Vector2(1.0, 0.5))
	var s := _add_glow(_spot, g)
	s.centered = true
	s.scale = Vector2.ONE * float(g.get("radius", 3.0)) * T * 2.0 / 64.0


## A shaft of light falling from "at" (its top middle): size [w, h] in squares, color, alpha, flicker.
func _shaft(b: Dictionary) -> void:
	if _beam == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)      # soft on both sides, with paler rays in it, gone at its foot
		for y in 64:
			for x in 64:
				var side := sin(PI * (x + 0.5) / 64.0)
				var rays := 0.72 + 0.28 * sin(x * 0.55) * sin(x * 0.21 + 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, side * side * rays * smoothstep(0.0, 0.12, y / 63.0) * (1.0 - smoothstep(0.35, 1.0, y / 63.0))))
		_beam = ImageTexture.create_from_image(img)
	var s := _add_glow(_beam, b)
	s.centered = false
	s.offset = Vector2(-32.0, 0.0)
	s.scale = _px(b.get("size", [2, 6])) / 64.0
	s.skew = float(b.get("lean", 0.0))


func _add_glow(tex: Texture2D, d: Dictionary) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = _px(d["at"])
	s.modulate = Color(str(d.get("color", "f7c64a")))
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	_group(d).add_child(s)
	_glow.append([s, float(d.get("alpha", 0.5)), float(d.get("flicker", 0.0)), s.position.x * 0.07, Vector2i(d["of"][0], d["of"][1]) if d.has("of") else NONE])
	return s


static func _gradient(fill: int, from: Vector2, to: Vector2) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45 if fill == GradientTexture2D.FILL_RADIAL else 0.75, Color(1, 1, 1, 0.38 if fill == GradientTexture2D.FILL_RADIAL else 0.6))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = fill
	t.fill_from = from
	t.fill_to = to
	return t


## Drifting specks in "rect" [col, row, w, h]: kind (MOTES), count, color, alpha, z.
func _motes(m: Dictionary) -> void:
	var k: Array = MOTES.get(str(m.get("kind", "dust")), MOTES["dust"])
	var r: Array = m["rect"]
	var p := CPUParticles2D.new()
	p.position = (_px(r) + _px([r[0] + r[2], r[1] + r[3]])) / 2.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = _px([r[2], r[3]]) / 2.0
	p.amount = int(m.get("count", 20))
	p.lifetime = k[0]
	p.preprocess = k[0]
	p.randomness = 1.0
	p.lifetime_randomness = 0.4
	p.initial_velocity_min = k[1]
	p.initial_velocity_max = k[2]
	p.gravity = k[3]
	p.direction = Vector2.UP if k[3].y <= 0.0 else Vector2.DOWN
	p.spread = k[4]
	p.scale_amount_min = 1.0
	p.scale_amount_max = k[5]
	var c := Color(str(m.get("color", "fff2a8")))
	var ramp := Gradient.new()
	ramp.set_color(0, Color(c, 0.0))
	ramp.set_color(1, Color(c, 0.0))
	ramp.add_point(0.25, Color(c, float(m.get("alpha", 0.7))))
	ramp.add_point(0.75, Color(c, float(m.get("alpha", 0.7))))
	p.color_ramp = ramp
	if k[6]:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = mat
	_group(m).add_child(p)


func _process(dt: float) -> void:
	clock += dt
	var mid := cave.cam.get_screen_center_position() if cave.cam else VIEW / 2.0
	for s in _scroll:                               # parallax: a whole layer hangs on the view's corner
		var from: Vector2 = mid - VIEW / 2.0 if s[3] else mid - s[1]
		s[0].position = (s[1] + from * (1.0 - s[2])).round()
	for s in _soft:                                 # the same slide, in the mesh's picture: its corners stay
		s[0].visible = s[1].intersects(Rect2(mid - VIEW / 2.0, VIEW).grow(T))
		if s[0].visible:
			s[0].texture_offset = -((mid - VIEW / 2.0) * (1.0 - s[2])).round()
	var hero: Rect2 = cave.hero.rect() if cave.hero else Rect2()
	var moving: bool = cave.hero != null and cave.hero.velocity.length() > 30.0
	for s in _sway:
		var n: Sprite2D = s[0]
		if s[5] and moving and _rect(n).intersects(hero):
			s[4] = clampf(s[4] + signf(cave.hero.velocity.x) * 0.5 * dt * 8.0, -0.5, 0.5)
		s[4] = lerpf(s[4], 0.0, minf(1.0, dt * 2.5))
		n.rotation = s[1] * sin(clock * s[2] + s[3]) + s[4] * (1.0 if n.offset.y == 0.0 else -1.0)
	for g in _glow:
		var f: float = 1.0 - g[2] * (0.5 + 0.35 * sin(clock * 9.0 + g[3]) + 0.15 * sin(clock * 23.0 + g[3] * 3.0))
		var was: float = g[0].modulate.a
		g[0].modulate.a = g[1] * f if g[4] == NONE or cave.letter(g[4]) == "*" else move_toward(g[0].modulate.a, 0.0, dt)
		if cave is CaveV3 and not cave.marks.is_empty() and _under(g[0].position):      # a light on the old bed goes out as the lake comes over it
			g[0].modulate.a = move_toward(was, 0.0, dt)
	for n in _dry:
		n.visible = not _under(n.position + Vector2(0, 32))
		n.get_meta("splash").visible = not n.visible
	for n in _near:                                 # sideways it slides faster than the cave; up and down it keeps to its edge, and goes as he leaves its height
		var s: Sprite2D = n[0]
		var off: float = n[1].y - mid.y
		var a := clampf(1.7 - absf(off) / (7.0 * T), 0.0, 1.0)
		s.visible = a > 0.0 and absf(n[1].x - mid.x) * NEAR < VIEW.x
		if not s.visible:
			continue
		off *= 0.3
		s.position = Vector2(mid.x + (n[1].x - mid.x) * NEAR, mid.y + (VIEW.y / 2.0 + maxf(20.0, s.texture.get_height() * s.scale.y - SHOW) + maxf(0.0, off) if n[2] else -VIEW.y / 2.0 + minf(0.0, off)))
		if _rect(s).grow(-16.0).intersects(hero):
			a *= FADE_ALPHA
		s.self_modulate.a = move_toward(s.self_modulate.a, a, dt * 3.0)
	for n: Sprite2D in _fade:
		var want := FADE_ALPHA if _rect(n).grow(-4.0).intersects(hero) else 1.0
		n.self_modulate.a = move_toward(n.self_modulate.a, want, dt * 4.0)
	for c in _shy:                                  # a little creature: off it goes, back when you have gone
		var n: Sprite2D = c[0]
		var away: float = c[1].x - (hero.get_center().x if cave.hero else -9999.0)
		var near: bool = absf(away) < SHY and absf(c[1].y - hero.get_center().y) < SHY
		var want: float = signf(away) * c[2] if near else 0.0
		if want != 0.0:
			n.flip_h = want < 0.0
		c[3] = move_toward(c[3], want, dt * (140.0 if near else 30.0))
		var hop: float = absf(sin(c[3] * 0.2)) * 5.0 if c[3] != want else 0.0
		n.position = c[1] + Vector2(c[3], -hop)
		n.modulate.a = clampf(1.0 - absf(c[3]) / maxf(c[2], 1.0) * 0.8, 0.0, 1.0)


func _under(at: Vector2) -> bool:
	return cave is CaveV3 and cave.water.has(cave.cell_of(at))


func _rect(n: Sprite2D) -> Rect2:
	return Rect2(n.position + n.offset * n.scale, n.texture.get_size() * n.scale)


## Where falling water meets a lake: rings that widen and a few drops thrown up.
class Splash extends Node2D:
	const WATER := Color("a8c0c0")
	var t := 0.0

	func _process(dt: float) -> void:
		t += dt
		if visible:
			queue_redraw()

	func _draw() -> void:
		for i in 3:
			var k := fposmod(t * 0.7 + i / 3.0, 1.0)
			draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.22))
			draw_arc(Vector2.ZERO, 4.0 + k * 26.0, 0.0, TAU, 20, Color(WATER, 0.5 * (1.0 - k)), 2.0)
		draw_set_transform(Vector2.ZERO)
		for i in 6:
			var beat := t * 2.1 + i * 0.37
			var k := fposmod(beat, 1.0)
			var way := sin(floorf(beat) * 12.9 + i * 4.1)
			draw_circle(Vector2(way * 13.0 * k, 2.0 - 40.0 * k * (1.0 - k) * (0.6 + 0.4 * absf(way))), 1.3, Color(WATER, 0.7 * (1.0 - k)))
