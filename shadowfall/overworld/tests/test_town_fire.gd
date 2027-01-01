extends TestCase
## The hearth fire in the middle of Emberhold (user, 2026-12-31): big, and nobody walks through its stones.

const TILE := LevelFile.TILE


func _map(args := {}) -> Node:
	Scenes.goto("overworld", args)
	await physics_frames(2)
	var ow: Node = Scenes.screen
	for m in ow.monsters:
		m.queue_free()
	ow.monsters.clear()
	return ow


func _fire(w: WorldMap) -> Dictionary:
	for p in w.props:
		if p.name == "hearth_fire":
			return p
	return {}


## The stones on the ground, realm px.
func _stones(w: WorldMap) -> Rect2:
	var f := _fire(w)
	var m: Dictionary = f.meta
	return Rect2(f.at + Vector2(m.foot[0] - m.anchor[0], m.foot[1] - m.anchor[1]), Vector2(m.foot[2], m.foot[3]))


func _squares(w: WorldMap) -> Array[Vector2i]:
	var r := _stones(w)
	var out: Array[Vector2i] = []
	for y in range(floori(r.position.y / TILE), ceili(r.end.y / TILE)):
		for x in range(floori(r.position.x / TILE), ceili(r.end.x / TILE)):
			out.append(Vector2i(x, y))
	return out


## Walks him square by square; false when he gets stuck.
func _walk(ow: Node, route: Array[Vector2i]) -> bool:
	for c in route:
		var to := (Vector2(c) + Vector2(0.5, 0.5)) * TILE
		var n := 0
		while ow.hero.position.distance_to(to) > 4.0:
			ow.hero.drive = (to - ow.hero.position).normalized()
			await physics_frames(1)
			n += 1
			if n > 120:
				return false
	ow.hero.drive = Vector2.ZERO
	return true


func test_he_cannot_walk_through_it_from_any_side() -> void:
	var ow := await _map()
	var r := _stones(ow.world)
	check_eq(_squares(ow.world).size(), 6, "3 x 2 squares")
	for c in _squares(ow.world):
		check(not ow.world.walkable(c), "%s is blocked" % c)
	var half := HeroTop.HALF
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		ow.hero.position = r.get_center() - d * (r.size / 2.0 + half + Vector2.ONE * 20.0)
		ow.hero.drive = d
		await physics_frames(90)
		var gap: float = absf((ow.hero.position - r.get_center()).dot(d)) - absf((r.size / 2.0 + half).dot(d))
		check(gap > -1.0 and gap < 4.0, "going %s he stops at the stones (gap %.1f px)" % [d, gap])
		var behind: bool = ow.hero.position.y < _fire(ow.world).at.y
		check_eq(behind, d != Vector2.UP, "going %s: drawn behind it unless he is south of it" % d)
	ow.hero.drive = Vector2.ZERO


func test_he_walks_all_the_way_round() -> void:
	var ow := await _map()
	var s := _squares(ow.world)
	var a := s[0] - Vector2i.ONE
	var b := s[-1] + Vector2i.ONE
	var ring: Array[Vector2i] = []
	for x in range(a.x, b.x + 1):
		ring.append(Vector2i(x, a.y))
	for y in range(a.y + 1, b.y + 1):
		ring.append(Vector2i(b.x, y))
	for x in range(b.x - 1, a.x - 1, -1):
		ring.append(Vector2i(x, b.y))
	for y in range(b.y - 1, a.y - 1, -1):
		ring.append(Vector2i(a.x, y))
	for p in ow.people:
		ring.erase(p.cell)
	for c in ring:
		check(ow.world.walkable(c), "%s beside the fire is open" % c)
	ow.hero.place(a)
	check(await _walk(ow, ring), "once round the fire")


func test_everyone_in_town_is_out_of_it_and_within_reach() -> void:
	var ow := await _map()
	var r := _stones(ow.world)
	check(ow.hero._fits(ow.hero.position), "the start is clear")
	for p: Person in ow.people:
		if ow.world.land(p.cell) != "emberhold":
			continue
		check(not _squares(ow.world).has(p.cell), p.id + " does not stand in the fire")
		for x in [p._span.x, p._span.y]:
			check(not r.intersects(Rect2(Vector2(x, p.position.y) - HeroTop.HALF, HeroTop.HALF * 2.0)), p.id + " does not pace into it")
		check(not r.has_point(Vector2(clampf(r.get_center().x, p._span.x, p._span.y), p.position.y)), p.id + " does not pace through it")
		check(not ow.world.path(ow.world.home, p.cell).is_empty(), p.id + " can be reached")
	var maera: Person = ow.people.filter(func(p): return p.id == "maera")[0]
	for side: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:       # from the fire's side too
		check(await _walk(ow, ow.world.path(ow.hero.cell(), maera.cell + side)), "a walk to Maera")
		ow.hero.drive = Vector2(-side)
		await physics_frames(1)
		ow.hero.drive = Vector2.ZERO
		await physics_frames(5)
		check(ow.person_in_front() == maera, "he can talk to her")


func test_a_save_on_the_fires_squares_is_not_stuck() -> void:
	for c in _squares(WorldMap.load_realm()):
		Game.flags["lost_light"] = {"gold": 5, "where": {"scene": "overworld", "realm": "light", "x": c.x, "y": c.y}}
		var ow := await _map({"at": c})
		check(ow.hero._fits(ow.hero.position) and ow.world.walkable(ow.hero.cell()), "from %s he stands beside it" % c)
		check(ow.world.walkable(ow.lost_light_cell()), "gold lost on %s waits where he can get it" % c)


func test_the_flame_moves_and_the_stones_do_not() -> void:
	Scenes.goto("overworld")
	await physics_frames(2)
	var fire: Sprite2D = Scenes.screen.find_children("prop_hearth_fire", "Sprite2D", true, false)[0]
	check(fire.hframes > 1, "drawn in frames")
	check_eq(fire.texture.get_width() / fire.hframes, RealmProps.texture("hearth_fire").get_width(), "each as wide as the picture")
	var seen := {}
	for i in 90:
		await get_tree().process_frame
		seen[fire.frame] = true
	check_eq(seen.size(), fire.hframes, "every frame shows")
	var img := fire.texture.get_image()
	var w := img.get_width() / fire.hframes
	check_eq(img.get_region(Rect2i(0, 60, w, 30)).get_data(), img.get_region(Rect2i(w * 5, 60, w, 30)).get_data(), "the near stones stay still")
	var far := fire.position + Vector2(w * 3.0, -40)
	check(not SeeThrough.hides(fire, far), "he is not behind it when he stands far to its right")
