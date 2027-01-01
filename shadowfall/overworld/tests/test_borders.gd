extends TestCase
## The borders between lands (user, 2026-12-31): nobody would try to climb them. Forest between Emberhold and the Weepingwold,
## a river gorge between Emberhold and the Mirefen (RealmBorders).

const T := 32.0
const TALL := 1.5                         # x the hero's drawn height
const GAP := 16.0                         # px: half a square


func _map() -> Node:
	Scenes.goto("overworld")
	await physics_frames(2)
	return Scenes.screen


func _hero_height(ow: Node) -> float:
	var s: AnimatedSprite2D = ow.hero.sprite
	return s.sprite_frames.get_frame_texture("idle_down", 0).get_image().get_used_rect().size.y


func _pieces(ow: Node, kind: String) -> Array:
	return ow.decor.sprites.filter(func(s): return s.get_meta("border", "") == kind)


func _art(s: Sprite2D) -> Rect2:
	return Rect2(s.position + s.offset, s.texture.get_size())


func test_every_wall_between_the_two_pairs_of_lands_is_in_the_table() -> void:
	var w := WorldMap.load_realm()
	for pair in [["emberhold", "weepingwold", "forest"], ["emberhold", "mirefen", "gorge"]]:
		var n := 0
		for c: Vector2i in w.cells:
			if w.at(c) != "X":
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a := ""
				var b := ""
				for k in 3:
					if a == "" and w.walkable(c - d * k):
						a = w.land(c - d * k)
					if b == "" and w.walkable(c + d * k):
						b = w.land(c + d * k)
				if a != b and a in pair and b in pair:
					n += 1
					check_eq(RealmBorders.of(w, c).get("kind", "rock"), pair[2], "%s between %s and %s" % [c, a, b])
		check(n > 60, "%s: %d wall squares" % [pair, n])


func test_no_gap_in_a_border_and_all_of_it_tall() -> void:
	var ow := await _map()
	var need := TALL * _hero_height(ow)
	check(need > 60.0, "he is %.0f px tall" % (need / TALL))
	var trees := _pieces(ow, "forest").filter(func(s): return s.texture.get_height() >= need)
	var faces := _pieces(ow, "gorge")
	for s in faces:
		var deep := (64 * T + 9.0) - _art(s).position.y            # from the broken lip down to the near edge of the water
		check(deep >= need and s.texture.get_height() > need / TALL, "%s: the drop is %.0f px, wanted %.0f" % [s.get_meta("prop"), deep, need])
	for run in [[38, 50, 21, trees], [59, 76, 21, trees], [0, 13, 42, trees], [21, 38, 42, trees],
			[0, 13, 62, faces], [19, 50, 62, faces], [57, 74, 62, faces]]:
		var spans := []
		for s in run[3]:
			if absf(s.position.y / T - run[2]) < 1.2:
				spans.append([_art(s).position.x, _art(s).end.x])
		_covered(spans, run[0] * T, run[1] * T, "row %d" % run[2])
	for run in [[20, 29], [36, 42]]:
		var spans := []
		for s in trees:
			if absf(s.position.x / T - 38.0) < 1.2:
				spans.append([_art(s).position.y, s.position.y])
		_covered(spans, run[0] * T, run[1] * T, "the wall at column 37")


func _covered(spans: Array, from: float, to: float, what: String) -> void:
	spans.sort()
	var x := from
	for s in spans:
		if s[1] < from or s[0] > to:
			continue
		check(s[0] - x <= GAP, "%s: a gap of %.0f px at %.1f" % [what, s[0] - x, x / T])
		x = maxf(x, s[1])
	check(to - x <= GAP, "%s: open at its end, %.1f" % [what, x / T])


func test_pieces_stand_on_walls_and_hide_nothing() -> void:
	var ow := await _map()
	var w: WorldMap = ow.world
	for s in _pieces(ow, "forest") + _pieces(ow, "gorge"):
		var c := Vector2i((s.position / T).floor())
		check_eq(w.at(c), "X", "%s at %s stands on a wall" % [s.get_meta("prop"), c])
	var keep := {}
	for c: Vector2i in w.cells:
		if w.at(c) in RealmBorders.KEEP_CLEAR:
			keep[Vector2(c) + Vector2(0.5, 0.5)] = w.at(c)
	for p in ow.people:
		keep[p.position / T] = "a person"
	for s in _pieces(ow, "forest") + _pieces(ow, "gorge") + _pieces(ow, "bank"):
		for k in keep:
			check(not (_art(s).grow(-6).has_point(k * T) and k.y * T < s.position.y), "%s at %s hides %s" % [s.get_meta("prop"), s.position / T, keep[k]])


func test_a_bridge_at_each_crossing_and_the_river_reaches_the_lake_and_the_maps_edge() -> void:
	var ow := await _map()
	var w: WorldMap = ow.world
	var bridges := _pieces(ow, "bridge")
	for x in range(0, 89):
		for y in [62, 63]:
			var c := Vector2i(x, y)
			if w.at(c) == "K":
				check(bridges.any(func(s): return _art(s).has_point((Vector2(c) + Vector2(0.5, 0.5)) * T)), "a bridge over %s" % c)
			else:
				check(ow.ground.role_at(c) in RealmGround.WATER, "the river runs through %s" % c)
	check_eq(w.at(Vector2i(89, 62)), "W", "and so to the lake")
	for s in bridges:
		check(s.position.y < 62 * T - 22.0, "he walks on it, not under it")


func test_they_stay_out_of_the_dark_land() -> void:
	var w := WorldMap.load_nightfall()
	check_eq(RealmBorders.spots(w).size(), 0, "the dark land keeps its rock")
