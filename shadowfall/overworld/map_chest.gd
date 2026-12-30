class_name MapChest
## The realm's chests (T): interact beside one opens it for good (a flag in the save) and pays its land's gold.

const GOLD := {"emberhold": 10, "weepingwold": 15, "hollowcrown": 20, "drowned_mere": 25, "wintermarch": 30,
	"cinder_wastes": 35, "mirefen": 40, "shadowgate": 40, "umbral_reach": 50}


static func _flag(ow: Node, c: Vector2i) -> String:
	return "map_chest_%s_%d_%d" % [ow.realm, c.x, c.y]


static func is_open(ow: Node, c: Vector2i) -> bool:
	return Game.flags.get(_flag(ow, c), false)


## Opens the shut chest the hero stands on or beside. False when there is none.
static func open_near(ow: Node) -> bool:
	for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN,
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var c: Vector2i = ow.hero.cell() + d
		if ow.world.at(c) == "T" and not is_open(ow, c):
			Game.flags[_flag(ow, c)] = true
			var got := Vitals.pick_up_gold(GOLD.get(WorldMap.realm_id(ow.world.land(c)), 10))
			Audio.play_sfx("coin")
			ow.show_banner("%d gold" % got)
			Game.save()
			Game.changed.emit()                # redraws it open (refresh)
			return true
	return false


## Every opened chest shows its open picture (without the painted art its old tile goes).
static func refresh(ow: Node) -> void:
	var sprites: Dictionary = ow.world.get_meta("chests", {})
	for c: Vector2i in ow.world.cells:
		if ow.world.at(c) == "T" and is_open(ow, c):
			if is_instance_valid(sprites.get(c)):
				var s: Sprite2D = sprites[c]
				var anchor: Array = WorldMap.prop_meta("chest_open").anchor
				s.texture = RealmProps.texture("chest_open")
				s.offset = -Vector2(anchor[0], anchor[1])
			else:
				ow.objects.erase_cell(c)
