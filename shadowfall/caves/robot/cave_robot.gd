class_name CaveRobot
extends RefCounted
## A robot that beats a cave with real physics: it only presses the Hero's buttons (ix, iy, jump,
## attack, interact) and never moves the Hero by hand. It plans a route over the cells you can stand
## in (walk, jump up to 3, drop, climb, ride a geyser, mushroom, platform or swinging vine, scale a
## climbing wall), does one move, looks where it really
## landed, and plans again. Goal: take the diamond (*), then touch E.
##   var bot := CaveRobot.new(cave); var ok: bool = await bot.run(test_case, 20000)

const T := 32.0
const AVOID := "^~!nAJ"

var cave: CaveScene
var h: HeroSide
var log := PackedStringArray()                   # what it did, for a failing test's message
var _tc                                           # the TestCase (for physics_frames)
var _dig_ok := false                             # may plan through cracked rock (it strikes it)
var _left := false                               # it walked out through E
var _flow := false                               # the next move is a step the same way: don't stop in between
var _star_left := true                           # the diamond was still there when it left


func _init(c: CaveScene) -> void:
	cave = c
	h = c.hero
	h.set_meta("test", true)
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
	var ch := _l(c)
	return CaveTiles.is_solid(ch) or ch in "=-" or cave.ladder_top(c)


func standable(c: Vector2i) -> bool:
	return c.x >= 0 and _free(c) and (_support(c + Vector2i.DOWN) or _l(c) in CaveTiles.CLIMB)


## Walk, drop or jump here and you stand on something (a ladder's middle you only reach by climbing).
func _landable(c: Vector2i) -> bool:
	return standable(c) and _support(c + Vector2i.DOWN)


## Where the Hero stands now (its cell), or the cell below if it is still in the air.
func here() -> Vector2i:
	if h.state == HeroSide.ROPE and is_instance_valid(h.rope):
		return _rope_cell(h.rope)
	return cave.cell_of(h.position + Vector2(0, HeroSide.SIZE.y / 2.0 - 4))


# ------------------------------------------------------------------ moves

## Moves from a cell: [kind, target]. kind: walk, drop, jump, climb, launch.
func moves(c: Vector2i) -> Array:
	var out := []
	var hung = _rope_at(c)
	if hung != null:                                 # on a swinging vine: let go to land, or onto the next vine
		return _rope_moves(hung, c)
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
			if lift == 2 and dy > 0 and absi(dx) > 2:
				continue                                    # a ladder jump rises 2.2 at most: no reach left
			if dy == 0 and _walkable(c, t):
				continue                                    # flat and solid all the way: just walk
			if dy >= 3 and lift == 3 and absi(dx) > 1 and not _box_clear(c, t):
				continue                                    # you rise 3 before you can steer: no time left to go over
			if _landable(t) and _arc_clear(c, t, maxi(dy, 0)):
				out.append(["launch" if lift > 3 else "jump", t])
	for p in _platforms():                           # ride a moving platform (P, U) from one side to another
		for t in _ride_ends(p, c):
			out.append(["ride", t])
	for rope in _ropes():
		if _rope_reach(rope, c):
			out.append(["grab", _rope_cell(rope)])
	for d in [-1, 1]:
		for t in _scale_ends(c, d):
			out.append(["scale", t])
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
	return out


## The cave's moving platforms (a P row or a U block whose track has two different ends).
func _platforms() -> Array:
	var out := []
	for p in cave.props.get_children():
		if p is CaveProps.Platform and p.a.distance_to(p.b) >= 1.0:
			out.append(p)
	return out


## The first cell you can land on beside a platform's end, from one row above its top down 3.
func _step_off(col: int, row: int) -> Array:
	for dy in 4:
		var t := Vector2i(col, row - 1 + dy)
		if _landable(t):
			return [t]
		if not _free(t):
			break
	return []


## Where a ride on platform p that starts near it at c can end: the cells at its other stops.
## P (side to side): on at one end of the row, off at the other. U (up and down): on at one height, off
## at any other, on either side. You get on level with it, or by a jump up of 1 or 2.
const RIDE_GAP := 2                              # columns of air you may jump between the ground and its end

func _ride_ends(p, c: Vector2i) -> Array:
	var out := []
	var left := int(p.a.x / T)
	var wide := int(p.size.x / T)
	var top := int(p.a.y / T)
	if is_equal_approx(p.a.y, p.b.y):                # P: columns left .. right, its top is the top of row `top`
		var right := int(p.b.x / T) + wide - 1
		if c.y < top - 2 or c.y > top + 1:
			return out
		var from_left := c.x < left and c.x >= left - 1 - RIDE_GAP
		var from_right := c.x > right and c.x <= right + 1 + RIDE_GAP
		var inside := c.x >= left and c.x <= right and c.y >= top - 1   # ground under the track: hop on anywhere
		for g in RIDE_GAP + 1:
			if from_left or inside:
				out.append_array(_step_off(right + 1 + g, top))
			if from_right or inside:
				out.append_array(_step_off(left - 1 - g, top))
		return out.filter(func(t): return t != c)
	var bottom := int(p.b.y / T)                     # U: its top rides from the top of row `top` to row `bottom`
	if c.x < left - 1 - RIDE_GAP or c.x > left + wide + RIDE_GAP or c.y + 1 < top or c.y + 1 > bottom + 2:
		return out
	for row in range(top - 2, bottom + 1):
		for g in RIDE_GAP + 1:
			for col: int in [left - 1 - g, left + wide + g]:
				var t := Vector2i(col, row)
				if t != c and absi(row - c.y) > 2 and _landable(t):
					out.append(t)
	return out


## The platform whose ride from `from` can end at t.
func _platform_for(from: Vector2i, t: Vector2i):
	for p in _platforms():
		if t in _ride_ends(p, from):
			return p
	return null


## Ride: wait for the platform at your side, get on, stay in its middle, get off at t.
func _ride(from: Vector2i, t: Vector2i) -> void:
	var p = _platform_for(from, t)
	if p == null:
		return
	var side_to_side: bool = is_equal_approx(p.a.y, p.b.y)
	var floor_y := (from.y + 1) * T
	var under: bool = from.x * T >= p.a.x and (from.x + 1) * T <= p.b.x + p.size.x
	var on_x: float = clampf(_cx(from) - p.size.x / 2.0, p.a.x, p.b.x) if side_to_side else p.a.x
	var on_y := clampf(floor_y, p.a.y, p.b.y)        # the height you get on at
	for i in 900:                                    # wait for it to come to your side (or your height)
		_fight()
		if side_to_side:
			if absf(p.position.x - on_x) < (40.0 if under else 14.0):
				break
		elif absf(p.position.y - on_y) < 10.0 and (p.dir < 0.0 or p.b.y - p.position.y < 14.0 or on_y > p.b.y - 1.0):
			break
		await _frames()
		if _done():
			return
	var gap: float = maxf(p.position.x - (h.position.x + 10.0), h.position.x - 10.0 - (p.position.x + p.size.x))
	if floor_y > p.position.y + 6.0 or gap > 14.0:   # its top is above your feet, or a gap: jump onto it
		h.jump_pressed = true
		h.jump_held = true
	for i in 150:                                    # get on: over its lip first, then to its middle
		var dx: float = p.position.x + p.size.x / 2.0 - h.position.x
		var bottom := h.position.y + HeroSide.SIZE.y / 2.0
		if bottom > p.position.y + 2.0 and h.jump_held and absf(dx) < p.size.x / 2.0 + 14.0 and h.velocity.y < 0.0:
			h.ix = 0.0                               # beside its edge and still under its top: rise first
		else:
			h.ix = clampf(dx / 8.0, -1.0, 1.0)
		await _frames()
		if _done():
			return
		if h.is_on_floor() and i > 3 and (absf(dx) < 8.0 or bottom > p.position.y + 24.0):
			break
	h.jump_held = false
	if h.position.y + HeroSide.SIZE.y / 2.0 > p.position.y + 24.0:
		return                                       # missed it: plan again
	var off_y := (t.y + 1) * T
	var goal_x: float = clampf(_cx(t) - p.size.x / 2.0, p.a.x, p.b.x)
	for i in 1200:                                   # ride: stay in the middle until it is at t's side
		_fight()
		var dx: float = p.position.x + p.size.x / 2.0 - h.position.x
		h.ix = clampf(dx / 8.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
		var there: bool
		if side_to_side:
			there = absf(p.position.x - goal_x) < 8.0
		else:
			there = p.position.y <= clampf(off_y, p.a.y, p.b.y) + 3.0 and p.position.y > off_y - 40.0
		if there and h.is_on_floor():
			break
		if h.position.y > p.position.y + 40.0 or h.state != HeroSide.NORMAL:
			return                                   # fell off: plan again
		await _frames()
		if _done():
			return
	var tx := _cx(t)
	var lip: float = absf(tx - h.position.x) - p.size.x / 2.0
	if lip > 24.0 or p.position.y > off_y + 4.0:     # a gap or a step up to t: jump
		h.jump_pressed = true
		h.jump_held = true
	for i in 90:                                     # step off
		var dx := tx - h.position.x
		h.ix = clampf(dx / 8.0, -1.0, 1.0)
		await _frames()
		if _done() or (i > 3 and absf(dx) < 5.0 and h.is_on_floor()):
			break


# ------------------------------------------------------------------ swinging vines (R)

func _ropes() -> Array:
	return cave.props.get_children().filter(func(p): return p is CaveProps.Rope)


## The cell that stands for "hanging on this vine": its lowest one.
func _rope_cell(r) -> Vector2i:
	return cave.cell_of(r.position + Vector2(0, r.length - 4.0))


func _rope_at(c: Vector2i):
	if _l(c) != "R":
		return null
	for r in _ropes():
		if _rope_cell(r) == c:
			return r
	return null


## Can you jump from c into the vine? Its lower part must be within a jump, with air between.
func _rope_reach(r, c: Vector2i) -> bool:
	var tip := _rope_cell(r)
	if absi(tip.x - c.x) > 4 or tip.x == c.x and tip.y >= c.y:
		return false
	for y in range(maxi(int(r.position.y / T), c.y - 3), tip.y + 1):
		if y <= c.y + 1 and (_support(c + Vector2i.DOWN)) and _swing_clear(Vector2i(c.x, mini(y, c.y)), Vector2i(tip.x, y)):
			return true
	return false


## No rock in the box between a and b (hazards are fine: you fly over them).
func _swing_clear(a: Vector2i, b: Vector2i) -> bool:
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			if CaveTiles.is_solid(_l(Vector2i(x, y))):
				return false
	return true


## From a vine: every landing within its swing and a short flight, and the next vine over.
func _rope_moves(r, tip: Vector2i) -> Array:
	var out := []
	var wide := int(r.length / T * 0.75) + 3
	for dx in range(-wide, wide + 1):
		for y in range(tip.y - 2, tip.y + 9):
			var t := Vector2i(tip.x + dx, y)
			if absi(dx) >= 1 and _landable(t) and _swing_clear(Vector2i(tip.x, mini(tip.y, y)), Vector2i(t.x, mini(tip.y, y))) and _swing_clear(Vector2i(t.x, mini(tip.y, y)), t):
				out.append(["let_go", t])
	for q in _ropes():
		var qt := _rope_cell(q)
		if q != r and absi(qt.x - tip.x) <= wide + 1 and absi(qt.y - tip.y) <= 3 and _swing_clear(tip, qt):
			out.append(["let_go", qt])
	return out


## Jump at the vine; it grabs you when you touch it.
func _grab(t: Vector2i) -> void:
	h.jump_pressed = true
	h.jump_held = true
	for i in 90:
		var dx := _cx(t) - h.position.x
		h.ix = clampf(dx / 6.0, -1.0, 1.0)
		await _frames()
		if _done() or h.state == HeroSide.ROPE or (i > 4 and h.is_on_floor()):
			break


## Swing (push the way it moves) until letting go now lands you at t, then let go and steer there.
func _let_go(t: Vector2i) -> void:
	var tx := _cx(t)
	var aim_y := (t.y + 1) * T - HeroSide.SIZE.y / 2.0
	var next = _rope_at(t)
	if next != null:
		aim_y = (t.y + 0.5) * T
	for i in 900:
		if _done() or h.state != HeroSide.ROPE or not is_instance_valid(h.rope):
			return
		var r = h.rope
		var way := signf(tx - r.position.x)
		h.ix = signf(r.spin) if absf(r.spin) > 0.05 else way
		if absf(r.angle) > 1.15:
			h.ix = 0.0
		var v: Vector2 = Vector2(cos(r.angle), -sin(r.angle)) * r.spin * r.grip
		var up: float = absf(minf(v.y, 0.0)) + HeroSide.JUMP_SPEED * 0.5
		var apex: float = up * up / (2.0 * HeroSide.GRAVITY)
		var fall: float = aim_y - (h.position.y - apex)
		if fall > 4.0:
			var secs: float = up / HeroSide.GRAVITY + sqrt(2.0 * fall / (HeroSide.GRAVITY * HeroSide.FALL_GRAVITY))
			var far := (tx - h.position.x) * way
			if far < 0.85 * HeroSide.RUN_SPEED * secs and v.x * way > -20.0:
				break
		await _frames()
	h.jump_pressed = true
	h.jump_held = true
	for i in 150:
		await _frames()
		if _done() or (i > 3 and h.is_on_floor()):
			break
		if h.state == HeroSide.ROPE and i > 12:       # the next vine has you
			break
		var dx := tx - h.position.x
		h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0


# ------------------------------------------------------------------ climbing walls (%)

## Up the % wall beside c (on side d), then over its top, or a wall jump back to a ledge behind you.
func _scale_ends(c: Vector2i, d: int) -> Array:
	var out := []
	if _l(c + Vector2i(d, 0)) != "%" and _l(c + Vector2i(d, -1)) != "%":
		return out
	var y := c.y
	if _l(c + Vector2i(d, 0)) != "%":
		if not _free(c + Vector2i.UP):
			return out
		y -= 1
	while _free(Vector2i(c.x, y)) and _l(Vector2i(c.x + d, y)) == "%":
		for k in range(1, 5):                        # a wall jump: out 1-4, landing level or 1 down or up
			for j in range(-1, 2):
				var t := Vector2i(c.x - d * k, y + j)
				if y < c.y - 2 and _landable(t) and _swing_clear(Vector2i(c.x, mini(y, t.y) - 1), Vector2i(t.x, mini(y, t.y))):
					out.append(t)
		y -= 1
	var over := Vector2i(c.x + d, y)
	if y < c.y - 1 and _landable(over) and _free(Vector2i(c.x, y)):
		out.append(over)
	return out


func _scale(from: Vector2i, t: Vector2i) -> void:
	var d := 1 if t in _scale_ends(from, 1) else -1
	var over := (t.x - from.x) * d > 0
	var stop_y := ((t.y + 1) if over else t.y) * T + T / 2.0
	if _l(from + Vector2i(d, 0)) != "%":
		h.jump_pressed = true
		h.jump_held = true
	h.iy = -1.0
	for i in 600:                                    # hold on and climb
		h.ix = float(d)
		await _frames()
		if _done() or h.hurt_lock > 0:
			return
		if h.position.y < stop_y:
			break
	h.jump_held = false
	h.iy = 0.0
	for i in 12:                                     # stop climbing: you slide, and can wall jump
		await _frames()
		if _done():
			return
		if h.wall_dir != 0:
			break
	h.jump_pressed = true
	h.jump_held = true
	var tx := _cx(t)
	for i in 120:
		await _frames()
		if _done() or (i > 3 and h.is_on_floor()):
			break
		var bottom := h.position.y + HeroSide.SIZE.y / 2.0
		if not over or bottom < (t.y + 1) * T or h.velocity.y > 0.0:
			h.ix = clampf((tx - h.position.x) / 10.0, -1.0, 1.0)


func _walkable(a: Vector2i, b: Vector2i) -> bool:
	var x := a.x
	while x != b.x:
		x += signi(b.x - a.x)
		if not _landable(Vector2i(x, a.y)):
			return false
	return true


## Room for the arc: headroom over the start, a clear corridor along the higher end, and down into the target.
func _arc_clear(a: Vector2i, b: Vector2i, up: int) -> bool:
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
			if x == b.x and y < b.y and cave.ladder_top(Vector2i(x, y)):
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
	var start := here()
	var prev := {start: null}
	var q := [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c in goals:
			var path := []
			while prev[c] != null:
				path.push_front([prev[c][0], c])
				c = prev[c][1]
			return path
		for m in moves(c):
			if not prev.has(m[1]):
				prev[m[1]] = [m[0], c]
				q.append(m[1])
	return []


# ------------------------------------------------------------------ doing a move with the buttons

func _frames(n := 1) -> void:
	await _tc.physics_frames(n)


func _cx(c: Vector2i) -> float:
	return c.x * T + T / 2.0


func _done() -> bool:
	return _left or not is_instance_valid(cave) or not is_instance_valid(h) or cave.leaving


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


func do_move(kind: String, t: Vector2i) -> void:
	var from := here()
	var crosses := false
	for x in range(mini(from.x, t.x), maxi(from.x, t.x) + 1):
		for y in range(mini(from.y, t.y) - 1, maxi(from.y, t.y) + 2):
			if _l(Vector2i(x, y)) in "AJ":
				crosses = true
	if kind in ["jump", "launch", "climb", "sink", "grab"] and _l(from + Vector2i.DOWN) != "-":   # no time on a crumbly ledge
		await _center_on(from)
		if _done():
			return
	if crosses and kind != "let_go":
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
		"ride":
			await _ride(from, t)
		"grab":
			await _grab(t)
		"let_go":
			await _let_go(t)
		"scale":
			await _scale(from, t)
		"walk", "drop":
			for i in 90:
				_fight()
				var dx := tx - h.position.x
				h.ix = clampf(dx / 8.0, -1.0, 1.0)
				await _frames()
				if _done() or (absf(dx) < (15.0 if _flow else 5.0) and h.is_on_floor()):
					break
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
			for i in 150:
				await _frames()
				if _done():
					break
				var bottom := h.position.y + HeroSide.SIZE.y / 2.0
				if wide or bottom < floor_y - 4.0 or h.velocity.y > 0.0:
					var dx := tx - h.position.x
					h.ix = clampf(dx / 10.0, -1.0, 1.0) if absf(dx) > 3.0 else 0.0
				if i > 3 and h.is_on_floor():
					break
	if _done():
		return
	h.jump_held = false
	if not _flow:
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

## Two steps in a row the same way: run on.
static func flows(path: Array, at: Vector2i) -> bool:
	return path.size() > 1 and path[0][0] == "walk" and path[1][0] == "walk" \
			and path[1][1].x - path[0][1].x == path[0][1].x - at.x


func _goals_next_to(letters: String) -> Array:
	var out := []
	for r in cave.grid.size():
		for c in cave.grid[r].length():
			if cave.grid[r][c] in letters:
				for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					if standable(Vector2i(c, r) + d):
						out.append(Vector2i(c, r) + d)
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


## Run the cave. True once it has the diamond (if there is one) and left through E.
func run(tc, max_moves := 400) -> bool:
	_tc = tc
	await _frames(20)
	if _done():
		return _left and not _star_left
	var stuck := 0
	for n in max_moves:
		if _done():
			break
		_dig_ok = false
		var goals := _goals_next_to("*") if _has("*") else _goals_on("E")
		var path := route(goals)
		if path.is_empty() and _has("G"):
			path = route(_goals_next_to("L"))
			if not path.is_empty() and path.size() == 0:
				pass
		if path.is_empty():
			_dig_ok = true
			goals = _goals_next_to("*") if _has("*") else _goals_on("E")
			path = route(goals)
		if path.is_empty() and here() in goals:
			path = []
		if here() in goals:
			await _use("*" if _has("*") else "E")
			if _done():
				break
			if not _has("*"):
				log.append("took the diamond")
			stuck += 1
			if _has("*") and stuck > 4:
				return false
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
				stuck += 3                           # crumbled ledges come back: wait and look again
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
		_flow = flows(path, before)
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
	return _left and not _star_left
