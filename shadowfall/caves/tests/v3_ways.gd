class_name V3Ways
extends V3Moves
## The robot's head with a second eye, for tests: each time the way on is shut and it looks for what to do, every
## square it could get to now is checked from the other side. `traps`: squares with no way back to where the robot is
## and none to a way out. `chests`: those it could have opened (and come back from).

var traps := {}                                  # square -> what the robot was about to do
var chests := {}
var lowest := 999                                # the highest row (smallest number) and furthest columns he could get to
var looks := 0
var been_to := {}


static func on(b: CaveRobot) -> V3Ways:
	var w := V3Ways.new(b)
	b.v3 = w
	return w


func open_way() -> bool:
	look()
	return await super()


func look() -> void:
	if not is_instance_valid(cave) or bot._done():
		return
	looks += 1
	_lands.clear()
	var from := bot.here()
	var back := {}                                 # square -> the squares it is reached from
	var seen := {from: true}
	var q := [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for m in moves(c):
			back.get_or_add(m[1], []).append(c)
			if not seen.has(m[1]):
				seen[m[1]] = true
				q.append(m[1])
	var good := {from: true}
	q = [from]
	for c in seen:
		if cave.letter(c) == "E" and not good.has(c):
			good[c] = true
			q.append(c)
	while not q.is_empty():
		for c in back.get(q.pop_back(), []):
			if not good.has(c):
				good[c] = true
				q.append(c)
	been_to.merge(seen)
	for c in good:                                 # a square he goes on from now was no trap before
		traps.erase(c)
	for c in seen:
		lowest = mini(lowest, c.y)
		if not good.has(c):
			traps[c] = "at %s, look %d" % [from, looks]
		elif cave.letter(c) == "C" or cave.letter(c + Vector2i.LEFT) == "C" or cave.letter(c + Vector2i.RIGHT) == "C":
			for d in [0, -1, 1]:
				if cave.letter(c + Vector2i(d, 0)) == "C":
					chests[c + Vector2i(d, 0)] = true
