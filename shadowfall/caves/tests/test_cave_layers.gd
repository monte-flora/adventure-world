extends TestCase
## The optional cave layers (caves/cave_layers.gd, LAYERS.md): a cave with levels/polish/<cave>/scene.json
## shows layers, set pieces, lights and specks; a cave without one looks as before. These use made-up
## pictures in user://, never levels/polish/.

const FILE := "caves/05_green_lvl_1.txt"


func _root(scene: Dictionary, with_layer := true) -> String:
	var root := ProjectSettings.globalize_path("user://layers_test")
	var dir := root.path_join("05_green_lvl_1")
	DirAccess.make_dir_recursive_absolute(dir.path_join("layers"))
	for f in ["scene.json", "layers/far.png", "layers/terrain.png", "piece.png"]:
		DirAccess.remove_absolute(dir.path_join(f))
	var img := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color("3a2a50"))
	img.save_png(dir.path_join("painted.png"))
	img.save_png(dir.path_join("piece.png"))
	img.save_png(dir.path_join("layers/terrain.png"))
	if with_layer:
		img.save_png(dir.path_join("layers/far.png"))
	if not scene.is_empty():
		var f := FileAccess.open(dir.path_join("scene.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(scene))
		f.close()
	return root


func _scene(cave_size: Vector2i) -> Dictionary:
	return {"size": [cave_size.x, cave_size.y],
		"layers": [{"image": "layers/far.png", "scroll": 0.25}, {"image": "layers/terrain.png"}],
		"pieces": [{"image": "piece.png", "at": [4, 6]}, {"image": "piece.png", "at": [8, 6], "z": "front", "hang": true, "sway": 0.1},
			{"image": "not_painted.png", "at": [1, 1]}, {"image": "piece.png", "at": [9, 9], "shy": 40}],
		"lights": [{"at": [5, 5], "radius": 3, "flicker": 0.2}], "shafts": [{"at": [3, 0], "size": [2, 8]}],
		"motes": [{"rect": [0, 0, 10, 10], "kind": "firefly", "count": 5}]}


func _open(root: String) -> CaveScene:
	CaveArt.polish_root = root
	Game.flags["caves_v3"] = false                 # the old cave, not the one that replaces it
	Scenes.goto("cave", {"file": FILE})
	await physics_frames(3)
	CaveArt.polish_root = ""
	return Scenes.screen


func _size() -> Vector2i:
	var lf := LevelFile.load_file(Paths.level(FILE))
	return Vector2i(lf.width, lf.height)


func test_no_scene_file_looks_as_before() -> void:
	var cave := await _open(_root({}))
	check(cave.painting != null and cave.painting.visible, "the flat painting shows")
	check(cave.get_node_or_null("CaveLayers") == null, "no layers")


func test_a_scene_for_another_size_or_with_a_missing_layer_is_not_used() -> void:
	var cave := await _open(_root(_scene(Vector2i(3, 3))))
	check(cave.get_node_or_null("CaveLayers") == null and cave.painting.visible, "wrong size: the flat painting stays")
	cave = await _open(_root(_scene(_size()), false))
	check(cave.get_node_or_null("CaveLayers") == null and cave.painting.visible, "a layer's picture missing: the flat painting stays")


func test_a_scene_adds_layers_behind_the_blocks_and_in_front_of_the_hero() -> void:
	var cave := await _open(_root(_scene(_size())))
	var l: CaveLayers = cave.get_node_or_null("CaveLayers")
	check(l != null, "the layers are on")
	if l == null:
		return
	check(not cave.painting.visible, "the flat painting is hidden")
	check(l.back.get_index() < cave.map.get_index(), "back layers are behind the blocks")
	check(l.front.get_index() > cave.hero.get_index(), "front pieces are in front of the Hero")
	check(l.back.get_child_count() == 2 + 2 + 2 + 1, "2 layers, 2 pieces (one not painted: skipped), a light, a shaft, specks: %d" % l.back.get_child_count())
	check(l.front.get_child_count() == 1, "one front piece")
	check(cave.map.get_used_cells().size() > 50, "the blocks are all there")
	var far: Sprite2D = l.back.get_child(0)
	cave.hero.position.x += 600.0
	cave.cam.reset_smoothing()
	await physics_frames(3)
	await frames(2)
	check(far.position != Vector2.ZERO, "the far layer slides slower than the cave: %s" % far.position)
	check(l.back.get_node("terrain").position == Vector2.ZERO, "the rock layer stays on the blocks")


func test_robot_still_beats_a_cave_with_layers() -> void:
	var cave := await _open(_root(_scene(_size())))
	Game.hearts = 99
	Game.max_hearts = 99
	check(cave.get_node_or_null("CaveLayers") != null, "layers on")
	var bot := CaveRobot.new(cave)
	var ok: bool = await bot.run(self)
	check(ok, "the robot beats the cave with layers too")


## A far view with "soft" edges (fault a, 2027-01-01): nothing at the outer corners, whole in the middle, the band stays where it is while the picture slides.
func test_a_soft_view_melts_at_its_edge_and_slides_inside_it() -> void:
	var size := _size()
	var scene := _scene(size)
	scene["layers"][0] = {"image": "layers/far.png", "scroll": 0.25, "clip": [4, 2, 20, 10], "soft": [2, 0, 1, 1]}
	var cave := await _open(_root(scene))
	var p: Polygon2D = cave.get_node("layers_back/far")
	var xs := {}
	for i in p.polygon.size():
		if p.polygon[i].y == 64.0:                    # its top: a hard edge
			xs[p.polygon[i].x / 32.0] = p.vertex_colors[i].a
	check_eq([xs.keys().min(), xs.keys().max()], [2.0, 21.0], "from 2 squares outside on the left to 1 on the right")
	check_eq([xs[2.0], xs[4.0], xs[6.0], xs[19.0], xs[21.0]], [0.0, 0.5, 1.0, 1.0, 0.0], "it melts")
	var layers: CaveLayers = cave.get_node("CaveLayers")
	layers._process(0.0)
	var from := cave.cam.get_screen_center_position() - CaveLayers.VIEW / 2.0
	check_eq(p.texture_offset, -(from * 0.75).round(), "the picture slides as the others do")


## Depth: a shape close to the camera keeps to the edge of the screen and never hides a landing; shapes far off or close hold no shelf up.
func test_near_shapes_keep_to_the_edge_and_hold_nothing_up() -> void:
	var size := _size()
	var scene := _scene(size)
	var mid := [size.x / 2, size.y / 2]
	scene.pieces = [{"image": "piece.png", "at": mid, "z": "front", "edge": "bottom"}, {"image": "piece.png", "at": mid, "z": "front", "edge": "top", "hang": true},
		{"image": "piece.png", "at": mid, "scroll": 0.55}]
	var cave := await _open(_root(scene))
	var l: CaveLayers = cave.get_node_or_null("CaveLayers")
	check(l != null and l._near.size() == 2, "two near shapes")
	var at := Vector2(mid[0], mid[1]) * 32.0
	check(not l.stump_under(at - Vector2(32, 40), 64.0), "no shape of the depth holds a shelf up")
	cave.hero.set_physics_process(false)
	for to: Vector2 in [at, at + Vector2(120, 60)]:
		cave.hero.position = to
		cave.cam.reset_smoothing()
		await physics_frames(3)
		await frames(3)
		var view := Rect2(cave.cam.get_screen_center_position() - Vector2(480, 270), Vector2(960, 540))
		for n: Array in l._near:
			var s: Sprite2D = n[0]
			if not s.visible:
				continue
			var box := Rect2(s.position + s.offset * s.scale, s.texture.get_size() * s.scale).intersection(view)
			check(box.size.y <= 48.0 and (box.size.y <= 0.0 or is_equal_approx(box.end.y, view.end.y) or is_equal_approx(box.position.y, view.position.y)), "%s shape at the edge: %s in %s" % ["low" if n[2] else "high", box, view])
