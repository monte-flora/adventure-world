extends TestCase
## The tally beam (`===#===`) of `format: 3` caves: a plank across a stone, the heavier side goes down.

const T := 32.0
const ROOM := "format: 3\nkit: earth\n##################\n##################\n####.#####.......#\n####.#####.......#\n####.#####.......#\n#..S.#####.......#\n#....#####.......#\n####.#####.......#\n####...###.......#\n####.............#\n####.............#\n####===#===..O...#\n##################"
const FLOOR := 11
const MID := 7.5 * T


func _open() -> HeroSide:
	Game.hearts = Game.max_hearts
	Scenes.goto("cave", {"text": ROOM, "foes": false})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	return h


func _cave() -> CaveV3:
	return Scenes.screen


func _beam() -> V3Props.Beam:
	return _cave().beams[0]


func _put(h: HeroSide, x: float, feet: float) -> void:
	h.position = Vector2(x, feet - h.size.y / 2.0 - 0.5)
	h.velocity = Vector2.ZERO
	h.fall_top = h.position.y


## The stone on this end, where he would leave it.
func _pin(x: float) -> V3Props.Boulder:
	var b: V3Props.Boulder = _cave().boulders[0]
	_beam().side = 1 if x > MID else -1
	_beam().tilt = _beam().side
	_beam()._lie()
	b.position.x = x
	b._lie()
	return b


func test_it_tips_in_24_frames_and_carries_him() -> void:
	var h := await _open()
	var b := _beam()
	check_eq([b.side, b.tilt], [-1, -1.0], "west end down")
	_put(h, MID + 2.5 * T, b.top(MID + 2.5 * T) - 8.0)
	var n := 0
	for i in 90:
		await physics_frames(1)
		if b.side == 1:
			n += 1
			check(absf(h.rect().end.y - b._under(h)) < 7.0 , "he goes down with it (%s)" % (h.rect().end.y - b._under(h)))
			if b.tilt == 1.0:
				break
	check(absi(n - V3Props.Beam.TIPS) <= 1, "24 frames (%d)" % n)
	await physics_frames(10)
	check(h.is_on_floor() and h.rect().end.y > FLOOR * T + 4.0, "he is down at the floor end")


func test_alone_he_never_stays_on_a_raised_end_nor_gets_to_the_ledge() -> void:
	var h := await _open()
	var b := _beam()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_cave().boulders[0].position.x = 15.5 * T        # out of his way
	var most := 0
	for walk in 200:
		b.mend()
		if walk % 2:                                  # its east end down already: he runs up it, and leaps
			b.side = 1
			b.tilt = 1.0
			b._lie()
		_put(h, (11.5 - 0.02 * walk) * T, (FLOOR + 1) * T)
		var up := 0
		var leap := 20 + walk / 4
		for i in 110:
			if walk % 4 == 3:                          # the best there is: a leap for its far end, and up again as he lands
				h.ix = -1.0
				h.jump_held = i >= leap
				h.jump_pressed = i == leap or (i > leap + 15 and b.holds(h))
			elif i % 10 == 0:
				h.ix = -1.0 if rng.randf() < 0.65 else 1.0
				h.jump_held = rng.randf() < 0.5
				h.jump_pressed = h.jump_held
			await physics_frames(1)
			up = up + 1 if b.holds(h) and absf(h.position.x - MID) > 0.5 * T and signf(h.position.x - MID) != signf(b.tilt) else 0
			most = maxi(most, up)
			if h.position.y < 7.0 * T and h.position.x < 4.0 * T:
				check(false, "on the ledge without the stone (walk %d, leap at %d)" % [walk, leap])
				break
	check(most <= V3Props.Beam.TIPS, "on a raised end for %d frames at most" % most)


func test_a_stone_on_the_low_end_holds_the_other_end_up() -> void:
	for side in [-1, 1]:
		for off in [2.0, 2.5, 3.0]:
			var h := await _open()
			_pin(MID + side * off * T)
			_put(h, MID - side * 3.4 * T, _beam().top(MID - side * 3.4 * T) - 8.0)
			await physics_frames(600 if off == 2.0 else 60)
			check(_beam().tilt == side and _beam().holds(h), "stone %s at %s: it holds him" % [side, off])


func test_he_rolls_the_stone_on_and_climbs_to_the_ledge_and_pulls_it_off() -> void:
	var h := await _open()
	var b := _beam()
	var o: V3Props.Boulder = _cave().boulders[0]
	_put(h, 14.5 * T, (FLOOR + 1) * T)
	h.ix = -1.0
	await physics_frames(240)
	check(o.rect().position.x >= 11.0 * T - 1.0, "no stone rolls up or under a raised end (%s)" % (o.position.x / T))
	h.ix = 0.0
	b.side = 1
	await physics_frames(30)
	h.ix = -1.0
	await physics_frames(420)
	check(absf(o.position.x - (MID + 2.0 * T)) < 3.0, "it stops at the stone in the middle (%s)" % (o.position.x / T))
	check(absf(o.rect().end.y - b.top(o.position.x)) < 0.1, "it lies on the plank")
	_put(h, 4.5 * T, b.top(4.5 * T) - 4.0)
	await physics_frames(10)
	h.ix = -1.0
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(80)
	check(h.position.x < 4.0 * T and h.position.y < 7.0 * T, "off the raised end onto the ledge (%s)" % (h.position / T))
	h.jump_held = false
	_put(h, o.position.x + 28.0, b.top(o.position.x + 16.0))
	h.facing = -1
	h.ix = 0.0
	h.interact_held = true
	await physics_frames(10)
	h.ix = 1.0
	await physics_frames(160)
	h.interact_held = false
	h.ix = 0.0
	check(o.rect().position.x > 10.5 * T, "pulled off again (%s, he %s)" % [o.position / T, h.position / T])
	_put(h, 5.5 * T, 9.0 * T)
	await physics_frames(80)
	check_eq(b.tilt, -1.0, "and it tips again")


func test_it_lies_on_its_stone_and_home_again_with_the_rest() -> void:
	var h := await _open()
	var b := _beam()
	_put(h, MID + 2.5 * T, b.top(MID + 2.5 * T) - 8.0)
	for i in 60:
		await physics_frames(1)
		check(absf(b.top(MID) - ((FLOOR + 1) * T - V3Props.Beam.MIDDLE)) < 0.1, "its middle never leaves the stone")
		check(absf(tan(b.rotation) * b.half - b.tilt * V3Props.Beam.MIDDLE) < 0.1, "drawn as it is walked on")
	check(absf(b.top(MID + b.half) - (FLOOR + 1) * T) < 0.1, "its low end lies on the floor")
	_cave().rewind()
	check_eq([b.side, b.tilt], [-1, -1.0], "as it was")
