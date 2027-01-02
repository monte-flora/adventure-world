class_name HeroSide
extends CharacterBody2D
## The side-view Hero in caves. Feel numbers from docs/teen/gameplay/README.md section 4, in tiles
## and frames at 60 fps (the numbers check_feel.py measured). Tests drive it by setting the input
## fields below and adding the "test" meta. The cave (cave.gd) tells it about ladders, walls, ice.

const T := 32.0                                  # one tile in pixels
# --- run ---
const RUN_SPEED := 7.5 * T                       # 7.5 tiles a second
const RUN_FRAMES := 6                            # 0 to full speed
const STOP_FRAMES := 5                           # full speed to a stop
const AIR_CONTROL := 0.67                        # run accel in the air
const ICE_CONTROL := 0.15                        # run accel on ice
# --- jump: g = 2h/t², v0 = 2h/t ---
const JUMP_HEIGHT := 3.4                         # tiles (with the apex float you get 3.29)
const JUMP_APEX_TIME := 0.38                     # seconds to the top
const GRAVITY := 2.0 * JUMP_HEIGHT * T / (JUMP_APEX_TIME * JUMP_APEX_TIME)
const JUMP_SPEED := 2.0 * JUMP_HEIGHT * T / JUMP_APEX_TIME
const FALL_GRAVITY := 1.6                        # falling is faster than rising
const APEX_GRAVITY := 0.6                        # floaty top while you hold jump
const APEX_SPEED := 2.5 * T
const JUMP_CUT := 0.45                           # let go early: a short hop
const MAX_FALL := 20.0 * T
const COYOTE_FRAMES := 6                         # jump just after running off a ledge
const BUFFER_FRAMES := 8                         # jump pressed just before landing
# --- abilities (only once you hold their Light Stone) ---
const DOUBLE_JUMP_HEIGHT := 2.25                 # Stormwing
const DASH_SPEED := 30.0 * T                     # Wraithstep: 11 frames, no gravity
const DASH_FRAMES := 11
const DASH_COOLDOWN := 21
const WALL_SLIDE := 4.5 * T                      # on % walls, or any wall with Ironclaw
const WALL_JUMP_OUT := 9.0 * T
const WALL_JUMP_UP := 15.0 * T
const WALL_LOCK := 8                             # frames you can't steer back to the wall
const POUND_SPEED := 22.0 * T                    # Kingsfall: DOWN+dash in the air
# --- sword (R) ---
const ATTACK_STARTUP := 2                        # (3 in format 3)
const ATTACK_ACTIVE := 5
const ATTACK_RECOVERY := 9
const ATTACK_REACH := 1.3 * T                    # past the body box, for the 56 px Hero (reach()): as far as the blade is drawn
const POGO_REACH := 1.5 * T
const COMBO_REST := 30                           # as long as this without a swing, and it starts with the first again
const ATTACK_BUFFER := 8                         # R pressed near the end of a swing: the next one follows at once
const CUT_LAST := 6.0                            # the last picture of the cut (2 to 6)
const POGO_SPEED := 15.5 * T                     # down strike hit: bounce up 2.46 tiles
# --- getting hurt ---
const HURT_KNOCK_X := 7.0 * T
const HURT_KNOCK_Y := 9.0 * T
const HURT_LOCK := 12                            # frames with no control
const IFRAMES := 60
const SHOVE_FRAMES := 8
# --- ladders ---
const CLIMB_SPEED := 4.0 * T
const WALL_CLIMB_SPEED := 3.0 * T                # hold UP on a climbing wall (%) to climb it
const HANDS_UP := 88.0                           # v3: his upper hand over his feet when he climbs
const LADDER_LAYER := 4                          # ladder tops (CaveScene.LADDER_LAYER): a climber passes them
const SIZE := Vector2(20, 28)
const SIZE_BIG := Vector2(24, 42)                # format 3: the 84 px Hero (the picture is half as big again)
const STANDS := {"hero_small": 56.0, "hero_big": 84.0}    # how tall each sheet's Hero stands
const DUST_SPEED := 8.0 * T                      # landing faster than this kicks up dust

## How the Hero moves, in one place. FEEL_2 is every old cave: the constants above. FEEL_3 is heavier and
## can pull up onto a lip; only `format: 3` caves (cave_v3.gd) set it. Tiles, seconds and frames at 60 fps.
const FEEL_2 := {
	"run": RUN_SPEED, "run_frames": RUN_FRAMES, "stop_frames": STOP_FRAMES, "air": AIR_CONTROL, "ice": ICE_CONTROL,
	"gravity": GRAVITY, "jump": JUMP_SPEED, "fall": FALL_GRAVITY, "apex": APEX_GRAVITY, "max_fall": MAX_FALL,
	"double_jump": DOUBLE_JUMP_HEIGHT, "dash": DASH_SPEED, "dash_frames": DASH_FRAMES, "dash_cooldown": DASH_COOLDOWN,
	"wall_slide": WALL_SLIDE, "wall_out": WALL_JUMP_OUT, "wall_up": WALL_JUMP_UP, "wall_climb": WALL_CLIMB_SPEED,
	"pogo": POGO_SPEED, "startup": ATTACK_STARTUP, "active": ATTACK_ACTIVE, "recovery": ATTACK_RECOVERY,
	"climb_up": CLIMB_SPEED, "climb_down": CLIMB_SPEED, "climb_side": CLIMB_SPEED * 0.6,
	"mantle": 0, "land_from": INF, "land_far": INF, "land_frames": 0, "land_far_frames": 0,
}
const FEEL_3 := {
	"run": 6.5 * T, "run_frames": 5, "stop_frames": 4, "air": 0.8, "ice": 0.25,
	"gravity": 2.0 * 2.8 * T / (0.35 * 0.35),      # jump: 2.8 tiles in 0.35 s, measured 2.69 (see test_v3_feel.gd)
	"jump": 2.0 * 2.8 * T / 0.35, "fall": 1.8, "apex": 0.7, "max_fall": 22.0 * T,
	"double_jump": 2.0, "dash": 26.0 * T, "dash_frames": 10, "dash_cooldown": 21,
	"wall_slide": 2.0 * T, "wall_out": 8.0 * T, "wall_up": 14.0 * T, "wall_climb": 2.5 * T,
	"pogo": 14.5 * T, "startup": 3, "active": 5, "recovery": 9,
	"climb_up": 5.0 * T, "climb_down": 6.0 * T, "climb_side": 3.2 * T,
	"mantle": 18,                                  # frames to pull up onto a lip from a full hang (0: can't)
	"land_from": 7.0, "land_far": 11.0,            # a fall of this many tiles is a heavy landing...
	"land_frames": 5, "land_far_frames": 10,       # ...and you crouch this long (a buffered jump still fires)
}
const LIP_LOW := 16.0                            # grab a lip this far over your feet...
const LIP_HIGH := 36.0                           # ...to this far, once you rise no faster than MANTLE_RISE...
const LIP_HANDS := 92.0                          # ...or as soon as your hands get to it, if this jump would take you there
const LIP_WET := 68.0                            # floating: an edge level with it
const MANTLE_RISE := 2.0 * T
const HANG := 3                                  # frames you hang before you pull
const MANTLE_CHANGE := 4                         # DOWN or away in the first frames lets go
const RAISE_WAIT := 8                            # v3: hold tool this long, and the lantern goes up...
const RAISE_GROW := 12                           # ...over this many frames
const RAISE_LOWER := 6

const FLOAT_DEEP := 38.0                         # his middle this far under the surface: head and shoulders out
const FLOAT_SPEED := 3.0 * T                     # along the top
const SWIM_SPEED := 4.0 * T                      # under it, any way
const SWIM_RISE := 1.2 * T                       # hands off: he drifts up
const SWIM_ACCEL := 14.0                         # px a second, each frame
const SWIM_MID := Vector2(4, -26)                # the middle of the level pictures, from the feet of the sheet (84 px Hero)
const DIVE_FRAMES := 9                           # the bend forward before he is under

enum { NORMAL, CLIMB, ROPE, DASH, POUND, MANTLE }

var cave                                         # the CaveScene, or null
var state := NORMAL
var facing := 1
var coyote := 0
var buffer := 0
var jumps := 0                                   # jumps made (tests count them)
var air_jump_used := false
var dash_used := false
var dash_left := 0
var dash_cool := 0
var wall_lock := 0
var wall_dir := 0                                # -1/1 while wall sliding
var attack_t := -1                               # frames into the swing, -1 when not swinging
var attack_buffer := 0
var attack_dir := Vector2i(1, 0)
var attack_second := false                       # this swing is the rising one: strike again at once and they take turns
var attack_rest := COMBO_REST                    # frames since the last swing ended
var attack_hits: Array = []                      # what this swing has hit already
var hurt_lock := 0
var waits := false                               # something is shown to him far away (CaveV3.show_t): no jump either
var shove_t := 0                                 # frames left of a shove (v3_flyer.gd): no control, no wound
var shove := 0.0
var iframes := 0
var rope: Node = null
var rope_grab_cool := 0
var safe_spot := Vector2.ZERO                    # last safe ground (hazards put you back here)
var was_rising_held := false
var feel := FEEL_2
var size := SIZE                                 # the body box; grow() makes it SIZE_BIG
var sheet := "hero_small"
var box: CollisionShape2D
var held := {}                                   # v3: the roots he climbs (_roots_top)
var grip_shift := Vector2.ZERO                        # v3, climbing: how far his picture is moved so that his hands have roots to hold
var paces := 0.0                                 # frames into the stride (or the climb): it goes with the ground, not the clock
var mantle_t := 0                                # frames into the pull-up...
var mantle_skip := 0                             # ...which started here (caught higher than a full hang)
var mantle_from := Vector2.ZERO
var mantle_to := Vector2.ZERO
var mantle_lip := Vector2.ZERO                   # the edge your hands are on
var riding := false                              # he stands on a cut load on its way down (V3Webs)
var fall_top := INF                              # the highest point since you left the ground
var crouch := 0                                  # frames left of a heavy landing
var tool_t := 0                                  # frames tool has been held
var diving := false                              # v3: he went under with DOWN (or fell in); false once his head is out
var dive_t := 0                                  # frames since
var swim_turn := 0.0                             # how his body points under water: 0 level, + head down
var raised := 0.0                                # 0 the lantern at your side .. 1 held up (v3)
# input for this physics tick (set by the keyboard/gamepad, or by a test)
var ix := 0.0
var iy := 0.0
var jump_pressed := false
var jump_held := false
var attack_pressed := false
var dash_pressed := false
var tool_pressed := false
var tool_held := false
var interact_pressed := false
var interact_held := false
var stone = null                                 # the round stone he holds on to (V3Props.Boulder): it comes with him
var shoving := 0                                 # frames left of leaning on one (the stone says so)
var sprite: AnimatedSprite2D
var smear := SwordSmear.new()


func _ready() -> void:
	box = CollisionShape2D.new()
	box.shape = RectangleShape2D.new()
	add_child(box)
	collision_layer = 2
	collision_mask = 1 | LADDER_LAYER
	floor_snap_length = 6.0
	floor_constant_speed = true
	safe_spot = position
	sprite = AnimatedSprite2D.new()
	add_child(sprite)
	sprite.add_child(smear)
	_wear()


## The Hero of `format: 3` caves: heavier, able to pull himself up, and half as big again.
func grow() -> void:
	feel = FEEL_3
	size = SIZE_BIG
	sheet = "hero_big"
	_wear()


func _wear() -> void:
	(box.shape as RectangleShape2D).size = size
	sprite.sprite_frames = ArtSheet.frames(sheet)
	sprite.offset = ArtSheet.offset(sheet)
	sprite.position = Vector2(0, size.y / 2.0)       # the sheet's feet on the bottom of the box
	sprite.play("idle")


func rect() -> Rect2:
	return Rect2(position - size / 2.0, size)


## Which of the 10 pictures of a swing: 2 of wind-up, 5 while it cuts, 3 of follow-through.
static func swing_frame(t: int, startup: int, active: int, recovery: int) -> int:
	if t < startup:
		return (t * 2 + 1) / startup
	if t < startup + active:
		return int(swing_clock(t, startup, active))
	return 7 + mini(2, (t - startup - active) * 3 / recovery)


## The same, not rounded, and running on after the cut: how old each bit of the blade's blur is (SwordSmear).
static func swing_clock(t: int, startup: int, active: int) -> float:
	return 2.0 + (t - startup) * 5.0 / active if t >= startup else -1.0


## Where the lantern's flame is now (it hangs from his belt; held up, it is in his hand), from the middle of the box.
func lamp_at() -> Vector2:
	var at: Array = ArtSheet.meta(sheet)["lantern"][sprite.animation][sprite.frame]
	return sprite.position + Vector2(-at[0] if sprite.flip_h else at[0], at[1]).rotated(sprite.rotation)


## Picks the sheet animation for what the Hero is doing; flickers while hurt.
func _animate() -> void:
	if sprite == null:
		return
	sprite.visible = iframes == 0 or (iframes / 4) % 2 == 1
	sprite.flip_h = facing < 0
	var top := _roots_top()
	_reach_for(top)
	sprite.position = Vector2(0, size.y / 2.0) + grip_shift
	sprite.rotation = 0.0
	sprite.modulate = Color(2.0, 0.6, 0.6) if hurt_lock > HURT_LOCK - 4 else Color.WHITE   # hurt flash
	var anim := "idle"
	var frame := -1                                  # -1: the sheet's own speed
	if hurt_lock > 0:
		anim = "hurt"
	elif state == DASH:
		anim = "dash"
	elif state == POUND:
		anim = "pogo"
	elif state == MANTLE:
		anim = "mantle"
		frame = _pull_frame()
		var edge: Array = ArtSheet.meta(sheet)["lip"][frame]     # his hands stay on the edge of the rock
		sprite.position = mantle_lip - position - Vector2(edge[0] * facing, edge[1])
	elif crouch > 0 and is_on_floor():
		anim = "land"
		frame = 0
	elif state == CLIMB:                             # hand over hand, as fast as he moves; still when he is still
		sprite.flip_h = false
		var across := absf(velocity.x) > absf(velocity.y)
		anim = "climb_side" if across or (sprite.animation == "climb_side" and velocity == Vector2.ZERO) else "climb"
		frame = _pace(anim, velocity.x if across else -velocity.y)
		var feet := position.y + size.y / 2.0
		if _over_the_edge(top) and anim == "climb":      # nothing left above to hold: hands on the edge, he pulls himself over it (or lets himself down)
			anim = "mantle"
			var lips: Array = ArtSheet.meta(sheet)["lip"]
			frame = 0
			while frame < lips.size() - 1 and -float(lips[frame][1]) > feet - top.y + 2.0:
				frame += 1
			sprite.flip_h = (top.side if top.side != 0 else facing) < 0
			sprite.position.y = top.y - lips[frame][1] - position.y
		elif top and anim == "climb":                # each picture belongs to a height: a hand comes down on every rung (V3Look.RUNG)
			frame = int(fposmod(-(feet + grip_shift.y) / ArtSheet.meta(sheet)["travel"]["climb"], 8.0))
	elif state == ROPE:
		anim = "hang"
		if is_instance_valid(rope):
			frame = 2 + clampi(roundi(rope.spin * 1.4 * facing), -2, 2)
			var fists := Vector2(0, size.y / 2.0 - float(ArtSheet.meta(sheet)["height"]) * 1.02)
			var tilt: float = -rope.angle * 0.5         # his weight hangs down: he leans half as far as the root
			sprite.rotation = tilt
			sprite.position = sprite.position.rotated(tilt) + fists.rotated(-rope.angle) - fists.rotated(tilt)
	elif attack_t >= 0:
		frame = swing_frame(attack_t, feel.startup, feel.active, feel.recovery)
		if attack_dir.y > 0:
			anim = "pogo"
			frame = -1
		elif attack_dir.y < 0:
			anim = "attack_up"
		else:
			anim = "attack" if is_on_floor() else "air_attack"
			if attack_second:
				anim += "_2"
			sprite.flip_h = attack_dir.x < 0         # he turned round in the middle: the cut goes on where it hits
	elif wall_dir != 0:
		anim = "wall_slide"
	elif feel.mantle > 0 and cave and cave.has_method("deep") and cave.deep(self):
		anim = _swim_pose()
		frame = mini(2, dive_t * 3 / DIVE_FRAMES) if anim == "dive" else -1
	elif riding and absf(velocity.x) < 10.0:         # knees bent, boots on the load that goes down with him
		anim = "land"
		frame = 0
		sprite.position.y += 7.0
	elif not is_on_floor() and not riding:
		anim = "jump" if velocity.y < 0.0 else "fall"
	elif low_ceiling():
		anim = "crawl"
		frame = _pace(anim, absf(velocity.x))
	elif stone and signf(velocity.x) == -facing:
		anim = "drag"
		frame = _pace(anim, absf(velocity.x))
	elif stone or shoving > 0:
		anim = "shove"
		frame = _pace(anim, absf(velocity.x))
	elif raised > 0.0:
		anim = "lantern_raise" if raised < 1.0 or absf(velocity.x) <= 10.0 else "raise_walk"
		frame = mini(2, int(raised * 3.0)) if anim == "lantern_raise" else _pace(anim, absf(velocity.x))
	elif absf(velocity.x) > 10.0:
		anim = "run" if absf(velocity.x) > feel.run * 0.7 else "walk"
		frame = _pace(anim, absf(velocity.x))
	if attack_t >= 0 and ("attack" in anim or anim == "pogo") and Forge.tier() >= Forge.SUNFANG_TIER:
		anim += "_sunfang"                           # Sunfang's runes glow along the blade
	if sprite.animation != anim:
		sprite.play(anim)
	if anim == "jump":                               # rise, apex, fall by speed
		frame = 0 if velocity.y < -APEX_SPEED else (1 if velocity.y < -APEX_SPEED * 0.4 else 2)
	if anim in ["jump", "fall"] and feel.mantle > 0 and cave and cave.has_method("solid"):
		var room := _room()
		if room < STANDS[sheet]:
			anim = "tuck"
			frame = 0 if room > 73.0 else 1 if room > 60.0 else 2
			sprite.play(anim)
	var cutting := attack_t >= 0 and ("attack" in anim)
	smear.show_at(sheet, anim, swing_clock(attack_t, feel.startup, feel.active) if cutting else -1.0, sprite.flip_h)
	if frame >= 0:
		sprite.pause()
		sprite.frame = frame
	elif not sprite.is_playing() and sprite.sprite_frames.get_animation_loop(anim):
		sprite.play(anim)
	if cave and cave.light and cave.light.lantern:
		cave.light.lantern.position = lamp_at()


## v3: the top of the roots he climbs (cave_v3.gd roots_top); {} when he doesn't.
func _roots_top() -> Dictionary:
	if state != CLIMB or feel.mantle == 0 or cave == null or not cave.has_method("roots_top"):
		held = {}
	else:
		var now: Dictionary = cave.roots_top(self)
		held = now if not now.is_empty() else held      # his feet just left them: still those
	return held


## Under open air, and so high that his hands would hold nothing.
func _over_the_edge(top: Dictionary) -> bool:
	return not top.is_empty() and not top.roof and position.y + size.y / 2.0 - top.y < HANDS_UP


## Moves his picture (never him) so that both hands are in the roots: not past their sides, nor into the rock over them.
func _reach_for(top: Dictionary) -> void:
	var to := Vector2.ZERO
	if not top.is_empty():
		to.x = clampf(position.x, top.left + 11.0, top.right - 11.0) - position.x
		var feet := position.y + size.y / 2.0
		if top.roof or (sprite.animation == "climb_side" and velocity.y == 0.0):
			var rung: float = ceilf((top.y + 6.0 - V3Look.RUNG_AT) / V3Look.RUNG) * V3Look.RUNG + V3Look.RUNG_AT      # the topmost
			to.y = maxf(0.0, rung + HANDS_UP - 1.0 - feet)
			while to.y > 0.0 and cave.solid(cave.letter_at(Vector2(position.x, feet + to.y - 2.0))):      # no deeper than the floor
				to.y = maxf(0.0, to.y - 4.0)
	grip_shift = grip_shift.move_toward(to, 6.0)


## The next picture of a stride (or a climb) at this speed: a boot on the ground stays on its spot.
func _pace(anim: String, speed: float) -> int:
	paces = fposmod(paces + speed / 60.0 / ArtSheet.meta(sheet)["travel"][anim], 8.0)
	return int(paces)


## On the floor with solid rock lower than his head: the Hero crawls (looks only).
func low_ceiling() -> bool:
	return is_on_floor() and test_move(global_transform, Vector2(0, size.y - STANDS[sheet] + 1.0))


func _read_input() -> void:
	ix = Input.get_axis("move_left", "move_right")
	iy = Input.get_axis("move_up", "move_down")
	jump_pressed = Input.is_action_just_pressed("jump")
	jump_held = Input.is_action_pressed("jump")
	attack_pressed = Input.is_action_just_pressed("attack")
	dash_pressed = Input.is_action_just_pressed("dash")
	tool_pressed = Input.is_action_just_pressed("tool")
	tool_held = Input.is_action_pressed("tool")
	interact_pressed = Input.is_action_just_pressed("interact")
	interact_held = Input.is_action_pressed("interact")
	if Scenes.just_resumed():
		jump_pressed = false
		attack_pressed = false
		dash_pressed = false
		tool_pressed = false
		interact_pressed = false


func _physics_process(dt: float) -> void:
	if not has_meta("test"):
		_read_input()
	step(dt)
	jump_pressed = false
	attack_pressed = false
	dash_pressed = false
	tool_pressed = false
	interact_pressed = false
	_animate()


func _has(ability: String) -> bool:
	return Game.has_ability(ability)


func step(dt: float) -> void:
	iframes = maxi(0, iframes - 1)
	hurt_lock = maxi(0, hurt_lock - 1)
	wall_lock = maxi(0, wall_lock - 1)
	dash_cool = maxi(0, dash_cool - 1)
	rope_grab_cool = maxi(0, rope_grab_cool - 1)
	if jump_pressed and not waits:
		buffer = BUFFER_FRAMES
	var steer := ix if hurt_lock == 0 else 0.0
	shoving = maxi(0, shoving - 1)
	if feel.mantle > 0:
		_grip_step()
	if stone:
		facing = 1 if stone.position.x > position.x else -1
	elif absf(steer) > 0.1:
		facing = 1 if steer > 0 else -1
	if feel.mantle > 0:
		_raise_step()
	_attack_step()
	if cave and interact_pressed:
		cave.dig()
	if cave and tool_pressed and _has("flare"):
		cave.flare()
	if shove_t > 0:
		shove_t -= 1
		velocity = Vector2(shove, minf(velocity.y + GRAVITY * dt, MAX_FALL))
		move_and_slide()
		if shove_t == 0:
			velocity.x = 0.0
		buffer = maxi(0, buffer - 1)
		return
	match state:
		ROPE:
			_rope_step(steer)
		CLIMB:
			_climb_step(steer)
		DASH:
			_dash_step()
		POUND:
			_pound_step()
		MANTLE:
			_mantle_step(steer)
		_:
			_normal_step(steer, dt)
	buffer = maxi(0, buffer - 1)


func _normal_step(steer: float, dt: float) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		coyote = COYOTE_FRAMES
		air_jump_used = false
		dash_used = false
		if cave and cave.is_safe_ground(self):
			safe_spot = position
	# ladders and vines: UP grabs one you touch; DOWN grabs it in the air, or climbs down from its top
	if cave and hurt_lock == 0 and raised == 0.0 and ((iy < -0.5 and cave.ladder_at(self))
			or (iy > 0.5 and ((on_floor and cave.ladder_below(self)) or (not on_floor and cave.ladder_at(self))))):
		_grab_ladder()
		return
	if feel.mantle > 0 and not on_floor and _try_mantle(steer):
		return
	if feel.mantle > 0 and cave and cave.deep(self):
		_swim_step(steer)
		return
	diving = false
	# dash (Wraithstep), and the heavy slam (Kingsfall) as DOWN+dash in the air
	if dash_pressed and hurt_lock == 0:
		if not on_floor and iy > 0.5 and _has("pound"):
			state = POUND
			velocity = Vector2(0, POUND_SPEED)
			return
		if _has("dash") and dash_cool == 0 and not dash_used:
			state = DASH
			dash_left = feel.dash_frames
			dash_used = not on_floor
			velocity = Vector2(facing * feel.dash, 0)
			return
	# run
	var target: float = steer * feel.run * _slowed()
	if stone:
		target = signf(steer) * V3Props.Boulder.ROLL if absf(steer) > 0.3 and not _brink(steer) else 0.0
	var accel: float = feel.run / (feel.run_frames / 60.0)
	if absf(target) < absf(velocity.x) or signf(target) != signf(velocity.x):
		accel = feel.run / (feel.stop_frames / 60.0)
	if not on_floor:
		accel *= feel.air
	elif cave and cave.floor_letter(self) == "I":
		accel *= feel.ice
	if wall_lock > 0 and signf(target) == -signf(velocity.x):
		target = velocity.x
	velocity.x = move_toward(velocity.x, target, accel * dt)
	# wall slide on % walls (or any wall with Ironclaw)
	wall_dir = 0
	if not on_floor and velocity.y > 0.0 and is_on_wall() and absf(steer) > 0.1:
		var d := -int(signf(get_wall_normal().x))
		if d == int(signf(steer)) and _wall_ok(d):
			wall_dir = d
			dash_used = false
	# jumps
	if buffer > 0 and raised == 0.0:
		if coyote > 0:
			_jump(feel.jump * (cave.wade_jump(self) if cave and cave.has_method("wade_jump") else 1.0))
		elif wall_dir != 0:
			velocity.x = -wall_dir * feel.wall_out
			facing = -wall_dir
			wall_lock = WALL_LOCK
			_jump(feel.wall_up)
		elif _has("double_jump") and not air_jump_used:
			air_jump_used = true
			_jump(sqrt(2.0 * feel.gravity * feel.double_jump * T))
	# short hop: let go of jump while rising
	if was_rising_held and not jump_held and velocity.y < 0.0:
		velocity.y *= JUMP_CUT
	was_rising_held = jump_held and velocity.y < 0.0
	# gravity
	var g := 1.0
	if velocity.y > 0.0:
		g = feel.fall
	elif absf(velocity.y) < APEX_SPEED and jump_held:
		g = feel.apex
	velocity.y = minf(feel.max_fall, velocity.y + feel.gravity * g * dt)
	if wall_dir != 0:
		velocity.y = minf(velocity.y, feel.wall_slide)
	# climbing wall (%): hold UP (and toward it) to climb
	if iy < -0.5 and absf(steer) > 0.1 and is_on_wall() and cave and buffer == 0:
		var d := -int(signf(get_wall_normal().x))
		if d == int(signf(steer)) and cave.wall_letter(self, d) == "%":
			velocity.y = -feel.wall_climb
	var fall_speed := velocity.y
	move_and_slide()
	if feel.mantle > 0:
		_weigh_landing(on_floor)
	if not is_on_floor():
		coyote = maxi(0, coyote - 1)
	elif cave:
		if not on_floor and fall_speed > DUST_SPEED:
			cave.landed_hard(self)
		cave.landed_on(self)
	if cave and rope_grab_cool == 0:
		var r = cave.rope_at(self)
		if r:
			rope = r
			state = ROPE
			attack_t = -1
			r.grab(self)


## v3: how much slower you run now: the lantern held up, a heavy landing, wading.
func _slowed() -> float:
	if feel.mantle == 0:
		return 1.0
	return (0.0 if crouch > 0 else 1.0) * lerpf(1.0, 0.5, raised) * (cave.wade(self) if cave and cave.has_method("wade") else 1.0)


## v3: hold tool and the lantern goes up, on your feet, never under water; its light then reaches further and moves things (cave_v3.gd).
func _raise_step() -> void:
	tool_t = tool_t + 1 if tool_held and hurt_lock == 0 and state == NORMAL and is_on_floor() and not diving else 0
	if tool_t > RAISE_WAIT:
		raised = minf(1.0, raised + 1.0 / RAISE_GROW)
	else:
		raised = maxf(0.0, raised - 1.0 / RAISE_LOWER)


## v3: hold interact beside a round stone and he holds on to it: a step back pulls it, a step on pushes it.
func _grip_step() -> void:
	var can: bool = interact_held and is_on_floor() and state == NORMAL and hurt_lock == 0 and raised == 0.0 and attack_t < 0 and not diving
	stone = cave.stone_in_reach(self) if can and cave and cave.has_method("stone_in_reach") else null


## He walks backwards with a stone: not off an edge he can't see.
func _brink(steer: float) -> bool:
	return signf(steer) != facing and not test_move(global_transform.translated(Vector2(signf(steer) * size.x * 0.6, 0)), Vector2(0, 6))


## v3: a long fall lands heavily: a short crouch, a thud, never a heart.
func _weigh_landing(was_on_floor: bool) -> void:
	crouch = maxi(0, crouch - 1)
	if not is_on_floor():
		fall_top = minf(fall_top, position.y)
		return
	var fell := (position.y - fall_top) / T
	fall_top = position.y
	if was_on_floor or fell < feel.land_from:
		return
	crouch = feel.land_far_frames if fell >= feel.land_far else feel.land_frames
	velocity.x = 0.0
	if cave and cave.has_method("heavy_landing"):
		cave.heavy_landing(self, fell)


## v3: in the air, steering at rock whose lip is at your hands: pull up onto it.
func _try_mantle(steer: float) -> bool:
	if cave == null or raised > 0.0 or hurt_lock > 0 or absf(steer) < 0.3 or iy > 0.5 :
		return false
	var d := 1 if steer > 0.0 else -1
	if not test_move(global_transform, Vector2(d * 3.0, 0)):
		return false
	var feet := position.y + size.y / 2.0
	var peak: float = feet - (velocity.y * velocity.y / (2.0 * feel.gravity) if velocity.y < 0.0 and jump_held else 0.0)
	var x := position.x + d * (size.x / 2.0 + 4.0)
	var lip := INF
	for row in range(int(floorf((feet - LIP_LOW) / T)), int(ceilf((feet - LIP_HANDS) / T)) - 1, -1):
		if cave.lip_at(cave.cell_of(Vector2(x, row * T + 2.0))):
			lip = row * T
			break
	var soon := velocity.y < -MANTLE_RISE and peak - lip > 2.0 and peak - lip <= LIP_HIGH     # hands on it on the way up
	var afloat: bool = cave.deep(self) and feet - lip <= LIP_WET
	if lip == INF or feet - lip < LIP_LOW or not (soon or afloat or (velocity.y >= -MANTLE_RISE and feet - lip <= LIP_HIGH)):
		return false
	mantle_from = position
	var wall := roundf((position.x + d * size.x / 2.0) / T) * T
	mantle_lip = Vector2(wall, lip)
	mantle_to = Vector2(wall + d * (size.x / 2.0 + 3.0), lip - size.y / 2.0)
	mantle_t = 0
	var ways: Array = ArtSheet.meta(sheet)["lip"]
	while _pull_frame() < ways.size() - 1 and -float(ways[_pull_frame()][1]) > feet - lip + 4.0:
		mantle_t += 1                                # already higher than a hang: start further into the pull
	mantle_skip = mantle_t
	state = MANTLE
	facing = d
	velocity = Vector2.ZERO
	attack_t = -1
	fall_top = mantle_to.y
	return true


## v3: over your head in water: you float at the top for as long as you like. DOWN dives; then you swim any way you
## steer (jump swims up too), and drift up when you don't. cave_v3.gd's V3Breath counts the breath.
func _swim_step(steer: float) -> void:
	var deep: float = position.y - cave.surface(position)
	var air: bool = cave.air_over(position)
	if not diving and (iy > 0.5 or deep > FLOAT_DEEP + 20.0 or not air):
		diving = true
		dive_t = 0
	elif diving and air and deep <= FLOAT_DEEP + 2.0 and iy < 0.5:
		diving = false
	dive_t += 1
	var to := Vector2(steer * FLOAT_SPEED, 0)
	if diving:
		to = Vector2(steer, 1.0 if iy > 0.5 else -1.0 if jump_held or iy < -0.5 else 0.0).limit_length() * SWIM_SPEED
		if to.y == 0.0 and steer == 0.0:
			to.y = -SWIM_RISE
		if to.y < 0.0 and air:
			to.y = maxf(to.y, (FLOAT_DEEP - deep) * 8.0)       # he slows as his head comes out
	velocity.x = move_toward(velocity.x, to.x, SWIM_ACCEL)
	if diving:
		velocity.y = move_toward(velocity.y, to.y, SWIM_ACCEL * (2.5 if velocity.y > SWIM_SPEED else 1.0))
	else:
		velocity.y = move_toward(velocity.y, clampf((FLOAT_DEEP - deep) * 8.0, -SWIM_SPEED, SWIM_SPEED), 60.0)
	fall_top = position.y
	buffer = 0
	move_and_slide()


## v3: how he looks in deep water. Upright at the top, or still; along the top he lies in it; under it his body points the
## way he goes. The pictures lie level, so they are turned about his middle.
func _swim_pose() -> String:
	var going := velocity.length() > 26.0 and (diving or absf(velocity.x) > 26.0)
	if diving and dive_t <= DIVE_FRAMES and velocity.y >= 0.0:
		swim_turn = 0.35
		return "dive"
	var want := atan2(velocity.y, maxf(absf(velocity.x), 20.0)) if diving and going else 0.0
	swim_turn = lerpf(swim_turn, clampf(want, -1.2, 1.2), 0.15)
	if not going or (diving and velocity.y < 0.0 and absf(velocity.x) < 20.0 and velocity.y > -SWIM_RISE - 8.0):
		return "tread"
	var tall: float = ArtSheet.meta(sheet)["height"] / 84.0
	sprite.rotation = swim_turn * facing
	var mid := Vector2(SWIM_MID.x * facing, SWIM_MID.y) * tall
	sprite.position = Vector2(0, 0.0 if diving else -FLOAT_DEEP + 1.0) - mid.rotated(sprite.rotation)
	return "swim"


## The picture of the pull-up now: a moment's hang, then evenly to standing.
func _pull_frame() -> int:
	var last: int = ArtSheet.meta(sheet)["lip"].size() - 1
	return clampi((mantle_t - HANG) * (last + 1) / (feel.mantle - HANG), 0, last)


## v3: pixels from his feet to the rock over him (no more than he is tall). The box is only as high as his chest, so
## in a low jump he tucks his head and knees in.
func _room() -> float:
	var feet := position.y + size.y / 2.0
	var up := size.y
	while up < STANDS[sheet]:
		for x in [-8.0, 8.0]:
			if cave.solid(cave.letter_at(Vector2(position.x + x, feet - up))):
				return up
		up += 4.0
	return STANDS[sheet]


func _mantle_step(steer: float) -> void:
	mantle_t += 1
	if mantle_t - mantle_skip <= MANTLE_CHANGE and (iy > 0.5 or (absf(steer) > 0.3 and signf(steer) != facing)):
		state = NORMAL
		return
	var k: float = float(mantle_t) / feel.mantle
	var hang: float = -float(ArtSheet.meta(sheet)["lip"][_pull_frame()][1])      # how far his feet are under the edge now
	position = Vector2(lerpf(mantle_from.x, mantle_to.x, smoothstep(0.6, 1.0, k)),
		move_toward(position.y, mantle_lip.y + minf(hang, mantle_from.y + size.y / 2.0 - mantle_lip.y) - size.y / 2.0, 10.0))
	if mantle_t >= feel.mantle:
		position = mantle_to
		state = NORMAL
		coyote = COYOTE_FRAMES
		air_jump_used = false
		dash_used = false


func _jump(speed: float) -> void:
	velocity.y = -speed
	buffer = 0
	coyote = 0
	jumps += 1
	was_rising_held = true


func _wall_ok(d: int) -> bool:
	if cave == null:
		return _has("climb")
	var ch: String = cave.wall_letter(self, d)
	return ch == "%" or (_has("climb") and CaveTiles.is_solid(ch))


func _grab_ladder() -> void:
	state = CLIMB
	attack_t = -1
	velocity = Vector2.ZERO
	buffer = 0
	collision_mask = 1                           # pass through the ladder's top rung
	position.x = cave.ladder_x(self)
	if iy > 0.5 and not cave.ladder_at(self):
		position.y += 6.0                         # from the top: step down onto the rungs


func _climb_step(steer: float) -> void:
	if buffer > 0 or not cave.ladder_at(self) or (iy > 0.5 and is_on_floor() and not cave.ladder_below(self)):
		state = NORMAL
		collision_mask = 1 | LADDER_LAYER
		if buffer > 0:
			velocity.x = steer * feel.run
			_jump(feel.jump * 0.8)
		elif iy < 0.0:
			velocity.y = -feel.jump * 0.5             # pop up over the top
		return
	velocity = Vector2(steer * feel.climb_side, iy * (feel.climb_up if iy < 0.0 else feel.climb_down))
	if cave.has_method("climb_limit"):
		velocity = cave.climb_limit(self, velocity)    # v3: stay on the roots, whatever their shape
	var was_y := position.y
	move_and_slide()
	if feel.mantle > 0 and iy < 0.0 and (is_on_ceiling() or position.y == was_y):      # his shoulder is under the edge of a hole (or just touches it): round the corner
		for d in [-1.0, 1.0]:
			if not test_move(global_transform.translated(Vector2(d * size.x * 0.8, 0)), Vector2(0, -4)):
				position.x += d * 1.5
				break
	air_jump_used = false
	dash_used = false


func _dash_step() -> void:
	dash_left -= 1
	velocity = Vector2(facing * feel.dash, 0)
	move_and_slide()
	if dash_left <= 0 or is_on_wall():
		state = NORMAL
		dash_cool = feel.dash_cooldown
		velocity.x = facing * feel.run


func _pound_step() -> void:
	velocity = Vector2(0, POUND_SPEED)
	move_and_slide()
	if is_on_floor():
		state = NORMAL
		if cave:
			cave.pounded(self)


func _rope_step(steer: float) -> void:
	if not is_instance_valid(rope):
		state = NORMAL
		return
	rope.pump(steer)
	if buffer > 0:
		var v: Vector2 = rope.release()
		state = NORMAL
		rope = null
		rope_grab_cool = 20
		velocity = v + Vector2(0, -feel.jump * 0.5)
		_jump(-velocity.y)


## Swing the sword: R; UP+R up, DOWN+R down (in the air: the pogo).
func _attack_step() -> void:
	if attack_t >= 0:
		attack_t += 1
		if attack_t >= feel.startup + feel.active + feel.recovery:
			attack_t = -1
			attack_rest = 0
	else:
		attack_rest += 1
	attack_buffer = ATTACK_BUFFER if attack_pressed else maxi(0, attack_buffer - 1)
	if attack_buffer > 0 and attack_t < 0 and hurt_lock == 0 and state not in [DASH, MANTLE, CLIMB, ROPE] and raised == 0.0 and not diving:      # both hands on the roots: no blow
		attack_t = 0
		attack_buffer = 0
		attack_hits.clear()
		if iy > 0.5 and not is_on_floor():
			attack_dir = Vector2i(0, 1)
		elif iy < -0.5:
			attack_dir = Vector2i(0, -1)
		else:
			attack_dir = Vector2i(facing, 0)
			attack_second = attack_rest < COMBO_REST and not attack_second


func attacking() -> bool:
	return attack_t >= feel.startup and attack_t < feel.startup + feel.active


## How far past his body box the sword hits.
func reach() -> float:
	return ATTACK_REACH * STANDS[sheet] / 56.0


## The sword's box while it can hit: what the blade sweeps in the pictures. The slash goes from a little over his head
## to the ground, and in the air a bit under his feet.
func attack_rect() -> Rect2:
	var r := reach()
	var tall: float = STANDS[sheet]
	var foot := position.y + size.y / 2.0
	match attack_dir:
		Vector2i(0, 1):
			return Rect2(position + Vector2(-size.x * 0.75, size.y / 2.0 - 4), Vector2(size.x * 1.5, POGO_REACH))
		Vector2i(0, -1):
			var from := foot - tall * 1.33
			return Rect2(position.x - size.x * (0.75 if facing > 0 else 1.5), from, size.x * 2.25, position.y - size.y / 2.0 - from)
	var top := foot - tall * 1.11
	var wide := size.x / 2.0 + r
	return Rect2(position.x if attack_dir.x > 0 else position.x - wide, top, wide, foot - top + (0.0 if is_on_floor() else tall * 0.1))


## A down strike hit something: bounce, and get the air dash and double jump back.
func pogo() -> void:
	velocity.y = -feel.pogo
	was_rising_held = false
	air_jump_used = false
	dash_used = false
	state = NORMAL


## Pushed aside: a rise ends at once, and for 8 frames he goes where he is sent. No heart, and he can be hurt as before.
func shoved(way: Vector2, speed: float) -> void:
	if state == ROPE and is_instance_valid(rope):
		rope.release()
		rope = null
		rope_grab_cool = 30
	state = NORMAL
	collision_mask = 1 | LADDER_LAYER
	shove_t = SHOVE_FRAMES
	shove = way.x * speed
	velocity.y = maxf(way.y, 0.0) * speed


## Hit by a monster or a hazard. Returns false while flickering (no damage).
func hurt(from: Vector2, amount := 1) -> bool:
	if iframes > 0:
		return false
	iframes = IFRAMES
	hurt_lock = HURT_LOCK
	if state == ROPE and is_instance_valid(rope):
		rope.release()
		rope = null
		rope_grab_cool = 30
	state = NORMAL
	collision_mask = 1 | LADDER_LAYER
	var away := 1.0 if position.x >= from.x else -1.0
	velocity = Vector2(away * HURT_KNOCK_X, -HURT_KNOCK_Y)
	Vitals.hurt(amount >= Vitals.BOSS_HIT)
	return true
