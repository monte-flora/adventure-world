extends TestCase
## The realm loads from levels/world/, the hero walks from home to a Mine and its cave opens,
## ability gates stay shut until Game.has_ability(), waystones light, Nightfall mirrors the centre.

const TILE := LevelFile.TILE


func _open(args := {}) -> Node:
	Scenes.goto("overworld", args)
	await physics_frames(2)
	return Scenes.screen


## Walks the hero along a path of squares by steering it like a player would.
func _walk(ow: Node, route: Array[Vector2i], max_frames := 3000) -> void:
	var h: HeroTop = ow.hero
	var i := 0
	for f in max_frames:
		if not is_instance_valid(h) or Scenes.current != "overworld" or i >= route.size():
			break
		var goal := Vector2(route[i]) * TILE + Vector2.ONE * TILE / 2.0
		var d := goal - h.position
		if d.length() < 4.0:
			i += 1
			continue
		h.drive = d.normalized()
		await physics_frames(1)


func test_every_land_loads() -> void:
	var files := PackedStringArray()
	for f in Paths.level_files(WorldMap.land_folder()):
		if LevelFile.load_file(Paths.level(f)).setting("world") == "":   # not the Umbral Reach's own file
			files.append(f)
	check(files.size() >= 8, "8 or more land files (%d)" % files.size())
	for f in files:
		var lf := LevelFile.load_file(Paths.level(f))
		check(lf.error == "", "%s loads: %s" % [f, lf.error])
		check(lf.setting("at") != "", f + " has an at: line")
	var w := WorldMap.load_realm()
	check(w.errors.is_empty(), "lands stitch cleanly: " + ", ".join(w.errors))
	check_eq(w.lands.size(), files.size(), "every file is a land")
	for id in w.lands:
		check(w.land_name(id) != "", "land %s has a name" % id)
	check(w.walkable(w.home) and w.at(w.home) == "R", "home is on the village square")
	check(w.mines.size() >= 12, "the Mines are found (%d)" % w.mines.size())
	for m in w.mines:
		check(w.cave_of.has(m), "Mine %s plays a cave" % m)
	check(WorldMap.screen_of(Vector2i(39, 22)) == Vector2i(1, 1), "squares map to screens of 38 × 21")
	check_eq(w.size, WorldMap.GRID * WorldMap.SCREEN, "6 × 5 screens: 228 × 105 squares")


func test_overworld_opens_at_home() -> void:
	var ow = await _open()
	check(ow.world != null and ow.map.get_used_cells().size() > 1000, "tiles are placed")
	check_eq(ow.hero.cell(), ow.world.home, "the hero starts at home")
	check(ow.cam.limit_right == ow.world.size.x * TILE, "the camera stays on the map")
	check(ow.monsters.size() > 0, "monsters roam the map")


func test_walk_home_to_a_mine_opens_its_cave() -> void:
	var ow = await _open()
	for m in ow.monsters:                     # this test is about walking, not fighting
		m.queue_free()
	ow.monsters.clear()
	var w: WorldMap = ow.world
	var route: Array[Vector2i] = []
	var mine := Vector2i(-1, -1)
	for m in w.mines:                         # nearest home first: the first reachable one
		route = w.path(w.home, m)
		if route.size() > 0:
			mine = m
			break
	check(route.size() > 0, "a Mine can be walked to from home")
	var opened := []
	Scenes.switched.connect(func(n): opened.append([n, Scenes.args.duplicate()]), CONNECT_ONE_SHOT)
	await _walk(ow, route)
	check(opened.size() == 1 and opened[0][0] == "cave", "walking onto the Mine opens the cave: %s" % [opened])
	if opened.size() == 1:
		check_eq(opened[0][1].get("file"), CaveV3.swap({"file": w.cave_of[mine]}).file, "it plays that Mine's cave")


func test_back_from_a_cave_stands_beside_the_mine() -> void:
	var w := WorldMap.load_realm()
	var ow = await _open({"at": w.mines[0]})
	check_eq(Scenes.current, "overworld", "doesn't walk straight back in")
	check(ow.hero.cell().distance_to(w.mines[0]) < 1.5, "next to the Mine")


func test_play_test_start_at_a_square_from_the_command_line() -> void:
	var w := WorldMap.load_realm()
	var ow = await _open({"at": "%d,%d" % [w.mines[0].x, w.mines[0].y]})     # -- --at=col,row is text
	check(ow.hero.cell().distance_to(w.mines[0]) < 1.5, "--at=col,row starts beside that square")


func _gate_world(letter: String) -> WorldMap:
	var w := WorldMap.new()
	w.stitch({"world/01_test.txt": "at: 0 0\nhome: 1 1\nGGGGG\nGH%sGG\nGGGGG" % letter})
	return w


func test_gates_stay_shut_until_the_ability() -> void:
	for pair in [["Y", "climb", "leaf"], ["O", "pound", "crown"], ["K", "flare", "sun"], ["W", "swim", "tide"]]:
		Game.reset()
		var w := _gate_world(pair[0])
		check(not w.walkable(Vector2i(2, 1)), "%s is shut without %s" % pair.slice(0, 2))
		Game.take_stone(pair[2])
		check(Game.has_ability(pair[1]) and w.walkable(Vector2i(2, 1)), "%s opens with %s" % pair.slice(0, 2))
	Game.reset()
	var g := WorldMap.new()
	g.stitch({"world/01_t.txt": "at: 0 0\nhome: 1 1\ngate: Ivy Cliff 1 2 climb\ngate: Old Gate 1 3 2\nGGGGG\nGHXXG\nGGGGG"})
	check(not g.walkable(Vector2i(2, 1)) and not g.walkable(Vector2i(3, 1)), "gate: lines start shut")
	Game.take_stone("leaf")
	check(g.walkable(Vector2i(2, 1)), "an ability gate: line opens with it")
	check(not g.walkable(Vector2i(3, 1)), "a 2-stone gate needs 2 stones")
	Game.take_stone("dawn")
	check(g.walkable(Vector2i(3, 1)), "and opens at 2")


func test_hero_is_blocked_by_a_shut_gate() -> void:
	var ow = await _open()
	var w := _gate_world("Y")
	ow.world = w
	ow.hero.world = w
	ow.hero.place(Vector2i(1, 1))
	for m in ow.monsters:
		m.queue_free()
	ow.monsters.clear()
	ow.hero.drive = Vector2.RIGHT
	await physics_frames(40)
	check(ow.hero.position.x < 2 * TILE, "stops at the ivy cliff (x %.0f)" % ow.hero.position.x)
	Game.take_stone("leaf")
	await physics_frames(20)
	check(ow.hero.position.x > 2 * TILE, "climbs it with Ironclaw (x %.0f)" % ow.hero.position.x)


func test_walk_speed_and_roll() -> void:
	var ow = await _open()
	var w := WorldMap.new()
	var row := "G".repeat(40)
	var rows := PackedStringArray()
	for i in 12:
		rows.append(row)
	w.stitch({"world/01_t.txt": "at: 0 0\nhome: 1 1\n" + "\n".join(rows)})
	ow.world = w
	ow.hero.world = w
	ow.hero.place(Vector2i(1, 1))
	for m in ow.monsters:
		m.queue_free()
	ow.monsters.clear()
	var h: HeroTop = ow.hero
	h.drive = Vector2.RIGHT
	await physics_frames(10)
	var x0 := h.position.x
	await physics_frames(60)
	var sq := (h.position.x - x0) / TILE
	check(absf(sq - 5.5) < 0.2, "walks 5.5 squares/s (%.2f)" % sq)
	h.drive = Vector2(1, 1)
	await physics_frames(30)
	check(absf(h.velocity.length() - HeroTop.WALK) < 1.0, "diagonals are normalized")
	check(not h.roll(), "no roll without Wraithstep")
	Game.take_stone("dawn")
	h.drive = Vector2.ZERO
	h.facing = Vector2.RIGHT
	h.velocity = Vector2.ZERO
	var rx := h.position.x
	check(h.roll(), "rolls with Wraithstep")
	await physics_frames(HeroTop.ROLL_FRAMES)
	var rolled := (h.position.x - rx) / TILE
	check(absf(rolled - 3.5) < 0.3, "a roll covers 3.5 squares (%.2f)" % rolled)


func test_waystone_lights_and_heals() -> void:
	var ow = await _open()
	var w: WorldMap = ow.world
	check(w.waystones.size() >= 7, "a waystone per land (%d)" % w.waystones.size())
	var keys: Array = w.waystones.keys()
	Game.hearts = 1
	ow.light_waystone(keys[0])
	check(ow.waystone_lit(keys[0]) and Game.hearts == Game.max_hearts, "lighting heals fully")
	ow.light_waystone(keys[1])
	ow.hero.place(keys[0])
	check(ow.travel_from(keys[0]) and ow.hero.cell() != Vector2i(keys[0]), "travels between lit waystones")


func test_monster_hurts_and_sword_kills() -> void:
	var ow = await _open()
	var h: HeroTop = ow.hero
	var m: MapMonster = ow.monsters[0]
	for other in ow.monsters:
		if other != m:
			other.queue_free()
	ow.monsters.clear()
	ow.monsters.append(m)
	m.position = h.position + Vector2(8, 0)
	await physics_frames(2)
	check(Game.hearts == Game.START_HEARTS - 1, "a touch costs a heart (%d)" % Game.hearts)
	check(h.invulnerable(), "then i-frames")
	await physics_frames(20)                  # the knockback ends
	m.position = h.position + Vector2(30, 0)
	m.hp = 2
	h.facing = Vector2.RIGHT
	h.attack()
	await physics_frames(12)
	check(not is_instance_valid(m) or m.hp <= 0, "one sword hit kills a slime")


## The map grew (2026-12-29): the lands still open in their order, on foot, with the props in the way.
## Stone cave N opens with N - 1 Light Stones and not one sooner; with all 7 everything can be reached.
func test_the_realm_opens_in_order() -> void:
	Game.reset()
	var w := WorldMap.load_realm()
	var stone_mines := {}                          # 1..7 -> the Mine of stone cave N
	for m in w.cave_of:
		if w.cave_of[m].begins_with("stone/"):
			stone_mines[int(w.cave_of[m].get_file().left(1))] = m
	check_eq(stone_mines.size(), 7, "7 stone caves on the map")
	for have in Game.STONES.size() + 1:
		if have > 0:
			Game.take_stone(Game.STONES[have - 1])
		for n in stone_mines:
			var open := not w.path(w.home, stone_mines[n]).is_empty()
			check_eq(open, n <= have + 1, "stone cave %d with %d stones" % [n, have])
	for p in w.cells:
		if w.cells[p] in "MSLTP":
			check(not w.path(w.home, p).is_empty(), "%s at %s can be reached with every ability" % [w.cells[p], p])
	for g in w.gates:
		check(not w.path(w.home, g).is_empty(), "the gate %s can be reached" % w.gates[g].name)
	Game.reset()


## A save from the smaller map (30 × 17 screens): a waystone lit at its old square lights the nearest
## waystone to where that square went; a Lost Light left inside a wall waits at a waystone.
func test_an_old_save_fits_the_bigger_map() -> void:
	Game.reset()
	var w := WorldMap.load_realm()
	var beacon := Vector2i(-1, -1)                 # Emberhold's waystone
	for p in w.waystones:
		if w.waystones[p] == "emberhold":
			beacon = p
	var old := Vector2i(beacon.x * WorldMap.OLD_SCREEN.x / WorldMap.SCREEN.x, beacon.y * WorldMap.OLD_SCREEN.y / WorldMap.SCREEN.y)
	check(w.at(old) != "L", "the old square is not a waystone now")
	Game.flags["waystone_light_%d_%d" % [old.x, old.y]] = true
	Game.flags["lost_light"] = {"gold": 5, "where": {"scene": "overworld", "realm": "light", "x": 0, "y": 0}}
	var ow = await _open()
	check(ow.waystone_lit(beacon), "the Ember Beacon is still lit")
	check(not Game.flags.has("waystone_light_%d_%d" % [old.x, old.y]), "the old square's flag is gone")
	check(ow.world.waystones.has(ow.lost_light_cell()), "the Lost Light waits at a waystone")
	var kept := Game.flags.duplicate(true)
	ow._fit_save()
	check_eq(Game.flags, kept, "fitting twice changes nothing")
	Game.reset()


func test_nightfall_mirrors_the_centre() -> void:
	var light := WorldMap.load_realm()
	var night := WorldMap.load_nightfall()
	check_eq(night.size, WorldMap.MIRROR_SIZE * WorldMap.SCREEN, "3 × 3 screens")
	var from := WorldMap.MIRROR_FROM * WorldMap.SCREEN
	var same := 0
	var total := 0
	for p in night.cells:
		if light.cells.has(from + p):
			total += 1
			if night.at(p) == light.at(from + p) or night.at(p) == "G" or p == night.castle:
				same += 1
	check(total > 0 and same == total, "same footprint as the centre screens")
	check(night.mines.size() <= 3, "at most 3 shadow caves")
	for m in night.mines:
		check(night.cave_of[m].begins_with("shadow/"), "Nightfall Mines play shadow caves")
	check(night.land_name("nightfall") != "", "it has a name")
	var ow = await _open({"realm": "nightfall"})
	check(ow.world.nightfall and ow.map.get_used_cells().size() > 0, "the Umbral Reach opens")


## The Shadow Castle stands in Nightfall (the umbral_reach file's `castle:` line), and stepping on
## it opens castle level 1 (playtest 2026-12-18: there was no way in on foot).
func test_nightfall_castle_opens_the_castle() -> void:
	var night := WorldMap.load_nightfall()
	check(night.castle.x >= 0, "Nightfall has a castle square")
	check_eq(night.at(night.castle), "C", "drawn as C")
	check(night.castle_file.begins_with("castle/1_"), "it leads to castle level 1")
	check(night.walkable(night.castle), "you can walk onto it")
	var ow = await _open({"realm": "nightfall"})
	ow._arrive(ow.world.castle)
	await physics_frames(2)
	check_eq(Scenes.current, "boss", "stepping on it opens the castle")
	check_eq(int(Scenes.args.get("castle", 0)), 1, "at level 1")


func test_nightfall_is_painted() -> void:
	check(WorldMap.load_nightfall().errors.is_empty(), "the Umbral Reach's props all load: %s" % [WorldMap.load_nightfall().errors])
	var ow = await _open({"realm": "nightfall"})
	check(ow.ground != null, "the Umbral Reach has the painted ground")
	check(not ow.prop_sprites.is_empty(), "and its props")


func test_realm_art_per_land() -> void:
	var w := WorldMap.load_realm()
	for id in w.lands:
		var name: String = w.land_name(id)
		check(name == Names.land(WorldMap.names_id(id)), "%s's banner comes from Names (%s)" % [id, name])
	check_eq(w.land_name(w.land(w.home)), Names.HOME, "home is called " + Names.HOME)
	var ow = await _open()
	var t: RealmTiles = ow.tiles
	check(t.tile_set.get_source_count() >= 7, "one tile source per land sheet (%d)" % t.tile_set.get_source_count())
	for id in w.lands:
		var sheet := t.sheet_at(w.lands[id].rect.position + Vector2i(1, 1))
		check(FileAccess.file_exists(ArtSheet.DIR + sheet + ".json"), "%s draws from %s" % [id, sheet])
	var tree := Vector2i(-1, -1)             # every land is painted: forest squares are props, not tiles
	for p in w.cells:
		if w.cells[p] == "F" and (p.x + p.y) % 2 == 0 and not w.prop_cover.has(p):
			tree = p
			break
	check(tree.x >= 0 and t.painted(tree), "a painted forest square")
	if tree.x >= 0:
		check(ow.objects.get_cell_source_id(tree) == -1, "a painted forest square has no tree tile")
		var at := (Vector2(tree) + Vector2(0.5, 0.9)) * float(LevelFile.TILE)
		var decor := false
		for s: Sprite2D in ow.decor.sprites:
			if s.position.distance_to(at) < 20.0:
				decor = true
		var none: bool = "none" in w.lands[w.land(tree)].forest       # a dressed land places each tree itself (`prop:` lines)
		check(decor != none, "and the overworld draws a decor tree there, unless the land says `forest: none`")
	check(ow.hero.sprite.sprite_frames == ArtSheet.frames("hero_map"), "the hero uses the top-down sheet")
	for m in ow.monsters:
		check(MapMonster.KINDS.has(m.kind) and m.sprite.sprite_frames == ArtSheet.frames("monster_" + m.kind),
			"monster %s has its sheet" % m.kind)


func test_gate_art_opens_with_the_ability() -> void:
	var ow = await _open()
	var gate := Vector2i(-1, -1)
	for p in ow.world.cells:
		if ow.world.cells[p] == "Y":
			gate = p
			break
	var painted: bool = ow.tiles.painted(gate)
	var drawn := func() -> bool:
		return ow.decor.gates[gate].visible if painted else ow.objects.get_cell_source_id(gate) != -1
	check(gate.x >= 0 and drawn.call(), "an ivy cliff is drawn while shut")
	check(not painted or ow.objects.get_cell_source_id(gate) == -1, "a painted land draws it as a prop, not a tile")
	Game.take_stone("leaf")
	Game.changed.emit()
	check(not drawn.call(), "and gone once you can climb")


func test_hits_stop_shake_and_burst() -> void:
	var ow = await _open()
	var h: HeroTop = ow.hero
	ow.hit_stop(3)
	check(not h.is_physics_processing(), "hit-stop freezes the hero")
	await physics_frames(4)
	check(h.is_physics_processing(), "and lets go after 3 frames")
	ow.shake.add(5, 12)
	check(ow.shake.step(0.0) != Vector2.ZERO, "a hurt shakes the camera")
	UiSettings.screen_shake = false
	check(ow.shake.step(0.0) == Vector2.ZERO, "never with screen shake off")
	var was: String = UiSettings.path
	UiSettings.path = "user://test_juice_settings.cfg"
	UiSettings.save()
	UiSettings.load_and_apply()
	check(not UiSettings.screen_shake, "the shake switch is saved")
	UiSettings.reset()
	UiSettings.path = was
	var m: MapMonster = ow.monsters[0]
	m.hp = 2
	ow._hit_fx(m, m.hit(2, h.position))
	var poof := false
	var motes := false
	for n in ow.get_children():
		poof = poof or (n is AnimatedSprite2D and n.animation == "poof")
		motes = motes or n is CPUParticles2D
	check(poof and motes, "a kill plays the poof and lets out motes")
	check(ow.stop == ow.STOP_KILL, "and stops longer than a hit (%d)" % ow.stop)


func test_dusk_lights_and_y_sort() -> void:
	var ow = await _open()
	check(ow.entities.y_sort_enabled and ow.objects.y_sort_enabled, "objects and entities are y-sorted")
	check(ow.hero.get_parent() == ow.entities, "the hero sorts with the objects")
	check(ow.monsters.is_empty() or ow.monsters[0].get_parent() == ow.entities, "so do monsters")
	check(ow.people.is_empty() or ow.people[0].get_parent() == ow.entities, "and people")
	var cm := 0
	for n in ow.dusk.get_children():
		cm += 1 if n is CanvasModulate else 0
	check_eq(cm, 1, "one CanvasModulate tints the realm")
	check(RealmLight.has_light(ow.hero), "the hero carries a light")
	check(get_tree().get_nodes_in_group(RealmLight.GROUP).size() > 1, "houses and people glow too")


## Props must never wall off a Mine, a waystone or a gate: with every ability, all are reachable from home.
func test_props_leave_every_mine_waystone_and_gate_reachable() -> void:
	for st in Game.STONES:
		Game.take_stone(st)
	var w := WorldMap.load_realm()
	var goals: Array[Vector2i] = []
	goals.append_array(w.mines)
	goals.append_array(w.waystones.keys())
	goals.append_array(w.gates.keys())
	for p in w.cells:
		if WorldMap.GATE_LETTERS.has(w.cells[p]):
			goals.append(p)
	for g in goals:
		check(not w.path(w.home, g).is_empty(), "%s (%s, %s) is reachable" % [g, w.at(g), w.land(g)])
	Game.reset()


func test_a_land_shows_its_line_once_under_its_name() -> void:
	Game.flags.erase("seen_land_woods")
	Game.flags.erase("seen_land_weepingwold")
	Scenes.goto("overworld")
	await frames(3)
	var ow = Scenes.screen
	check(ow.banner_line.text.begins_with("The last hearth fire"), "Emberhold's line: " + ow.banner_line.text)
	var c: Vector2i = ow.world.land_of.find_key("weepingwold")
	ow._arrive(c)
	check(ow.banner_line.text.begins_with("The trees weep"), "the Weepingwold's: " + ow.banner_line.text)
	ow.show_banner("5 gold")
	check_eq(ow.banner_line.text, "", "gold found has none")
	ow._arrive(c)
	check_eq(ow.banner.text, "5 GOLD", "once only")
	check(WorldMap.load_nightfall().lands["nightfall"].says.begins_with("The same land"), "Shadowfall has one too")
