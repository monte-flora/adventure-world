class_name V3Light
## What the lantern wakes in a `format: 3` cave (docs/teen/redesign/caves_v3.md 3.1): glow caps, which hold a light for a
## while, and bats asleep on a roof, which fly at whoever wakes them. And a floor of pale roots, which light takes away.
## They count and move; the `draw` functions are called by v3_look.gd.

const T := 32.0
const GLOW := Color("c4dcbc")                    # pale green-white: the only light down here that is not fire


## `g`: a dark fungus. A lantern held up (or a lit niche) lights it; it burns on alone, and opens what is near it.
class Cap extends RefCounted:
	const BURN := 600                              # frames it glows once the lantern is gone...
	const FADE := 60                               # ...then it dies down over these
	const REACH := 3.0                             # tiles
	const POOL := 120.0
	var cave
	var cell := Vector2i.ZERO
	var left := 0
	var bright := false                            # in a guardian's hall: a far bigger light, and it reaches further
	var kept := false                              # it burns for good (a guardian's hall, afterwards)
	var pool: LightPool

	func _init(c, at: Vector2i) -> void:
		cave = c
		cell = at

	func burning() -> bool:
		return left > FADE

	func reach() -> float:
		return 4.5 if bright else REACH

	## 0 dark .. 1 full
	func glow() -> float:
		return clampf(float(left) / FADE, 0.0, 1.0)

	func tick() -> void:
		var was := left
		left = BURN + FADE if kept or cave.lit_by(cell, cave.lamps().map(func(l): return [l[0], l[1] + (1.5 if bright else 0.0)])) else maxi(0, left - 1)
		if was == 0 and left > 0:
			Juice.burst(cave, cave.cell_rect(cell).get_center(), GLOW, 9, 26.0, 0.9, 2.0, -20.0)
			pool = cave.light.add_crystal(cave, cave.cell_rect(cell).get_center(), POOL)
		if pool:
			pool.radius = (300.0 if bright else POOL) * (0.25 + 0.75 * glow())
			if left == 0:
				pool.queue_free()
				pool = null


## `b`: bats asleep under a roof. The lantern held up near them, or a crash: they stir, then the whole flock comes down
## past you and throws you back the way it flies. It costs no heart. After a while they hang there again.
class Roost extends RefCounted:
	const NEAR := 4.0                              # tiles: a raised lantern this close, with nothing between
	const HEARS := 3.5
	const RUSTLE := 40
	const DIVE := 12                               # frames from the roof down to you...
	const LONG := 8.0                              # ...then so many tiles level
	const SPEED := 10.0                            # tiles a second
	const SHOVE := 4.0                             # tiles
	const BACK := 480
	const FLOCK := Vector2(64, 44)
	enum {ASLEEP, STIR, FLY, GONE, LEFT}
	var cave
	var cell := Vector2i.ZERO
	var state := ASLEEP
	var t := 0
	var dir := 1.0
	var from := Vector2.ZERO                       # where the dive ends and the level flight begins
	var pos := Vector2.ZERO
	var push := 0.0                                # px of the shove still to come
	var met := false

	func _init(c, at_cell: Vector2i) -> void:
		cave = c
		cell = at_cell

	func at() -> Vector2:
		return cave.cell_rect(cell).get_center()

	func wake() -> void:
		if state == ASLEEP:
			state = STIR
			t = 0

	## Out through the roof, for good.
	func leave() -> void:
		if state != LEFT:
			state = LEFT
			t = 0

	func sleep() -> void:
		state = ASLEEP
		t = 0
		push = 0.0

	func sees_the_lantern() -> bool:
		var h: HeroSide = cave.hero
		return h.raised >= 1.0 and h.position.distance_to(at()) <= NEAR * T and cave.clear_line(h.position, at())

	func tick() -> void:
		t += 1
		match state:
			ASLEEP:
				if sees_the_lantern():
					wake()
			STIR:
				if t % 9 == 1:
					cave.juice.dust(at() + Vector2(0, -8), 3)
				if t >= RUSTLE:
					_burst()
			FLY:
				_fly()
			GONE:
				if t >= BACK and not sees_the_lantern():
					sleep()
		if push > 0.0:
			_shove()

	## Out over you, away from their roof; right under it, back the way you came.
	func _burst() -> void:
		var h: HeroSide = cave.hero
		var dx := h.position.x - at().x
		dir = signf(dx) if absf(dx) > 1.25 * T else -float(h.facing)
		var y := clampf(h.position.y, at().y, at().y + 6.0 * T)
		from = Vector2(h.position.x if absf(dx) < 7.0 * T else at().x, y) - Vector2(dir * 1.5 * T, 0)
		pos = at()
		state = FLY
		t = 0
		met = false

	func _fly() -> void:
		var h: HeroSide = cave.hero
		if t <= DIVE:
			pos = at().lerp(from, smoothstep(0.0, 1.0, float(t) / DIVE))
		else:
			pos.x += dir * SPEED * T / 60.0
		if not met and t > DIVE / 2 and Rect2(pos - FLOCK / 2.0, FLOCK).intersects(h.rect()) \
				and h.state not in [HeroSide.DASH, HeroSide.CLIMB, HeroSide.ROPE, HeroSide.MANTLE]:
			met = true
			push = SHOVE * T
			cave.juice.shake.add(3, 8)
		if t > DIVE + LONG / SPEED * 60.0:
			state = GONE
			t = 0

	## Carried along with them: no steering, no lantern, until it is over or a wall stops you.
	func _shove() -> void:
		var h: HeroSide = cave.hero
		var by := minf(push, SPEED * T / 60.0)
		push -= by
		h.hurt_lock = maxi(h.hurt_lock, 2)
		h.velocity.x = 0.0
		if h.move_and_collide(Vector2(dir * by, 0)) != null:
			push = 0.0


# ---------------------------------------------------------------- drawing

static var _soft: GradientTexture2D

## A soft round light, white in the middle.
static func _blaze() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.width = 256
		_soft.height = 256
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
	return _soft


## A bright cap's light, drawn over the dark: it floods the hall.
static func draw_blaze(ci: CanvasItem, c: Cap, clock: int) -> void:
	var beat := c.glow() * (0.94 + 0.06 * sin(clock * 0.07 + c.cell.x))
	if c.left < Cap.FADE and (c.left / 5) % 3 == 0:
		beat *= 0.3                                 # it gutters as it dies
	if beat <= 0.0:
		return
	var mid := Vector2(c.cell) * T + Vector2(T / 2.0, T - 16.0)
	for r in [[340.0, 0.15], [170.0, 0.2], [52.0, 0.35]]:
		ci.draw_texture_rect(_blaze(), Rect2(mid - Vector2(r[0], r[0]), Vector2(r[0], r[0]) * 2.0), false, Color(GLOW.lerp(Color.WHITE, 0.3), r[1] * beat))


static func draw_cap(look: V3Look, ci: CanvasItem, c: Cap, alpha: float) -> void:
	var foot := look._floor(c.cell)
	var g := c.glow()
	if g > 0.0:
		for i in 20:
			ci.draw_circle(foot + Vector2(0, -10), 62.0 - i * 3.0, Color(GLOW, 0.011 * g * alpha))
	var tint := Color(0.55, 0.58, 0.56).lerp(Color(1.7, 1.8, 1.55) if c.bright else Color(1.25, 1.35, 1.2), g)
	if not look.stamp(ci, "cap", foot + Vector2(0, 5), c.cell, {"tint": Color(tint, alpha), "flip": false}):
		for q in [[-10, 9, 6], [0, 16, 8], [9, 11, 6]]:
			var top := foot + Vector2(q[0], -q[1])
			var col := look.ramp[4].lerp(GLOW, 0.25 + 0.75 * g)
			ci.draw_line(foot + Vector2(q[0] * 0.8, 2), top, Color(col.darkened(0.3), alpha), 3.0)
			ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-q[2], 1), top + Vector2(-q[2] * 0.6, -4), top + Vector2(0, -6), top + Vector2(q[2] * 0.6, -4), top + Vector2(q[2], 1)]), Color(col, alpha))
	if g > 0.0:                                     # spores that carry the light up
		for i in 5:
			var k := fposmod(look.clock * 0.008 + i / 5.0, 1.0)
			ci.draw_rect(Rect2(foot + Vector2(sin(i * 2.4 + k * 5.0) * 13.0, -12.0 - k * 34.0), Vector2(2, 2)), Color(GLOW, 0.7 * g * alpha * (1.0 - k)))


static func _bat(ci: CanvasItem, p: Vector2, wing: float, size: float, col: Color) -> void:
	var up := wing * size
	for side in [-1.0, 1.0]:                        # two triangles a wing: no outline that could cross itself
		var tip := p + Vector2(side * size * 1.1, -up)
		var low := p + Vector2(side * size * 0.8, size * 0.25 - up * 0.3)
		for tri in [[p + Vector2(side * size * 0.25, 0), tip, low], [p + Vector2(side * size * 0.25, 0), low, p + Vector2(0, size * 0.4)]]:
			ci.draw_primitive(PackedVector2Array(tri), PackedColorArray([col, col, col]), PackedVector2Array())
	ci.draw_circle(p, size * 0.28, col)


static func draw_roost(look: V3Look, ci: CanvasItem, b: Roost, alpha: float) -> void:
	if b.state in [Roost.ASLEEP, Roost.STIR] or (b.state == Roost.GONE and b.t > Roost.BACK - 40):
		var top := Vector2(b.cell) * T + Vector2(T / 2.0, 0)
		var a := alpha * (1.0 if b.state != Roost.GONE else (b.t - Roost.BACK + 40) / 40.0)
		var stir := b.state == Roost.STIR
		var shake := Vector2(sin(look.clock * 2.6) * 1.8, sin(look.clock * 1.7)) if stir else Vector2(0, sin(look.clock * 0.03 + b.cell.x) * 0.6)
		if not look.stamp(ci, "roost", top + shake + Vector2(0, -7), b.cell, {"hang": true, "tint": Color(1, 1, 1, a)}):
			for i in 5:
				var p := top + shake + Vector2((i - 2) * 10.0, -3.0 + 3.0 * V3Look.rnd(b.cell, i))
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(5, 0), p + Vector2(5, 11), p + Vector2(0, 20), p + Vector2(-5, 11)]), Color(look.ramp[2], a))
				ci.draw_line(p + Vector2(-4, 1), p + Vector2(-1, 17), Color(look.ramp[4], a), 1.5)
		if stir:                                     # eyes open, wings let go
			for i in 6:
				var q := top + Vector2((V3Look.rnd(b.cell, i) - 0.5) * 48.0, 8.0 + 8.0 * V3Look.rnd(b.cell, i + 9))
				ci.draw_rect(Rect2(q, Vector2(1.5, 1.5)), Color(look.BONE, a))
				ci.draw_rect(Rect2(q + Vector2(4, 0), Vector2(1.5, 1.5)), Color(look.BONE, a))
				if b.t > 14 and i < 4:
					_bat(ci, q + Vector2(0, 6), sin(look.clock * 0.9 + i), 7.0, Color(look.ramp[1], a))
	elif b.state == Roost.LEFT and b.t < 90:         # up and away
		for i in 18:
			var key := Vector2i(i, b.cell.x)
			var p := b.at() + Vector2((V3Look.rnd(key) - 0.2) * b.t * 5.0 + 40.0, -b.t * (3.0 + 2.0 * V3Look.rnd(key, 1)) + sin(look.clock * 0.35 + i * 1.9) * 6.0)
			_bat(ci, p, sin(look.clock * 0.8 + i * 2.1), 7.0 + 5.0 * V3Look.rnd(key, 2), Color(look.ramp[1], alpha))
	elif b.state == Roost.FLY:
		for i in 18:
			var key := Vector2i(i, b.cell.x)
			var off := Vector2((V3Look.rnd(key) - 0.5) * 100.0, (V3Look.rnd(key, 1) - 0.5) * 58.0 + sin(look.clock * 0.35 + i * 1.9) * 6.0)
			var near := clampf(float(b.t) / Roost.DIVE, 0.15, 1.0)
			var p := b.pos + off * near
			_bat(ci, p, sin(look.clock * 0.8 + i * 2.1), 7.0 + 5.0 * V3Look.rnd(key, 2), Color(look.ramp[2 if i % 3 == 0 else 1], alpha))
			if i % 3 == 0:
				ci.draw_rect(Rect2(p + Vector2(b.dir * 2.0, -1), Vector2(1.5, 1.5)), Color(look.BONE, alpha))


## Pale roots laid across a gap: is this patch a floor (wider than it is high)?
static func is_floor(cells: Array) -> bool:
	var xs := cells.map(func(c): return c.x)
	var ys := cells.map(func(c): return c.y)
	return xs.max() - xs.min() > ys.max() - ys.min() + 1


## They reach over from both banks and knot in the middle; light makes each half draw back to its own bank and hang.
static func draw_root_floor(ci: CanvasItem, look: V3Look, r: Dictionary) -> void:
	var a: Vector2i = r.cells[0]
	var z := a
	for c in r.cells:
		a = Vector2i(mini(a.x, c.x), mini(a.y, c.y))
		z = Vector2i(maxi(z.x, c.x), maxi(z.y, c.y))
	var tied := look.hung.any(func(s): return s.at == a)      # a pale stone: what is left of it curls up against the two roots that hold it
	var into := lerpf(-12.0, 7.0, r.open) if tied else -12.0
	var x0 := a.x * T + into
	var x1 := (z.x + 1) * T - into
	var loose := func(c: Vector2i) -> bool: return not tied and not look.cave.solid(look.cave.letter(c)) and look.cave.letter(c) != "r"
	var bare := {1.0: loose.call(a + Vector2i.LEFT), -1.0: loose.call(Vector2i(z.x + 1, a.y))}      # an end in open air: nothing is left there
	var y := a.y * T
	var many := 9
	for i in many:
		var key := Vector2i(i, a.x)
		var k := smoothstep(V3Look.rnd(key, 7) * 0.2, V3Look.rnd(key, 7) * 0.2 + 0.75, r.open)
		var shade := V3Look.rnd(key, 6)
		var wide: float = [12.0, 7.0, 9.0, 4.5, 8.0, 4.0, 6.0, 3.0, 4.0][i] + 2.0 * V3Look.rnd(key, 2)
		var depth := 4.0 + i * 2.3                      # the thick ones on top: you walk on those
		var col := look.PALE.lerp(Color("5c5347"), 0.5 * shade + 0.02 * i)
		for side in [1.0, -1.0]:
			var pts := PackedVector2Array()
			var p := Vector2(x0 if side > 0 else x1, y + depth + 3.0)
			var way := 0.0
			var long: float = (x1 - x0) * lerpf(0.5 + 0.12 * V3Look.rnd(key, 4), 0.14, k)
			var n := 14
			for j in n + 1:
				pts.append(p)
				var t := float(j) / n
				way = lerpf(sin(t * (6.0 + 3.0 * shade) + key.x * 2.0) * (0.2 + 0.05 * i), 1.45 * minf(1.0, t * 1.6) + sin(t * 9.0 + i) * 0.3, k)
				p += Vector2(cos(way) * side, sin(way)) * long / n
				if k < 0.05:
					p.y = clampf(p.y, y + 3.0, y + 26.0)
			look.strip(ci, pts, wide, wide * 0.55, Color(col, 1.0 - k) if bare[side] else col, "pale", V3Look.rnd(key, 5) * 60.0)
		if k < 0.5 and i % 2 == 0:                        # fine hairs hanging under it
			for j in 6:
				var q := Vector2(lerpf(x0, x1, (j + V3Look.rnd(key, j + 10)) / 6.0), y + 18.0)
				ci.draw_line(q, q + Vector2(3.0 * sin(key.x + j), 9.0 + 9.0 * V3Look.rnd(key, j)), Color(col, 0.6), 1.0)
