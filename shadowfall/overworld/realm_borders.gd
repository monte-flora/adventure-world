class_name RealmBorders
## What stands between two lands: a forest, a river gorge, a ridge, a drowned shore. The level files only say `X`;
## this table says which border a wall square belongs to, and so how it is drawn. A wall in no row stays rock.
## RealmGround asks role() and mark() for the ground, RealmProps.scatter puts up the spots().
##
## A new border = a row here + its pictures (SPEC in tools/realm_art.py):
##   lands    the two lands (and the next ones it runs on into); only their own squares count
##   at       where its walls are (realm squares; a gorge: its two rows first, then the pools below them)
##   kind     "forest": `tall` trees side by side, `low` ones where a tall one would hide something, `ends` beside a pass, `brush` at their feet
##            "gorge": `faces` (the far rock wall, in this order) down to the water, `pillars` over their joints, `blocks` fallen in the water,
##            `banks` on the near side, `bridges` {squares across: picture} over its gate squares, `fall`: where the lake spills in,
##            `stream`: open squares the water crosses ankle-deep, `planks` over it at column `planks_at`
##            "ridge": raised rock. A strip that runs east-west gets `faces` with `tall` crags over their joints; one that runs north-south
##            gets `tall` crags one behind the other (`among`: other pieces between them north of row `among_to`, `ruins` south of it),
##            `springs`: squares of its `stream` that water falls into, down the face behind them
##            `every`: rows of trees this far apart, `pool`: its water stays open here
##            "swamp": a forest that stands in deep water; "burnt": one over cooled lava
##            `shut`: {gate letter: pieces} for a road through a border that runs north-south: they lie behind each other as one heap
##            `low_face`: where every face would hide a chest; `step`: px from one piece of a spine to the next, all on column `axis`; `steam`: squares it rises from
##            "shore": like a ridge that runs north-south, standing in the lake's water, `brush` along both its sides
const CRAGS := ["hollowcrown_ridge_1", "hollowcrown_ridge_3", "hollowcrown_ridge_2", "hollowcrown_ridge_5", "hollowcrown_ridge_4"]
const TABLE := [
	{"lands": ["emberhold", "weepingwold"], "kind": "forest",
		"at": [Rect2i(37, 20, 38, 2), Rect2i(37, 22, 2, 19), Rect2i(0, 41, 39, 2)],
		"tall": ["weepingwold_wall_3", "weepingwold_wall_1", "weepingwold_wall_5", "weepingwold_wall_2", "weepingwold_wall_4", "weepingwold_wall_6"],
		"low": ["weepingwold_wall_low_2", "weepingwold_wall_low_1"], "ends": ["weepingwold_wall_6", "weepingwold_wall_5"],
		"brush": ["weepingwold_wall_brush_1", "weepingwold_wall_brush_2"]},
	{"lands": ["emberhold", "mirefen", "drowned_mere"], "kind": "gorge",
		"at": [Rect2i(0, 62, 77, 2), Rect2i(20, 64, 45, 6)], "fall": Rect2i(74, 62, 3, 2), "stream": [Rect2i(77, 62, 12, 2), Rect2i(0, 64, 71, 1)],
		"faces": ["mirefen_gorge_1", "mirefen_gorge_3", "mirefen_gorge_2"], "pillars": ["mirefen_gorge_4", "mirefen_gorge_5", "mirefen_gorge_4"],
		"blocks": ["mirefen_gorge_block_1", "mirefen_gorge_block_2"], "banks": ["mirefen_gorge_bank"],
		"end": "mirefen_gorge_5", "bridges": {6: "mirefen_gorge_bridge", 7: "mirefen_gorge_bridge_7"}, "planks": "mirefen_boardwalk", "planks_at": 81},
	# the highland's west edge: wooded in the north, bare with ruined walls in the south
	{"lands": ["weepingwold", "emberhold", "hollowcrown"], "kind": "ridge",
		"at": [Rect2i(75, 4, 3, 14), Rect2i(75, 22, 3, 19), Rect2i(75, 18, 15, 2), Rect2i(75, 20, 15, 3)],
		"faces": ["hollowcrown_bluff_2", "hollowcrown_bluff_1"], "tall": CRAGS, "low": ["hollowcrown_ridge_low"],
		"among": ["weepingwold_wall_2", "weepingwold_wall_1"], "among_to": 20, "ruins": ["hollowcrown_ridge_ruin"],
		"shut": {"Y": ["hollowcrown_slide_2", "hollowcrown_slide_1", "hollowcrown_slide_3"]}},
	# the same highland over the lake
	{"lands": ["hollowcrown", "drowned_mere"], "kind": "ridge",
		"at": [Rect2i(75, 41, 3, 1), Rect2i(78, 41, 18, 4), Rect2i(84, 37, 11, 4), Rect2i(102, 41, 12, 2), Rect2i(102, 23, 11, 4), Rect2i(111, 22, 4, 19), Rect2i(113, 20, 13, 2), Rect2i(133, 18, 16, 5)],
		"faces": ["hollowcrown_bluff_3", "hollowcrown_bluff_2", "hollowcrown_bluff_1"], "tall": CRAGS, "low": ["hollowcrown_ridge_low"], "low_face": "hollowcrown_bluff_low",
		"springs": [Vector2i(105, 43)], "stream": [Rect2i(104, 43, 18, 1)]},
	# the lake's west shore: willows in the water and what is left of a flood wall
	{"lands": ["emberhold", "drowned_mere"], "kind": "shore", "at": [Rect2i(75, 42, 3, 20)], "stream": [Rect2i(77, 42, 3, 20)],
		"tall": ["drowned_mere_floodwall_1", "drowned_mere_willow_1", "drowned_mere_floodwall_2", "drowned_mere_willow_3", "drowned_mere_floodwall_1", "drowned_mere_willow_2"],
		"low": ["drowned_mere_floodwall_2"], "brush": ["drowned_mere_reeds", "drowned_mere_reeds_2", "drowned_mere_reeds_3"],
		"shut": {"O": ["drowned_mere_breach_1", "drowned_mere_breach_2", "drowned_mere_breach_3"]}},
	# the gorge between the highland and the snow: its meltwater comes down in steps, towards the lake
	{"lands": ["hollowcrown", "wintermarch"], "kind": "ridge", "at": [Rect2i(149, 4, 5, 17)], "step": 56.0, "axis": 152.0,
		"tall": ["wintermarch_gorge_1", "wintermarch_gorge_2", "wintermarch_gorge_3"], "low": ["wintermarch_crag_low"]},
	# the ice cliffs over the lake; the gorge's water comes out at their foot
	{"lands": ["hollowcrown", "drowned_mere", "wintermarch"], "kind": "ridge",
		"at": [Rect2i(149, 18, 11, 6), Rect2i(149, 24, 5, 17), Rect2i(151, 41, 39, 3)],
		"faces": ["wintermarch_ice_2", "wintermarch_ice_1", "wintermarch_ice_3", "wintermarch_ice_4"],
		"tall": ["wintermarch_crag_1", "wintermarch_crag_3", "wintermarch_crag_2"], "low": ["wintermarch_crag_low"],
		"stream": [Rect2i(149, 24, 2, 3)]},
	# the range between the snow and the ash
	{"lands": ["cinder_wastes", "wintermarch"], "kind": "ridge", "at": [Rect2i(190, 41, 38, 6)],
		"faces": ["cinder_wastes_range_1", "cinder_wastes_range_3", "cinder_wastes_range_2", "cinder_wastes_range_4"],
		"tall": ["cinder_wastes_peak_1", "cinder_wastes_peak_3", "cinder_wastes_peak_2"], "low": ["cinder_wastes_peak_low"], "crag": 36.0},
	# burnt trees over cooled lava
	{"lands": ["mirefen", "cinder_wastes"], "kind": "burnt", "at": [Rect2i(112, 86, 3, 18)], "every": 2,
		"tall": ["cinder_wastes_burnt_1", "cinder_wastes_burnt_2", "cinder_wastes_burnt_3"], "ends": ["cinder_wastes_burnt_2", "cinder_wastes_burnt_1"],
		"low": ["cinder_wastes_burnt_low", "cinder_wastes_burnt_low"], "brush": ["cinder_wastes_cinder_bush"],
		"shut": {"K": ["mirefen_thicket_1", "mirefen_thicket_2"]}},
	# the drowned forest, from under the falls round the lake's south shore
	{"lands": ["drowned_mere", "mirefen", "cinder_wastes"], "kind": "swamp", "every": 2, "pool": Rect2i(71, 64, 6, 4),
		"at": [Rect2i(71, 64, 6, 19), Rect2i(75, 83, 40, 4), Rect2i(77, 81, 38, 2)],
		"tall": ["mirefen_drowned_1", "mirefen_drowned_3", "mirefen_drowned_2", "mirefen_drowned_4"], "ends": ["mirefen_drowned_2", "mirefen_drowned_1"],
		"low": ["mirefen_drowned_low", "mirefen_drowned_low"], "brush": ["mirefen_reeds", "mirefen_sedge", "mirefen_reeds_3"]},
	# old lava that met the water
	{"lands": ["drowned_mere", "cinder_wastes"], "kind": "ridge",
		"at": [Rect2i(150, 60, 4, 11), Rect2i(154, 60, 38, 7), Rect2i(151, 71, 9, 5), Rect2i(150, 76, 4, 5), Rect2i(115, 81, 49, 9)],
		"faces": ["cinder_wastes_basalt_1", "cinder_wastes_basalt_3", "cinder_wastes_basalt_2", "cinder_wastes_basalt_4"],
		"tall": ["cinder_wastes_stack_1", "cinder_wastes_stack_3", "cinder_wastes_stack_2"], "low": ["cinder_wastes_stack_low"],
		"steam": [Vector2i(150, 65), Vector2i(150, 69), Vector2i(150, 78)]},
]
const WOODS := ["forest", "swamp", "burnt"]
const MARK := {"forest": 50, "fall": 75, "gorge": 100}      # the map texel's green for the shader (255 = a cliff top)
const T := float(LevelFile.TILE)
const FOOT := 74.0                      # px from the gorge's edge down to where its rock goes under (the near water is shallow) ..
const FOOT_WIDE := 94.0                 # .. and where the river is wider
const STEP := 0.58                      # the next tree stands this share of a picture's width on: the crowns overlap
const KEEP_CLEAR := "MSLTHP+C"          # what a tree never hides

const KEEP_SQUARES: Array[Vector2i] = [Vector2i(158, 40), Vector2i(82, 80)]      # .. nor somebody right behind a wall, or the way into a Mine


## The border wall square p belongs to, or {}.
static func of(world: WorldMap, p: Vector2i) -> Dictionary:
	if world.at(p) != "X" or world.gates.has(p):
		return {}
	return _row(world, p)


static func _row(world: WorldMap, p: Vector2i) -> Dictionary:
	if not world.has_meta("border_rows"):                  # once a world: square -> its row, the first that has it
		var rows := {}
		for b: Dictionary in TABLE:
			for r: Rect2i in b.at + b.get("stream", []):
				for y in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						var c := Vector2i(x, y)
						if not rows.has(c) and world.land(c) in b.lands:
							rows[c] = b
		world.set_meta("border_rows", rows)
	return world.get_meta("border_rows").get(p, {})


## The ground role of a border's square, or "" (the usual one).
static func role(world: WorldMap, p: Vector2i) -> String:
	var b := _row(world, p)
	if b.is_empty():
		return ""
	if of(world, p).is_empty():
		return "shallow_water" if world.at(p) in "GB" and b.get("stream", []).any(func(r: Rect2i): return r.has_point(p)) else ""
	return {"forest": "forest_floor", "ridge": "cliff", "burnt": "rocky_ground"}.get(b.kind, "deep_water")


## How the shader draws it (MARK), 0 = plain ground.
static func mark(world: WorldMap, p: Vector2i) -> int:
	var b := of(world, p)
	if b.is_empty():
		return 0
	return MARK.get("fall" if b.has("fall") and b.fall.has_point(p) else b.kind, 0)


## Raised rock (the shader gives it a face), or a border that isn't?
static func is_rock(world: WorldMap, p: Vector2i) -> bool:
	return of(world, p).get("kind", "ridge") == "ridge"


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
			if b.has("shut"):
				_shut(world, b, r, out)
			if b.kind in WOODS:
				_forest(world, b, r, out)
			elif r.size.x > 5:
				_cliffs(world, b, r, out)
			else:
				_spine(world, b, r, out)
	return out


## Is gate square p drawn by its border (`shut`)?
static func shuts(world: WorldMap, p: Vector2i) -> bool:
	return world.at(p) in WorldMap.GATE_LETTERS and not world.gates.has(p) and _row(world, p).get("shut", {}).has(world.at(p))


## What lies across a road through a border that runs north-south: big pieces one behind the other, one heap from wall to wall.
static func _shut(world: WorldMap, b: Dictionary, r: Rect2i, out: Array[Dictionary]) -> void:
	var from := -1
	for y in range(r.position.y, r.end.y + 1):
		var on := y < r.end.y and range(r.position.x, r.end.x).any(func(x): return shuts(world, Vector2i(x, y)))
		if on and from < 0:
			from = y
		if on or from < 0:
			continue
		var cols := range(r.position.x, r.end.x).filter(func(x): return shuts(world, Vector2i(x, from)))
		var names: Array = b.shut[world.at(Vector2i(cols[0], from))]
		var n := maxi(2, roundi((y - from) * T / 50.0))
		for k in n:
			var odd := RealmTiles.variant(Vector2i(k, from), 17) - 8
			var foot := lerpf(from * T + 34.0, y * T - 3.0, k / (n - 1.0))
			var name: String = names[k % names.size()]
			var before := out.size()
			_piece(out, name, Vector2((cols[0] + cols[-1] + 1) * T / 2.0 + odd, foot), _anchor(name), Vector2i(cols[0], int(foot / T)), "shut")
			if out.size() == before:
				continue
			out[-1]["turned"] = (k / names.size() + k) % 2 == 1
			out[-1]["gate"] = true
			out[-1]["cells"] = []
			for gy in range(from, y):
				if (gy - from) * n / (y - from) == k:
					for x in cols:
						out[-1].cells.append(Vector2i(x, gy))
		from = -1


static func _piece(out: Array[Dictionary], name: String, at: Vector2, anchor: Vector2, cell: Vector2i, kind: String) -> void:
	if RealmProps.texture(name):
		out.append({"name": name, "art": name, "at": at, "anchor": anchor, "cell": cell, "cells": [cell], "gate": false,
			"still": kind in ["bridge", "bank", "block", "brush"], "border": kind})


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
		if (r.end.y - 1 - y) % int(b.get("every", 1)) != 0 and world.at(Vector2i(r.position.x, y - 1)) == world.at(Vector2i(r.position.x, y)):
			continue
		var back := y % 2 == 0
		for run in _runs(world, r, y):
			var x0 := run.x * T
			var x1 := (run.y + 1) * T
			var x := x0 + (14.0 if back else 30.0)
			while x < x1 - 8.0:
				var n := RealmTiles.variant(Vector2i(int(x), y), 97)
				var foot := Vector2(x, (y + 0.72) * T + n % 9)
				if b.has("pool") and b.pool.has_point(Vector2i((foot / T).floor())):
					x += 40.0
					continue
				var end := world.walkable(Vector2i(run.x - 1, y)) and x < x0 + 40.0 or world.walkable(Vector2i(run.y + 1, y)) and x > x1 - 50.0
				var name := _pick(world, b, foot, n, last, end and r.size.x > r.size.y)
				last = [last[1], name]
				var s := _size(name)
				_piece(out, name, foot, _anchor(name), Vector2i((foot / T).floor()), b.kind)
				x += s.x * STEP if r.size.x > 2 else 40.0
			x = x0 + (20.0 if back else 34.0)
			while x < x1 - 12.0:                            # the undergrowth between the trunks
				var n := RealmTiles.variant(Vector2i(int(x), y + 50), 97)
				if b.kind != "forest" and n % 5 < 2:         # in clumps
					x += 30.0
					continue
				var bush: String = b.brush[n % b.brush.size()]
				_piece(out, bush, Vector2(x, (y + 0.93) * T - (n % 9 if b.kind != "forest" else 0)), _anchor(bush), Vector2i(int(x / T), y), b.kind)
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


## Does the picture `name` with its top left corner at `at` cover a Mine, a chest, a person or a sign (by its painted pixels)?
static func _covers(world: WorldMap, name: String, at: Vector2, turned: bool) -> bool:
	var s := _size(name)
	var bits := SeeThrough._bits(RealmProps.texture(name))
	var a := Vector2i((at / T).floor())
	for y in range(a.y, int((at.y + s.y) / T) + 1):
		for x in range(a.x, int((at.x + s.x) / T) + 1):
			if world.at(Vector2i(x, y)) in KEEP_CLEAR or Vector2i(x, y) in KEEP_SQUARES:
				for q in [Vector2(16, 16), Vector2(6, 14), Vector2(26, 14)] + ([Vector2(4, 29), Vector2(16, 29), Vector2(28, 29)] if world.at(Vector2i(x, y)) == "T" else []):
					var p := Vector2i(Vector2(x, y) * T + q - at)
					if turned:
						p.x = int(s.x) - 1 - p.x
					if Rect2i(Vector2i.ZERO, Vector2i(s)).has_point(p) and bits.get_bitv(p):
						return true
	return false


static func _hides(world: WorldMap, name: String, foot: Vector2, roads_too: bool) -> bool:
	var art := Rect2(foot - _anchor(name), _size(name)).grow(-6)
	var a := Vector2i((art.position / T).floor())
	for y in range(a.y, int(foot.y / T) + 1):
		for x in range(a.x - 1, int(art.end.x / T) + 2):
			var ch := world.at(Vector2i(x, y))
			if ch in KEEP_CLEAR or Vector2i(x, y) in KEEP_SQUARES:
				var wide := 1.3 if ch in "MS" else 0.5          # a Mine's mouth is wider and taller than its square
				if art.intersects(Rect2((x + 0.5 - wide) * T, (y - (1.5 if ch in "MS" else 0.5)) * T, wide * 2 * T, (2.5 if ch in "MS" else 1.5) * T)):
					return true
			elif ch in "RYO" and not roads_too and art.has_point((Vector2(x, y) + Vector2(0.5, 0.5)) * T):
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
	var laid := 0
	for run in _runs(world, r, r.position.y):
		var end := (run.y + 1) * T
		if b.has("fall"):
			end = minf(end, b.fall.position.x * T)
		laid = _faces(world, b, out, run.x * T, end, lip, laid, func(x0: float, x1: float): return lip + (FOOT_WIDE if _wide(world, x0, x1, r.end.y) else FOOT))
		if b.has("end") and b.has("fall") and end == b.fall.position.x * T:      # broken rock beside the falls
			_stone(world, b, out, b.end, end - 16.0, lip + 1.0, func(_a: float, _b: float): return lip + FOOT)
		_row_of(world, out, b.banks, run.x * T, end, near, func(n: int): return 11.0, -120.0, "bank")
	if b.has("planks"):
		for y in 2:
			var s := _size(b.planks)
			_piece(out, b.planks, Vector2((b.planks_at + 0.5) * T, lip - 26.0), Vector2(s.x / 2.0, -26.0 - y * T), Vector2i(b.planks_at, r.position.y + y), "bridge")


## Is the river wider than its two rows all the way from x0 to x1 (px)?
static func _wide(world: WorldMap, x0: float, x1: float, y: int) -> bool:
	for x in range(int(x0 / T), int((x1 - 1.0) / T) + 1):
		if of(world, Vector2i(x, y)).is_empty():
			return false
	return true


## A rock wall from x to `end` (px): the `faces` in their order (`laid`: how many stand already), a pillar or a crag over every joint,
## fallen blocks in the water. `foot` says where the foot of the piece from x0 to x1 is; they sort at `line`. Returns the new `laid`.
static func _faces(world: WorldMap, b: Dictionary, out: Array[Dictionary], x: float, end: float, line: float, laid: int, foot: Callable) -> int:
	var joints: Array = b.get("pillars", b.tall if b.has("tall") else [])
	var from := x
	var before := ""
	while x < end - 4.0:
		var name: String = b.faces[laid % b.faces.size()]
		for k in b.faces.size():                            # one that isn't wider than the whole wall
			if _size(name).x > end - from:
				name = b.faces[(laid + k) % b.faces.size()]
		var turned := false
		var clear: bool = b.kind != "ridge" or b.has("low_face")
		if b.has("low_face") and _size(b.low_face).x <= end - from:
			name = b.low_face
		for k in b.faces.size() * 2:                        # nor one that stands in front of a chest or a Mine: turn it, or take the next
			var next: String = b.faces[(laid + k / 2) % b.faces.size()]
			var w := _size(next).x
			var x0 := minf(x, end - w)
			if next != before and w <= end - from and not _covers(world, next, Vector2(x0, foot.call(x0, x0 + w) - _anchor(next).y), k % 2 == 1):
				name = next
				turned = k % 2 == 1
				clear = true
				break
		var s := _size(name)
		if s.x > end - from + 24.0 or (b.kind == "ridge" and name == before) or not clear:      # too short for any, or for another one: crags alone
			var n := maxi(1, roundi((end - x) / b.get("crag", 52.0)))
			for k in n:
				_stone(world, b, out, joints[(laid + k) % joints.size()], x + (k + 0.5) * (end - x) / n, line + 1.0 + k % 2, foot)
			return laid + 1
		var left := minf(x, end - s.x)
		var at := foot.call(left, left + s.x) as float
		_piece(out, name, Vector2(left + s.x / 2.0, line), Vector2(s.x / 2.0, line - at + _anchor(name).y), Vector2i(int((left + s.x / 2.0) / T), int((line - 1.0) / T) if b.kind == "ridge" else int(line / T)), b.kind)
		out[-1]["turned"] = turned
		before = name
		for c: Vector2i in b.get("springs", []):
			if c.y == int(line / T) + 1 and (c.x + 0.5) * T > left + 30.0 and (c.x + 0.5) * T < left + s.x - 30.0:
				out[-1]["springs"] = out[-1].get("springs", []) + [(c.x + 0.5) * T - left - s.x / 2.0]
		if x > from:
			_stone(world, b, out, joints[laid % joints.size()], left + 12.0, line + 1.0, foot)
			out[-1]["turned"] = laid % 2 == 0
		for k in (2 if b.has("blocks") else 0):
			var n := RealmTiles.variant(Vector2i(int(left), k), 97)
			var bx := left + s.x * (0.22 + 0.5 * k) + n % 40
			if bx < end - 30.0:
				var block: String = b.blocks[(n + k) % b.blocks.size()]
				_piece(out, block, Vector2(bx, line + 2.0), Vector2(_size(block).x / 2.0, 2.0 + _size(block).y - (foot.call(bx - 40.0, bx + 40.0) - line) - 5.0 - n % 5), Vector2i(int(bx / T), int(line / T)), "block")
		laid += 1
		if left + s.x >= end - 1.0:
			break
		x = left + s.x - 26.0
	return laid


## `name`, or another of the border's pieces when it would hide something at this foot, or stands just behind its twin.
static func _fits(world: WorldMap, b: Dictionary, name: String, at: Vector2, before: String) -> String:
	for other: String in [name] + b.tall:
		if other != before and not _hides(world, other, at, false):
			return other
	return b.low[0]


static func _stone(world: WorldMap, b: Dictionary, out: Array[Dictionary], name: String, x: float, line: float, foot: Callable) -> void:
	if b.has("low"):
		name = _fits(world, b, name, Vector2(x, line + 11.0), "")
		if KEEP_SQUARES.any(func(c): return absf((c.x + 0.5) * T - x) < 60.0 and line > c.y * T and line < (c.y + 4) * T):
			return
	for c: Vector2i in world.gates:                       # the gap in the range stays in sight
		if c.y == int((line - 2.0) / T) and absf((c.x + 0.5) * T - x) < _size(name).x / 2.0 + 12.0:
			x = (c.x + 0.5) * T + signf(x - (c.x + 0.5) * T) * (_size(name).x / 2.0 + 12.0)
	var at := foot.call(x - 30.0, x + 30.0) as float
	_piece(out, name, Vector2(x, line), Vector2(_anchor(name).x, line - at + _anchor(name).y - 3.0), Vector2i(int(x / T), int((line - 2.0) / T) if b.kind == "ridge" else int(line / T)), b.kind)
	out[-1]["turned"] = int(x / 41.0) % 2 == 1 and b.has("crag")


## Raised rock that runs east-west: a wall of faces along its south edge, wherever that is.
static func _cliffs(world: WorldMap, b: Dictionary, r: Rect2i, out: Array[Dictionary]) -> void:
	var laid := 0
	var x := r.position.x
	while x < r.end.x:
		var y := _bottom(world, r, x)
		var x1 := x
		while x1 < r.end.x and _bottom(world, r, x1) == y:
			x1 += 1
		if y >= 0:
			var line := (y + 1) * T - 3.0
			laid = _faces(world, b, out, x * T, (x1 - int(Vector2i(x1 - 1, y - 2) in KEEP_SQUARES)) * T, line, laid, func(_a: float, _b: float): return line + 11.0)
		x = x1


## The lowest of the border's squares in column x of r, or -1.
static func _bottom(world: WorldMap, r: Rect2i, x: int) -> int:
	for y in range(r.end.y - 1, r.position.y - 1, -1):
		if not of(world, Vector2i(x, y)).is_empty():
			return y
	return -1


## A border that runs north-south: pieces one behind the other, seen end on. Beside a pass the first one is low and stands a
## little back, so the way through stays in sight.
static func _spine(world: WorldMap, b: Dictionary, r: Rect2i, out: Array[Dictionary]) -> void:
	var k := 0
	var before := ""
	var turn := false
	var from := -1
	for y in range(r.position.y, r.end.y + 1):
		var on := y < r.end.y and not _runs(world, r, y).is_empty()
		if on and from < 0:
			from = y
		if on or from < 0:
			continue
		var foot := from * T + (52.0 if world.at(Vector2i(r.position.x, from - 1)) != "X" else 26.0)
		while true:
			var last := foot > y * T - 34.0
			foot = minf(foot, y * T - 5.0)
			var runs := _runs(world, r, int((foot - 1.0) / T))
			var mid: float = b.get("axis", (runs[0].x + runs[0].y + 1) / 2.0) * T
			var n := RealmTiles.variant(Vector2i(int(mid), int(foot)), 97)
			var at := Vector2(mid + (n % 15 - 7 if not b.has("step") else n % 5 - 2), foot)
			var name: String = b.tall[k % b.tall.size()]
			if b.has("among") and k % 2 == 1 and at.y < b.among_to * T:
				name = b.among[(k / 2) % b.among.size()]
			elif b.has("ruins") and k % 4 == 2 and at.y > b.among_to * T:
				name = b.ruins[0]
			name = _fits(world, b, name, at, before)
			_piece(out, name, at, _anchor(name), Vector2i((at / T).floor()), b.kind)
			turn = not turn if name == before else n % 2 == 0
			out[-1]["turned"] = turn
			before = name
			for side: float in ([-1.0, 1.0] if b.has("brush") else []):      # reeds at its feet
				var reed: String = b.brush[(n + int(side)) % b.brush.size()]
				_piece(out, reed, Vector2(mid + side * (19.0 + n % 7), minf(foot + 3.0 + side * 2.0, y * T - 1.0)), _anchor(reed), Vector2i((at / T).floor()), "brush")
			if last:
				break
			foot += b.get("step", 37.0) + n % 7
			k += 1
		k += 1
		from = -1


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
		var rise: float = s.y - up.call(n)
		if kind == "bank" and not world.walkable(Vector2i(int((left + s.x / 2.0) / T), int(y / T))):
			x = left + s.x
			continue                                        # the river widens here: no bank
		_piece(out, name, Vector2(left + s.x / 2.0, y), Vector2(s.x / 2.0, rise), Vector2i(int((left + s.x / 2.0) / T), int(y / T) - 1), kind)
		if left + s.x >= end - 1.0:
			return
		x = left + s.x - over
