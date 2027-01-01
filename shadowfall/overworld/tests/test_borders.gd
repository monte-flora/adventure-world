extends TestCase
## The borders between lands (user, 2026-12-31): nobody would try to climb them (RealmBorders). Forest between Emberhold and the
## Weepingwold, a river gorge between Emberhold and the Mirefen, the highland's cliffs round Hollowcrown, the drowned shore of the Mere,
## the snow's gorge and ice cliffs, the range over the ash, basalt and a drowned forest round the lake, burnt trees to the Mirefen.

const T := 32.0
const TALL := 1.5                         # x the hero's drawn height: trees ..
const ROCK := 1.9                         # .. and every rock wall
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


func test_every_wall_between_two_lands_is_in_the_table() -> void:
	var w := WorldMap.load_realm()
	for pair in [["emberhold", "weepingwold", "forest", 60], ["emberhold", "mirefen", "gorge", 60], ["weepingwold", "hollowcrown", "ridge", 14],
			["emberhold", "hollowcrown", "ridge", 20], ["drowned_mere", "hollowcrown", "ridge", 60], ["drowned_mere", "emberhold", "shore", 20],
			["hollowcrown", "wintermarch", "ridge", 14], ["drowned_mere", "wintermarch", "ridge", 8], ["cinder_wastes", "wintermarch", "ridge", 20],
			["drowned_mere", "cinder_wastes", "ridge", 3], ["drowned_mere", "mirefen", "swamp", 24], ["cinder_wastes", "mirefen", "burnt", 8]]:
		var n := 0
		for c: Vector2i in w.cells:
			if w.at(c) != "X" or w.gates.has(c):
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
		check(n >= pair[3], "%s: %d wall squares" % [pair, n])


func test_no_gap_in_a_border_and_all_of_it_tall() -> void:
	var ow := await _map()
	var need := TALL * _hero_height(ow)
	check(need > 60.0, "he is %.0f px tall" % (need / TALL))
	var trees := _pieces(ow, "forest").filter(func(s): return s.texture.get_height() >= need)
	for run in [[38, 50, 21, trees], [59, 75, 21, trees], [0, 13, 42, trees], [21, 38, 42, trees]]:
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


## Every straight stretch of five squares or more of the snow's, the ash's and the basalt's walls, like the list in the test below.
func _later_walls(w: WorldMap) -> Array:
	var out := []
	for b: Dictionary in RealmBorders.TABLE:
		if b.kind != "ridge" or not ("wintermarch" in b.lands or "cinder_wastes" in b.lands):
			continue
		for r: Rect2i in b.at:
			var from := r.position.x
			for x in range(r.position.x + 1, r.end.x + 1):
				var y := RealmBorders._bottom(w, r, from)
				if x < r.end.x and RealmBorders._bottom(w, r, x) == y:
					continue
				if r.size.x > 5 and y >= 0 and x - from >= 5:
					out.append(["ridge", from, x - int(Vector2i(x - 1, y - 2) in RealmBorders.KEEP_SQUARES), y + 1, true])      # (low where somebody stands behind it)
				from = x
	check(out.size() >= 8, "%d of the later walls" % out.size())
	return out


## Every 8 px along a rock wall: from the top of its painted rock down to its foot, at least ROCK times the hero.
func test_no_rock_wall_is_low_anywhere() -> void:
	var ow := await _map()
	var need := ROCK * _hero_height(ow)
	for run in [["gorge", 0, 13, 62], ["gorge", 19, 50, 62], ["gorge", 57, 74, 62], ["ridge", 79, 89, 42], ["ridge", 102, 114, 43],
			["ridge", 104, 113, 27], ["ridge", 115, 126, 22], ["ridge", 75, 87, 20]]  + _later_walls(ow.world):
		var line: float = run[3] * T
		var wall := _pieces(ow, run[0]).filter(func(s): return absf(s.position.y - line) < 6.0)
		var wide := wall.filter(func(s): return s.texture.get_width() > 200)
		for i in range(1, wide.size()):
			check(wide[i].texture != wide[i - 1].texture or _art(wide[i]).position.x > _art(wide[i - 1]).end.x, "%s at row %d: the same face twice side by side, column %.0f" % [run[0], run[3], wide[i].position.x / T])
		var least := 999.0
		var most := 0.0
		var at := 0.0
		for x in range(int(run[1] * T) + (12 if run.size() < 5 else 28), int(run[2] * T) - (12 if run.size() < 5 else 28), 8):
			var top := line
			var foot := line
			for s in wall:
				var p := int(x - _art(s).position.x)
				if p < 0 or p >= s.texture.get_width():
					continue
				var bits := SeeThrough._bits(s.texture)
				if s.flip_h:
					p = s.texture.get_width() - 1 - p
				for y in s.texture.get_height():
					if bits.get_bit(p, y):
						top = minf(top, _art(s).position.y + y)
						foot = maxf(foot, _art(s).position.y + y)
			if foot - top < least:
				least = foot - top
				at = x / T
			most = maxf(most, foot - top)
		print("  %s row %d: %.0f to %.0f px, %.1f to %.1f x the hero" % [run[0], run[3], least, most, least * ROCK / need, most * ROCK / need])
		check(least >= need, "%s at row %d, column %.1f: %.0f px, wanted %.0f" % [run[0], run[3], at, least, need])
		check(most - least > 14.0, "%s at row %d: a broken skyline" % [run[0], run[3]])


func test_the_walls_that_run_north_south_have_no_gap_and_no_low_piece() -> void:
	var ow := await _map()
	var need := ROCK * _hero_height(ow)
	for run in [["ridge", 76.0, 5, 8], ["ridge", 76.0, 13, 18], ["ridge", 76.0, 23, 28], ["ridge", 76.0, 35, 40], ["ridge", 113.5, 23, 40], ["shore", 76.0, 43, 49], ["shore", 76.0, 56, 62],
			["ridge", 152.0, 5, 18], ["ridge", 152.0, 25, 41], ["ridge", 152.5, 64, 71], ["ridge", 152.0, 77, 80],
			["swamp", 75.0, 68, 83], ["burnt", 114.0, 88, 92], ["burnt", 114.0, 98, 103],
			["shut", 76.0, 8, 13], ["shut", 76.0, 28, 35], ["shut", 76.0, 49, 56], ["shut", 114.0, 92, 98]]:
		var spans := []
		for s in _pieces(ow, run[0]):
			if absf(s.position.x / T - run[1]) < 1.3 and s.position.y > run[2] * T and s.position.y < (run[3] + 1) * T:
				spans.append([_art(s).position.y, s.position.y])
				if s.texture.get_height() < 60:          # undergrowth
					spans.pop_back()
					continue
				check(WorldMap.prop_meta(s.get_meta("prop")).base >= need - 2.0, "%s at %s is %d px tall, wanted %.0f" % [s.get_meta("prop"), s.position / T, WorldMap.prop_meta(s.get_meta("prop")).base, need])
		_covered(spans, run[2] * T, run[3] * T - 6.0, "%s at column %.0f" % [run[0], run[1]])


## The drowned forest along the lake's south shore, side by side.
func test_the_drowned_forest_has_no_gap() -> void:
	var ow := await _map()
	var need := ROCK * _hero_height(ow)
	for row in [84, 86]:
		var spans := []
		for s in _pieces(ow, "swamp"):
			if absf(s.position.y / T - row - 0.8) < 0.5 and s.texture.get_height() >= need:
				spans.append([_art(s).position.x, _art(s).end.x])
		_covered(spans, (77 if row == 84 else 95) * T, (113 if row == 84 else 102) * T, "the drowned forest, row %d" % row)


## A road through a border that runs north-south is shut by one heap of different pieces, and it is gone when the way is open.
func test_a_shut_road_is_one_heap_and_opens() -> void:
	var ow := await _map()
	var w: WorldMap = ow.world
	for run in [["Y", 75, 8, 12], ["Y", 75, 28, 34], ["O", 75, 49, 55], ["K", 113, 92, 97]]:
		var heap := {}
		for y in range(run[2], run[3] + 1):
			for x in [run[1], run[1] + 1]:
				check_eq(w.at(Vector2i(x, y)), run[0], "a gate at %d, %d" % [x, y])
				var s: Sprite2D = ow.decor.gates.get(Vector2i(x, y))
				check(s != null and s.get_meta("border", "") == "shut" and s.visible, "%d, %d is under the heap" % [x, y])
				heap[s] = true
		check(heap.size() in [2, 3, 4], "%s: %d pieces" % [run, heap.size()])
		var all := heap.keys()
		for i in range(1, all.size()):
			check(all[i].texture != all[i - 1].texture, "%s: the same piece twice" % [run])
	for k in Game.ABILITY_OF:
		if Game.ABILITY_OF[k] in ["climb", "pound", "flare"]:
			Game.take_stone(k)
	RealmProps.refresh_gates(w, ow.decor.gates)
	for s in _pieces(ow, "shut"):
		check(not s.visible, "%s is out of the way" % s.get_meta("prop"))


func test_the_falls_land_in_a_pool_and_the_chest_is_in_the_open() -> void:
	var ow := await _map()
	for x in range(73, 77):
		for y in [64, 65]:
			check(ow.ground.role_at(Vector2i(x, y)) in RealmGround.WATER, "the falls' pool at %d, %d" % [x, y])
	var chest: Sprite2D = ow.world.get_meta("chests").get(Vector2i(81, 37))          # (none without the painted art: then its square)
	var art := _art(chest) if chest else Rect2(81 * T, 37 * T, T, T)
	for s in _pieces(ow, "ridge"):
		if s.position.y > (chest.position.y if chest else art.end.y) and _art(s).intersects(art):
			var bits := SeeThrough._bits(s.texture)
			for y in range(int(art.position.y), int(art.end.y) - 4, 3):
				for x in range(int(art.position.x), int(art.end.x), 3):
					var p := Vector2i(Vector2(x, y) - _art(s).position)
					if s.flip_h:
						p.x = s.texture.get_width() - 1 - p.x
					if Rect2i(Vector2i.ZERO, Vector2i(s.texture.get_size())).has_point(p) and bits.get_bitv(p):
						check(false, "%s covers the chest at %d, %d" % [s.get_meta("prop"), x, y])
						return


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
	var tall := _pieces(ow, "forest") + _pieces(ow, "gorge") + _pieces(ow, "ridge") + _pieces(ow, "shore") + _pieces(ow, "swamp") + _pieces(ow, "burnt")
	for s in tall:
		var c := Vector2i((s.position / T).floor())
		check_eq(w.at(c), "X", "%s at %s stands on a wall" % [s.get_meta("prop"), c])
	var keep := {}
	for c: Vector2i in w.cells:
		if w.at(c) in RealmBorders.KEEP_CLEAR:
			keep[Vector2(c) + Vector2(0.5, 0.5)] = w.at(c)
	for p in ow.people:
		keep[p.position / T] = "a person"
	for s in tall + _pieces(ow, "bank"):
		var bits := SeeThrough._bits(s.texture)
		for k in keep:
			var p := Vector2i(k * T - _art(s).position)
			if s.flip_h:
				p.x = s.texture.get_width() - 1 - p.x
			if k.y * T < s.position.y and Rect2i(Vector2i.ZERO, Vector2i(s.texture.get_size())).has_point(p):
				check(not bits.get_bitv(p), "%s at %s hides %s at %s" % [s.get_meta("prop"), s.position / T, keep[k], k])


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
	var springs := []
	for d in RealmBorders.spots(w):
		for x: float in d.get("springs", []):
			springs.append(Vector2i(int((d.at.x + x) / T), int(d.at.y / T) + 1))
	check_eq(springs, [Vector2i(105, 43)], "one spring, and it falls into its stream")
	for x in range(105, 122):
		check(ow.ground.role_at(Vector2i(x, 43)) in RealmGround.WATER, "the spring's stream runs through %d" % x)
	check_eq(w.at(Vector2i(122, 43)), "W", "to the lake")
	for s in bridges:
		check(s.position.y < 62 * T - 22.0, "he walks on it, not under it")


func test_they_stay_out_of_the_dark_land() -> void:
	var w := WorldMap.load_nightfall()
	check_eq(RealmBorders.spots(w).size(), 0, "the dark land keeps its rock")
