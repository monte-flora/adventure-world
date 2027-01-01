extends TestCase
## What the two test files of The Root Cellars share (test_v3_cellars.gd: the upper half, test_v3_stores.gd and test_v3_stores_ways.gd: the lower).

const CELLARS := "v3/02_the_root_cellars.txt"
const T := 32.0


func _cave() -> CaveV3:
	return Scenes.screen


func _open(foes := false) -> HeroSide:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": CELLARS, "foes": foes})
	await physics_frames(3)
	_cave().hero.set_meta("test", true)
	return _cave().hero


## "Back to the last niche" at this one, for a Hero who came from above: its niches are lit, its walls down and its two stones out of the way.
## (Else the robot goes back up for them, and out at the door it passes.)
func _back_to(niche: Vector2i) -> void:
	for n in _cave().niches:
		if n.y < 35 and n.x < 50:
			_cave().light_niche(n)
	for b in _cave().rubble:
		if b.cells[0].y < 40:
			for c in b.cells:
				_cave().set_letter(c, ".")
	_cave().light_niche(niche)
	_cave().rewind()
	for b in _cave().boulders.duplicate():
		if _cave().cell_of(b.home) in [Vector2i(12, 18), Vector2i(31, 22)]:
			_cave().boulders.erase(b)
			b.queue_free()
	await physics_frames(10)


func _run(changes: Array, start := Vector2i.ZERO) -> CaveRobot:
	var lf := LevelFile.load_file(Paths.level(CELLARS))
	var text := "format: 3\nkit: earth\n"
	var rows := lf.rows
	for c in changes:                                # [col, row, letter], [from, to] or [x0, x1, y0, y1, letter]
		if c.size() == 3:
			check(rows[c[1]][c[0]] != c[2], "the change changes something")
			rows[c[1]] = rows[c[1]].substr(0, c[0]) + c[2] + rows[c[1]].substr(c[0] + 1)
		elif c.size() == 5:
			for r in range(c[2], c[3] + 1):
				rows[r] = rows[r].substr(0, c[0]) + c[4].repeat(c[1] - c[0] + 1) + rows[r].substr(c[1] + 1)
		else:
			for r in rows.size():
				rows[r] = rows[r].replace(c[0], c[1])
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"text": text + "\n".join(rows), "foes": false})
	await physics_frames(2)
	if start != Vector2i.ZERO:
		Scenes.screen.hero.position = Scenes.screen._cell_spot(start)
		await physics_frames(10)
	var bot := CaveRobot.new(Scenes.screen)
	bot.beaten = await bot.run(self)
	return bot


func _stops(what: String, bot: CaveRobot, x0: int, x1: int, y0: int, y1: int) -> void:
	var at := bot.here()
	check(not bot.beaten and at.x >= x0 and at.x <= x1 and at.y >= y0 and at.y <= y1,
		"%s: stops in (%d-%d, %d-%d) (beaten %s, at %s)\n%s" % [what, x0, x1, y0, y1, bot.beaten, at, "\n".join(bot.log.slice(maxi(0, bot.log.size() - 25)))])


## Jump at every late frame, holding on: he never gets there.
func _never(what: String, from: Callable, d: float, there: Callable) -> void:
	for late in range(0, 10):
		Scenes.goto("cave", {"file": CELLARS, "foes": false})
		await physics_frames(3)
		var c: CaveV3 = Scenes.screen
		var h: HeroSide = c.hero
		h.set_meta("test", true)
		await from.call(c, h, late)
		h.ix = d
		h.iy = 0.0
		h.jump_pressed = true
		h.jump_held = true
		for i in 110:
			await physics_frames(1)
			if there.call(c, h):
				break
		check(not there.call(c, h), "%s, %d frames late (%s)" % [what, late, h.position / T])


## Off the edge at a run (col: the last square of floor), the jump `late` frames after the ground ends.
func _off(col: int, row: int, d: float) -> Callable:
	return func(c: CaveV3, h: HeroSide, late: int) -> void:
		h.position = c._cell_spot(Vector2i(col - int(d) * 3, row))
		await physics_frames(6)
		h.ix = d
		for i in 90:
			await physics_frames(1)
			if (h.position.x + d * 8.0 - (col * T + (T if d > 0 else 0.0))) * d > 0.0:
				break
		await physics_frames(late)


func _roots(col: float, row: int, d: float) -> Callable:
	return func(c: CaveV3, h: HeroSide, late: int) -> void:
		h.position = Vector2(col * T + 16.0, (row + late * 0.4) * T + 16.0)
		h.iy = -1.0
		await physics_frames(3)
		h.iy = 0.0
		h.ix = d
		await physics_frames(20)
