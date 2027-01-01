extends TestCase
## The prize (v3_prize.gd): plainly the goal before he touches it. Only it is cold, moving and heard.

const T := 32.0
const DRY := "##############################\n#............................#\n#............................#\n#............................#\n#............................#\n#............................#\n#............................#\n#S.........................*.#\n##############################"
const WET := "####################\n#..................#\n#.S................#\n#######wwwwww#######\n#######wwwwww#######\n#######wwwwww#######\n#######www*ww#######\n####################"

var c: CaveV3


func _open(text: String, head := "") -> void:
	Scenes.goto("cave", {"text": "format: 3\nkit: earth\n" + head + text})
	await physics_frames(5)
	c = Scenes.screen
	c.hero.set_meta("test", true)


func _colds() -> Array:
	return c.find_children("*", "LightPool", true, false).filter(func(p): return p.cold and not p.is_queued_for_deletion())


func test_a_lode_lights_three_and_a_half_squares_a_stone_five_and_both_breathe() -> void:
	for s in [["", 3.5], ["stone: dawn\n", 5.0]]:
		await _open(DRY, s[0])
		check_eq(_colds().size(), 1, "one cold light")
		var least := INF
		var most := 0.0
		for i in 250:
			await physics_frames(1)
			least = minf(least, _colds()[0].radius / T)
			most = maxf(most, _colds()[0].radius / T)
		check(absf(most - s[1]) < 0.02 and absf(least - s[1] * 0.85) < 0.02, "%.2f to %.2f squares" % [least, most])


func test_it_is_seen_through_the_dark_from_across_the_screen_and_from_below_it() -> void:
	await _open(DRY)
	var above: CanvasLayer = c.look.rim.get_parent()
	check(above.layer > GloomLight.LAYER, "drawn over the dark")
	c.look.view = Rect2(0, 0, 960, 200)               # the prize itself is under the edge: its shaft still stands in view
	check(c.look.seen(V3Prize.middle(Vector2i(27, 7)), c.look.prize.tall()), "its shaft is drawn")
	c.look.view = Rect2(0, 0, 960, 540)
	check(c.look.prize.on_screen(), "anywhere on the screen")


func test_in_water_its_disc_lies_on_the_surface() -> void:
	await _open(WET)
	check(c.water.has(Vector2i(10, 6)), "it lies in the pool")
	check_eq(c.look.prize.discs(Vector2i(10, 6)), [Vector2i(10, 3)], "straight over it")
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt", "foes": false})      # under a roof there
	await physics_frames(5)
	c = Scenes.screen
	var up: Array = c.look.prize.discs(c.level.find("*")[0])
	check(up.size() == 2 and up.all(func(d): return c.air_over(c.cell_rect(d).get_center())), "under rock: the open water on both sides %s" % [up])


func test_its_note_is_heard_at_12_squares_and_not_at_14() -> void:
	await _open(DRY)
	var at := V3Prize.middle(Vector2i(27, 7))
	var voice: AudioStreamPlayer = c.get_node("sound").chime
	var heard := []
	for far in [14.0, 12.0, 6.0, 1.5]:
		c.hero.position = at - Vector2(far * T, 0)
		heard.append(c.look.prize.loud())
	check(heard[0] == 0.0 and heard[1] > 0.1 and heard[2] > heard[1] and heard[3] > heard[2], "14, 12, 6, 1.5 squares: %s" % [heard])
	await physics_frames(60)
	check(voice.volume_linear > 0.2 and voice.stream != null, "and it sounds")
	check_eq(voice.pitch_scale, V3Prize.LODE_NOTE, "the lode's note")
	check(V3Prize.NOTES.size() == Game.STONES.size(), "a note for each Stone")


func test_taking_it_stops_draws_in_and_a_ring_shows_the_room() -> void:
	for s in [["", 8.0], ["stone: dawn\n", 12.0]]:
		Game.stones.clear()
		await _open(DRY, s[0])
		var p := c.look.prize
		Story.on_map = false                             # no vision over it
		c.hero.position = c._cell_spot(Vector2i(26, 7))
		c._take(Vector2i(27, 7), "*")
		check(c.juice.stopped(), "a stop")
		c.light.refresh()
		check(not c.light.bursting() and not c.light.flash.visible, "and no gold flash over the cold light")
		await physics_frames(V3Prize.STOP + V3Prize.DRAW)
		check(p.ring() < 0.5 * T and _colds().size() == 1, "the old light is gone, the ring starts")
		await physics_frames(V3Prize.RUN)
		check(absf(p.ring() / T - s[1]) < 0.3, "40 frames on: %.1f squares" % (p.ring() / T))
		check(absf(p.ring_pool.radius / T - s[1]) < 0.3, "and the room is lit so far")
		check(c.light.lantern.radius > CaveV3.LANTERN * 1.25, "his lantern burns brighter")
		await physics_frames(300)
		check(_colds().is_empty() and absf(c.light.lantern.radius - CaveV3.LANTERN) < 1.0, "then all is as before")
		Story.on_map = true
		check_eq(p.sockets, [Vector2i(27, 7)] as Array[Vector2i], "a hollow stays")


func test_the_count_changes_when_the_mote_gets_there() -> void:
	Game.stones.clear()
	Game.flags.erase("ending:mercy")
	await _open(DRY, "stone: dawn\n")
	check("0/7" in c.hud.stones.text and c.hud.stones.visible, "0/7")
	c._take(Vector2i(27, 7), "*")
	await frames(3)
	check("0/7" in c.hud.stones.text, "while it flies")
	var big := 0.0
	for i in 60:
		await physics_frames(1)
		big = maxf(big, c.hud.stones.scale.x)
	check("1/7" in c.hud.stones.text and absf(big - 1.25) < 0.02, "then 1/7, one pulse (%.2f)" % big)
	await _open(DRY)
	var gold: String = c.hud.gold.text
	check(not c.hud.stones.visible, "no 0/7 where no Stone lies")
	c._take(Vector2i(27, 7), "*")
	await physics_frames(60)
	check(not c.hud.stones.visible and c.hud.gold.text != gold, "there it is the gold that ticks")
	Game.stones.clear()


func test_its_light_opens_no_root_and_wakes_no_bat() -> void:
	await _open("################\n#..........b...#\n#..............#\n#.S.......r*...#\n################")
	await physics_frames(120)
	check_eq(c.letter(Vector2i(10, 3)), "r", "the root stays")
	check_eq(c.roosts[0].state, V3Light.Roost.ASLEEP, "the bats sleep")


## The rule: in every new cave the only cold light that moves is at the `*`; a chest casts none.
func test_only_the_prize_is_cold_and_moves() -> void:
	for f in Paths.level_files("v3"):
		Scenes.goto("cave", {"file": f, "foes": false})
		await physics_frames(5)
		c = Scenes.screen
		var goals := c.level.find("*")
		var at := _colds().map(func(p): return c.cell_of(p.position))
		check(at.size() == goals.size() and goals.all(func(g): return g in at), "%s: cold lights %s, prizes %s" % [f, at, goals])
		for p in c.find_children("*", "LightPool", true, false):
			check(not c.chests.keys().any(func(x): return p != c.light.lantern and not p.cold and V3Prize.middle(x).distance_to(p.global_position) < T), f + ": a chest casts no light")
		var file := Paths.level("polish").path_join(f.get_file().get_basename()).path_join("scene.json")
		if FileAccess.file_exists(file):
			for l in JSON.parse_string(FileAccess.get_file_as_string(file)).get("lights", []):
				var col := Color(l.color)
				if col.b > col.r and float(l.get("flicker", 0.0)) > 0.0:
					check(goals.any(func(g): return Vector2(g).distance_to(Vector2(l.at[0], l.at[1])) < 4.0), "%s: a cold moving light at %s" % [f, l.at])
