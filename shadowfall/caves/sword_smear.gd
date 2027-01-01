class_name SwordSmear
extends Node2D
## The blur of the blade in a slash. Two parts, both along the way hand and point really went (the sheet's "blade"):
## a soft fan close behind the steel, brightest on its edge, and a hair-thin line behind the point. Gone 3 frames
## later. A child of the sprite. Keep both: a bright band behind the point alone looks like the head of a scythe.

const LAST := 3.0                                # frames of the cut the line stays behind the point
const FAN := 1.5                                 # and the fan behind the blade
const ROOT := 0.3                                # the fan starts this far up the blade, from nothing
const STEEL := Color("dfe9f2")
const FAN_ALPHA := 0.6
const LINE_ALPHA := 0.32
const STEPS := 8                                 # to a picture

var keys: Array = []                             # [hand, point] of each picture, from the feet
var clock := -1.0                                # pictures into the swing; it runs on after the cut
var side := 1.0
var gain := 1.0                                  # more than 1 on pale ground


## The slash is this far along (HeroSide.swing_clock); -1: none.
func show_at(sheet: String, anim: String, at: float, flip := false) -> void:
	var was := clock
	clock = at if at > 1.0 and at < HeroSide.CUT_LAST + LAST else -1.0
	if clock < 0.0 and was < 0.0:
		return
	keys = ArtSheet.meta(sheet).get("blade", {}).get(anim, [])
	side = -1.0 if flip else 1.0
	queue_redraw()


## Hand and point at a moment between two pictures, on a smooth curve through all of them.
func blade_at(u: float) -> Array:
	var at := []
	for i in range(int(u) - 1, int(u) + 3):
		var k: Array = keys[clampi(i, 0, keys.size() - 1)]
		at.append([Vector2(k[0][0], k[0][1]), Vector2(k[1][0] - k[0][0], k[1][1] - k[0][1])])
	var t := u - int(u)
	var hand: Vector2 = at[1][0].cubic_interpolate(at[2][0], at[0][0], at[3][0], t)
	var turn := cubic_interpolate_angle(at[1][1].angle(), at[2][1].angle(), at[0][1].angle(), at[3][1].angle(), t)
	return [hand, hand + Vector2.from_angle(turn) * lerpf(at[1][1].length(), at[2][1].length(), t)]


func _draw() -> void:
	if clock < 0.0 or keys.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(side, 1.0))
	var head := minf(HeroSide.CUT_LAST, floorf(clock))
	var tail := maxf(1.0, clock - LAST)
	var n := ceili((head - tail) * STEPS)
	var old: Array = []
	for i in n + 1:
		var u := lerpf(tail, head, float(i) / maxi(1, n))
		var b := blade_at(u)
		var fan := clampf(1.0 - (clock - u) / FAN, 0.0, 1.0)
		var now := [b[1], b[0].lerp(b[1], ROOT), Color(STEEL, minf(1.0, FAN_ALPHA * gain) * fan * fan)]
		if not old.is_empty() and now[0].distance_to(old[0]) > 0.1:
			var fresh := clampf(1.0 - (clock - u) / LAST, 0.0, 1.0)
			if fan > 0.0:
				_piece(old[0], now[0], old[1], old[2], now[2])
				_piece(now[0], old[1], now[1], now[2], Color(STEEL, 0.0))
			draw_line(old[0], now[0], Color(STEEL, LINE_ALPHA * gain * fresh * fresh), 0.5 + fresh)
		old = now


## A bit of the fan: clear along the blade's root (a, b: the point's side; c: the root's).
func _piece(a: Vector2, b: Vector2, c: Vector2, at_a: Color, at_b: Color) -> void:
	if absf((b - a).cross(c - a)) > 0.2:
		draw_polygon([a, b, c], [at_a, at_b, Color(STEEL, 0.0)])
