extends TestCase
## What the two test files of The Dripping Stair share.

const STAIR := "v3/04_the_dripping_stair.txt"
const T := 32.0
const LINE := 64                                 # the pale line: the lake's top row


func _cave() -> CaveV3:
	return Scenes.screen


func _open(foes := false) -> HeroSide:
	CaveV3.lend_powers(STAIR)
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": STAIR, "foes": foes})
	await physics_frames(60)                        # (the log in the fifth flight comes up)
	_cave().hero.set_meta("test", true)
	return _cave().hero


func _put(h: HeroSide, x: float, row: int) -> void:
	h.state = HeroSide.NORMAL
	h.position = Vector2(x * T + 16.0, (row + 1) * T - h.size.y / 2.0 - 0.2)
	h.velocity = Vector2.ZERO
	h.ix = 0.0
	h.iy = 0.0
	h.jump_held = false
	h.fall_top = h.position.y


## Break the dam and wait until the lake lies still.
func _flood() -> void:
	_cave().dams[0].t = 1
	for i in 900:
		await physics_frames(1)
		if _cave().dams[0].t > CaveV3.RUMBLE and _cave().filling.is_empty() and _cave().draining.is_empty():
			break
	await physics_frames(180)


func _cut() -> void:
	var l: Dictionary = _cave().webs.lines[0]
	_cave().webs.cut(l.cells[0])
	for i in 300:
		await physics_frames(1)
		if i > V3Webs.SNAP + 2 and not l.load.falling:
			break
	await physics_frames(60)


## Take-offs and dash moments, all tried: how many of them end standing in `box`. [good, all]
func _sweep(from: Vector2i, edge: float, d: int, box: Rect2i, lates: Array, offs: Array, lift := 0.0) -> Array:
	var h := _cave().hero
	var good := 0
	for off in offs:
		for late in lates:
			_put(h, from.x, from.y)
			h.position.y -= lift                            # (the log lies a little over the line)
			await physics_frames(24)
			var pressed := -1
			for i in 200:
				h.ix = d
				if pressed < 0 and (h.position.x - edge * T) * d >= off:
					h.jump_pressed = true
					h.jump_held = true
					pressed = i
				if pressed >= 0 and i - pressed == late:
					h.facing = d
					h.dash_pressed = true
				await physics_frames(1)
				if pressed >= 0 and i > pressed + 8 and h.is_on_floor() and box.has_point(_cave().cell_of(h.position)):
					good += 1
					break
				if pressed >= 0 and i > pressed + 12 and ((h.state == HeroSide.NORMAL and h.is_on_floor()) or _cave().deep(h)):
					break
	return [good, offs.size() * lates.size()]
