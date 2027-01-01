extends CanvasLayer
## The HUD, inside the play view (docs/teen/art/README.md): top-left hearts and the Light Stone
## count, top-right gold. It sits above the light layer, so it is never darkened.
## A screen adds it with  add_child(preload("res://ui/hud.tscn").instantiate()).

const LAYER := GloomLight.HUD_LAYER   # above the dark (light/ draws on 50)
const MARGIN := 8
const SIZE := UiStyle.SMALL * 2   # small font at 2×: hearts read clearly

var hearts: Label      # full hearts (ember)
var lost: Label        # emptied hearts (ink3), right after the full ones
var stones: Label
var gold: Label
var item: Control      # under the stones: the tonic or oil R2 uses, and how many; nothing when he has neither
var oil: Control       # and how long the blade stays oiled
var counts_stones := true      # not in a cave that holds no Light Stone: its gold would be taken for one of the seven
var _shown := []


func _ready() -> void:
	layer = LAYER
	hearts = _add(UiStyle.EMBER2, Vector2(MARGIN, MARGIN))
	lost = _add(UiStyle.INK3, Vector2(MARGIN, MARGIN))
	stones = _add(UiStyle.LIGHT0, Vector2(MARGIN, MARGIN + SIZE + 4))
	gold = _add(UiStyle.LIGHT0, Vector2.ZERO)
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold.position = Vector2(UiStyle.VIEW.x - MARGIN - 200, MARGIN)
	gold.size.x = 200
	item = Control.new()
	item.position = Vector2(MARGIN, MARGIN + (SIZE + 4) * 2)
	add_child(item)
	oil = Control.new()
	add_child(oil)
	Controls.touched.connect(refresh)
	refresh()


## R2: drink or oil, in the middle of anything.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("use") and Pack.quick() != "":
		if Pack.use(Pack.quick()):
			Audio.play_sfx("checkpoint")
		get_viewport().set_input_as_handled()


func _add(color: Color, pos: Vector2) -> Label:
	var l := UiStyle.label("", "small", color, SIZE)
	l.position = pos
	add_child(l)
	return l


func _process(_delta: float) -> void:
	if _shown != _state():
		refresh()


func _state() -> Array:
	return [Game.hearts, Game.max_hearts, Game.stones.size(), Game.gold, Game.flags.has("ending:mercy"), Pack.quick(), Vitals.count(Pack.quick()), ceili(Pack.oil_left())]


func refresh() -> void:
	_shown = _state()
	hearts.text = UiStyle.HEART.repeat(maxi(Game.hearts, 0))
	lost.text = UiStyle.HEART.repeat(maxi(Game.max_hearts - Game.hearts, 0))
	hearts.size = Vector2.ZERO
	lost.position.x = MARGIN + (hearts.get_minimum_size().x if Game.hearts > 0 else 0.0)
	stones.visible = counts_stones and not Game.flags.has("ending:mercy")      # the light is out of them
	stones.text = "%s %d/%d" % [UiStyle.STONE, Game.stones.size(), Game.STONES.size()]
	gold.text = "%s %d" % [UiStyle.COIN, Game.gold]
	for c in item.get_children() + oil.get_children():
		c.queue_free()
	var id := Pack.quick()
	if id != "":
		item.add_child(Pack.picture(id, 24))
		var n := UiStyle.label("%d  %s" % [Vitals.count(id), Controls.key("use")], "body", UiStyle.INK7)
		n.position = Vector2(28, 5)
		item.add_child(n)
	item.position.y = stones.position.y + (SIZE + 4 if counts_stones else 0)
	oil.position = item.position + Vector2(0, 30 if id != "" else 0)
	if Pack.oil_left() > 0.0:
		oil.add_child(Pack.picture("oil", 16))
		for bar in [[1.0, UiStyle.INK3], [Pack.oil_left() / Pack.OIL_SECONDS, UiStyle.EMBER3]]:
			var r := ColorRect.new()
			r.color = bar[1]
			r.position = Vector2(22, 6)
			r.size = Vector2(roundf(48.0 * bar[0]), 4)
			oil.add_child(r)
