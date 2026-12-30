class_name KidHands
extends RefCounted
## How a player's hands turn what they mean to press into what they press (the playtester's skill).
## The robot decides what to press; KidHands, seeded, makes it late and wobbly like a 7-8 year old:
##   pro  presses exactly what the robot means, at once (frame-perfect).
##   route  pro with endless hearts: can the robot find its way at all? If not, avg's failures there say
##        nothing about difficulty ("robot can't").
##   kid  the model below. Every number is here so the report can quote it.
## Kid model (simple on purpose, all from one seeded RandomNumberGenerator, so a run repeats):
##   - thinks before each move: stands still REACT_MS (350-500 ms)
##   - reacts late: an attack, or setting off after a trap goes quiet, comes REACT_MS late
##   - presses jump 0-JUMP_LATE frames late, and now and then (LATE_CHANCE) a lot later
##   - aims each jump off: a steering bias of about AIM_NOISE (of full stick) while in the air
##   - holds a direction too long (OVERHOLD_CHANCE): keeps pushing 4-12 frames after meaning to stop
##   - lets go of jump early sometimes (SHORT_HOP_CHANCE): a short hop
##   - gives up a place after GIVE_UP knockouts (all hearts lost): "a kid would be stuck here"
##   avg  the average teen or adult who plays games (difficulty pass 2026-12-29): the same model with AVG's
##        numbers: reacts in 200-300 ms (human ~250 ms), small timing and aim mistakes, and learns: after
##        each knockout in a place every mistake gets LEARN times rarer and smaller (never under LEARN_FLOOR).
##        Gives up a place after 12 knockouts, so "tries" (knockouts + 1) can be counted up to 12.

const REACT_MS := Vector2(350.0, 500.0)
const JUMP_LATE := 5                  # frames
const LATE_CHANCE := 0.12
const LATE_EXTRA := Vector2i(6, 12)
const AIM_NOISE := 0.3
const OVERHOLD_CHANCE := 0.3
const OVERHOLD := Vector2i(4, 12)
const SHORT_HOP_CHANCE := 0.15
const SHORT_HOP := Vector2i(5, 10)
const GIVE_UP := {"kid": 3, "avg": 12, "pro": 8, "route": 999}
const AVG := {"react_ms": Vector2(200.0, 300.0), "jump_late": 2, "late_chance": 0.06, "late_extra": Vector2i(4, 8),
	"aim_noise": 0.15, "overhold_chance": 0.12, "short_hop_chance": 0.06}
const LEARN := 0.8                    # avg: mistakes after each knockout in the same place
const LEARN_FLOOR := 0.4

var skill := "pro"
var m := {"react_ms": REACT_MS, "jump_late": JUMP_LATE, "late_chance": LATE_CHANCE, "late_extra": LATE_EXTRA,
	"aim_noise": AIM_NOISE, "overhold_chance": OVERHOLD_CHANCE, "short_hop_chance": SHORT_HOP_CHANCE}
var deaths := 0                       # knockouts in this place so far (the runner sets it): avg learns from them
var rng := RandomNumberGenerator.new()
# what the robot means right now (kept apart from what the hero gets)
var _ix := 0.0
var _iy := 0.0
var _held := false
# the hands' own state
var _jump_wait := -1                  # frames until a late jump press goes in
var _attack_wait := -1
var _aim := 0.0
var _over_ix := 0.0
var _over_left := 0
var _hop_left := -1
var _was_air := false
var log := PackedStringArray()        # every random choice, for the repeatability test


func _init(skill_name := "pro", seed_value := 1) -> void:
	skill = skill_name
	rng.seed = seed_value
	if skill == "avg":
		m = AVG


## A human's hands (kid or avg), not the frame-perfect pro.
func is_kid() -> bool:
	return skill not in ["pro", "route"]


## How much of the model's mistakes are left: 1.0, or less once avg has learned from knockouts here.
func slip() -> float:
	return maxf(LEARN_FLOOR, pow(LEARN, deaths)) if skill == "avg" else 1.0


func give_up_after() -> int:
	return GIVE_UP.get(skill, 8)


## Frames a player takes to react (0 for pro).
func react_frames() -> int:
	if not is_kid():
		return 0
	var f := int(round(rng.randf_range(m["react_ms"].x, m["react_ms"].y) * 60.0 / 1000.0))
	log.append("react %d" % f)
	return f


## Before the hero's step: take what the robot set as its wish, hand the hero the kid's version.
## h is a HeroSide (cave) or an ArenaHero (throne): both have ix, jump_pressed, jump_held, attack_pressed.
func before(h) -> void:
	_ix = h.ix
	_held = h.jump_held
	if "iy" in h:
		_iy = h.iy
	if not is_kid():
		return
	# jump: late, sometimes very late
	if h.jump_pressed:
		h.jump_pressed = false
		var k := slip()
		_jump_wait = rng.randi_range(0, m["jump_late"])
		if rng.randf() < m["late_chance"] * k:
			_jump_wait += rng.randi_range(m["late_extra"].x, m["late_extra"].y)
		_aim = rng.randfn(0.0, m["aim_noise"] * k)
		_hop_left = rng.randi_range(SHORT_HOP.x, SHORT_HOP.y) if rng.randf() < m["short_hop_chance"] * k else -1
		log.append("jump late %d aim %.2f hop %d" % [_jump_wait, _aim, _hop_left])
	if _jump_wait == 0:
		h.jump_pressed = true
		h.jump_held = true
	if _jump_wait >= 0:
		_jump_wait -= 1
	# attack: a reaction, late
	if h.attack_pressed and _attack_wait < 0:
		_attack_wait = react_frames() / 2              # half: they already see the monster coming
	h.attack_pressed = false
	if _attack_wait == 0:
		h.attack_pressed = true
	if _attack_wait >= 0:
		_attack_wait -= 1
	# holding a direction too long
	if absf(_over_ix) > 0.1 and absf(_ix) < 0.1 and _over_left == 0 and rng.randf() < m["overhold_chance"] * slip():
		_over_left = rng.randi_range(OVERHOLD.x, OVERHOLD.y)
		log.append("overhold %d" % _over_left)
	if _over_left > 0 and absf(_ix) < 0.1:
		_over_left -= 1
		h.ix = signf(_over_ix)
	else:
		_over_left = 0
		_over_ix = _ix
	# aim wobble while in the air
	var air: bool = not (h.on_floor if "on_floor" in h else h.is_on_floor())
	if air:
		h.ix = clampf(h.ix + _aim, -1.0, 1.0)
	elif _was_air:
		_aim = 0.0
	_was_air = air
	# a short hop: let go early
	if _hop_left >= 0 and _jump_wait < 0:
		_hop_left -= 1
		if _hop_left < 0:
			_held = false
		h.jump_held = h.jump_held and _hop_left >= 0
	elif _jump_wait >= 0:
		h.jump_held = false


## After the hero's step: give back what the robot set, so a robot that set a button once still sees it.
func after(h) -> void:
	h.ix = _ix
	h.jump_held = _held
	if "iy" in h:
		h.iy = _iy


## A node that calls before() ahead of the hero's physics step and after() after it.
class Hook extends Node:
	var hands: KidHands
	var hero
	var late := false

	func _physics_process(_dt: float) -> void:
		if not is_instance_valid(hero):
			return
		if late:
			hands.after(hero)
		else:
			hands.before(hero)


## Puts the hooks round a hero (it must already be in the tree).
func attach(hero: Node, parent: Node) -> void:
	for late in [false, true]:
		var k := Hook.new()
		k.hands = self
		k.hero = hero
		k.late = late
		k.process_physics_priority = 100 if late else -100
		parent.add_child(k)
