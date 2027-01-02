class_name V3Holds
## A hung stone: a small piece of `#` apart from the cave's rock. Nothing floats, so each is seen to be held: a thin root
## clutches each of its ends and runs straight and taut up to rock, a higher stone or a root.
## Straight, thin and grey on purpose: what he can climb (`H`, `R`) is thick, warm and wanders.
## Worked out from the cave file, so a new cave's stones are held by themselves.

const T := 32.0
const MOST := 8                                  # squares: a bigger piece is the cave's own rock
const PALE := 3                                  # and so many of pale root: a knot he can stand on while it is dark
const ROCKY := "#^rdY*tBs"                        # what makes a piece part of the rock beside it
const FAR := 12                                  # squares a hold may be away
const HAIR := Color("b3aa98")                    # (the bark picture darkens it)


## Every hung stone: {"at": its first square, "n": how wide, "pale": of pale root, "holds": [left square, right square]}. Vector2i(-1, -1): no hold there.
static func find(rows: PackedStringArray) -> Array:
	var out := []
	var seen := {}
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] not in "#r" or seen.has(Vector2i(x, y)):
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
			if piece.size() > MOST or piece.any(func(c): return c.y != y or c.x == 0 or c.x == rows[y].length() - 1 or rows[c.y][c.x] != rows[y][x]):
				continue
			var pale := rows[y][x] == "r"
			if pale and piece.size() > PALE:
				continue
			out.append({"at": piece[0], "n": piece.size(), "pale": pale, "holds": [_hold(rows, piece[0], -1), _hold(rows, piece[0] + Vector2i(piece.size() - 1, 0), 1)]})
			for k in 2:
				if out[-1].holds[k].x < 0:                     # under a high roof
					out[-1].holds[k] = _hold(rows, piece[0] + Vector2i(k * (piece.size() - 1), 0), k * 2 - 1, 2 * FAR)
	return out


static func _at(rows: PackedStringArray, c: Vector2i) -> String:
	return rows[c.y][c.x] if c.y >= 0 and c.y < rows.size() and c.x >= 0 and c.x < rows[c.y].length() else " "


## The nearest rock or root up and to that side of a stone's end, with nothing in between.
static func _hold(rows: PackedStringArray, end: Vector2i, side: int, far := FAR) -> Vector2i:
	var from := end + Vector2i.UP
	var best := Vector2i(-1, -1)
	var least := 99
	for dy in range(1, far + 1):
		for dx in range(1, far + 1):
			var c := from + Vector2i(side * dx, -dy)
			if dx + dy < least and dy >= dx * 0.6 and _at(rows, c) in "#H" and _clear(rows, from, c):
				least = dx + dy
				best = c
	for dy in range(1, far + 1):                     # nothing to that side (a pale lid): straight up
		var c := from - Vector2i(0, dy)
		if best.x < 0 and _at(rows, c) in "#H" and _clear(rows, from, c):
			best = c
	return best


static func _clear(rows: PackedStringArray, a: Vector2i, b: Vector2i) -> bool:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 4
	for i in n:                                     # between the squares' corners: a way that only touches one is clear
		var c := Vector2i((Vector2(a) + Vector2(0.5, 0.5)).lerp(Vector2(b) + Vector2(0.5, 0.5), (i + 0.5) / n).floor())
		if c != a and c != b and _at(rows, c) in "#rdY*-_":
			return false
	return true


## A sagging shelf that no wall and no stump holds (V3Look): hung like a stone, by roots that give with it ("sags").
static func shelf(rows: PackedStringArray, at: Vector2i, n: int) -> Dictionary:
	var s := {"at": at, "n": n, "pale": false, "sags": true, "holds": [_hold(rows, at, -1), _hold(rows, at + Vector2i(n - 1, 0), 1)]}
	for k in 2:
		if s.holds[k].x < 0:                           # under a high roof
			s.holds[k] = _hold(rows, at + Vector2i(k * (n - 1), 0), k * 2 - 1, 2 * FAR)
	s.hairs = hairs(rows, s)
	return s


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
		while p.distance_to(from) < to.distance_to(from) and not (_at(rows, Vector2i((p / T).floor())) == "#" and p.y < s.at.y * T - 2.0 \
				and _at(rows, Vector2i(((p + way * 4.0) / T).floor())) == "#"):      # (the corner of a stone beside the way holds nothing)
			p += way * 2.0
		var deep := 12.0
		while deep > 2.0 and _at(rows, Vector2i(((p + way * deep) / T).floor())) != "#":      # by a corner: not out of the rock again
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
			var top := Vector2(h[0].x + side * 4.0, s.at.y * T + 5.0)
			for i in (0 if s.has("sags") else 4):                # (a shelf's roots go into it from below its caps)
				var far: float = s.n * T * [0.20, 0.36, 0.56, 0.74][i] * (0.85 + 0.25 * look.rnd(key, i + 20))
				var low: float = [30.0, 27.0, 22.0, 15.0][i] + 3.0 * look.rnd(key, i + 24)
				var pts := PackedVector2Array()
				for k in 11:
					var t := k / 10.0
					pts.append(top + Vector2(-side * far * t * t, low * sin(minf(1.0, t * 1.15) * PI / 2.0) + sin(t * 8.0 + i * 2.0) * 1.3 * t))
				look.strip(ci, pts, 5.0 - 0.5 * i, 1.4, HAIR.darkened(0.08 * i), "bark", i * 23.0)
			if h[2]:
				continue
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
