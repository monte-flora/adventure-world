class_name Guardian
extends Node2D
## The fight that guards a Light Stone: what every guardian shares. Each has a hall of its own, one screen of a
## `format: 3` cave (levels/v3/guardian_N_<id>.txt, header `guardian: <id>`, letter `G` = his post), and a script of his
## own (KINDS) that says what he does each frame. Reaching for the Stone in the cave before it leads there.
## The rules: the sword does nothing until the cave's own trick has opened him; one blow never crosses a phase line;
## he guards a post and never crosses a line on the floor; a knockout costs half a second's walk; he ends by release.
## Lengths are squares and frames at 60 fps, x is the column, heights are over the hall's floor.

# --- choices, each switched here (the other two are not confirmed by the user yet, 2026-12-31) ---
const BY_LANTERN := true                         # false: the last blow fells him, no lantern needed
const HEALTH_BAR := true                         # a bar on top of the screen (asked 2026-12-31)
const NARRATOR := false                          # true: the hall file's `says before:` and `says after:` are shown

const KINDS := {"vargoth": "res://caves/guardian_vargoth.gd"}
const T := 32.0
const MERCY_AFTER := 3                           # this many knockouts...
const MERCY := 1.25                              # ...and every warning is longer
const OPENS := 30                                # frames of light to open him...
const SHUTS := 8                                 # ...and to shut again
const RELEASE := 60                              # frames of raised lantern, all told
const RELEASE_NEAR := 4.0
const STOP_HIT := 4
const BARRED := 7                                # frames it throws you back when the sword does not bite
const HURT := 16                                 # frames he shows red and reels from a blow

var cave: CaveV3
var id := ""
var home := 0.0                                  # his post
var line := 0.0                                  # west of it he starts nothing
var feet := 0.0                                  # the floor, in pixels
var x := 0.0
var f := -1.0                                    # the way he faces
var state := ""
var t := 0                                       # frames in this state
var hp := 1
var phase := 1
var full := 1                                    # his health, and where it stops for a moment
var lines: Array[int] = [0]
var trunk := Rect2()                             # what the sword can hurt: x from..., height from..., wide, high
var spent := false                               # tired out: light can open him now
var open := 0.0
var held := 0                                    # frames of the release so far
var struck_t := 99                               # frames since the sword bit
var barred_t := 99                               # frames since it bounced off him
var done := false                                # released, now or on an earlier day


static func flag(what: String, who: String) -> String:
	return "guardian%s:%s" % [what, who]


## The hall that waits behind this cave's Stone, or "". Whoever has finished the cave, before there were guardians too,
## takes the Stone as ever. (Holding the Stone is not enough: Maera
## used to give hers after the first cave, and those saves should meet him too.)
static func waits(c: CaveV3) -> String:
	var who := c.level.setting("guardian")
	if who == "" or c.guardian or not Scenes.args.get("foes", true) or not Scenes.args.get("guardian", true):
		return ""
	for done_file in [c.file, c.level.setting("replaces")]:
		if done_file != "" and Game.flags.get("cave_done:" + done_file, false):
			return ""
	for file in Paths.level_files("v3"):
		var lf := LevelFile.load_file(Paths.level(file))
		if lf.setting("guardian") == who and not lf.find("G").is_empty():
			return file
	return ""


static func make(c: CaveV3, cell: Vector2i) -> Guardian:
	var g: Guardian = load(KINDS[c.level.setting("guardian")]).new()
	g.cave = c
	g.id = c.level.setting("guardian")
	g.home = cell.x
	g.line = float(c.level.setting("line", "0"))
	g.feet = (cell.y + 1) * T
	g.done = Game.flags.get(flag("", g.id), false)
	return g


# ---------------------------------------------------------------- for his own script

func start() -> void:                             # as you find him, and again after a knockout
	pass


func act() -> void:                               # one frame
	pass


func let_go() -> void:                            # the lantern has released him
	pass


func reel() -> void:                              # how he shows a blow (at once: the hit-stop holds everything still)
	pass


func hint() -> String:                            # said over the Hero's head (V3Hints)
	return ""


func go(to: String) -> void:
	state = to
	t = 0


func place(p: float) -> void:
	x = p
	position = Vector2(x * T, feet)


func warn(frames: int) -> int:
	return int(ceilf(frames * (MERCY if losses() >= MERCY_AFTER else 1.0)))


func losses() -> int:
	return int(Game.flags.get(flag("_losses", id), 0))


func met() -> bool:
	return Game.flags.get(flag("_met", id), false)


func hero_x() -> float:
	return cave.hero.position.x / T


func hero_up() -> float:                          # how high his feet are
	return (feet - cave.hero.rect().end.y) / T


func on_the_floor() -> bool:
	return cave.hero.is_on_floor() and hero_up() < 0.2


## A box in the hall from column a to b (either way round) and height low to high.
func box(a: float, b: float, low: float, high: float) -> Rect2:
	return Rect2(minf(a, b) * T, feet - high * T, absf(b - a) * T, (high - low) * T)


func hits(area: Rect2, hearts: int) -> bool:
	if not area.intersects(cave.hero.rect().grow(-3.0)):
		return false
	cave.hurt_hero(Vector2(x * T, feet), hearts)
	return true


func body() -> Rect2:
	return box(x + trunk.position.x, x + trunk.end.x, trunk.position.y, trunk.end.y)


## Does a light reach him, with nothing between?
func in_light() -> bool:
	var b := body()
	return cave.lights().any(func(l):
		var near: Vector2 = l[0].clamp(b.position, b.end)
		return near.distance_to(l[0]) <= l[1] * T and cave.clear_line(l[0], near))


func sound(what: String, pitch := 1.0) -> void:
	Audio.play_sfx(what, pitch)


func music(tune: String) -> void:
	if Audio.track != tune:
		if tune == "":
			Audio.stop_music(2.0)
		else:
			Audio.play_music(tune)


# ---------------------------------------------------------------- the cave calls these

func tick() -> void:
	t += 1
	struck_t += 1
	barred_t += 1
	if barred_t <= BARRED and state != "kneel":                           # his roots clench and throw you back off him
		cave.hero.move_and_collide(Vector2(signf(hero_x() - x) * 5.0, 0))
	if spent and in_light():
		if open == 0.0:
			sound("dash", 1.5)
		open = minf(1.0, open + 1.0 / OPENS)
	elif not spent:
		open = maxf(0.0, open - 1.0 / SHUTS)
	act()


## The sword meets him. True: a down strike bounces off.
func struck(blade: Rect2) -> bool:
	if done or not blade.intersects(body()) or self in cave.hero.attack_hits:
		return false
	cave.hero.attack_hits.append(self)
	var at := blade.get_center().clamp(body().position, body().end)
	if open < 1.0 or hp <= lines[phase - 1]:
		Juice.burst(cave, at, Color("a89c84"), 4, 40.0, 0.3, 2.0, 120.0)
		CaveSound.play("bark")
		barred_t = 0
		return true
	hp = maxi(lines[phase - 1], hp - Forge.sword_damage())
	struck_t = 0
	reel()
	Vitals.lumen_hit()
	cave.juice.hit_stop(STOP_HIT)
	cave.juice.spark(at)
	Juice.burst(cave, at, Color("b8402c"), 9, 110.0, 0.5, 3.0, 260.0)
	Juice.burst(cave, at, Color("94806e"), 8, 130.0, 0.6, 3.0, 260.0)
	CaveSound.play("gore")
	return true


## 1 as the blade bounces off .. 0.
func clenched() -> float:
	return clampf(1.0 - barred_t / 26.0, 0.0, 1.0)


## 1 as the blade bites .. 0 when he has shaken it off.
func hurting() -> float:
	return clampf(1.0 - float(struck_t) / HURT, 0.0, 1.0)


## Held up beside him, all told a second of it: the end.
func releasing() -> bool:
	if cave.hero.raised >= 1.0 and absf(hero_x() - x) <= RELEASE_NEAR:
		held += 1
	return held >= RELEASE


func release() -> void:
	done = true
	spent = false
	Game.flags[flag("", id)] = true
	Game.save()
	let_go()


func knocked_out() -> void:
	if not done:
		Game.flags[flag("_losses", id)] = losses() + 1
		Game.save()


func reset() -> void:
	if done:
		return
	hp = full
	phase = 1
	spent = false
	open = 0.0
	held = 0
	place(home)
	f = -1.0
	start()


## The Stone is in your hand: the cave this hall belongs to is done, under its old name too.
func stone_taken() -> void:
	var from := cave.level.setting("from")
	Game.flags["cave_done:" + from] = true
	var old := LevelFile.load_file(Paths.level(from)).setting("replaces")
	if old != "":
		Game.flags["cave_done:" + old] = true
	Game.save()


## What shows through the dark (v3_look.gd's rim).
func draw_rim(_ci: CanvasItem, _alpha: float) -> void:
	pass


# ---------------------------------------------------------------- the way in

## You reach for the Stone, and it does not come: dust, a shudder, black, and you stand in the hall.
class Summons extends CanvasLayer:
	const HOLD := 50
	const FADE := 20
	var cave: CaveV3
	var to := ""
	var t := 0
	var black := ColorRect.new()

	func _init(c: CaveV3, file: String) -> void:
		cave = c
		to = file
		layer = GloomLight.HUD_LAYER + 1
		black.color = Color(0, 0, 0, 0)
		black.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(black)

	func tick() -> void:
		t += 1
		cave.hero.hurt_lock = 2
		cave.hero.velocity.x = 0.0
		if t == 1:
			Audio.play_sfx("door_locked")
			Audio.stop_music(0.5)
		elif t == 20:
			Audio.play_sfx("boss_phase", 0.6)
		if t % 8 == 1 and t < HOLD:
			cave.juice.shake.add(2, 8)
			cave.juice.dust(cave.roof_above(cave.hero.position) + Vector2(20.0 * sin(t * 2.0), 4), 4)
		cave.light.lantern.radius = lerpf(CaveV3.LANTERN, 60.0, clampf(float(t) / HOLD, 0.0, 1.0))
		black.color.a = clampf(float(t - HOLD) / FADE, 0.0, 1.0)
		if t == HOLD + FADE:
			var a := Scenes.args.duplicate()
			a.erase("text")
			a["file"] = to
			Scenes.goto("cave", a)
