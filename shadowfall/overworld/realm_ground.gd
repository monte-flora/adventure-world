class_name RealmGround
extends Sprite2D
## The painted ground under lands whose file says `ground: painted`: realm/ground/ textures picked
## square by square from the level letters (realm_ground.gdshader), crisp wobbly edges with a thin
## dark rim on the lower ground, walls drawn as raised cliffs, no seams between screens (one quad for the whole realm). Squares of other lands, and materials whose
## texture is missing, are see-through: today's tiles (RealmTiles) show there.

const TILE := LevelFile.TILE
## The ground roles a square can have (role_at). Each is the shared texture of that name; a land's
## `paint: <role> <texture>` line swaps in its own (`paint: grass wintermarch_ground_snow`).
const MATERIALS := ["grass", "dirt_road", "cobblestone", "mud", "shallow_water", "rocky_ground",
	"cliff", "deep_water", "forest_floor", "ice"]
## A role whose texture is missing borrows this one (then grass).
const FALLBACK := {"cliff": "rocky_ground", "deep_water": "shallow_water", "forest_floor": "grass",
	"ice": "rocky_ground"}
const WATER := ["shallow_water", "deep_water"]   # these ripple (the shader moves them with TIME)
const DIR := "res://realm/ground/"
const VILLAGE_COBBLES := 5.0          # squares from a village's middle where the road is cobbled
## Red-brown earth turns pink under the dusk's violet (RealmLight.TINT), so these textures are drawn browner: less blue.
const EARTH := {"dirt_road": Color(1.0, 0.95, 0.8), "weepingwold_ground_leaf_litter": Color(0.94, 0.98, 0.76),
	"cinder_wastes_ground_trail": Color(0.98, 0.95, 0.8)}
const MAX_TEXTURES := 48              # the size of the shader's `earth` list
const VARIANTS := 3                   # atlas columns: each texture's variants (<name>.png, <name>_2.png, <name>_3.png)
## How high each role lies: where two grounds meet, the lower one gets the dark rim (the same height: none).
const RANK := {"deep_water": 0, "shallow_water": 1, "mud": 2, "ice": 2, "dirt_road": 3, "cobblestone": 4,
	"rocky_ground": 5, "grass": 6, "forest_floor": 6, "cliff": 7}
const CHUNK := 2.0                    # px: an edge is made of blocks this size (the shader's `chunk`)
const RIM := 0.74                     # the lower ground's brightness in the rim (the shader's `rim`)
const WOBBLE := 0.35                  # squares the noise moves an edge (the shader's `wobble`)
const VARY := 150.0                   # px across a patch of one variant (the shader mixes them: no repeat shows)

var world: WorldMap
var have := {}                        # texture name -> its index in the atlas (1..)
var map_image: Image
var atlas_image: Image


func _init(w: WorldMap) -> void:
	world = w
	name = "PaintedGround"
	centered = false
	scale = Vector2(TILE, TILE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Builds the material map and atlas. False (and nothing drawn) when no land asks for it or the
## grass texture is missing.
func build() -> bool:
	var lands := []
	for id in world.lands:
		if world.lands[id].get("ground", "") == "painted":
			lands.append(id)
	if lands.is_empty() or not ResourceLoader.exists(DIR + "grass.png"):
		return false
	var villages := _villages()
	var names := {}                       # (land, role) texture picks, so each square is one lookup
	var cell_tex := {}
	var cell_rank := {}
	var water := {}
	for r in world.size.y:
		for c in world.size.x:
			var p := Vector2i(c, r)
			var id := world.land(p)
			if id == "" and RealmTiles.SEA_LAND in lands:
				id = RealmTiles.SEA_LAND            # the open sea is the Mere's water
			if id in lands:
				var role := role_at(p, villages)
				var key := id + ":" + role
				if not names.has(key):
					names[key] = texture_for(id, role)
				cell_tex[p] = names[key]
				cell_rank[p] = (RANK[role] + 1) * 20
				if role in WATER:
					water[names[key]] = true
	var order: Array = []                 # still ground first, then water (the shader ripples from water_first)
	for t in names.values():
		if not water.has(t) and t not in order:
			order.append(t)
	var water_first := order.size() + 1
	for t in names.values():
		if water.has(t) and t not in order:
			order.append(t)
	var size := 256
	atlas_image = Image.create(size * VARIANTS, size * order.size(), false, Image.FORMAT_RGBA8)    # a row per texture
	for i in order.size():
		for v in VARIANTS:
			var file: String = DIR + order[i] + ("" if v == 0 else "_%d" % (v + 1)) + ".png"
			if not ResourceLoader.exists(file):
				file = DIR + order[i] + ".png"               # no such variant: the first one again
			var img: Image = (load(file) as Texture2D).get_image()
			img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			atlas_image.blit_rect(img, Rect2i(0, 0, size, size), Vector2i(v, i) * size)
		have[order[i]] = i + 1
	map_image = Image.create(world.size.x, world.size.y, false, Image.FORMAT_RGB8)     # r: the texture, g: 1 = a cliff top, less = a land border (RealmBorders.MARK), b: its height (RANK)
	for p in cell_tex:
		map_image.set_pixelv(p, Color8(have[cell_tex[p]], 255 if is_cliff(p) else RealmBorders.mark(world, p), cell_rank[p]))
	texture = ImageTexture.create_from_image(map_image)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://overworld/realm_ground.gdshader")
	mat.set_shader_parameter("atlas", ImageTexture.create_from_image(atlas_image))
	mat.set_shader_parameter("count", order.size())
	var earth := PackedVector3Array()
	for i in MAX_TEXTURES:
		var e: Color = EARTH.get(order[i], Color.WHITE) if i < order.size() else Color.WHITE
		earth.append(Vector3(e.r, e.g, e.b))
	mat.set_shader_parameter("earth", earth)
	mat.set_shader_parameter("vary", VARY)
	mat.set_shader_parameter("chunk", CHUNK)
	mat.set_shader_parameter("rim", RIM)
	mat.set_shader_parameter("wobble", WOBBLE)
	mat.set_shader_parameter("water_first", water_first)
	mat.set_shader_parameter("tex_size", float(size))
	mat.set_shader_parameter("tile", float(TILE))
	material = mat
	return true


## Is p a wall square (X, not a gate rock)? The shader draws a rock face under its south edge, so
## walls read as one raised cliff that joins up, not as a row of stamps.
func is_cliff(p: Vector2i) -> bool:
	return world.at(p) == "X" and not world.gates.has(p) and RealmBorders.of(world, p).is_empty()


## The texture a land draws a role with: its `paint:` pick, else the shared one, else the fallback.
func texture_for(land_id: String, role: String) -> String:
	for line in world.lands[land_id].get("paint", []):
		var parts: PackedStringArray = line.split(" ", false)
		if parts.size() == 2 and parts[0] == role and ResourceLoader.exists(DIR + parts[1] + ".png"):
			return parts[1]
	if role == "forest_floor" and land_id != "emberhold":          # a land with its own grass has it under its trees too
		var own := texture_for(land_id, "grass")
		if own != "grass":
			return own
	if ResourceLoader.exists(DIR + role + ".png"):
		return role
	return texture_for(land_id, FALLBACK[role]) if FALLBACK.has(role) else "grass"


## Which ground role a square gets from its letter.
func role_at(p: Vector2i, villages: Array = []) -> String:
	var ch := world.at(p)
	var border := RealmBorders.role(world, p)
	if border != "":
		return border
	if ch in "R#":
		for v in villages:
			if (Vector2(p) - v).length() <= VILLAGE_COBBLES:
				return "cobblestone"
		return "dirt_road"
	if ch == "X":
		return "rocky_ground" if world.gates.has(p) else "cliff"
	if ch in "YOK":
		return "rocky_ground"
	if ch in "W~=.":
		for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0),
				Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
			if world.at(p + d) not in "W~=." and world.cells.has(p + d):
				return "shallow_water"          # the shore
		return "deep_water"
	if ch == "I":
		return "ice"
	if ch == "B" or WorldMap.realm_id(world.land(p)) == "mirefen":
		return "mud"
	if ch == "F":
		return "forest_floor"
	return "grass"


## The texture a square is drawn with (the land's pick for its role).
func material_at(p: Vector2i, villages: Array = []) -> String:
	var id := world.land(p) if world.land(p) != "" else RealmTiles.SEA_LAND
	return texture_for(id, role_at(p, villages)) if world.lands.has(id) else ""


## The middles of every land's `village:` squares, in realm squares.
func _villages() -> Array:
	var out := []
	for id in world.lands:
		var f: String = world.lands[id].file
		if f == "":
			continue
		var lf := LevelFile.load_file(Paths.level(f))
		for v in lf.all("village"):
			var parts := v.split(" ", false)
			if parts.size() >= 3:
				out.append(Vector2(world.lands[id].rect.position) + Vector2(float(parts[-1]), float(parts[-2])))
	return out


## The shader's colour at realm pixel px at gloom `stage`, worked out on the CPU (tests check seams
## and the gloom with it). Keep in step with realm_ground.gdshader.
func color_at(px: Vector2, stage := 0) -> Color:
	px = px.floor()
	var pb := (px / CHUNK).floor() * CHUNK + Vector2(CHUNK, CHUNK) * 0.5
	var t := _map_of(pb)
	var m := roundi(t.r * 255.0)
	var col := _variants_at(m, px) if m > 0 else Color(0, 0, 0, 0)    # the still frame: no water ripple and no cliff face here
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if _map_of(pb + d * CHUNK).b > t.b + 0.01:                   # a higher ground beside it: the rim
			col = Color(col.r * RIM, col.g * RIM, col.b * RIM, col.a)
			break
	return PaintedGloom.grade(col, stage)


## The map texel of the square pixel block pb shows (the shader's map_of: the noise pushes the edges about).
func _map_of(pb: Vector2) -> Color:
	var n := Vector2(_noise(pb / 23.0), _noise(pb / 23.0 + Vector2(17.3, 17.3))) - Vector2(0.5, 0.5)
	var n2 := Vector2(_noise(pb / 7.0 + Vector2(3.1, 3.1)), _noise(pb / 7.0 + Vector2(9.7, 9.7))) - Vector2(0.5, 0.5)
	var q := pb / TILE + (n * 2.0 + n2 * 0.6) * WOBBLE
	return map_image.get_pixelv(Vector2i(q.floor()).clamp(Vector2i.ZERO, map_image.get_size() - Vector2i.ONE))


## Texture m's colour at px: one of its 3 variants, in big crisp-edged patches (the shader's tex_at).
func _variants_at(m: int, px: Vector2) -> Color:
	var pb := (px / CHUNK).floor() * CHUNK
	var rag := (_noise(pb / 5.0 + Vector2(5.3, 5.3)) - 0.5) * 0.1
	var na := _noise(pb / VARY + Vector2(m * 7.1, m * 7.1)) + rag
	var nb := _noise(pb / VARY + Vector2(m * 3.7 + 40.0, m * 3.7 + 40.0)) + rag
	var v := 2 if nb > 0.62 else (1 if na > 0.5 else 0)
	var t := Vector2i(int(fposmod(px.x + v * 97.0, 256.0)), int(fposmod(px.y + v * 53.0, 256.0))) + Vector2i(v, m - 1) * 256
	return atlas_image.get_pixelv(t) * EARTH.get(have.find_key(m), Color.WHITE)


static func _hash(p: Vector2) -> float:
	var v := sin(p.dot(Vector2(127.1, 311.7))) * 43758.5453
	return v - floorf(v)


static func _noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3, 3) - 2.0 * f)
	return lerpf(lerpf(_hash(i), _hash(i + Vector2(1, 0)), u.x), lerpf(_hash(i + Vector2(0, 1)), _hash(i + Vector2(1, 1)), u.x), u.y)
