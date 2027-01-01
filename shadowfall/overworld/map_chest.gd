class_name MapChest
## The realm's chests (T): interact beside one opens it for good (a flag in the save) and pays its land's gold.

const GOLD := {"emberhold": 10, "weepingwold": 15, "hollowcrown": 20, "drowned_mere": 25, "wintermarch": 30,
	"cinder_wastes": 35, "mirefen": 40, "shadowgate": 40, "umbral_reach": 50}


static func _flag(ow: Node, c: Vector2i) -> String:
	return "map_chest_%s_%d_%d" % [ow.realm, c.x, c.y]


static func is_open(ow: Node, c: Vector2i) -> bool:
	return Game.flags.get(_flag(ow, c), false)


## The shut chest the hero stands on or beside, or (-1, -1).
static func near(ow: Node) -> Vector2i:
	for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN,
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var c: Vector2i = ow.hero.cell() + d
		if ow.world.at(c) == "T" and not is_open(ow, c):
			return c
	return Vector2i(-1, -1)


## Opens the chest `near` the hero. False when there is none.
static func open_near(ow: Node) -> bool:
	var c := near(ow)
	if c.x < 0:
		return false
	Game.flags[_flag(ow, c)] = true
	var got := Vitals.pick_up_gold(GOLD.get(WorldMap.realm_id(ow.world.land(c)), 10))
	Audio.play_sfx("coin")
	ow.show_banner("%d gold" % got)
	Game.save()
	Game.changed.emit()                        # redraws it open (refresh)
	return true


## The "[G] Open" hint: the text box's frame and font, small, over the chest G would open now. "[G] to talk"
## floats over whoever he would talk to (Overworld.person_near).
static func make_hint() -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "ChestHint"
	p.add_theme_stylebox_override("panel", UiStyle.frame(4))
	var row := HBoxContainer.new()
	row.add_child(UiStyle.label("", "body", UiStyle.LIGHT0))
	row.add_child(UiStyle.label("Open"))
	p.add_child(row)
	p.visible = false
	return p


static func show_hint(ow: Node, p: PanelContainer) -> void:
	var who: Person = null if ow.talking else ow.person_near()
	var c := Vector2i(-1, -1) if ow.talking or who != null else near(ow)
	var talk: bool = who != null
	p.visible = talk or c.x >= 0
	if p.visible:
		(p.get_child(0).get_child(0) as Label).text = Controls.cap("interact") if Controls.pad else "[%s]" % UiSettings.key_name("interact")
		(p.get_child(0).get_child(1) as Label).text = "to talk" if talk else "Open"
		p.reset_size()
		var at := who.position + who.mark.position - Vector2(0, Person.Mark.HIGH + 6.0) if talk \
				else (Vector2(c) + Vector2(0.5, -0.35)) * LevelFile.TILE
		if talk:
			at.y += sin(Time.get_ticks_msec() * 0.003) * 1.5      # it floats, like the "!"
		var top: Vector2 = ow.get_canvas_transform() * at
		p.position = (top - Vector2(p.size.x / 2.0, p.size.y)).round()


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
