class_name V3Holds
## A hung stone: a small piece of `#` apart from the cave's rock. Nothing floats, so each is seen to be held: a thin root
## clutches each of its ends and runs straight and taut up to rock, a higher stone or a root.
## Straight, thin and grey on purpose: what he can climb (`H`, `R`) is thick, warm and wanders.
## Worked out from the cave file, so a new cave's stones are held by themselves.

const T := 32.0
const MOST := 8                                  # squares: a bigger piece is the cave's own rock
const ROCKY := "#^rdY*tBs"                        # what makes a piece part of the rock beside it
const FAR := 12                                  # squares a hold may be away
const HAIR := Color("b3aa98")                    # (the bark picture darkens it)


## Every hung stone: {"at": its first square, "n": how wide, "holds": [left square, right square]}. Vector2i(-1, -1): no hold there.
static func find(rows: PackedStringArray) -> Array:
	var out := []
	var seen := {}
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != "#" or seen.has(Vector2i(x, y)):
				continue
			var piece: Array[Vector2i] = [Vector2i(x, y)]
			seen[piece[0]] = true
			var i := 0
			while i < piece.size():
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var c: Vector2i = piece[i] + d
					if not seen.has(c) and _at(rows, c) in ROCKY:
						seen[c] = true
						piece.append(c)
				i += 1
			if piece.size() > MOST or piece.any(func(c): return c.y != y or c.x == 0 or c.x == rows[y].length() - 1 or rows[c.y][c.x] != "#"):
				continue
			out.append({"at": piece[0], "n": piece.size(), "holds": [_hold(rows, piece[0], -1), _hold(rows, piece[0] + Vector2i(piece.size() - 1, 0), 1)]})
	return out


## What holds each shelf fungus (`-`). A stump from the floor (`stakes`: where scene.json has one), a root out of a wall
## close by ("arm": [where, side]), or, with neither, roots down from both sides like a hung stone's ("holds").
static func shelves(rows: PackedStringArray, stakes: Array) -> Array:
	var stones := find(rows)
	var out := []
	for y in rows.size():
		var x := 0
		while x < rows[y].length():
			var n := 0
			while _at(rows, Vector2i(x + n, y)) == "-":
				n += 1
			if n > 0:
				var s := {"at": Vector2i(x, y), "n": n, "shelf": true}
				var mid := Vector2(x + n / 2.0, y)
				if stakes.any(func(p): return absf(p.x - mid.x) < 2.3 and p.y > y and p.y < y + 8.0):
					s.stake = true
				else:
					s.arm = _arm(rows, s, stones)
					if s.arm.is_empty() or _floor_near(rows, mid):
						s.holds = [_hold(rows, s.at, -1), _hold(rows, s.at + Vector2i(n - 1, 0), 1)]
						if Vector2i(-1, -1) in s.holds and not s.arm.is_empty():
							s.erase("holds")
						else:
							s.arm = []
				out.append(s)
			x += n + 1
	return out


static func _floor_near(rows: PackedStringArray, mid: Vector2) -> bool:
	for dy in range(1, 7):
		if [-0.375, 0.0, 0.375].all(func(dx): return _at(rows, Vector2i(int(mid.x + dx), int(mid.y) + dy)) == "#"):
			return true
	return false


## The nearest wall within 4 squares of a shelf's middle: [where its root comes out, -1 or 1]. Empty: none.
static func _arm(rows: PackedStringArray, s: Dictionary, stones: Array) -> Array:
	var mid: float = (s.at.x + s.n / 2.0) * T
	var best := []
	for way in [-1, 1]:
		for dx in range(1, 5):
			for dy in [1, 2, 0]:
				var c := Vector2i(int(mid / T) + way * dx, s.at.y + dy)
				if _at(rows, c) in CaveTiles.V3_SOLID and not stones.any(func(q): return c.y == q.at.y and c.x >= q.at.x and c.x < q.at.x + q.n):
					var at := Vector2((c.x + (1 if way < 0 else 0)) * T, c.y * T + 14.0)
					if best.is_empty() or absf(at.x - mid) < absf(best[0].x - mid):
						best = [at, float(way)]
					break
	return best


static func _at(rows: PackedStringArray, c: Vector2i) -> String:
	return rows[c.y][c.x] if c.y >= 0 and c.y < rows.size() and c.x >= 0 and c.x < rows[c.y].length() else " "


## The nearest rock or root up and to that side of a stone's end, with nothing in between.
static func _hold(rows: PackedStringArray, end: Vector2i, side: int) -> Vector2i:
	var from := end + Vector2i.UP
	var best := Vector2i(-1, -1)
	var least := 99
	for dy in range(1, FAR + 1):
		for dx in range(1, FAR + 1):
			var c := from + Vector2i(side * dx, -dy)
			if dx + dy < least and dy >= dx * 0.6 and _at(rows, c) in "#H" and _clear(rows, from, c):
				least = dx + dy
				best = c
	return best


static func _clear(rows: PackedStringArray, a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 4
	for i in n:                                     # between the squares' corners: a way that only touches one is clear
		var c := Vector2i((Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), (i + 0.5) / n).floor())
		if c != a and c != b and _at(rows, c) in "#rdY*-_":
			return false
	return true


## What holds one stone: [from, to, on a root], a root from each end. `from` is inside the stone, `to` a hand deep in what holds it.
static func hairs(rows: PackedStringArray, s: Dictionary) -> Array:
	var out := []
	for k in 2:
		var hold: Vector2i = s.holds[k]
		if hold.x < 0:
			continue
		var side := -1.0 if k == 0 else 1.0
		var from := Vector2((s.at.x + (0 if k == 0 else s.n)) * T - side * 7.0, s.at.y * T + 12.0)
		if _at(rows, hold) == "H":                       # lying roots: their thick one is the topmost
			while _at(rows, hold + Vector2i.UP) == "H":      # not the loose end of a strand: what the strand hangs from
				hold += Vector2i.UP
			out.append([from, Vector2((hold.x + 0.5) * T, hold.y * T + 8.0), true])
			continue
		var to := (Vector2(hold) + Vector2(0.5, 0.5)) * T
		var way := (to - from).normalized()
		var p := from + way * 24.0
		while p.distance_to(from) < to.distance_to(from) and not (_at(rows, Vector2i((p / T).floor())) == "#" and p.y < s.at.y * T - 2.0):
			p += way * 2.0
		var deep := 12.0                                # into the rock, not out at its other side
		while deep > 0.0 and _at(rows, Vector2i(((p + way * deep) / T).floor())) != "#":
			deep -= 2.0
		out.append([from, p + way * deep, false])
	return out


## Under the rock's edge, so both ends go into it. A taut root, and two finer ones that leave it on the way down and
## come to the stone beside it, as a tree's own roots fork.
static func draw_hairs(ci: CanvasItem, all: Array, look: V3Look) -> void:
	for s: Dictionary in all:
		for h: Array in s.hairs:
			var key := Vector2i(h[1])
			var side := signf(h[0].x - (s.at.x + s.n / 2.0) * T)
			for i in [2, 1, 0]:
				var fork: float = 1.0 if i == 0 else 0.35 + 0.18 * i + 0.16 * look.rnd(key, i)      # where it leaves the main one, from the stone up
				var to: Vector2 = h[0].lerp(h[1], fork)
				var from: Vector2 = h[0] - Vector2(side * [0.0, 11.0, -3.0][i], [0.0, 0.0, -9.0][i])
				var n := maxi(4, int(from.distance_to(to) / 11.0))
				var across := (to - from).orthogonal().normalized()
				var pts := PackedVector2Array()
				for k in n + 1:
					var t := float(k) / n
					pts.append(from.lerp(to, t) + across * (look.rnd(key, k + i * 31) - 0.5) * (3.6 if k > 0 and k < n else 0.0))
				look.strip(ci, pts, [4.4, 3.0, 2.6][i], [5.4, 2.2, 1.8][i], HAIR.darkened(0.12 * i), "bark", look.rnd(key, i) * 90.0)


## Over the rock: the root's fingers clutch the stone from both ends and close under it (its top stays bare, that is where
## he stands), and above, where it comes out of the rock, it has run over the rock's face.
static func draw_grip(ci: CanvasItem, all: Array, look: V3Look) -> void:
	for s: Dictionary in all:
		for h: Array in s.hairs:
			var key := Vector2i(h[1])
			var side := signf(h[0].x - (s.at.x + s.n / 2.0) * T)
			if s.has("shelf"):
				_grip_rock(ci, h, look)
				continue
			var top := Vector2(h[0].x + side * 4.0, s.at.y * T + 5.0)
			for i in 4:
				var far: float = s.n * T * [0.20, 0.36, 0.56, 0.74][i] * (0.85 + 0.25 * look.rnd(key, i + 20))
				var low: float = [30.0, 27.0, 22.0, 15.0][i] + 3.0 * look.rnd(key, i + 24)
				var pts := PackedVector2Array()
				for k in 11:
					var t := k / 10.0
					pts.append(top + Vector2(-side * far * t * t, low * sin(minf(1.0, t * 1.15) * PI / 2.0) + sin(t * 8.0 + i * 2.0) * 1.3 * t))
				look.strip(ci, pts, 5.0 - 0.5 * i, 1.4, HAIR.darkened(0.08 * i), "bark", i * 23.0)
			_grip_rock(ci, h, look)


static func _grip_rock(ci: CanvasItem, h: Array, look: V3Look) -> void:
	if h[2]:
		return
	var key := Vector2i(h[1])
	var way: Vector2 = (h[1] - h[0]).normalized()
	var face: Vector2 = h[1] - way * 15.0
	for i in 4:
		var turn := way.rotated((i - 1.5) * 0.62 + 0.3 * (look.rnd(key, i) - 0.5))
		var long := 18.0 + 20.0 * look.rnd(key, i + 4)
		var bend := 0.5 * (look.rnd(key, i + 14) - 0.5)
		var pts := PackedVector2Array()
		for k in 7:
			var t := k / 6.0
			pts.append(face + turn.rotated(bend * t) * long * t + turn.orthogonal() * sin(t * 7.0 + i) * 1.2)
		look.strip(ci, pts, 4.6 - 0.5 * i, 1.2, HAIR.darkened(0.08 * i), "bark", i * 17.0)


## Under a shelf fungus: its two roots meet and knot there. The fungus grows on them, sinks and tips; they stay.
static func draw_sling(ci: CanvasItem, all: Array, look: V3Look) -> void:
	draw_hairs(ci, all, look)
	for s: Dictionary in all:
		if s.hairs.size() < 2:
			continue
		for i in 4:
			var a: Vector2 = s.hairs[0][0] + Vector2([0.0, 5.0, -2.0, 9.0][i], -2.0)
			var b: Vector2 = s.hairs[1][0] + Vector2([0.0, -4.0, 3.0, -10.0][i], -2.0)
			var pts := PackedVector2Array()
			for k in 13:
				var t := k / 12.0
				pts.append(a.lerp(b, t) + Vector2(0, [15.0, 20.0, 9.0, 24.0][i] * sin(t * PI) + sin(t * 11.0 + i * 2.0) * 1.3))
			look.strip(ci, pts, [6.0, 4.0, 4.0, 2.4][i], [5.0, 3.4, 3.0, 2.0][i], HAIR.darkened(0.1 * i), "bark", i * 19.0)
