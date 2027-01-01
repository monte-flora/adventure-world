class_name GameScreen
## The game's window: "window" (1920x1080), "large" (fills the free part of the display) or "full" (UiSettings.screen).
## boot.gd starts it, so tests and the shot/film tools (their own scenes, or `--shot`) keep the project's 1920x1080 window.
## `-- --screen=window|large|full` picks one for this run only. The web build never changes its page.
##
## The view stays 960x540. When it doesn't fit the window a whole number of times (3456x1944 is 3.6x), the game is drawn
## at the next whole scale (4x) and that picture is shrunk to the window with a smooth filter: every pixel of the art
## comes out the same size, and nothing shimmers as the camera moves.

const MODES := ["window", "large", "full"]
const NAMES := {"window": "Window", "large": "Large window", "full": "Full screen"}
const VIEW := Vector2(960, 540)
const WINDOW := Vector2i(1920, 1080)
const SETTLE := 2000                         # ms
const FULL_KEY := KEY_F11                    # and ALT+ENTER (macOS keeps F11 for itself unless told not to)

static var windowed := "large"               # where leaving full screen goes back to
static var _turn := 0                        # the latest apply(): an older one still waiting gives up
static var _asked := -9999                   # ms: when full screen was last asked for or left; it is settled SETTLE later
static var _shown := RID()                   # what the display shows in the game's place: its picture, shrunk to the window
static var _canvas := RID()
static var _picture := RID()


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


static func can_change() -> bool:
	return not (OS.has_feature("web") or OS.has_feature("movie") or DisplayServer.get_name() == "headless")


## The real game's start (boot.gd).
static func start(opts: Dictionary) -> void:
	if not can_change() or opts.has("shot"):
		return
	UiSettings.load_screen()
	_root().size_changed.connect(_fit)
	_root().tree_exiting.connect(_drop)
	apply(str(opts.get("screen", UiSettings.screen)))


static func is_full() -> bool:
	return _root().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


## Going in or out of full screen takes the system a moment, and it ignores a request made meanwhile: so ask until it is so.
static func apply(mode: String) -> void:
	if not can_change():
		return
	if mode != "full":
		windowed = mode
	_turn += 1
	var turn := _turn
	var root := _root()
	for i in 30:
		if is_full() != (mode == "full"):
			if i % 5 == 0:
				_asked = Time.get_ticks_msec()
				root.mode = Window.MODE_FULLSCREEN if mode == "full" else Window.MODE_WINDOWED
		elif mode != "full":
			var free := DisplayServer.screen_get_usable_rect(root.current_screen)
			var frame := root.get_size_with_decorations() - root.size
			var size := window_size(mode, free.size - frame)
			if root.mode != Window.MODE_WINDOWED or root.size != size:
				root.mode = Window.MODE_WINDOWED                    # it may be maximized
				root.size = size
				root.position = free.position + (free.size - size - frame) / 2 + Vector2i(frame.x / 2, frame.y)
			elif Time.get_ticks_msec() - _asked > SETTLE:
				break
		elif Time.get_ticks_msec() - _asked > SETTLE:
			break
		await root.get_tree().create_timer(0.2, true, false, true).timeout
		if turn != _turn:
			return
	_fit()


## The 16:9 size of a window with this much room.
static func window_size(mode: String, room: Vector2i) -> Vector2i:
	var most := minf(room.x / VIEW.x, room.y / VIEW.y)
	if mode == "window":
		most = minf(most, WINDOW.x / VIEW.x)
	return Vector2i((VIEW * most / 2.0).floor()) * 2          # even: a Retina point is 2 pixels


static func is_full_key(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and not event.echo \
			and (event.physical_keycode == FULL_KEY or (event.alt_pressed and event.physical_keycode == KEY_ENTER))


static func toggle_full() -> void:
	UiSettings.set_screen(windowed if is_full() else "full")


## The whole scale to draw the game at for this window: it fits exactly, or is shrunk to fit.
static func draw_scale(window: Vector2) -> int:
	var k := minf(window.x / VIEW.x, window.y / VIEW.y)
	return maxi(1, ceili(k - 0.001))


static func _drop() -> void:
	if _shown.is_valid():
		for rid in [_shown, _picture, _canvas]:
			RenderingServer.free_rid(rid)
		_shown = RID()


static func _fit() -> void:
	var root := _root()
	var window := Vector2(root.size)
	var k := draw_scale(window)
	# for the mouse: where on the window the view is
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	root.oversampling_override = k                   # the fonts too
	var game := root.get_viewport_rid()
	var id := root.get_window_id()
	if not _shown.is_valid():
		_shown = RenderingServer.viewport_create()
		_canvas = RenderingServer.canvas_create()
		_picture = RenderingServer.canvas_item_create()
		RenderingServer.viewport_set_active(_shown, true)
		RenderingServer.viewport_set_disable_3d(_shown, true)
		RenderingServer.viewport_set_update_mode(_shown, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		RenderingServer.viewport_attach_canvas(_shown, _canvas)
		RenderingServer.canvas_item_set_parent(_picture, _canvas)
		RenderingServer.canvas_item_set_default_texture_filter(_picture, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
	var big := VIEW * k
	RenderingServer.viewport_attach_to_screen(game, Rect2(), DisplayServer.INVALID_WINDOW_ID)
	RenderingServer.viewport_set_update_mode(game, RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	RenderingServer.viewport_set_size(game, int(big.x), int(big.y))
	RenderingServer.viewport_set_global_canvas_transform(game, Transform2D().scaled(Vector2(k, k)))
	RenderingServer.viewport_set_parent_viewport(game, _shown)        # drawn first
	RenderingServer.viewport_set_size(_shown, int(window.x), int(window.y))
	RenderingServer.viewport_attach_to_screen(_shown, Rect2(Vector2.ZERO, window), id)
	var fit := (VIEW * minf(window.x / VIEW.x, window.y / VIEW.y)).floor()
	RenderingServer.canvas_item_clear(_picture)
	RenderingServer.canvas_item_add_rect(_picture, Rect2(Vector2.ZERO, window), Color.BLACK)
	RenderingServer.canvas_item_add_texture_rect(_picture, Rect2(((window - fit) / 2.0).floor(), fit),
			RenderingServer.viewport_get_texture(game))
