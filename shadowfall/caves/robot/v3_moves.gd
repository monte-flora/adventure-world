class_name V3Moves
extends RefCounted
## What the cave robot (cave_robot.gd) knows about `format: 3` caves: the heavier Hero's jumps, the mantle,
## roots of any shape, logs and water, and how to open the way (docs/teen/redesign/caves_v3.md 8.3):
## light a niche, break a dam, hold the lantern up to pale roots, bait a loose stalactite for its stub.
## Like the rest of the robot it only presses buttons.

const T := 32.0

var bot: CaveRobot
var cave: CaveV3
var h: HeroSide
var _lands := {}
var _ways := 0
var _if := {}                                    # squares as they would be after a push (plan_push): "air", "O"


func _init(b: CaveRobot) -> void:
	bot = b
	cave = b.cave
	h = b.h


# ---------------------------------------------------------------- the map

func air(c: Vector2i) -> bool:
	var ch := cave.letter(c)
	if _if.has(c):
		return _if[c] == "air"
	return not cave.solid(ch) and ch not in "^!" and (not cave.water.has(c) or ch == "H") and cave.boulder_at(c) == null


func support(c: Vector2i) -> bool:
	var ch := cave.letter(c)
	if _if.has(c):
		return _if[c] == "O"
	return cave.solid(ch) or ch in "-_" or cave.boulder_at(c) != null or cave.ladder_top(c) or _log_top(c)


## A log's top holds you: the square under your feet when you stand on it.
func _log_top(c: Vector2i) -> bool:
	for l in cave.logs:
		if floori((l.position.y - 4.0) / T) == c.y - 1 and c.x * T >= l.position.x - 1.0 and (c.x + 1) * T <= l.position.x + l.width + 1.0:
			return true
	return false


func _root(c: Vector2i) -> bool:
	return cave.letter(c) == "H"


## Can you land here? Remembered while one route is planned (the planner asks many times).
func lands(c: Vector2i) -> bool:
	if not _lands.has(c):
		_lands[c] = c.x >= 0 and air(c) and support(c + Vector2i.DOWN)
	return _lands[c]


## On the roots: the square of them that holds you (your middle, or your hands).
func hanging() -> Vector2i:
	for dy in [0.0, -h.size.y / 2.0 + 3.0, h.size.y / 2.0 - 2.0]:
		var c := cave.cell_of(h.position + Vector2(0, dy))
		if _root(c):
			return c
	return cave.cell_of(h.position)


func moves(c: Vector2i) -> Array:
	var out := []
	var stands := support(c + Vector2i.DOWN)
	for d in [-1, 1]:
		var n := c + Vector2i(d, 0)
		if lands(n) and (stands or not _root(c)):
			out.append(["walk", n])
		elif air(n) and not _root(n) and (stands or not _root(c)):    # roots keep you: you only jump off them
			var f := n
			for k in 16:
				f += Vector2i.DOWN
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
	var lift := 2 if stands else 1
	for dy in range(-4, lift + 1):                  # up 2, or 3 across on the level, 4 down
		var far := 4 if dy == 0 else (3 if dy > 0 else (4 if dy == -1 else 5))
		if not stands:
			far = mini(far, 2)
		for dx in range(-far, far + 1):
			var t := c + Vector2i(dx, -dy)
			if dx == 0 or (absi(dx) == 1 and dy == 0) or (dy == 0 and bot._walkable(c, t)):
				continue
			if lands(t) and _clear(c, t, maxi(dy, 0)):
				out.append(["jump", t])
	if stands and h.feel.mantle > 0:                # a lip 3 up, right beside you
		for d in [-1, 1]:
			var t := c + Vector2i(d, -3)
			if cave.lip_at(t + Vector2i.DOWN) and lands(t) and air(c + Vector2i(0, -1)) and air(c + Vector2i(0, -2)) and air(c + Vector2i(0, -3)):
				out.append(["mantle", t])
	if stands:                                      # jump, and catch the roots with your hands
		for dy in range(0, 4):
			for dx in range(-2, 3):
				var t := c + Vector2i(dx, -dy)
				if _root(t) and not _root(c) and _clear(c, t, dy):
					out.append(["catch", t])
	return out


func _clear(a: Vector2i, b: Vector2i, up: int) -> bool:
	for k in range(1, maxi(up, 1) + 1):
		if not air(a + Vector2i(0, -k)):
			return false
	var hi := mini(a.y, b.y)
	var step := signi(b.x - a.x)
	var x := a.x
	while x != b.x:
		x += step
		for y in range(hi - (1 if absi(b.x - a.x) >= 2 and up < 3 else 0), (b.y if x == b.x else hi) + 1):
			if not air(Vector2i(x, y)):
				return false
	return true


# ---------------------------------------------------------------- moves with the buttons

## True when it was one of these moves (the others are the old robot's).
func did(kind: String, t: Vector2i) -> bool:
	if kind not in ["mantle", "catch", "roots"]:
		return false
	var tx := bot._cx(t)
	match kind:
		"mantle":
			await bot._center_on(bot.here())
			h.ix = signf(tx - h.position.x)
			for i in 12:                              # against the rock
				await bot._frames()
			h.jump_pressed = true
			h.jump_held = true
			for i in 90:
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
				await bot._frames()
				if bot._done():
					break
				if top and i > 2 and h.is_on_floor() and h.state == HeroSide.NORMAL:
					break
				if not top and h.state == HeroSide.CLIMB and bot.here() == t:
					break
	if bot._done():
		return true
	h.jump_held = false
	h.ix = 0.0
	h.iy = 0.0
	return true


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
	if cave.water.has(bot.here()) and h.state != HeroSide.CLIMB:
		bot.log.append("swim from %s" % str(bot.here()))
		await _swim()
		return true
	_ways += 1
	if _ways > 25:                                  # it isn't working
		return false
	var ways := _reachable()
	var near := func(goals: Array) -> bool: return goals.any(func(g): return ways.has(g))
	for n in cave.niches:
		if not cave.niches[n] and near.call([n]):
			bot.log.append("niche %s" % str(n))
			if await _go([n]):
				await bot._frames(60)                  # its light opens what it reaches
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
	var push := plan_push(ways)
	if not push.is_empty():
		bot.log.append("push %s to %s" % [str(cave.cell_of(push.b.position)), str(push.to)])
		if await _go([push.from]):
			await _push(push)
		return true
	var closed := _nearest_roots(ways)
	var first := 999                                 # how far to the nearest roots a lantern opens
	for r in closed:
		if _shut(r) and not V3Light.is_floor(r.cells):
			first = _far(ways, _quiet(_spots(r.cells)))
			break
	if await _by_a_cap(near, ways, first):
		return true
	for r in closed:
		if _shut(r) and not V3Light.is_floor(r.cells):      # light would take a floor of roots away
			var spots := _quiet(_spots(r.cells))
			if near.call(spots):
				bot.log.append("light the roots %s" % str(r.cells[0]))
				if await _go(spots):
					await _light_through(r)
				return true
	for s in cave.stones.duplicate():
		if not is_instance_valid(s) or s.falling:
			continue
		var under := []
		for y in range(s.cell.y + 1, cave.level.height):
			var c := Vector2i(s.cell.x, y)
			if not air(c):
				break
			if lands(c):
				under.append(c)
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
	return cave.letter(r.cells[0]) == "r"


## Where a raised lantern reaches these roots. Not from over them: roots under your feet are a floor.
func _spots(cells: Array) -> Array:
	var out := []
	var top_y: int = cells.map(func(c): return c.y).min()
	for r in range(-2, 4):
		for x in range(-4, 5):
			var c: Vector2i = cells[0] + Vector2i(x, r)
			for low in cells:
				c = Vector2i(low.x + x, low.y + r)
				if c.y < top_y:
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
		far[r.cells[0]] = _far(ways, _quiet(_spots(r.cells)))
	var out: Array = cave.roots.duplicate()
	out.sort_custom(func(a, b): return far[a.cells[0]] < far[b.cells[0]])
	return out


## How many moves to the nearest of these squares (999: no way).
func _far(ways: Dictionary, spots: Array) -> int:
	return spots.map(func(c): return ways.get(c, 999)).reduce(func(a, b): return mini(a, b), 999)


## Roots no quiet spot reaches, but a glow cap does: light the cap, lower the lantern, and go. Not when other closed
## roots are nearer (`first`): those are the way he is going.
func _by_a_cap(near: Callable, ways: Dictionary, first: int) -> bool:
	for r in cave.roots:
		if not _shut(r) or V3Light.is_floor(r.cells):
			continue
		for c in cave.caps:
			var from := cave.cell_rect(c.cell).get_center()
			if not r.cells.any(func(q): return from.distance_to(cave.cell_rect(q).get_center()) <= V3Light.Cap.REACH * T and cave.clear_line(from, cave.cell_rect(q).get_center())):
				continue
			var spots := _quiet(_spots([c.cell]))
			if not near.call(spots) or near.call(_quiet(_spots(r.cells))) or _far(ways, spots) > first:
				continue
			bot.log.append("light the cap %s" % str(c.cell))
			if await _go(spots):
				await bot._center_on(bot.here())
				h.tool_held = true
				for i in 60:
					await bot._frames()
					if bot._done() or c.left > 0:
						break
				h.tool_held = false
				for i in 60:                             # it opens them alone
					await bot._frames()
					if bot._done() or (r.open >= 1.0 and h.raised == 0.0):
						break
			return true
	return false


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
	var most := 8                                   # squares: less than this is only the stone's own shadow
	for b in cave.boulders:
		var at := cave.cell_of(b.position)
		for d in [-1, 1]:
			var from := at - Vector2i(d, 0)
			if not ways.has(from) or b.falling():
				continue
			var p := at
			while true:
				p += Vector2i(d, 0)
				if cave.solid(cave.letter(p)) or cave.boulder_at(p) != null:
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
				if rest != p:
					break
	_lands.clear()
	return best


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
