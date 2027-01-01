class_name GloomLight
extends CanvasLayer
## The dark of the world (B3). One per screen (overworld, cave, boss):
##   var light := GloomLight.new()
##   light.dark = level.setting("dark") == "yes"     # a dark cave: only light pools show the way
##   add_child(light)
##   map.material = light.world_material             # world tiles darken with the gloom stage
##   painting.material = light.painted_material      # painted (Gemini) art: a smooth grade, no banding
##   light.follow(hero)                              # the hero's lantern, 130 px
##   light.add_crystal(parent, pos)                  # a crystal's small pool
## What it does:
## - Gloom stage (Game.gloom_stage(): 0..3) drives a palette swap on whatever uses world_material.
##   Characters don't use it, so they always read.
## - Darkness (ink0) over the world, cut by every LightPool as a soft warm glow (clear to SOFT_FROM
##   of the radius, then a smoothstep out to the edge). On in `dark: yes` places, and (lighter)
##   everywhere at gloom stage 3.
## - A Light Stone taken: a burst of light from the lantern and a gold flash.
## The HUD is never darkened: this draws on canvas layer LAYER, and the HUD sits on a layer above it
## (HUD_LAYER or higher). Nothing here tints the main canvas: in the realm, RealmLight's CanvasModulate
## does the dusk, so the overworld sets `tinted = true` and the stage-3 dark overlay stays off there.

const LAYER := 50
const HUD_LAYER := 100
const DARK_PLACE := 0.55             # ink0 alpha in a dark cave (was 0.75; playtest 2026-12-18: too dark for 7-8)
const DARK_STAGE_3 := 0.5            # ink0 alpha at gloom stage 3 outside dark places
const MAX_POOLS := 16
const SOFT_FROM := 0.3               # a pool is clear to this share of its radius, then fades out to its edge
const WARM := Color("ffc56a")        # the lantern's gold, laid faintly over the lit part
const WARM_ALPHA := 0.16             # its alpha at a pool's centre
const BURST_SECONDS := 1.2
const FLASH_SECONDS := 0.6
const FLASH_ALPHA := 0.6
const INK := Color("0b0a12")
const FLASH := Color("fff2a8")       # light1

var dark := false                    # a `dark: yes` cave (or any pitch-dark place)
var dim := 0.0                       # a cave that is always a little dark (format 3): ink0 alpha
var stage := 0                       # the gloom stage now showing
var tinted := false                  # a RealmLight tints this screen: no stage-3 overlay
var world_material := ShaderMaterial.new()
var painted_material := ShaderMaterial.new()   # painted art (realm props, cave paintings): a smooth grade
var _tracked: Array[ShaderMaterial] = []      # other shaders with a `stage` uniform (track())
var overlay := ColorRect.new()
var flash := ColorRect.new()
var lantern: LightPool
var _dark_material := ShaderMaterial.new()
var gold := true                     # a Light Stone's burst and flash are this light's to show (natural caves: V3Prize shows it, cold)
var _burst_t := -1.0                 # seconds since the last Light Stone, or < 0


func _init() -> void:
	layer = LAYER
	name = "GloomLight"
	world_material.shader = preload("res://light/palette_swap.gdshader")
	world_material.set_shader_parameter("lut", GloomLut.texture())
	painted_material.shader = preload("res://light/painted_gloom.gdshader")
	_dark_material.shader = preload("res://light/darkness.gdshader")
	_dark_material.set_shader_parameter("ink", INK)
	_dark_material.set_shader_parameter("warm", WARM)
	_dark_material.set_shader_parameter("warm_alpha", WARM_ALPHA)
	_dark_material.set_shader_parameter("soft_from", SOFT_FROM)
	for r: ColorRect in [overlay, flash]:
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(r)
	overlay.name = "Darkness"
	overlay.material = _dark_material
	flash.name = "Flash"
	flash.color = Color(FLASH, 0.0)


func _ready() -> void:
	Game.stone_taken.connect(_on_stone)
	refresh()


func _process(dt: float) -> void:
	if _burst_t >= 0.0:
		_burst_t += dt
		if _burst_t > BURST_SECONDS:
			_burst_t = -1.0
	refresh()


## The hero's lantern: a LightPool that walks with `who`.
func follow(who: Node2D, radius := LightPool.LANTERN) -> LightPool:
	if lantern:
		lantern.queue_free()
	lantern = LightPool.new(radius)
	lantern.name = "Lantern"
	who.add_child(lantern)
	return lantern


func add_crystal(parent: Node, pos: Vector2, radius := LightPool.CRYSTAL) -> LightPool:
	var p := LightPool.new(radius)
	p.position = pos
	parent.add_child(p)
	return p


## Keeps a material's `stage` uniform on the gloom stage (a shader that grades itself, like the
## painted ground's: it #includes light/painted_gloom.gdshaderinc).
func track(mat: ShaderMaterial) -> void:
	if mat and not mat in _tracked:
		_tracked.append(mat)
		mat.set_shader_parameter("stage", stage)


## A level file's `dark: yes` header (docs/teen/levels/README.md).
static func is_dark(level: LevelFile) -> bool:
	return level.setting("dark").to_lower() in ["yes", "true", "1"]


## How dark the world is now (ink0 alpha before the light pools).
func darkness() -> float:
	if dark:
		return DARK_PLACE
	return maxf(dim, DARK_STAGE_3 if stage >= 3 and not tinted else 0.0)


## The share of the dark (0 lit .. 1 dark) left at a screen point: each pool is clear to SOFT_FROM
## of its radius and fades smoothly to its edge; pools multiply, so overlaps blend with no seam.
static func dark_share(p: Vector2, pools: Array) -> float:
	var k := 1.0
	for pool in pools:                        # [screen position, radius]
		k *= smoothstep(SOFT_FROM, 1.0, p.distance_to(pool[0]) / maxf(pool[1], 0.001))
	return k


## The dark left at a screen point once the pools cut it (what the shader draws).
static func darkness_at(p: Vector2, base: float, pools: Array) -> float:
	return base * dark_share(p, pools)


## The warm glow's alpha at a screen point: WARM_ALPHA where it's fully lit, none in the dark.
static func warm_at(p: Vector2, pools: Array) -> float:
	return WARM_ALPHA * (1.0 - dark_share(p, pools.filter(func(q): return q.size() < 3 or not q[2])))


## The light pools on screen now: [[screen position, screen radius], ...], the burst first.
func screen_pools() -> Array:
	var size := _view_size()
	var out := []
	if _burst_t >= 0.0:
		var centre := size / 2.0
		if lantern and lantern.is_inside_tree():
			centre = lantern.get_global_transform_with_canvas().origin
		out.append([centre, size.length() * 2.5 * clampf(_burst_t / (BURST_SECONDS * 0.5), 0.0, 1.0)])
	if lantern:
		lantern.gain = Story.lantern_gain()
	var view := Rect2(Vector2.ZERO, size)
	for n in get_tree().get_nodes_in_group(LightPool.GROUP):
		var p := n as LightPool
		if p == null or not p.is_visible_in_tree():
			continue
		var xf := p.get_global_transform_with_canvas()
		var r := p.radius * p.gain * xf.get_scale().x
		if view.grow(r).has_point(xf.origin):
			out.append([xf.origin, r, p.cold])
	return out.slice(0, MAX_POOLS)


func refresh() -> void:
	stage = Game.gloom_stage()
	world_material.set_shader_parameter("stage", stage)
	painted_material.set_shader_parameter("stage", stage)
	for m in _tracked:
		m.set_shader_parameter("stage", stage)
	var base := darkness()
	overlay.visible = base > 0.0
	if overlay.visible:
		var pools := screen_pools()
		var pos := PackedVector2Array()
		var radii := PackedFloat32Array()
		var colds := PackedFloat32Array()
		for p in pools:
			pos.append(p[0])
			radii.append(p[1])
			colds.append(float(p.size() > 2 and p[2]))
		pos.resize(MAX_POOLS)
		radii.resize(MAX_POOLS)
		colds.resize(MAX_POOLS)
		_dark_material.set_shader_parameter("darkness", base)
		_dark_material.set_shader_parameter("rect_size", _view_size())
		_dark_material.set_shader_parameter("count", pools.size())
		_dark_material.set_shader_parameter("pools", pos)
		_dark_material.set_shader_parameter("radii", radii)
		_dark_material.set_shader_parameter("colds", colds)
	var f := 0.0
	if _burst_t >= 0.0:
		f = FLASH_ALPHA * clampf(1.0 - _burst_t / FLASH_SECONDS, 0.0, 1.0)
	flash.color.a = f
	flash.visible = f > 0.0


## True while a Light Stone's burst of light is playing.
func bursting() -> bool:
	return _burst_t >= 0.0


func _on_stone(_stone: String) -> void:
	if not gold:
		return
	_burst_t = 0.0
	refresh()


func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(960, 540)
