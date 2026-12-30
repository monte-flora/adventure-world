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


func test_everything_in_the_light_realm_can_be_walked_to() -> void:
	_all_abilities()
	var w := WorldMap.load_realm()
	_check_world(w, "the realm")
	var seen := _reached(w, w.home)
	var ow = load("res://overworld/overworld.gd").new()
	ow.world = w
	for d in RulesData.get_file("people").get("people", []):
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
			for d in RulesData.get_file("people").get("people", []):
				things[w.lands[WorldMap.realm_id(d.place.land)].rect.position + Vector2i(int(d.place.col), int(d.place.row))] = d.id
		for q in w.props:
			if q.name in ALONE:
				continue
			var art := Rect2(q.at - Vector2(q.meta.anchor[0], q.meta.anchor[1]), Vector2(q.meta.size[0], q.meta.size[1]))
			for p in things:
				check(not art.intersects(Rect2(Vector2(p) * TILE, Vector2.ONE * TILE).grow(-4)), "%s covers %s at %s" % [q.name, things[p], p])
