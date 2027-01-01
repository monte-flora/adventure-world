class_name Person
extends Entity
## One person from rules/data/people.json standing in the realm (top-down, art/sheets/people_<look>),
## carrying their 'gear' (Entity's overlays: a spear, a pack, a lantern). A torch, lantern or candle in the
## gear burns as a small LanternLight on its flame, far weaker than the hero's; everyone else gets a faint
## glow so a face still reads at dusk.
## 'move': idle stands and breathes; pace walks a few squares to and fro, waiting at each end. A person
## stops while the hero is close, and turns to face the hero to talk. B1 owns this folder.
## A "!" floats over whoever the main story waits for (Quests.waits_for; overworld.gd shows and hides it).

const TILE := LevelFile.TILE
const BIG := 1.3                            # beside the bigger Hero (user, 2026-12-31): the drawn sheets' size x this
const PACE := 2                             # squares each way from home
const SPEED := 1.2 * TILE                   # px/s, an unhurried walk
const WAIT := 1.5                           # s at each end of a pace
const NEAR := 1.6 * TILE                    # the hero this close: stand still
const LIGHTS := {"torch": LanternLight.TORCH, "lantern": LanternLight.NPC, "candle": LanternLight.CANDLE}

var id := ""
var data: Dictionary = {}
var cell := Vector2i.ZERO                   # home square on the realm map
var facing := Vector2.DOWN
var hero: Node2D
var light: LanternLight
var mark: Mark
var lit := ""                               # the item that burns ("" = none)
var _span := Vector2.ZERO                   # pace: min and max x (px)
var _dir := 1.0
var _wait := 0.0


func setup(person: Dictionary, at: Vector2i, world: WorldMap) -> void:
	data = person
	id = person.get("id", "")
	cell = at
	position = Vector2(at) * TILE + Vector2.ONE * TILE / 2.0
	_span = Vector2(position.x, position.x)
	if person.get("move", "idle") == "pace":
		for side in [-1, 1]:
			for k in range(1, PACE + 1):
				var q := at + Vector2i(side * k, 0)
				if not world.walkable(q) or world.at(q) in "MSPL":
					break
				if side < 0:
					_span.x = position.x - k * TILE
				else:
					_span.y = position.x + k * TILE
	_wait = fmod(float(at.x * 7 + at.y * 3) / 10.0, WAIT)     # so pacers don't move in step
	var sheet := "people_" + str(person.get("look", "peasant"))
	if ArtSheet.meta(sheet).is_empty():
		sheet = "people_peasant"
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = ArtSheet.frames(sheet)
	sprite.offset = ArtSheet.offset(sheet)
	art_scale = float(ArtSheet.meta(sheet).get("scale", 1.0))      # the painted sheets are made at BIG already
	sprite.scale = Vector2.ONE * BIG / art_scale
	sprite.position = Vector2(0, 12)        # feet on the bottom of the square, like the hero
	add_child(sprite)
	sprite.play("idle_down")
	for item in person.get("gear", []):
		equip(str(item))
		if LIGHTS.has(item) and (lit == "" or LIGHTS[item].energy > LIGHTS[lit].energy):
			lit = str(item)
	light = LanternLight.new(LIGHTS.get(lit, LanternLight.UNLIT))
	light.name = "LanternLight"
	add_child(light)
	_place_light()
	mark = Mark.new()
	mark.position.y = sprite.position.y - float(ArtSheet.meta(sheet)["origin"][1]) * sprite.scale.y - 4.0
	mark.visible = false
	add_child(mark)


## The "!": a tapered stroke and a dot in ember gold, unlit so it reads at every gloom, rising and falling a little.
class Mark extends Node2D:
	const HIGH := 15.0
	var _t := 0.0

	func _init() -> void:
		name = "Mark"
		z_index = 6                             # over roofs and trees, and over two who talk
		var unlit := CanvasItemMaterial.new()
		unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = unlit

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var y := roundf(sin(_t * 3.0) * 1.5)
		for ink in [[2.0, Color("120a08")], [0.0, Color("f2b84a")]]:
			var g: float = ink[0]
			draw_colored_polygon(PackedVector2Array([Vector2(-3 - g, y - HIGH - g), Vector2(3 + g, y - HIGH - g),
				Vector2(1.5 + g, y - 5 + g), Vector2(-1.5 - g, y - 5 + g)]), ink[1])
			draw_rect(Rect2(-2 - g, y - 3 - g, 4 + g * 2, 4 + g * 2), ink[1])


## The light sits on the flame and moves with the facing; it goes out if the item is put away.
func _place_light() -> void:
	if lit == "":
		light.position = Vector2(0, 12 - 18 * BIG)
		return
	light.enabled = has_gear(lit)
	var at := gear_light_at(lit)
	if at != Vector2.INF:
		light.position = at


func paces() -> bool:
	return _span.x < _span.y


## Turns to look at `at` (the hero) and stands still.
func face(at: Vector2) -> void:
	var d := at - position
	if d != Vector2.ZERO:
		facing = Vector2(signf(d.x), 0) if absf(d.x) > absf(d.y) else Vector2(0, signf(d.y))
	_animate(false)


func _physics_process(dt: float) -> void:
	if not paces() or (hero != null and hero.position.distance_to(position) < NEAR):
		_animate(false)
		return
	if _wait > 0.0:
		_wait -= dt
		_animate(false)
		return
	var goal := _span.y if _dir > 0 else _span.x
	position.x = move_toward(position.x, goal, SPEED * dt)
	facing = Vector2(_dir, 0)
	if is_equal_approx(position.x, goal):
		_dir = -_dir
		_wait = WAIT
	_animate(true)


func _animate(walking: bool) -> void:
	var dir := "_side" if absf(facing.x) > absf(facing.y) else ("_up" if facing.y < 0 else "_down")
	var anim := ("walk" if walking else "idle") + dir
	if sprite.animation != anim:
		sprite.play(anim)
	sprite.flip_h = facing.x < 0 and dir == "_side"
	_place_light()
