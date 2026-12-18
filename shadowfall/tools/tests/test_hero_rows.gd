extends TestCase
## The hero rows made in the Gemini style (tools/hero_rows.gd): shrinking keeps hard edges, figures stand
## on the origin, frame steps work, the built sheet keeps hero_side.json's layout with an empty background,
## and side frames face right.

const SKIN := Color(0.7, 0.5, 0.4)


## A keyed-out picture: `n` figures w x h, dark on the left half and light on the right.
func _figures(n: int, w := 60, h := 160) -> Image:
	var img := Image.create(n * (w + 40) + 40, h + 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in n:
		var x := 40 + i * (w + 40)
		img.fill_rect(Rect2i(x, 20, w / 2, h - i * 10), Color(0.1, 0.1, 0.1))
		img.fill_rect(Rect2i(x + w / 2, 20, w - w / 2, h - i * 10), Color(0.9, 0.9, 0.9))
	return img


func test_shrink_keeps_hard_edges() -> void:
	var img := Image.create(400, 800, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(50, 50, 300, 700), SKIN)
	var s := HeroRows.shrink(img, 0.07)
	check_eq(s.get_size(), Vector2i(28, 56), "scaled")
	var soft := 0
	for y in s.get_height():
		for x in s.get_width():
			var a := s.get_pixel(x, y).a
			soft += 1 if a > 0.0 and a < 1.0 else 0
	check_eq(soft, 0, "alpha is 0 or 1")


func test_cut_scales_by_the_shortest_and_flips() -> void:
	var figs := HeroRows.cut(_figures(3), 3, 50)
	check_eq(figs.size(), 3, "three figures")
	check_eq(figs[2].get_height(), 50, "the shortest gets h")
	check(figs[0].get_height() > 50, "one scale for all: the tallest is taller")
	var flipped := HeroRows.cut(_figures(1), 1, 50, true)[0]
	var y := flipped.get_height() / 2
	check(flipped.get_pixel(1, y).v > 0.5 and flipped.get_pixel(flipped.get_width() - 2, y).v < 0.5, "mirrored: dark on the right")


func test_place_stands_on_the_origin() -> void:
	var meta := ArtSheet.meta("hero_side")
	var origin := Vector2i(int(meta["origin"][0]), int(meta["origin"][1]))
	var fig := HeroRows.cut(_figures(1), 1, 56)[0]
	var c := HeroRows.place(fig, ArtSheet.cell("hero_side"), origin)
	var used := c.get_used_rect()
	check_eq(used.end.y, origin.y + 1, "feet on the origin row")
	check(absi(used.get_center().x - origin.x) <= 1, "centred: %s" % used)


func test_steps() -> void:
	var origin := Vector2i(24, 63)
	var c := HeroRows.place(HeroRows.cut(_figures(1), 1, 40)[0], Vector2i(48, 64), origin)
	var up := HeroRows.step(c, {"dy": -2}, origin)
	check_eq(up.get_used_rect().end.y, c.get_used_rect().end.y - 2, "dy moves it")
	var white := HeroRows.step(c, {"white": true}, origin)
	var p := c.get_used_rect().get_center()
	check(white.get_pixelv(p).is_equal_approx(HeroRows.WHITE), "white flash")
	var turned := HeroRows.step(c, {"rot": 90, "pivot": "mid"}, origin)
	check(turned.get_used_rect().size.x > c.get_used_rect().size.x, "turned on its side: wider")
	var m := HeroRows.step(c, {"mirror": true}, origin)
	var y := p.y
	var r := m.get_used_rect()
	check(m.get_pixel(r.position.x + 1, y).v > 0.5, "mirrored")
	var squash := HeroRows.step(c, {"sy": 0.5}, origin)
	check_eq(squash.get_used_rect().end.y, c.get_used_rect().end.y, "squash keeps the feet down")
	check(squash.get_used_rect().size.y < c.get_used_rect().size.y, "and is shorter")


func test_gild_turns_the_low_steel_gold() -> void:
	var img := Image.create(10, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.82))
	var steel := img.get_pixel(5, 2)                  # as stored (8 bits a channel)
	HeroRows.gild(img)
	check(img.get_pixel(5, 2) == steel, "the top (shoulder plates) stays steel")
	check(img.get_pixel(5, 18).s > 0.4, "the blade below is gold")


func test_rim_draws_round_the_figure() -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.set_pixel(4, 4, SKIN)
	var skin := img.get_pixel(4, 4)                   # as stored (8 bits a channel)
	HeroRows.rim(img)
	check(img.get_pixel(4, 3).is_equal_approx(HeroRows.RIM) and img.get_pixel(5, 4).is_equal_approx(HeroRows.RIM), "next to it: rim")
	check(img.get_pixel(3, 3).a == 0.0, "corners stay empty")
	check(img.get_pixel(4, 4) == skin, "the figure stays")


func test_every_recipe_row_is_in_its_json() -> void:
	for anim in HeroRows.SIDE:
		var a: Dictionary = ArtSheet.meta("hero_side")["anims"].get(anim, {})
		check(not a.is_empty(), "hero_side has %s" % anim)
		check(HeroRows.SIDE[anim]["frames"].size() == int(a.get("frames", -1)), "%s: as many frames as hero_side.json" % anim)
	for anim in HeroRows.TOP:
		var a: Dictionary = ArtSheet.meta("hero_top")["anims"].get(anim, {})
		check(HeroRows.TOP[anim]["frames"].size() == int(a.get("frames", -1)), "%s: as many frames as hero_top.json" % anim)


func test_sheet_with_keeps_the_layout() -> void:
	var base := Image.load_from_file(ProjectSettings.globalize_path(HeroRows.SIDE_PNG))
	base.convert(Image.FORMAT_RGBA8)
	var origin := Vector2i(24, 63)
	var c := HeroRows.place(HeroRows.cut(_figures(1), 1, 56)[0], ArtSheet.cell("hero_side"), origin)
	var out := HeroRows.sheet_with(base, {"idle": [c, c, c, c]}, "hero_side")
	check_eq(out.get_size(), base.get_size(), "same size")
	check(out.get_region(ArtSheet.region("hero_side", "idle", 3)).get_data() == c.get_data(), "idle written")
	var r := ArtSheet.region("hero_side", "run", 0)
	check(out.get_region(r).get_data() == base.get_region(r).get_data(), "run kept")


## The live cave sheet (drawn or Gemini): every frame of every anim inside the sheet, not empty, and its
## cell corners empty (the background keyed out). If it is the Gemini one, idle faces right (the lantern,
## held in front, is right of the middle).
func test_live_side_sheet() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(HeroRows.SIDE_PNG))
	img.convert(Image.FORMAT_RGBA8)
	var meta := ArtSheet.meta("hero_side")
	var c := ArtSheet.cell("hero_side")
	check_eq(c, Vector2i(48, 64), "cell 48x64")
	for anim in meta["anims"]:
		for i in int(meta["anims"][anim]["frames"]):
			var r := ArtSheet.region("hero_side", anim, i)
			check(Rect2i(Vector2i.ZERO, img.get_size()).encloses(r), "%s %d inside the sheet" % [anim, i])
			var cell := img.get_region(r)
			if anim != "death":
				check(cell.get_used_rect().size.x > 0, "%s %d not empty" % [anim, i])
			for p in [Vector2i(0, 0), Vector2i(c.x - 1, 0)]:
				check(cell.get_pixelv(p).a == 0.0, "%s %d: background empty" % [anim, i])
	if HeroRows.SIDE_PNG not in CharImport.painted():
		return
	var idle := img.get_region(ArtSheet.region("hero_side", "idle", 0))
	var warm := 0.0
	var n := 0
	for y in idle.get_height():
		for x in idle.get_width():
			var p := idle.get_pixel(x, y)
			if p.a > 0.5 and p.r > 0.85 and p.g > 0.55 and p.b < 0.45:
				warm += x
				n += 1
	check(n > 0 and warm / n > int(meta["origin"][0]), "Gemini idle faces right (lantern in front)")


func test_side_compare_has_every_row() -> void:
	var hc = load("res://tools/hero_compare.gd")
	var img := Image.load_from_file(ProjectSettings.globalize_path(HeroRows.SIDE_PNG))
	img.convert(Image.FORMAT_RGBA8)
	var all: Image = hc.compare_side(img, img)
	var h := 0
	for anim in ArtSheet.meta("hero_side")["anims"]:
		h += hc.compare(hc.side_row(img, anim), hc.side_row(img, anim)).get_height()
	check_eq(all.get_height(), h, "one block per row")


func test_drop_specks_keeps_the_figure() -> void:
	var img := Image.create(40, 60, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(10, 10, 20, 45), SKIN)
	img.fill_rect(Rect2i(30, 30, 8, 2), SKIN)                 # a sword: touches the body
	img.fill_rect(Rect2i(2, 2, 1, 4), SKIN)                   # a stray bit
	var out := HeroRows.drop_specks(img)
	check(out.get_pixel(2, 3).a == 0.0, "the stray bit goes")
	check(out.get_pixel(36, 31).a > 0.5 and out.get_pixel(20, 20).a > 0.5, "the figure and its sword stay")
