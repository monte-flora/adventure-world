class_name CaveRobot
extends RefCounted
## A robot that beats a cave with real physics: it only presses the Hero's buttons (ix, iy, jump,
## attack, interact) and never moves the Hero by hand. It plans a route over the cells you can stand
## in (walk, jump up to 3, drop, climb, grab a hanging vine, ride a geyser, mushroom or lift), does one move, looks where it really
## landed, and plans again. Goal: take the diamond (*), then touch E.
##   var bot := CaveRobot.new(cave); var ok: bool = await bot.run(test_case, 20000)

const T := 32.0
const AVOID := "^~!nAJ"
const PATIENCE := 3600                           # frames (60 s) with nothing new: no square he had not been on, nothing taken, dug or opened
const DASH_JUMP := 4                             # a dash jump counts as so many moves: where he can walk or hop there he does

var cave: CaveScene
var h: HeroSide
var log := PackedStringArray()                   # what it did, for a failing test's message
var _tc                                           # the TestCase (for physics_frames)
var beaten := false                              # the last run got the lode and out (tests keep it here)
var _dig_ok := false                             # may plan through cracked rock (it strikes it)
var exit := "E"                                  # the letter it goes out by: E, or the digit of a door (v3_doors.gd)
var take := true                                 # false: it leaves the lode where it is, and only goes out
var _left := false                               # it walked out through E
var v3: V3Moves                                  # what it knows about `format: 3` caves, or null
var patience := PATIENCE                         # a test that waits for him to give up may ask for less
var stalled := false                             # it gave up: PATIENCE ran out
var longest_wait := 0                            # the most frames it ever went with nothing new
var _seen := {}                                  # squares he has been on since the cave last changed
var _fewest := 1 << 30                           # letters left in the cave, at the fewest
var _waited := 0
var _star_left := true                           # the diamond was still there when it left


func _init(c: CaveScene) -> void:
	cave = c
	h = c.hero
	h.set_meta("test", true)
	if c is CaveV3:
		v3 = V3Moves.new(self)
		if not _has("E"):                              # an area with no way to the map: by its last open door
			for d in c.doors.list.values():
				if d.open:
					exit = d.n
	c.left_cave.connect(func(_f): _left = true; _star_left = _has("*"))


# ------------------------------------------------------------------ the map as the robot sees it

func _has(ch: String) -> bool:
	for row in cave.grid:
		if ch in row:
			return true
	return false


func _l(c: Vector2i) -> String:
	return cave.letter(c)


func _free(c: Vector2i) -> bool:
	if v3:
		return v3.air(c)
	var ch := _l(c)
	if ch == "B" and _dig_ok:
		return true
	return not CaveTiles.is_solid(ch) and ch not in AVOID and not _jet_fire(c)


func _jet_fire(c: Vector2i) -> bool:
	for k in CaveScene.JET_HEIGHT:
		if _l(c + Vector2i(0, k)) == "J":
			return true
	return false


func _support(c: Vector2i) -> bool:
	if v3:
		return v3.support(c)
	var ch := _l(c)
	return CaveTiles.is_solid(ch) or ch in "=-" or cave.ladder_top(c)


func standable(c: Vector2i) -> bool:
	return c.x >= 0 and _free(c) and (_support(c + Vector2i.DOWN) or _l(c) in CaveTiles.CLIMB)


## Walk, drop or jump here and you stand on something (a ladder's middle you only reach by climbing).
func _landable(c: Vector2i) -> bool:
	if v3:
		return v3.lands(c)
	return standable(c) and _support(c + Vector2i.DOWN)


## Where the Hero stands now (its cell), or the cell below if it is still in the air.
func here() -> Vector2i:
	if v3 and h.state == HeroSide.CLIMB:
		return v3.hanging()
	if v3 and cave.deep(h):
		return v3.wet_here()
	return cave.cell_of(h.position + Vector2(0, h.size.y / 2.0 - 4))


# ------------------------------------------------------------------ moves

## Moves from a cell: [kind, target]. kind: walk, drop, jump, climb, launch, grab, ride.
func moves(c: Vector2i) -> Array:
	if v3:
		return v3.moves(c)
	var out := []
	for d in [-1, 1]:
		var n := c + Vector2i(d, 0)
		if _landable(n):
			out.append(["walk", n])
		elif _free(n):
			var f := n
			for k in 14:
				f += Vector2i.DOWN
				if not _free(f):
					break
				if _landable(f):
					out.append(["drop", f])
					break
	if _l(c + Vector2i.DOWN) == "-":                 # stand on a crumbly ledge and fall through it
		var f := c + Vector2i.DOWN
		for k in 20:
			if _landable(f):
				out.append(["sink", f])
				break
			f += Vector2i.DOWN
			if not _free(f):
				break
	var below := _l(c + Vector2i.DOWN)
	var lift := 3
	if not _support(c + Vector2i.DOWN):             # off a ladder you jump at 0.8 speed
		lift = 2
	elif below == "o":
		lift = 6
	elif below == "M":
		lift = 7
	for dy in range(-3, lift + 1):
		for dx in range(-4, 5):
			if dx == 0 and dy <= 0:
				continue
			if absi(dx) <= 1 and dy == 0:
				continue
			var t := c + Vector2i(dx, -dy)
			if dy == 0 and _walkable(c, t):
				continue                                    # flat and solid all the way: just walk
			if dy >= 3 and lift == 3 and absi(dx) > 1 and not _box_clear(c, t):
				continue                                    # you rise 3 before you can steer: no time left to go over
			if dy < 0 and _pass(c + Vector2i(0, -3)) and not _pass(c + Vector2i(signi(dx), -3)):
				continue                                    # a wall over the way: a jump rises along it and lands back here (drop instead)
			if dy <= 0 and _l(t) == "=":
				continue                                    # you land on a ledge, never in it (a vine's top right under one)
			if _landable(t) and _arc_clear(c, t, maxi(dy, 0)):
				out.append(["launch" if lift > 3 else "jump", t])
	if _l(c) in CaveTiles.CLIMB or _l(c + Vector2i.DOWN) in CaveTiles.CLIMB:
		var u := c
		while _l(u) in CaveTiles.CLIMB or (u == c and _l(u + Vector2i.DOWN) in CaveTiles.CLIMB):
			u += Vector2i.UP
			if standable(u) and u != c:
				out.append(["climb", u])
		var dn := c                                  # down the ladder (through a gap a gate left)
		for k in 16:
			var nx := dn + Vector2i.DOWN
			if not (_l(nx) in CaveTiles.CLIMB or (k > 0 and _free(nx))):
				break
			dn = nx
			if standable(dn) and _support(dn + Vector2i.DOWN):
				out.append(["climb", dn])
				break
	for dy in range(-3, (3 if _support(c + Vector2i.DOWN) else 2)):   # jump and catch a vine that hangs in the air
		for dx in range(-4, 5):
			var t := c + Vector2i(dx, -dy)
			if (dx == 0 and dy <= 0) or (absi(dx) > 3 and dy > 0) or _l(t) not in CaveTiles.CLIMB or _support(t + Vector2i.DOWN) or cave.ladder_top(t):
				continue
			if dy < 0 and _open_top(t):
				continue                                    # you climb down that one from its top
			if _arc_clear(c, t, maxi(dy, 0), true):
				out.append(["grab", t])
	if _l(c) in CaveTiles.CLIMB:                     # down a vine a little, for a lower jump
		var v := c + Vector2i.DOWN
		while _l(v) in CaveTiles.CLIMB:
			out.append(["climb", v])
			v += Vector2i.DOWN
	for b in _lifts():                               # step on a lift here, step off beside it at another height
		if c.y + 1 < b.position.y or c.y + 1 >= b.end.y or c.x not in [b.position.x - 1, b.end.x]:
			continue
		for y in range(b.position.y - 1, b.end.y - 1):
			for x in [b.position.x - 1, b.end.x]:
				if y != c.y and _landable(Vector2i(x, y)):
					out.append(["ride", Vector2i(x, y)])
	return out


## The ladder or vine at c ends in the open: its top is a place to stand.
func _open_top(c: Vector2i) -> bool:
	while _l(c) in CaveTiles.CLIMB:
		c += Vector2i.UP
	return _free(c)


## The shafts of the lifts (U), in cells.
func _lifts() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for p in cave.props.get_children():
		if p is CaveProps.Platform and p.a.x == p.b.x:
			out.append(Rect2i(cave.cell_of(p.a), Vector2i(roundi(p.size.x / T), roundi((p.b.y - p.a.y) / T) + 1)))
	return out


func _lift_beside(c: Vector2i) -> CaveProps.Platform:
	for p in cave.props.get_children():
		if p is CaveProps.Platform and p.a.x == p.b.x and c.x in [int(p.a.x / T) - 1, int((p.a.x + p.size.x) / T)]:
			return p
	return null


func _walkable(a: Vector2i, b: Vector2i) -> bool:
	var x := a.x
	while x != b.x:
		x += signi(b.x - a.x)
		if not _landable(Vector2i(x, a.y)):
			return false
	return true


## Room for the arc: headroom over the start, a clear corridor along the higher end, and down into the target.
func _arc_clear(a: Vector2i, b: Vector2i, up: int, catch := false) -> bool:
	for k in range(1, maxi(up, 1) + 1):
		if not _pass(a + Vector2i(0, -k)):
			return false
	var far := absi(b.x - a.x) >= 3
	var hi := mini(a.y, b.y)
	var rows := [hi] if up > 0 else [hi - 1]        # going up you arrive level with the target
	if far:
		rows.append(rows[0] - 1)
	var step := signi(b.x - a.x)
	var x := a.x
	while x != b.x:
		x += step
		var col := rows.duplicate()
		if x == b.x:
			col = range(rows.min(), b.y + 1)
		for y in col:
			if not _pass(Vector2i(x, y)):
				return false
			if x == b.x and y < b.y and not catch and cave.ladder_top(Vector2i(x, y)):
				return false                              # you'd land on the ladder top
	return true


## Nothing in the box between a and b (an up-jump; minus a's column): you may steer from the take-off.
func _box_clear(a: Vector2i, b: Vector2i) -> bool:
	var step := signi(b.x - a.x)
	if step == 0:
		return false
	var x := a.x
	while x != b.x:
		x += step
		var lo := a.y + 1 if x == a.x + step else a.y   # past the first step you're off the floor row
		for y in range(b.y, lo):
			if not _pass(Vector2i(x, y)):
				return false
	return true


func _pass(c: Vector2i) -> bool:
	if _l(c) == "B":                                  # you dig cracked rock on foot, not mid-jump
		return false
	return _free(c) or (_jet_fire(c) and _l(c) != "J") or _l(c) in "=-" + CaveTiles.CLIMB


## Breadth-first route to any goal cell: a list of [kind, cell].
func route(goals: Array) -> Array:
	if v3:
		v3._lands.clear()
	var start := here()
	var prev := {start: null}
	var far := {start: 0}
	var due := [[start]]                             # squares by how far they are: a move counts 1, a dash jump more, a dive its length
	var n := 0
	while n < due.size():
		for c: Vector2i in due[n]:
			if far[c] < n:
				continue                                # there was a shorter way
			if c in goals:
				var path := []
				while prev[c] != null:
					path.push_front([prev[c][0], c])
					c = prev[c][1]
				return path
			for m in moves(c):
				var at: int = n + (DASH_JUMP if m[0] == "dash_leap" else (maxi(absi(m[1].x - c.x), 1) if m[0] == "dive" else 1))
				if at < far.get(m[1], 1 << 30):
					far[m[1]] = at
					prev[m[1]] = [m[0], c]
					while due.size() <= at:
						due.append([])
					due[at].append(m[1])
		n += 1
	return []


# ------------------------------------------------------------------ doing a move with the buttons

func _frames(n := 1) -> void:
	await _tc.physics_frames(n)
	if not _done():
		_watch(n)


## Is it getting anywhere? Something gone from the cave for good (the lode, a gate, dug rock) starts the squares afresh:
## the way back out is new too. Crumbled ledges come back, so they don't count.
func _watch(n: int) -> void:
	_waited += n
	var at := cave.cell_of(h.position)
	var fresh := not _seen.has(at)
	_seen[at] = true
	if fresh or _waited % 30 < n:
		var left := 0
		for row in cave.grid:
			left += row.length() - row.count(".") - row.count("-")
		if left < _fewest:
			_fewest = left
			_seen = {at: true}
			fresh = true
	longest_wait = maxi(longest_wait, _waited)
	if fresh:
		_waited = 0
	elif _waited >= patience:
		stalled = true
		log.append("gave up at %s: nothing new for %d s" % [at, patience / 60])


func _cx(c: Vector2i) -> float:
	return c.x * T + T / 2.0


func _done() -> bool:
	return _left or stalled or not is_instance_valid(cave) or not is_instance_valid(h) or cave.leaving


func _wait_trap_safe() -> void:
	for i in 200:
		if (cave.clock % (CaveScene.TRAP_DOWN + CaveScene.TRAP_UP)) < 8:
			return
		await _frames()
		if _done():
			return


func _center_on(c: Vector2i) -> void:
	for i in 60:
		var dx := _cx(c) - h.position.x
		if absf(dx) < 3.0 and absf(h.velocity.x) < 30.0:
			break
		h.ix = clampf(dx / 12.0, -1.0, 1.0)
		await _frames()
		if _done():
			return
	h.ix = 0.0


func _fight() -> void:
	for m in cave.monsters.get_children():
		if m is CaveMonster and m.position.distance_to(h.position) < 1.6 * T:
			h.facing = 1 if m.position.x > h.position.x else -1
			h.attack_pressed = true


## Asked every frame of a long push: the playtester looks up from it (play_robot.gd).
func _on_guard() -> void:
	pass


## A sexton hangs on his way: he calls it out from where he stands, strikes as it comes, or goes by while it is dazed.
## A dash jump's way is the top of its arc.
func _meet(t: Vector2i, kind := "") -> void:
	var to_go := Vector2(_cx(t), (t.y + 0.5) * T)
	var up := Vector2(0, -2.5 * T) if kind == "dash_leap" else Vector2.ZERO
	for m in cave.monsters.get_children():
		if not m is V3Flyer or m.is_queued_for_deletion() or not h.is_on_floor() or _l(here() + Vector2i.DOWN) in ["-", "_"]:
			continue
		if Geometry2D.get_closest_point_to_segment(m.home, h.position + up, to_go + up).distance_to(m.home) > 1.5 * T:
			continue
		for i in 300:
			if _done() or not is_instance_valid(m) or m.is_queued_for_deletion():
				break
			var to: Vector2 = m.position - h.position
			var near: bool = absf(to.x) < h.reach() + 8.0 and absf(to.y) < 1.2 * T
			if m.hp > 1 and (m.mood in [V3Flyer.DAZE, V3Flyer.RETURN] or m.mood == V3Flyer.HOVER and m.cool > 0):
				break                                      # no blow of his kills it: by while it can't
			if (m.mood in [V3Flyer.DAZE, V3Flyer.RETURN] and not near) or (m.mood == V3Flyer.HOVER and m.cool == 0 and not m._sees(h, V3Flyer.SEES)):
				break
			h.ix = 0.0
			if absf(to.x) > 4.0:
				h.facing = 1 if to.x > 0.0 else -1
			h.iy = -1.0 if to.y < -absf(to.x) else 0.0
			if near or (m.mood == V3Flyer.DART and to.length() < 2.2 * T):
				h.attack_pressed = true
			await _frames()
		if _done():
			return
		h.iy = 0.0


func do_move(kind: String, t: Vector2i) -> void:
	if v3:
		var stood := here()
		await _meet(t, kind)
		if _done() or here() != stood:
			return                                     # shoved off the plan: plan again
	if v3 and await v3.did(kind, t):
		return
	var from := here()
	var crosses := false
	for x in range(mini(from.x, t.x), maxi(from.x, t.x) + 1):
		for y in range(mini(from.y, t.y) - 1, maxi(from.y, t.y) + 2):
			if _l(Vector2i(x, y)) in "AJ":
				crosses = true
	if kind in ["jump", "launch", "climb", "sink", "grab", "ride"] and _l(from + Vector2i.DOWN) not in ["-", "_"]:   # no time on a crumbly ledge
		await _center_on(from)
		if _done():
			return
	if crosses:
		await _wait_trap_safe()
		if _done():
			return
	for b in [t, t + Vector2i.UP]:
		if _l(b) == "B" and absi(b.x - from.x) <= 1:            # cracked rock in the way: strike it, dig it
			h.iy = float(signi(b.y - from.y))
			await _clear_ahead(float(b.x - from.x) if b.x != from.x else float(h.facing))
			if _done():
				return
			h.iy = 0.0
	var tx := _cx(t)
	var floor_y := (t.y + 1) * T
	match kind:
		"walk", "drop":
			for i in 90:
				_fight()
				var dx := tx - h.position.x
				h.ix = clampf(dx / 8.0, -1.0, 1.0)
				await _frames()
				if _done() or (absf(dx) < 5.0 and h.is_on_floor() and (v3 == null or kind == "walk" or here().y != from.y)):
					break
				if v3 and kind == "walk" and h.is_on_floor() and here().y > t.y:
					return                                 # he has come down lower than that: plan again
				if v3 and v3.back and kind == "walk" and i > 6 and absf(h.velocity.x) < 1.0 and h.is_on_floor():
					h.jump_pressed = true                  # off a shelf that has sagged, over the edge of the next
				if v3 and kind == "walk" and h.is_on_floor() and here().y > t.y + 1:
					break                                  # off the edge: plan again from down there
				if kind == "walk" and i > 30 and absf(h.velocity.x) < 1.0:
					await _clear_ahead(signf(dx))
					if _done():
						return
		"sink":
			for i in 300:
				h.ix = clampf((tx - h.position.x) / 8.0, -1.0, 1.0) if absf(tx - h.position.x) > 3.0 else 0.0
				await _frames()
				if _done() or (here() == t and h.is_on_floor()):
					break
		"climb":
			h.iy = -1.0 if t.y < from.y else 1.0
			for i in 240:
				await _frames()
				if _done() or (h.state == HeroSide.NORMAL and i > 2) or here().y == t.y:
					break
			if _done():
				return
			h.iy = 0.0
			for i in 40:
				h.ix = clampf((tx - h.position.x) / 8.0, -1.0, 1.0)
				await _frames()
				if _done() or (h.is_on_floor() and absf(tx - h.position.x) < 5.0):
					break
		"grab":
			h.ix = signf(tx - h.position.x) if t.x != from.x else 0.0
			h.jump_pressed = true
			h.jump_held = true
			for i in 90:
				await _frames()
				if _done() or (i > 3 and (h.state == HeroSide.CLIMB or h.is_on_floor())):
					break
				var dx := tx - h.position.x
				h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
				h.iy = -1.0 if absf(dx) < 12.0 else 0.0     # UP catches it
		"ride":
			var lift := _lift_beside(from)
			var mid := lift.a.x + lift.size.x / 2.0
			var side := signf(mid - h.position.x)
			var brink := (lift.a.x if side > 0.0 else lift.a.x + lift.size.x) - side * (h.size.x / 2.0 + 1.0)
			for i in 900:                                 # at the brink, wait until it is about level, then hop on (a lift 1 px up is a wall)
				var gap := lift.position.y - (from.y + 1) * T
				var off := brink - h.position.x
				if absf(gap) < 12.0 and absf(off) < 3.0:
					break
				h.ix = clampf(off / 12.0, -1.0, 1.0) if absf(off) > 1.0 else 0.0
				await _frames()
				if _done():
					return
			h.jump_pressed = true
			h.jump_held = true
			for i in 900:                                 # stand in its middle until it is level with the way off
				h.ix = clampf((mid - h.position.x) / 12.0, -1.0, 1.0)
				await _frames()
				if _done():
					return
				if i > 3 and h.is_on_floor() and absf(lift.position.y - floor_y) < 2.0:
					break
			for i in 60:
				h.ix = clampf((tx - h.position.x) / 8.0, -1.0, 1.0)
				await _frames()
				if _done() or (absf(tx - h.position.x) < 5.0 and h.is_on_floor()):
					break
		"jump", "launch":
			if kind == "launch":                       # wait for the geyser to throw you (a mushroom bounces anyway)
				for i in 200:
					if not h.is_on_floor():
						break
					await _frames()
					if _done():
						return
			else:
				if h.state == HeroSide.CLIMB:            # off a ladder: the steer at the press is your run
					h.ix = signf(tx - h.position.x)
				h.jump_pressed = true
			h.jump_held = true
			var wide := t.y >= from.y or _box_clear(from, t)   # else rise first, then steer over the lip
			if v3 and not wide and absi(t.x - from.x) >= 3:      # 2 squares of open air before the lip: steer at once, or he falls short
				wide = _box_clear(from, Vector2i(t.x - signi(t.x - from.x), t.y))
			for i in 150:
				await _frames()
				if _done():
					break
				var bottom := h.position.y + h.size.y / 2.0
				if wide or bottom < floor_y - 4.0 or h.velocity.y > 0.0:
					var dx := tx - h.position.x
					h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
				if i > 3 and h.is_on_floor():
					break
	for i in 20:                                    # v3: landed with his heels over the lip: a step on, or he "falls" back and tries again
		if v3 == null or _done() or kind != "jump" or here() == t or here().y != t.y or not h.is_on_floor() or _l(here() + Vector2i.DOWN) not in [".", "H"]:
			break
		h.ix = signf(tx - h.position.x)
		await _frames()
	if _done():
		return
	h.jump_held = false
	h.ix = 0.0
	h.iy = 0.0


## Stuck against something: strike it and dig (cracked rock, a lever's gate is opened elsewhere).
func _clear_ahead(d: float) -> void:
	h.facing = 1 if d > 0 else -1
	h.attack_pressed = true
	await _frames(16)
	if _done():
		return
	h.interact_pressed = true
	await _frames(2)
	if _done():
		return


# ------------------------------------------------------------------ the whole cave

func _goals_next_to(letters: String) -> Array:
	var out := []
	for r in cave.grid.size():
		for c in cave.grid[r].length():
			if cave.grid[r][c] in letters:
				for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
					if standable(Vector2i(c, r) + d):
						out.append(Vector2i(c, r) + d)
				if v3 and letters == "*":
					out.append_array(v3.wet_beside(Vector2i(c, r)))
	return out


func _goals_on(letters: String) -> Array:
	var out := []
	for r in cave.grid.size():
		for c in cave.grid[r].length():
			if cave.grid[r][c] in letters and standable(Vector2i(c, r)):
				out.append(Vector2i(c, r))
	return out


## Take what's next to you: bump/strike ore, pull a lever.
func _use(letters: String) -> void:
	var c := here()
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _l(c + d) in letters:
			h.facing = 1 if d.x >= 0 else -1
			h.iy = float(d.y)
			h.ix = float(d.x)
			h.attack_pressed = true
			await _frames(16)
			if _done():
				return
			h.iy = 0.0
			h.ix = 0.0
			h.interact_pressed = true
			await _frames(4)
			if _done():
				return
			return


func _wants() -> bool:
	return take and _has("*")


## Run the cave. True once it has the diamond (if there is one) and left through E.


func run(tc, max_moves := 400) -> bool:
	_tc = tc
	if v3 and exit != "E":
		v3.through = exit
	await _frames(20)
	if _done():
		return _left and not (take and _star_left)
	var stuck := 0
	for n in max_moves:
		if _done():
			break
		_dig_ok = false
		var goals := _goals_next_to("*") if _wants() else _goals_on(exit)
		var path := route(goals)
		if path.is_empty() and _has("G"):
			path = route(_goals_next_to("L"))
			if not path.is_empty() and path.size() == 0:
				pass
		if path.is_empty():
			_dig_ok = true
			goals = _goals_next_to("*") if _wants() else _goals_on(exit)
			path = route(goals)
		if path.is_empty() and here() in goals:
			path = []
		if here() in goals:
			await _use("*" if _wants() else exit)
			if _done():
				break
			if not _wants():
				log.append("took the diamond")
			stuck += 1
			if _wants() and stuck > 4:
				return false
			continue
		if path.is_empty() and v3 and here() not in goals and await v3.open_way():
			continue
		if path.is_empty():
			var lever := route(_goals_next_to("L"))
			if here() in _goals_next_to("L") and _has("G"):
				await _use("L")
				if _done():
					break
				log.append("pulled a lever")
				continue
			if lever.is_empty():
				log.append("no route from %s" % str(here()))
				if not (v3 and cave.brackets.any(func(b): return not b.up())):      # a shelf that tipped is back in 3 seconds
					stuck += 3                       # crumbled ledges come back: wait and look again
				if stuck > 12:
					return false
				await _frames(60)
				if _done():
					break
				continue
			path = lever
		var before := here()
		var m: Array = path[0]
		log.append("%s %s>%s" % [str(before), m[0], str(m[1])])
		if log.size() > 60:
			log = log.slice(log.size() - 60)
		await do_move(m[0], m[1])
		if _done():
			break
		stuck = stuck + 1 if here() == before else 0
		if stuck > 6:
			await _clear_ahead(1.0 if m[1].x > before.x else -1.0)
			if _done():
				break
		if stuck > 12:
			log.append("stuck at %s pos %s state %d vel %s gate %s%s" % [str(here()), str(h.position), h.state, str(h.velocity), _l(here() + Vector2i(1, -1)), _l(here() + Vector2i(1, 0))])
			return false
	return _left and not (take and _star_left)
