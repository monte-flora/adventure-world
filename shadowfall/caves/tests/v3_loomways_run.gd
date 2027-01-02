extends TestCase
## What the two test files of The Loomways share.

const LOOMWAYS := "v3/03_the_loomways.txt"
const T := 32.0
const SHUTTLE := Vector2i(26, 5)
const BALE := Vector2i(31, 57)
const LOOM := Vector2i(62, 15)
const CLOTH := Vector2i(62, 56)


func _cave() -> CaveV3:
	return Scenes.screen


func _open(foes := false) -> HeroSide:
	CaveV3.lend_powers(LOOMWAYS)
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": LOOMWAYS, "foes": foes})
	await physics_frames(3)
	_cave().hero.set_meta("test", true)
	return _cave().hero


func _line(cell: Vector2i) -> Dictionary:
	return _cave().webs.lines.filter(func(l): return cell in l.cells)[0]


func _put(h: HeroSide, x: float, row: int) -> void:
	h.state = HeroSide.NORMAL
	h.position = Vector2(x * T + 16.0, (row + 1) * T - h.size.y / 2.0 - 0.2)
	h.velocity = Vector2.ZERO
	h.ix = 0.0
	h.iy = 0.0
	h.jump_held = false
	h.fall_top = h.position.y


func _cut(cell: Vector2i) -> void:
	var l := _line(cell)
	_cave().webs.cut(cell)
	for i in 300:
		await physics_frames(1)
		if i > V3Webs.SNAP + 2 and not l.load.falling:
			break
	await physics_frames(6)
