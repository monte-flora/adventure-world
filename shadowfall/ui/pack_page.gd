class_name PackPage
extends Control
## The pack: the first page of the pause screen (OPTIONS). Left, the Lanternbearer: hearts, Light Stones, lantern.
## Right, his gold and what he carries, a picture each; the stick picks one, X uses it, SQUARE puts it on R2.

const SIZE := Vector2(752, 372)
const SLOT := 80.0
const GAP := 10.0
const COLUMNS := 4
const RIGHT := 236.0               # where the right half starts
const GRID_Y := 66.0
const PORTRAIT := "res://art/ui/hero_portrait.png"

var ids: Array = Pack.THINGS.keys()
var at := 0
var said := ""                     # what the last press did
var _slots: Array[Panel] = []
var _name: Label
var _about: Label
var _keys: Label


func _init(start := 2) -> void:
	at = start
	custom_minimum_size = SIZE


func _ready() -> void:
	refresh()


func move(action: String) -> void:
	var step: int = {"move_left": -1, "move_right": 1, "move_up": -COLUMNS, "move_down": COLUMNS}[action]
	if at + step >= 0 and at + step < ids.size():
		at += step
	elif action == "move_down" and at < COLUMNS:       # the lower row is short: its last one
		at = ids.size() - 1
	said = ""
	refresh()


func use() -> void:
	var id: String = ids[at]
	if id in Pack.USABLE:
		said = Pack.use_problem(id)
		if Pack.use(id):
			said = "Two hearts mended." if id == "tonic" else "The blade shines with oil."
			Audio.play_sfx("checkpoint")
		refresh()


func put_on_quick() -> void:
	Pack.set_quick(ids[at])
	refresh()


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_slots.clear()
	_him()
	var purse := Pack.picture("gold", 48)
	purse.position = Vector2(RIGHT, 2)
	add_child(purse)
	_text("%d" % Game.gold, Vector2(RIGHT + 60, 10), UiStyle.LIGHT0, UiStyle.BODY * 2)
	_text("GOLD", Vector2(RIGHT + 60, 44), UiStyle.INK5, 0, "small")
	for i in ids.size():
		_slot(i)
	var id: String = ids[at]
	var y := GRID_Y + 2 * SLOT + GAP + 14
	_name = _text(Pack.thing_name(id), Vector2(RIGHT, y), UiStyle.LIGHT0)
	_about = _text(said if said != "" else Pack.about(id), Vector2(RIGHT, y + 20), UiStyle.LIGHT1 if said != "" else UiStyle.INK6)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD
	_about.size = Vector2(SIZE.x - RIGHT, 50)
	if id in Pack.USABLE:
		_keys = _text(Controls.words("{jump} use     {attack} put on {use}"), Vector2(RIGHT, SIZE.y - 22), UiStyle.INK5)


## The left half: his picture, and how he is.
func _him() -> void:
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _box(UiStyle.INK0, UiStyle.INK3))
	card.size = Vector2(RIGHT - 28, SIZE.y)
	add_child(card)
	var p := TextureRect.new()
	p.texture = load(PORTRAIT)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.position = Vector2(roundf((card.size.x - p.texture.get_width()) / 2.0), 10)
	add_child(p)
	var y := 10.0 + p.texture.get_height() + 12.0
	_pips(UiStyle.HEART, Game.hearts, Game.max_hearts, UiStyle.EMBER2, Vector2(14, y))
	_text("HEARTS", Vector2(14, y + 24), UiStyle.INK5, 0, "small")
	if not Game.flags.has("ending:mercy"):
		_pips(UiStyle.STONE, Game.stones.size(), Game.STONES.size(), UiStyle.LIGHT0, Vector2(14, y + 44))
		_text("LIGHT STONES", Vector2(14, y + 68), UiStyle.INK5, 0, "small")
	if Pack.oil_left() > 0.0:
		_text("Blade oiled: %d s" % ceili(Pack.oil_left()), Vector2(14, y + 88), UiStyle.EMBER3)


func _pips(sign: String, have: int, most: int, color: Color, pos: Vector2) -> void:
	var full := _text(sign.repeat(have), pos, color, UiStyle.SMALL * 2, "small")
	var wide := full.get_minimum_size().x if have > 0 else 0.0
	_text(sign.repeat(maxi(0, most - have)), pos + Vector2(wide, 0), UiStyle.INK3, UiStyle.SMALL * 2, "small")


func _slot(i: int) -> void:
	var id: String = ids[i]
	var n := Pack.amount(id)
	var s := Panel.new()
	var on := i == at
	s.add_theme_stylebox_override("panel", _box(UiStyle.INK2 if on else UiStyle.INK0, UiStyle.LIGHT0 if on else UiStyle.INK3, 2 if on else 1))
	s.size = Vector2(SLOT, SLOT)
	s.position = Vector2(RIGHT + (i % COLUMNS) * (SLOT + GAP), GRID_Y + (i / COLUMNS) * (SLOT + GAP))
	add_child(s)
	_slots.append(s)
	var pic := Pack.picture(id, 48)
	pic.position = Vector2(16, 10)
	pic.modulate = Color(1, 1, 1, 1) if n != 0 else Color(0.35, 0.33, 0.42, 0.8)      # none: only its shadow
	s.add_child(pic)
	if n >= 0:
		var count := UiStyle.label({"lantern": "%d/%d" % [n, int(Vitals.lumen_max())], "shard": "%d/%d" % [n, Vitals.SHARDS_PER_HEART]}.get(id, "%d" % n), "body", UiStyle.INK7 if n > 0 else UiStyle.INK4)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.position = Vector2(0, SLOT - 20)
		count.size = Vector2(SLOT - 6, 16)
		s.add_child(count)
	if id in Pack.USABLE and id == Pack.quick():
		var key := UiStyle.label(Controls.key("use"), "body", UiStyle.LIGHT0)
		key.position = Vector2(5, SLOT - 20)
		s.add_child(key)


func _text(words: String, pos: Vector2, color: Color, size := 0, which := "body") -> Label:
	var l := UiStyle.label(words, which, color, size)
	l.position = pos
	add_child(l)
	return l


static func _box(fill: Color, edge: Color, wide := 1) -> StyleBoxFlat:
	var s := UiStyle.frame(0)
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(wide)
	return s
