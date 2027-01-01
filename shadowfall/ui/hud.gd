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
var sky := Control.new()      # the mote is drawn on it
var counts_stones := true      # not in a cave that holds no Light Stone: its gold would be taken for one of the seven
var breathing := false         # the Light Stone is on the screen: the counter breathes with it
var mote := -1                 # frames since a mote of light left the prize; its count waits for it
var _from := Vector2.ZERO
var _to: Label
var _pulse := -1
var _counts := [0, 0]          # Stones and gold as shown
var _shown := []
const MOTE_FLIES := 32
const PULSE := 20
const LIT := 120


## The prize is taken: a mote of its light goes up to its count, which changes when it gets there.
func fly(from: Vector2, to_stones: bool) -> void:
	mote = 0
	_from = from
	_to = stones if to_stones and stones.visible else gold


func _physics_process(_dt: float) -> void:
	if mote >= 0:
		mote += 1
		if mote > MOTE_FLIES:
			mote = -1
			_pulse = 0
			refresh()
		sky.queue_redraw()
	if _pulse >= 0:
		_pulse += 1
		var w := _to.get_minimum_size().x
		_to.pivot_offset = Vector2(_to.size.x - w / 2.0 if _to == gold else w / 2.0, _to.size.y / 2.0)
		_to.scale = Vector2.ONE * (1.0 + 0.25 * sin(clampf(float(_pulse) / PULSE, 0.0, 1.0) * PI))
		_to.modulate = Color.WHITE * (1.0 + 0.5 * (1.0 - smoothstep(LIT - 30.0, LIT, _pulse)))
		_to.modulate.a = 1.0
		if _pulse >= LIT:
			_pulse = -1
	elif breathing:
		stones.modulate.a = 0.8 + 0.2 * sin(Engine.get_physics_frames() * TAU / V3Prize.BREATH)
	else:
		stones.modulate.a = 1.0


func _draw_mote() -> void:
	if mote < 0:
		return
	var k := smoothstep(0.0, 1.0, float(mote) / MOTE_FLIES)
	var to := _to.position + Vector2(_to.size.x - 20.0 if _to == gold else 10.0, SIZE / 2.0)
	for i in 5:
		var u := maxf(0.0, k - i * 0.03)
		sky.draw_circle(_from.lerp(to, u) + Vector2(0, -60.0 * sin(u * PI)), 3.0 - i * 0.5, Color(V3Prize.COLD, 0.9 - i * 0.17))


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
	sky.draw.connect(_draw_mote)
	add_child(sky)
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
	if mote < 0:
		_counts = [Game.stones.size(), Game.gold]
	stones.visible = counts_stones and not Game.flags.has("ending:mercy")      # the light is out of them
	stones.text = "%s %d/%d" % [UiStyle.STONE, _counts[0], Game.STONES.size()]
	gold.text = "%s %d" % [UiStyle.COIN, _counts[1]]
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
