class_name V3Flyer
extends V3Foe
## The sexton (`f`): a burying beetle that hangs over a drop. It shoves, it never wounds. It starts on him only while
## he stands, hangs or floats, and it flies at where he WAS when the whine began: to move is the first answer, the
## sword the second, to let it pass the third. A raised lantern draws it in and holds it. Dead for the visit.

enum {HOVER, NOTICE, TELL, DART, DAZE, RETURN, CIRCLE}

const SEES := 5.5 * T
const LURED := 5.0 * T                           # the raised lantern brings it from here
const NOTICE_LONG := 20
const TELL_LONG := 42
const BACK := 8.0                                # px it draws back in the whine
const DART_LONG := 46
const DART_SPEED := 9.0 * T
const PAST := 1.5 * T                            # it overshoots him by this
const DART_FAR := 7.0 * T
const DAZE_LONG := 50
const FEET := 21.0                               # px from its middle down to its hanging feet: dazed over a floor it stands on them
const HOME_SPEED := 3.0 * T
const AGAIN := 60                                # frames at its post before it looks at him again
const RING := 1.2 * T                            # how wide it circles the light...
const RING_SPEED := 5.0 * T
const BOB := 6.0
const BOB_LONG := 64
const SHOVE := 6.0 * T
const SHOVED_AGAIN := 40

var mood := HOVER
var t := 0                                       # frames in this mood
var aim := Vector2.ZERO
var way := Vector2.RIGHT                         # of the dart
var far := 0.0                                   # what is left of it
var from := Vector2.ZERO
var post := Vector2i.ZERO
var darts := 0                                   # (tests count these)
var shoves := 0
static var bumps := 0                            # of them all: the playtester reports them
var _clock := 0
var _rest := 0                                   # before it can shove again
var _round := 0.0                                # where on the ring it is
var _caught := 0                                 # frames against rock on its way home


func setup(k: String, at: Vector2, c) -> void:
	super(k, at, c)
	post = c.cell_of(at)
	sprite.position = Vector2.ZERO                # it hangs by its middle
	_clock = (post.x * 7 + post.y * 3) % BOB_LONG


func flying() -> bool:
	return true


func to_mood(m: int) -> void:
	mood = m
	t = 0


## He can see it coming, and can answer: feet on something, hands on a root, or afloat.
func _steady(h: HeroSide) -> bool:
	return h.is_on_floor() or h.state in [HeroSide.CLIMB, HeroSide.ROPE] or cave.deep(h)


func _sees(h: HeroSide, reach: float) -> bool:
	return position.distance_to(h.position) <= reach and cave.clear_line(position, h.position)


func _physics_process(_dt: float) -> void:
	if cave == null or cave.hero == null or cave.veiled(position):
		return
	var h: HeroSide = cave.hero
	t += 1
	_clock += 1
	cool = maxi(0, cool - 1)
	_rest = maxi(0, _rest - 1)
	flash = maxi(0, flash - 1)
	velocity = Vector2.ZERO
	var lit_up: bool = h.raised >= 1.0
	if lit_up and mood not in [DART, DAZE, CIRCLE] and _sees(h, LURED):
		to_mood(CIRCLE)
		_round = (position - h.position).angle()
	match mood:
		HOVER:
			_go(home + Vector2(0, sin(_clock * TAU / BOB_LONG) * BOB), HOME_SPEED)
			if cool == 0 and _steady(h) and _sees(h, SEES):
				to_mood(NOTICE)
		NOTICE:
			if not _steady(h) or not _sees(h, SEES):
				to_mood(HOVER)
			elif t >= NOTICE_LONG:
				to_mood(TELL)
				aim = h.position
				from = position
				CaveSound.play("sexton_whine", 0.55 * CaveSound.near(cave, position, CaveSound.DRONE_FAR))
				way = (aim - position).normalized() if aim != position else Vector2.DOWN
		TELL:
			_go(from - way * BACK, BACK * 60.0 / 10.0)
			if t >= TELL_LONG:
				to_mood(DART)
				darts += 1
				far = minf(position.distance_to(aim) + PAST, DART_FAR)
		DART:
			velocity = way * DART_SPEED
			far -= DART_SPEED / 60.0
			if t >= DART_LONG or far <= 0.0 or get_slide_collision_count() > 0 and t > 1:
				velocity = Vector2.ZERO
				to_mood(DAZE)
				CaveSound.play("sexton_tick", 0.6 * CaveSound.near(cave, position, CaveSound.DRONE_FAR))
		DAZE:
			velocity = Vector2(0, 10.0)              # it sinks a little, no further than its feet on a floor
			var floor_y := _floor()
			if position.y + FEET > floor_y - 0.2:
				velocity.y = clampf((floor_y - FEET - position.y) * 60.0, -90.0, 0.0)
			if t >= DAZE_LONG:
				to_mood(RETURN)
		RETURN:
			_caught = _caught + 1 if get_slide_collision_count() > 0 else 0
			if _caught > 30:
				collision_mask = 0                     # lured round a corner: it squeezes home
			_go(home, HOME_SPEED)
			if position.distance_to(home) < 2.0:
				collision_mask = 1
				cool = AGAIN
				_clock = 0
				to_mood(HOVER)
		CIRCLE:
			_round += RING_SPEED * 0.7 / RING / 60.0
			_go(h.position + Vector2.from_angle(_round) * RING, RING_SPEED)
			if not lit_up or position.distance_to(h.position) > LURED + T:
				to_mood(DAZE)
	move_and_slide()
	_animate(signf(way.x) if mood in [TELL, DART, DAZE] else signf(h.position.x - position.x))


## The top of the floor just under it, or far below.
func _floor() -> float:
	for x in [-10.0, 10.0]:
		var foot := position + Vector2(x, FEET + 1.0)
		if cave.solid(cave.letter_at(foot)) and not cave.solid(cave.letter_at(position + Vector2(x, 0.0))):
			return floorf(foot.y / T) * T
	return INF


func _go(to: Vector2, speed: float) -> void:
	velocity = (to - position).limit_length(speed / 60.0) * 60.0


## He touches it. Dazed, on its way home or busy with the light it lets him by.
func met(h: HeroSide) -> void:
	if _rest > 0 or is_queued_for_deletion() or mood in [DAZE, RETURN, CIRCLE]:
		return
	_rest = SHOVED_AGAIN
	shoves += 1
	bumps += 1
	h.shoved(way if mood == DART else Vector2(1.0 if h.position.x >= position.x else -1.0, 0.0), SHOVE)
	cave.juice.shake.add(1, 4)
	CaveSound.play("sexton_thud", 0.8)


func hit(at: Vector2, damage := 1) -> bool:
	var died := super(at, damage)
	knock = 0.0
	if died:
		cave.buried[post] = true                     # gone until he comes again
		CaveSound.play("sexton_crack", 0.8)
	return died


func _animate(side: float) -> void:
	if side != 0.0:
		sprite.flip_h = side < 0.0
	var anim: String = {TELL: "tell", DART: "dart", DAZE: "daze"}.get(mood, "move")
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)
	sprite.rotation = (way.angle() if way.x >= 0.0 else way.angle() - PI) * 0.6 if mood == DART else 0.0
	sprite.modulate = STRUCK if flash > 0 else Color.WHITE
	queue_redraw()


func _draw() -> void:
	if mood == DART:                                 # a black streak
		draw_line(-way * 12.0, -way * minf(44.0, t * 9.0), Color(0.03, 0.02, 0.02, 0.5), 2.0)
