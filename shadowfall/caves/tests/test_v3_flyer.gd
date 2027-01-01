extends TestCase
## The sexton (v3_flyer.gd): it warns, it shoves, it never wounds, and one blow kills it.

const T := 32.0
const HALL := "##############################\n" + "#............................#\n" + "#............................#\n" + "#............................#\n" + "#...............f............#\n" + "#............................#\n" + "#............................#\n" + "#S...........................#\n" + "##############################"

var c: CaveV3
var f: V3Flyer


func _open(text := HALL) -> void:
	Scenes.goto("cave", {"text": "format: 3\nkit: earth\n" + text})
	await physics_frames(5)
	c = Scenes.screen
	c.hero.set_meta("test", true)
	f = c.monsters.get_child(0)


func _until(mood: int, most := 400) -> int:
	for i in most:
		if f.mood == mood:
			return i
		await physics_frames(1)
	return -1


func test_it_warns_for_42_frames_then_darts_at_nine_squares_a_second_to_where_he_was() -> void:
	await _open()
	c.hero.position = c._cell_spot(Vector2i(13, 7))
	check(await _until(V3Flyer.NOTICE) >= 0, "it sees him")
	check(absi(await _until(V3Flyer.TELL) - V3Flyer.NOTICE_LONG) <= 1, "20 frames of looking")
	var was := c.hero.position
	check(f.aim.distance_to(was) < 1.0, "it aims where he is now")
	c.hero.position = c._cell_spot(Vector2i(8, 7))   # he moves in the whine
	check(absi(await _until(V3Flyer.DART) - 42) <= 1, "42 frames of whine")
	var a := f.position
	var hearts := Game.hearts
	await physics_frames(10)
	check(absf(f.position.distance_to(a) / 10.0 * 60.0 - 9.0 * T) < 0.15 * 9.0 * T or f.mood == V3Flyer.DAZE, "nine squares a second (%.1f)" % (f.position.distance_to(a) * 6.0 / T))
	await _until(V3Flyer.DAZE)
	check(f.shoves == 0 and Game.hearts == hearts, "he moved: it missed")
	check(absi(await _until(V3Flyer.RETURN) - 50) <= 1, "dazed for 50")
	check(await _until(V3Flyer.HOVER) > 0 and f.position.distance_to(f.home) < 3.0, "and home again")
	check(f.cool > 55, "60 frames before it looks again")


func test_it_shoves_him_a_square_and_a_half_at_most_and_takes_no_heart() -> void:
	await _open()
	for spot in [12, 20]:
		c.hero.position = c._cell_spot(Vector2i(spot, 7))
		c.hero.velocity = Vector2.ZERO
		var hearts := Game.hearts
		var n := f.shoves
		await _until(V3Flyer.DART)
		var x := c.hero.position.x
		await _until(V3Flyer.DAZE)
		await physics_frames(20)
		var went := absf(c.hero.position.x - x) / T
		check_eq(f.shoves, n + 1, "it hit him, once")
		check(went > 0.4 and went <= 1.5, "moved %.2f squares" % went)
		check(Game.hearts == hearts and c.hero.iframes == 0, "no heart, and no flicker")
		await _until(V3Flyer.HOVER)


func test_a_jump_past_its_post_never_starts_a_dart() -> void:
	await _open()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var begun := 0
	for i in 200:
		f.to_mood(V3Flyer.HOVER)
		f.position = f.home
		f.cool = 0
		c.hero.shove_t = 0
		c.hero.position = f.home + Vector2(rng.randf_range(-5, -1) * T, rng.randf_range(-2, 1) * T)
		c.hero.velocity = Vector2(0, -HeroSide.JUMP_SPEED * rng.randf())
		c.hero.ix = 1.0
		c.hero.jump_held = true
		await physics_frames(1)
		while not c.hero.is_on_floor() and c.hero.velocity.y < 500.0:
			await physics_frames(1)
			if f.mood in [V3Flyer.TELL, V3Flyer.DART]:
				begun += 1
				break
			if c.hero.is_on_floor():
				break
	c.hero.ix = 0.0
	check_eq(begun, 0, "200 jumps, none was started on in the air")


func test_one_blow_kills_it_for_this_visit() -> void:
	await _open()
	c.hero.position = f.position + Vector2(-34, 0)
	c.hero.facing = 1
	c.hero.attack_pressed = true
	await physics_frames(14)
	check(not is_instance_valid(f) or f.is_queued_for_deletion(), "one blow")
	c.rewind()
	await physics_frames(3)
	check_eq(c.monsters.get_child_count(), 0, "he woke at the lamp: still dead")
	await _open()
	check_eq(c.monsters.get_child_count(), 1, "back on the next visit")


func test_a_raised_lantern_draws_it_in_and_lowered_it_is_dazed() -> void:
	await _open()
	c.hero.position = c._cell_spot(Vector2i(14, 7))
	c.hero.tool_held = true
	check(await _until(V3Flyer.CIRCLE) >= 0, "it comes to the light")
	await physics_frames(90)
	for i in 120:
		await physics_frames(1)
		if f.mood != V3Flyer.CIRCLE or f.position.distance_to(c.hero.position) > 2.0 * T:
			check(false, "it left the light (%d, %.1f)" % [f.mood, f.position.distance_to(c.hero.position) / T])
			break
	check(f.darts == 0 and f.shoves == 0, "and does him no harm there")
	c.hero.tool_held = false
	check(await _until(V3Flyer.DAZE, 20) >= 0, "lowered: dazed")
	check(absi(await _until(V3Flyer.RETURN) - 50) <= 1, "for 50 frames")


func test_a_down_strike_bounces_off_it() -> void:
	await _open()
	c.hero.position = f.position + Vector2(0, -60)
	c.hero.velocity = Vector2(0, 60)
	await physics_frames(1)                          # off the floor first: a down strike needs air
	c.hero.iy = 1.0
	c.hero.attack_pressed = true
	var up := 0.0
	for i in 40:                                     # the kill stops everything for a moment
		await physics_frames(1)
		up = minf(up, c.hero.velocity.y)
	check(up < -300.0, "up he goes (%.0f)" % up)
	check(c.buried.size() == 1, "and it is dead")


## Heard from ten squares: nothing at all from eleven. Six legs: art/src/make_sexton.py draws three near and three far.
func test_its_wings_are_heard_from_ten_squares() -> void:
	await _open()
	for d in [[10.0, true], [12.0, false]]:
		c.hero.position = f.position - Vector2(d[0] * T, 0)
		check_eq(CaveSound.near(c, f.position, CaveSound.DRONE_FAR) > 0.0, d[1], "%d squares" % d[0])
	for s in ["sexton_whine", "sexton_thud", "sexton_crack", "sexton_tick"]:
		check(Audio.sfx_stream(s) != null, s)


## Fault b, 2027-01-01: dazed right over a floor it stood in it to its knees.
func test_dazed_over_a_floor_its_feet_stay_on_it() -> void:
	await _open()
	c.hero.position = c._cell_spot(Vector2i(3, 7))
	for high in [10.0, 15.0, 24.0]:
		f.position = Vector2(20.5, 8.0) * T - Vector2(0, high)
		f.to_mood(V3Flyer.DAZE)
		await physics_frames(20)
		for i in 25:
			check(8.0 * T - f.position.y >= V3Flyer.FEET - 0.6, "from %d px over it: its middle is %.1f px over the floor" % [high, 8.0 * T - f.position.y])
			await physics_frames(1)
