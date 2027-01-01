class_name Vargoth
extends Guardian
## The first guardian: Vargoth the Thornwarden, a great old stag of bramble, root and bone, in the hall past the Crumbling
## Vigil. You cannot cut him in the dark, and the lantern you hold up ties your hands: light a glow cap, stand by it, and
## let him rush you there. Spent and standing in light, the roots on him draw back and the sword bites.
## At rest he guards his post; stand in the hall and he rushes; come close and he sweeps; from half his strength he also
## raises thorns under you. At the end he kneels, and it is the lantern that lets him go.
## Numbers: the design's own, replayed by caves/tests/check_vargoth.py. Everything he does is a state with its frames.

const HP := 36
const TRUNK := Rect2(-2.0, 0.75, 4.0, 2.5)
const RISE := 90
const WATCH := [90, 40, 24]                      # frames on the floor before he rushes: the first time ever, phase 1, 2
const DARK := 110                                # ...and this much longer in phase 1 while no cap burns: it is light he hates
const FAR := 16.5                                # east of this he only watches (or sweeps)
const RUSH_TELL := 66                            # (54 until the roots hung two squares lower: the climb out of his way is longer)
const RUSH_SPEED := 11.0
const RUSH_OVER := 3.0                           # he stops with his chest this far past you
const RUSH_BOX := [-3.0, 1.5, 3.0]               # antlers, hind end, height
const RUSH_STOPS := 5.0                          # the furthest west: his antlers reach the wall
const SPENT := 104                               # getting down off the roots, and two blows
const TURN := 24
const WALK := [4.0, 5.0, 2.5]                    # home, by phase
const SWEEP_NEAR := 5.5
const SWEEP_WAIT := 20
const SWEEP_TELL := 40
const SWEEP := 10
const SWEEP_REST := 30
const SWEEP_BOX := [1.0, 5.0, 1.6]
const THORN_TELL := 54
const THORNS := 30
const THORN_SPENT := 80                          # from the stamp
const THORN_BOX := [2.0, 1.75]                   # either side, height
const FLINCH := 24
const BELLOW_TELL := 50
const BELLOW := 40
const KNEEL := 60
const STAND := 40                                # the end: he stands to his full height...
const FALL := 100                                # ...and falls as a tree falls
const STONE_FROM := 21.0
const STONE_TO := Vector2i(13, 12)
const STONE_ROLLS := 170

var rig := GuardianRig.new()
var watch := 0                                   # frames you have stood on his floor
var first := false                               # his very first rush: he looks at you longer
var near := 0
var goal := 0.0                                  # where this rush ends
var speed := 0.0
var gone := 0.0                                  # px he has walked: his steps go with the ground, not the clock
var thorns := 0.0                                # the middle of the squares they come up in
var _shows := false                              # the caps burn for you, this first time
var _seen_open := false                          # light has opened him since he last turned away
var _turns := 0
var _was_lit := [false, false]
var _stir := 0.0                                 # light touches him while he has strength: the roots on him shy from it
var awake := false                               # you have crossed the line
var _bar := 1.0                                  # the pale end of his health bar, running down after a blow
var stone := -1                                  # frames the Stone has rolled
var bellows := 0
var _came_home := 999                            # frames since he reached his post
var day: LightPool                               # the hall seen whole, once


func _ready() -> void:
	rig.setup("vargoth", cave)
	add_child(rig)


func start() -> void:
	full = HP
	hp = HP
	lines = [18, 0, 0]
	trunk = TRUNK
	watch = 0
	near = 0
	bellows = 0
	awake = false
	_shows = not Game.flags.get("learned:guardian", false)
	_seen_open = false
	_turns = 0
	_came_home = 999
	rig.strands = 3
	go("rest" if met() else "mound")


func reset() -> void:
	super()
	if done:                                      # he fell here on an earlier day
		place(home)
		go("fallen")
		t = 9999
		_after_the_fall()
		if cave.letter(STONE_TO) != "*" and not _stone_gone():
			cave.set_letter(STONE_TO, "*")


func _stone_gone() -> bool:
	return Game.flags.get("cave_done:" + cave.level.setting("from"), false)


# ---------------------------------------------------------------- what he does

func act() -> void:
	_the_caps()
	match state:
		"mound", "rest":
			_rest()
		"rise":
			if t == 60:
				sound("pound", 0.7)
				cave.juice.shake.add(2, 6)
			if t % 9 == 1:
				cave.juice.dust(Vector2((x - 1.6 + 0.4 * (t / 9.0)) * T, feet - 40.0), 4)
			if t >= RISE:
				Game.flags[flag("_met", id)] = true
				Game.save()
				go("rest")
		"rush_tell":
			if t in [2, 26]:
				sound("land", 0.6)
				cave.juice.dust(Vector2((x + 1.6 * f) * T, feet), 5)
			if t >= warn(RUSH_TELL):
				goal = maxf(RUSH_STOPS, hero_x() - RUSH_OVER)
				speed = 0.0
				sound("dash", 0.5)
				go("rush")
		"rush":
			_rush()
		"spent":
			if t >= SPENT:
				spent = false
				go("thorn_tell" if phase == 2 else "turn")
		"thorn_tell":
			if t == 1:
				thorns = clampf(hero_x(), 4.0, 24.0)
			if t in [1, 16, 32]:
				sound("land", 0.5)
			if t % 7 == 1:
				cave.juice.dust(Vector2((thorns - 1.5 + (t / 7) % 4) * T, feet), 3)
			if t >= warn(THORN_TELL):
				sound("pound")
				cave.juice.shake.add(2, 8)
				spent = true
				go("thorns")
		"thorns":
			if t <= THORNS:
				hits(box(thorns - THORN_BOX[0], thorns + THORN_BOX[0], 0.0, THORN_BOX[1]), 1)
			if t >= THORN_SPENT:
				spent = false
				go("turn")
		"flinch":
			if t >= FLINCH:
				go("turn")
		"turn":
			if t == TURN / 2:
				f = signf(home - x) if absf(home - x) > 0.1 else -1.0
			if t >= TURN:
				go("home")
		"home":
			_walk_home()
		"sweep_tell":
			if t == 1:
				sound("door_locked", 1.4)
			if t >= warn(SWEEP_TELL):
				sound("boss_slash")
				go("sweep")
		"sweep":
			hits(box(x + SWEEP_BOX[0] * f, x + SWEEP_BOX[1] * f, 0.0, SWEEP_BOX[2]), 1)
			if t >= SWEEP:
				go("sweep_rest")
		"sweep_rest":
			if t >= SWEEP_REST:
				near = 0
				go("home" if x < home else "rest")
		"bellow_tell":
			f = -1.0
			if t >= BELLOW_TELL:
				sound("boss_phase", 0.8 if phase == 2 else 0.5)
				cave.juice.shake.add(2 if phase == 2 else 1, BELLOW)
				_wake_the_bats()
				rig.strands = 4 - phase
				go("bellow")
		"bellow":
			if t >= BELLOW:
				go("rest" if phase == 2 else "kneel")
				if phase == 3 and not BY_LANTERN:
					release()
		"kneel":
			_hint()
			if t > KNEEL and releasing():
				release()
		"stand":
			if t in [2, 12, 22]:                      # the last roots let go
				sound("dash", 1.5)
				rig.strands = 0
			if t >= STAND:
				go("fall")
		"fall":
			if t > 20 and hero_x() > 15.0 and hero_x() < home + 2.0:      # he steps back from under it
				cave.hero.move_and_collide(Vector2(-3.6 * T / 60.0, 0))
			if t >= FALL:
				_lands()
		"fallen":
			_fallen()
	_music()
	_check_strength()
	_look()


func _music() -> void:
	if done:
		music(CaveSound.tune_of(cave) if _stone_gone() else "")
	elif phase == 3 and state in ["bellow_tell", "bellow", "kneel"]:
		music("")
	else:
		music("boss" if awake and state != "rise" else "")


## Awake, he looks at you. On the floor of his hall long enough: a rush. Too near: the antlers.
func _rest() -> void:
	if not awake:
		if hero_x() <= line:
			return
		awake = true
		if state == "mound":
			first = true
			sound("door_locked")
			if NARRATOR:
				cave.look.say(cave.level.setting("says before"))
			go("rise")
			return
	f = -1.0
	if absf(hero_x() - x) < 2.4 and hero_up() < 2.0:                 # nobody stands inside him
		cave.hero.move_and_collide(Vector2(-8.0 * T / 60.0, 0))
	if _sweeps():
		return
	watch = watch + 1 if on_the_floor() and hero_x() > line and hero_x() <= FAR else 0
	var dark: int = DARK if phase == 1 and not first and not cave.caps.any(func(c): return c.burning()) else 0
	if watch >= (WATCH[0] if first else WATCH[phase]) + dark:
		watch = 0
		first = false
		go("rush_tell")


func _sweeps() -> bool:
	var ahead := (hero_x() - x) * f
	near = near + 1 if ahead > -0.5 and ahead < SWEEP_NEAR and hero_up() < 3.0 else 0
	if near >= SWEEP_WAIT:
		near = 0
		go("sweep_tell")
		return true
	return false


func _rush() -> void:
	speed = minf(RUSH_SPEED, speed + RUSH_SPEED / 6.0)
	if x - goal < 1.0:
		speed = maxf(3.0, RUSH_SPEED * (x - goal))     # the last square is a skid
		cave.juice.dust(Vector2((x - 1.0) * T, feet), 2)
	_step_to(maxf(goal, x - speed / 60.0))
	hits(box(x + RUSH_BOX[0], x + RUSH_BOX[1], 0.0, RUSH_BOX[2]), 2)
	if x <= goal:
		sound("pound")
		cave.juice.shake.add(3, 10)
		cave.juice.dust(Vector2((x - 1.5) * T, feet), 12)
		spent = true
		go("spent")


func _step_to(p: float) -> void:
	gone += absf(p - x) * T
	place(p)


func _walk_home() -> void:
	if phase < 3 and _sweeps():
		return
	var by: float = WALK[phase - 1] / 60.0
	_step_to(move_toward(x, home, by))
	if x == home:
		near = 0
		if bellows < phase - 1:                      # one for each line he has come to
			bellows += 1
			go("bellow_tell")
		else:
			go("rest")


## His strength is at a line: he reels, and goes home to do what comes next.
func _check_strength() -> void:
	if phase < 3 and hp <= lines[phase - 1] and state != "flinch":
		phase += 1
		Game.flags["learned:guardian"] = true
		spent = false
		go("flinch")


## The second time they go out through the roof for good.
func _wake_the_bats() -> void:
	for b in cave.roosts:
		if phase == 2:
			b.wake()
		else:
			b.leave()


## No words: the hall shows how he is beaten. Only when he has knelt a long time: the button, as a picture.
func hint() -> String:
	return Controls.key("tool") if state == "kneel" and t > 960 and cave.hero.raised < 1.0 else ""


## Until you have once brought him down a line, both caps burn as you come in: his first charge ends in their light and
## you see what it does to him. Then they die, and breathe spores: lighting them is up to you, once for every charge. One
## that wakes wakes him.
func _the_caps() -> void:
	var fresh := false
	for i in cave.caps.size():
		var c: V3Light.Cap = cave.caps[i]
		c.bright = true
		if _shows and not done:
			c.left = V3Light.Cap.BURN + V3Light.Cap.FADE
		elif not _was_lit[i] and c.left > 0:
			fresh = true
		_was_lit[i] = c.left > 0
	if open >= 1.0:
		_seen_open = true
	if state == "turn" and t == 1:
		_turns += 1
	if state == "turn" and (_seen_open or _shows and _turns >= 2):        # what it took to open him is spent: dark again
		_shows = false
		_seen_open = false
		sound("dash", 0.6)
		CaveSound.play("gust", 2.0)
		for c in cave.caps:
			c.left = mini(c.left, V3Light.Cap.FADE)
	if fresh and awake and state == "rest" and hero_x() > line and hero_x() <= FAR:
		sound("door_locked", 0.8)
		watch = 999


func _hint() -> void:
	if t > 480 and t % 14 == 0 and cave.hero.raised < 1.0:             # the flame leans to him
		var way := signf(x - hero_x())
		var p := Juice.burst(cave, cave.hero.position + cave.hero.lamp_at(), Color("e8a04a"), 3, 30.0, 0.9, 2.0, -10.0)
		p.direction = Vector2(way, -0.2)
		p.spread = 12.0


# ---------------------------------------------------------------- the end

func let_go() -> void:
	go("stand")


func _lands() -> void:
	sound("pound", 0.7)
	sound("boss_defeat", 0.7)
	cave.juice.shake.add(6, 20)
	for i in 9:
		cave.juice.dust(Vector2((16.5 + i) * T, feet), 12)
	for b in cave.brackets:
		if b.up():
			b.tip()
	_after_the_fall()
	day.radius = 60.0
	stone = 0
	if NARRATOR:
		cave.look.say(cave.level.setting("says after"))
	go("fallen")


## Every light in the hall comes on, and the door stands open.
func _after_the_fall() -> void:
	for c in cave.caps:
		c.kept = true
	for b in cave.roosts:
		b.state = V3Light.Roost.LEFT
		b.t = 999
	for r in cave.roots:
		r.open = 1.0
		cave._root_letters(r, ".")
	if day == null:
		day = cave.light.add_crystal(cave, Vector2(15.0 * T, 7.0 * T), 760.0)


func _fallen() -> void:
	day.radius = move_toward(day.radius, 760.0, 6.0)
	for r in cave.roots:
		r.dark = 0
	if stone < 0:
		return
	stone += 1
	if stone in [20, 62, 98]:
		sound("land", {20: 1.6, 62: 1.3, 98: 1.0}[stone])
	if stone >= STONE_ROLLS:
		stone = -1
		cave.set_letter(STONE_TO, "*")
		if cave.cell_rect(STONE_TO).grow(1.0).intersects(cave.hero.rect()):
			cave._take(STONE_TO, "*")


## Where the Stone is on its way out of him: along the floor, slower and slower, with two small hops.
func stone_at() -> Vector2:
	var k := clampf(stone / float(STONE_ROLLS), 0.0, 1.0)
	var hop := 0.0
	for h in [[20, 42, 9.0], [62, 36, 5.0]]:
		var u: float = (stone - h[0]) / float(h[1])
		if u > 0.0 and u < 1.0:
			hop = 4.0 * h[2] * u * (1.0 - u)
	return Vector2(lerpf(STONE_FROM, STONE_TO.x + 0.5, 1.0 - pow(1.0 - k, 2.2)) * T, feet - 12.0 - hop)


# ---------------------------------------------------------------- how he looks

const EMBER := Color("e8a04a")
const WHITE_GOLD := Color("fff4d6")
const GLOW := Color(0.80, 0.88, 0.92)            # the Stone in him
const BANDS := [[455, 318, 505, 640], [600, 322, 560, 648], [625, 322, 700, 652], [765, 292, 690, 648], [790, 290, 850, 600]]      # roots round his trunk: from, to


func _look() -> void:
	rig.flip = f
	rig.open = open if not done else 1.0
	rig.squeeze = 1.0
	if state == "turn" and signf(home - x) != 0.0 and absf(home - x) > 0.1:
		rig.squeeze = maxf(0.3, absf(cos(PI * t / TURN)))
	elif state in ["rest", "bellow_tell"] and _came_home < TURN:         # and round again, to face the door
		rig.squeeze = maxf(0.3, absf(cos(PI * _came_home / TURN)))
		rig.flip = 1.0 if _came_home < TURN / 2 else -1.0
	_came_home = 0 if state == "home" else _came_home + 1
	rig.foot = Vector2(-48.0, 0.0)
	if state == "fall":
		rig.topple = VargothPoses.TOPPLED * pow(float(t) / FALL, 2.6)
	elif state == "fallen":
		rig.topple = VargothPoses.TOPPLED
	else:
		rig.topple = 0.0
	reel()
	var p := VargothPoses.of(self)
	if state == "fallen" and t > 9000:
		p[2] = 1
	rig.show_pose(p[0], p[1], p[2])


## Red, and knocked back off the blade.
func reel() -> void:
	rig.tint = Color.WHITE.lerp(Color(3.4, 0.45, 0.35), hurting())
	rig.position.x = (signf(x - hero_x()) * 9.0 + 2.5 * sin(struck_t * 2.4)) * hurting()
	rig.queue_redraw()


## Bone shows through the dark, bramble hardly.
const SHOWS := {"antlers": 0.5, "skull": 0.6, "trunk": 0.3, "trunk_open": 0.4}


func strength() -> float:
	return float(hp) / full


## On his trunk, in the figure's own picture: the Stone's glow between the ribs, the pale roots that bind him, the
## strands he drags.
func draw_on(ci: Node2D) -> void:
	_stir = move_toward(_stir, 1.0 if not spent and not done and in_light() else 0.0, 0.05)
	var grip := clenched()
	var k := maxf(smoothstep(0.0, 1.0, open), _stir * (0.22 + 0.1 * sin(rig.clock * 0.5))) * (1.0 - grip) if not done else 1.0
	if not _stone_out():
		var mid := rig.shown("trunk", rig.point(rig.data["hollow"]))
		var wide := lerpf(26.0, 10.0, strength())
		for i in 12:
			ci.draw_circle(mid, wide * 1.5 * (1.0 - i / 12.0), Color(GLOW, (0.018 + 0.03 * k) * (1.0 + 0.2 * sin(rig.clock * 0.05))))
	if done:
		return
	for i in BANDS.size():
		var b: Array = BANDS[i]
		var a := rig.point([b[0], b[1]])
		var z := rig.point([b[2], b[3]])
		for side in [0, 1]:                            # each half draws back to its own end and lifts away from him
			var pts := PackedVector2Array()
			var from := a if side == 0 else z
			var to := z if side == 0 else a
			for j in 8:
				var u := j / 7.0 * lerpf(0.52, 0.16, k)
				var q := from.lerp(to, u) + Vector2(2.6 * sin(u * 7.0 + i * 2.0), 0)
				q += Vector2(6.0 * k * sin(j * 0.9 + i), (-7.0 if side == 0 else 7.0) * k * sin(j / 7.0 * PI))
				pts.append(rig.shown("trunk", q))
			cave.look.strip(ci, pts, 2.6 + 2.0 * grip, 1.3 + grip, V3Look.PALE.darkened(0.34 * (1.0 - k) * (1.0 - grip)).lerp(Color.WHITE, 0.6 * grip), "pale", i * 23.0)
	for i in rig.strands:
		var top := rig.shown("trunk", rig.point([[610, 630], [745, 600], [830, 590]][i]))
		var bend := Vector2(top.x - (5.0 + 3.0 * i) * f, -2.0)              # down to the floor, and dragged along it
		var pts := PackedVector2Array()
		for j in 12:
			var u := minf(1.0, j / 7.0)
			pts.append(top.lerp(bend, u) + Vector2(2.5 * sin(u * 6.0 + i * 2.0 + rig.clock * 0.03) - f * maxf(0.0, j - 7.0) * (4.0 + i), -1.5 * sin(j * 1.3) * float(j > 7)))
		cave.look.strip(ci, pts, 2.0, 0.7, V3Look.PALE.darkened(0.4).lerp(Color.WHITE, 0.6 * _begs()), "pale", i * 31.0)


## At the kneel, after a while: his last roots show pale.
func _begs() -> float:
	return (0.5 + 0.5 * sin(t * 0.08)) if state == "kneel" and t > 480 else 0.0


func _stone_out() -> bool:
	return done and state == "fallen"


func _eye() -> float:
	if state == "fallen":
		return clampf(1.0 - (t - 10) / 90.0, 0.0, 1.0)
	if state == "mound":
		return 0.8
	if state == "rest" and first and t in range(8, 16):                 # he looks at you; they close, and open
		return 0.0
	return 1.0


## A dead cap's spores stream to the flame you carry.
func _spores(ci: CanvasItem) -> void:
	if not awake or done or Game.flags.get("learned:guardian", false):
		return
	var to := cave.hero.position + cave.hero.lamp_at()
	for c in cave.caps:
		var from := cave.cell_rect(c.cell).get_center()
		if c.left > 0 or from.distance_to(to) > 9.0 * T:
			continue
		for i in 16:
			var u := fposmod(rig.clock * 0.009 + i / 16.0, 1.0)
			var p := from.lerp(to, u * u * (3.0 - 2.0 * u)) + Vector2(0, -34.0 * sin(u * PI)) + Vector2(sin(i * 2.4 + u * 6.0), cos(i * 1.7 + u * 7.0)) * 9.0 * (1.0 - u)
			var a := sin(u * PI)
			ci.draw_circle(p, 5.0, Color(V3Light.GLOW, 0.22 * a))
			ci.draw_circle(p, 1.8, Color(V3Light.GLOW.lerp(EMBER, u), 0.95 * a))


func draw_rim(ci: CanvasItem, dark: float) -> void:
	for c in cave.caps:
		V3Light.draw_blaze(ci, c, rig.clock)
	_spores(ci)
	var base := global_position
	if not rig.at.is_empty():
		if dark > 0.02:
			var here := Transform2D(0.0, base)
			for n in rig.order:
				var a: float = SHOWS.get(n, 0.26) * dark * (rig.open if n == "trunk_open" else 1.0)
				if a > 0.0:
					rig.draw_part(ci, n, Color(1, 1, 1, a), here)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		var at := base + rig.shown("skull", rig.point(rig.data["eye"]))
		var hot := clampf((t - 24) / 20.0, 0.0, 1.0) if state == "rush_tell" else (1.0 if state == "rush" else 0.0)
		var col := EMBER.lerp(WHITE_GOLD, hot)
		var a := _eye() * lerpf(0.75, 1.0, maxf(dark, hot))
		for i in 4:
			ci.draw_circle(at, (9.0 + 5.0 * hot) - i * 2.0, Color(col, 0.07 * a))
		ci.draw_circle(at, 1.9 + 0.5 * hot, Color(col, a))
		if not _stone_out():
			var mid := base + rig.shown("trunk", rig.point(rig.data["hollow"]))
			var wide := lerpf(26.0, 10.0, strength())
			for i in 5:
				ci.draw_circle(mid, wide * (1.3 - i * 0.22), Color(GLOW, 0.05 * dark))
	if state in ["thorn_tell", "thorns"]:
		_draw_thorns(ci)
	if stone >= 0:
		_draw_stone(ci)
	if HEALTH_BAR and awake and not done:
		_bar = maxf(strength(), _bar - 0.004) if struck_t > HURT else maxf(strength(), _bar)
		ci.draw_rect(Rect2(278, 38, 404, 12), Color(0, 0, 0, 0.75))
		ci.draw_rect(Rect2(280, 40, 400.0 * _bar, 8), Color("d8c8a8"))      # what the last blows took
		ci.draw_rect(Rect2(280, 40, 400.0 * strength(), 8), Color("8f2a20").lerp(Color("ff5a3c"), hurting()))
		for l in lines:
			if l > 0:
				ci.draw_rect(Rect2(279 + 400.0 * l / full, 38, 2, 12), Color("120a08"))


const STONE := [["8fa1ae", [[-11, 1], [-7, -9], [0, -13], [8, -9], [11, 1], [7, 9], [-3, 11]]], ["dfe8ec", [[-11, 1], [-7, -9], [0, -13], [-2, -2]]], ["c3d0d8", [[0, -13], [8, -9], [5, 0], [-2, -2]]],
	["aebdc8", [[-11, 1], [-2, -2], [1, 8], [-3, 11]]], ["f4f8f8", [[-7, -8], [-1, -11], [-3, -4]]]]


## Pale cracks under you, then black thorn as high as your chest.
func _draw_thorns(ci: CanvasItem) -> void:
	var x0 := (thorns - THORN_BOX[0]) * T
	var n := 9
	if state == "thorn_tell":
		var grown := clampf(t / 24.0, 0.0, 1.0)
		for i in n:
			var px := x0 + (i + 0.5) * 128.0 / n
			var q := Vector2(px, feet)
			var tall := (3.0 + 5.0 * V3Look.rnd(Vector2i(i, 3))) * grown
			ci.draw_line(q + Vector2(-5, 1), q + Vector2(6.0 * grown, 2.0 + i % 2), Color(V3Look.BONE, 0.85 * grown), 1.5)
			ci.draw_line(q, q + Vector2((i % 3 - 1) * 2.0, -tall), Color(V3Look.BONE, 0.5 * grown), 1.0)
		return
	var up := clampf(t / 3.0, 0.0, 1.0) * (1.0 - smoothstep(float(THORNS), THORNS + 14.0, float(t)))
	if up <= 0.0:
		return
	for i in n:
		var key := Vector2i(i, 7)
		var q := Vector2(x0 + (i + 0.5) * 128.0 / n, feet + 3.0)
		var tall := (42.0 + 16.0 * V3Look.rnd(key)) * up
		if cave.look.stamp(ci, "thorns", q, key, {"scale": 1.0 + 0.25 * V3Look.rnd(key), "squash": up, "tint": Color(1.0, 0.86, 0.74)}):
			continue
		var lean := (V3Look.rnd(key, 1) - 0.5) * 22.0
		var bow := (V3Look.rnd(key, 2) - 0.5) * 14.0
		var last := q
		for j in range(1, 7):
			var u := j / 6.0
			var p := q + Vector2(lean * u + bow * sin(u * PI), -tall * u)
			ci.draw_line(last, p, Color("2e2426"), lerpf(7.0, 1.5, u))
			ci.draw_line(last + Vector2(-1.5, 0), p + Vector2(-1, 0), Color("6b5650"), 1.0)
			var barb := (7.0 - 4.0 * u) * (1.0 if j % 2 == 0 else -1.0)
			ci.draw_line(p, p + Vector2(barb, -4.0), Color("94806e"), 1.5)
			last = p


func _draw_stone(ci: CanvasItem) -> void:
	var at := stone_at()
	for i in 7:
		ci.draw_circle(at, 54.0 - i * 7.0, Color(GLOW, 0.03))
	var turned := (at.x - STONE_FROM * T) / 11.0
	for face in STONE:                                 # a rough lump of milky crystal
		var pts := PackedVector2Array()
		for q in face[1]:
			pts.append(at + Vector2(q[0], q[1]).rotated(turned))
		ci.draw_colored_polygon(pts, Color(face[0]))


## The line on his floor: shed antlers and small bones, half sunk in dust.
func _draw() -> void:
	draw_set_transform(-position)
	for i in 11:
		var key := Vector2i(i, 21)
		var at := Vector2((line - 0.9 + 1.8 * i / 10.0) * T, feet + 1.0)
		if i % 4 == 1:
			for s in [[0, 0, 14, -7], [6, -3, 9, -12], [10, -5, 17, -11]]:
				draw_line(at + Vector2(s[0], s[1]), at + Vector2(s[2], s[3]), Color("8d8370"), 2.0)
		else:
			var long := 5.0 + 6.0 * V3Look.rnd(key)
			draw_line(at, at + Vector2(long, -3.0 * V3Look.rnd(key, 1)), Color("7a705e"), 2.5)
	draw_set_transform(Vector2.ZERO)
