extends Node2D
## The overworld (top-down). B1 owns this folder.
##   Scenes.goto("overworld")                              the realm, at home
##   Scenes.goto("overworld", {"at": Vector2i(c, r)})       back from a cave: next to that Mine
##   godot --path shadowfall -- --scene=overworld --at=41,54   play-test: start beside that square
##   Scenes.goto("overworld", {"realm": "nightfall"})       the Umbral Reach (Nightfall's mirror)
## Walk onto a Mine to play its cave; onto a waystone (L) to light it (heal, respawn point); G on a lit
## waystone travels to the next lit one. Ability gates (Y ivy cliff, O rubble, K shadow thorns, water,
## gate: lines) stay shut until Game.has_ability(). Tiles: art/sheets/realm_<land> (RealmTiles).
## People (rules/data/people.json, Person) stand in their realm's lands: face one and press G
## (interact) to talk; the talk runs in ui/dialogue_box (music ducked), then may open the shop or forge.

const TILE := LevelFile.TILE
const MONSTERS_PER_LAND := 4                 # 3 on the smaller map (30 × 17 screens): about as many per walk
const BEACON_BLUE := Color("6fb0ff")         # the Ember Beacon, once
var world: WorldMap
var realm := "light"
var map: TileMapLayer                         # the ground: grass, path, water
var objects: TileMapLayer                     # trees, rocks, houses, Mines, waystones, gates
var tiles: RealmTiles
var canopy: TileMapLayer                      # tree crowns, drawn over the hero
var ground: RealmGround                       # painted ground over the tiles (lands with `ground: painted`)
var painted: PaintedRealmScreen              # `painted_screen:` screens: one Gemini painting each
var prop_sprites: Array[Sprite2D] = []        # realm/props/ art from `prop:` lines (RealmProps)
var decor := {}                               # painted lands' trees, crags and gates (RealmProps.scatter)
var entities: Node2D                          # y-sorted: objects, hero, people, monsters
var dusk: RealmLight                          # CanvasModulate tint + warm PointLight2Ds
var see: SeeThrough                            # tall props fade while the hero is behind them
var chest_hint: PanelContainer                # "[G] Open" beside a shut chest, "[G] to talk" over whoever is near (MapChest)
var gates_layer: Node2D
var hero: HeroTop
var cam: Camera2D
var banner: Label
var banner_line: Label                        # small, under a land's name: its file's `says:`
var monsters: Array[MapMonster] = []
var respawn := Vector2i.ZERO
var last_cell := Vector2i(-1, -1)
var people: Array[Person] = []
var box: CanvasLayer                          # ui/dialogue_box.tscn
var talking := false
var screen: CanvasLayer                       # the shop or forge, while open (ui/)
const ON_TOP := "HL+TVPC"                    # on these squares he stands in front of the picture (a door, a waystone ...)
const TALK_REACH := Person.NEAR                 # px from the hero to a person you face
const TALK_ROOM := 56.0                       # px below a person where the hero no longer covers them
const TALK_Z := 5                             # the two who talk: over the roofs and trees around them
var heal := LumenHeal.new()                   # Q, standing still: a Lumen charge becomes a heart
## Game feel (docs/teen/gameplay §4): hit-stop freezes hero and monsters for a few frames.
const STOP_HIT := 3
const STOP_KILL := 6
const STOP_HURT := 10
const ROOM_PER_MONSTER := 70.0                # open squares each one needs: a small island gets fewer
const APART := 8.0                            # squares between a monster's home and the next one's, a person or the Portal
const LOOK_AHEAD := 0.12                      # s of the hero's speed the camera leads by
const LOOK_MAX := 40.0                        # px
var stop := 0                                 # hit-stop frames left
var shake := Juice.Shake.new()
var hurt_edge: TextureRect                    # red at the screen's edges when you are hit


func _ready() -> void:
	realm = Scenes.args.get("realm", "light")
	build(WorldMap.load_nightfall() if realm == "nightfall" else WorldMap.load_realm())
	var opts := Paths.cmdline()
	if opts.has("shot"):                      # -- --scene=overworld --shot=out.png [--cell=col,row] [--gloom=0..3]
		if opts.has("gloom"):
			Game.gloom = float(opts["gloom"]) / 3.0
		_shot(opts["shot"], opts.get("cell", ""))
	else:
		if realm == "nightfall":
			Story.on_shrines()
		_play_story.call_deferred()           # a new Stone's memory, once the screen's own tune has started
		if realm == "light" and Opening.due():
			add_child(Opening.new(self))


func _play_story() -> void:
	Story.play_due(self)


## Saves a screenshot (a silent window, not headless) and quits: for checking the art.
func _shot(path: String, cell: String) -> void:
	var c := cell.split(",")
	if c.size() == 2:
		hero.place(Vector2i(int(c[0]), int(c[1])))
		cam.position = hero.position
		cam.reset_smoothing()
	for i in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


func build(w: WorldMap) -> void:
	world = w
	for e in w.errors:
		push_warning("overworld: " + e)
	map = TileMapLayer.new()
	objects = TileMapLayer.new()
	canopy = TileMapLayer.new()
	tiles = RealmTiles.new(w)
	tiles.paint(map, objects, canopy)
	add_child(map)
	ground = RealmGround.new(w)
	if ground.build():
		add_child(ground)
	else:
		ground.free()
		ground = null
	painted = PaintedRealmScreen.new(w)
	add_child(painted)
	gates_layer = Node2D.new()
	gates_layer.draw.connect(_draw_marks)
	add_child(gates_layer)
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true            # whoever stands lower draws in front
	objects.y_sort_enabled = true
	entities.add_child(objects)
	add_child(entities)
	prop_sprites = RealmProps.build(w, entities, canopy)
	decor = RealmProps.scatter(w, entities)
	MapChest.refresh(self)
	painted.apply(prop_sprites + decor.sprites, decor.gates, objects)
	see = SeeThrough.new(prop_sprites + decor.sprites)
	Game.changed.connect(_on_game_changed)
	tiles.refresh(objects, waystone_lit)
	hero = HeroTop.new()
	hero.world = w
	hero.hurt.connect(_on_hurt)
	hero.swung.connect(_on_swing)
	respawn = _beside(w.home) if w.at(w.home) == "P" else w.home      # the dark land's home is its Portal
	var start := respawn
	if Scenes.args.has("at"):
		var at = Scenes.args["at"]
		if at is String:                    # play-testing: -- --scene=overworld --at=col,row
			var p: PackedStringArray = at.split(",")
			at = Vector2i(int(p[0]), int(p[1]))
		start = _beside(at)
	elif Scenes.args.has("from_cave"):       # out of a cave the map didn't send him into (-- --scene=cave --file=...)
		var mine: Variant = _mine_of(str(Scenes.args["from_cave"]))
		if mine != null:
			start = _beside(mine)
	_stand(start)
	last_cell = hero.cell()
	_fit_save()
	entities.add_child(hero)
	_spawn_monsters()
	_spawn_people()
	if not Scenes.args.has("at"):
		_face_someone()
	add_child(canopy)
	cam = Camera2D.new()
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = w.size.x * TILE
	cam.limit_bottom = w.size.y * TILE
	cam.position = hero.position
	add_child(cam)
	cam.reset_smoothing()
	var light := GloomLight.new()
	add_child(light)
	map.material = light.world_material
	objects.material = light.world_material
	canopy.material = light.world_material
	RealmProps.shade(prop_sprites, light.painted_material)
	RealmProps.shade(decor.sprites, light.painted_material)
	painted.shade(light.painted_material)
	if ground:
		light.track(ground.material)
	light.follow(hero)
	light.tinted = true
	dusk = RealmLight.new()
	add_child(dusk)
	_add_glows()
	add_child(preload("res://ui/hud.tscn").instantiate())
	var ui := CanvasLayer.new()
	ui.layer = GloomLight.HUD_LAYER
	banner = Label.new()
	banner.position = Vector2(0, 20)          # top middle: the HUD has the corners
	banner.size.x = 960
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_override("font", UiStyle.font("body"))
	banner.add_theme_font_size_override("font_size", UiStyle.BODY * 3)
	banner.add_theme_color_override("font_color", UiStyle.LIGHT1)
	banner.add_theme_color_override("font_outline_color", UiStyle.INK0)
	banner.add_theme_constant_override("outline_size", 6)
	banner.position.y = 56
	banner_line = Label.new()
	banner_line.position.y = UiStyle.BODY * 3 + 12
	banner_line.size.x = 960
	banner_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_line.add_theme_font_override("font", UiStyle.font("body"))
	banner_line.add_theme_font_size_override("font_size", UiStyle.BODY)
	banner_line.add_theme_color_override("font_color", UiStyle.INK7)
	banner_line.add_theme_color_override("font_outline_color", UiStyle.INK0)
	banner_line.add_theme_constant_override("outline_size", 4)
	banner.add_child(banner_line)               # fades with the name
	ui.add_child(banner)
	hurt_edge = _hurt_edge()
	ui.add_child(hurt_edge)
	chest_hint = MapChest.make_hint()
	ui.add_child(chest_hint)
	add_child(ui)
	box = preload("res://ui/dialogue_box.tscn").instantiate()
	add_child(box)
	_arrive(hero.cell(), true)


func _physics_process(_dt: float) -> void:
	if hero == null:
		return
	cam.offset = shake.step(_dt)
	_see(_dt)
	MapChest.show_hint(self, chest_hint)
	if stop > 0:
		stop -= 1
		if stop == 0 and not talking:
			_freeze(false)
	cam.position = hero.position + (hero.velocity * LOOK_AHEAD).limit_length(LOOK_MAX)
	heal.step(Input.is_action_pressed("heal"), hero.velocity.length() < 1.0)
	var c := hero.cell()
	if c != last_cell and not talking:        # a step back to talk is no step on the map
		last_cell = c
		_arrive(c)


## The hero just stepped onto square c (or starts there: then a Portal or Mine underfoot waits for a step).
func _arrive(c: Vector2i, starting := false) -> void:
	if c == lost_light_cell():
		Vitals.recover_lost_light()
	var id := world.land(c)
	dusk.enter(WorldMap.realm_id(id) if id != "" else "drowned_mere", starting)    # no land: the open lake
	if id != "" and not Game.flags.get("seen_land_" + id, false):
		Game.flags["seen_land_" + id] = true
		if not (starting and Opening.due()):       # it shows the name itself, after the song
			show_banner(world.land_name(id), world.lands[id].says)
	if starting and world.at(c) in "MSPC":
		return
	match world.at(c):
		"L":
			light_waystone(c)
		"M", "S":
			if world.cave_of.has(c) and not _shut(c):
				Scenes.goto("cave", V3Doors.from_the_map({"file": world.cave_of[c], "from": "overworld", "realm": realm, "mine": c,
						"land": WorldMap.names_id(id)}))
		"C":
			if realm == "nightfall":                # the Shadow Castle: its first level (boss/castle.gd)
				Scenes.goto("boss", {"castle": 1})
		"P":
			if realm == "nightfall":
				Scenes.goto("overworld", {"realm": "light", "at": _portal_in_light()})
			elif Game.stones.size() >= Game.STONES.size():
				_cross()


## A Mine that waits for others (CaveV3.shut_by): the words over the map say why, and where to go. True: it stays shut.
func _shut(c: Vector2i) -> bool:
	var need := CaveV3.shut_by(world.cave_of[c])
	if need.is_empty():
		return false
	var where := []
	for f in need:
		var new := LevelFile.load_file(Paths.level(CaveV3.swap({"file": f})["file"]))
		var at = world.cave_of.find_key(f)
		where.append(new.setting("name") + (" (%s)" % _compass(Vector2(at - c)) if at != null else ""))
	var door := LevelFile.load_file(Paths.level(CaveV3.swap({"file": world.cave_of[c]})["file"]))
	show_banner(door.setting("name"), "%s %s." % [door.setting("shut", "The way in is shut. First:"), " and ".join(where)])
	return true


static func _compass(v: Vector2) -> String:
	return ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(v.angle() / (PI / 4.0)), 8)]


## Through the Shadowgate. The first time, a night in front of it comes first.
func _cross() -> void:
	if Story.on_map and not Story.seen("night_at_gate") and not Game.flags.has("shadow_king_beaten"):
		await Story.play("night_at_gate", self)
	Quests.event("portal")
	Scenes.goto("overworld", {"realm": "nightfall"})


## A land's name across the top the first time you enter it, its line small under it: fades in, holds, fades out.
func show_banner(text: String, line := "") -> void:
	banner.text = text.to_upper()
	banner_line.text = line
	banner.modulate.a = 0.0
	var t := banner.create_tween()
	t.tween_property(banner, "modulate:a", 1.0, 0.6)
	t.tween_interval(2.2 if line == "" else 4.5)
	t.tween_property(banner, "modulate:a", 0.0, 0.8)
	t.tween_callback(func():
		banner.text = ""
		banner_line.text = "")


## A waystone is a lantern: lights for good, heals fully, and is where you wake after a fall.
func light_waystone(c: Vector2i) -> void:
	Game.flags["waystone_%s_%d_%d" % [realm, c.x, c.y]] = true
	Game.hearts = Game.max_hearts
	respawn = c
	Game.changed.emit()
	if realm == "light":
		Quests.event("lookout:" + WorldMap.names_id(world.land(c)))
	if realm == "light" and world.land(c) == "emberhold" and Story.ending() == "mercy" \
			and Game.flags.has("epilogue_maera") and not Game.flags.has("the_end"):
		_the_end.call_deferred()
	var blue := realm == "light" and world.land(c) == "emberhold" and Story.ending() == "" and not Story.seen("beacon_blue")
	if blue:
		Story.queue("beacon_blue")
	Story.on_waystone()
	if blue:
		var glow: PointLight2D = _waystone_lights[c]
		var halo := RealmProps.halo(BEACON_BLUE, 150.0)
		glow.color = BEACON_BLUE
		glow.add_child(halo)
		var t := glow.create_tween()
		t.tween_interval(0.4)
		t.tween_callback(_play_story)
		t.tween_property(glow, "color", RealmLight.WARM, 0.4)
		t.parallel().tween_property(halo, "modulate:a", 0.0, 0.4)
		t.tween_callback(halo.queue_free)
	else:
		_play_story.call_deferred()


## The last scene, at the Ember Beacon. Then the realm is yours to walk.
func _the_end() -> void:
	await Story.play("ending_mercy_final", self)
	Game.save()


func waystone_lit(c: Vector2i) -> bool:
	return Game.flags.get("waystone_%s_%d_%d" % [realm, c.x, c.y], false)


## G on a lit waystone: travel to the next lit one (the pause map, ui/, can offer a full list later).
func travel_from(c: Vector2i) -> bool:
	var lit: Array[Vector2i] = []
	for p in world.waystones:
		if waystone_lit(p):
			lit.append(p)
	if lit.size() < 2 or c not in lit:
		return false
	lit.sort()
	var to := lit[(lit.find(c) + 1) % lit.size()]
	_stand(to)
	last_cell = to
	respawn = to
	cam.position = hero.position
	cam.reset_smoothing()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or talking:
		return
	var p := person_near()
	if p != null:
		get_viewport().set_input_as_handled()
		talk(p)
	elif MapChest.open_near(self):
		get_viewport().set_input_as_handled()
	elif world.at(hero.cell()) == "L":
		travel_from(hero.cell())


## The nearest person the hero is facing and close to, or null.
func person_in_front() -> Person:
	var best: Person = null
	for p in people:
		var d := p.position - hero.position
		if p.visible and d.length() <= TALK_REACH and d.normalized().dot(hero.facing) > 0.3 \
				and (best == null or d.length() < (best.position - hero.position).length()):
			best = p
	return best


## Who the talk button talks to: whoever he faces, else the nearest in reach whichever way he looks (a chest or a
## waystone he stands at comes first then).
func person_near() -> Person:
	var best := person_in_front()
	if best != null or MapChest.near(self).x >= 0 or world.at(hero.cell()) == "L":
		return best
	for p in people:
		var d := p.position.distance_to(hero.position)
		if p.visible and d <= TALK_REACH and (best == null or d < best.position.distance_to(hero.position)):
			best = p
	return best


## A whole talk with p: everyone stands still, the music dips; then the shop or forge if it says so.
## Returns what the talk opened ("shop", "forge" or "").
func talk(p: Person) -> String:
	talking = true
	hero.velocity = Vector2.ZERO
	var d := p.position - hero.position
	if d != Vector2.ZERO and d.normalized().dot(hero.facing) <= 0.3:      # he had his back to them: he turns
		hero.facing = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))
		hero._animate()
	_freeze(true)
	_show_people()                            # no "!" over the talk
	p.face(hero.position)
	var stood := hero.position
	var back := _step_back(p)
	for who: Node2D in [hero, p]:
		who.z_index = TALK_Z
	Audio.duck(true)
	var c := Conversation.new(p.id)
	var picture := _talk_picture(c.node.get("pic", ""))
	var then: String = await box.talk(c)
	if picture:
		picture.queue_free()
	if then == "shop" or then == "forge":
		screen = ShopScreen.new() if then == "shop" else ForgeScreen.new()
		if then == "shop":
			screen.trader = p.id
		add_child(screen)
		await screen.closed
		screen = null
	Audio.duck(false)
	if back:
		back.kill()
	hero.position = stood
	hero.z_index = 0
	p.z_index = 0
	_freeze(false)
	talking = false
	_show_people()
	_send_prey()                              # the talk may have asked for a hunt
	Story.play_due(self)                      # the talk may have given a Stone
	return then


## The hero, talking to someone from below, is drawn over them: for the talk he stands a little further down,
## so both are seen, whatever is on that square (talk() puts him back). null when he covers nobody.
func _step_back(p: Person) -> Tween:
	var d := hero.position - p.position
	if d.y <= absf(d.x) or d.y >= TALK_ROOM:
		return null
	var t := create_tween()
	t.tween_property(hero, "position:y", p.position.y + TALK_ROOM, 0.15)
	return t


## A talk's picture (people.json "pic"), under the text box while they speak; null if it isn't there.
func _talk_picture(pic: String) -> CanvasLayer:
	if pic == "" or Intro.picture(pic) == null:
		return null
	var layer := CanvasLayer.new()
	layer.layer = box.layer - 1
	add_child(layer)
	var film := Intro.new()
	layer.add_child(film)
	film.still(pic)
	film.get_node("Hint").hide()
	return layer


## Everyone who stands in this realm.
func _spawn_people() -> void:
	var taken := {}
	for d: Dictionary in RulesData.get_file("people").get("people", []):
		var moved: Dictionary = d.get("moved", {})          # somewhere else once its "if" is true
		if not moved.is_empty() and Conversation.check_condition(moved["if"], false):
			d = d.merged(moved, true)
		if (d["place"]["land"] == "umbral_reach") != (realm == "nightfall"):
			continue
		var at := person_cell(d, taken)
		if at.x < 0:
			push_warning("overworld: no place for %s" % d.get("id"))
			continue
		taken[at] = true
		var p := Person.new()
		p.setup(d, at, world)
		p.hero = hero
		people.append(p)
		entities.add_child(p)
	_show_people()


## Where a person stands: their land's top-left (or their `mine`, by its cave file) plus their row and
## column, or the nearest open square.
func person_cell(d: Dictionary, taken := {}) -> Vector2i:
	var pl: Dictionary = d.get("place", {})
	var id := str(pl.get("land", ""))
	for key in [id, WorldMap.realm_id(id), WorldMap.names_id(id)]:
		if world.lands.has(key):
			var from: Vector2i = world.cave_of.find_key(pl["mine"]) if pl.has("mine") else world.lands[key].rect.position
			var want := from + Vector2i(int(pl.get("col", 0)), int(pl.get("row", 0)))
			for r in 5:
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						var q := want + Vector2i(dx, dy)
						if maxi(absi(dx), absi(dy)) == r and _can_stand(q) and not taken.has(q):
							return q
	return Vector2i(-1, -1)


func _can_stand(q: Vector2i) -> bool:
	return world.walkable(q) and world.at(q) not in "MSPLHY" and not world.gates.has(q)


func _show_people() -> void:
	for p in people:
		p.visible = Conversation.visible(p.id)
		p.mark.visible = not talking and Quests.waits_for(p.id)


## A save from the smaller map (30 × 17 screens) holds squares of that map. A lit waystone that is
## no longer on a waystone lights the nearest one to where it went; a Lost Light on a square you can
## no longer stand on waits at the nearest waystone (or home).
func _fit_save() -> void:
	var lead := "waystone_%s_" % realm
	for key: String in Game.flags.keys():
		var xy := key.trim_prefix(lead).split("_")
		if not key.begins_with(lead) or xy.size() != 2:
			continue
		var c := Vector2i(int(xy[0]), int(xy[1]))
		if world.at(c) != "L":
			Game.flags.erase(key)
			if not world.waystones.is_empty():
				var to := world.nearest_waystone(WorldMap.moved(c))
				Game.flags["waystone_%s_%d_%d" % [realm, to.x, to.y]] = true
	var ll := lost_light_cell()
	if ll.x >= 0 and not world.walkable(ll):
		var to := world.nearest_waystone(WorldMap.moved(ll))
		var where: Dictionary = Game.flags["lost_light"]["where"]
		where["x"] = to.x
		where["y"] = to.y


## Where this realm's Lost Light waits, or (-1, -1).
func lost_light_cell() -> Vector2i:
	var w: Dictionary = Vitals.lost_light().get("where", {})
	if w.get("scene", "") != "overworld" or w.get("realm", "") != realm:
		return Vector2i(-1, -1)
	return Vector2i(w.x, w.y)


func _on_hurt(hearts_left: int) -> void:
	heal.hit()
	hit_stop(STOP_HURT)
	shake.add(5, 12)
	hurt_edge.modulate.a = 1.0
	hurt_edge.create_tween().tween_property(hurt_edge, "modulate:a", 0.0, 0.4)
	if hearts_left <= 0:                      # no lives: the gold stays as a Lost Light; wake at the last lantern
		var c := hero.cell()
		Vitals.die({"scene": "overworld", "realm": realm, "x": c.x, "y": c.y})
		_stand(respawn)
		hero.iframes = HeroTop.HURT_IFRAMES
		last_cell = respawn
		Game.changed.emit()


func _on_swing(at: Vector2, _facing: Vector2) -> void:
	for m in monsters.duplicate():
		if is_instance_valid(m) and hero.sword_hits(m.position):
			var fresh: bool = m.flash <= 0
			var killed: bool = m.hit(Forge.sword_damage(), at)
			if fresh:
				Vitals.lumen_hit()
				_hit_fx(m, killed)


## A sword hit lands: sparks, a short stop and a tap of shake; a kill stops longer, shakes harder,
## plays the monster's poof and lets its light out as motes.
func _hit_fx(m: MapMonster, killed: bool) -> void:
	if not killed:
		hit_stop(STOP_HIT)
		shake.add(1, 4)
		Juice.burst(self, m.position, Color("fff2a8"), 6, 90.0, 0.2)
		return
	hit_stop(STOP_KILL)
	shake.add(2, 6)
	var poof := AnimatedSprite2D.new()
	poof.sprite_frames = m.sprite.sprite_frames
	poof.offset = m.sprite.offset
	poof.position = m.position + m.sprite.position
	poof.animation_finished.connect(poof.queue_free)
	add_child(poof)
	poof.play("poof")
	Juice.burst(self, m.position, Color("f7c64a"), 16, 70.0, 0.9, 2.0, -40.0)


## Freeze the hero and the monsters for `frames` physics frames (a longer stop is never cut short).
func hit_stop(frames: int) -> void:
	if frames > stop:
		stop = frames
		_freeze(true)


func _freeze(on: bool) -> void:
	hero.set_physics_process(not on)
	for p in people:
		p.set_physics_process(not on)
	for m in monsters:
		if is_instance_valid(m):
			m.set_physics_process(not on)
			m.sprite.speed_scale = 0.0 if on else 1.0


func _hurt_edge() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0.76, 0.23, 0.23, 0.0), Color(0.76, 0.23, 0.23, 0.7)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.1, 0.5)
	var r := TextureRect.new()
	r.texture = tex
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate.a = 0.0
	return r


func _add_monster(m: MapMonster) -> void:
	m.died.connect(_on_monster_died)
	monsters.append(m)
	entities.add_child(m)


func _on_monster_died(m: MapMonster) -> void:
	monsters.erase(m)
	if realm == "light":
		Quests.event("defeat:%s:%s" % [WorldMap.names_id(world.land(m.born)), m.kind])
		_send_prey()


const PREY_NEAR := 20.0                       # squares from the hero a hunted foe comes at, or more ...
const PREY_FAR := 34.0                        # ... and less, if there is room


## A quest that asks for foes never runs out of them: with none left that you can walk to, one more
## comes, out of sight but near if you are in that land.
func _send_prey() -> void:
	var hunts := Quests.hunts()
	if realm != "light" or hunts.is_empty():
		return
	var here := hero.cell()
	var reach := _reach(here)
	for hunt: Array in hunts:
		var id := WorldMap.realm_id(hunt[0])
		if monsters.any(func(m): return is_instance_valid(m) and hunt[1] in ["any", m.kind] \
				and world.land(m.born) == id and reach.has(m.born)):
			continue
		var pool := reach.keys().filter(func(p): return world.land(p) == id and world.cells[p] in "GFB" \
				and (p - here).length() > PREY_NEAR)
		var near := pool.filter(func(p): return (p - here).length() < PREY_FAR)
		if not pool.is_empty():
			var m := MapMonster.new()
			var kind: String = MapMonster.kind_for(id, 0) if hunt[1] == "any" else hunt[1]
			m.setup(world, hero, kind, (pool if near.is_empty() else near).pick_random(), randi())
			_add_monster(m)


## Every square you can walk to from `from` with the Stones you hold.
func _reach(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not seen.has(p + d) and world.walkable(p + d):
				seen[p + d] = true
				queue.append(p + d)
	return seen


func _spawn_monsters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if realm == "light" else 13
	var by_land := {}
	var spots := world.cells.keys()
	spots.sort()
	for p in spots:
		var ch: String = world.cells[p]
		if ch in "GFB" and world.walkable(p) and (p - world.home).length() > 8.0:    # B: the Mirefen is all bog
			by_land.get_or_add(world.land(p), []).append(p)
	var born: Array[Vector2i] = [world._first("P")]
	for d in RulesData.get_file("people").get("people", []) if realm == "light" else []:
		born.append(person_cell(d))
	var lands := by_land.keys()
	lands.sort()
	if realm == "light" and Story.ending() == "mercy":
		lands.erase("emberhold")              # peace at home
	for id in lands:
		var pool: Array = by_land[id]
		for i in mini(MONSTERS_PER_LAND, ceili(pool.size() / ROOM_PER_MONSTER)):
			var kind := MapMonster.kind_for("umbral_reach" if realm == "nightfall" else id, i)
			var m := MapMonster.new()
			var at: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			for tries in 40:                  # apart from each other, and not on top of the Portal or a person
				if born.all(func(q): return (at - q).length() >= APART):
					break
				at = pool[rng.randi_range(0, pool.size() - 1)]
			born.append(at)
			m.setup(world, hero, kind, at, rng.randi())
			_add_monster(m)
	_send_prey()


## Puts the hero on square c; on a waystone at its foot, in front of the stone.
func _stand(c: Vector2i) -> void:
	hero.place(c)
	var foot := hero.position + Vector2(0, TILE / 2.0 - 2.0)
	if world.at(c) == "L" and hero._fits(foot):
		hero.position = foot


## A new game: he looks at the person nearest to him (Maera, in the square).
func _face_someone() -> void:
	var best := 6.0 * TILE
	for p in people:
		var d := p.position - hero.position
		if p.visible and d.length() < best:
			best = d.length()
			hero.facing = Vector2(signf(d.x), 0) if absf(d.x) >= absf(d.y) else Vector2(0, signf(d.y))


## Tall props fade while he is behind them; at a door or on a waystone he is drawn in front of it instead.
func _see(dt: float) -> void:
	var c := hero.cell()
	var top := world.at(c) in ON_TOP
	if not talking:                           # talk() draws the two over the roofs
		hero.z_index = 1 if top else 0
	see.step(hero.position, dt, c if top else Vector2i(-1, -1))


## The Mine that leads to this cave file, or null.
func _mine_of(file: String) -> Variant:
	for c: Vector2i in world.cave_of:
		if file in [world.cave_of[c], CaveV3.swap({"file": world.cave_of[c]})["file"]]:
			return c
	return null


## The walkable square next to a Mine (so coming back doesn't walk straight back in).
func _beside(c: Vector2i) -> Vector2i:
	for d in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP,
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if world.walkable(c + d) and world.at(c + d) not in "MSPC":
			return c + d
	return c


func _portal_in_light() -> Vector2i:
	var light := WorldMap.load_realm()
	var p := light._first("P")
	return p if p.x >= 0 else light.home


func _draw_marks() -> void:
	var ll := lost_light_cell()
	if ll.x >= 0:                             # your Lost Light: the gold you dropped
		var at := Vector2(ll) * TILE + Vector2.ONE * TILE / 2.0
		gates_layer.draw_circle(at, 12, Color(1.0, 0.85, 0.4, 0.35))
		gates_layer.draw_circle(at, 5, Color("ffe08a"))
	for p in world.waystones:                 # a lit lantern's warm pool
		if waystone_lit(p):
			gates_layer.draw_circle(Vector2(p) * TILE + Vector2.ONE * TILE / 2.0, 30, Color(1.0, 0.8, 0.4, 0.15))


## Warm lights: the hero's lantern and each person's (unless E2's rig already gave them one), the
## houses' windows and every lit waystone.
func _add_glows() -> void:
	if not RealmLight.has_light(hero):
		RealmLight.glow(hero, Vector2(6, 4), RealmLight.LANTERN, 1.1)
	for p in people:
		if not RealmLight.has_light(p):
			RealmLight.glow(p, Vector2(0, 2), RealmLight.PERSON, 0.8)
	for c in world.cells:
		if world.cells[c] == "H" and not world.prop_cover.has(c):
			RealmLight.glow(objects, objects.map_to_local(c), RealmLight.WINDOW, 0.7)
	_waystone_glows()


var _waystone_lights := {}


func _waystone_glows() -> void:
	for p in world.waystones:
		if waystone_lit(p) and not _waystone_lights.has(p):
			_waystone_lights[p] = RealmLight.glow(objects, objects.map_to_local(p) + Vector2(0, -8), 90.0, 1.0)


func _on_game_changed() -> void:
	_waystone_glows()
	tiles.refresh(objects, waystone_lit)
	MapChest.refresh(self)
	RealmProps.refresh_gates(world, decor.get("gates", {}))
	_show_people()
	gates_layer.queue_redraw()
