class_name PlayRobot
extends CaveRobot
## The playtester's cave player: CaveRobot (it only presses the Hero's buttons), plus
##   - a castle level's goal: the key (K) or lever (L), then the door (D), instead of the diamond and E
##   - the kid's thinking pause before each move and late start after a trap goes quiet (KidHands)
##   - a player's sense: kills what walks at him before he moves on, jumps arrows
##   - giving up: the runner sets gave_up and every move stops

var hands: KidHands
var gave_up := false
var castle := false                  # a castle level (boss scene): K/L then D
var _last_kind := ""
var _planned_at := Vector2i.ZERO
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


## A player thinks before a new kind of move, not at every step of a run, and deals with what comes
## at him first.
func do_move(kind: String, t: Vector2i) -> void:
	await _defend()
	if _done() or (here() != _planned_at and h.state == HeroSide.NORMAL):
		return                                      # pushed off the plan: plan again
	var run_on := kind == "walk" and _last_kind == "walk"
	_last_kind = kind
	var think := 0 if run_on else hands.react_frames()
	if think > 0:
		h.ix = 0.0
		await _frames(think)
		if _done():
			return
	await super(kind, t)


## In the middle of a long push too.
func _on_guard() -> void:
	await _defend()


func route(goals: Array) -> Array:
	_planned_at = here()
	return super(goals)


## Stand and deal with a foe or an arrow coming at you: strike what is in reach, jump an arrow.
func _defend() -> void:
	for i in 240:
		if _done() or h.state != HeroSide.NORMAL or not h.is_on_floor() or _l(here() + Vector2i.DOWN) == "-":
			return
		var foe = _threat()
		if foe == null:
			return
		h.ix = 0.0
		var to: Vector2 = foe.position - h.position
		if foe is CaveMonster.Arrow:
			if absf(to.x) < 2.2 * T:
				h.jump_pressed = true
				h.jump_held = true
				for k in 40:
					await _frames()
					if _done() or (k > 4 and h.is_on_floor()):
						break
				h.jump_held = false
				if _done():
					return
		else:
			h.facing = 1 if to.x > 0.0 else -1
			var up := to.y < -T and absf(to.x) < 0.9 * T
			if up or absf(to.x) < h.reach() + 14.0:
				h.iy = -1.0 if up else 0.0
				h.attack_pressed = true
				await _frames(2)
				if _done():
					return
				h.iy = 0.0
		await _frames()


## The nearest thing that comes at you on your own level: a zombie, a dropped spider or an Ember Skull
## within 3 squares, a skeleton in sword reach, or an arrow flying at you.
func _threat():
	var best = null
	var near := INF
	for m in cave.monsters.get_children():
		if m.is_queued_for_deletion():
			continue
		var to: Vector2 = m.position - h.position
		var d := absf(to.x)
		if m is CaveMonster.Arrow:
			if m.reflected or absf(to.y) > 24.0 or d > 5.0 * T or m.velocity.x * to.x > 0.0:
				continue
		elif m is CaveMonster:
			var reach := 1.8 * T if m.kind == "k" else 3.2 * T
			if d > reach or absf(to.y) > (2.0 * T if m.kind == "c" else 0.9 * T) or (m.kind == "x" and not m.dropping):
				continue
			if m.kind == "c" and m.cool > 0:
				continue
		if d < near and _open_between(m.position):
			near = d
			best = m
	return best


func _open_between(p: Vector2) -> bool:
	var a := here()
	var b := cave.cell_of(p)
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		if CaveTiles.is_solid(_l(Vector2i(x, a.y))):
			return false
	return true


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
