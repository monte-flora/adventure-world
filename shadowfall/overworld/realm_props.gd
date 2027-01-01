class_name RealmProps
## The realm's props (WorldMap.props, from `prop:` lines) as y-sorted Sprite2Ds: each sorts by its
## anchor (the bottom of its footprint), so the hero walks behind a canopy and in front of the trunk.
## `front` rows of a prop go on the canopy layer (always over the hero); `lights` get a warm
## LanternLight (it burns brighter as the dusk deepens, so it reads at every gloom stage) of the prop's
## kind (LIGHTS), at the .json's radius. Art: realm/props/<name>.png + .json (tools/art_import.gd).
## The overworld shades every prop (and its front rows) with GloomLight.painted_material.

## How each prop's lights burn. All far under LanternLight.HERO (176 px, 1.4): the hero stays the
## strongest light. amount/speed tune its Flicker (fire: big and fast; a window: a slow candle).
const WINDOW := {"energy": 0.55, "color": Color("f7c64a"), "amount": 0.08, "speed": 3.0}
const LAMP := {"energy": 0.8, "color": Color("ffc56a"), "amount": 0.1, "speed": 5.0}
const FORGE := {"energy": 0.9, "color": Color("f0784a"), "amount": 0.2, "speed": 7.0}
const RUNE := {"energy": 0.9, "color": Color("8fb4ff"), "amount": 0.15, "speed": 6.0}     # the Shadowgate: cold silver-blue
const WISP := {"energy": 0.9, "color": Color("a070f0"), "amount": 0.25, "speed": 9.0}     # the Umbral Reach: cold violet
const GLINT := {"energy": 0.5, "color": Color("a070f0"), "amount": 0.15, "speed": 4.0}    # a rune, a candle: the same violet, small
const MARSH := {"energy": 0.8, "color": Color("d8e27c"), "amount": 0.2, "speed": 5.0}     # the Mirefen: sickly yellow-green
const EMBER := {"energy": 0.6, "color": Color("f0784a"), "amount": 0.15, "speed": 3.0}    # a glowing crack
const FIRE := {"energy": 1.0, "color": Color("f0784a"), "amount": 0.3, "speed": 10.0}
## Props that lie flat on the ground: the hero walks over them, so they sort by their TOP edge.
const FLAT := ["mirefen_boardwalk", "mirefen_boardwalk_2"]
const WELL_FILLS := "cave_done:caves/01_the_easy_moss_cave.txt"      # The Taproot sets it too (CaveV3)
const CELLAR_OPENS := "cave_done:caves/02_the_vine_garden.txt"     # so does The Root Cellars
const GLASS := 12                          # px under a lamp's flame its glass ends
const HALO_SHARE := 0.3                   # a halo is this share of its light's pool across
const LIGHTS := {"cottage_a": WINDOW, "cottage_b": WINDOW, "tavern": WINDOW, "smithy": FORGE,
	"lamppost": LAMP, "campfire": FIRE, "hearth_fire": FIRE,
	"drowned_mere_lighthouse": RUNE, "drowned_mere_lantern_post": RUNE,
	"shadowgate_portal_arch": WISP, "shadowgate_rune_brazier": RUNE, "shadowgate_rune_brazier_2": RUNE,
	"shadowgate_rune_slab": GLINT, "shadowgate_rune_slab_2": GLINT,
	"wintermarch_brazier": FIRE,
	"cinder_wastes_forge_temple": FORGE, "cinder_wastes_ash_shrine": FIRE, "cinder_wastes_lava_crack": EMBER,
	"cinder_wastes_lava_crack_2": EMBER, "cinder_wastes_lava_crack_3": EMBER,
	"mirefen_hag_hut": MARSH, "mirefen_wisp_lantern": MARSH, "mirefen_wisp_lantern_2": MARSH,
	"umbral_reach_ruined_shrine": WISP, "umbral_reach_wisp_fire": WISP, "umbral_reach_wisp_fire_2": WISP,
	"umbral_reach_weeping_throne": WISP, "umbral_reach_candle_ring": GLINT,
	"umbral_reach_ruined_arch": GLINT, "umbral_reach_ruined_arch_2": GLINT, "portal": WISP}


## Adds one Sprite2D per prop to `sorted` (a y-sorted node); front rows to `over` if given. A prop whose picture is
## missing gets a striped stand-in (StandIn): it may stop the hero, so it is never left undrawn.
static func build(world: WorldMap, sorted: Node2D, over: Node2D = null) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for p in world.props:
		var tex := texture(p.name)
		var m: Dictionary = p.meta
		if tex == null:
			tex = StandIn.picture(p.name, m)
		var anchor := Vector2(m.anchor[0], m.anchor[1])
		var s := Sprite2D.new()
		s.name = "prop_" + p.name
		s.texture = tex
		s.centered = false
		s.offset = -anchor
		s.position = p.at
		if p.name in FLAT:
			s.position.y -= anchor.y
			s.offset.y = 0.0
		s.set_meta("prop", p.name)
		sorted.add_child(s)
		out.append(s)
		var front := int(m.get("front", 0))
		if front > 0 and over:
			var f := Sprite2D.new()
			f.texture = tex
			f.centered = false
			f.region_enabled = true
			f.region_rect = Rect2(0, 0, tex.get_width(), front)
			f.position = p.at - anchor
			over.add_child(f)
			s.set_meta("front", f)
		for l in m.get("lights", []):
			light(s, p.name, Vector2(l[0], l[1]) - anchor, float(l[2]))
		var burn := texture(p.name + "_burn")           # a fire that moves: its frames side by side (tools/flame_frames.py)
		if burn != null:
			s.texture = burn
			s.hframes = burn.get_width() / tex.get_width()
			s.add_child(Burn.new())
		if p.name == "well" and Game.flags.get(WELL_FILLS, false):
			var water := WellWater.new()
			water.position = Vector2(28, 32) - anchor
			water.use_parent_material = true
			s.add_child(water)
		if p.name == "cottage_b":                       # Tollan's
			var cellar := CellarDoor.new()
			cellar.position = Vector2(104, 137) - anchor
			cellar.use_parent_material = true
			s.add_child(cellar)
		if p.name == "mine_mouth" and _shut_mine(world, p.at):
			var roots := MineRoots.new()
			roots.position = Vector2(58, 61) - anchor        # the middle of its mouth
			roots.use_parent_material = true
			s.add_child(roots)
	if Game.flags.has("lamp_out") and Story.ending() == "":
		var lamp := dying_lamp(out)
		if lamp:
			put_out(lamp)
	return out


## The lamp that goes out as the story begins (Opening): the lamppost nearest the town fire, over Warden
## Maera. null when there is none.
static func dying_lamp(sprites: Array[Sprite2D]) -> Sprite2D:
	var fire: Sprite2D = null
	for s in sprites:
		if s.get_meta("prop") == "hearth_fire":
			fire = s
	var best: Sprite2D = null
	for s in sprites:
		if fire and s.get_meta("prop") == "lamppost" \
				and (best == null or s.position.distance_to(fire.position) < best.position.distance_to(fire.position)):
			best = s
	return best


## A lamp with no flame: its light is gone, and so is the glow painted on its glass.
static func put_out(lamp: Sprite2D) -> void:
	var l := lamp.get_node("light")
	var at: Vector2 = l.position - lamp.offset
	lamp.remove_child(l)
	l.queue_free()
	var img: Image = lamp.texture.get_image().duplicate()
	if img.is_compressed():
		img.decompress()
	for y in mini(img.get_height(), int(at.y) + GLASS):
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.v > 0.3:
				img.set_pixel(x, y, Color(Color("20242c").lerp(Color("3a4048"), c.v), c.a))
	lamp.texture = ImageTexture.create_from_image(img)


## Is this the mouth of a Mine that waits for others (CaveV3.shut_by)? Only lands with new caves have those.
static func _shut_mine(world: WorldMap, at: Vector2) -> bool:
	var c := Vector2i((at / LevelFile.TILE).floor())
	return world.land(c) in CaveV3.NEW_LANDS and world.cave_of.has(c) and not CaveV3.shut_by(world.cave_of[c]).is_empty()


## Steps its parent's frames, round and round.
class Burn extends Node:
	const FPS := 11.0
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		var s: Sprite2D = get_parent()
		s.frame = int(_t * FPS) % s.hframes



## The living roots over a shut Mine, gone when it opens (the map is built anew after every cave). Painted, when its
## picture is there (`mine_roots`, not in git); else drawn plainly.
class MineRoots extends Node2D:
	const BARK := [Color("4a3c30"), Color("6b5744"), Color("5a4838")]
	const EDGE := Color("1a1412")

	func _ready() -> void:
		var tex := RealmProps.texture("mine_roots")
		if tex:
			var s := Sprite2D.new()
			s.texture = tex
			s.use_parent_material = true
			add_child(s)

	func _draw() -> void:
		if get_child_count() > 0:
			return
		draw_rect(Rect2(-20, -24, 40, 48), EDGE)
		for i in 9:                                     # down, and leaning, one over the other
			var x := -20.0 + i * 5.0
			_root(PackedVector2Array([Vector2(x, -27), Vector2(x + 5.0 * sin(i * 2.0), -8), Vector2(x - 5.0 * sin(i * 3.0), 10), Vector2(x * 1.2, 27)]), i)
		for i in 5:                                     # and across, from post to post
			var y := -20.0 + i * 10.0
			_root(PackedVector2Array([Vector2(-26, y + 4.0 * sin(i * 2.0)), Vector2(-6, y + 5), Vector2(8, y - 3), Vector2(26, y + 4.0 * cos(i * 3.0))]), i + 1)

	func _root(pts: PackedVector2Array, i: int) -> void:
		draw_polyline(pts, EDGE, 6.0)
		draw_polyline(pts, BARK[i % 3], 4.0)
		draw_polyline(pts, BARK[i % 3].lightened(0.15), 1.0)


## The hatch to Tollan's cellar, under his window: two shut boards; open, with steps down, once The Root Cellars is done.
class CellarDoor extends Node2D:
	const EDGE := Color("1a1412")
	const WOOD := Color("5a4636")
	const LIGHT := Color("7a624c")

	func _draw() -> void:
		var open: bool = Game.flags.get(CELLAR_OPENS, false)
		draw_rect(Rect2(-17, -6, 34, 16), EDGE)
		if not open:
			for x in [-16, 1]:
				draw_rect(Rect2(x, -5, 15, 14), WOOD)
				draw_rect(Rect2(x, -5, 15, 1), LIGHT)
				draw_rect(Rect2(x + 7, -4, 1, 13), EDGE)
				draw_rect(Rect2(x + 1, -1, 13, 2), Color("34302e"))
			return
		for i in 4:                                     # steps, each darker than the one above it
			draw_rect(Rect2(-14 + i, 7 - i * 4, 28 - i * 2, 2), Color("6f675e").darkened(0.2 * i))
		for side in [-1, 1]:                            # the boards, thrown back on the ground
			var x := -29 if side < 0 else 18
			draw_rect(Rect2(x, -6, 11, 16), EDGE)
			draw_rect(Rect2(x + 1, -5, 9, 14), WOOD)
			draw_rect(Rect2(x + 1, -5, 9, 1), LIGHT)
			draw_rect(Rect2(x + 1, 0, 9, 2), Color("34302e"))


## The village well has water again once The Taproot under it is done: a grey gleam where it was black.
class WellWater extends Node2D:
	var clock := 0.0

	func _process(dt: float) -> void:
		clock += dt
		queue_redraw()

	func _draw() -> void:
		for y in range(-3, 4):                          # whole pixels, like the picture
			var w := roundf(12.0 * sqrt(1.0 - y * y / 12.5))
			draw_rect(Rect2(-w, y, w * 2.0, 1), Color("3d5860") if y > -2 else Color("22343c"))
		for i in 3:
			var x := roundf(-7.0 + i * 5.0 + 2.0 * sin(clock * (0.7 + 0.2 * i) + i * 2.0))
			draw_rect(Rect2(x, -1 + i, 4, 1), Color("9fb8bc"))


## A thin fall out of a crack in the rock (RealmBorders `springs`), 0 at its foot.
class Spring extends Node2D:
	const TALL := 92

	func _ready() -> void:
		var near := VisibleOnScreenEnabler2D.new()
		near.rect = Rect2(-12, -TALL, 24, TALL + 8)
		add_child(near)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var t := int(Time.get_ticks_msec() * 0.07)
		draw_rect(Rect2(-5, -TALL, 11, 5), Color("15191b"))              # the crack
		for x in range(-4, 5):
			var top := -TALL + 3 + absi(x)
			draw_rect(Rect2(x, top, 1, -top), Color("4d616a") if absi(x) < 4 else Color("2c3a40"))
			for k in 4:                                                   # its bright drops, each column with its own beat
				var y := top + posmod(t + x * x * 13 + x * 29 + k * 24, TALL - 6)
				draw_rect(Rect2(x, y, 1, mini(9 + (x * 5 + k * 3) % 5, -y)), Color("a9bcc2") if (x + k) % 2 == 0 else Color("7d949c"))
		for i in 7:                                                       # where it strikes the pool
			var x := (i * 5 + t / 5) % 19 - 9
			draw_rect(Rect2(x, -2 + (i * 3 + t / 7) % 6, 3, 1), Color("b9c8cc"))


## Thin steam off the lake where the basalt meets it (RealmBorders `steam`).
class Steam extends Node2D:
	func _ready() -> void:
		var near := VisibleOnScreenEnabler2D.new()
		near.rect = Rect2(-24, -90, 48, 96)
		add_child(near)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for k in 7:
			var a := fposmod(Time.get_ticks_msec() * 0.00016 + k / 7.0, 1.0)
			var at := Vector2(sin(a * 5.0 + k * 2.1) * (4.0 + 9.0 * a), -72.0 * a).round()
			draw_circle(at, roundf(3.0 + 9.0 * a), Color(0.72, 0.76, 0.78, 0.2 * sin(a * PI)))


## Painted lands draw their letters with props too (drawing only: the letters keep the collision):
## every gate square gets its gate prop (shown while shut), and F and X squares a tree or a crag
## every other square (a checkerboard, nudged a little), from the land's `forest:` / `crags:` lists.
## A gate's sprite is wider than a square, so a run of them overlaps into one mass; each square takes one
## of the prop's variants (<name>, <name>_2 .. <name>_<GATE_VARIANTS>, the ones that exist), so no stamp repeats.
const GATE_PROPS := {"Y": "ivy_cliff", "O": "rubble_heap", "K": "shadow_thorns"}
const GATE_VARIANTS := 3
## What grows on the reed squares (`B`) of a painted land. It stands in beds (one block of REED_BED squares in four,
## one square in three of it), so the bog between them stays open: you walk through both.
const REEDS := {"mirefen": ["mirefen_reeds", "mirefen_reeds_3", "mirefen_sedge", "mirefen_reeds_2", "mirefen_reeds_3"],
	"drowned_mere": ["drowned_mere_reeds", "drowned_mere_reeds_2", "drowned_mere_reeds_3"]}
const REED_BED := 5
const GATE_HEAPS := {"O": "rubble_heap"}      # a straight run of these is ONE picture: <name>_wide or _tall (+ _5 for a run of 4 or 5)
const GATE_ROCK := "riven_boulder"            # a `gate:` rock (the Riven Gap)
## The letters that are one thing to find, each with its painted picture (a missing one keeps the old tile).
const LANDMARKS := {"P": "portal", "+": "signpost", "T": "chest", "V": "vent", "L": "waystone_unlit"}
const LIT_STONE := "waystone"                 # a waystone once you lit it
const FOREST := ["oak", "pine", "dead_tree"]


## Adds the decor sprites for every painted square to `sorted`. Returns {"sprites": [...], "gates":
## {square: sprite}} (refresh_gates shows a gate's sprite only while it is shut).
static func scatter(world: WorldMap, sorted: Node2D) -> Dictionary:
	var out: Array[Sprite2D] = []
	var gates := {}
	var stones := {}
	var chests := {}
	for d in decor_spots(world) + RealmBorders.spots(world):
		var s := Sprite2D.new()
		s.name = "decor_" + d.name
		s.texture = texture(d.art)
		s.centered = false
		s.offset = -d.anchor
		s.position = d.at
		s.set_meta("prop", d.name)
		if d.has("border"):
			s.set_meta("border", d.border)
			s.set_meta("still", d.still)
			s.flip_h = d.get("turned", false)
			for x: float in d.get("springs", []):
				var spring := Spring.new()
				spring.position = Vector2(x, 20)              # down into its pool
				spring.use_parent_material = true
				s.add_child(spring)
		sorted.add_child(s)
		out.append(s)
		if d.gate:
			for c in d.cells:
				gates[c] = s
		elif d.name == LANDMARKS["L"]:
			stones[d.cell] = s
		elif d.name == LANDMARKS["T"]:
			chests[d.cell] = s
		elif d.name == LANDMARKS["P"]:
			for l in WorldMap.prop_meta(d.art).get("lights", []):
				light(s, d.name, Vector2(l[0], l[1]) - d.anchor, float(l[2]))
	world.set_meta("waystones", stones)
	world.set_meta("chests", chests)
	for b: Dictionary in RealmBorders.TABLE:
		for c: Vector2i in b.get("steam", []):
			if world.at(c) == "W":
				var steam := Steam.new()
				steam.position = (Vector2(c) + Vector2(0.8, 0.9)) * LevelFile.TILE
				sorted.add_child(steam)
	refresh_gates(world, gates)
	return {"sprites": out, "gates": gates}


## Where scatter puts each decor sprite: [{"name", "art" (the picture: name or one of its variants), "at" (px),
## "anchor", "cell", "cells" (every gate square it stands for), "gate"}] (the
## painted-screen layout draws the same ones: PaintedScreen.layout).
static func decor_spots(world: WorldMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var t := float(LevelFile.TILE)
	var heaped := {}                          # gate squares a run's one heap covers
	for p: Vector2i in world.cells:
		var land: Dictionary = world.lands.get(world.land(p), {})
		if land.get("ground", "") != "painted":
			continue
		var ch: String = world.cells[p]
		var name := ""
		var nudge := Vector2.ZERO
		if heaped.has(p) or RealmBorders.shuts(world, p):
			continue
		if GATE_HEAPS.has(ch) and not world.gates.has(p):
			var heap := _heap(world, p, ch)
			if not heap.is_empty():
				for c in heap.cells:
					heaped[c] = true
				out.append(heap)
				continue
		if world.gates.has(p):
			name = GATE_ROCK
		elif GATE_PROPS.has(ch):
			name = GATE_PROPS[ch]
		elif landmark(ch) != "":
			name = landmark(ch)
		elif ch in "FX" and (p.x + p.y) % 2 == 0 and not world.prop_cover.has(p):
			var kinds: Array = land.get("forest" if ch == "F" else "crags", [])
			if kinds.is_empty() and ch == "X":
				continue                 # no `crags:` line: the painted ground draws the wall as one cliff (its face joins up)
			if kinds.is_empty():
				kinds = FOREST
			name = kinds[RealmTiles.variant(p, kinds.size())]
			nudge = Vector2(RealmTiles.variant(p + Vector2i(7, 3), 13) - 6, RealmTiles.variant(p + Vector2i(2, 9), 9) - 4)
		elif ch == "B" and RealmTiles.variant(p / REED_BED, 4) == 0 and RealmTiles.variant(p + Vector2i(5, 1), 3) == 0 and not world.prop_cover.has(p):
			var reeds: Array = REEDS.get(WorldMap.realm_id(world.land(p)), ["tuft"])
			name = reeds[RealmTiles.variant(p, reeds.size())]
			nudge = Vector2(RealmTiles.variant(p + Vector2i(7, 3), 13) - 6, RealmTiles.variant(p + Vector2i(2, 9), 9) - 4)
		if name == "":
			continue
		var art := name
		if (GATE_PROPS.has(ch) or LANDMARKS.has(ch)) and not world.gates.has(p):
			var k := RealmTiles.variant(p, GATE_VARIANTS)
			if k > 0 and texture("%s_%d" % [name, k + 1]) != null and not WorldMap.prop_meta("%s_%d" % [name, k + 1]).is_empty():
				art = "%s_%d" % [name, k + 1]
		var m := WorldMap.prop_meta(art)
		if texture(art) == null or m.is_empty():
			continue
		out.append({"name": name, "art": art, "at": (Vector2(p) + Vector2(0.5, 0.9)) * t + nudge,    # near the square's bottom
			"anchor": Vector2(m.anchor[0], m.anchor[1]), "cell": p, "cells": [p], "gate": name == GATE_ROCK or GATE_PROPS.has(ch)})
	return out


## One heap for the whole straight run of gate letter `ch` that square p belongs to (two rows count as one
## run), or {} when the run is short or its picture is missing: then every square gets its own.
static func _heap(world: WorldMap, p: Vector2i, ch: String) -> Dictionary:
	var a := p
	var b := p
	for step in [Vector2i.LEFT, Vector2i.UP]:
		while world.at(a + step) == ch and not world.gates.has(a + step):
			a += step
	for step in [Vector2i.RIGHT, Vector2i.DOWN]:
		while world.at(b + step) == ch and not world.gates.has(b + step):
			b += step
	var size := b - a + Vector2i.ONE
	var run := maxi(size.x, size.y)
	if run < 4 or mini(size.x, size.y) > 2:
		return {}
	var name: String = GATE_HEAPS[ch]
	var art := name + ("_wide" if size.x > size.y else "_tall") + ("_5" if run <= 5 else "")
	var m := WorldMap.prop_meta(art)
	if texture(art) == null or m.is_empty():
		return {}
	var cells: Array[Vector2i] = []
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			cells.append(Vector2i(x, y))
	return {"name": name, "art": art, "at": Vector2((a.x + b.x + 1) / 2.0, b.y + 0.95) * float(LevelFile.TILE),
		"anchor": Vector2(m.anchor[0], m.anchor[1]), "cell": p, "cells": cells, "gate": true}


## The painted picture of a landmark letter, or "" when the letter is none or its picture is missing.
static func landmark(ch: String) -> String:
	var name: String = LANDMARKS.get(ch, "")
	return name if name != "" and texture(name) != null and not WorldMap.prop_meta(name).is_empty() else ""


## Each waystone's picture: cold, or glowing once lit.
static func refresh_waystones(world: WorldMap, lit: Callable) -> void:
	var stones: Dictionary = world.get_meta("waystones", {})
	for p in stones:
		if is_instance_valid(stones[p]):
			(stones[p] as Sprite2D).texture = texture(LIT_STONE if lit.call(p) else LANDMARKS["L"])


## Shows each gate's sprite only while the gate is shut.
static func refresh_gates(world: WorldMap, gates: Dictionary) -> void:
	for p in gates:
		(gates[p] as Sprite2D).visible = not (world.gate_open(p) if world.gates.has(p) else world.walkable(p))


## A prop's light of its kind: a LanternLight on `parent` at `pos`, `radius` px.
static func light(parent: Node, prop: String, pos: Vector2, radius: float) -> LanternLight:
	var k: Dictionary = LIGHTS.get(prop, WINDOW)
	var l := LanternLight.new({"radius": radius, "energy": k.energy, "color": k.color})
	l.name = "light"
	l.position = pos
	l.add_to_group(RealmLight.GROUP)
	var f: Flicker = l.get_child(0)
	f.amount = k.amount
	f.speed = k.speed
	if k != WINDOW:                       # a flame or lamp glows itself; a window's glass is painted lit
		l.add_child(halo(k.color, radius * HALO_SHARE))
	parent.add_child(l)
	return l


## A small glow on the flame itself (additive, unshaded), so a lamp's head reads as lit at every gloom
## stage, not just the ground round it. LanternLight fades it with its flicker.
static func halo(color: Color, across: float) -> Sprite2D:
	var h := Sprite2D.new()
	h.name = "halo"
	h.texture = LanternLight.glow()
	h.scale = Vector2.ONE * across / LanternLight.TEX
	h.modulate = color
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	h.material = m
	return h


## Shades every prop sprite (and its front rows) with `mat` (GloomLight.painted_material).
static func shade(sprites: Array[Sprite2D], mat: Material) -> void:
	for s in sprites:
		s.material = mat
		if s.has_meta("front"):
			(s.get_meta("front") as Sprite2D).material = mat


static func texture(name: String) -> Texture2D:
	var path := WorldMap.PROP_DIR + name + ".png"
	return load(path) if ResourceLoader.exists(path) else null
