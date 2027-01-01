extends TestCase
## The Hero's pictures from the rig (art/src/make_rig.py): both feet step and don't slide, the sword is never behind
## his head, the lantern hangs on his belt, his hands meet the rock and the roots, and old caves keep the small body.

const T := 32.0
const Feel := preload("res://caves/tests/test_v3_feel.gd")
const SWINGS := ["attack", "attack_up", "air_attack", "attack_2", "air_attack_2"]
var hero: HeroSide


func _open(text: String) -> HeroSide:
	Scenes.goto("cave", {"text": text})
	await physics_frames(20)
	hero = Scenes.screen.hero
	hero.set_meta("test", true)
	return hero


func test_feet_take_turns_and_stay_put() -> void:
	for sheet in ["hero_big", "hero_small", "hero_map"]:
		var m := ArtSheet.meta(sheet)
		for anim in (["walk_side"] if sheet == "hero_map" else ["run", "walk", "raise_walk"]):
			var feet: Array = m["feet"][anim]
			var go: float = m["travel"][anim]
			check_eq(feet.size(), 8, "%s %s: 8 pictures" % [sheet, anim])
			var swing := [[INF, -INF], [INF, -INF]]
			var still := [0, 0]
			for i in 8:
				var next: Array = feet[(i + 1) % 8]
				for f in 2:
					swing[f] = [minf(swing[f][0], feet[i][f][0]), maxf(swing[f][1], feet[i][f][0])]
					if feet[i][f][1] > -0.7 and next[f][1] > -0.7:         # on the ground in both: it goes back as far as he goes on
						still[f] += 1
						check(absf(feet[i][f][0] - next[f][0] - go) < 0.8, "%s %s %d: foot %d doesn't slide" % [sheet, anim, i, f])
				check(absf(feet[i][0][0] - feet[(i + 4) % 8][1][0]) < 1.6, "%s %s %d: the other foot does the same half a stride later" % [sheet, anim, i])
			check(still[0] >= 2 and still[0] == still[1], "%s %s: both feet carry him (%s)" % [sheet, anim, still])
			var a: float = swing[0][1] - swing[0][0]
			check(absf(a - (swing[1][1] - swing[1][0])) < 1.6 and a > go * 2.0, "%s %s: equal strides (%s)" % [sheet, anim, swing])
	for anim in ["walk_down", "walk_up"]:
		var feet: Array = ArtSheet.meta("hero_map")["feet"][anim]
		var lead := {}
		for f in feet:
			lead[signf(f[0][1] - f[1][1])] = true
		check(lead.has(1.0) and lead.has(-1.0) and feet.size() == 8, "%s: each boot leads in turn" % anim)


func test_the_blade_is_in_front_of_his_head() -> void:
	for sheet in ["hero_big", "hero_small", "hero_map"]:
		var m := ArtSheet.meta(sheet)
		for anim in (["attack_side", "attack_side_sunfang"] if sheet == "hero_map" else SWINGS + SWINGS.map(func(a): return a + "_sunfang")):
			check_eq(m["anims"][anim]["frames"], 10.0, "%s %s: 10 pictures" % [sheet, anim])
			for i in 10:
				var b: Array = m["blade"][anim][i]
				var h: Array = m["head"][anim][i]
				var mid: float = h[0] + h[2] / 2.0
				var chin: float = h[1] + h[3]
				var over: bool = "up" in anim and b[0][1] < h[1] + h[3] * 0.4          # held high over it
				var low: bool = b[0][1] > chin and b[1][1] > chin                       # down by his leg
				check(over or low or (b[0][0] > mid - 1.0 and (b[1][0] > mid or i == 1)), "%s %s %d: hand and point in front (%s, head %.0f)" % [sheet, anim, i, b, mid])


func test_the_slash_is_a_big_sweep_and_hits_where_it_is_drawn() -> void:
	for sheet in ["hero_big", "hero_small", "hero_map"]:
		for anim in (["attack_side", "attack_down", "attack_up"] if sheet == "hero_map" else SWINGS):
			var turned := 0.0
			var was := 0.0
			for i in range(1, 7):
				var b: Array = ArtSheet.meta(sheet)["blade"][anim][i]
				var at := Vector2(b[1][0] - b[0][0], b[1][1] - b[0][1]).angle()
				var step := angle_difference(was, at) if i > 1 else 0.0
				check(absf(step) < deg_to_rad(75.0) and step * turned >= 0.0, "%s %s %d: on round the same way (%.0f)" % [sheet, anim, i, rad_to_deg(step)])
				turned += step
				was = at
			check(absf(turned) > deg_to_rad(150.0), "%s %s: a wide arc (%.0f degrees)" % [sheet, anim, rad_to_deg(turned)])
	for big in [false, true]:
		var h := await _open(Feel.room(20, 12) if big else "theme: stone\n##########\n#........#\n#........#\n#.S......#\n##########")
		var keys: Dictionary = ArtSheet.meta(h.sheet)["blade"]
		var foot := h.position + Vector2(0, h.size.y / 2.0)
		var points := func(anim: String) -> Array: return range(2, 7).map(func(i): return Vector2(keys[anim][i][1][0], keys[anim][i][1][1]))
		for way in [1, -1]:
			h.attack_dir = Vector2i(way, 0)
			var r := h.attack_rect()
			var far: float = points.call("attack").map(func(p): return p.x).max()
			var gap := far - (r.end.x - foot.x if way > 0 else foot.x - r.position.x)
			check(gap >= 0.0 and gap < 8.0, "%s: hits as far as the point goes, no further (%.1f)" % [h.sheet, gap])
			var second: float = points.call("attack_2").map(func(p): return p.x).max()
			check(absf(second - far) < 8.0, "%s: the second slash goes as far as the first (%.1f)" % [h.sheet, second - far])
			check(r.position.y < foot.y - HeroSide.STANDS[h.sheet] and r.position.y > foot.y + points.call("attack").map(func(p): return p.y).min(), "a little over his head")
			check(absf(r.end.y - foot.y) < 2.0, "and down to the ground")
		h.attack_dir = Vector2i(0, -1)
		var top: float = points.call("attack_up").map(func(p): return p.y).min()
		var over := h.attack_rect().position.y - foot.y - top
		check(over >= 0.0 and over < 8.0, "%s: UP hits as high as the point goes (%.1f)" % [h.sheet, over])


func test_the_slash_is_quick_and_the_next_follows() -> void:
	check_eq(range(0, 17).map(func(t): return HeroSide.swing_frame(t, 3, 5, 9)), [0, 1, 1, 2, 3, 4, 5, 6, 7, 7, 7, 8, 8, 8, 9, 9, 9], "wind-up, a picture a tick while it cuts, then back")
	var h := await _open(Feel.room(20, 12))
	h.attack_pressed = true
	var first := -1
	var blur := []
	var n := 0
	for i in 40:
		await physics_frames(1)
		if h.attacking() and first < 0:
			first = i
		if h.smear.clock >= 0.0:
			blur.append(h.attack_t)
		if h.attack_t == 12:
			h.attack_pressed = n == 0                # pressed in the recovery: it is not lost
			n += 1
	check(first >= 2 and first <= 4, "it cuts within 4 ticks (%d)" % first)
	check(blur.max() <= 10 and blur.min() == 3, "the blur is gone 3 ticks after the cut (%s)" % [blur])
	check_eq(n, 2, "two slashes")


## Whoever hammers the button sees two slashes in turn; after a rest it starts with the first again.
func test_two_slashes_take_turns() -> void:
	var h := await _open(Feel.room(20, 12))
	var seen := []
	for i in 70:
		h.attack_pressed = i % 4 == 0
		await physics_frames(1)
		if h.attack_t == 5:
			seen.append(String(h.sprite.animation))
	check_eq(seen, ["attack", "attack_2", "attack", "attack_2"], "turn about")
	h.attack_pressed = false
	await physics_frames(HeroSide.COMBO_REST + 30)
	h.attack_pressed = true
	await physics_frames(6)
	check_eq(h.sprite.animation, &"attack", "after a rest: the first")
	await physics_frames(20)
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(5)
	h.attack_pressed = true
	await physics_frames(6)
	check_eq(h.sprite.animation, &"air_attack_2", "and in the air")


func test_lantern_on_the_belt() -> void:
	for sheet in ["hero_big", "hero_small"]:
		var m := ArtSheet.meta(sheet)
		var tall: float = m["height"]
		for anim in ["idle", "run", "walk", "jump", "fall", "attack", "climb", "climb_side", "hang", "wall_slide", "tread"]:
			for l in m["lantern"][anim]:
				check(l[1] < -tall * 0.2 and l[1] > -tall * 0.5 and absf(l[0]) < tall * 0.27, "%s %s: at his hip (%s)" % [sheet, anim, l])
		check(m["lantern"]["lantern_raise"][2][1] < -tall * 0.7, "%s: held up it is by his face" % sheet)
	var h := await _open(Feel.room(20, 12))
	var lamp: LightPool = Scenes.screen.light.lantern
	check(lamp.position.is_equal_approx(h.lamp_at()) and lamp.position != Vector2.ZERO, "the light is at the lantern")
	var low := lamp.position.y
	h.tool_held = true
	await physics_frames(40)
	check(h.sprite.animation == "lantern_raise" and lamp.position.y < low - 25.0, "and goes up with it")


func test_old_caves_keep_the_small_hero() -> void:
	var h := await _open("theme: stone\n######\n#....#\n#.S..#\n######")
	check(h.size == HeroSide.SIZE and h.sheet == "hero_small", "56 px, the old box")
	h = await _open(Feel.room(20, 12))
	check(h.size == HeroSide.SIZE_BIG and (h.box.shape as RectangleShape2D).size == HeroSide.SIZE_BIG and h.sheet == "hero_big", "format 3: 84 px")
	check(ArtSheet.meta("hero_big")["height"] == 1.5 * ArtSheet.meta("hero_small")["height"], "half as big again")


func test_he_crawls_under_2_squares_and_not_under_3() -> void:
	for rows in [2, 3]:
		var h := await _open(Feel.HEAD + "############\n" + "#..........#\n".repeat(rows - 1) + "#..S.......#\n############")
		h.ix = 1.0
		await physics_frames(20)
		check_eq(h.sprite.animation, &"crawl" if rows == 2 else &"run", "%d squares high" % rows)


func test_pull_up_hangs_first_and_his_hands_stay_on_the_edge() -> void:
	var h := await _open(Feel.room(20, 14, 3, 8))
	h.ix = 1.0
	await physics_frames(50)
	h.jump_pressed = true
	h.jump_held = true
	var pics := []
	var deepest := 0.0
	for i in 90:
		await physics_frames(1)
		if h.state == HeroSide.MANTLE:
			var f := h.sprite.frame
			if h.sprite.animation == &"mantle" and f not in pics:
				pics.append(f)
				var edge: Array = ArtSheet.meta(h.sheet)["lip"][f]
				var at := h.position + h.sprite.position + Vector2(edge[0], edge[1])
				check(at.distance_to(Vector2(8 * T, h.mantle_lip.y)) < 0.5, "picture %d: the edge is where the rock is (%s)" % [f, at])
				deepest = maxf(deepest, -edge[1])
		elif not pics.is_empty():
			break
	check(deepest > 60.0 and pics.size() >= 8, "hangs under it, then comes up (%s, %.0f px)" % [pics, deepest])
	check(h.is_on_floor() or h.position.y < h.mantle_lip.y, "and stands on top")


## Where his upper hand is in each climbing picture, over his feet (hero_big, row "climb").
const GRIP := [-86.0, -81.0, -76.0, -71.0, -86.0, -81.0, -76.0, -71.0]


## While he climbs a hand is on a rung, or on the edge he pulls himself over: never on air, never in the rock.
func test_a_climber_has_his_hands_on_something() -> void:
	for m: Array in [["open", "#..........#\n#..........#\n#..........#\n#....HH....#\n#....HH#...#\n"], ["roof", "############\n#####HH#...#\n#####HH#...#\n#####HH....#\n#....HH....#\n"]]:
		var h := await _open(Feel.HEAD + "############\n" + m[1] + "#....HH....#\n".repeat(6) + "#S...HH....#\n############")
		h.position.x = 6.0 * T
		var seen := {}
		var last := 0.0
		for i in 150:
			h.iy = -1.0 if i > 4 else 0.0
			await physics_frames(1)
			if h.state != HeroSide.CLIMB or i < 24:
				continue
			var feet: float = h.position.y + h.sprite.position.y
			seen[str(h.sprite.animation)] = true
			if h.sprite.animation == &"mantle":
				check(absf(feet + ArtSheet.meta("hero_big")["lip"][h.sprite.frame][1] - 5.0 * T) < 1.0, "%s: his hands on the edge" % m[0])
			else:
				var hand: float = feet + GRIP[h.sprite.frame]
				var off: float = absf(fposmod(hand - V3Look.RUNG_AT + V3Look.RUNG / 2.0, V3Look.RUNG) - V3Look.RUNG / 2.0)
				check(off <= 3.5 or is_equal_approx(feet, last), "%s: a hand %.1f px off its rung" % [m[0], off])
				check(feet - 92.0 >= (2.0 if m[0] == "roof" else 4.0) * T - 6.0, "%s: his hands at %.1f squares" % [m[0], (feet - 92.0) / T])
			last = feet
		check(seen.has("climb") and seen.has("mantle") == (m[0] == "open"), "%s: %s" % [m[0], seen.keys()])


func test_climbing_goes_hand_over_hand_and_stops_with_him() -> void:
	var h := await _open(Feel.HEAD + "############\n" + "#...HHH....#\n".repeat(9) + "#..SHHH....#\n############")
	h.position.x = 5.5 * T
	h.iy = -1.0
	var seen := {}
	for i in 60:
		await physics_frames(1)
		if h.state == HeroSide.CLIMB:
			seen[h.sprite.frame] = true
			check(h.sprite.animation == &"climb" and not h.sprite.flip_h, "the climbing pictures")
	check(seen.size() == 8, "all 8 (%s)" % [seen.keys()])
	h.iy = 0.0
	await physics_frames(3)
	var f := h.sprite.frame
	await physics_frames(20)
	check(h.sprite.frame == f and h.state == HeroSide.CLIMB, "still when he is still")
	h.ix = 1.0
	await physics_frames(5)
	check_eq(h.sprite.animation, &"climb_side", "sideways has its own")
	for sheet in ["hero_big"]:
		var up: Array = ArtSheet.meta(sheet)["feet"]["climb"]
		check(up[0][0][1] > up[0][1][1] and up[4][0][1] < up[4][1][1], "the legs push in turn")
