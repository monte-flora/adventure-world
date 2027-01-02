class_name V3Foe
extends CaveMonster
## A foe of the natural caves (`format: 3`): the same rules, speed and health as CaveMonster, in a body of mud, root
## and bone that suits the bigger Hero, with its own frames for walking, warning, striking, being hurt and dying.
## Sheets: art/src/make_foes.py (drawn) or tools/foe_paint.py (painted here, not in git). The Ember Skull keeps its old body.

const BODY := {
	#     sheet         hit box: the trunk, not the arms or legs
	"z": ["foe_mud", Vector2(28, 46)],
	"k": ["foe_bone", Vector2(22, 46)],
	"x": ["foe_spider", Vector2(40, 30)],
	"f": ["foe_sexton", Vector2(26, 20)],
}
const STAND := 40                                # frames a sleeper needs to get up: it hurts nobody until then
const LYING := Vector2(46, 22)                   # its box on the floor
const APART := 44.0                              # the dead keep this far behind each other
const HURT_SHOWN := 13                           # frames it reels (it only looks so: it moves on as before)
const LOOSED := 24                               # an archer lowers its bow
const RISE := 0.5                                # the first half of a warning is the wind-up, then it holds and shakes
const WARN := Color(1.38, 1.26, 1.12)
const STRUCK := Color(2.3, 2.2, 2.0)
const THREAD := Color(0.81, 0.77, 0.64, 0.55)

var was_tell := 0
var tell_long := 1
var reel := 0
var loosed := 0
var asleep := false                              # `Z`: a zombie that lies still until light, a blow, a touch or a crash
var rising := 0
var gone := 0.0                                   # how far it has walked, in game pixels


static func box_of(letter: String) -> Vector2:
	letter = "z" if letter == "Z" else letter
	return BODY[letter][1] if BODY.has(letter) else KINDS[letter][1]


## A body, not a block: on the base's layer (4, the tops of roots too) a spider that dropped on the Hero pressed him
## into the floor. And a spider lands on the roots you walk on.
func setup(k: String, at: Vector2, c) -> void:
	asleep = k == "Z"
	super("z" if asleep else k, at, c)
	collision_layer = 8
	if k == "x":
		collision_mask |= HeroSide.LADDER_LAYER


func box() -> Vector2:
	return box_of(kind)


## On the floor: asleep, or getting up.
func down() -> bool:
	return asleep or rising > 0


func wake() -> void:
	if asleep:
		asleep = false
		rising = STAND
		cave.juice.dust(position + Vector2(0, size.y / 2.0), 6)


func rect() -> Rect2:
	return Rect2(position + Vector2(-LYING.x / 2.0, size.y / 2.0 - LYING.y), LYING) if down() else super()


## Light finds it where it lies, or in the square over it. The lantern you only carry never does.
func _physics_process(dt: float) -> void:
	if cave and cave.veiled(position):                # nothing comes, or shoots, out of the dark
		return
	if not down() or cave == null or cave.hero == null:
		super(dt)
		return
	flash = maxi(0, flash - 1)
	rising = maxi(0, rising - 1)
	knock = 0.0
	velocity = Vector2(0, minf(velocity.y + GRAVITY * dt, 640.0))
	move_and_slide()
	var cell: Vector2i = cave.cell_of(position)
	if asleep and (cave.lit(cell) or cave.lit(cell + Vector2i.UP)):
		wake()
	_lie()


## Flat on its back, its feet to one side; it comes up off the floor, slow at first.
func _lie() -> void:
	var flat := 1.0 if asleep else smoothstep(0.0, 1.0, float(rising) / STAND)
	sprite.animation = "idle"
	sprite.pause()
	sprite.frame = 0
	sprite.rotation = -PI / 2.0 * flat
	sprite.position = Vector2(size.y / 2.0 * flat, size.y / 2.0 - 11.0 * flat)
	sprite.modulate = STRUCK if flash > 0 else Color.WHITE.lerp(Color(0.62, 0.62, 0.66), flat)
	queue_redraw()


func sheet_name() -> String:
	return BODY[kind][0] if BODY.has(kind) else super()


func _animate(side: float) -> void:
	if not BODY.has(kind):
		super(side)
		return
	sprite.flip_h = side < 0.0
	if tell > was_tell:
		tell_long = tell
	if kind == "k" and was_tell > 0 and tell == 0:
		loosed = LOOSED
	was_tell = tell
	reel = HURT_SHOWN if flash > 0 and reel == 0 else maxi(0, reel - 1)
	loosed = maxi(0, loosed - 1)
	if is_on_floor() or absf(velocity.y) < 1.0:
		gone += get_position_delta().x * side
	sprite.modulate = STRUCK if flash > 0 else (WARN if tell > 0 and (tell / 4) % 2 == 0 else Color.WHITE)
	_show(_pose())


## The dead that walk come one behind the other: two in one spot look like one torn picture, and strike as one.
func _zombie(to: Vector2, side: float) -> void:
	super(to, side)
	if tell > 0 or act > 0 or to.length() > SEE:
		return
	for m in cave.monsters.get_children():
		if m == self or not m is V3Foe or m.kind != kind or m.down() or m.is_queued_for_deletion() or absf(m.position.y - position.y) > T:
			continue
		var gap: float = (m.position.x - position.x) * side      # how far it is ahead, towards the Hero
		if gap < 0.0 or gap >= APART or gap > absf(to.x) or (gap == 0.0 and m.get_index() > get_index()):
			continue
		velocity.x = -side * ZOMBIE_WALK if gap < APART - 6.0 and cave.ground_ahead(self, -side) else 0.0
		return


func _pose() -> String:
	if kind == "x":
		if not dropping:
			var up := position.distance_to(home) < 6.0
			if reel > 0:
				return "hurt_roof" if up else "hurt"
			return "tell" if tell > 0 else ("hang" if up else "climb")
		if not is_on_floor():
			return "drop"
		if reel > 0:
			return "hurt"
		return "move" if absf(velocity.x) > 4.0 else ("land" if act < 17 else "idle")
	if reel > 0 and tell == 0 and act == 0:            # a blow doesn't stop a warning, so the warning stays in sight
		return "hurt"
	if tell > 0:
		return "tell"
	if act > 0 or loosed > 0:
		return "attack"
	return "move" if absf(velocity.x) > 4.0 else "idle"


## Warnings follow the clock of the attack, steps follow the ground; everything else plays by itself.
func _show(anim: String) -> void:
	var meta := ArtSheet.meta(sheet_name())
	var n := int(meta["anims"][anim]["frames"])
	if anim == "tell":
		var hold := int(meta["hold"][anim])
		var t := 1.0 - float(tell) / tell_long
		sprite.animation = anim
		sprite.pause()
		sprite.frame = mini(int(t / RISE * (n - hold)), n - hold - 1) if t < RISE else n - hold + (tell / 5) % hold
	elif anim == "move":
		sprite.animation = anim
		sprite.pause()
		sprite.frame = posmod(int(floorf(gone / float(meta["travel"][anim]) * n)), n)
	elif sprite.animation != anim or (not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(anim)):
		sprite.play(anim)


func hit(from: Vector2, damage := 1) -> bool:
	reel = 0
	wake()
	var died := super(from, damage)
	sprite.modulate = STRUCK if BODY.has(kind) else sprite.modulate      # the hit-stop holds this frame
	return died


func laid_to_rest(poof: AnimatedSprite2D) -> void:
	if not BODY.has(kind):
		return
	var cell := Vector2i((position / T).floor())
	while cell.y < cave.level.height and not cave.solid(cave.letter(cell)):
		cell.y += 1
	var fall := cell.y * T - poof.position.y
	if fall > 1.0:
		poof.create_tween().tween_property(poof, "position:y", cell.y * T, sqrt(2.0 * fall / GRAVITY)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _draw() -> void:
	if kind != "x":
		super()
		return
	var top := home.y - position.y - size.y / 2.0
	for i in 7:                                      # its few strands on the roof give its place away
		var x := (i - 3) * 13.0 + sin(home.x + i * 5.0) * 5.0
		draw_line(Vector2(home.x - position.x + x, top - 3.0), Vector2(home.x - position.x + x * 0.45, top + 13.0 + (i % 3) * 5.0), Color(THREAD, 0.3), 1.0)
	if position.y - home.y < 6.0:                    # it sits on the roof: no thread yet
		return
	var end := Vector2(0, -34) if not is_on_floor() or not dropping else Vector2(-14.0 if not sprite.flip_h else 14.0, -4)
	var slack := 0.0 if not is_on_floor() else 5.0
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(Vector2(0, top).lerp(end, t) + Vector2(sin(t * PI) * slack, 0))
	draw_polyline(pts, THREAD, 1.0)
