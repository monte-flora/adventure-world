class_name V3MineLook
extends RefCounted
## What Hollowcrown's workings draw that no other land has: the ladderway and ropes for `H` (header `ladder: timber`),
## the kibbles with their ropes and sheaves, and the great wheel (header `wheel: col, row, radius`). All static: v3_look.gd calls.

const T := 32.0
const RUST := Color("a45a2c")
const HEMP := Color("8a7a5c")


## `H`: two wide and more, old shaft timbers with rungs; one wide, a rope.
static func ladders(look: V3Look, ci: CanvasItem) -> void:
	var done := {}
	for r in look.runs("H"):
		var cell: Vector2i = r[0]
		if done.has(cell):
			continue
		var n := 0
		while look.cave.letter(cell + Vector2i(0, n)) == "H":
			for x in r[1]:
				done[cell + Vector2i(x, n)] = true
			n += 1
		if r[1] == 1:
			_rope(look, ci, Vector2(cell.x * T + T / 2.0, cell.y * T - 4.0), n * T + (0.0 if look.cave.solid(look.cave.letter(cell + Vector2i(0, n))) else -6.0))
			continue
		var y0 := cell.y * T - 6.0
		var y1 := (cell.y + n) * T
		var w: float = r[1] * T
		var y := y0 + 12.0
		var i := 0
		while y < y1 - 4.0:                          # rungs: some gone, some broken off
			var k := V3Look.rnd(cell, i)
			var a := Vector2(cell.x * T + 13.0, y + 3.0 * V3Look.rnd(cell, i + 40) - 1.5)
			var b := Vector2(cell.x * T + w - 13.0, y + 3.0 * V3Look.rnd(cell, i + 80) - 1.5)
			if k > 0.86:
				b = a.lerp(b, 0.4) + Vector2(0, 5)
			if k > 0.12:
				ci.draw_line(a + Vector2(0, 2), b + Vector2(0, 2), look.ramp[0], 5.0)
				ci.draw_line(a, b, Color("5b5042"), 4.0)
				ci.draw_line(a - Vector2(0, 1.5), b - Vector2(0, 1.5), Color("837661"), 1.0)
			y += 17.0
			i += 1
		for s in 2:
			var x := cell.x * T + (11.0 if s == 0 else w - 11.0)
			var pts := PackedVector2Array()
			var steps := maxi(2, int((y1 - y0) / 24.0))
			for j in steps + 1:
				pts.append(Vector2(x + 2.0 * sin(j * 0.7 + s * 2.0), lerpf(y0, y1, float(j) / steps)))
			look.strip(ci, pts, 12.0, 12.0, Color(0.9, 0.86, 0.8), "timber", s * 70.0)
			for j in range(1, steps, 3):                # iron staples hold it to the rock behind
				ci.draw_rect(Rect2(pts[j] + Vector2(-9, -2), Vector2(18, 4)), look.ramp[0])
				ci.draw_rect(Rect2(pts[j] + Vector2(-8, -2), Vector2(16, 2)), RUST.darkened(0.25))


static func _rope(look: V3Look, ci: CanvasItem, at: Vector2, long: float) -> void:
	var n := int(long / 6.0)
	ci.draw_line(at, at + Vector2(0, long), look.ramp[0], 7.0)
	ci.draw_line(at, at + Vector2(0, long), HEMP, 5.0)
	for i in n:                                     # its lay
		ci.draw_line(at + Vector2(-2.5, i * 6.0 + 4.0), at + Vector2(2.5, i * 6.0), HEMP.darkened(0.4), 1.0)
	for i in range(1, int(long / 48.0) + 1):
		var p := at + Vector2(0, i * 48.0 - 12.0)
		ci.draw_rect(Rect2(p - Vector2(5, 4), Vector2(10, 8)), look.ramp[0])
		ci.draw_rect(Rect2(p - Vector2(4, 3), Vector2(8, 6)), HEMP.lightened(0.1))


static func kibbles(look: V3Look) -> void:
	for k in look.cave.kibbles:
		var roof: float = (k.top + 1) * T
		for side in [[k.near, "kibble_iron", 2.0], [k.far, "kibble", 0.0]]:
			var at: Vector2 = side[0].position + Vector2(T, 0)
			if not look.view.grow(80.0).intersects(Rect2(at.x - 40.0, roof, 80.0, at.y - roof + 40.0)):
				continue
			at.y += k.settle * (1.0 if side[0].holds(look.cave.hero) else 0.0)
			var sway := sin(look.clock * 0.03 + at.x) * 1.5
			for w in [[4.0, look.ramp[0]], [2.0, HEMP.darkened(0.15)]]:
				look.over.draw_polyline(PackedVector2Array([Vector2(at.x, roof), Vector2(at.x + sway, (roof + at.y) / 2.0), Vector2(at.x, at.y - 22.0)]), w[1], w[0])
			look.over.draw_circle(Vector2(at.x, roof + 7.0), 10.0, look.ramp[0])
			look.over.draw_circle(Vector2(at.x, roof + 7.0), 8.0, RUST.darkened(0.35))
			look.over.draw_circle(Vector2(at.x, roof + 7.0), 3.0, look.ramp[1])
			look.over.draw_rect(Rect2(at.x - 3.0, roof - 6.0, 6.0, 12.0), look.ramp[1])
			if not look.stamp(look.over, side[1], at + Vector2(0, 28), Vector2i(k.near_x, k.row), {"flip": false}):
				look.over.draw_rect(Rect2(at.x - 31.0, at.y, 62.0, 26.0), look.ramp[0])
				look.over.draw_rect(Rect2(at.x - 29.0, at.y + 2.0, 58.0, 22.0), look.ramp[2 + int(side[2] / 2.0)])
				look.over.draw_rect(Rect2(at.x - 30.0, at.y + 6.0, 60.0, 3.0), RUST)


## The great wheel on its frame under the roof. It turns with the longest pair of kibbles, and stops with them.
static func wheel(look: V3Look) -> void:
	var where: PackedStringArray = look.cave.level.setting("wheel").split(",", false)
	if where.size() < 3:
		return
	var hub := Vector2(float(where[0]), float(where[1])) * T
	var big := float(where[2]) * T
	if not look.seen(hub, 260.0):
		return
	var turned := 0.0
	var most := 0
	for k in look.cave.kibbles:
		if k.travel > most:
			most = k.travel
			turned = k.moved / big
	var roof := 0.0
	for y in range(int(hub.y / T), -1, -1):
		if look.cave.solid(look.cave.level.at(int(hub.x / T), y)):
			roof = (y + 1) * T
			break
	for s in [-1.0, 1.0]:                          # two raked timbers carry the hub
		look.strip(look.behind, PackedVector2Array([Vector2(hub.x + s * big, roof - 10.0), hub + Vector2(s * 4.0, 6.0)]), big * 0.16, big * 0.14, Color(0.7, 0.66, 0.6), "timber", 20.0)
	var p := look.pics("wheel")
	look.behind.draw_set_transform(hub, 0.2 + turned)
	if p.is_empty():
		look.behind.draw_arc(Vector2.ZERO, big * 0.93, 0.0, TAU, 48, look.ramp[2], big * 0.12)
		for i in 7:
			look.behind.draw_line(Vector2.ZERO, Vector2.from_angle(TAU * i / 7.0) * big * 0.9, look.ramp[2], big * 0.06)
	else:
		look.behind.draw_texture_rect(p[0], Rect2(-big, -big, big * 2.0, big * 2.0), false)
	look.behind.draw_set_transform(Vector2.ZERO)
	look.behind.draw_circle(hub, big * 0.08, look.ramp[0])
	look.behind.draw_circle(hub, big * 0.055, RUST.darkened(0.3))
