class_name StandIn
## A plain, clearly fake picture for a prop whose painted picture is not here (they are local art; the web build has
## none): a shape the size of the prop's .json with white stripes, like tools/make_placeholders.py draws. So whatever
## stops the hero can be seen.

const INK := Color8(24, 20, 28)
const STRIPE := 12                        # px between stripes
## The first row with a word that is in the prop's name gives its colour and shape; else a grey stone.
const LOOKS := [
	["tree pine oak willow", Color8(50, 92, 52), "tree"],
	["hut house cottage tower castle shrine fortress spire rooftops", Color8(120, 118, 128), "house"],
	["pole post pillar mast banner sword lantern signpost charm", Color8(92, 62, 40), "post"],
	["boardwalk dock fence cart log boat sled trap rack driftwood twigs root stump wheel tool", Color8(92, 62, 40), "box"],
	["bush fern grass reeds sedge tuft moss clover thistles leaves shrub thorn bramble heather lily flowers", Color8(50, 92, 52), "blob"],
	["puddle pool bubbles ice", Color8(54, 86, 92), "blob"],
	["lava fire brazier candle", Color8(240, 150, 40), "blob"],
]

static var _made := {}


## The stand-in of a prop with this .json (made once).
static func picture(name: String, meta: Dictionary) -> Texture2D:
	if not _made.has(name):
		_made[name] = ImageTexture.create_from_image(draw(name, Vector2i(int(meta.size[0]), int(meta.size[1]))))
	return _made[name]


static func draw(name: String, size: Vector2i) -> Image:
	var color := Color8(120, 118, 128)
	var shape := "blob"
	for look in LOOKS:
		if Array(look[0].split(" ")).any(func(word): return word in name):
			color = look[1]
			shape = look[2]
			break
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		var v := (y + 0.5) / size.y
		var half := 1.0                       # how wide this row is, as a share of the picture
		match shape:
			"tree":
				half = sqrt(maxf(0.0, 1.0 - pow(v / 0.35 - 1.0, 2.0))) if v < 0.68 else 0.0
				half = maxf(half, 0.16 if v > 0.5 else 0.0)
			"house":
				half = minf(1.0, v / 0.4)
			"post":
				half = 0.4
			"blob":
				half = sqrt(maxf(0.0, 1.0 - pow(v * 2.0 - 1.0, 2.0)))
		var w := maxi(2, roundi(half * size.x))
		var x := (size.x - w) / 2
		img.fill_rect(Rect2i(x, y, w, 1), INK)
		if y > 0 and y < size.y - 1 and w > 2:
			img.fill_rect(Rect2i(x + 1, y, w - 2, 1), color)
			for sx in range(x + 1 + posmod(-y - x, STRIPE), x + w - 2, STRIPE):
				img.fill_rect(Rect2i(sx, y, 2, 1), color.lerp(Color.WHITE, 0.35))
	return img
