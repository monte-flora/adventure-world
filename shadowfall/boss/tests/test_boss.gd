extends TestCase
## The castle road and the Shadow King: every phase can be reached, and a scripted player
## (ThroneBot) beats him.

const DT := 1.0 / 60.0


## Runs a fight with the bot until it ends or `seconds` pass. Returns the fight.
func _bot_fight(seed_value: int, seconds := 240.0) -> ThroneFight:
	var f := ThroneFight.new(seed_value)
	var bot := ThroneBot.new()
	for i in int(seconds * 60.0):
		bot.drive(f)
		f.tick(DT)
		if f.won or f.lost:
			break
	return f


func test_castle_has_five_levels() -> void:
	var files := Castle.files()
	check_eq(files.size(), 5, "castle levels")
	for i in files.size():
		var lf := LevelFile.load_file(Paths.level(files[i]))
		check(lf.error == "", "%s loads: %s" % [files[i], lf.error])
		check(lf.find("S").size() == 1 and lf.find("D").size() == 1, files[i] + " has a start and a door")
	check(Castle.file(1).begins_with("castle/1_"), "the gate is first")
	check_eq(Castle.next(1), {"castle": 2}, "the gate leads to level 2")
	check_eq(Castle.next(5), {}, "the battlements lead to the throne")


func test_sunfang_forged_at_the_gate() -> void:
	for s in Game.STONES:
		Game.take_stone(s)
	Scenes.goto("boss", {"castle": 1})
	await physics_frames(2)
	check(Game.flags.get("sunfang", false), "Sunfang is forged at the gate")
	check_eq(Castle.sword_damage(), 7, "Sunfang hits for 7")
	Game.flags["light_shards"] = 2
	check_eq(Castle.sword_damage(), 9, "each light shard adds 1")
	check(Scenes.screen.cave != null, "the gate plays as a cave")


func test_castle_door_leads_on() -> void:
	Scenes.goto("boss", {"castle": 5})
	await physics_frames(2)
	var screen = Scenes.screen
	var door: Vector2i = screen.cave.level.find("D")[0]
	var key: Vector2i = screen.cave.level.find("K")[0]
	screen.cave.hero.position = (Vector2(door) + Vector2(0.5, 0.5)) * LevelFile.TILE
	await physics_frames(3)
	check(Scenes.screen == screen and screen.door_open_t < 0.0, "without the key the great door holds")
	check_eq(screen.caption, screen.locked_line(), "and says why, grimly")
	screen.cave.hero.position = (Vector2(key) + Vector2(0.5, 0.5)) * LevelFile.TILE
	await physics_frames(2)
	check(screen.has_key, "the key is taken")
	screen.cave.hero.position = (Vector2(door) + Vector2(0.5, 0.5)) * LevelFile.TILE
	await physics_frames(3)
	check(screen.door_open_t >= 0.0, "with the key the door opens")
	await physics_frames(int(screen.DOOR_OPEN_TIME * 60) + 6)
	check(Scenes.screen != screen and Scenes.screen.fight != null, "the last door opens the throne room")


## Every castle door is shut until you find its key (K) or pull its lever (L).
func test_every_castle_door_is_locked() -> void:
	for i in range(1, Castle.LEVELS + 1):
		var lf := LevelFile.load_file(Paths.level(Castle.file(i)))
		check(lf.find("K").size() + lf.find("L").size() > 0, "castle %d has a key or a lever" % i)
	Scenes.goto("boss", {"castle": 2})
	await physics_frames(2)
	var screen = Scenes.screen
	check(not screen.has_key, "level 2's door starts shut")
	var lever: Vector2i = screen.cave.level.find("L")[0]
	screen.cave.hero.attack_hits.append(lever)   # as if the sword struck it
	await physics_frames(2)
	check(screen.has_key, "the lever unbars the door")


func test_blade_phase() -> void:
	var f := ThroneFight.new(1)
	for i in 300:
		f.tick(DT)
	check(f.state != "intro", "the intro ends")
	check_eq(f.phase, 1, "phase 1: Blade")
	f.state = "stuck"                            # his sword is stuck: cut him
	f.hero.pos = Vector2(f.king.x - 60, f.hero.pos.y)
	f.hero.facing = 1
	f.hero.attack_pressed = true
	for i in 12:
		f.tick(DT)
	check_eq(f.hp, ThroneFight.MAX_HP - 7, "a Sunfang cut takes 7")


func test_eclipse_phase() -> void:
	var f := ThroneFight.new(2)
	f.state = "idle"
	f.hp = ThroneFight.PHASE_2_AT + 1
	f._hurt_king(7)
	check_eq(f.phase, 2, "60%: phase 2, Eclipse")
	Game.hearts = 999                            # nobody dodges here
	for i in 150:
		f.tick(DT)
	check(f.dark, "the room goes dark")
	var seen := {}
	for i in 600:
		f.tick(DT)
		seen[f.state] = true
	for s in ["vanish", "shimmer", "rise", "exposed", "echo", "cast"]:
		check(seen.has(s), "he does " + s)
	check(f.echoes.size() == 2 and f.echoes[0] != f.echoes[1], "he calls 2 lieutenants")


## His glowing eyes sit on the eyes of his sheet (the drawn one, or the painted one if it is installed).
func test_eyes_on_the_face_in_every_pose() -> void:
	Scenes.goto("boss")
	await physics_frames(2)
	var s = Scenes.screen
	s.set_physics_process(false)
	var img: Image = ArtSheet.texture("shadow_king").get_image()
	for anim in ["idle", "float", "cast", "summon", "blade", "hurt"]:
		s.king_spr.play(anim)
		s.king_spr.pause()
		for i in s.king_spr.sprite_frames.get_frame_count(anim):
			if anim == "hurt" and i == 0:                # all white: no eyes to compare with
				continue
			s.king_spr.frame = i
			s.king_spr.flip_h = false
			var right: PackedVector2Array = s.king_eyes()
			s.king_spr.flip_h = true
			var left: PackedVector2Array = s.king_eyes()
			var cell := Vector2(ArtSheet.region("shadow_king", anim, i).position)
			for k in 2:
				var at: Vector2 = s.king_spr.transform.affine_inverse() * right[k] - s.king_spr.offset + Vector2(ArtSheet.cell("shadow_king")) / 2.0
				var c := img.get_pixelv(Vector2i((cell + at).floor()))
				check(c.a > 0.5 and c.b > 0.25 and c.b > c.g * 1.5, "%s %d: eye %d is on violet (%s)" % [anim, i, k, c.to_html()])
				check(is_equal_approx(left[k].x - s.king_spr.position.x, s.king_spr.position.x - right[k].x), "%s %d: mirrored when he turns" % [anim, i])
				check_eq(left[k].y, right[k].y, "%s %d: as high" % [anim, i])


func test_fall_phase() -> void:
	var f := ThroneFight.new(3)
	f.phase = 2
	f.state = "exposed"
	f.hp = ThroneFight.PHASE_3_AT + 3
	f._hurt_king(7)
	check_eq(f.state, "seen", "30%: he sees whose fire you carry")
	check(f.events.any(func(e): return "child of Vesperane" in e.get("text", "")), "and says so")
	for i in 60 * 5:
		f.tick(DT)
		if f.phase == 3:
			break
	check_eq(f.phase, 3, "then phase 3, Fall")
	check_eq(f.platforms().size(), 5, "the floor breaks into 5 platforms")
	check(not f.ground_at(ThroneFight.WALL_L + ThroneFight.PLATFORM_W + 20), "a gap over the void")
	check(not f.hittable(), "only his crown can be hurt now")
	f.hitstop = 0.0
	f.hero.pos.y = 700                           # into the void
	var hearts := Game.hearts
	f.tick(DT)
	check_eq(Game.hearts, hearts - 1, "the void costs 1 heart")
	check(f.hero.pos.y < ThroneFight.FLOOR_Y, "and puts you back on a platform")


func test_sunfang_finale() -> void:
	var f := ThroneFight.new(4)
	f.phase = 3
	f.hp = ThroneFight.PHASE_3_AT
	f.state = "watch"
	for i in 3:
		f._hit_crown()
	check_eq(f.state, "finale", "3 crown blows: it is off for good")
	for i in 300:
		f.tick(DT)
	check(f.won, "the fight is won")
	check_eq(f.alpha, 1.0, "but he isn't dead")
	check(f.king.y + ThroneFight.KING_SIZE.y / 2.0 == ThroneFight.FLOOR_Y, "he is down on the stone")
	check(f.crown_state == "off" and f.crown.x > f.king.x + 40.0, "his crown lies at the edge of the drop")
	check(Game.flags.get("shadow_king_beaten", false), "the game remembers")
	check_eq(Game.gloom, 0.0, "the gloom lifts")


func test_bot_beats_the_shadow_king() -> void:
	for seed_value in [1, 2, 3]:
		Game.reset()
		var f := _bot_fight(seed_value)
		check(f.won, "seed %d: the bot wins (phase %d, hp %d, hearts %d, %s)" % [seed_value, f.phase, f.hp, Game.hearts, f.state])
		check_eq(f.phases_seen, [1, 2, 3], "seed %d: through all 3 phases" % seed_value)


## Each phase has its own tune (Blade, Eclipse, Fall), each a recorded tune, and the dark stem
## pushes in harder as the fight goes on. The endings use the recorded victory and defeat.
func test_music_follows_the_phases() -> void:
	const Boss := preload("res://boss/boss.gd")
	Game.reset()
	var f := ThroneFight.new(1)
	var bot := ThroneBot.new()
	var tunes: Array[String] = []
	for i in 240 * 60:
		bot.drive(f)
		f.tick(DT)
		for e in f.events:
			var tune: String = Boss.MUSIC_LIKE.get(e.get("name", ""), "") if e["kind"] == "music" else ""
			if tune != "" and (tunes.is_empty() or tunes[-1] != tune):
				tunes.append(tune)
		f.events.clear()
		if f.won or f.lost:
			break
	check(f.won, "the bot wins")
	check_eq(tunes, ["boss", "boss_eclipse", "boss_fall"], "a tune per phase")
	for tune in tunes:
		check(Audio.Tunes.TUNES.has(tune) and not Audio.recorded_stems(tune).is_empty(), tune + " is recorded")
	var g := ThroneFight.new(1)
	var want := {1: 0.0, 2: 0.5, 3: 0.8}
	for phase in want:
		g.phase = phase
		check_eq(Boss.intensity_of(g), want[phase], "phase %d intensity" % phase)
	g.phase = 2
	g.dark = true
	check_eq(Boss.intensity_of(g), 1.0, "the dark hall: full dark stem")
	g.won = true
	check_eq(Boss.intensity_of(g), 0.0, "he falls: no dark stem")
	check(Audio.has_recorded_sfx("victory") and Audio.has_recorded_sfx("boss_defeat"), "victory and defeat are recorded")


func test_throne_screen_runs() -> void:
	Scenes.goto("boss")
	await physics_frames(2)
	var screen = Scenes.screen
	check(screen.fight != null, "the throne room opens")
	screen.set_meta("test", true)
	var bot := ThroneBot.new()
	for i in 200:
		bot.drive(screen.fight)
		await get_tree().physics_frame
	check(screen.fight.time > 1.0, "the fight runs on the screen")


func test_throne_art_in_place() -> void:
	Scenes.goto("boss")
	await physics_frames(2)
	var screen = Scenes.screen
	screen.set_meta("test", true)
	check(screen.hero_spr.sprite_frames == ArtSheet.frames("hero_small"), "the hero uses the side sheet")
	check(screen.king_spr.sprite_frames == ArtSheet.frames("shadow_king"), "the king uses his sheet")
	check(screen.light is GloomLight and screen.stage.material == screen.light.world_material,
		"GloomLight darkens the hall with the gloom")
	check(screen.castle_tex != null, "castle tiles are loaded before drawing")
	var before: int = screen.get_child_count()
	screen._echo_ghost("rime_matriarch")
	check(screen.get_child_count() == before + 1, "a lieutenant's echo shows its ghost")
	for id in ThroneFight.LIEUTENANTS:
		check(FileAccess.file_exists(ArtSheet.DIR + screen.ECHO_SHEET[id] + ".json"), id + " has a ghost sheet")


## The throne hall painted by Gemini (levels/polish/throne_room/painted.*, pixi run gemini-caves).
func test_a_painted_throne_hall() -> void:
	var root := ProjectSettings.globalize_path("user://polish_throne")
	DirAccess.make_dir_recursive_absolute(root.path_join("throne_room"))
	var img := Image.create(96, 54, false, Image.FORMAT_RGB8)
	img.fill(Color("3a2a50"))
	img.save_png(root.path_join("throne_room/painted.png"))
	CaveArt.polish_root = ProjectSettings.globalize_path("user://polish_none")
	Scenes.goto("boss")
	await physics_frames(2)
	check(Scenes.screen.painting == null, "no painting: the drawn hall")
	CaveArt.polish_root = root
	Scenes.goto("boss")
	await physics_frames(2)
	var screen = Scenes.screen
	screen.set_meta("test", true)
	var p: Sprite2D = screen.painting
	check(p != null, "the painting is used")
	if p:
		var size: Vector2 = p.texture.get_size() * p.scale
		check(size.is_equal_approx(Vector2(ThroneFight.W, ThroneFight.H)), "fills the hall: %s" % size)
		check(p.z_index < screen.stage.z_index, "behind the stage")
		check(p.material == screen.light.painted_material, "the gloom grade reaches it")
		check(p.visible, "shows in the Blade phase")
		screen.fight._phase(3)
		await physics_frames(2)
		check(not p.visible, "the void replaces it once the floor breaks")
	CaveArt.polish_root = ""


## levels/polish/throne_room/throne_room.txt (the map Gemini paints over) is the hall's real shape.
func test_the_throne_room_map_matches_the_hall() -> void:
	var lf := LevelFile.load_file(Paths.level("polish/throne_room/throne_room.txt"))
	var f := ThroneFight.new(1)
	var bad := 0
	for r in lf.height:
		for c in lf.width:
			var mid := (Vector2(c, r) + Vector2(0.5, 0.5)) * LevelFile.TILE
			var solid := mid.y >= ThroneFight.H or f.solids.any(func(s): return s.has_point(mid))
			if solid != (lf.at(c, r) == "#"):
				bad += 1
	check(lf.width == 30 and lf.height == 17, "30 x 17 blocks")
	check_eq(bad, 0, "every block matches the hall's walls, floor and ceiling")
