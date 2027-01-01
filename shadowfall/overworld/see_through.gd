class_name SeeThrough
## A tall prop fades while the hero is behind it, so he is never lost behind an arch, a waystone or a tree.
##   var see := SeeThrough.new(sprites); see.step(hero.position, dt)      every physics frame

const ALPHA := 0.45
const SPEED := 5.0                        # of full opacity a second
const TALL := 40                          # px: a lower picture can't hide him
## Points of his picture, from the middle of his box (head to knees). Hidden: at least HIDDEN of them are under the prop.
const BODY := [Vector2(-5, -30), Vector2(5, -30), Vector2(-6, -20), Vector2(6, -20), Vector2(-6, -10), Vector2(6, -10),
	Vector2(-5, 0), Vector2(5, 0)]
const HIDDEN := 3

const NEAR := Vector2(900, 640)           # px from the middle of the screen: farther pieces of a land border aren't drawn

var tall: Array[Sprite2D] = []
var borders: Array[Sprite2D] = []         # hundreds stand along the lands' borders, few of them on the screen
var _seen_from := Vector2.INF
static var _solid := {}                   # texture -> BitMap of its painted pixels


func _init(sprites: Array) -> void:
	for s: Sprite2D in sprites:
		if s.has_meta("border") and s.get_meta("border") != "shut":      # (a gate's own pieces show while it is shut)
			borders.append(s)
		if s.texture and s.texture.get_height() >= TALL and not s.get_meta("still", false):      # still: a low edge that only hides his shins
			tall.append(s)


## `on`: the square whose own picture he stands in front of (a door, a waystone), or none: that one doesn't fade.
func step(hero: Vector2, dt: float, on := Vector2i(-1, -1)) -> void:
	_only_near(hero)
	for s in tall:
		var want := ALPHA if hides(s, hero) and square(s) != on else 1.0
		if s.self_modulate.a != want:
			s.self_modulate.a = move_toward(s.self_modulate.a, want, SPEED * dt)
			if s.has_meta("front"):
				(s.get_meta("front") as Sprite2D).self_modulate.a = s.self_modulate.a


func _only_near(hero: Vector2) -> void:
	if borders.is_empty() or not borders[0].is_inside_tree():
		return
	var cam := borders[0].get_viewport().get_camera_2d()
	var middle := cam.get_screen_center_position() if cam else hero
	if middle.distance_squared_to(_seen_from) < 1024.0:
		return
	_seen_from = middle
	for s in borders:
		var d := (s.position - middle).abs()
		s.visible = d.x < NEAR.x and d.y < NEAR.y


## The square a prop stands on (its anchor's).
static func square(s: Sprite2D) -> Vector2i:
	return Vector2i(((s.position - Vector2(0, 1)) / LevelFile.TILE).floor())


## Is the hero (the middle of his box, realm px) behind this prop's painted pixels?
static func hides(s: Sprite2D, hero: Vector2) -> bool:
	if hero.y >= s.position.y or not s.visible:
		return false                          # he stands in front
	var at := hero - s.position - s.offset
	var size := s.texture.get_size() / Vector2(s.hframes, 1)      # of one frame: a fire burns in several
	if at.x < -6 or at.x > size.x + 6 or at.y < 0 or at.y > size.y + 30:
		return false
	var under := 0
	var bits := _bits(s.texture)
	for b: Vector2 in BODY:
		var q := Vector2i(at + b)
		if Rect2i(Vector2i.ZERO, Vector2i(size)).has_point(q) and bits.get_bitv(q):
			under += 1
	return under >= HIDDEN


static func _bits(t: Texture2D) -> BitMap:
	if not _solid.has(t):
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		var b := BitMap.new()
		b.create_from_image_alpha(img, 0.5)
		_solid[t] = b
	return _solid[t]
