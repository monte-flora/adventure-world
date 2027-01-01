extends Node
## Films a guardian's fight, the bot fighting, a picture of every second step (30 a second) for ffmpeg:
##   godot --path shadowfall --audio-driver Dummy --fixed-fps 60 res://tools/guardian_film.tscn -- --frames=/abs/dir [--site=east]
##       [--start=vigil]    begins at the Vigil's last niche and reaches for the Stone there
##       [--lose]           stands still the first time, so he is knocked out once
##       [--beats="open:guardian.open >= 1.0;kneel:guardian.state == \"kneel\"" --out=/abs/dir]   a still when its words come true
##       [--poses --out=/abs/dir]    every pose alone, three times as big, for counting legs

func physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	var a := Paths.cmdline()
	Game.save_path = Game.TEST_SAVE_PATH
	Game.reset()
	Game.gloom = float(a.get("gloom", 1)) / 3.0
	Scenes.host = self
	if a.has("poses"):
		await _poses(str(a["out"]))
		get_tree().quit()
		return
	if a.has("frames"):
		_frames_of(str(a["frames"]))
	if a.get("start", "") == "vigil":
		Game.flags["guardian_met:vargoth"] = true     # so the Vigil begins at its last niche...
		Scenes.goto("cave", {"file": "v3/stone_1_the_crumbling_vigil.txt"})
		Game.flags.erase("guardian_met:vargoth")      # ...and he still sleeps
		await physics_frames(3)
		var v: CaveV3 = Scenes.screen
		v.hero.set_meta("test", true)
		await physics_frames(50)
		while is_instance_valid(v) and Scenes.screen == v:
			v.hero.ix = 1.0
			for m in v.monsters.get_children():
				if m is CaveMonster and absf(m.position.x - v.hero.position.x) < 80.0 and absf(m.position.y - v.hero.position.y) < 60.0:
					v.hero.ix = 0.0
					v.hero.attack_pressed = Engine.get_physics_frames() % 24 == 0
			await physics_frames(1)
	else:
		Scenes.goto("cave", {"file": "v3/guardian_1_vargoth.txt"})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	cave.hero.set_meta("test", true)
	if a.has("beats"):
		_beats(cave, str(a["beats"]).split(";"), str(a["out"]))
	await physics_frames(70)
	if a.has("lose"):                             # he swings at the bramble, as anyone would, and is thrown down
		var n := 0
		while cave.guardian.losses() == 0 and n < 3600:
			n += 1
			var to: float = 9.5 if cave.guardian.state in ["mound", "rise", "rest", "rush_tell"] else cave.guardian.x
			var d: float = to * 32.0 - cave.hero.position.x
			cave.hero.ix = clampf(d / 30.0, -1.0, 1.0) if absf(d) > 50.0 or cave.guardian.state in ["mound", "rise", "rest"] else 0.0
			cave.hero.attack_pressed = cave.guardian.state == "spent" and n % 24 == 0
			await physics_frames(1)
		cave.hero.ix = 0.0
		await physics_frames(60)
	var bot := GuardianBot.new(cave, {"site": a.get("site", "west")})
	print("won: ", await bot.run(self), "  ", bot.frames / 60, " s, hurt ", bot.hits)
	await physics_frames(100)
	get_tree().quit()


func _frames_of(dir: String) -> void:
	var n := 0
	while true:
		await physics_frames(2)
		await RenderingServer.frame_post_draw
		n += 1
		get_viewport().get_texture().get_image().save_jpg(dir.path_join("f%05d.jpg" % n), 0.92)


func _beats(cave: CaveScene, beats: PackedStringArray, out: String) -> void:
	var left := {}
	for b in beats:
		var e := Expression.new()
		if e.parse(b.substr(b.find(":") + 1)) == OK:
			left[b.get_slice(":", 0)] = e
	while is_instance_valid(cave) and not left.is_empty():
		for n in left.keys():
			if left[n].execute([], cave, false) == true:
				left.erase(n)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
				break
		await get_tree().physics_frame
	print("not seen: ", left.keys())


## [name, state, frame, px walked]: the walk and the rush at eight places of a stride.
func _poses(out: String) -> void:
	Scenes.goto("cave", {"file": "v3/guardian_1_vargoth.txt"})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	var g: Vargoth = cave.guardian
	cave.set_physics_process(false)
	cave.hero.visible = false
	cave.light.visible = false
	cave.look.over.visible = false
	cave.look.rim.get_parent().visible = false
	var want := [["mound", "mound", 5, 0], ["rise_30", "rise", 39, 0], ["rise_60", "rise", 62, 0], ["rest", "rest", 40, 0], ["paw_a", "rush_tell", 6, 0], ["paw_b", "rush_tell", 14, 0], ["aim", "rush_tell", 52, 0],
		["spent", "spent", 30, 0], ["rear", "thorn_tell", 40, 0], ["stamp", "thorns", 8, 0], ["away", "sweep_tell", 36, 0], ["swept", "sweep", 9, 0], ["reel", "flinch", 12, 0], ["bellow", "bellow", 20, 0],
		["kneel", "kneel", 80, 0], ["tree", "stand", 39, 0], ["fall_50", "fall", 60, 0], ["fall_85", "fall", 85, 0], ["fallen", "fallen", 60, 0]]
	for i in 8:
		want.append(["walk_%d" % i, "home", 40, VargothPoses.STRIDE * i / 8.0])
	for i in 8:
		want.append(["rush_%d" % i, "rush", 40, VargothPoses.LEAP * i / 8.0])
	g.scale = Vector2(3, 3)
	g.awake = true
	for w in want:
		g.place(15.0)
		g.position.y = 500
		g.state = w[1]
		g.t = w[2]
		g.gone = w[3]
		g.f = -1.0
		g.open = 1.0 if w[0] in ["spent", "reel"] else 0.0
		g.done = w[1] in ["stand", "fall", "fallen"]
		g.rig.pose = ""
		g._look()
		g.rig.pose = ""
		g._look()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(w[0] + ".png"))
