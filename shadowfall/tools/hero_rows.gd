class_name HeroRows
## The hero in the Gemini style everywhere (`pixi run import-hero-side`; art/gemini/README.txt):
##   cave hero  art/sheets/hero_side.png, every row, from the Gemini side pictures (art/gemini/in/hero_*)
##              and the poses Gemini has no picture of, made on this Mac (art/gemini/local/hero_side_*.png,
##              `pixi run local-hero`); a row whose pictures are missing keeps the drawn frames
##              (art/sheets/candidates/hero_side_drawn.png, saved the first time).
##   map hero   the rows of art/sheets/hero_top.png no Gemini picture is right for (walk_down, roll_*,
##              hurt): written as candidates/hero_top_<anim>.png, then CharImport.write_hero rebuilds the sheet.
## Both .json files are kept as they are. A row is a recipe (SIDE, TOP): a picture cut into its figures,
## all scaled by one factor (the shortest figure gets `h` pixels), stood on the cell's origin, then each
## frame's steps (shift, squash, turn, mirror, white flash, gold blade, a drawn frame) in cell pixels.

const IN := "res://art/gemini/in/"
const LOCAL := "res://art/gemini/local/"
const SIDE_PNG := "res://art/sheets/hero_side.png"
const SIDE_DRAWN := "res://art/sheets/candidates/hero_side_drawn.png"
const EXTS := ["png", "jpg", "jpeg", "webp"]
const WHITE := Color("f4f1ea")                 # the hurt flash (palette light1)
const GOLD := [Color("7a4a12"), Color("e0a030"), Color("ffe08a")]   # Sunfang's blade, dark to bright
const RIM := Color("0b0a12")                   # 1-px outline so he reads on dark cave paintings (palette ink0)

## The cave hero (hero_side, faces right). Frame: a figure number, or {f, dy, dx, sx, sy, rot, pivot ("feet"
## or "mid"), mirror, white, gold, from (an earlier row), drawn (that frame of the drawn row)}.
const SIDE := {
	"idle": {"pic": "hero_idle_side", "n": 4, "flip": true, "frames": [0, 1, 2, 3]},
	"run": {"pic": "hero_walk_side", "n": 4, "flip": true,
		"frames": [{"f": 0, "rot": 4}, {"f": 0, "rot": 4, "dy": -1}, {"f": 1, "rot": 4}, {"f": 2, "rot": 4}, {"f": 2, "rot": 4, "dy": -1}, {"f": 3, "rot": 4}]},
	"fall": {"pic": "hero_side_fall", "n": 1, "h": 54, "frames": [0, {"f": 0, "dy": -1}]},
	"jump": {"pic": "hero_side_jump", "n": 1, "h": 52, "frames": [{"f": 0, "sx": 0.94, "sy": 1.05}, 0, {"from": "fall", "f": 0}]},
	"land": {"pic": "hero_side_land", "n": 1, "h": 44, "frames": [0, {"from": "idle", "f": 0, "sx": 1.05, "sy": 0.94}]},
	"attack": {"pic": "hero_attack_side", "n": 3, "frames": [0, 1, 2, 2]},
	"air_attack": {"pic": "hero_attack_side", "n": 3, "frames": [0, 1, 2]},
	"pogo": {"pic": "hero_side_pogo", "n": 1, "h": 56, "frames": [0, {"f": 0, "dy": 2}]},
	"attack_sunfang": {"pic": "hero_attack_side_sunfang", "n": 3, "frames": [0, 1, 2, 2]},
	"air_attack_sunfang": {"pic": "hero_attack_side_sunfang", "n": 3, "frames": [0, 1, 2]},
	"pogo_sunfang": {"pic": "hero_side_pogo", "n": 1, "h": 56, "frames": [{"f": 0, "gold": true}, {"f": 0, "dy": 2, "gold": true}]},
	"climb": {"pic": "hero_walk_up", "n": 4, "frames": [0, {"f": 1, "dy": -1}, 2, {"f": 3, "dy": -1}]},   # Gemini's back view (the model draws its own ladder)
	"wall_slide": {"pic": "hero_side_wall_slide", "n": 1, "h": 52, "frames": [0]},
	"dash": {"pic": "hero_side_dash", "n": 1, "h": 46, "frames": [{"f": 0, "dx": -2}, 0, {"f": 0, "dx": 1}]},
	"swim": {"pic": "hero_side_swim", "n": 1, "h": 26, "frames": [{"f": 0, "dy": -1}, 0, {"f": 0, "dy": 1}, 0]},
	"lantern_raise": {"pic": "hero_lantern_raise", "n": 3, "frames": [0, 1, 2]},
	"crawl": {"pic": "hero_side_crawl", "n": 1, "h": 28, "frames": [0, {"f": 0, "dx": 1, "dy": -1}, {"f": 0, "dx": 2}, {"f": 0, "dx": 1, "dy": -1}]},
	"hurt": {"pic": "hero_side_hurt", "n": 1, "h": 54, "frames": [{"f": 0, "white": true}, 0]},
	"death": {"pic": "hero_side_death", "n": 1, "h": 40,
		"frames": [{"from": "hurt", "f": 1}, 0, {"drawn": 2}, {"drawn": 3}, {"drawn": 4}, {"drawn": 5}]},
}

## The map hero's rows that are made here (hero_top; side rows face right, as there).
const TOP := {
	"walk_down": {"pic": "hero_top_walk_down", "n": 4, "h": 50, "frames": [0, 1, 2, 3]},
	"roll_side": {"pic": "hero_top_roll", "n": 1, "h": 34,
		"frames": [{"f": 0, "dy": -6}, {"f": 0, "dy": -6, "rot": 90, "pivot": "mid"}, {"f": 0, "dy": -6, "rot": 180, "pivot": "mid"}, {"f": 0, "dy": -6, "rot": 270, "pivot": "mid"}]},
	"roll_down": {"pic": "hero_top_roll", "n": 1, "h": 34,
		"frames": [{"f": 0, "dy": -6}, {"f": 0, "dy": -6, "rot": 90, "pivot": "mid"}, {"f": 0, "dy": -6, "rot": 180, "pivot": "mid"}, {"f": 0, "dy": -6, "rot": 270, "pivot": "mid"}]},
	"roll_up": {"pic": "hero_top_roll", "n": 1, "h": 34,
		"frames": [{"f": 0, "dy": -6, "mirror": true}, {"f": 0, "dy": -6, "rot": -90, "pivot": "mid", "mirror": true}, {"f": 0, "dy": -6, "rot": 180, "pivot": "mid", "mirror": true}, {"f": 0, "dy": -6, "rot": 90, "pivot": "mid", "mirror": true}]},
	"hurt": {"pic": "hero_idle_down", "n": 4, "h": 50, "frames": [{"f": 0, "white": true}, {"f": 0, "rot": -8, "dy": -1}]},
}


## The picture called `name`: art/gemini/local/ first (made on this Mac), then art/gemini/in/. "" if none.
static func find(name: String) -> String:
	for dir in [LOCAL, IN]:
		for e in EXTS:
			var p := ProjectSettings.globalize_path(dir + name + "." + e)
			if FileAccess.file_exists(p):
				return p
	return ""


## Shrinks by `s` (< 1) the pixel-art way: premultiplied (no magenta fringe), halved by box filter while
## more than 2x too big (no shimmer), then cubic to the size; alpha ends hard (0 or 1).
static func shrink(img: Image, s: float) -> Image:
	var w := maxi(1, roundi(img.get_width() * s))
	var h := maxi(1, roundi(img.get_height() * s))
	var pm := img.duplicate() as Image
	pm.convert(Image.FORMAT_RGBA8)
	for y in pm.get_height():
		for x in pm.get_width():
			var c := pm.get_pixel(x, y)
			pm.set_pixel(x, y, Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a))
	while pm.get_width() >= 2 * w * 2 and pm.get_height() >= 2 * h * 2:
		pm.shrink_x2()
	pm.resize(w, h, Image.INTERPOLATE_CUBIC)
	for y in h:
		for x in w:
			var c := pm.get_pixel(x, y)
			if c.a < 0.5:
				pm.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				pm.set_pixel(x, y, Color(clampf(c.r / c.a, 0, 1), clampf(c.g / c.a, 0, 1), clampf(c.b / c.a, 0, 1), 1.0))
	return pm


## A keyed-out picture's `n` figures, one scale for all (the shortest gets `h` pixels), mirrored if `flip`.
static func cut(img: Image, n: int, h: int, flip := false) -> Array[Image]:
	var figs := CharImport.figures(img, n)
	var out: Array[Image] = []
	if figs.is_empty():
		return out
	var low := figs[0].get_height()
	for f in figs:
		low = mini(low, f.get_height())
	var s := float(h) / low
	for f in figs:
		var g := drop_specks(shrink(f, s))
		if flip:
			g.flip_x()
		out.append(g)
	return out


## The figure without stray bits (a piece of the next frame's swing): every separate blob (touching
## pixels, corners too) with under `share` of the pixels goes.
static func drop_specks(img: Image, share := 0.02) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var blobs: Array[PackedInt32Array] = []
	var total := 0
	for i in w * h:
		if seen[i] or img.get_pixel(i % w, i / w).a <= 0.5:
			continue
		var blob := PackedInt32Array([i])
		seen[i] = 1
		var k := 0
		while k < blob.size():
			var j := blob[k]
			k += 1
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var x: int = j % w + dx
					var y: int = j / w + dy
					if x >= 0 and y >= 0 and x < w and y < h and not seen[y * w + x] and img.get_pixel(x, y).a > 0.5:
						seen[y * w + x] = 1
						blob.append(y * w + x)
		blobs.append(blob)
		total += blob.size()
	var out := img.duplicate() as Image
	for blob in blobs:
		if blob.size() < total * share:
			for j in blob:
				out.set_pixel(j % w, j / w, Color(0, 0, 0, 0))
	return out


## The middle of a figure's pixels (x), so a sword or cloak sticking out doesn't push him off centre.
static func middle_x(img: Image) -> float:
	var sum := 0.0
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				sum += x
				n += 1
	return sum / n if n > 0 else img.get_width() / 2.0


## A cell with `fig` stood on `origin` (its middle over origin.x, its bottom on origin.y).
static func place(fig: Image, cell: Vector2i, origin: Vector2i) -> Image:
	var out := Image.create(cell.x, cell.y, false, Image.FORMAT_RGBA8)
	var at := Vector2i(origin.x - roundi(middle_x(fig)), origin.y + 1 - fig.get_height())
	out.blend_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), at)
	return out


## One frame's steps on a cell picture (see SIDE).
static func step(img: Image, d: Dictionary, origin: Vector2i) -> Image:
	var out := img.duplicate() as Image
	if d.get("mirror", false):
		out = warp(out, Vector2(origin.x + 0.5, origin.y), 0.0, Vector2(-1, 1), Vector2.ZERO)
	var sx := float(d.get("sx", 1.0))
	var sy := float(d.get("sy", 1.0))
	var rot := float(d.get("rot", 0.0))
	var mv := Vector2(float(d.get("dx", 0)), float(d.get("dy", 0)))
	if sx != 1.0 or sy != 1.0 or rot != 0.0 or mv != Vector2.ZERO:
		var pivot := Vector2(origin.x + 0.5, origin.y + 1.0)
		if d.get("pivot", "feet") == "mid":
			pivot = Vector2(out.get_used_rect().get_center())
		out = warp(out, pivot, deg_to_rad(rot), Vector2(sx, sy), mv)
	if d.get("gold", false):
		gild(out)
	if d.get("white", false):
		for y in out.get_height():
			for x in out.get_width():
				if out.get_pixel(x, y).a > 0.5:
					out.set_pixel(x, y, WHITE)
	return out


## `img` scaled by `k`, turned by `angle` (radians, + leans forward: clockwise) round `pivot`, then moved
## by `mv`. Nearest pixel, so the art stays crisp.
static func warp(img: Image, pivot: Vector2, angle: float, k: Vector2, mv: Vector2) -> Image:
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var c := cos(angle)
	var s := sin(angle)
	for y in out.get_height():
		for x in out.get_width():
			var p := Vector2(x + 0.5, y + 0.5) - mv - pivot
			var q := Vector2(c * p.x + s * p.y, -s * p.x + c * p.y)          # turn back
			q = Vector2(q.x / k.x, q.y / k.y) + pivot
			var sx := floori(q.x)
			var sy := floori(q.y)
			if sx >= 0 and sy >= 0 and sx < img.get_width() and sy < img.get_height():
				out.set_pixel(x, y, img.get_pixel(sx, sy))
	return out


## Sunfang: the steel blade glows gold. Steel is the grey-white pixels below the belt (the shoulder plates
## stay steel).
static func gild(img: Image) -> void:
	var r := img.get_used_rect()
	for y in range(r.position.y + r.size.y * 2 / 5, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.s < 0.22 and c.v > 0.5:
				img.set_pixel(x, y, GOLD[0].lerp(GOLD[1], (c.v - 0.5) * 2.0) if c.v < 0.85 else GOLD[2])


## A dark 1-px line round the figure (every empty pixel next to it), so he stands out on dark rock.
static func rim(img: Image) -> void:
	var src := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h and src.get_pixelv(q).a > 0.5:
					img.set_pixel(x, y, RIM)
					break


## The frames of every row in `recipe` whose pictures are here ({anim: [cell Image, ..]}). `drawn` is the
## drawn sheet (for "drawn" frames); `log` gets a line for each row left as it was.
static func build(recipe: Dictionary, sheet: String, drawn: Image, log: PackedStringArray, outline := false) -> Dictionary:
	var meta := ArtSheet.meta(sheet)
	var cell := Vector2i(int(meta["cell"][0]), int(meta["cell"][1]))
	var origin := Vector2i(int(meta["origin"][0]), int(meta["origin"][1]))
	var pics := {}                                     # one cut per picture and size
	var rows := {}
	for anim in recipe:
		var r: Dictionary = recipe[anim]
		var key := "%s/%d/%s" % [r["pic"], int(r.get("h", 56 if sheet == "hero_side" else 52)), r.get("flip", false)]
		if not pics.has(key):
			var src := find(r["pic"])
			var cuts: Array[Image] = []
			if src != "":
				var img := Image.load_from_file(src)
				if img != null and not img.is_empty():
					CharImport.key_out(img)
					cuts = cut(img, int(r["n"]), int(r.get("h", 56 if sheet == "hero_side" else 52)), r.get("flip", false))
			pics[key] = cuts
		var figs: Array[Image] = pics[key]
		if figs.is_empty():
			log.append("  %s %s: kept (no picture %s)" % [sheet, anim, r["pic"]])
			continue
		var out: Array[Image] = []
		for i in r["frames"].size():
			var f = r["frames"][i]
			var d: Dictionary = f if f is Dictionary else {"f": f}
			var base: Image
			if d.has("drawn"):
				base = drawn.get_region(ArtSheet.region(sheet, anim, int(d["drawn"])))
				base.convert(Image.FORMAT_RGBA8)
				out.append(base)
				continue
			if d.has("from"):
				if not rows.has(d["from"]):
					log.append("  %s %s: kept (needs %s first)" % [sheet, anim, d["from"]])
					out.clear()
					break
				base = rows[d["from"]][int(d.get("f", 0))]
			else:
				base = place(figs[mini(int(d.get("f", 0)), figs.size() - 1)], cell, origin)
			var fr := step(base, d, origin)
			out.append(fr)
		if not out.is_empty():
			rows[anim] = out
	if outline:
		for anim in rows:
			for i in rows[anim].size():
				if not (recipe[anim]["frames"][i] is Dictionary and recipe[anim]["frames"][i].has("drawn")):
					rim(rows[anim][i])
	return rows


## `base` with each built row written over its cells.
static func sheet_with(base: Image, rows: Dictionary, sheet: String) -> Image:
	var out := base.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var c := ArtSheet.cell(sheet)
	for anim in rows:
		var n := mini(rows[anim].size(), int(ArtSheet.meta(sheet)["anims"][anim]["frames"]))
		for i in n:
			out.blit_rect(rows[anim][i], Rect2i(Vector2i.ZERO, c), ArtSheet.region(sheet, anim, i).position)
	return out


## One strip (frames side by side) of a built row.
static func strip(frames: Array, cell: Vector2i) -> Image:
	var out := Image.create(cell.x * frames.size(), cell.y, false, Image.FORMAT_RGBA8)
	for i in frames.size():
		out.blit_rect(frames[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i * cell.x, 0))
	return out


## Rebuilds the cave hero `dst` over the drawn sheet (saved from `dst` the first time). One log line a row.
static func write_side(dst := SIDE_PNG, drawn := SIDE_DRAWN) -> PackedStringArray:
	var log := PackedStringArray()
	var dp := ProjectSettings.globalize_path(drawn)
	if not FileAccess.file_exists(dp):
		DirAccess.make_dir_recursive_absolute(dp.get_base_dir())
		DirAccess.copy_absolute(ProjectSettings.globalize_path(dst), dp)
	var base := Image.load_from_file(dp)
	if base == null or base.is_empty():
		return PackedStringArray(["! can't read " + drawn])
	base.convert(Image.FORMAT_RGBA8)
	var rows := build(SIDE, "hero_side", base, log, true)
	if rows.is_empty():
		log.append("! no hero pictures: art/gemini/in/hero_*_side, art/gemini/local/hero_side_*")
		return log
	sheet_with(base, rows, "hero_side").save_png(ProjectSettings.globalize_path(dst))
	CharImport.mark_painted(dst)
	log.insert(0, "%s <- %s" % [dst.trim_prefix("res://"), ", ".join(rows.keys())])
	return log


## Writes the map hero's made-here rows as candidates (CharImport.write_hero then puts them in the sheet).
static func write_top_rows(dir := CharImport.CANDIDATES) -> PackedStringArray:
	var log := PackedStringArray()
	var drawn := Image.load_from_file(ProjectSettings.globalize_path(CharImport.DRAWN)) if FileAccess.file_exists(ProjectSettings.globalize_path(CharImport.DRAWN)) else Image.load_from_file(ProjectSettings.globalize_path(CharImport.HERO))
	drawn.convert(Image.FORMAT_RGBA8)
	var rows := build(TOP, "hero_top", drawn, log)
	var c := ArtSheet.cell("hero_top")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for anim in rows:
		strip(rows[anim], c).save_png(ProjectSettings.globalize_path(dir).path_join("hero_top_%s.png" % anim))
	if not rows.is_empty():
		log.insert(0, "candidates/hero_top_{%s}.png" % ",".join(rows.keys()))
	return log
