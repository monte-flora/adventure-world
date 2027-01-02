class_name V3Moves
extends RefCounted
## What the cave robot (cave_robot.gd) knows about `format: 3` caves: the heavier Hero's jumps, the mantle,
## roots of any shape, logs and water, and how to open the way (docs/teen/redesign/caves_v3.md 8.3):
## light a niche, break a dam, hold the lantern up to pale roots, bait a loose stalactite for its stub.
## In water: float along the top, out onto a bank, dive from one air to the next, and take the lode down there.
## Like the rest of the robot it only presses buttons.

const T := 32.0
const DIVE := 20.0                               # squares under water in one go: half a breath
const CHAIN := 4                                 # falls of one stone he thinks ahead
const TAKE := 14.0                               # and to the lode: there and back is still well under a whole breath

var bot: CaveRobot
var cave: CaveV3
var h: HeroSide
var _lands := {}
var _ways := 0
var been := {}                                   # pale roots he has opened once: the way on is through the others
var back := false                                # a test walks a cave from its end to its start: he opens lids from over them too
var leaps := true                                # the long jumps, from the very edge: a test takes them away
var through := ""                                # the door he means to go through: the others are wall to him
var dives := true                                # a test takes it away
var _swims := {}                                 # where a dive from here comes up (the water it was read from: _swims_of)
var _swims_of := []
var webs: V3WebsMoves                            # the leap over a gap, the skim over rotten laths, the stroke at a web line
var _caught := []                                # the last catch: [where he hung, where he meant to]
var _if := {}                                    # squares as they would be after a push (plan_push): "air", "O"


func _init(b: CaveRobot) -> void:
	bot = b
	cave = b.cave
	h = b.h
	webs = V3WebsMoves.new(self)


# ---------------------------------------------------------------- the map

func air(c: Vector2i) -> bool:
	var ch := cave.letter(c)
	if _if.has(c):
		return _if[c] == "air"
	return not cave.solid(ch) and ch not in "^!" and (ch not in "123456789" or ch == through) and not _under_beam(c) and (not cave.water.has(c) or ch == "H") and cave.boulder_at(c) == null


func support(c: Vector2i) -> bool:
	var ch := cave.letter(c)
	if _if.has(c):
		return _if[c] == "O"
	return cave.solid(ch) or ch in "-_" or cave.boulder_at(c) != null or cave.ladder_top(c) or _log_top(c)


## The row he stands in on the tally beam in this column (-1: no beam there). With no stone on it each end goes down under him.
func beam_row(c: Vector2i) -> int:
	var b := cave.beam_at(cave.cell_rect(c).get_center())
	if b == null or c.y > b.cell.y:
		return -1
	var off: float = bot._cx(c) - b.position.x
	var side := pinned(b)
	if side == 0:
		side = signi(int(off))
	var top: float = b.position.y + (off * side - h.size.x / 2.0) * V3Props.Beam.MIDDLE / b.half if side != 0 else b.position.y
	return floori((top - 4.0) / T)


## Which end a stone holds down (0: none lies on it), with the push that is being planned.
func pinned(b: V3Props.Beam) -> int:
	for x in range(b.cell.x, b.cell.x + int(b.half * 2.0 / T)):
		for y in [b.cell.y, b.cell.y - 1]:
			var c := Vector2i(x, y)
			if _if[c] == "O" if _if.has(c) else cave.boulder_at(c) != null:
				return signi(int(bot._cx(c) - b.position.x))
	return 0


func _under_beam(c: Vector2i) -> bool:
	return not cave.beams.is_empty() and beam_row(c) >= 0 and c.y > beam_row(c)


## The end of a loose beam that is up now: he hops on and it goes down with him.
func _raised(c: Vector2i) -> bool:
	var b := cave.beam_at(cave.cell_rect(c).get_center())
	return b != null and c.y <= b.cell.y and pinned(b) == 0 and (bot._cx(c) - b.position.x) * b.side < 0.0


## A log's top holds you: the square under your feet when you stand on it.
func _log_top(c: Vector2i) -> bool:
	for l in cave.logs:
		if floori((l.position.y - 4.0) / T) == c.y - 1 and c.x * T >= l.position.x - 1.0 and (c.x + 1) * T <= l.position.x + l.width + 1.0:
			return true
	return false


func _log_lies(c: Vector2i) -> bool:
	return cave.logs.any(func(l): return not l is V3Webs.Load and not l.afloat() and floori(l.position.y / T) == c.y and c.x * T >= l.position.x - 1.0 and (c.x + 1) * T <= l.position.x + l.width + 1.0)


func _root(c: Vector2i) -> bool:
	return cave.letter(c) == "H"


## Can you land here? Remembered while one route is planned (the planner asks many times).
func lands(c: Vector2i) -> bool:
	if not _lands.has(c):
		_lands[c] = c.x >= 0 and air(c) and (support(c + Vector2i.DOWN) or (not cave.beams.is_empty() and beam_row(c) == c.y)) and not _stone_in_a_door(c)
	return _lands[c]


## On a stone that lies in a low door there is no room for him.
func _stone_in_a_door(c: Vector2i) -> bool:
	var stone: bool = _if[c + Vector2i.DOWN] == "O" if _if.has(c + Vector2i.DOWN) else cave.boulder_at(c + Vector2i.DOWN) != null
	return stone and cave.solid(cave.letter(c + Vector2i.UP))


## On the roots: the square of them that holds you (your middle, or your hands).
func hanging() -> Vector2i:
	for dy in [0.0, -h.size.y / 2.0 + 3.0, h.size.y / 2.0 - 2.0]:
		var c := cave.cell_of(h.position + Vector2(0, dy))
		if _root(c):
			return c
	return cave.cell_of(h.position)


func moves(c: Vector2i) -> Array:
	var out := webs.past_loads(c, _moves(c))
	if cave.beams.is_empty():
		return out
	var on := beam_row(c) == c.y
	for d in [-1, 1]:                               # up and down its slope
		var n := Vector2i(c.x + d, beam_row(c + Vector2i(d, 0)))
		if (on or n.y >= 0) and absi(n.y - c.y) == 1 and lands(n):
			out.append(["walk", n])
		elif on and beam_row(c + Vector2i(d, 0)) < 0 and lands(c + Vector2i(d, 1)):
			out.append(["walk", c + Vector2i(d, 1)])
	if beam_row(c) >= 0 and pinned(cave.beam_at(cave.cell_rect(c).get_center())) == 0:      # along a loose beam he walks: it goes down under him, a jump meets the roof
		out = out.filter(func(m): return m[0] != "jump" or beam_row(m[1]) < 0)
	if _raised(c):
		return out
	var got := []
	for m in out:
		var from_floor: bool = _raised(m[1]) and not on and m[1].y >= c.y - 1 and c.y >= m[1].y - 1
		if not from_floor:
			got.append(m)
		elif absi(m[1].x - c.x) <= 2:
			got.append(["tip", m[1]])
	return got


func _moves(c: Vector2i) -> Array:
	if cave.water.has(c) and (floats(c) or not _root(c)):
		return _wet_moves(c)
	var out := []
	var stands := support(c + Vector2i.DOWN) or (not cave.beams.is_empty() and beam_row(c) == c.y)
	for d in [-1, 1]:
		var n := c + Vector2i(d, 0)
		if lands(n) and (stands or not _root(c)):
			out.append(["walk", n])
		elif air(n) and not _root(n) and (stands or not _root(c)) and not cave.solid(cave.letter(n + Vector2i.UP)):    # roots keep you: you only jump off them; and his head has to pass
			var f := n
			for k in 16:
				f += Vector2i.DOWN
				if floats(f):
					out.append(["in", f])
					break
				if not air(f):
					break
				if lands(f):
					out.append(["drop", f])
					break
		if _root(c) and _root(n):
			out.append(["roots", n])
	for d in [Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = c + d
		if _root(n) and (_root(c) or (d == Vector2i.DOWN and stands)):
			out.append(["roots", n])
		elif d == Vector2i.UP and _root(c) and lands(n):
			out.append(["roots", n])
	if back and _root(c) and not stands:            # down off their end; a jump would only take him back up over their top
		var f := c + Vector2i.DOWN
		while air(f) and not _root(f):
			if lands(f):
				out.append(["let_go", f])
				break
			f += Vector2i.DOWN
		return out
	var lift := 2 if stands else 1
	for dy in range(-4, lift + 1):                  # up 2, or 3 across on the level, 4 down
		var far := 4 if dy == 0 else (3 if dy > 0 else (4 if dy == -1 else 5))
		if not stands or (dy > 0 and cave.letter(c + Vector2i.DOWN) == "-"):      # off the roots, or up off a shelf that sags
			far = mini(far, 2)
		if cave.solid(cave.letter(c + Vector2i(0, -2))):      # in a low door the roof stops a jump: walk out of it
			far = mini(far, 1)
		elif cave.solid(cave.letter(c + Vector2i(0, -3))):   # and under a low roof it is short
			far = mini(far, 2)
		for dx in range(-far, far + 1):
			var t := c + Vector2i(dx, -dy)
			if dx == 0 or (absi(dx) == 1 and dy == 0) or (dy == 0 and bot._walkable(c, t)):
				continue
			if t.y > c.y and (_held(c, t) if back else range(c.y + 1, t.y + 1).any(func(y): return cave.ladder_top(Vector2i(t.x, y)))):
				continue                                # a shelf or the top of roots on the way down holds him: he climbs down, or walks off
			if t.y > c.y and _catches(c, t):
				continue
			if t.y > c.y and cave.solid(cave.letter(c + Vector2i(signi(dx), -1))):      # his head has to pass
				continue
			if not stands and dy < 0 and absi(dx) == 1 and _by_a_top(c, dx):
				continue                                # so near their top the jump lands him on it again: further down first
			if dy <= 0 and range(1, absi(dx)).any(func(k): return cave.solid(cave.letter(c + Vector2i(k * signi(dx), -2)))):    # the lintel of a low door: walk in
				continue
			if lands(t) and _clear(c, t, maxi(dy, 0)):
				out.append(["jump", t])
	if stands and leaps:
		for d in [-1, 1]:
			out.append_array(_leaps(c, d))
	if stands and h.feel.mantle > 0:                # a lip 3 up, right beside you
		for d in [-1, 1]:
			var t := c + Vector2i(d, -3)
			if cave.lip_at(t + Vector2i.DOWN) and lands(t) and air(c + Vector2i(0, -1)) and air(c + Vector2i(0, -2)) and air(c + Vector2i(0, -3)):
				out.append(["mantle", t])
			t.y -= 1                                     # 4 up, off a log on dry ground: its top is most of a square over the floor
			if _log_lies(c) and cave.lip_at(t + Vector2i.DOWN) and lands(t) and range(1, 5).all(func(k): return air(c + Vector2i(0, -k))):
				out.append(["mantle", t])
	if stands:                                      # jump, and catch the roots with your hands
		for dy in range(0, 4):
			for dx in range(-2, 3):
				var t := c + Vector2i(dx, -dy)
				if _root(t) and not _root(c) and _clear(c, t, dy) and not (dy == 0 and cave.solid(cave.letter(t + Vector2i.UP))):      # (his head has to pass)
					out.append(["catch", t])
		webs.moves(c, out)
	return out


## Does a sagging shelf or a rotten span lie in the way of a jump down? He would land on it.
func _catches(c: Vector2i, t: Vector2i) -> bool:
	for x in range(mini(c.x, t.x), maxi(c.x, t.x) + 1):
		for y in range(c.y + 1, t.y + 1):
			if x != c.x and cave.letter(Vector2i(x, y)) in "-_":
				return true
	return false


## The long jumps, one square further than `moves` has: 4 over and 1 up is 88 % of what he can do. Only from an edge, at a
## run, with 3 free rows over the whole way.
func _leaps(c: Vector2i, d: int) -> Array:
	var out := []
	if lands(c + Vector2i(d, 0)) or cave.letter(c + Vector2i.DOWN) == "_":      # nor off a rotten plank: no time for a run on it
		return out
	for dy in range(2 if cave.letter(c + Vector2i.DOWN) == "-" else -4, 3):      # off a shelf that sags: only 3 over and 2 up, at once
		var far := 4 if dy == 2 else (5 if dy > -2 else 6)
		var t := c + Vector2i(far * d, -dy)
		if not lands(t) or (dy < 0 and (_catches(c, t) or _held(c, t))):
			continue
		var free := true
		for k in range(0, far + 1):
			for y in range(c.y - 3, (t.y if k == far else mini(c.y, t.y)) + 1):
				free = free and air(Vector2i(c.x + k * d, y))
		if free:
			out.append(["leap", t])
	return out


# ---------------------------------------------------------------- water

## His body, 1.3 squares high, fits between this square and the one under it.
func _wet(c: Vector2i) -> bool:
	return cave.water.has(c) and cave.water.has(c + Vector2i.DOWN) and not cave.solid(cave.letter(c)) and not cave.solid(cave.letter(c + Vector2i.DOWN))


## The top of deep water with air over it: a place to be.
func floats(c: Vector2i) -> bool:
	return _wet(c) and not cave.water.has(c + Vector2i.UP) and not cave.solid(cave.letter(c + Vector2i.UP))


## Where he is in deep water: the top he floats at, or the square of his head and chest.
func wet_here() -> Vector2i:
	var c := cave.cell_of(h.position)
	if not cave.under(h):
		return Vector2i(c.x, int(cave.surface(h.position) / T))
	c.y = floori((h.position.y - T / 2.0) / T)
	return c if _wet(c) else (c + Vector2i.UP if _wet(c + Vector2i.UP) else c + Vector2i.DOWN)


func _wet_moves(c: Vector2i) -> Array:
	var out := []
	if floats(c):
		for d in [-1, 1]:
			var n := c + Vector2i(d, 0)
			if floats(n):
				out.append(["float", n])
			elif cave.lip_at(n) and lands(n + Vector2i.UP):
				out.append(["out", n + Vector2i.UP])
		for n in [c, c + Vector2i.UP]:                  # roots that hang into it
			if _root(n + Vector2i.UP):
				out.append(["roots", n + Vector2i.UP])
	if dives and not (_root(c) and [-1, 1].any(func(d): return floats(c + Vector2i(d, 0)))):      # not out of roots: they would catch him again
		var from := _dives(c)
		for b in from:
			if _wet_star(b) or floats(b):
				out.append(["dive", b])
	return out


func _wet_star(c: Vector2i) -> bool:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i(-1, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i.UP]:
		if cave.letter(c + d) == "*":
			return true
	return false


## The wet squares a lode is taken from.
func wet_beside(star: Vector2i) -> Array:
	var out := []
	for y in range(-2, 2):
		for x in range(-1, 2):
			var c := star + Vector2i(x, y)
			if _wet(c) and _wet_star(c):
				out.append(c)
	return out


## Every place a dive from here can come up: the nearest square of each stretch of air, and the lode. {square: way}
func _dives(c: Vector2i) -> Dictionary:
	if _swims_of.is_empty() or _swims_of[0] != cave.grid or _swims_of[1] != cave.water.size():
		_swims_of = [cave.grid.duplicate(), cave.water.size()]
		_swims.clear()
	if _swims.has(c):
		return _swims[c]
	var far := {c: 0.0}
	var from := {}
	var open := [[0.0, c]]
	var tops := {}
	var got := {}
	for d in [-1, 1]:                               # the stretch he floats in is no dive
		var t := c
		while floats(t):
			tops[t] = true
			t.x += d
	while not open.is_empty():
		var i := 0
		for k in open.size():
			if open[k][0] < open[i][0]:
				i = k
		var at: Array = open.pop_at(i)
		var p: Vector2i = at[1]
		if at[0] > far[p]:
			continue
		if p != c and ((floats(p) and not tops.has(p)) or (at[0] <= TAKE and _wet_star(p))):
			var way := [p]
			while from.has(way[0]):
				way.push_front(from[way[0]])
			got[p] = way
			for d in [-1, 1]:
				var t := p
				while floats(t):
					tops[t] = true
					t.x += d
		for y in range(-1, 2):
			for x in range(-1, 2):
				var n := p + Vector2i(x, y)
				if n == p or not _wet(n) or (x != 0 and y != 0 and not (_wet(Vector2i(n.x, p.y)) and _wet(Vector2i(p.x, n.y)))):
					continue
				var long: float = at[0] + (1.41 if x != 0 and y != 0 else 1.0)
				if long <= DIVE and long < far.get(n, INF):
					far[n] = long
					from[n] = p
					open.append([long, n])
	_swims[c] = got
	return got


## Off the edge, and wait until he floats.
func _drop_in(t: Vector2i) -> void:
	for i in 200:
		var dx := bot._cx(t) - h.position.x
		h.ix = clampf(dx / 8.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
		await bot._frames()
		if bot._done() or (cave.deep(h) and not cave.under(h) and absf(h.velocity.y) < 20.0 and absf(dx) < 8.0):
			break


func _float_to(t: Vector2i) -> void:
	if h.state == HeroSide.CLIMB:                    # let go of the roots, to that side
		h.jump_pressed = true
	for i in 60:
		var dx := bot._cx(t) - h.position.x
		h.ix = clampf(dx / 6.0, -1.0, 1.0)
		await bot._frames()
		if bot._done() or absf(dx) < 5.0:
			break


## Pull out onto a bank level with the water.
func _out(t: Vector2i) -> void:
	h.jump_held = true
	for i in 170:
		h.ix = signf(bot._cx(t) - h.position.x)
		await bot._frames()
		if bot._done() or (h.is_on_floor() and h.state == HeroSide.NORMAL and not cave.deep(h)):
			break


## Fill his breath, then steer from square to square, and up into the air at the end.
func _dive(t: Vector2i) -> void:
	var way: Array = _dives(wet_here()).get(t, [])
	if way.is_empty():
		return
	if h.state == HeroSide.CLIMB:
		h.jump_pressed = true
		await bot._frames(30)
	for i in 90:
		if bot._done() or cave.breath.air >= V3Breath.DOTS or cave.under(h):
			break
		await bot._frames()
	var k := 1
	var still := 0
	for i in 900:
		if bot._done():
			return
		var to := Vector2(bot._cx(way[k]), way[k].y * T + T) - h.position
		if to.length() < (15.0 if k < way.size() - 1 else 9.0) or (k == way.size() - 1 and floats(t) and absf(to.x) < 8.0 and to.y < 0.0):
			k += 1
			if k == way.size():
				break
			continue
		h.ix = clampf(to.x / 8.0, -1.0, 1.0) if absf(to.x) > 3.0 else 0.0
		h.iy = signf(to.y) if absf(to.y) > 5.0 else 0.0
		var was := h.position
		await bot._frames()
		still = still + 1 if h.position.distance_to(was) < 0.2 else 0
		if still > 40:                                # held by something: plan again
			break
	h.ix = 0.0
	if not floats(t):                                 # the lode: into it
		var star := Vector2.INF
		for c in cave.level.find("*"):
			star = cave.cell_rect(c).get_center()
		for i in 60:
			if bot._done() or not bot._has("*"):
				break
			var to := star - h.position
			h.ix = clampf(to.x / 8.0, -1.0, 1.0)
			h.iy = signf(to.y) if absf(to.y) > 20.0 else 0.0
			await bot._frames()
		return
	for i in 120:
		if bot._done() or not cave.under(h):
			break
		h.iy = -1.0
		h.ix = clampf((bot._cx(t) - h.position.x) / 8.0, -1.0, 1.0)
		await bot._frames()


func _clear(a: Vector2i, b: Vector2i, up: int) -> bool:
	for k in range(1, maxi(up, 1) + 1):
		if not air(a + Vector2i(0, -k)):
			return false
	var hi := mini(a.y, b.y)
	var step := signi(b.x - a.x)
	var teeth := a.y == b.y and absi(b.x - a.x) == 3 and cave.letter(a + Vector2i(step, 0)) == "^" and cave.letter(b - Vector2i(step, 0)) == "^"      # two fangs on the floor, from edge to edge
	var x := a.x
	while x != b.x:
		x += step
		for y in range(hi - (1 if absi(b.x - a.x) >= 2 and up < 3 else 0), (b.y if x == b.x else hi) + 1):
			if not air(Vector2i(x, y)) and not (y == hi and teeth and x != b.x):
				return false
	return true


# ---------------------------------------------------------------- moves with the buttons

## True when it was one of these moves (the others are the old robot's).
func did(kind: String, t: Vector2i) -> bool:
	if await webs.did(kind, t):
		return true
	if kind not in ["leap", "mantle", "catch", "roots", "let_go", "in", "out", "float", "dive", "tip"]:
		return false
	var tx := bot._cx(t)
	match kind:
		"tip":                                         # onto the raised end, and down with it
			await bot._center_on(bot.here())
			h.ix = signf(tx - h.position.x)
			h.jump_pressed = true
			h.jump_held = true
			var b := cave.beam_at(cave.cell_rect(t).get_center())
			for i in 120:
				await bot._frames()
				if bot._done() or (i > 6 and h.is_on_floor() and (b == null or b.tilt == b.side) and absf(tx - h.position.x) < 5.0):
					break
				h.ix = clampf((tx - h.position.x) / 10.0, -1.0, 1.0) if absf(tx - h.position.x) > 3.0 else 0.0
		"let_go":
			h.iy = 1.0
			for i in 150:
				await bot._frames()
				if bot._done() or (h.state == HeroSide.NORMAL and h.is_on_floor()):
					break
		"in":
			await _drop_in(t)
		"out":
			await _out(t)
		"float":
			await _float_to(t)
		"dive":
			await _dive(t)
		"leap":
			if cave.letter(bot.here() + Vector2i.DOWN) != "-":      # no time on a shelf that sags
				await bot._center_on(bot.here())
			var d := signf(tx - h.position.x)
			var edge := (bot.here().x + (1 if d > 0.0 else 0)) * T
			for i in 40:                              # a run, and off from its last finger's width
				h.ix = d
				if bot._done() or (h.position.x - edge) * d >= 0.0:
					break
				await bot._frames()
			h.jump_pressed = true
			h.jump_held = true
			for i in 120:
				await bot._frames()
				if bot._done() or (i > 3 and h.is_on_floor() and h.state == HeroSide.NORMAL):
					break
				var dx := tx - h.position.x
				h.ix = d if dx * d > 20.0 else (clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0)
			for i in 12:                              # he lands with his heels over the lip: a step on
				if bot._done() or bot.here() == t or bot.here().y != t.y or not h.is_on_floor():
					break
				h.ix = d
				await bot._frames()
		"mantle":
			await bot._center_on(bot.here())
			var from := bot.here()
			var under := air(Vector2i(t.x, from.y)) and air(Vector2i(t.x, from.y - 1))      # a lip that hangs over: straight up first
			h.ix = 0.0 if under else signf(tx - h.position.x)
			for i in 12:                              # against the rock
				await bot._frames()
				if i > 1 and absf(h.velocity.x) < 1.0 and cave.letter(from + Vector2i.DOWN) == "-":
					break                              # no time on a shelf that sags
			h.jump_pressed = true
			h.jump_held = true
			for i in 90:
				if under and i > 6 and h.position.y + h.size.y / 2.0 < (t.y + 2.4) * T:
					h.ix = signf(tx - h.position.x)
				await bot._frames()
				if bot._done() or (i > 4 and h.is_on_floor() and h.state == HeroSide.NORMAL):
					break
		"catch":
			await bot._center_on(bot.here())
			h.ix = signf(tx - h.position.x)
			h.jump_pressed = true
			h.jump_held = true
			for i in 90:
				await bot._frames()
				if bot._done() or (i > 3 and (h.state == HeroSide.CLIMB or h.is_on_floor())):
					break
				var dx := tx - h.position.x
				h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
				h.iy = -1.0 if i > 6 else 0.0
			if not bot._done() and _caught == [bot.here(), t] and h.state == HeroSide.CLIMB:      # again: his hands took hold higher than he meant, and the way on is down there
				_caught = []
				while not bot._done() and h.state == HeroSide.CLIMB and bot.here().y < t.y and _root(bot.here() + Vector2i.DOWN):
					var was := bot.here()
					await did("roots", was + Vector2i.DOWN)
					if bot.here() == was:
						break
				return true
			_caught = [bot.here(), t]
		"roots":
			for i in 90:
				var to := Vector2(tx, t.y * T + T / 2.0) - h.position
				var top := not _root(t)
				h.iy = -1.0 if h.state != HeroSide.CLIMB and not (top and i > 0) else (signf(to.y) if absf(to.y) > 5.0 else 0.0)
				if t.y > bot.here().y and h.state != HeroSide.CLIMB:
					h.iy = 1.0
				if top:
					h.iy = -1.0 if h.state == HeroSide.CLIMB or i == 0 else 0.0
				h.ix = clampf(to.x / 8.0, -1.0, 1.0) if absf(to.x) > 4.0 and not top else 0.0
				if i > 40 and not top and absf(to.x) > 1.0:      # his shoulder is under a corner of rock
					h.ix = signf(to.x)
				await bot._frames()
				if bot._done():
					break
				if top and i > 2 and h.is_on_floor() and h.state == HeroSide.NORMAL:
					break
				if not top and h.state == HeroSide.CLIMB and bot.here() == t:
					break
			if back and support(t + Vector2i.DOWN) and not _root(t + Vector2i.DOWN):      # at their foot: down onto the floor, or he can't step off
				h.ix = 0.0
				h.iy = 1.0
				for i in 30:
					if bot._done() or h.state == HeroSide.NORMAL:
						break
					await bot._frames()
	if bot._done():
		return true
	h.jump_held = false
	h.ix = 0.0
	h.iy = 0.0
	return true


## On roots, with a top he can stand on within 2 squares, or 3 when rock over that side sends him straight up?
func _by_a_top(c: Vector2i, side: int) -> bool:
	var tight := cave.solid(cave.letter(c + Vector2i(side, -1)))
	for k in range(1, 4 if tight else 3):
		if not _root(c + Vector2i.UP * k):
			return lands(c + Vector2i.UP * k)
	return false


## Would a jump down from c to t end on something in between: a shelf, or the top of roots?
func _held(c: Vector2i, t: Vector2i) -> bool:
	for x in range(mini(c.x, t.x), maxi(c.x, t.x) + 1):
		for y in range(c.y - 3, t.y + 1):
			var at := Vector2i(x, y)
			if x != c.x and (cave.letter(at) in "-_" or (y > c.y and cave.ladder_top(at))):
				return true
	return false


func _go(goals: Array) -> bool:
	for n in 60:
		if bot._done():
			return false
		if bot.here() in goals:
			return true
		var path := bot.route(goals)
		if path.is_empty():
			return false
		bot.log.append("%s %s>%s" % [str(bot.here()), path[0][0], str(path[0][1])])
		await bot.do_move(path[0][0], path[0][1])
	return false


## Every square there is a way to now: how many moves away.
func _reachable() -> Dictionary:
	_lands.clear()
	var seen := {bot.here(): 0}
	var q := [bot.here()]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for m in moves(c):
			if not seen.has(m[1]):
				seen[m[1]] = seen[c] + 1
				q.append(m[1])
	return seen


## No way to the goal: change the cave. True when something was done (plan again).
func open_way() -> bool:
	if _ticking():                                  # a stone is on its way down: it may be the way on
		bot.log.append("wait for the stones")
		for i in 600:
			await bot._frames()
			if bot._done() or not _ticking():
				break
		return true
	var ways := _reachable()
	if cave.water.has(bot.here()) and h.state != HeroSide.CLIMB and not ways.keys().any(func(c): return not cave.water.has(c)):
		bot.log.append("swim from %s" % str(bot.here()))
		await _swim()
		return true
	_ways += 1
	if _ways > 60:                                  # it isn't working (the Vigil needs 27)
		return false
	var near := func(goals: Array) -> bool: return goals.any(func(g): return ways.has(g))
	var closed := _nearest_roots(ways)
	var first := 999                                 # how far to the nearest roots a lantern opens
	for r in closed:
		if _shut(r) and not _a_floor(r):
			first = _far(ways, _quiet(_spots(r.cells)))
			break
	for b in cave.rubble:                            # nor past cracked rock to a lamp far behind it
		for c in b.cells:
			for x in [-1, 1]:
				if cave.letter(c) == "B" and ways.has(c + Vector2i(x, 0)):
					first = mini(first, ways[c + Vector2i(x, 0)])
	first = mini(first, webs.how_far(ways))          # nor past a line that lets a bridge down
	var push := plan_push(ways)
	if not push.is_empty():                          # nor past a stone that opens the way
		first = mini(first, ways[push.from])
	var dark: Array = cave.niches.keys().filter(func(n): return not cave.niches[n] and ways.has(n))
	dark.sort_custom(func(a, b): return ways[a] < ways[b])
	for n in dark:
		if ways[n] <= maxi(first, 8):                   # not all the way back for one, when roots here want a lantern
			bot.log.append("niche %s" % str(n))
			if await _go([n]):
				await bot._frames(60)                  # its light opens what it reaches
			return true
	if await webs.cut_a_line(ways):
		return true
	for d in cave.dams:
		var beside := []
		for c in d.cells:
			for x in [-1, 1]:
				if lands(c + Vector2i(x, 0)):
					beside.append(c + Vector2i(x, 0))
		if d.t == 0 and near.call(beside):
			bot.log.append("strike the dam")
			await _go(beside)
			await bot._center_on(bot.here())
			for i in 6:
				if bot._done() or d.t > 0:
					break
				h.facing = 1 if d.cells[0].x > bot.here().x else -1
				h.attack_pressed = true
				await bot._frames(20)
			await _still()
			return true
	for b in cave.rubble:
		var beside := []
		for c in b.cells:
			for x in [-1, 1]:
				if cave.letter(c) == "B" and lands(c + Vector2i(x, 0)):
					beside.append(c + Vector2i(x, 0))
		if near.call(beside):
			bot.log.append("strike the rubble %s" % str(b.cells[0]))
			await _go(beside)
			await bot._center_on(bot.here())
			for i in 6:
				if bot._done() or cave.letter(b.cells[0]) != "B":
					break
				h.facing = 1 if b.cells[0].x > bot.here().x else -1
				h.attack_pressed = true
				await bot._frames(20)
			return true
	if not push.is_empty():
		bot.log.append("push %s to %s" % [str(cave.cell_of(push.b.position)), str(push.to)])
		if push.has("tip"):
			await _go([push.tip])
		if await _go([push.from]):
			await _push(push)
		return true
	if await _by_a_cap(near, ways, first):
		return true
	for r in closed:
		if _shut(r) and not _a_floor(r) and not (been.has(r.cells[0]) and _loose(near)):      # light would take a floor of roots away
			var spots := _quiet(_spots(r.cells))
			if near.call(spots):
				bot.log.append("light the roots %s" % str(r.cells[0]))
				if await _go(spots):
					been[r.cells[0]] = true
					await _light_through(r)
				return true
	for k in cave.knots:
		var foot := cave.knot_foot(k)
		var beside := []
		for low: Vector2i in k.cells.filter(func(c): return c.y == foot.y):      # (a knot may be two wide)
			for x in [-1, 1]:
				for y in [0, 1]:
					if lands(low + Vector2i(x, y)):
						beside.append(low + Vector2i(x, y))
		if not k.cut and near.call(beside):
			bot.log.append("cut the knot %s" % str(foot))
			if await _go(beside):
				await bot._center_on(bot.here())
				for i in 6:
					if bot._done() or k.cut:
						break
					h.facing = 1 if foot.x > bot.here().x else -1
					h.attack_pressed = true
					await bot._frames(20)
			return true
	for s in cave.stones.duplicate():
		if not is_instance_valid(s) or s.falling:
			continue
		var under := _under(s)
		if near.call(under):
			bot.log.append("bait the stone %s" % str(s.cell))
			if await _go(under):
				await _bait(s)
			return true
	return false


## Fallen in: tread to the nearest bank or roots level with the water, and pull out.
func _swim() -> void:
	var at := bot.here()
	var top := int(cave.surface(h.position) / T)
	var to := 0
	for d in range(1, 12):
		for side in [1, -1]:
			var c := Vector2i(at.x + side * d, top)
			if to == 0 and (_root(c) or _root(c + Vector2i.UP) or (cave.solid(cave.letter(c)) and lands(c + Vector2i.UP))) \
					and range(1, d).all(func(k): return cave.water.has(Vector2i(at.x + side * k, top))):
				to = side
	for i in 170:
		if bot._done() or not (cave.water.has(bot.here()) or h.state == HeroSide.MANTLE):
			break
		h.jump_held = true
		h.ix = float(to)
		h.iy = -1.0 if cave.ladder_at(h) else 0.0
		await bot._frames()
	h.jump_held = false
	h.ix = 0.0
	h.iy = 0.0
	if not bot._done():
		await bot._frames(4)


## A loose stone he can still set off: that comes before roots he has been through.
func _loose(near: Callable) -> bool:
	return cave.stones.any(func(s): return is_instance_valid(s) and not s.falling and near.call(_under(s)))


func _under(s: V3Props.Stone) -> Array:
	var under := []
	for y in range(s.cell.y + 1, cave.level.height):
		var c := Vector2i(s.cell.x, y)
		if not air(c):
			break
		if lands(c):
			under.append(c)
	return under


func _ticking() -> bool:
	return cave.stones.any(func(s): return is_instance_valid(s) and (s.warn > 0 or s.falling))


func _still() -> void:
	for i in 600:
		await bot._frames()
		if bot._done():
			return
		if cave.dams.all(func(d): return d.t == 0 or d.t > CaveV3.RUMBLE) and cave.draining.is_empty() and cave.filling.is_empty():
			await bot._frames(30)
			return


func _bait(s: V3Props.Stone) -> void:
	var from := bot.here()
	for i in 20:
		if not is_instance_valid(s) or s.warn > 0:
			break
		await bot._frames()
	for d in [-1, 1]:
		var t := from + Vector2i(2 * d, 0)
		if lands(t) and bot._walkable(from, t):
			await _go([t])
			break
	for i in 240:
		if bot._done() or not is_instance_valid(s):
			return
		await bot._frames()


## No way through these roots. Not `open <= 0`: half open they wait for whoever stands against them (0.7), and stay a wall.
func _shut(r: Dictionary) -> bool:
	return cave.letter(r.cells[0]) == "r" and not cave.drowned(r)      # those let go by themselves, once he has the lode


## Pale roots he walks on: wider than high, and no roots to climb hang under them (then they are a lid). Light takes them away.
func _a_floor(r: Dictionary) -> bool:
	var xs: Array = r.cells.map(func(c): return c.x)
	var ys: Array = r.cells.map(func(c): return c.y)
	return xs.max() - xs.min() > ys.max() - ys.min() and not r.cells.any(func(c): return cave.letter(c + Vector2i.DOWN) == "H")


## Where a raised lantern reaches these roots. Not from over them: roots under your feet are a floor.
func _spots(cells: Array) -> Array:
	var out := []
	var top_y: int = cells.map(func(c): return c.y).min()
	for r in range(-2, 4):
		for x in range(-4, 5):
			var c: Vector2i = cells[0] + Vector2i(x, r)
			for low in cells:
				c = Vector2i(low.x + x, low.y + r)
				if c.y < top_y and not back and not cave.water.has(low):      # (roots in a pool are lit from its bank)
					continue
				var eye := cave._cell_spot(c)
				if c not in out and lands(c) and eye.distance_to(cave.cell_rect(low).get_center()) < CaveV3.REACH_UP * T - 8.0 \
						and cave.clear_line(eye, cave.cell_rect(low).get_center()):
					out.append(c)
	return out


## The spots where a raised lantern wakes no bats.
func _quiet(spots: Array) -> Array:
	return spots.filter(func(c): return not cave.roosts.any(func(b):
		var eye: Vector2 = cave._cell_spot(c)
		return eye.distance_to(b.at()) < V3Light.Roost.NEAR * T + 8.0 and cave.clear_line(eye, b.at())))


## The closed roots in reach of a lantern or a cap, the shortest walk first: those behind you close again as you go.
func _nearest_roots(ways: Dictionary) -> Array:
	var far := {}
	for r in cave.roots:
		far[r.cells[0]] = _far(ways, _quiet(_spots(r.cells))) + (999 if been.has(r.cells[0]) else 0)
	var out: Array = cave.roots.duplicate()
	out.sort_custom(func(a, b): return far[a.cells[0]] < far[b.cells[0]])
	return out


## How many moves to the nearest of these squares (999: no way).
func _far(ways: Dictionary, spots: Array) -> int:
	return spots.map(func(c): return ways.get(c, 999)).reduce(func(a, b): return mini(a, b), 999)


## Roots no quiet spot reaches, but a glow cap does: light the cap, lower the lantern, and go. Not when other closed
## roots are nearer (`first`): those are the way he is going.
func _by_a_cap(near: Callable, ways: Dictionary, first: int) -> bool:
	var best := {}
	var least := 9999
	for r in cave.roots:
		if not _shut(r) or _a_floor(r):
			continue
		for c in cave.caps:
			var from := cave.cell_rect(c.cell).get_center()
			if not r.cells.any(func(q): return from.distance_to(cave.cell_rect(q).get_center()) <= V3Light.Cap.REACH * T and cave.clear_line(from, cave.cell_rect(q).get_center())):
				continue
			var spots := _quiet(_spots([c.cell]))
			if not near.call(spots) or near.call(_quiet(_spots(r.cells))) or _far(ways, spots) > first:
				continue
			var far := _far(ways, spots) + (999 if been.has(r.cells[0]) else 0)      # the nearest one he has not been through
			if far < least:
				least = far
				best = {"r": r, "c": c, "spots": spots}
	if best.is_empty():
		return false
	been[best.r.cells[0]] = true
	bot.log.append("light the cap %s" % str(best.c.cell))
	if await _go(best.spots):
		await bot._center_on(bot.here())
		h.tool_held = true
		for i in 60:
			await bot._frames()
			if bot._done() or best.c.left > 0:
				break
		h.tool_held = false
		for i in 60:                                 # it opens them alone
			await bot._frames()
			if bot._done() or (best.r.open >= 1.0 and h.raised == 0.0):
				break
	return true


## Hold the lantern up until they draw back, and keep it up until you are past them.
func _light_through(r: Dictionary) -> void:
	await bot._center_on(bot.here())
	var side := 1 if r.cells[0].x > bot.here().x else -1
	var past: float = r.cells.map(func(c): return float(c.x)).max() if side > 0 else r.cells.map(func(c): return float(c.x)).min()
	h.tool_held = true
	for i in 120:
		await bot._frames()
		if bot._done() or r.open >= 1.0:
			break
	_lands.clear()
	var beyond := Vector2i(int(past) + side, bot.here().y)
	while beyond.x != bot.here().x and not bot._walkable(bot.here(), beyond):      # a pit or a step behind them: to its edge
		beyond.x -= side
	if beyond == bot.here():                         # not on this level: the way is planned anew while they are open
		h.tool_held = false
		await bot._frames(2)
		return
	if _quiet([beyond]).is_empty():
		h.tool_held = false                          # bats on the far side: lower it, and through while they are open
	for i in 240:
		if bot._done():
			return
		var dx := bot._cx(beyond) - h.position.x
		if absf(dx) < 5.0 or r.open <= 0.0:
			break
		h.ix = clampf(dx / 8.0, -1.0, 1.0)
		await bot._frames()
	h.ix = 0.0
	h.tool_held = false
	await bot._frames(8)


# ---------------------------------------------------------------- boulders

## The push that opens the most new ground: {b, from, dir, to}, or {} when none does. It tries every stone it can get
## beside, each way, at every square it could leave it, and over an edge down to where it would come to rest.
func plan_push(ways: Dictionary) -> Dictionary:
	var best := {}
	var most := 5                                   # squares: less than this is only the stone's own shadow
	for b in cave.boulders:
		var at := cave.cell_of(b.position)
		for d in [-1, 1]:
			var from := at - Vector2i(d, 0)
			if not ways.has(from) or b.falling():
				continue
			var p := at
			while true:
				p += Vector2i(d, 0)
				var beam := cave.beam_at(cave.cell_rect(p).get_center())
				if cave.solid(cave.letter(p)) or cave.boulder_at(p) != null or (beam and absf(bot._cx(p) - beam.position.x) < V3Props.Beam.NEAREST):
					break
				_if = {at: "air"}
				var rest := _rest(p)
				_if[rest] = "O"
				var start := p - Vector2i(d, 0)
				var n := _new_ground(start, ways)
				_if = {}
				if n > most:
					most = n
					best = {"b": b, "from": from, "dir": d, "to": p}
					if beam and p.y == beam.cell.y and _raised(p):      # that end has to lie on the floor first
						best["tip"] = Vector2i(p.x + d, beam_row(p + Vector2i(d, 0)))
				if rest != p:
					break
	if best.is_empty():                             # no one push does it: one that lets the same stone fall again, and again
		for b in cave.boulders:
			for d in [-1, 1]:
				var at := cave.cell_of(b.position)
				if best.is_empty() and ways.has(at - Vector2i(d, 0)) and not b.falling():
					var to := _falls(at, d, {}, ways, CHAIN)
					if to.x >= 0:
						best = {"b": b, "from": at - Vector2i(d, 0), "dir": d, "to": to}
	_if = {}
	_lands.clear()
	return best


## Where a stone at `at` goes over an edge, when that opens new ground, now or after `more` falls; else (-1, -1).
func _falls(at: Vector2i, d: int, so_far: Dictionary, ways: Dictionary, more: int) -> Vector2i:
	var p := at
	while true:
		p += Vector2i(d, 0)
		if cave.solid(cave.letter(p)) or cave.boulder_at(p) != null or cave.beam_at(cave.cell_rect(p).get_center()):
			return Vector2i(-1, -1)
		_if = so_far.duplicate()
		_if[at] = "air"
		var rest := _rest(p)
		if rest == p:
			continue
		_if[rest] = "O"
		var then := _if
		if _new_ground(p - Vector2i(d, 0), ways) > 5:
			return p
		if more > 0:
			for side in [-1, 1]:
				if ways.has(rest - Vector2i(side, 0)) and (_falls(rest, side, then, ways, more - 1).x >= 0 or _onto_a_beam(rest, side, then, ways)):
					return p
		return Vector2i(-1, -1)
	return Vector2i(-1, -1)


## Does the stone that lies at `at` then roll along its floor onto a beam, and open new ground there?
func _onto_a_beam(at: Vector2i, d: int, so_far: Dictionary, ways: Dictionary) -> bool:
	var p := at + Vector2i(d, 0)
	while not cave.solid(cave.letter(p)) and cave.boulder_at(p) == null:
		_if = so_far.duplicate()
		_if[at] = "air"
		var beam := cave.beam_at(cave.cell_rect(p).get_center())
		if beam:
			if absf(bot._cx(p) - beam.position.x) < V3Props.Beam.NEAREST:
				return false
			_if[p] = "O"
			if _new_ground(p - Vector2i(d, 0), ways) > 5:
				return true
		elif _rest(p) != p:
			return false
		p += Vector2i(d, 0)
	return false


## Where a stone at p comes to rest; the floors it breaks on the way are air (in _if).
func _rest(p: Vector2i) -> Vector2i:
	var y := p.y
	while y < cave.level.height:
		var under := Vector2i(p.x, y + 1)
		if cave.letter(under) == "t" and y - p.y >= 2:
			for patch in cave.thin:
				if under in patch:
					for c in patch:
						_if[c] = "air"
		elif cave.solid(cave.letter(under)) or (cave.boulder_at(under) != null and not _if.has(under)) or (y == p.y and cave.letter(under) == "_"):
			break
		y += 1
	return Vector2i(p.x, y)


func _new_ground(start: Vector2i, ways: Dictionary) -> int:
	_lands.clear()
	var seen := {start: true}
	var q := [start]
	var n := 0
	while not q.is_empty():
		for m in moves(q.pop_back()):
			if not seen.has(m[1]):
				seen[m[1]] = true
				q.append(m[1])
				n += 0 if ways.has(m[1]) else 1
	return n


func _push(p: Dictionary) -> void:
	var b: V3Props.Boulder = p.b
	var want: float = bot._cx(p.to)
	var last := b.position.x
	var still := 0
	for i in 900:
		await bot._on_guard()
		h.ix = float(p.dir)
		await bot._frames()
		if bot._done() or not is_instance_valid(b) or b.falling() or (want - b.position.x) * p.dir <= 0.5:
			break
		still = still + 1 if absf(b.position.x - last) < 0.1 and i > 60 else 0
		last = b.position.x
		if still > 20:
			break
	h.ix = 0.0
	for i in 240:                                   # let it land, and the dust settle
		await bot._frames()
		if bot._done() or (i > 20 and not cave.boulders.any(func(x): return x.falling())):
			return
