extends TestCase
## The bodies of the foes in `format: 3` caves (v3_foe.gd): old rules, new size, feet that don't slide, warnings you can see.

const T := 32.0
const HALL := "format: 3\nkit: earth\n####################\n#..................#\n#..................#\n#..................#\n#.S.......%s........#\n####################"
const ROOF := "format: 3\nkit: earth\n####################\n#..................#\n#.......x..........#\n#..................#\n#..................#\n#.S................#\n####################"


func _foe(text: String) -> V3Foe:
	Game.hearts = Game.max_hearts
	Scenes.goto("cave", {"text": text})
	await physics_frames(4)
	return Scenes.screen.monsters.get_child(0)


func _hero(c: float) -> void:
	var h: HeroSide = Scenes.screen.hero
	h.position.x = c * T + 16
	h.iframes = 100000


## Every animation it shows in `n` frames, in order, each once in a row.
func _watch(f: V3Foe, n: int, each := Callable()) -> Array:
	var out := []
	for i in n:
		await physics_frames(1)
		if not is_instance_valid(f):
			break
		if out.is_empty() or out[-1] != String(f.sprite.animation):
			out.append(String(f.sprite.animation))
		if each.is_valid():
			each.call()
	return out


func test_new_bodies_only_in_natural_caves() -> void:
	var f := await _foe(HALL % "z")
	check_eq(f.sheet_name(), "foe_mud", "mud, not the old wight")
	check_eq(f.hp, CaveMonster.KINDS["z"][0], "as many blows as before")
	check(absf(f.rect().end.y - 5 * T) < 1.0, "it stands on the floor")
	Scenes.goto("cave", {"text": "####################\n#.S......z.........#\n####################"})
	await physics_frames(4)
	var old: CaveMonster = Scenes.screen.monsters.get_child(0)
	check(not old is V3Foe, "an old cave has the old monster")
	check_eq(old.size, CaveMonster.KINDS["z"][1], "with its old box")


func test_sheets_have_every_pose() -> void:
	for want in [["foe_mud", ["idle", "move", "tell", "attack", "hurt", "poof"]], ["foe_bone", ["idle", "move", "tell", "attack", "hurt", "poof"]],
			["foe_spider", ["idle", "move", "hang", "tell", "drop", "land", "climb", "hurt", "hurt_roof", "poof"]]]:
		for a in want[1]:
			check(ArtSheet.meta(want[0])["anims"].has(a), "%s has %s" % [want[0], a])


func test_mud_dead_steps_with_the_ground_and_raises_its_arms_first() -> void:
	var f := await _foe(HALL % "z")
	_hero(3)
	var seen := {}
	var at := f.position.x
	while absf(f.position.x - at) < 52.0:             # one round of its walk
		await physics_frames(1)
		if f.sprite.animation == "move":
			seen[f.sprite.frame] = true
	check_eq(seen.size(), 10, "all ten steps in 52 px of ground")
	_hero((f.position.x - 16) / T - 1.5)
	var tells := {}
	var order := await _watch(f, 75, func(): if f.tell > 0: tells[f.sprite.frame] = true)
	check(order.find("tell") >= 0 and order.find("attack") > order.find("tell"), "warning, then the grab (%s)" % [order])
	check_eq(tells.size(), 8, "the whole wind-up is shown")


func test_archer_draws_then_looses() -> void:
	var f := await _foe(HALL % "k")
	_hero(5)
	var order := await _watch(f, 170)
	check(order.find("tell") >= 0 and order.find("attack") > order.find("tell"), "draws, then looses (%s)" % [order])


func test_spider_hangs_warns_drops_lands_and_climbs_home() -> void:
	var f := await _foe(ROOF)
	check(absf(f.rect().position.y - T) < 1.0, "flat against the roof")
	_hero(14)
	var order := await _watch(f, 5)
	_hero(8)
	order.append_array(await _watch(f, 40))
	_hero(16)
	order.append_array(await _watch(f, 200))
	var want := ["hang", "tell", "drop", "land", "idle", "climb", "hang"]
	var k := 0
	for a in order:
		if k < want.size() and a == want[k]:
			k += 1
	check_eq(k, want.size(), "hang, tell, drop, land, idle, climb, hang (%s)" % [order])


func test_a_spider_killed_on_the_roof_falls() -> void:
	var f := await _foe(ROOF)
	f.set_physics_process(false)
	Scenes.screen.juice.hit(f, f.hit(f.position + Vector2(9, 0), 9))
	var poof: AnimatedSprite2D
	for n in Scenes.screen.get_children():
		if n is AnimatedSprite2D and n.sprite_frames and n.sprite_frames.has_animation("poof") and n.sprite_frames.has_animation("hang"):
			poof = n
	check(poof != null, "its last picture")
	if poof:
		for i in 45:
			await physics_frames(1)
		check(absf(poof.position.y - 6 * T) < 1.0, "it lies on the floor (%.1f)" % (poof.position.y / T))


## The Taproot's second spider guards the root: it lands on it, and never presses the Hero into the ground.
func test_a_dropping_spider_lands_on_the_root_and_never_pins_the_hero() -> void:
	Game.max_hearts = 5
	Game.hearts = 5
	Scenes.goto("cave", {"file": "v3/01_the_taproot.txt"})
	await physics_frames(3)
	var cave: CaveV3 = Scenes.screen
	var h: HeroSide = cave.hero
	h.set_meta("test", true)
	h.position = cave._cell_spot(Vector2i(34, 24))
	h.velocity = Vector2.ZERO
	var spider: CaveMonster = null
	for m in cave.monsters.get_children():
		if m.kind == "x" and m.position.y > 600.0 and m.position.y < 25 * 32.0:          # over the root
			spider = m
	var low := 0.0
	for i in 110:
		await physics_frames(1)
		low = maxf(low, spider.position.y)
		var feet := cave.cell_of(h.position + Vector2(0, h.size.y / 2.0 - 4))
		check(not cave.solid(cave.letter(feet)), "the Hero's feet are never in rock (%s)" % feet)
	check(low > 700.0 and low < 25 * 32.0, "it dropped, and stopped on the root (%.1f)" % (low / 32.0))


func test_two_dead_never_stand_in_one_spot() -> void:
	await _foe((HALL % "z").replace("#.S.......z........#", "#.S.......z.z......#"))
	_hero(4)
	var both: Array = Scenes.screen.monsters.get_children()
	both[1].position.x = both[0].position.x + 6.0         # as after a lunge
	var near := 0
	for i in 420:
		await physics_frames(1)
		if i > 120 and absf(both[0].position.x - both[1].position.x) < 26.0:
			near += 1
	check(near < 60, "they come one behind the other (%d frames of 300 too close)" % near)
	check(both.all(func(m): return absf(m.position.x - Scenes.screen.hero.position.x) < 5 * T), "and both still come")
