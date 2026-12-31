extends TestCase
## The Hero's pictures from the rig (art/src/make_rig.py): both feet step and don't slide, the sword is never behind
## his head, the lantern hangs on his belt, his hands meet the rock and the roots, and old caves keep the small body.

const T := 32.0
const Feel := preload("res://caves/tests/test_v3_feel.gd")
const SWINGS := ["attack", "attack_up", "air_attack"]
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
			for i in 8:
				var b: Array = m["blade"][anim][i]
				var h: Array = m["head"][anim][i]
				var mid: float = h[0] + h[2] / 2.0
				var over: bool = "up" in anim and b[0][1] < h[1] + 2.0          # held high over it
				check(over or (b[0][0] > mid - 1.0 and b[1][0] > mid), "%s %s %d: hand and point in front (%s, head %.0f)" % [sheet, anim, i, b, mid])
		if sheet != "hero_map":
			var reach: float = m["blade"]["attack"][3][1][0]
			var hit: float = (HeroSide.SIZE_BIG.x if sheet == "hero_big" else HeroSide.SIZE.x) / 2.0 + HeroSide.ATTACK_REACH
			check(reach > hit * 0.65, "%s: the cut goes where it hits (%.0f of %.0f)" % [sheet, reach, hit])
	check_eq(HeroSide.swing_frame(0, 3, 5, 9), 0, "starts with the wind-up")
	check_eq([HeroSide.swing_frame(3, 3, 5, 9), HeroSide.swing_frame(7, 3, 5, 9)], [2, 4], "cuts while it can hit")
	check_eq([HeroSide.swing_frame(8, 3, 5, 9), HeroSide.swing_frame(16, 3, 5, 9)], [5, 7], "then follows through")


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
