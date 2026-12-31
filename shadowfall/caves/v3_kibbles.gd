class_name V3Kibbles
extends RefCounted
## `U`: a pair of ore kibbles on ropes. A block of `U`, 2 wide, is the travel of one kibble's floor; two blocks side by
## side that share one row are a pair, and both kibbles start in that row, level with the floor. They never move for a
## man. A boulder on the far one (the wooden one, whose run goes down) sinks it to the end of its run, and the near one
## (the iron one) rises as far, with whoever stands on it. Then they stay, and the near one's tail rope can be climbed.

const T := 32.0
const SPEED := 2.0 * T                           # px a second
const WIDE := 2.0 * T
enum { REST, MOVING, DONE }

var cave                                         # CaveV3
var near: V3Props.Shelf
var far: V3Props.Shelf
var near_x := 0                                  # their left columns
var far_x := 0
var row := 0                                     # the floor row both start in
var travel := 0
var state := REST
var moved := 0.0
var load: V3Props.Boulder
var top := 0                                     # the lowest rock over them: the sheaves hang from it
var rim: CollisionShape2D                        # the near tub's side toward the stone, while it goes: he can jump it, not stumble over it
var settle := 0.0                                # px the kibble he stands on gives: a creak, no more
var _creaked := false


## Every pair of a cave. What is wrong with its `U` goes into `bad` (tests read it).
static func find(c, bad: PackedStringArray) -> Array:
	var blocks := []
	var lf: LevelFile = c.level
	for y in lf.height:
		for x in lf.width:
			if lf.at(x, y) != "U" or lf.at(x, y - 1) == "U" or posmod(_run_start(lf, x, y) - x, 2) == 1:
				continue
			var n := 0
			while lf.at(x, y + n) == "U":
				n += 1
			if lf.at(x + 1, y) != "U":
				bad.append("the U at (%d, %d) is not 2 wide" % [x, y])
			blocks.append(Rect2i(x, y, 2, n))
	# the shared row is 4 wide, so the block that goes down begins under its partner's side
	var out := []
	var used := {}
	for a: Rect2i in blocks:
		for b: Rect2i in blocks:
			if a == b or used.has(a) or used.has(b) or absi(a.position.x - b.position.x) != 2 or a.end.y - 1 != b.position.y:
				continue
			used[a] = true
			used[b] = true
			if a.size.y != b.size.y:
				bad.append("the U pair at (%d, %d) is not equal: %d and %d" % [a.position.x, b.position.y, a.size.y, b.size.y])
				continue
			var k := V3Kibbles.new()
			k._setup(c, a, b)
			out.append(k)
	for b in blocks:
		if not used.has(b):
			bad.append("the U at (%d, %d) has no partner" % [b.position.x, b.position.y])
	return out


static func _run_start(lf: LevelFile, x: int, y: int) -> int:
	while lf.at(x - 1, y) == "U":
		x -= 1
	return x


func _setup(c, up: Rect2i, down: Rect2i) -> void:
	cave = c
	near_x = up.position.x
	far_x = down.position.x
	row = down.position.y
	travel = up.size.y - 1
	top = up.position.y
	while not cave.solid(cave.level.at(near_x, top)) and top > 0:
		top -= 1
	near = _floor_at(near_x)
	far = _floor_at(far_x)
	rim = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(4, 22)
	rim.shape = r
	rim.position = Vector2(2.0 if far_x < near_x else WIDE - 2.0, -11.0)
	rim.disabled = true
	near.add_child(rim)


func _floor_at(x: int) -> V3Props.Shelf:
	var s := V3Props.Shelf.new()
	s.shape_it(WIDE)
	s.position = Vector2(x * T, row * T)
	cave.props.add_child(s)
	return s


## The floor of a kibble at rest is in this square.
func in_square(c: Vector2i) -> bool:
	if state == MOVING:
		return false
	var by := travel if state == DONE else 0
	return (c.y == row - by and (c.x == near_x or c.x == near_x + 1)) or (c.y == row + by and (c.x == far_x or c.x == far_x + 1))


## The square of the far kibble that a stone pushed off the near one stops in.
func inner() -> Vector2i:
	return Vector2i(far_x + (1 if near_x > far_x else 0), row - 1)


func tick() -> void:
	match state:
		REST:
			for b in cave.boulders:
				var r: Rect2 = b.rect()
				if not b.falling() and absf(r.end.y - far.position.y) < 3.0 and r.position.x >= far.position.x and r.end.x <= far.position.x + WIDE:
					load = b
					state = MOVING
					rim.set_deferred("disabled", false)
					cave.creak(far.position + Vector2(T, 4), 8)
					Audio.play_sfx("stone", 0.6)
					return
			var on: bool = near.holds(cave.hero) or far.holds(cave.hero)
			settle = move_toward(settle, 2.0 if on else 0.0, 0.25)
			if on and not _creaked:
				Audio.play_sfx("land", 0.5)
				cave.creak(cave.hero.position + Vector2(0, 24), 3)
			_creaked = on
		MOVING:
			settle = 0.0
			var by := minf(SPEED / 60.0, travel * T - moved)
			if near.holds(cave.hero):
				cave.hero.position.y -= by
			elif far.holds(cave.hero):
				cave.hero.position.y += by
			moved += by
			_place()
			if fmod(moved, T / 2.0) < by:
				Audio.play_sfx("land", 1.5)
			if moved >= travel * T:
				_stop()


func _place() -> void:
	near.position.y = row * T - moved
	far.position.y = row * T + moved
	if is_instance_valid(load):
		load.position.x = move_toward(load.position.x, inner().x * T + T / 2.0, 0.5)
		load.position.y = far.position.y - load.SIZE.y / 2.0


func _stop() -> void:
	state = DONE
	rim.set_deferred("disabled", true)
	for y in range(row - travel, row + 1):           # its tail rope
		cave.set_letter(Vector2i(near_x, y), "H")
	Audio.play_sfx("stone", 0.8)
	cave.juice.shake.add(2, 8)
	cave.juice.dust(Vector2((near_x + 1) * T, (top + 1) * T), 10)


## "Back to the last niche": the boulders are where they were, so these are too.
func rewind() -> void:
	if state == DONE:
		for y in range(row - travel, row + 1):
			cave.set_letter(Vector2i(near_x, y), ".")
	state = REST
	rim.set_deferred("disabled", true)
	moved = 0.0
	load = null
	_place()
