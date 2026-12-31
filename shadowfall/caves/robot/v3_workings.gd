class_name V3Workings
extends RefCounted
## What the cave robot knows about the lands past Emberhold: the leap (a jump with a dash in it), the climb between two
## walls 2 to 4 squares apart, and stones that have a long road: down holes, through floors, onto a kibble.
## v3_moves.gd asks it. Like the rest of the robot it only presses buttons.

const T := 32.0
const LEAP := {2: 5, 1: 6, 0: 7}                 # squares across with a dash, by squares up (lower: 8)
const DEEPEST := 4                               # falls a stone's road may have

var bot: CaveRobot
var cave: CaveV3
var h: HeroSide
var m: V3Moves


func _init(moves: V3Moves) -> void:
	m = moves
	bot = m.bot
	cave = m.cave
	h = m.h


# ---------------------------------------------------------------- the map

func moves(c: Vector2i) -> Array:
	var out := []
	if not m.support(c + Vector2i.DOWN):
		return out
	if Game.has_ability("dash"):
		_leaps(c, out)
	if Game.has_ability("climb"):
		_climbs(c, out)
	return out


func _open(c0: int, c1: int, r0: int, r1: int) -> bool:
	for x in range(mini(c0, c1), maxi(c0, c1) + 1):
		for y in range(r0, r1 + 1):
			if not m.air(Vector2i(x, y)):
				return false
	return true


func _leaps(c: Vector2i, out: Array) -> void:
	for dy in range(-4, 3):
		var near: int = 3 if dy > 0 else (4 if dy >= -1 else 5)
		for d in [-1, 1]:
			for dx in range(near + 1, LEAP.get(dy, 8) + 1):
				var t := c + Vector2i(d * dx, -dy)
				if not m.lands(t) or (dy == 0 and bot._walkable(c, t)):
					continue
				var top := mini(c.y, t.y)
				if _open(c.x, t.x, top - 3, top) and _open(c.x, c.x, top - 3, c.y) and _open(t.x, t.x, top - 3, t.y):
					out.append(["leap", t])


## The air between two walls in this row: its left square and right square, or nothing when it is no chimney.
func _slot(c: Vector2i) -> Vector2i:
	if not m.air(c):
		return Vector2i(-1, -1)
	var a := c.x
	var b := c.x
	while m.air(Vector2i(a - 1, c.y)) and b - a < 6:
		a -= 1
	while m.air(Vector2i(b + 1, c.y)) and b - a < 6:
		b += 1
	var grip := cave.letter(Vector2i(a - 1, c.y)) == "#" and cave.letter(Vector2i(b + 1, c.y)) == "#"
	return Vector2i(a, b) if grip and b - a >= 1 and b - a <= 3 else Vector2i(-1, -1)


func _climbs(c: Vector2i, out: Array) -> void:
	for up in [3, 4, 5]:
		var y: int = c.y - up
		var s := _slot(Vector2i(c.x, y))
		if s.x < 0 or not _open(c.x, c.x, y, c.y):
			continue
		var wall: bool = [s.x - 1, s.y + 1].any(func(x): return range(y, c.y - 1).all(func(yy): return cave.letter(Vector2i(x, yy)) == "#"))
		if up > 3 and not wall:
			continue
		while s.x >= 0:
			for x in [s.x - 1, s.y + 1]:
				if m.lands(Vector2i(x, y - 1)):
					out.append(["chimney", Vector2i(x, y - 1)])
			var next := _slot(Vector2i(s.x, y - 1))
			if next.x < 0:
				next = _slot(Vector2i(s.y, y - 1))
			if next.x < 0 or mini(next.y, s.y) - maxi(next.x, s.x) < 1:
				break
			s = next
			y -= 1
		return


# ---------------------------------------------------------------- the buttons

func did(kind: String, t: Vector2i) -> bool:
	match kind:
		"leap":
			await _leap(t)
		"chimney":
			await _chimney(t)
		_:
			return false
	if not bot._done():
		h.jump_held = false
		h.ix = 0.0
		h.iy = 0.0
	return true


func _leap(t: Vector2i) -> void:
	await bot._center_on(bot.here())
	while h.dash_cool > 0 and not bot._done():
		await bot._frames()
	if bot._done():
		return
	var tx := bot._cx(t)
	var side := signf(tx - h.position.x)
	h.ix = side
	h.jump_pressed = true
	h.jump_held = true
	var dashed := false
	for i in 120:
		await bot._frames()
		if bot._done():
			return
		var dx := tx - h.position.x
		var low := h.position.y + h.size.y / 2.0 > (t.y + 1) * T - 26.0 and h.velocity.y > 0.0
		if not dashed and h.state == HeroSide.NORMAL and dx * side > 10.0 and ((dx * side > 4.0 * T and h.velocity.y > -40.0) or low):
			dashed = true
			h.facing = int(side)
			h.dash_pressed = true
		h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
		if i > 4 and h.is_on_floor() and h.state == HeroSide.NORMAL:
			break


## Up between two walls: hold on to one until he slides, jump to the other, and over the lip at the end.
func _chimney(t: Vector2i) -> void:
	await bot._center_on(bot.here())
	if bot._done():
		return
	var from := bot.here()
	var s := Vector2i(-1, -1)
	for up in [3, 4, 5]:
		s = _slot(Vector2i(from.x, from.y - up))
		if s.x >= 0:
			break
	if s.x < 0:
		return
	var left := h.position.x - s.x * T
	var right := (s.y + 1) * T - h.position.x
	var side := -1 if left < right else 1
	for d in [-1, 1]:                               # the wall that comes down to him, when only one does
		if not m.air(Vector2i(s.x - 1 if d < 0 else s.y + 1, from.y - 2)) and m.air(Vector2i(s.x - 1 if d > 0 else s.y + 1, from.y - 2)):
			side = d
			await bot._center_on(Vector2i(s.x if d < 0 else s.y, from.y))
			if bot._done():
				return
	h.jump_pressed = true
	h.jump_held = true
	var tx := bot._cx(t)
	var best := h.position.y
	var pressed := -99                              # when he last pressed: a slow hand jumps later, and he holds on until then
	var jumped := h.jumps
	var since := 0
	for i in 900:
		h.ix = float(side)                           # (the press and the hold on the wall go together; then across)
		h.jump_held = true
		var over := h.position.y + h.size.y / 2.0 < (t.y + 1) * T - 2.0
		if h.state == HeroSide.MANTLE or (over and (signf(tx - h.position.x) == side or h.velocity.y < -200.0)):
			side = int(signf(tx - h.position.x))
			h.ix = side
		elif h.jumps != jumped and pressed >= 0:
			side = -h.wall_last
			h.ix = side
			pressed = -99
		elif h.wall_dir != 0:
			if i - pressed > 12:
				h.jump_pressed = true
				pressed = i
				jumped = h.jumps
		elif h.wall_last == 0:                         # not under a wall that begins over him: up beside its face first
			var face := s.x * T + h.size.x / 2.0 if side < 0 else (s.y + 1) * T - h.size.x / 2.0
			if m.air(Vector2i(s.x - 1 if side < 0 else s.y + 1, cave.cell_of(h.position).y)):
				h.ix = clampf((face - side * 0.5 - h.position.x) / 8.0, -1.0, 1.0)
		await bot._frames()
		if OS.has_environment("DBG") and i % 4 == 0: printerr("   ", i, " ", (h.position / T).snappedf(0.01), " v ", h.velocity.round(), " side ", side, " wall ", h.wall_dir, " last ", h.wall_last, " st ", h.state)
		if bot._done() or (i > 4 and h.is_on_floor() and h.state == HeroSide.NORMAL):
			break
		since = 0 if h.position.y < best - 1.0 else since + 1
		best = minf(best, h.position.y)
		if since > 90:                                 # it leads nowhere: down, and plan again
			break
	if bot._done():
		return
	h.jump_held = false
	for i in 90:
		h.ix = clampf((tx - h.position.x) / 8.0, -1.0, 1.0) if bot.here().y <= t.y else 0.0
		await bot._frames()
		if bot._done() or (h.is_on_floor() and (absf(tx - h.position.x) < 5.0 or bot.here().y > t.y)):
			break


# ---------------------------------------------------------------- a stone's road

## The first push of a road of several: the stone falls, is pushed again, falls, and at last it opens something. Or it
## fills a hole on the road of another. {} when there is none.
func plan_road(ways: Dictionary) -> Dictionary:
	for b in cave.boulders:
		if b.falling():
			continue
		var at := cave.cell_of(b.position)
		var todo := [[at, ways, {}, 0]]
		var seen := {at: true}
		while not todo.is_empty():
			var s: Array = todo.pop_front()
			for d in [-1, 1]:
				if not s[1].has(s[0] - Vector2i(d, 0)):
					continue
				for e in _ends(b, at, s[0], d):
					var first: Dictionary = s[2] if not s[2].is_empty() else {"b": b, "from": at - Vector2i(d, 0), "dir": d, "to": e[0]}
					m._if = e[2].duplicate()
					var stand: Vector2i = e[3]
					var after := _ground(stand)
					m._if = {}
					var n := after.keys().filter(func(c): return not ways.has(c)).size()
					if s[3] > 0 and n > 8 and (e[4] or n > 30):
						m._lands.clear()
						return first
					if s[3] < DEEPEST and not seen.has(e[1]) and e[1] != e[0]:
						seen[e[1]] = true
						todo.append([e[1], after, first, s[3] + 1])
	m._lands.clear()
	return _fill(ways)


## Where a push of the stone (b, now at `now`, on its road at p) that way can leave it for something to happen: the edge it
## goes over, or a kibble. [last square pushed to, where it rests, squares changed, where he stands, a kibble?]
func _ends(b, now: Vector2i, p: Vector2i, d: int) -> Array:
	var base := {now: "air"}
	while true:
		p += Vector2i(d, 0)
		m._if = base.duplicate()
		if cave.solid(cave.letter(p)) or (cave.boulder_at(p) != null and cave.boulder_at(p) != b) or cave.stone_stops(p - Vector2i(d, 0), d):
			m._if = {}
			return []
		var k := cave.kibble_at(p + Vector2i.DOWN)
		if k and k.state == V3Kibbles.REST and p == k.inner():
			var ch := ridden(k, now)
			m._if = {}
			return [[p, p + Vector2i(0, k.travel), ch, Vector2i(p.x - d, p.y - k.travel), true]]
		m._if[p] = "air"
		var rest := m._rest(p)
		if rest != p:
			m._if[rest] = "O"
			var out: Dictionary = m._if.duplicate()
			m._if = {}
			return [[p, rest, out, p - Vector2i(d, 0), false]]
	return []


## The cave's squares when a pair has run: {square: "air" | "O" | "K"}.
func ridden(k: V3Kibbles, now: Vector2i) -> Dictionary:
	var ch := {now: "air"}
	for i in 2:
		ch[Vector2i(k.near_x + i, k.row)] = "air"
		ch[Vector2i(k.far_x + i, k.row)] = "air"
		ch[Vector2i(k.near_x + i, k.row - k.travel)] = "K"
		ch[Vector2i(k.far_x + i, k.row + k.travel)] = "K"
	ch[k.inner() + Vector2i(0, k.travel)] = "O"
	return ch


func _ground(start: Vector2i) -> Dictionary:
	m._lands.clear()
	var seen := {start: 0}
	var q := [start]
	while not q.is_empty():
		for x in m.moves(q.pop_back()):
			if not seen.has(x[1]):
				seen[x[1]] = 1
				q.append(x[1])
	return seen


## A hole one deep in the road between a stone and a kibble: another stone fills it.
func _fill(ways: Dictionary) -> Dictionary:
	if cave.boulders.size() < 2:
		return {}
	for b in cave.boulders:
		var at := cave.cell_of(b.position)
		for d in [-1, 1]:
			if b.falling() or not ways.has(at - Vector2i(d, 0)):
				continue
			for e in _ends(b, at, at, d):
				if not e[4] and e[1].y == e[0].y + 1 and cave.solid(cave.letter(e[1] + Vector2i.LEFT)) and cave.solid(cave.letter(e[1] + Vector2i.RIGHT)):
					return {"b": b, "from": at - Vector2i(d, 0), "dir": d, "to": e[0]}
	return {}
