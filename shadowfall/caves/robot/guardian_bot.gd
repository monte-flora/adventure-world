class_name GuardianBot
extends RefCounted
## Fights a guardian by pressing the Hero's buttons, a frame at a time, from what a player sees: what he is doing, where he
## is, which caps burn. This half is every guardian's; `think` is the plan against Vargoth.
##   var bot := GuardianBot.new(cave, {"site": "east"}); var won: bool = await bot.run(test_case)
## site: west (the roots) | east (the brackets).  light: cap | lantern | none (never lights anything).
## patience: it gives up after this many frames with no blow given (3600, 60 s).
## hands: a KidHands: it then sees everything a quarter second late, and presses late and wobbly.

const T := 32.0

var cave: CaveV3
var h: HeroSide
var g: Vargoth
var site := "west"
var light := "cap"
var hands: KidHands
var seen: Array = []                             # what he did in the last frames, newest last
var late := 0
var frames := 0
var patience := 3600
var stalled := false
var hits := 0                                    # what the bot took and gave
var given := 0
var rushes := 0
var _hearts := 0
var _hp := 0
var _losses := 0
var _was := ""


func _init(c: CaveV3, how := {}) -> void:
	cave = c
	h = c.hero
	g = c.guardian
	_losses = g.losses()
	h.set_meta("test", true)
	site = how.get("site", "west")
	light = how.get("light", "cap")
	hands = how.get("hands", null)
	patience = how.get("patience", patience)
	if hands and hands.is_kid():
		hands.attach(h, c)
		late = 15


## Until the Stone is in hand (true), or he is knocked out, or it takes too long.
func run(tc, longest := 18000) -> bool:
	_hearts = Game.hearts
	_hp = g.hp
	var blow := frames
	var blows := given
	while frames < longest:
		if not is_instance_valid(cave) or cave.leaving:
			return false
		if g._stone_gone():
			_still()
			return true
		if watch():
			_still()
			return false
		if given > blows:
			blow = frames
			blows = given
		elif frames - blow >= patience:
			stalled = true
			break
		think()
		await tc.physics_frames(1)
	_still()
	return false


## Counts. True when the last heart went.
func watch() -> bool:
	frames += 1
	seen.append([g.state, g.t, g.x])
	if seen.size() > late + 1:
		seen.pop_front()
	if g.hp < _hp:
		given += 1
	_hp = g.hp
	if g.state == "rush" and _was != "rush":
		rushes += 1
	_was = g.state
	var out: bool = g.losses() > _losses
	_losses = g.losses()
	if Game.hearts < _hearts or out:
		hits += 1
	_hearts = Game.hearts
	return out


func _still() -> void:
	h.ix = 0.0
	h.iy = 0.0
	h.jump_held = false
	h.tool_held = false
	Input.action_release("heal")


# ---------------------------------------------------------------- hands and feet

func hx() -> float:
	return h.position.x / T


func walk_to(x: float) -> bool:
	var d := x - hx()
	h.ix = clampf(d * 4.0, -1.0, 1.0) if absf(d) > 0.06 else 0.0
	return absf(d) <= 0.1


func jump() -> void:
	h.jump_pressed = true
	h.jump_held = true


## Up the roots from under them, and hang there.
func up_the_roots(to := 3.3) -> void:
	if h.state == HeroSide.CLIMB:
		h.jump_held = false
		h.ix = 0.0
		h.iy = -1.0 if g.hero_up() < to else 0.0
	elif h.is_on_floor():
		if walk_to(clampf(hx(), 7.4, 8.6)) and h.raised == 0.0:
			h.iy = -1.0
			jump()
	else:
		h.iy = -1.0


## The low bracket, then the high one.
func up_the_brackets() -> void:
	var up := g.hero_up()
	if up > 3.5 and h.is_on_floor():
		h.jump_held = false
		walk_to(14.3)
	elif h.is_on_floor():
		if up > 1.0:
			h.ix = -1.0
			jump()
		elif walk_to(clampf(hx(), 15.3, 16.6)) and h.raised == 0.0:
			jump()
	else:
		h.ix = clampf((14.3 - hx()) * 3.0, -1.0, 0.0) if up > 2.02 and h.velocity.y > -14.0 * T and (_from_low or up > 2.8) else 0.0
	_from_low = up > 1.5 and up < 2.2 and h.is_on_floor() or (_from_low and not h.is_on_floor())


var _from_low := false


func come_down() -> void:
	h.jump_held = false
	h.ix = 0.0
	h.iy = 1.0 if h.state == HeroSide.CLIMB else 0.0


## The sword at his nearest end, once the roots have drawn back.
func strike() -> void:
	var side := signf(g.x - hx())
	var reach := absf(g.x - hx()) - 2.0 - 0.375
	h.ix = side if reach > 0.9 or h.facing != int(side) else 0.0
	if g.open >= 1.0 and reach < 1.3 and h.facing == int(side) and h.attack_t < 0:
		h.attack_pressed = true


# ---------------------------------------------------------------- the plan against Vargoth

func think() -> void:
	h.iy = 0.0
	h.ix = 0.0
	h.tool_held = false
	Input.action_release("heal")
	var now: Array = seen[0]
	var up: Callable = up_the_roots if site == "west" else up_the_brackets
	var wait := 8.0 if site == "west" else 15.35
	var cap: V3Light.Cap = cave.caps[0 if site == "west" else 1]
	match now[0]:
		"mound", "rise":
			come_down()
			if walk_to(wait) and now[0] == "rise":
				_light(cap, 560)
		"rest":
			if h.state == HeroSide.CLIMB:
				come_down()
			elif walk_to(wait) and h.is_on_floor():
				_light(cap, 330)
		"rush_tell":
			up.call()
		"rush":
			if light == "lantern" and site == "west" and h.state == HeroSide.CLIMB:
				h.ix = 1.0 if hx() < 8.6 else 0.0           # to their far edge: down as soon as he has passed
				h.iy = 1.0 if g.x + 1.6 < hx() - 0.3 else (-1.0 if g.hero_up() < 3.12 else 0.0)
				h.jump_held = false
			else:
				up.call()
		"spent":
			_attack_him()
		"thorn_tell":
			if site == "west":
				up.call()
			else:
				walk_to(g.x + 0.4)                          # out from under them, to his side
		"thorns":
			if now[1] < (22 if site == "west" else 1):       # the roots reach down into them: stay up till they sink
				up.call()
			elif g.t <= Vargoth.THORNS and h.state != HeroSide.CLIMB and absf(g.hero_x() - g.thorns) < 2.6 and g.hero_up() < 1.9 and site == "west":
				h.ix = 1.0
			else:
				_attack_him()
		"turn", "home", "flinch", "sweep_tell", "sweep", "sweep_rest", "bellow_tell", "bellow":
			_keep_off(up, wait, cap)
		"kneel":
			if h.state == HeroSide.CLIMB:
				come_down()
			elif walk_to(19.6):
				h.tool_held = true
		"stand", "fall":
			pass
		"fallen":
			if g.stone < 0:
				walk_to(13.5)


## The lantern up until the cap has this much left. (`none` never does.)
func _light(cap: V3Light.Cap, least: int) -> void:
	if light == "cap" and (cap.left < least or (h.raised > 0.0 and cap.left < 650)):
		h.tool_held = true


func _attack_him() -> void:
	if h.state == HeroSide.CLIMB:
		come_down()
	elif site == "east" and g.hero_up() > 3.0 and h.is_on_floor():
		h.ix = 1.0                                       # off the high bracket, on to the low one
	elif light == "lantern" and g.open < 1.0:
		h.tool_held = h.is_on_floor()
	else:
		strike()


## He goes home through you: up and out of his way, or through him to where he has been.
func _keep_off(up: Callable, wait: float, cap: V3Light.Cap) -> void:
	var bats := cave.roosts.any(func(b): return b.state in [V3Light.Roost.STIR, V3Light.Roost.FLY])
	var passed: bool = hx() < g.x - 0.8
	if g.state.begins_with("sweep") and not passed and h.state != HeroSide.CLIMB:
		if g.state == "sweep_tell" and g.t >= g.warn(Vargoth.SWEEP_TELL) - 14 and h.is_on_floor():
			jump()
		return
	if site == "west":
		if bats or g.state in ["bellow_tell", "bellow"] or (g.x < hx() + 3.0 and not passed):
			up.call()
			return
	elif not passed:
		walk_to(g.x - 2.0)
		return
	elif bats and g.state == "bellow":
		pass
	if h.state == HeroSide.CLIMB:
		if g.x > hx() + 1.0:
			come_down()
		return
	if site == "east" and g.x < wait + 1.5:                 # behind him, until he is well past
		walk_to(g.x - 2.6)
		return
	if walk_to(wait) and h.is_on_floor():
		if Vitals.lumen_charges() > 0 and Game.hearts < Game.max_hearts and h.raised == 0.0 and g.state != "bellow":
			Input.action_press("heal")
		else:
			_light(cap, 480)
