extends TestCase
## What you hear in a cave (CaveSound, CaveJuice): every act has its sound, once, and each new cave its own tune.

const T := 32.0
const ROOM := "####################\n#..................#\n#..................#\n#..................#\n#.S................#\n####################"
const POOL := "####################\n#..................#\n#.S................#\n######wwwwwww#######\n######wwwwwww#######\n######wwwwwww#######\n######wwwwwww#######\n####################"

var heard: Array = []


func _open(rows: String, head := "kit: earth\nland: emberhold\n") -> HeroSide:
	Game.hearts = Game.max_hearts
	Scenes.goto("cave", {"text": "format: 3\n" + head + "\n" + rows})
	await physics_frames(20)
	var h: HeroSide = Scenes.screen.hero
	h.set_meta("test", true)
	var s: CaveSound = Scenes.screen.get_node("sound")
	s._drip = 999.0
	s._far = 999.0
	if not Audio.played.is_connected(_hear):
		Audio.played.connect(_hear)
	heard.clear()
	return h


func _hear(sound: String) -> void:
	heard.append(sound)


func _count(like: String) -> int:
	return heard.filter(func(s): return s.begins_with(like)).size()


func test_boots_land_with_the_stride() -> void:
	var h := await _open(ROOM)
	await physics_frames(30)
	check_eq(heard, [], "standing still: nothing")
	h.ix = 1.0
	var x := h.position.x
	await physics_frames(60)
	var strides: float = (h.position.x - x) / (ArtSheet.meta("hero_big")["travel"]["run"] * 4.0)
	check(absf(_count("step_earth") - strides) <= 1.5, "%d steps in %.1f half strides" % [_count("step_earth"), strides])
	for i in heard.size() - 1:
		check(heard[i] != heard[i + 1], "never the same take twice: %s" % heard[i])
	h.ix = 0.0
	h = await _open(ROOM, "kit: workings\nland: emberhold\n")
	h.ix = 1.0
	await physics_frames(40)
	check(_count("step_stone") > 1 and _count("step_earth") == 0, "on worked stone, other steps")


func test_jump_and_landing() -> void:
	var h := await _open(ROOM)
	h.jump_pressed = true
	h.jump_held = true
	await physics_frames(60)
	check_eq(heard, ["leap", "touch_down"], "up, and down")


func test_two_swings_sound_different() -> void:
	var h := await _open(ROOM)
	for i in 2:
		h.attack_pressed = true
		await physics_frames(22)
	check_eq(heard, ["swing_a", "swing_b"], "one each")


func test_blows() -> void:
	var h := await _open(ROOM)
	Scenes.screen.hurt_hero(h.position + Vector2(20, 0))
	check_eq(_count("wound"), 1, "hurt")
	Scenes.screen.hurt_hero(h.position + Vector2(20, 0))
	check_eq(_count("wound"), 1, "not while he flickers")
	var juice: CaveJuice = Scenes.screen.juice
	for i in 6:
		juice.chips(h.position, Color.WHITE)
	check_eq(_count("rock_break"), 1, "a wall breaks once")


func test_a_cut_then_a_kill() -> void:
	var h := await _open("############\n#..........#\n#..........#\n#.S.z......#\n############")
	var foes: Array = Scenes.screen.monsters.get_children()
	check(foes.size() == 1, "one of them")
	for i in 12:
		if not is_instance_valid(foes[0]) or foes[0].is_queued_for_deletion():
			break
		h.iframes = 60
		h.position.x = foes[0].position.x - 44.0
		h.facing = 1
		h.attack_pressed = true
		await physics_frames(26)
	check(_count("cut") >= 1 and _count("kill") == 1, "cuts, and one end: %s" % [heard])


func test_in_and_under_the_water() -> void:
	var h := await _open(POOL)
	h.position = Vector2(9 * T, 2 * T)
	await physics_frames(60)
	check(_count("splash_in") == 1, "in: %s" % [heard])
	h.iy = 1.0
	h.ix = 0.6
	await physics_frames(50)
	check(_count("bubbles") >= 1 and Audio.muffled, "under: bubbles, and the music far off")
	check_eq(Scenes.screen.get_node("sound").bed.stream, Audio.bed("bed_under"), "and no wind")
	check(_count("stroke") >= 1, "his arms")
	check_eq(_count("step"), 0, "no boots")
	h.iy = 0.0
	h.ix = 0.0
	Scenes.goto("title")
	await frames(2)
	check(not Audio.muffled, "out of the cave, the music is clear")


func test_drips_and_far_things() -> void:
	await _open(ROOM)
	var s: CaveSound = Scenes.screen.get_node("sound")
	s._drip = 0.1
	s._far = 0.1
	await physics_frames(10)
	check(_count("drip") == 1 and heard.size() == 2, "a drip, and something far off: %s" % [heard])
	check(s.bed.playing and s.bed.stream.loop, "over a bed of air")


func test_each_new_cave_has_its_own_tune() -> void:
	var tunes := {}
	for f in Paths.level_files("v3"):
		if "guardian" in f:
			continue                                  # the fight's hall goes on with its cave's
		Scenes.goto("cave", {"file": f})
		await frames(2)
		check(Audio.track != "cave" and Audio.track not in tunes, "%s plays %s" % [f, Audio.track])
		tunes[Audio.track] = f
	for land in CaveSound.LAND_TUNES:
		await _open(ROOM, "land: %s\n" % land)
		check_eq(Audio.track, "cave_" + land, land)
		check(Audio.music_stream(Audio.track).stream_count == 1, "one stem")
		check(Audio.music_stream(Audio.track).get_sync_stream(0).get_length() >= 60.0, "a minute before it comes round")


func test_every_sound_is_there_and_small() -> void:
	var bytes := 0
	for sound: String in Audio.Sfx.CAVE + Audio.Sfx.BEDS:
		var path := Audio.SFX_DIR + sound + ".ogg"
		check(ResourceLoader.exists(path), sound)
		bytes += FileAccess.get_file_as_bytes(path).size()
	check(bytes < 1024 * 1024, "%d KB" % (bytes / 1024))
