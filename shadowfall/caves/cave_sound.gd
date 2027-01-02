class_name CaveSound
extends Node
## What you hear in a cave: its tune, a bed of moving air, far-off drips and bats, and everything the Hero does.
## It only listens: once a frame it looks at the Hero and the cave and plays what has changed, so their code
## stays free of sound. Blows are the exception (CaveJuice: hit, hurt, spark, chips, slam).
## The sounds: audio/render/render_cave_sfx.py. The tunes: audio/render/cave_music.py.

const LAND_TUNES := ["weepingwold", "hollowcrown", "drowned_mere", "wintermarch", "cinder_wastes", "mirefen", "umbral_reach"]
const LANDS_LIKE := {"shadowgate": "umbral_reach"}
const COLD := ["wintermarch"]
const HOT := ["cinder_wastes"]
const STRIDE := ["run", "walk", "raise_walk", "shove", "drag", "crawl"]
const TAKES := {"step_earth": 4, "step_stone": 4, "step_water": 4, "cut": 3, "drip": 3, "stroke": 2, "bark": 3, "gore": 3}
const BED := 0.4                                  # how loud the air is, under everything
const BED_FADE := 0.6                             # s
const DRIP := Vector2(1.8, 6.0)                   # s between drips...
const FAR := Vector2(9.0, 22.0)                   # ...and between bats, gusts and creaks
const DRONE_FAR := 11.0                           # tiles: a sexton's wings are heard from ten, before it is seen
const DRONE := 0.5
const CHIME := 0.45
const HUM := 0.4
const FELL := 0.5                                 # tiles: a shorter drop than this is a step

static var _last := {}                            # sound -> the take it had last, so none comes twice running

var cave
var bed: AudioStreamPlayer
var drone: AudioStreamPlayer                      # the nearest sexton's wings; null in a cave without one
var thread: AudioStreamPlayer                     # the nearest web line; null in a cave without one
var chime: AudioStreamPlayer                      # the prize's one note; null in a cave without one
var air := "bed_wind"                             # what the bed plays out of the water
var step_on := "step_earth"
var far: Array = ["bats", "gust", "creak"]
var _bed_now := ""
var _was := {}
var _paces := -1
var _top := INF                                   # the highest he has been since he left the ground
var _drip := 2.0
var _far := 7.0


func _init(c) -> void:
	cave = c
	name = "sound"
	var land := land_of(c)
	if land in COLD:
		air = "bed_cold"
		far = ["gust", "gust", "creak"]
	elif land in HOT:
		air = "bed_ember"
		far = ["gust", "bats"]
	if c.level.setting("kit") == "workings" or (c.level.setting("kit") == "" and land in ["hollowcrown", "umbral_reach", "wintermarch", "cinder_wastes"]):
		step_on = "step_stone"
	bed = AudioStreamPlayer.new()
	bed.bus = "SFX"
	add_child(bed)
	if not c.level.find("f").is_empty() and c is CaveV3:
		drone = _voice("sexton_drone")
	if c is CaveV3 and not c.level.find("y").is_empty():
		thread = _voice("thread_hum")
	if c is CaveV3 and not (c.level.find("*").is_empty() and c.level.find("G").is_empty()):
		chime = _voice("prize_note")
		chime.pitch_scale = V3Prize.pitch(c)


func _voice(what: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.stream = Audio.bed(what)
	p.volume_linear = 0.0
	p.autoplay = true
	add_child(p)
	return p


## How loud a thing is where he stands: 1 beside him, 0 from `far` tiles on.
static func near(c, at: Vector2, far_off: float) -> float:
	return pow(clampf(1.0 - c.hero.position.distance_to(at) / (far_off * HeroSide.T), 0.0, 1.0), 1.5)


## Moves a voice's loudness a step. Only when it changes: each time it is set Godot frees the old one two frames later,
## and its sound thread can crash on that (seen twice in CI, where frames go by far faster than 60 a second).
func _loud(p: AudioStreamPlayer, to: float, step: float) -> void:
	if not is_equal_approx(p.volume_linear, to):
		p.volume_linear = move_toward(p.volume_linear, to, step)


func _wings() -> void:
	var loud := 0.0
	var pitch := 1.0
	for m in cave.monsters.get_children():
		if m is V3Flyer and not m.is_queued_for_deletion() and near(cave, m.position, DRONE_FAR) > loud:
			loud = near(cave, m.position, DRONE_FAR)
			pitch = 1.26 if m.mood in [V3Flyer.NOTICE, V3Flyer.TELL] else (0.8 if m.mood == V3Flyer.DAZE else 1.0)
	_loud(drone, loud * DRONE, 0.03)
	drone.pitch_scale = move_toward(drone.pitch_scale, pitch, 0.02)


func _ready() -> void:
	Audio.play_music(tune_of(cave))
	_lay(air)
	_was = _look()


func _exit_tree() -> void:
	Audio.muffled = false


static func land_of(c) -> String:
	var land: String = c.level.setting("land")
	if land == "":
		land = WorldMap.realm_id(str(Scenes.args.get("land", "")))
	return LANDS_LIKE.get(land, land)


## The cave's own tune: `music:` in its file, else the tune named like its file, else its land's, else the old one.
static func tune_of(c) -> String:
	for id: String in [c.level.setting("music"), c.file.get_file().get_basename().lstrip("0123456789_").trim_prefix("stone_1_"), land_of(c)]:
		if id != "" and Audio.has_tune("cave_" + id):
			return "cave_" + id
	return "cave"


## Plays a sound, another take of it than last time, and never at quite the same pitch.
static func play(sound: String, volume := 1.0, pitch := 1.0) -> void:
	var takes: int = TAKES.get(sound, 1)
	var file := sound
	if takes > 1:
		var n := randi_range(1, takes)
		if n == _last.get(sound, 0):
			n = n % takes + 1
		_last[sound] = n
		file = "%s_%d" % [sound, n]
	Audio.play_sfx(file, pitch * randf_range(0.95, 1.05), volume)


func _lay(what: String) -> void:
	if what == _bed_now:
		return
	_bed_now = what
	bed.stream = Audio.bed(what)
	bed.volume_linear = 0.0
	bed.play()
	create_tween().tween_property(bed, "volume_linear", BED, BED_FADE)


## All that is listened to, this frame.
func _look() -> Dictionary:
	var h: HeroSide = cave.hero
	var v3: bool = cave is CaveV3
	return {"floor": h.is_on_floor(), "jumps": h.jumps, "swing": h.attack_t, "state": h.state,
		"deep": v3 and cave.deep(h), "under": v3 and cave.under(h), "stroke": h.sprite.animation == "swim" and h.sprite.frame in [2, 3],
		"wet": v3 and cave._wading(h), "rush": v3 and not (cave.draining.is_empty() and cave.filling.is_empty()),
		"lit": cave.niches.values().count(true) if v3 else 0,
		"bats": cave.roosts.any(func(r): return r.state == V3Light.Roost.FLY) if v3 else false}


func _physics_process(dt: float) -> void:
	if cave.hero == null or cave.leaving:
		return
	var h: HeroSide = cave.hero
	var now := _look()
	var was := _was
	_was = now
	_water(now, was)
	_feet(h, now, was)
	if now.swing >= 0 and (was.swing < 0 or now.swing < was.swing):
		play("swing_b" if h.attack_second or h.attack_dir.y != 0 else "swing_a", 0.8)
	if now.state != was.state:
		match now.state:
			HeroSide.DASH:
				play("rush")
			HeroSide.MANTLE, HeroSide.ROPE, HeroSide.CLIMB:
				play("grip", 0.7)
	if now.rush and not was.rush:
		play("water_rush")
	if now.lit > was.lit:
		play("flame")
	if now.bats and not was.bats:
		play("bats", 2.2, 1.1)
	_cave_itself(dt, now.under)
	if drone:
		_wings()
	if thread:
		_loud(thread, cave.webs.humming() * HUM, 0.02)
	if chime:
		_loud(chime, cave.look.prize.loud() * CHIME * (0.6 if now.under else 1.0), 0.01)


func _water(now: Dictionary, was: Dictionary) -> void:
	if now.deep != was.deep:
		if now.deep:
			play("splash_in", clampf(0.35 + absf(cave.hero.velocity.y) / 900.0, 0.35, 1.0))
		else:
			play("splash_out", 0.8)
	if now.under != was.under:
		Audio.muffled = now.under
		_lay("bed_under" if now.under else air)
		if now.under:
			play("bubbles")
	if now.stroke and not was.stroke:
		play("stroke", 0.9, 0.85 if now.under else 1.0)


func _feet(h: HeroSide, now: Dictionary, was: Dictionary) -> void:
	if now.jumps > was.jumps:
		play("leap")
	if not now.floor:
		_top = minf(_top, h.position.y)
	elif not was.floor:
		var fell := (h.position.y - _top) / HeroSide.T
		if h.crouch > 0:
			play("heavy_landing")
		elif fell > FELL:
			play("step_water" if now.wet else "touch_down", clampf(0.4 + fell / 6.0, 0.4, 1.0))
	if now.floor or now.deep:
		_top = h.position.y
	var anim := str(h.sprite.animation)
	var foot := -1                                 # which half of the stride (a boot lands on pictures 0 and 4)
	if (now.floor and anim in STRIDE and absf(h.velocity.x) > 10.0) or (h.state == HeroSide.CLIMB and h.velocity != Vector2.ZERO):
		foot = h.sprite.frame / 4 if h.sprite.sprite_frames.get_frame_count(anim) == 8 else h.sprite.frame / 3
	if foot >= 0 and foot != _paces and was.floor == now.floor:
		if h.state == HeroSide.CLIMB:
			if foot == 0:                                 # every other hand
				play("grip", 0.5)
		elif anim == "drag" or anim == "shove":
			play("drag")
		else:
			play("step_water" if now.wet else step_on, 1.0 if anim == "run" else 0.6)
	_paces = foot


## Drips, and now and then something further off. Under water you hear neither.
func _cave_itself(dt: float, under: bool) -> void:
	if under:
		return
	_drip -= dt
	_far -= dt
	if _drip <= 0.0:
		_drip = randf_range(DRIP.x, DRIP.y)
		if air != "bed_ember":
			play("drip", randf_range(0.3, 1.0), randf_range(0.85, 1.15))
	if _far <= 0.0:
		_far = randf_range(FAR.x, FAR.y)
		play(far.pick_random(), randf_range(0.5, 1.0))
