class_name PlayRobot
extends CaveRobot
## The playtester's cave player: CaveRobot (it only presses the Hero's buttons), plus
##   - a castle level's goal: the key (K) or lever (L), then the door (D), instead of the diamond and E
##   - the kid's thinking pause before each move and late start after a trap goes quiet (KidHands)
##   - giving up: the runner sets gave_up and every move stops

var hands: KidHands
var gave_up := false
var castle := false                  # a castle level (boss scene): K/L then D
var boss: Node                        # the boss screen, for its has_key / door


func _init(c: CaveScene, k: KidHands, castle_level := false, boss_screen: Node = null) -> void:
	super(c)
	hands = k
	castle = castle_level
	boss = boss_screen


func _done() -> bool:
	return gave_up or super() or (castle and boss != null and is_instance_valid(boss) and boss.door_open_t >= 0.0)


func _wait_trap_safe() -> void:
	await super()
	var late := hands.react_frames()               # a kid sees it go quiet, then sets off
	if late > 0:
		await _frames(late)


func do_move(kind: String, t: Vector2i) -> void:
	var think := hands.react_frames()
	if think > 0:
		h.ix = 0.0
		await _frames(think)
		if _done():
			return
	await super(kind, t)


## The castle: get the key (stand on K) or pull the lever (L), then walk into the door (D).
func _castle_goals() -> Array:
	if not boss.has_key:
		if not boss.key_cells.is_empty():
			return ["on", boss.key_cells.filter(func(c): return standable(c))]
		return ["use", _goals_next_to("L")]
	return ["on", _goals_on("D")]


## Run the level. Returns true once it is beaten (cave: diamond + out; castle: through the door).
func run(tc, max_moves := 400) -> bool:
	if not castle:
		return await super(tc, max_moves)
	_tc = tc
	await _frames(20)
	var stuck := 0
	for n in max_moves:
		if _done():
			break
		var g := _castle_goals()
		_dig_ok = false
		var path := route(g[1])
		if path.is_empty():
			_dig_ok = true
			path = route(g[1])
		if here() in g[1]:
			if g[0] == "use":
				await _use("L")
			else:
				await _frames(10)
			stuck += 1
			if stuck > 8:
				log.append("at the goal, nothing happens")
				return false
			continue
		if path.is_empty():
			log.append("no route from %s" % str(here()))
			stuck += 3
			if stuck > 12:
				return false
			await _frames(60)
			continue
		var before := here()
		var m: Array = path[0]
		log.append("%s %s>%s" % [str(before), m[0], str(m[1])])
		if log.size() > 60:
			log = log.slice(log.size() - 60)
		await do_move(m[0], m[1])
		if _done():
			break
		stuck = stuck + 1 if here() == before else 0
		if stuck > 6:
			await _clear_ahead(1.0 if m[1].x > before.x else -1.0)
		if stuck > 12:
			log.append("stuck at %s" % str(here()))
			return false
	return boss != null and is_instance_valid(boss) and boss.door_open_t >= 0.0
