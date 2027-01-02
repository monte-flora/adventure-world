class_name V3Webs
extends RefCounted
## The Weepingwold's things in a `format: 3` cave: a web line (Y; y while playing, as a Y with no L right under it is a
## knot of dead root) with a load hung on it (the L), which one
## stroke of the sword cuts so that it falls and stays as a bridge; a veil of old web (F) that parts when you walk into
## it; and three lines of a level's header:
##   falls: 21,57 22,60      these squares and those between turn to rock when a dam breaks, once he is out of them
##   at 8,27: words          said once a visit when the Hero comes within 2 squares
##   power: 7,8              the new power's button is said here (V3Hints "dash")
## They count and move; the `draw` functions are called by v3_look.gd.

const T := 32.0
const THREAD := Color("c9c4b0")
const WEB := Color("8d8b80")
const SNAP := 12                                 # frames the thread snaps before the load goes
const HUM := 4.0                                 # tiles: the thread shivers when he is this close
const CRUSH := 3                                 # what a load does to a foe under it
const PART := 12                                 # frames for a veil to part...
const CLOSE := 90                                # ...and this long after he has gone it closes
const THIN := 0.2                                # a parted veil
const THICK := 0.92
const LIT := 0.6                                 # and with a raised lantern near it

var cave                                         # CaveV3
var lines: Array = []                            # {cells, load, cut: frames since the stroke}
var veils: Array = []                            # {cells, box, alpha, hold, torn}
var said := {}                                   # the `at` lines already said
var tells: Array = []                            # [cell, words]
var coming := Rect2i()                           # `falls:`: the squares about to be rock (none: no size)


func _init(c) -> void:
	cave = c
	for cell: Vector2i in cave.level.find("y"):
		if cave.level.at(cell.x, cell.y - 1) != "y":
			var cells: Array[Vector2i] = []
			while cave.level.at(cell.x, cell.y + cells.size()) == "y":
				cells.append(cell + Vector2i(0, cells.size()))
			var under: Vector2i = cells[-1] + Vector2i.DOWN
			for l in cave.logs:
				if l is Load and l.home.y == under.y and under.x >= l.home.x and under.x < l.home.x + int(l.width / T):
					lines.append({"cells": cells, "load": l, "cut": 0})
	var seen := {}
	for cell: Vector2i in cave.level.find("F"):
		if seen.has(cell):
			continue
		var cells: Array[Vector2i] = cave._patch(cell, "F", seen)
		var box: Rect2 = cave.cell_rect(cells[0])
		for x in cells:
			box = box.merge(cave.cell_rect(x))
		veils.append({"cells": cells, "box": box, "alpha": THICK, "hold": 0, "torn": false})
	for key: String in cave.level.settings:
		if key.begins_with("at "):
			tells.append([_cell(key.substr(3)), cave.level.setting(key)])


## The Y columns that end on a run of L are web lines: y from here on.
static func sort_out(lf: LevelFile) -> void:
	for cell: Vector2i in lf.find("Y"):
		if lf.at(cell.x, cell.y + 1) == "L":
			var y := cell.y
			while lf.at(cell.x, y) == "Y":
				lf.rows[y] = lf.rows[y].substr(0, cell.x) + "y" + lf.rows[y].substr(cell.x + 1)
				y -= 1


static func _cell(words: String) -> Vector2i:
	var p := words.strip_edges().split(",")
	return Vector2i(int(p[0]), int(p[1])) if p.size() == 2 else Vector2i(-99, -99)


## Is the run of L that starts here hung on a line?
static func hangs(lf: LevelFile, c: int, r: int, long: int) -> bool:
	return range(long).any(func(i): return lf.at(c + i, r - 1) == "y")


# ---------------------------------------------------------------- a hung load

## The frame at the end of a line: hung it is a ledge to stand on; cut, it falls until rock or water holds it, and is a
## square thick there. A Hero on it rides it down.
class Load extends V3Props.Log:
	const HEAVY := 1.3
	const CAP := 18.0 * 32.0
	var home := Vector2i.ZERO
	var hung := true
	var falling := false
	var speed := 0.0
	var rider := false

	func setup(c, cell: Vector2i, wide: int) -> void:
		super(c, cell, wide)
		home = cell
		position = Vector2(cell) * 32.0
		bed = position.y

	func let_go() -> void:
		hung = false
		falling = true
		speed = 0.0
		var h: HeroSide = cave.hero
		rider = holds(h) and h.position.x > position.x and h.position.x < position.x + width      # (half on the rock beside it he stays there)
		if rider:
			_keep_clear(h)
		bed = _rest() * 32.0

	## The row it comes to lie in: the first with rock under any of its squares.
	func _rest() -> int:
		var y := home.y
		while y < cave.level.height:
			for i in int(width / 32.0):
				if cave.solid(cave.letter(Vector2i(home.x + i, y + 1))):
					return y
			y += 1
		return y

	func tick() -> void:
		if hung:
			return
		if not falling:
			super()
			return
		speed = minf(CAP, speed + HeroSide.FEEL_3.gravity * HEAVY / 60.0)
		var top: float = cave.surface(Vector2(position.x + width / 2.0, position.y + 40.0))
		var stop := minf(bed, top - FLOAT) if top < INF else bed
		var was := position.y
		position.y = minf(stop, position.y + speed / 60.0)
		var h: HeroSide = cave.hero
		if rider:
			rider = h.state == HeroSide.NORMAL and h.velocity.y > -60.0 and absf(h.position.y + h.size.y / 2.0 - was) < 12.0 \
				and h.position.x + h.size.x / 2.0 > position.x and h.position.x - h.size.x / 2.0 < position.x + width
		h.riding = rider and position.y < stop
		if rider:
			h.position.y = position.y - h.size.y / 2.0 - 0.2      # set on it, not moved by as much: its body follows a frame late
			_keep_clear(h)
			h.velocity.y = 0.0
			h.fall_top = h.position.y
		var under := Rect2(position.x, was, width, position.y - was + 32.0)
		for m in cave.monsters.get_children():
			if m is CaveMonster and under.intersects(m.rect()) and not m.has_meta("crushed"):
				m.set_meta("crushed", true)
				cave.juice.hit(m, m.hit(position, V3Webs.CRUSH))
		var row := int((position.y + 31.0) / 32.0)
		for i in int(width / 32.0):
			var c := Vector2i(home.x + i, row)
			if cave.letter(c) == "_":
				cave.smash(c, 2.0)
			for b in cave.brackets:
				if c in b.cells and b.up():
					b.tip()
		if position.y >= stop:
			falling = false
			_landed(top < INF and stop < bed)

	## Half over its end he would be pressed into a rock beside the shaft: it takes him in.
	func _keep_clear(h: HeroSide) -> void:
		for side in [-1.0, 1.0]:
			var out := Vector2(h.position.x + side * h.size.x / 2.0, h.position.y + h.size.y / 2.0 + 12.0)
			if cave.solid(cave.letter(cave.cell_of(out))) or cave.solid(cave.letter(cave.cell_of(out - Vector2(0, h.size.y)))):
				h.position.x = clampf(h.position.x, position.x + h.size.x / 2.0 + 0.5, position.x + width - h.size.x / 2.0 - 0.5)

	func _landed(wet: bool) -> void:
		for i in int(width / 32.0) + 1:
			cave.juice.dust(Vector2(position.x + i * 32.0, position.y + (4.0 if wet else 30.0)), 6)
		cave.juice.shake.add(5, 14)
		CaveSound.play("load_crash", 0.5 if wet else 1.0)
		cave.loud(position + Vector2(width / 2.0, 16), CaveV3.LOUD)


## The sword on a thread. One stroke is enough.
func cut(cell: Vector2i) -> void:
	for l in lines:
		if cell in l.cells and l.cut == 0:
			l.cut = 1
			cave.doors.keep("line %d" % lines.find(l))
			CaveSound.play("thread_snap")
			cave.juice.spark(cave.cell_rect(cell).get_center())


## Cut on an earlier visit: the line is gone and its load lies where it fell.
func cut_before(i: int) -> void:
	lines[i].cut = SNAP + 1
	for c in lines[i].cells:
		cave.set_letter(c, ".")
	var l: Load = lines[i].load
	l.hung = false
	l.bed = l._rest() * T
	l.position.y = l.bed


# ---------------------------------------------------------------- every frame

func tick() -> void:
	for l in lines:
		if l.cut > 0 and l.cut <= SNAP:
			l.cut += 1
			if l.cut > SNAP:
				for c in l.cells:
					cave.set_letter(c, ".")
				l.load.let_go()
				CaveSound.play("creak")
	if coming.has_area():
		_come_down()
	var h: HeroSide = cave.hero
	for v in veils:
		if v.torn:
			v.alpha = move_toward(v.alpha, THIN, (THICK - THIN) / PART)
			continue
		if v.box.intersects(h.rect()):
			if v.hold == 0:
				cave.creak(h.position, 5)
			v.hold = CLOSE
			if h.state == HeroSide.DASH:
				v.torn = true
				Juice.burst(cave, v.box.get_center(), WEB, 16, 60.0, 0.9, 2.0, 60.0)
		else:
			v.hold = maxi(0, v.hold - 1)
		var want := THIN if v.hold > 0 else THICK
		if want == THICK and h.raised >= 1.0 and v.cells.any(func(c): return h.position.distance_to(cave.cell_rect(c).get_center()) <= CaveV3.REACH_UP * T):
			want = LIT
		v.alpha = move_toward(v.alpha, want, (THICK - THIN) / PART)
	for t in tells:
		if not said.has(t[0]) and h.position.distance_to(cave._cell_spot(t[0])) < 2.0 * T:
			said[t[0]] = true
			cave.look.say(t[1])


## How loud the nearest whole thread hums where he stands (CaveSound).
func humming() -> float:
	var loud := 0.0
	for l in lines:
		if l.cut == 0:
			var top: float = l.cells[0].y * T
			var at := Vector2(l.cells[0].x * T + T / 2.0, clampf(cave.hero.position.y, top, top + l.cells.size() * T))
			loud = maxf(loud, CaveSound.near(cave, at, HUM))
	return loud


## A dam has broken: the rock named in `falls:` comes down, and shuts that way for good.
func dam_broke() -> void:
	var words: String = cave.level.setting("falls")
	if words == "":
		return
	var ends := words.split(" ", false)
	var a := _cell(ends[0])
	var b := _cell(ends[-1])
	coming = Rect2i(a, b - a + Vector2i.ONE)


## Never on him: while he is in there only dust falls. A foe in there is killed.
func _come_down() -> void:
	var box := Rect2(Vector2(coming.position) * T, Vector2(coming.size) * T)
	if box.grow(4.0).intersects(cave.hero.rect()):
		if cave.clock % 12 == 0:
			cave.juice.dust(Vector2(cave.hero.position.x, box.position.y + 6.0), 3)
		return
	for m in cave.monsters.get_children():
		if m is CaveMonster and box.intersects(m.rect()):
			cave.juice.hit(m, m.hit(box.get_center(), 99))
	for y in range(coming.position.y, coming.end.y):
		for x in range(coming.position.x, coming.end.x):
			cave.set_letter(Vector2i(x, y), "#")
			cave.juice.dust(cave.cell_rect(Vector2i(x, y)).get_center(), 5)
	coming = Rect2i()
	Audio.play_sfx("pound", 0.6)


# ---------------------------------------------------------------- drawing

## A taut pale thread, three thinner ones that fan into the rock, and a knot at the load.
func draw_lines(look: V3Look, ci: CanvasItem, alpha: float) -> void:
	for l in lines:
		if l.cut > SNAP:
			continue
		var x: float = l.cells[0].x * T + T / 2.0
		var y0: float = l.cells[0].y * T
		var y1: float = (l.cells[-1].y + 1) * T + 6.0
		if not look.view.grow(60.0).intersects(Rect2(x - 20.0, y0, 40.0, y1 - y0)):
			continue
		var near: bool = absf(cave.hero.position.x - x) < HUM * T and cave.hero.position.y > y0 - HUM * T and cave.hero.position.y < y1 + HUM * T
		var shiver := sin(cave.clock * 2.4) * (1.0 if near and cave.clock % 40 < 14 else 0.0) + (sin(cave.clock * 3.1) * 2.5 if l.cut > 0 else 0.0)
		var pts := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			pts.append(Vector2(x + shiver * sin(t * PI) + sin(t * 5.0) * 0.6, lerpf(y0 - 6.0, y1, t)))
		ci.draw_polyline(pts, Color(THREAD.darkened(0.55), 0.6 * alpha), 4.0)
		ci.draw_polyline(pts, Color(THREAD, 0.8 * alpha), 2.0)
		for i in 3:
			var top := Vector2(x + [-15.0, 9.0, 19.0][i], y0 - 7.0)
			ci.draw_line(top, pts[2 + i], Color(THREAD, 0.45 * alpha), 1.0)
		for end: float in [l.load.position.x + 5.0, l.load.position.x + l.load.width - 5.0]:      # a sling to both its ends: it hangs level
			ci.draw_line(Vector2(x, y1 - 30.0), Vector2(end, y1 - 4.0), Color(THREAD, 0.65 * alpha), 1.5)
		for i in 5:                                   # wound round the load
			ci.draw_line(Vector2(x - 6.0 + i * 1.5, y1 - 8.0 + i * 3.0), Vector2(x + 6.0 - i, y1 - 5.0 + i * 3.0), Color(THREAD, 0.7 * alpha), 1.5)


func draw_load(look: V3Look, ci: CanvasItem, l: Load) -> void:
	if not look.view.grow(80.0).intersects(Rect2(l.position, Vector2(l.width, T))):
		return
	var p := look.pics("log" if cave.level.setting("load") == "log" else "frame")
	var ramp := look.ramp
	if p.is_empty():
		ci.draw_rect(Rect2(l.position, Vector2(l.width, 9)), ramp[4])
		ci.draw_rect(Rect2(l.position + Vector2(0, 21), Vector2(l.width, 9)), ramp[3])
		for i in int(l.width / 16.0):
			ci.draw_line(l.position + Vector2(i * 16.0 + 3.0, 8), l.position + Vector2(i * 16.0 + 11.0, 23), ramp[3], 3.0)
		ci.draw_line(l.position, l.position + Vector2(l.width, 0), ramp[5], 2.0)
		return
	# one long picture: its ends stay as painted, its middle is repeated
	var tex: Texture2D = p[0]
	var size := tex.get_size()
	var tall := 40.0
	var k := tall / size.y
	var cap := minf(size.x * 0.25, l.width / 2.0 / k)
	var at := l.position + Vector2(0, -4.0)
	ci.draw_texture_rect_region(tex, Rect2(at, Vector2(cap * k, tall)), Rect2(0, 0, cap, size.y))
	var x := cap * k
	while x < l.width - cap * k - 0.5:
		var w := minf(size.x * 0.5 * k, l.width - cap * k - x)
		ci.draw_texture_rect_region(tex, Rect2(at + Vector2(x, 0), Vector2(w, tall)), Rect2(size.x * 0.25, 0, w / k, size.y))
		x += w
	ci.draw_texture_rect_region(tex, Rect2(at + Vector2(l.width - cap * k, 0), Vector2(cap * k, tall)), Rect2(size.x - cap, 0, cap, size.y))


## In front of the Hero and of whatever is behind it: a sheet of old web from the roof down, torn along its lower edge.
func draw_veils(look: V3Look, ci: CanvasItem) -> void:
	for v in veils:
		if not look.view.grow(60.0).intersects(v.box):
			continue
		var box: Rect2 = v.box.grow_individual(8.0, 10.0, 8.0, 0.0)
		var draught: float = sin(cave.clock * 0.022 + box.position.x) * 0.05
		var a: float = v.alpha
		var p := look.pics("veil")
		if not p.is_empty():
			var tex: Texture2D = p[int(look.rnd(v.cells[0], 3) * 97.0) % p.size()]
			var n := 8                                  # it sways: each strip a little further out than the one over it
			for i in n:
				var t0 := float(i) / n
				var t1 := float(i + 1) / n
				var o0 := draught * box.size.y * t0 * t0
				var o1 := draught * box.size.y * t1 * t1
				var y0 := box.position.y + box.size.y * t0
				var y1 := box.position.y + box.size.y * t1
				ci.draw_polygon(PackedVector2Array([Vector2(box.position.x + o0, y0), Vector2(box.end.x + o0, y0), Vector2(box.end.x + o1, y1), Vector2(box.position.x + o1, y1)]),
					PackedColorArray([Color(1, 1, 1, a)]), PackedVector2Array([Vector2(0, t0), Vector2(1, t0), Vector2(1, t1), Vector2(0, t1)]), tex)
			continue
		_plain_veil(look, ci, v.cells[0], box, draught, a)


## Unpainted: a thin grey sheet, its lower edge torn, with sagging threads across it: nothing like bars.
func _plain_veil(look: V3Look, ci: CanvasItem, key: Vector2i, box: Rect2, draught: float, a: float) -> void:
	var top := box.position.y + 6.0
	var long := box.end.y - top
	var hem := PackedVector2Array()
	for i in 9:
		var deep: float = long * (0.74 + 0.24 * look.rnd(key + Vector2i(i, 0), 5))
		hem.append(Vector2(box.position.x + box.size.x * i / 8.0 + draught * deep, top + deep))
	var sheet := PackedVector2Array([Vector2(box.end.x, top), Vector2(box.position.x, top)])
	sheet.append_array(hem)
	ci.draw_colored_polygon(sheet, Color(WEB.darkened(0.35), 0.75 * a))
	for i in 9:                                       # from the roof, none quite straight
		var from := Vector2(box.position.x + box.size.x * (0.06 + 0.88 * look.rnd(key + Vector2i(i, 0), 6)), top)
		ci.draw_line(from, hem[i], Color(THREAD, 0.35 * a), 1.0)
	for row in range(1, 6):                           # and across
		var y := top + long * row / 7.0
		var across := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			across.append(Vector2(box.position.x + box.size.x * t + draught * (y - top), y + sin(t * PI) * 9.0 + look.rnd(key + Vector2i(row, i), 7) * 5.0))
		ci.draw_polyline(across, Color(THREAD, 0.28 * a), 1.0)
