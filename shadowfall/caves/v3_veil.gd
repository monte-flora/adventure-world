class_name V3Veil
extends RefCounted
## The rooms of an area, and which he has been in: the map shows those (ui/cave_map.gd), and foes in the others wait.
## Nothing is drawn: thick rock hides the next room, and the camera keeps off it (CaveV3._frame). An area's header:
##   room: The Warp, 34-47, 24-63              its columns and rows; rooms may overlap (a landing he jumps for is in both)
##   room: The Well, 10-20, 5-60, seen         meant to be seen from afar: its foes never wait
## The rooms he has been in: Game.flags["seen:" + file] = {"0": true, ...}.

var cave                                         # CaveV3
var rooms: Array = []                            # {name, box, seen}
var been := {}                                   # room -> true
var _last := Vector2i(-99, -99)


## The rooms of a cave whose file names them, else null.
static func make(c) -> V3Veil:
	var found := rooms_of(c.level)
	if found.is_empty():
		return null
	var v := V3Veil.new()
	v.cave = c
	v.rooms = found
	var known: Dictionary = Game.flags.get("seen:" + c.file, {})
	for i in found.size():
		if found[i].seen or known.has(str(i)):
			v.been[i] = true
	return v


static func rooms_of(lf: LevelFile) -> Array:
	var out := []
	for line in lf.all("room"):
		var p := line.split(",")
		if p.size() < 3:
			continue
		var x := p[1].split_floats("-")
		var y := p[2].split_floats("-")
		out.append({"name": p[0].strip_edges(), "box": Rect2i(int(x[0]), int(y[0]), int(x[1] - x[0]) + 1, int(y[1] - y[0]) + 1),
			"seen": p.size() > 3 and p[3].strip_edges() == "seen"})
	return out


## Is this square in a room he has not been in?
func hides(c: Vector2i) -> bool:
	var new := false
	for i in rooms.size():
		if rooms[i].box.has_point(c):
			if been.has(i):
				return false
			new = true
	return new


## Once a physics frame: the rooms he is in.
func step() -> void:
	var c: Vector2i = cave.cell_of(cave.hero.position)
	if c == _last:
		return
	_last = c
	for i in rooms.size():
		if rooms[i].box.has_point(c):
			been[i] = true
			_note(i)


## He has stood in it: it is on his map.
func _note(i: int) -> void:
	if cave.file != "":
		var known: Dictionary = Game.flags.get("seen:" + cave.file, {})
		known[str(i)] = true
		Game.flags["seen:" + cave.file] = known
