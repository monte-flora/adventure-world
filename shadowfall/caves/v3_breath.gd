class_name V3Breath
extends CanvasLayer
## His breath under water in a `format: 3` cave: five pale blue dots over his head. Each fades slowly as it is used, and
## they come back at the top. None left: a heart, and back to the bank. Floating at the top costs nothing.
## Tidebinder (swim): he needs no breath.

const DOTS := 5
const DOT_FRAMES := 120                          # one dot lasts 2 seconds
const BACK_FRAMES := 9                           # and is back this fast
const BLUE := Color("a8dcf5")
const INK := Color("0b1a24")

var cave                                         # CaveV3
var air := float(DOTS)
var shown := 0.0                                 # how much of the row is seen: it goes once he is full again
var row := Node2D.new()
var _t := 0


func _init(c) -> void:
	cave = c
	layer = GloomLight.HUD_LAYER
	row.draw.connect(_draw_row)
	row.visible = false
	add_child(row)


## Once a physics frame, from the cave. True when he has run out.
func step() -> bool:
	var h: HeroSide = cave.hero
	var under: bool = cave.under(h)
	_t += 1
	if under and not Game.has_ability("swim"):
		air = maxf(0.0, air - 1.0 / DOT_FRAMES)
		if _t % 36 == 0:
			Juice.burst(cave, h.position + Vector2(h.facing * 14.0, -10.0), Color(BLUE, 0.7), 2, 14.0, 0.9, 2.0, -90.0)
	else:
		air = minf(DOTS, air + 1.0 / BACK_FRAMES)
	shown = 1.0 if air < DOTS else maxf(0.0, shown - 1.0 / 20.0)
	row.visible = shown > 0.0
	if row.visible:
		row.position = h.get_global_transform_with_canvas().origin + Vector2(0, -58.0 if under else -80.0)
		row.queue_redraw()
	if air > 0.0:
		return false
	air = DOTS
	return true


## How much is left of dot `i`, 0..1: the last goes first.
func left(i: int) -> float:
	return clampf(air - i, 0.0, 1.0)


func _draw_row() -> void:
	for i in DOTS:
		var at := Vector2((i - (DOTS - 1) / 2.0) * 13.0, 0)
		var k := left(i)
		row.draw_circle(at, 5.0, Color(INK, 0.55 * shown))
		if k > 0.0:
			row.draw_circle(at, 2.0 + 2.0 * k, Color(BLUE, (0.15 + 0.85 * k) * shown))
			row.draw_circle(at + Vector2(-1.2, -1.2), 1.1, Color(1, 1, 1, 0.8 * k * shown))
