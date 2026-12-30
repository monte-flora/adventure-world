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
