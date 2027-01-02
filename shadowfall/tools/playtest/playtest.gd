extends Node
## The automated playtester: plays Shadowfall start to end like a player would, and writes what
## happened to <out>/run_<skill>.json for tools/playtest/report.py.
##   godot --path shadowfall --fixed-fps 60 --audio-driver Dummy res://tools/playtest/playtest.tscn -- \
##     --skill=avg|pro|kid|route [--seed=1] [--only=03_blue|throne|castle|castle-route] [--out=/abs/dir] [--no-shots] [--minutes=8]
## The journey: title, then each land in story order: walk the map to each of its Mines (nearest
## first), play the cave with the robot (PlayRobot + KidHands), talk to the land's people; then the
## Shadowgate, the Portal, Nightfall's caves, the 5 castle levels and the Shadow King.
## A leg it can't walk (a gate it hasn't the ability for, the robot stuck) is jumped and reported.
## With a window it takes screenshots (and measures how dark and colourful they are); headless it doesn't.

const LANDS := ["emberhold", "weepingwold", "hollowcrown", "drowned_mere", "wintermarch", "cinder_wastes", "mirefen"]
const SHOTS_PER_AREA := 6
const WALK_SECONDS := 90.0
const T := 32.0

var skill := "kid"
var seed_value := 1
var only := ""
var out_dir := ""
var shots := true
var area_minutes := 8.0
var hands: KidHands
var run := {}
var seen := {}                       # letters / monsters seen so far in the whole run
var frame := 0                        # physics frames since the run began
var _shot_n := 0
var _area: Dictionary = {}
var _area_shots := 0
var _caption := ""


func _ready() -> void:
	var a := Paths.cmdline()
	skill = str(a.get("skill", "kid"))
	seed_value = int(a.get("seed", 1))
	only = str(a.get("only", ""))
	area_minutes = float(a.get("minutes", 8.0))
	out_dir = str(a.get("out", ProjectSettings.globalize_path("res://").path_join("../docs/teen/playtest/run").simplify_path()))
	shots = not a.has("no-shots") and DisplayServer.get_name() != "headless"
	if get_tree().current_scene != self:   # a test drives this runner itself
		return
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Game.save_path = Game.TEST_SAVE_PATH  # never touch the player's save
	DirAccess.remove_absolute(Game.TEST_SAVE_PATH)
	Game.reset()
	Scenes.host = self
	_go.call_deferred()


func _go() -> void:
	await play()
	run["finished"] = true
	print("playtest: wrote ", save())
	get_tree().quit(0)


func _physics_process(_dt: float) -> void:
	frame += 1


func physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func now() -> float:
	return snappedf(frame / 60.0, 0.01)


# ------------------------------------------------------------------ the whole journey

func setup(skill_name: String, s: int) -> void:
	skill = skill_name
	seed_value = s
	hands = KidHands.new(skill, s)
	seed(s)                                  # the game's own randi() (the Shadow King's retries) repeats too
	seen = {}
	run = {"skill": skill, "seed": seed_value, "date": Time.get_datetime_string_from_system(true) + "Z",
		"godot": Engine.get_version_info().string, "model": _model(), "areas": [], "legs": [], "story": [],
		"shots": [], "notes": [], "finished": false}


func _model() -> Dictionary:
	var m := hands.m
	return {"react_ms": [m["react_ms"].x, m["react_ms"].y], "jump_late_frames": m["jump_late"],
		"late_chance": m["late_chance"], "aim_noise": m["aim_noise"],
		"overhold_chance": m["overhold_chance"], "short_hop_chance": m["short_hop_chance"],
		"learn": KidHands.LEARN if skill == "avg" else 1.0,
		"give_up_knockouts": hands.give_up_after(), "area_minutes": area_minutes}


func play() -> void:
	setup(skill, seed_value)
	if only == "throne":                     # --only=throne: just the Shadow King (all 7 stones, Sunfang)
		for st in Game.STONES:
			Game.take_stone(st)
		Castle.forge_sunfang()
		await play_throne()
		return
	if only == "castle-route":               # --only=castle-route: does the robot's planner find start -> key/lever -> door?
		for n in range(1, Castle.LEVELS + 1):
			print("  route castle %d: %s" % [n, await castle_route(n)])
		return
	if only.begins_with("castle"):           # --only=castle: the 5 castle levels in a row; --only=castle3: just level 3
		for n in range(1, Castle.LEVELS + 1):
			if only == "castle" or only == "castle%d" % n:
				await play_castle(n)
		return
	if only != "":
		for f in _all_cave_files():
			if only in f:
				await play_cave(f, "only", Vector2i(-1, -1))
		return
	Scenes.goto("title")
	await physics_frames(30)
	await shot("title", "title screen")
	_story_cards()
	Story.on_map = false                          # the robot can't press through the memories
	var world := WorldMap.load_realm()
	Scenes.goto("overworld")
	await physics_frames(10)
	await shot("start", "the realm at the start")
	for land in LANDS:
		await play_land(world, land)
	await play_endgame(world)


## The opening story cards (rules/data/main_quest.json) as the game shows them, if it does.
func _story_cards() -> void:
	var cards := Quests.story("opening")
	var title = Scenes.screen
	var shown: bool = title != null and title.has_method("showing_story")   # New journey shows them (ui/title.gd)
	for c in cards:
		run["story"].append({"t": now(), "where": "opening" if shown else "opening (in data)", "who": c[0], "text": c[1], "shown": shown})


func _all_cave_files() -> PackedStringArray:
	var out := PackedStringArray()
	for d in ["stone", "caves", "secret", "shadow", "castle", "v3"]:
		out.append_array(Paths.level_files(d))
	return out


func play_land(world: WorldMap, land: String) -> void:
	var todo: Array[Vector2i] = []
	for c in world.cave_of:
		if world.land(c) == land:
			todo.append(c)
	_talk_land(land, "arrive")
	while not todo.is_empty():
		var at := _hero_cell(world)
		todo.sort_custom(func(a, b): return (a - at).length_squared() < (b - at).length_squared())
		var mine: Vector2i = todo.pop_front()
		var file: String = world.cave_of[mine]
		await walk_to(world, mine, file)
		await play_cave(file, land, mine)
		var stone := LevelFile.load_file(Paths.level(file)).setting("stone").strip_edges()
		if stone != "" and stone not in Game.stones:
			Game.take_stone(stone)               # so the journey can go on: reported as not earned
			run["notes"].append("%s: Light Stone '%s' given by the playtester (not earned)" % [file, stone])
	_talk_land(land, "leave")


func _hero_cell(world: WorldMap) -> Vector2i:
	var ow = Scenes.screen
	if ow and "hero" in ow and ow.hero is HeroTop:
		return ow.hero.cell()
	return world.home


## Talk to everyone the land has, the way the game would page through it (first choice each time).
func _talk_land(land: String, when: String) -> void:
	for d in RulesData.get_file("people").get("people", []):
		var pl: Dictionary = d.get("place", {})
		if str(pl.get("land", "")) not in [land, WorldMap.names_id(land)]:
			continue
		if not Conversation.visible(d.id):
			continue
		var c := Conversation.new(d.id)
		var pages := 0
		while not c.done and pages < 14:
			var p := c.page()
			if p != "":
				run["story"].append({"t": now(), "where": land + " (" + when + ")", "who": c.name(), "text": p, "shown": true})
			pages += 1
			if c.is_last_page() and not c.choices().is_empty():
				c.choose(0 if when == "arrive" else c.choices().size() - 1)
			else:
				c.next_page()
		if not c.done:
			c.end()


# ------------------------------------------------------------------ the map

## Walk the hero to the Mine at `to` (its cave opens when he steps on it). Falls back to a jump.
func walk_to(world: WorldMap, to: Vector2i, label: String) -> bool:
	var ow = Scenes.screen
	if not (ow and "hero" in ow and ow.hero is HeroTop):
		Scenes.goto("overworld", {"at": to})
		await physics_frames(5)
		ow = Scenes.screen
	var hero: HeroTop = ow.hero
	var from := hero.cell()
	var leg := {"to": label, "from": [from.x, from.y], "at": [to.x, to.y], "walked": false, "seconds": 0.0,
		"hits": 0, "why": ""}
	run["legs"].append(leg)
	var path := _path(world, from, to)
	if path.is_empty():
		leg["why"] = "no path on the map (a gate or water the hero can't pass yet)"
		return await _jump_to(to, leg)
	var start := frame
	var hearts := Game.hearts
	var i := 0
	var stuck := 0
	var last := hero.position
	while i < path.size():
		if Scenes.current != "overworld" or not is_instance_valid(hero):
			break                                   # he stepped onto the Mine: the cave opened
		if (frame - start) / 60.0 > WALK_SECONDS:
			leg["why"] = "took too long (stuck on the map)"
			break
		var goal := Vector2(path[i]) * T + Vector2.ONE * T / 2.0
		if hero.position.distance_to(goal) < 6.0:
			i += 1
			continue
		hero.drive = (goal - hero.position).normalized()
		_fight_on_map(ow, hero)
		if Game.hearts < hearts:
			leg["hits"] += hearts - Game.hearts
		hearts = Game.hearts
		await physics_frames(1)
		stuck = stuck + 1 if is_instance_valid(hero) and hero.position.distance_to(last) < 0.5 else 0
		if is_instance_valid(hero):
			last = hero.position
		if stuck > 120:
			leg["why"] = "stuck against something on the map"
			break
	leg["seconds"] = snappedf((frame - start) / 60.0, 0.1)
	if Scenes.current in ["cave", "boss"]:
		leg["walked"] = true
		return true
	return await _jump_to(to, leg)


func _jump_to(to: Vector2i, leg: Dictionary) -> bool:
	Scenes.goto("overworld", {"at": to})
	await physics_frames(3)
	var ow = Scenes.screen
	ow._arrive(to)                                # step onto the Mine
	await physics_frames(2)
	return Scenes.current in ["cave", "boss"]


func _fight_on_map(ow, hero: HeroTop) -> void:
	for m in ow.monsters:
		if is_instance_valid(m) and m.position.distance_to(hero.position) < 1.6 * T:
			hero.facing = (m.position - hero.position).normalized()
			hero.drive = Vector2.ZERO
			hero.attack()
			return


## Breadth-first over squares the hero can stand on now; Mines, the Portal and the Secret Mine are
## only stepped on as the goal (so he doesn't fall into another cave on the way).
func _path(world: WorldMap, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var prev := {a: a}
	var q: Array[Vector2i] = [a]
	var out: Array[Vector2i] = []
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == b:
			while c != a:
				out.push_front(c)
				c = prev[c]
			return out
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if prev.has(n) or not world.walkable(n):
				continue
			if n != b and world.at(n) in "MSPC":
				continue
			prev[n] = c
			q.append(n)
	return out


# ------------------------------------------------------------------ one cave

func _new_area(file: String, land: String, kind: String) -> Dictionary:
	var lf := LevelFile.load_file(Paths.level(file))
	var r := {"file": file, "name": lf.setting("name", file.get_file()), "land": land, "kind": kind,
		"theme": lf.theme(), "dark": lf.setting("dark") == "yes", "stone": lf.setting("stone"),
		"order": run["areas"].size() + 1, "started": now(), "completed": false, "gave_up": false,
		"why": "", "frames": 0, "seconds": 0.0, "hits": [], "knockouts": [], "near_misses": [],
		"rewards": [], "new": [], "lines": [], "shots": [], "robot_log": []}
	run["areas"].append(r)
	_area = r
	_area_shots = 0
	return r


func play_cave(file: String, land: String, mine: Vector2i) -> Dictionary:
	if Scenes.current != "cave" or Scenes.screen == null or Scenes.screen.get("file") != file:
		var args := {"file": file, "guardian": false}
		if mine.x >= 0:
			args["mine"] = mine
			args["realm"] = "nightfall" if file.begins_with("shadow/") else "light"
		if file.begins_with("v3/"):
			CaveV3.lend_powers(file)
		Scenes.goto("cave", args)
		await physics_frames(2)
	var cave: CaveScene = Scenes.screen
	var r := _new_area(file, land, file.get_slice("/", 0))
	if cave is CaveV3 and cave.guardian:
		return await _play_guardian(cave, r)
	return await _play_level(cave, r, false, null)


## A guardian's hall: GuardianBot fights him until the Stone is in hand, the hands' knockouts run out, or 60 s go by
## without a blow. Odd seeds fight from the east side of the hall, even ones from the west.
func _play_guardian(cave: CaveV3, r: Dictionary) -> Dictionary:
	Game.hearts = Game.max_hearts
	hands.deaths = 0
	var bot := GuardianBot.new(cave, {"site": "east" if seed_value % 2 else "west", "hands": hands})
	PlayWatch.pair(cave, cave, r, seen, func(kind, d): _on_area_event(kind, d))
	_entry_shot.call_deferred()
	var start := frame
	var fighting := [true]
	var keeper := func() -> void:
		while fighting[0] and skill == "route":
			Game.hearts = Game.max_hearts
			await get_tree().physics_frame
	keeper.call()
	var losses: int = bot.g.losses()
	var won := false
	while not won and r["why"] == "":
		won = await bot.run(self, int(area_minutes * 3600))
		if won:
			break
		hands.deaths = bot.g.losses() - losses if is_instance_valid(bot.g) else hands.deaths
		if bot.stalled:
			r["why"] = "robot: no blow for %d s" % (bot.patience / 60)
		elif bot.frames >= int(area_minutes * 3600):
			r["why"] = "over %d minutes" % int(area_minutes)
		elif not is_instance_valid(cave) or cave.leaving:
			r["why"] = "robot: left the hall"
		elif hands.deaths >= hands.give_up_after():
			r["why"] = "%d knockouts" % hands.deaths
	fighting[0] = false
	r["completed"] = won
	r["gave_up"] = not won
	return await _close_level(r, start, PackedStringArray(), false)


## Plays a cave scene with the robot, watched. castle: the boss screen's level (key, door).
func _play_level(cave: CaveScene, r: Dictionary, castle: bool, boss: Node) -> Dictionary:
	Game.hearts = Game.max_hearts
	var bot := PlayRobot.new(cave, hands, castle, boss)
	hands.attach(cave.hero, cave)
	hands.deaths = 0
	var ws := PlayWatch.pair(cave, cave, r, seen, func(kind, d): _on_area_event(kind, d))
	_entry_shot.call_deferred()
	var limit := int(area_minutes * 3600)
	var start := frame
	var keeper := func() -> void:
		while is_instance_valid(cave) and not bot._done():
			if skill == "route":
				Game.hearts = Game.max_hearts
			hands.deaths = r["knockouts"].size()        # avg learns from each knockout here
			if r["knockouts"].size() >= hands.give_up_after():
				bot.gave_up = true
				r["why"] = "%d knockouts" % r["knockouts"].size()
			elif frame - start > limit:
				bot.gave_up = true
				r["why"] = "over %d minutes" % int(area_minutes)
			await get_tree().physics_frame
	keeper.call()
	var ok: bool = await bot.run(self, 600)
	r["completed"] = ok and not bot.gave_up
	r["gave_up"] = bot.gave_up
	if not ok and r["why"] == "":
		r["why"] = "robot: " + (bot.log[-1] if bot.log.size() > 0 else "no route")
	bot.gave_up = true                           # stops the keeper
	return await _close_level(r, start, bot.log, castle)


## The place is over: what came of it, back to the map, and its line.
func _close_level(r: Dictionary, start: int, log: PackedStringArray, castle: bool) -> Dictionary:
	r["outcome"] = outcome(r)
	r["bumps"] = V3Flyer.bumps                    # shoves of a sexton: no heart lost
	r["robot_log"] = Array(log.slice(maxi(0, log.size() - 8)))
	r["seconds"] = snappedf((frame - start) / 60.0, 0.1)
	await physics_frames(2)
	if not castle and Scenes.current == "cave":    # didn't walk out: back to the map by hand
		var back := {}
		if Scenes.args.has("mine"):
			back = {"at": Scenes.args["mine"], "realm": Scenes.args.get("realm", "light")}
		Scenes.goto("overworld", back)
		await physics_frames(3)
	if get_tree().current_scene == self:
		save()                                     # after every place: a run cut short keeps what it saw
	print("  %s %-38s %s  hits %d  ko %d  bumps %d  %.0fs %s" % [skill, r["file"], "ok  " if r["completed"] else "FAIL",
		r["hits"].size(), r["knockouts"].size(), V3Flyer.bumps, r["seconds"], "" if r["completed"] else "[%s] %s" % [r["outcome"], r["why"]]])
	if OS.has_environment("ROBOT_LOG") and not r["completed"]:
		print("    log " + " | ".join(log.slice(maxi(0, log.size() - 25))))
	return r


## done; too hard (a kid's knockouts ran out: difficulty); robot can't (no route or stuck: the robot
## has no rope, dash or wall climb, so this says nothing about difficulty); timed out (unclear).
static func outcome(r: Dictionary) -> String:
	if r["completed"]:
		return "done"
	if str(r["why"]).ends_with("knockouts") or str(r["why"]).ends_with("losses"):
		return "too hard"
	if str(r["why"]).begins_with("over "):
		return "timed out"
	return "robot can't"


func _entry_shot() -> void:
	if not shots:
		return
	await physics_frames(30)
	await shot("entry", "entry")


func _on_area_event(kind: String, d: Dictionary) -> void:
	if kind == "first_hit":
		shot.call_deferred("hit", "first hit: " + str(d.get("cause", "")))
	elif kind == "knockout" and _area["knockouts"].size() <= 1:
		shot.call_deferred("ko", "first knockout: " + str(d.get("cause", "")))
	elif kind == "reward":
		shot.call_deferred("reward", str(d.get("kind", "")))


# ------------------------------------------------------------------ the end of the game

func play_endgame(world: WorldMap) -> void:
	# the Shadowgate: the Portal needs all 7 stones (and truesight to reach)
	var portal := world._first("P")
	if portal.x >= 0:
		await walk_to(world, portal, "the Portal")
	if Scenes.current != "overworld" or Scenes.screen.realm != "nightfall":
		run["notes"].append("the Portal didn't take the hero to Nightfall; jumped there")
		Scenes.goto("overworld", {"realm": "nightfall"})
		await physics_frames(5)
	await shot("nightfall", "Nightfall (the Umbral Reach)")
	var night := WorldMap.load_nightfall()
	var todo: Array[Vector2i] = []
	for c in night.cave_of:
		todo.append(c)
	todo.sort()
	for mine in todo:
		await walk_to(night, mine, night.cave_of[mine])
		await play_cave(night.cave_of[mine], "umbral_reach", mine)
		if Scenes.current != "overworld" or Scenes.screen.realm != "nightfall":
			Scenes.goto("overworld", {"realm": "nightfall", "at": mine})
			await physics_frames(3)
	# the castle: Nightfall's C square opens castle level 1
	var castle := night._first("C")
	if castle.x < 0:
		run["notes"].append("Nightfall's map has no castle square (C): no way in on foot; jumped to castle 1")
	else:
		await walk_to(night, castle, "the Shadow Castle")
		if Scenes.current != "boss":
			run["notes"].append("castle square %s: stepping on it didn't open the castle; jumped to castle 1" % str(castle))
	for n in range(1, Castle.LEVELS + 1):
		await play_castle(n)
	await play_throne()


## The planner's check of a castle level (no physics): a route from the start to the key (or next
## to the lever), and from there to the door. "ok", or which leg has no route.
func castle_route(n: int) -> String:
	Scenes.goto("boss", {"castle": n})
	await physics_frames(3)
	var boss = Scenes.screen
	var bot := PlayRobot.new(boss.cave, KidHands.new("pro", 1), true, boss)
	var first: Array = boss.key_cells.filter(func(c): return bot.standable(c)) if not boss.key_cells.is_empty() else bot._goals_next_to("L")
	var to_key := bot.route(first)
	if to_key.is_empty() and bot.here() not in first:
		return "no route to the key/lever"
	if first.is_empty():
		return "no key/lever cell"
	var at: Vector2i = to_key[-1][1] if not to_key.is_empty() else bot.here()
	boss.cave.hero.position = boss.cave._cell_spot(at)
	boss.has_key = true
	boss.cave.pull_lever()
	var to_door := bot.route(bot._goals_on("D"))
	return "ok (%d + %d moves)" % [to_key.size(), to_door.size()] if not to_door.is_empty() else "no route from the key to the door"


func play_castle(n: int) -> void:
	Scenes.goto("boss", {"castle": n})
	await physics_frames(3)
	var boss = Scenes.screen
	var r := _new_area(Castle.file(n), "castle", "castle")
	_watch_captions(boss, r)
	await _play_level(boss.cave, r, true, boss)


## Captions on the boss screen (castle levels and the throne) are story beats: keep each new one.
func _watch_captions(boss: Node, r: Dictionary) -> void:
	_caption = ""
	while is_instance_valid(boss) and Scenes.screen == boss:
		var c: String = boss.caption
		if c != "" and c != _caption:
			_caption = c
			r["lines"].append({"t": snappedf(now() - r["started"], 0.1), "text": c})
			run["story"].append({"t": now(), "where": r["name"], "who": "caption", "text": c, "shown": true})
			if r["kind"] == "throne":
				shot.call_deferred("story", c.left(40))
		await get_tree().physics_frame


func play_throne() -> void:
	Scenes.goto("boss")
	await physics_frames(3)
	var boss = Scenes.screen
	boss.set_meta("test", true)
	var r := _new_area("throne", "castle", "throne")
	r["name"] = "The Shadow King"
	_watch_captions(boss, r)
	var bot := ThroneBot.new()
	var hook := KidHands.Hook.new()
	hook.hands = hands
	hook.late = true
	hook.process_physics_priority = 100
	boss.add_child(hook)
	var start := frame
	var losses := 0
	hands.deaths = 0
	var phase := 0
	var hearts := Game.hearts
	await shot("entry", "the throne room")
	while (frame - start) < int(area_minutes * 3600):
		var f: ThroneFight = boss.fight
		if f.won:
			break
		if boss.losses > losses:
			losses = boss.losses
			r["knockouts"].append({"t": snappedf((frame - start) / 60.0, 0.1), "cause": "the Shadow King (phase %d)" % phase})
			hearts = Game.hearts
			hands.deaths = losses
			if losses >= hands.give_up_after():
				r["gave_up"] = true
				r["why"] = "%d losses" % losses
				break
		if f.phase != phase:
			phase = f.phase
			r["new"].append({"t": snappedf((frame - start) / 60.0, 0.1), "what": "Shadow King phase %d" % phase})
		if Game.hearts < hearts:
			r["hits"].append({"t": snappedf((frame - start) / 60.0, 0.1), "cause": "the Shadow King (phase %d)" % phase,
				"attack": f.state, "hazards": f.hazards.map(func(z): return z.get("kind", ""))})
		hearts = Game.hearts
		bot.drive(f)
		hands.before(f.hero)
		hook.hero = f.hero
		await get_tree().physics_frame
	r["completed"] = boss.fight.won
	r["outcome"] = outcome(r)
	r["seconds"] = snappedf((frame - start) / 60.0, 0.1)
	r["frames"] = frame - start
	if r["completed"]:
		await physics_frames(200)
		await shot("ending", "he falls: the ending")
	print("  %s %-38s %s  hits %d  losses %d  %.0fs" % [skill, "throne", "ok  " if r["completed"] else "FAIL",
		r["hits"].size(), losses, r["seconds"]])


# ------------------------------------------------------------------ screenshots and how they look

## Saves the screen as a jpg (and a small thumb) and measures it. Nothing headless.
func shot(tag: String, what: String) -> void:
	if not shots or (_area and _area_shots >= SHOTS_PER_AREA and tag != "ending"):
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	_area_shots += 1
	_shot_n += 1
	var name := "%03d_%s_%s" % [_shot_n, skill, tag]
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("shots"))
	var full: Image = img.duplicate()
	full.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	full.save_jpg(out_dir.path_join("shots/%s.jpg" % name), 0.8)
	var th: Image = img.duplicate()
	th.resize(240, 135, Image.INTERPOLATE_BILINEAR)
	th.save_jpg(out_dir.path_join("shots/%s_t.jpg" % name), 0.7)
	var s := {"name": name, "tag": tag, "what": what, "t": now(), "area": _area.get("name", "map"),
		"order": _area.get("order", 0)}
	s.merge(measure(img))
	run["shots"].append(s)
	if _area:
		_area["shots"].append(name)


## Brightness, contrast, colourfulness and how much is near black (0..1 each), plus an 8 × 8
## grey thumbprint to spot screens that look the same.
static func measure(img: Image) -> Dictionary:
	var small: Image = img.duplicate()
	small.convert(Image.FORMAT_RGB8)
	small.resize(96, 54, Image.INTERPOLATE_BILINEAR)
	var n := 0.0
	var sum := 0.0
	var sum2 := 0.0
	var black := 0.0
	var rg := []
	var yb := []
	for y in small.get_height():
		for x in small.get_width():
			var c := small.get_pixel(x, y)
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum += l
			sum2 += l * l
			n += 1.0
			if l < 0.08:
				black += 1.0
			rg.append(c.r - c.g)
			yb.append(0.5 * (c.r + c.g) - c.b)
	var mean := sum / n
	var sd := sqrt(maxf(0.0, sum2 / n - mean * mean))
	var print8: Image = small.duplicate()
	print8.resize(8, 8, Image.INTERPOLATE_BILINEAR)
	var fp := []
	for y in 8:
		for x in 8:
			fp.append(int(print8.get_pixel(x, y).get_luminance() * 15.0))
	return {"brightness": snappedf(mean, 0.001), "contrast": snappedf(sd, 0.001),
		"colourful": snappedf(_colourful(rg, yb), 0.001), "near_black": snappedf(black / n, 0.001), "print": fp}


## Hasler and Süsstrunk's colourfulness, on 0..1 colours (about 0.0 grey to 0.4+ very colourful).
static func _colourful(rg: Array, yb: Array) -> float:
	var mrg := 0.0
	var myb := 0.0
	for v in rg:
		mrg += v
	for v in yb:
		myb += v
	mrg /= rg.size()
	myb /= yb.size()
	var srg := 0.0
	var syb := 0.0
	for v in rg:
		srg += (v - mrg) * (v - mrg)
	for v in yb:
		syb += (v - myb) * (v - myb)
	srg = sqrt(srg / rg.size())
	syb = sqrt(syb / yb.size())
	return sqrt(srg * srg + syb * syb) + 0.3 * sqrt(mrg * mrg + myb * myb)


func save(path := "") -> String:
	if path == "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		path = out_dir.path_join("run_%s.json" % skill)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(run, "\t"))
	f.close()
	return path
