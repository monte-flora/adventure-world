extends TestCase
## The dressed lands (2026-12-30), with the props' real sizes (realm/props/*.json are the painted art's):
## everything to find can be walked to, the hero's box never snags on the way, and no picture covers a
## Mine, a person, a chest, a sign or a waystone.

const TILE := LevelFile.TILE
const FIND := "MSLT+PVHC"
const ALONE := ["mine_mouth", "shadowgate_portal_arch", "umbral_reach_castle"]    # these stand ON their square


func _all_abilities() -> void:
	Game.reset()
	for st in Game.STONES:
		Game.take_stone(st)


## Every square reached from `from`, on foot (4-way, as WorldMap.path), with what the hero can do now.
func _reached(w: WorldMap, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not seen.has(p + d) and w.walkable(p + d):
				seen[p + d] = true
				queue.append(p + d)
	return seen


func _check_world(w: WorldMap, what: String) -> void:
	check(w.errors.is_empty(), "%s loads clean: %s" % [what, w.errors])
	var seen := _reached(w, w.home)
	for p in w.cells:
		if w.at(p) in FIND or WorldMap.GATE_LETTERS.has(w.at(p)) or w.gates.has(p):
			check(seen.has(p), "%s: %s at %s (%s) can be reached" % [what, w.at(p), p, w.land(p)])
	var shut := {}                                    # open ground nobody can get to
	for p in w.cells:
		if w.walkable(p) and not seen.has(p):
			shut[w.land(p)] = int(shut.get(w.land(p), 0)) + 1
	for id in shut:
		check(shut[id] <= 6, "%s: %d open squares of %s are walled in" % [what, shut[id], id])
	var half := HeroTop.HALF
	for p in seen:                                    # from square to square, the box touches no prop's foot
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			if seen.has(p + d):
				for step in 5:
					var at := (Vector2(p) + Vector2(0.5, 0.5) + Vector2(d) * step / 4.0) * TILE
					if w.prop_blocks(Rect2(at - half, half * 2.0)):
						check(false, "%s: the hero snags between %s and %s" % [what, p, p + d])
						break


## Where people.json puts everyone of the light realm, and where the story moves them later.
func _people() -> Array:
	var out := []
	for d in RulesData.get_file("people").get("people", []):
		for pl: Dictionary in [d.place, d.get("moved", {}).get("place", {})]:
			if pl.get("land", "umbral_reach") != "umbral_reach":     # Shadowfall's stand by a Mine there (test_shadowfall.gd)
				out.append({"id": d.id, "place": pl})
	return out


func test_everything_in_the_light_realm_can_be_walked_to() -> void:
	_all_abilities()
	var w := WorldMap.load_realm()
	_check_world(w, "the realm")
	var seen := _reached(w, w.home)
	var ow = load("res://overworld/overworld.gd").new()
	ow.world = w
	for d in _people():
		var at: Vector2i = ow.person_cell(d)
		check(seen.has(at), "%s can be reached" % d.id)
		var want: Vector2i = w.lands[WorldMap.realm_id(d.place.land)].rect.position + Vector2i(int(d.place.col), int(d.place.row))
		check_eq(at, want, "%s stands on their own square" % d.id)
	ow.free()
	for id in w.lands:                                # and every land has a way in from each neighbour it shares ground with
		check(seen.keys().any(func(p): return w.land(p) == id), "%s can be entered" % id)
	Game.reset()


func test_everything_in_the_dark_land_can_be_walked_to() -> void:
	_all_abilities()
	_check_world(WorldMap.load_nightfall(), "the dark land")
	Game.reset()


func test_no_picture_covers_a_thing_to_find() -> void:
	for w: WorldMap in [WorldMap.load_realm(), WorldMap.load_nightfall()]:
		var things := {}
		for p in w.cells:
			if w.at(p) in "MSLT+":
				things[p] = w.at(p)
		if not w.nightfall:
			for d in _people():
				things[w.lands[WorldMap.realm_id(d.place.land)].rect.position + Vector2i(int(d.place.col), int(d.place.row))] = d.id
		for q in w.props:
			if q.name in ALONE:
				continue
			var art := Rect2(q.at - Vector2(q.meta.anchor[0], q.meta.anchor[1]), Vector2(q.meta.size[0], q.meta.size[1]))
			for p in things:
				check(not art.intersects(Rect2(Vector2(p) * TILE, Vector2.ONE * TILE).grow(-4)), "%s covers %s at %s" % [q.name, things[p], p])


## A picture with something painted in it (a banner on a thin pole is about a fifteenth of its box).
func _painted(t: Texture2D) -> bool:
	if t == null:
		return false
	var b := SeeThrough._bits(t)
	return b.get_true_bit_count() * 25 >= b.get_size().x * b.get_size().y


func test_nothing_that_blocks_is_ever_undrawn() -> void:
	for w: WorldMap in [WorldMap.load_realm(), WorldMap.load_nightfall()]:
		var holder := Node2D.new()
		var sprites := RealmProps.build(w, holder)
		check_eq(sprites.size(), w.props.size(), "every prop has a sprite, with its picture or without")
		for i in sprites.size():
			var foot: Array = w.props[i].meta.get("foot", [])
			if foot.size() == 4:
				check(sprites[i].visible and _painted(sprites[i].texture), "%s stops the hero, so it shows" % w.props[i].name)
		var drawn := {}                               # and so does every other shut square: rock, a gate, or under a prop
		var tiles := RealmTiles.new(w)
		for d in RealmProps.decor_spots(w) + RealmBorders.spots(w):
			for c in d.cells if d.gate else []:
				drawn[c] = true
		for p in w.cells:
			if WorldMap.GATE_LETTERS.has(w.at(p)) or w.gates.has(p):
				check(drawn.has(p) or tiles.object(p) != "", "the gate at %s shows" % p)
		holder.free()


func test_a_stand_in_for_every_prop() -> void:            # as in the web build, which has no painted pictures
	for f in DirAccess.get_files_at(WorldMap.PROP_DIR):
		if f.ends_with(".json"):
			var m := WorldMap.prop_meta(f.get_basename())
			var img := StandIn.draw(f.get_basename(), Vector2i(int(m.size[0]), int(m.size[1])))
			check_eq(img.get_size(), Vector2i(int(m.size[0]), int(m.size[1])), "%s: its real size" % f)
			check(_painted(ImageTexture.create_from_image(img)), "%s: something to see" % f)


func test_tall_props_fade_while_the_hero_is_behind() -> void:
	Game.reset()
	Scenes.goto("overworld")
	await physics_frames(2)
	var ow = Scenes.screen
	for m in ow.monsters:
		m.set_physics_process(false)
	ow.hero.set_physics_process(false)
	for name in ["cottage_a", "weepingwold_willow", "shadowgate_portal_arch"]:
		var s: Sprite2D = null
		for q in ow.prop_sprites + ow.decor.sprites:
			if q.get_meta("prop") == name:
				s = q
				break
		if s == null:
			check(false, "%s is on the map" % name)
			continue
		var behind := Vector2.INF                         # a spot where the picture is over him
		for y in range(-4, -int(s.texture.get_height()), -4):
			for x in range(-60, 61, 6):
				if behind == Vector2.INF and SeeThrough.hides(s, s.position + Vector2(x, y)):
					behind = s.position + Vector2(x, y)
		check(behind != Vector2.INF, "%s can hide him" % name)
		ow.hero.position = behind
		await physics_frames(20)
		check(absf(s.self_modulate.a - 0.45) < 0.01, "%s fades (%.2f)" % [name, s.self_modulate.a])
		ow.hero.position = s.position + Vector2(0, 14)
		await physics_frames(20)
		check_eq(s.self_modulate.a, 1.0, "%s is solid again when he is in front" % name)


func test_every_boardwalk_goes_from_bank_to_bank() -> void:
	Game.reset()                                          # no swimming
	var w := WorldMap.load_realm()
	var seen := {}
	var n := 0
	for q in w.props:
		if "boardwalk" in q.name:
			n += 1
			var row := floori((q.at.y - 1.0) / TILE)
			for x in [q.at.x - 24.0, q.at.x, q.at.x + 24.0]:
				seen[Vector2i(floori(x / TILE), row)] = true
	check(n > 0, "the Mirefen has boardwalks")
	for p: Vector2i in seen:
		check(w.walkable(p), "you can walk the boards at %s" % p)
		for d in [Vector2i.LEFT, Vector2i.RIGHT]:
			check(seen.has(p + d) or w.walkable(p + d), "the boards at %s lead on to ground" % p)


func test_every_land_has_its_monsters() -> void:
	for realm in ["light", "nightfall"]:
		Game.reset()
		Scenes.goto("overworld", {"realm": realm})
		await physics_frames(1)
		var ow = Scenes.screen
		var count := {}
		for m in ow.monsters:
			var id: String = ow.world.land(m.born)
			count[id] = int(count.get(id, 0)) + 1
			check(ow.world.walkable(m.born), "%s in %s is born on open ground" % [m.kind, id])
			check(m.kind in MapMonster.OF_LAND[WorldMap.realm_id(id)], "%s belongs in %s" % [m.kind, id])
		for id in ow.world.lands:
			if MapMonster.OF_LAND.has(WorldMap.realm_id(id)):
				check(count.get(id, 0) > 0, "%s has monsters" % id)
		print("  monsters, %s: %s" % [realm, count])
	Game.reset()


## Nothing covers him: no foot in his box, and no tall picture over him (but the one he is drawn in front of).
func _check_clear(ow: Node, what: String) -> void:
	ow._see(1.0)
	check(not ow.world.prop_blocks(Rect2(ow.hero.position - HeroTop.HALF, HeroTop.HALF * 2.0)), "%s: not inside a prop" % what)
	for s in ow.see.tall:
		check(s.self_modulate.a == 1.0, "%s: %s covers him" % [what, s.get_meta("prop")])


func test_a_new_game_starts_in_the_square_facing_maera() -> void:
	Game.reset()
	Scenes.goto("overworld")
	await physics_frames(2)
	var ow = Scenes.screen
	_check_clear(ow, "a new game")
	var maera: Person = ow.people.filter(func(p): return p.id == "maera")[0]
	var d: Vector2 = maera.position - ow.hero.position
	check(d.length() < 5.0 * TILE and d.length() > 1.5 * TILE, "a few steps from Maera (%.1f)" % (d.length() / TILE))
	check(d.normalized().dot(ow.hero.facing) > 0.8, "looking at her")


func test_no_arrival_puts_the_hero_inside_a_prop() -> void:
	for realm in ["light", "nightfall"]:
		_all_abilities()
		Scenes.goto("overworld", {"realm": realm})
		await physics_frames(1)
		var ow = Scenes.screen
		ow.set_physics_process(false)
		ow.hero.set_physics_process(false)
		var w: WorldMap = ow.world
		_check_clear(ow, "%s: the start" % realm)
		for p in w.waystones:
			ow._stand(p)
			check_eq(ow.hero.cell(), p, "still on the waystone")
			_check_clear(ow, "%s: the waystone at %s" % [realm, p])
		for p in w.cells:
			if w.at(p) in "MSP":                          # out of a Mine, through the Portal
				ow._stand(ow._beside(p))
				_check_clear(ow, "%s: beside %s at %s" % [realm, w.at(p), p])
			elif w.at(p) == "H" and w.walkable(p):
				ow._stand(p)
				ow._see(1.0)
				for s in ow.see.tall:
					check(SeeThrough.square(s) != p or s.self_modulate.a == 1.0, "the house at %s stays solid at its door" % p)
			elif w.walkable(p):                           # over a land's border: no foot in the way
				for d in [Vector2i.RIGHT, Vector2i.DOWN]:
					if w.walkable(p + d) and w.land(p + d) != w.land(p):
						for q in [p, p + d]:
							ow.hero.place(q)
							check(not w.prop_blocks(Rect2(ow.hero.position - HeroTop.HALF, HeroTop.HALF * 2.0)), "the border at %s is clear" % q)
	Game.reset()
