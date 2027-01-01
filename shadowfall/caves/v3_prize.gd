class_name V3Prize
extends Node
## What a cave is for (`*`: a lode, or a Light Stone). One rule: only the prize gives cold white light that moves and has
## a voice; all else he can take is warm, still and silent. It hangs on `*` alone, in water or in air. Its light is for
## the eye: it opens no root and wakes no bat (CaveV3.lights() does not know it).

const T := 32.0
const COLD := Color("dfe8ec")
const BREATH := 240                              # frames of one slow breath: 85..100 %
const RISE := 0.5 * T                            # a mote's px a second
const MOTE := 180                                # frames it lives
const SWEEP := 46                                # frames of a ray
const HEARD := 13.0                              # tiles: heard at 12, silent from 13
const STOP := 8                                  # the taking: he stops...
const DRAW := 20                                 # ...the light goes into him...
const RUN := 40                                  # ...and a ring of it runs out
const SETTLE := 50                               # the room goes dark again
const BRIGHT := 300                              # his lantern burns brighter so long
const CARD := 1.3                                # s from the taking to the Stone's card
const NOTES := [1.0, 9.0 / 8.0, 6.0 / 5.0, 4.0 / 3.0, 3.0 / 2.0, 8.0 / 5.0, 9.0 / 5.0]      # one scale: a note for each Stone
const LODE_NOTE := 0.75

var cave
var look: V3Look
var stone := false                               # a Light Stone, not gold
var pools := {}                                  # `*` square -> its light
var sockets: Array[Vector2i] = []                # where one sat
var clock := 0
var took := -1                                   # frames since he took it
var from := Vector2.ZERO
var ring_pool: LightPool
var _discs := {}                                 # `*` square -> surface squares, for this much water
var _discs_of := -1


func _init(c, l: V3Look) -> void:
	cave = c
	look = l
	name = "prize"
	stone = c.stone_id() != ""


func radius() -> float:
	return (5.0 if stone else 3.5) * T


func reach() -> float:
	return (12.0 if stone else 8.0) * T


func tall() -> float:
	return (8.0 if stone else 6.0) * T


func breath() -> float:
	return 0.925 + 0.075 * sin(clock * TAU / BREATH)


static func middle(cell: Vector2i) -> Vector2:
	return Vector2(cell) * T + Vector2(T / 2.0, T - 14.0)


## Its note, from a Stone's place among the seven.
static func pitch(c) -> float:
	return NOTES[Game.STONES.find(c.stone_id())] if c.stone_id() != "" else LODE_NOTE


## How loud the note is where he stands.
func loud() -> float:
	var best := INF
	for cell in pools:
		best = minf(best, cave.hero.position.distance_to(middle(cell)) / T)
	return 0.15 * clampf(HEARD - best, 0.0, 1.0) + 0.85 * pow(clampf(1.0 - best / HEARD, 0.0, 1.0), 1.5)


func on_screen() -> bool:
	return pools.keys().any(func(c): return look.view.has_point(middle(c)))


## How far the ring has run, px; 0 before it starts.
func ring() -> float:
	return reach() * clampf((took - STOP - DRAW) / float(RUN), 0.0, 1.0) if took >= 0 else 0.0


## His lantern is this many times as wide for a while.
func lantern_gain() -> float:
	return 1.0 + 0.3 * smoothstep(0.0, 20.0, took - STOP) * (1.0 - smoothstep(BRIGHT - 60.0, BRIGHT, took)) if took >= 0 else 1.0


## Once a physics frame.
func step() -> void:
	clock += 1
	var now := {}
	for r in look.runs("*"):
		for i in r[1]:
			now[r[0] + Vector2i(i, 0)] = true
	for cell in pools.keys():
		if not now.has(cell):
			pools[cell].queue_free()
			pools.erase(cell)
	for cell in now:
		if not pools.has(cell):
			pools[cell] = cave.light.add_crystal(cave, middle(cell), radius())
			pools[cell].cold = true
		pools[cell].radius = radius() * breath()
	cave.hud.breathing = stone and on_screen()
	if took >= 0:
		took += 1
		if took == STOP + DRAW:
			ring_pool = cave.light.add_crystal(cave, from, 1.0)
			ring_pool.cold = true
		if ring_pool:
			ring_pool.radius = maxf(1.0, ring() * (1.0 - smoothstep(0.0, SETTLE, took - STOP - DRAW - RUN)))
			if took > STOP + DRAW + RUN + SETTLE:
				ring_pool.queue_free()
				ring_pool = null
		if took > BRIGHT:
			took = -1


func taken(cell: Vector2i) -> void:
	took = 0
	from = middle(cell)
	sockets.append(cell)
	cave.juice.hit_stop(STOP)
	CaveSound.play("prize_take", 0.8)
	cave.hud.fly(cave.map.get_global_transform_with_canvas() * from, stone)


# ---------------------------------------------------------------- drawing

## The thing itself, among the other things: what sits in the rock, or the dull hollow it left.
func draw_body(ci: CanvasItem) -> void:
	for cell in pools:
		if look.seen(middle(cell)):
			_ore(ci, look._floor(cell), cell)
	for cell in sockets:
		var at := look._floor(cell)
		if look.seen(at) and not look.stamp(ci, "socket", at + Vector2(0, 5), cell, {"flip": false}):
			look._blob(ci, at + Vector2(0, -2), Vector2(17, 6), look.ramp[2])
			look._blob(ci, at + Vector2(1, -4), Vector2(11, 4), look.ramp[0])


func _ore(ci: CanvasItem, at: Vector2, cell: Vector2i) -> void:
	if stone:                                       # a Light Stone, in a knot of bramble
		if not look.stamp(ci, "stone", at + Vector2(0, 5), cell, {"flip": false}):
			look._blob(ci, at + Vector2(0, -3), Vector2(17, 7), look.ramp[1])
			ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -8), at + Vector2(-5, -20), at + Vector2(4, -23), at + Vector2(10, -13), at + Vector2(5, -5), at + Vector2(-5, -5)]), COLD)
			ci.draw_line(at + Vector2(-5, -20), at + Vector2(1, -9), Color("a9bccb"), 1.5)
	elif not look.stamp(ci, "lode", at + Vector2(0, 6), cell, {"flip": false}):
		for i in 5:
			var a := -PI / 2.0 + (i - 2) * 0.42
			var tip := at + Vector2(0, 2) + Vector2(cos(a), sin(a)) * (34.0 - absf(i - 2) * 6.0)
			var side := Vector2(-sin(a), cos(a)) * 5.0
			ci.draw_colored_polygon(PackedVector2Array([at + side, tip, at - side]), look.BONE.lerp(look.DAY, i / 5.0))


## Its light, over the dark: seen from anywhere on the screen.
func draw_light(ci: CanvasItem) -> void:
	for cell in pools:
		if look.seen(middle(cell), 14.0 * T):
			_shine(ci, cell)
	if took >= STOP and took < STOP + DRAW:          # it runs into him
		var k := (took - STOP) / float(DRAW)
		for i in 9:
			var u := clampf(k * 1.5 - i * 0.055, 0.0, 1.0)
			var p: Vector2 = from.lerp(cave.hero.position, u * u) + Vector2.from_angle(i * 2.4) * 15.0 * (1.0 - u)
			ci.draw_circle(p, 2.2 - 0.1 * i, Color(COLD, 0.75 * (1.0 - u * 0.5)))
	elif ring() > 0.0 and ring() < reach():
		var k := ring() / reach()
		for w in [[9.0, 0.07], [4.0, 0.12], [1.5, 0.3]]:
			ci.draw_arc(from, ring(), 0.0, TAU, 72, Color(COLD, w[1] * (1.0 - k)), w[0])


func _shine(ci: CanvasItem, cell: Vector2i) -> void:
	var at := middle(cell)
	var b := breath()
	var wet: bool = cave.water.has(cell)
	for g in [[radius(), 0.16], [1.1 * T, 0.30]]:
		ci.draw_texture_rect(V3Light._blaze(), Rect2(at - Vector2.ONE * g[0], Vector2.ONE * g[0] * 2.0), false, Color(COLD, g[1] * b))
	for w in [1.0, 0.55]:                           # the shaft over it: soft at both sides, gone at its top
		var lean := sin(clock * 0.006) * 5.0
		var top := at + Vector2(lean, -tall())
		var mid := at.lerp(top, 0.6)
		for side in [-1.0, 1.0]:
			ci.draw_polygon(PackedVector2Array([at, at + Vector2(side * 9.0 * w, 0), mid + Vector2(side * 16.0 * w, 0), mid]),
				PackedColorArray([Color(COLD, 0.12 * b), Color(COLD, 0), Color(COLD, 0), Color(COLD, 0.10 * b)]))
			ci.draw_polygon(PackedVector2Array([mid, mid + Vector2(side * 16.0 * w, 0), top + Vector2(side * 20.0 * w, 0), top]),
				PackedColorArray([Color(COLD, 0.10 * b), Color(COLD, 0), Color(COLD, 0), Color(COLD, 0)]))
	var every := 96 if stone else 132
	var t := clock % every
	if t < SWEEP:                                   # one slanted ray: it turns a little and fades
		var k := t / float(SWEEP)
		var a := -1.15 + 0.52 * k + 0.9 * V3Look.rnd(cell, clock / every)
		var d := Vector2.from_angle(a)
		var n := Vector2(-d.y, d.x) * 1.7
		var c := Color(COLD, 0.75 * sin(k * PI))
		ci.draw_polygon(PackedVector2Array([at - d * 7.0, at + n, at + d * 27.0, at - n]), PackedColorArray([Color(c, 0), c, Color(c, 0), c]))
	var air: float = cave.surface(at) if wet else -INF
	var many := 5 if stone else 3
	for i in many:
		var age := (clock + i * MOTE / many) % MOTE
		var born := (clock + i * MOTE / many) / MOTE
		var k := age / float(MOTE)
		var p := at + Vector2((V3Look.rnd(cell, born * 7 + i) - 0.5) * 30.0 + sin(age * 0.05 + i) * 3.0, -8.0 - RISE * age / 60.0)
		if p.y > air + 2.0:
			var c := Color(COLD, 0.7 * sin(k * PI))
			if wet:
				ci.draw_arc(p, 2.4, 0.0, TAU, 10, c, 1.0)      # a bead
			else:
				ci.draw_circle(p, 1.4, c)
	if wet:
		for d in discs(cell):
			_disc(ci, d, b)
		_on_the_rock(ci, at)
	else:
		for i in 12:                                # pale dust in the shaft, sinking
			var k := fposmod(V3Look.rnd(cell, i) + clock * 0.0011, 1.0)
			ci.draw_rect(Rect2(at + Vector2((V3Look.rnd(cell, i + 20) - 0.5) * lerpf(36.0, 14.0, k), -tall() * 0.8 * (1.0 - k)), Vector2(1.5, 1.5)), Color(COLD, 0.28 * sin(k * PI)))


## Where its light comes up out of the water: straight over it, or, under a roof, the nearest open water on each side.
func discs(cell: Vector2i) -> Array:
	if _discs_of == cave.water.size() and _discs.has(cell):
		return _discs[cell]
	_discs_of = cave.water.size()
	var best := {}                                   # side -> surface square, the first the water leads to
	var todo: Array[Vector2i] = [cell]
	var seen := {cell: true}
	while not todo.is_empty() and not best.has(0):
		var c: Vector2i = todo.pop_front()
		if cave.water.has(c) and not cave.water.has(c + Vector2i.UP) and not cave.solid(cave.letter(c + Vector2i.UP)):
			if not best.has(signi(c.x - cell.x)):
				best[signi(c.x - cell.x)] = c
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if cave.water.has(n) and not seen.has(n) and Vector2(n - cell).length() <= 13.0:
				seen[n] = true
				todo.append(n)
	_discs[cell] = [best[0]] if best.has(0) else best.values()
	return _discs[cell]


func _disc(ci: CanvasItem, at: Vector2i, b: float) -> void:
	var p := Vector2(at) * T + Vector2(T / 2.0, 0)
	ci.draw_texture_rect(V3Light._blaze(), Rect2(p + Vector2(-46, -5), Vector2(92, 15)), false, Color(COLD, 0.55 * b))
	for i in 3:
		var w := 15.0 + 9.0 * i + 3.0 * sin(clock * 0.03 + i * 2.0)
		ci.draw_line(p + Vector2(-w, 1.0 + i * 2.0), p + Vector2(w, 1.0 + i * 2.0), Color(COLD, 0.2 - 0.05 * i), 1.0)


## Slow bands of light on the rock round it.
func _on_the_rock(ci: CanvasItem, at: Vector2) -> void:
	var c := Vector2i(at / T)
	for y in range(-4, 5):
		for x in range(-4, 5):
			var cell := c + Vector2i(x, y)
			var far := Vector2(x, y).length()
			if far > 4.0 or not cave.solid(cave.letter(cell)) or cave.letter(cell) == "*" or not cave.water.has(cell - Vector2i(0, signi(y))):
				continue
			var p := Vector2(cell) * T + Vector2(0, 5.0 if y > 0 else T - 5.0)
			var s := sin(clock * 0.021 + x * 1.7 + y)
			var a := (0.22 if stone else 0.16) * (1.0 - far / 4.5) * (0.5 + 0.5 * s)
			ci.draw_polyline(PackedVector2Array([p + Vector2(0, s * 2.0), p + Vector2(11, 3.0 - s * 2.0), p + Vector2(21, -s), p + Vector2(32, 2.0 + s)]), Color(COLD, a), 1.5)
