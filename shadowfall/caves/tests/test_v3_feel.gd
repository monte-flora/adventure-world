extends TestCase
## The heavier Hero of `format: 3` caves (HeroSide.FEEL_3): jump, mantle, heavy landing. The old feel has its
## own test (test_hero_feel.gd), which must never change.

const T := 32.0
const HEAD := "format: 3\nkit: earth\n"


static func room(w: int, h: int, step := 0, at := 8) -> String:
	var rows := PackedStringArray()
	for r in h:
		var row := "#" + ".".repeat(w - 2) + "#"
		if r == 0 or r == h - 1:
			row = "#".repeat(w)
		elif r >= h - 1 - step:
			row = "#" + ".".repeat(at - 1) + "#".repeat(w - at)
		if r == h - 2:
			row = "#..S" + row.substr(4)
		rows.append(row)
	return HEAD + "\n".join(rows)


func _open(text: String) -> HeroSide:
	Scenes.goto("cave", {"text": text})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	return h


func test_only_format_3_gets_the_new_hero() -> void:
	var h := await _open("theme: stone\n######\n#.S..#\n######")
	check(not Scenes.screen is CaveV3 and h.feel == HeroSide.FEEL_2, "an old cave keeps its scene and its feel")
	h = await _open(room(12, 8))
	check(Scenes.screen is CaveV3 and h.feel == HeroSide.FEEL_3, "format: 3 has the new ones")


func test_full_jump_2_69_high_and_4_12_far() -> void:
	var h := await _open(room(30, 10))
	var y0 := h.position.y
	h.ix = 1.0
	await physics_frames(20)
	check(absf(h.velocity.x - 6.5 * T) < 2.0, "runs 6.5 tiles a second (%.2f)" % (h.velocity.x / T))
	var x0 := h.position.x
	h.jump_pressed = true
	h.jump_held = true
	var top := y0
	var n := 0
	while n < 90:
		await physics_frames(1)
		n += 1
		top = minf(top, h.position.y)
		if n > 5 and h.is_on_floor():
			break
	check(absf((y0 - top) / T - 2.69) < 0.05, "2.69 high (%.3f)" % ((y0 - top) / T))
	check(absf((h.position.x - x0) / T - 4.12) < 0.12, "4.12 far (%.3f in %d frames)" % [(h.position.x - x0) / T, n])


func _climb_step(step: int, wait := 90) -> HeroSide:
	var h := await _open(room(20, 12, step, 8))
	h.ix = 1.0
	await physics_frames(50)                        # against the step
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(wait)
	h.ix = 0.0
	return h


func test_mantle_takes_a_lip_3_up_and_not_4() -> void:
	var h := await _climb_step(3)
	check(h.is_on_floor() and Scenes.screen.cell_of(h.position).y == 7 and h.position.x > 8 * T, "stands on the step 3 up (%s)" % str(h.position / T))
	h = await _climb_step(4)
	check(Scenes.screen.cell_of(h.position).y == 10, "4 up is out of reach (%s)" % str(h.position / T))


func test_mantle_off_and_3_is_too_high() -> void:
	var h := await _open(room(20, 12, 3, 8))
	h.feel = HeroSide.FEEL_3.duplicate()
	h.feel.mantle = 0
	h.ix = 1.0
	await physics_frames(50)
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(90)
	check(Scenes.screen.cell_of(h.position).y == 10, "a jump alone doesn't make 3")


func test_down_lets_go_of_the_lip() -> void:
	var h := await _open(room(20, 12, 3, 8))
	h.ix = 1.0
	await physics_frames(50)
	h.jump_pressed = true
	h.jump_held = true
	for i in 80:
		await physics_frames(1)
		if h.state == HeroSide.MANTLE:
			break
	check(h.state == HeroSide.MANTLE, "grabs")
	h.ix = 0.0
	h.iy = 1.0
	await physics_frames(40)
	check(Scenes.screen.cell_of(h.position).y == 10, "DOWN in the first frames lets go")


func test_a_long_fall_lands_heavily_without_a_wound() -> void:
	var h := await _open(HEAD + "########\n#..S...#\n" + "#......#\n".repeat(7) + "########")
	var hearts: int = Game.hearts
	h.ix = 1.0
	for i in 120:
		await physics_frames(1)
		if h.is_on_floor():
			break
	check(h.crouch > 0, "you crouch")
	await physics_frames(3)
	check(absf(h.velocity.x) < 1.0, "and can't run yet")
	h.jump_pressed = true
	await physics_frames(2)
	check(h.velocity.y < 0.0, "a jump still fires")
	check_eq(Game.hearts, hearts, "no heart lost")
