class_name RealmBorders
## What stands between two lands: a forest, a river gorge (later: ridges, shores). The level files only say `X`;
## this table says which border a wall square belongs to, and so how it is drawn. A wall in no row stays rock.
## RealmGround asks role() and mark() for the ground, RealmProps.scatter puts up the spots().
##
## A new border = a row here + its pictures (SPEC in tools/realm_art.py):
##   lands    the two lands; only their own squares count
##   at       where its walls are (realm squares; a gorge: its two rows first, then the pools below them)
##   kind     "forest": `tall` trees side by side, `low` ones where a tall one would hide something, `ends` beside a pass, `brush` at their feet
##            "gorge": `faces` (the far rock wall) down to the water, `banks` on the near side, `bridges` {squares across: picture} over its gate squares,
##            `fall`: where the lake spills in, `stream`: open squares the lake's water crosses ankle-deep, `planks` over it at column `planks_at`
const TABLE := [
	{"lands": ["emberhold", "weepingwold"], "kind": "forest",
		"at": [Rect2i(37, 20, 39, 2), Rect2i(37, 22, 2, 19), Rect2i(0, 41, 39, 2)],
		"tall": ["weepingwold_wall_3", "weepingwold_wall_1", "weepingwold_wall_5", "weepingwold_wall_2", "weepingwold_wall_4", "weepingwold_wall_6"],
		"low": ["weepingwold_wall_low_2", "weepingwold_wall_low_1"], "ends": ["weepingwold_wall_6", "weepingwold_wall_5"],
		"brush": ["weepingwold_wall_brush_1", "weepingwold_wall_brush_2"]},
	{"lands": ["emberhold", "mirefen", "drowned_mere"], "kind": "gorge",
		"at": [Rect2i(0, 62, 77, 2), Rect2i(20, 64, 45, 6)], "fall": Rect2i(74, 62, 3, 2), "stream": Rect2i(77, 62, 12, 2),
		"faces": ["mirefen_gorge_1", "mirefen_gorge_3", "mirefen_gorge_2"], "banks": ["mirefen_gorge_bank"],
		"bridges": {6: "mirefen_gorge_bridge", 7: "mirefen_gorge_bridge_7"}, "planks": "mirefen_boardwalk", "planks_at": 81},
]
const MARK := {"forest": 50, "fall": 75, "gorge": 100}      # the map texel's green for the shader (255 = a cliff top)
const T := float(LevelFile.TILE)
const RIM := 13.0                       # px the gorge's broken lip stands up over the land behind it
const STEP := 0.58                      # the next tree stands this share of a picture's width on: the crowns overlap
const KEEP_CLEAR := "MSLTHP+C"          # what a tree never hides


## The border wall square p belongs to, or {}.
static func of(world: WorldMap, p: Vector2i) -> Dictionary:
	if world.at(p) != "X" or world.gates.has(p):
		return {}
	return _row(world, p)


static func _row(world: WorldMap, p: Vector2i) -> Dictionary:
	for b: Dictionary in TABLE:
		if world.land(p) in b.lands:
			for r: Rect2i in b.at + ([b.stream] if b.has("stream") else []):
				if r.has_point(p):
					return b
	return {}


## The ground role of a border's square, or "" (the usual one).
static func role(world: WorldMap, p: Vector2i) -> String:
	var b := _row(world, p)
	if b.is_empty():
		return ""
	if b.has("stream") and b.stream.has_point(p):
		return "shallow_water" if world.at(p) == "G" else ""
	if of(world, p).is_empty():
		return ""
	return "forest_floor" if b.kind == "forest" else "deep_water"


## How the shader draws it (MARK), 0 = plain ground.
static func mark(world: WorldMap, p: Vector2i) -> int:
	var b := of(world, p)
	if b.is_empty():
		return 0
	return MARK["fall" if b.has("fall") and b.fall.has_point(p) else b.kind]


## Every piece to put up, like RealmProps.decor_spots. `still`: it doesn't fade when he is behind it (it only hides his shins).
static func spots(world: WorldMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Dictionary in TABLE:
		if not b.lands.all(func(l): return world.lands.has(l) and world.lands[l].get("ground", "") == "painted"):
			continue
		if b.kind == "gorge":
			_gorge(world, b, b.at[0], out)
			continue
		for r: Rect2i in b.at:
			_forest(world, b, r, out)
	return out


static func _piece(out: Array[Dictionary], name: String, at: Vector2, anchor: Vector2, cell: Vector2i, kind: String) -> void:
	if RealmProps.texture(name):
		out.append({"name": name, "art": name, "at": at, "anchor": anchor, "cell": cell, "cells": [cell], "gate": false,
			"still": kind != "forest", "border": kind})


static func _size(name: String) -> Vector2:
	var m := WorldMap.prop_meta(name)
	return Vector2(m.size[0], m.size[1]) if not m.is_empty() else Vector2(64, 64)


## The runs of this border's wall squares in row y of r: [first, last] columns.
static func _runs(world: WorldMap, r: Rect2i, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(r.position.x, r.end.x):
		if of(world, Vector2i(x, y)).is_empty():
			continue
		if not out.is_empty() and out[-1].y == x - 1:
			out[-1].y = x
		else:
			out.append(Vector2i(x, x))
	return out


static func _forest(world: WorldMap, b: Dictionary, r: Rect2i, out: Array[Dictionary]) -> void:
	var last := ["", ""]
	for y in range(r.position.y, r.end.y):
		var back := y % 2 == 0
		for run in _runs(world, r, y):
			var x0 := run.x * T
			var x1 := (run.y + 1) * T
			var x := x0 + (14.0 if back else 30.0)
			while x < x1 - 8.0:
				var n := RealmTiles.variant(Vector2i(int(x), y), 97)
				var foot := Vector2(x, (y + 0.72) * T + n % 9)
				var end := world.walkable(Vector2i(run.x - 1, y)) and x < x0 + 40.0 or world.walkable(Vector2i(run.y + 1, y)) and x > x1 - 50.0
				var name := _pick(world, b, foot, n, last, end and r.size.x > r.size.y)
				last = [last[1], name]
				var s := _size(name)
				_piece(out, name, foot, _anchor(name), Vector2i((foot / T).floor()), "forest")
				x += s.x * STEP if r.size.x > 2 else 40.0
			x = x0 + (20.0 if back else 34.0)
			while x < x1 - 12.0:                            # the undergrowth between the trunks
				var n := RealmTiles.variant(Vector2i(int(x), y + 50), 97)
				var bush: String = b.brush[n % b.brush.size()]
				_piece(out, bush, Vector2(x, (y + 0.93) * T), _anchor(bush), Vector2i(int(x / T), y), "forest")
				x += _size(bush).x * 0.7


static func _anchor(name: String) -> Vector2:
	var m := WorldMap.prop_meta(name)
	return Vector2(m.anchor[0], m.anchor[1]) if not m.is_empty() else Vector2(32, 60)


## The tree for this foot: never the one of the last two, a low one where a tall one would hide a Mine, a chest, a sign or a road.
static func _pick(world: WorldMap, b: Dictionary, foot: Vector2, n: int, last: Array, end: bool) -> String:
	for list: Array in [b.ends if end else [], b.tall, b.low]:
		for i in list.size():
			var name: String = list[(n + i) % list.size()]
			if name not in last and not _hides(world, name, foot, list == b.ends):
				return name
	return b.low[0] if last[1] != b.low[0] else b.low[1]


static func _hides(world: WorldMap, name: String, foot: Vector2, roads_too: bool) -> bool:
	var art := Rect2(foot - _anchor(name), _size(name)).grow(-6)
	var a := Vector2i((art.position / T).floor())
	for y in range(a.y, int(foot.y / T) + 1):
		for x in range(a.x - 1, int(art.end.x / T) + 2):
			var ch := world.at(Vector2i(x, y))
			if ch in KEEP_CLEAR:
				var wide := 1.3 if ch in "MS" else 0.5          # a Mine's mouth is wider and taller than its square
				if art.intersects(Rect2((x + 0.5 - wide) * T, (y - (1.5 if ch in "MS" else 0.5)) * T, wide * 2 * T, (2.5 if ch in "MS" else 1.5) * T)):
					return true
			elif ch == "R" and not roads_too and art.has_point((Vector2(x, y) + Vector2(0.5, 0.5)) * T):
				return true
	return false


## An east-west gorge, r two squares deep: rock faces hang from the far lip, roots grow on the near one.
static func _gorge(world: WorldMap, b: Dictionary, r: Rect2i, out: Array[Dictionary]) -> void:
	var lip := r.position.y * T
	var near := r.end.y * T
	var x := r.position.x
	while x < r.end.x:                                      # a bridge over each run of gate squares
		var n := 0
		while world.at(Vector2i(x + n, r.position.y)) in WorldMap.GATE_LETTERS:
			n += 1
		if b.bridges.has(n):
			var name: String = b.bridges[n]
			var s := _size(name)                            # flat: it sorts far above its picture, so everyone walks on it
			_piece(out, name, Vector2((x + n / 2.0) * T, lip - 26.0), Vector2(s.x / 2.0, -6.0), Vector2i(x, r.position.y), "bridge")
		x += maxi(n, 1)
	for run in _runs(world, r, r.position.y):
		var end := (run.y + 1) * T
		if b.has("fall"):
			end = minf(end, b.fall.position.x * T)
		_row_of(world, out, b.faces, run.x * T, end, lip, func(n: int): return RIM - n % 3, 12.0, "gorge")
		_row_of(world, out, b.banks, run.x * T, end, near, func(n: int): return 11.0, -120.0, "bank")
	if b.has("planks"):
		for y in 2:
			var s := _size(b.planks)
			_piece(out, b.planks, Vector2((b.planks_at + 0.5) * T, lip - 26.0), Vector2(s.x / 2.0, -26.0 - y * T), Vector2i(b.planks_at, r.position.y + y), "bridge")


## Pictures side by side from x to `end`, each overlapping the last by `over` px, none past the end, never two alike in a row.
static func _row_of(world: WorldMap, out: Array[Dictionary], names: Array, x: float, end: float, y: float, up: Callable, over: float, kind: String) -> void:
	var last := ""
	while x < end - 4.0:
		var n := RealmTiles.variant(Vector2i(int(x), int(y)), 97)
		var name: String = names[n % names.size()]
		if name == last:
			name = names[(n + 1) % names.size()]
		last = name
		var s := _size(name)
		var left := minf(x, end - s.x)
		var rise: float = up.call(n) if kind == "gorge" else s.y - up.call(n)
		if kind == "bank" and not world.walkable(Vector2i(int((left + s.x / 2.0) / T), int(y / T))):
			x = left + s.x
			continue                                        # the river widens here: no bank
		_piece(out, name, Vector2(left + s.x / 2.0, y), Vector2(s.x / 2.0, rise), Vector2i(int((left + s.x / 2.0) / T), int(y / T) - (0 if kind == "gorge" else 1)), kind)
		if left + s.x >= end - 1.0:
			return
		x = left + s.x - over
