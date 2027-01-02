class_name V3WebsMoves
extends RefCounted
## What the cave robot does with the dash and with web lines (the Weepingwold): the leap (a jump with a dash at its
## top), the skim (a dash along rotten laths, which weighs nothing), and the stroke that lets a hung load fall.
## v3_moves.gd asks it. Like the rest of the robot it only presses buttons.

const T := 32.0
const LEAP := {1: 6, 0: 9}                       # squares across, by squares up (lower: 9); 2 up he jumps, or misses it half the time
const WIDE := 8                                  # from here on he jumps from the very edge
const SKIM := 3                                  # laths in one dash

var bot: CaveRobot
var cave: CaveV3
var h: HeroSide
var m: V3Moves


func _init(moves_of: V3Moves) -> void:
	m = moves_of
	bot = m.bot
	cave = m.cave
	h = m.h


## The moves from a square he stands on. He dashes only where the level counts on it (`needs: dash`): any other cave has to
## be finished without, by a player who has the power too.
func moves(c: Vector2i, out: Array) -> void:
	if not Game.has_ability("dash") or "dash" not in cave.level.needs():
		return
	for dy in range(-4, 2):
		var near: int = 3 if dy > 0 else (4 if dy >= -1 else 5)
		for d in [-1, 1]:
			for dx in range(near + 1, LEAP.get(dy, 9) + 1):
				var t := c + Vector2i(d * dx, -dy)
				if not m.lands(t) or (dy == 0 and bot._walkable(c, t)) or (dx >= WIDE and m.lands(c + Vector2i(d, 0))):
					continue
				var top := mini(c.y, t.y)
				if _open(c.x, t.x, top - 3, top) and _open(c.x, c.x, top - 3, c.y) and _open(t.x, t.x, top - 3, t.y):
					out.append(["dash_leap", t])
	for d in [-1, 1]:
		var n := 0
		while n <= SKIM and cave.letter(c + Vector2i(d * (n + 1), 1)) == "_":
			n += 1
		var t := c + Vector2i(d * (n + 1), 0)
		if n > 0 and n <= SKIM and cave.letter(c + Vector2i.DOWN) != "_" and m.lands(t) and bot._walkable(c, t):
			out.append(["skim", t])


## A load is a floor to whoever comes from over it: no jump down goes through one.
func past_loads(c: Vector2i, out: Array) -> Array:
	if cave.webs.lines.is_empty():
		return out
	return out.filter(func(o): return o[0] not in ["jump", "leap", "dash_leap"] or o[1].y <= c.y or not _through(c, o[1]))


func _through(c: Vector2i, t: Vector2i) -> bool:
	for l in cave.webs.lines:
		var row := floori((l.load.position.y - 4.0) / T)      # the one he stands in on it
		if row < c.y - 2 or row >= t.y:                       # (nor past one that hangs beside him: he lands on it)
			continue
		for x in range(mini(c.x, t.x), maxi(c.x, t.x) + 1):
			if x != c.x and x * T >= l.load.position.x - 1.0 and (x + 1) * T <= l.load.position.x + l.load.width + 1.0:
				return true
	return false


func _open(c0: int, c1: int, r0: int, r1: int) -> bool:
	for x in range(mini(c0, c1), maxi(c0, c1) + 1):
		for y in range(r0, r1 + 1):
			if not m.air(Vector2i(x, y)):
				return false
	return true


func did(kind: String, t: Vector2i) -> bool:
	match kind:
		"dash_leap":
			await _leap(t)
		"skim":
			await _skim(t)
		_:
			return false
	if not bot._done():
		h.jump_held = false
		h.ix = 0.0
		h.iy = 0.0
	return true


func _ready_to_dash() -> bool:
	await bot._center_on(bot.here())
	while not bot._done() and h.dash_cool > 0:
		await bot._frames()
	return not bot._done()


func _leap(t: Vector2i) -> void:
	if not await _ready_to_dash():
		return
	var tx := bot._cx(t)
	var side := signf(tx - h.position.x)
	if absi(t.x - bot.here().x) >= WIDE:
		await _to_the_edge(side)
		if bot._done():
			return
	h.ix = side
	h.jump_pressed = true
	h.jump_held = true
	var dashed := false
	var up := false                                  # a hand may be late on the jump: no dash before it
	for i in 120:
		await bot._frames()
		if bot._done():
			return
		up = up or h.velocity.y < -40.0
		var dx := tx - h.position.x
		var low := h.position.y + h.size.y / 2.0 > (t.y + 1) * T - 26.0 and h.velocity.y > 0.0
		if not dashed and h.state == HeroSide.NORMAL and dx * side > 10.0 and ((up and dx * side > 4.0 * T and h.velocity.y > -40.0) or low):
			dashed = true
			h.facing = int(side)
			h.dash_pressed = true
		h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
		if i > 4 and h.is_on_floor() and h.state == HeroSide.NORMAL:
			break


func _to_the_edge(side: float) -> void:
	var edge := bot._cx(bot.here()) + side * (T / 2.0 - h.size.x / 2.0 - 1.0)
	for i in 20:
		h.ix = clampf((edge - h.position.x) / 12.0, -1.0, 1.0)
		await bot._frames()
		if bot._done() or absf(edge - h.position.x) < 2.0:
			break


## Up to the edge, and over in one dash.
func _skim(t: Vector2i) -> void:
	if not await _ready_to_dash():
		return
	var tx := bot._cx(t)
	var side := signf(tx - h.position.x)
	await _to_the_edge(side)
	if bot._done():
		return
	h.facing = int(side)
	h.ix = side
	h.dash_pressed = true
	for i in 40:
		await bot._frames()
		var dx := tx - h.position.x
		if bot._done() or (i > 1 and h.state == HeroSide.NORMAL and h.is_on_floor() and absf(dx) < 5.0):
			break
		if h.state != HeroSide.DASH:
			h.ix = clampf(dx / 8.0, -1.0, 1.0)


## A line in reach of the sword from a square there is a way to: go, cut, and wait until the load lies still. One he
## can cut from its own load comes first: that one is a ride.
func cut_a_line(ways: Dictionary) -> bool:
	var best := _next_line(ways)
	if best.is_empty():
		return false
	bot.log.append("cut the line %s from %s" % [str(best.line.cells[0]), str(best.from)])
	if await m._go([best.from]):
		await bot._center_on(bot.here())
		for i in 5:
			if bot._done() or best.line.cut > 0:
				break
			h.facing = best.face
			h.attack_pressed = true
			await bot._frames(20)
		var at: float = -INF
		for i in 300:
			await bot._frames()
			if bot._done() or (i > 20 and not best.line.load.falling and absf(best.line.load.position.y - at) < 0.2):
				break
			at = best.line.load.position.y
		if not bot._done():
			await bot._frames(10)
	return true


## {line, from: where he stands to cut it, face}, or {} when he gets to none.
func _next_line(ways: Dictionary) -> Dictionary:
	var best := {}
	var least := 1 << 30
	for l in cave.webs.lines:
		if l.cut > 0:
			continue
		for cell: Vector2i in l.cells:
			for x in [-1, 1]:
				for y in [0, 1]:
					var c := cell + Vector2i(x, y)
					if not ways.has(c) or not m.lands(c):
						continue
					var on: bool = c.y == l.load.home.y - 1 and c.x >= l.load.home.x and c.x < l.load.home.x + int(l.load.width / T)
					var n: int = ways[c] + (0 if on else 1000)
					if n < least:
						least = n
						best = {"line": l, "from": c, "face": -x}
	return best


## How far he has to go for the next line (999: there is none).
func how_far(ways: Dictionary) -> int:
	var best := _next_line(ways)
	return 999 if best.is_empty() else ways[best.from]
