extends TestCase
## The playtester (tools/playtest): the kid's hands repeat with a seed, and a run over an easy cave
## finishes and writes its JSON.


class FakeHero extends RefCounted:
	var ix := 0.0
	var iy := 0.0
	var jump_pressed := false
	var jump_held := false
	var attack_pressed := false
	var on_floor := true


## Feeds the same 600 frames of robot wishes through a KidHands; returns what the hero got.
func _drive(k: KidHands) -> Array:
	var h := FakeHero.new()
	var got := []
	for i in 600:
		h.ix = 1.0 if (i / 40) % 3 != 2 else 0.0
		h.jump_pressed = i % 50 == 0
		h.jump_held = i % 50 < 20
		h.attack_pressed = i % 90 == 0
		h.on_floor = i % 50 > 25
		k.before(h)
		got.append([h.ix, h.jump_pressed, h.jump_held, h.attack_pressed])
		k.after(h)
		h.jump_pressed = false
		h.attack_pressed = false
	return got


func test_kid_hands_repeat_with_a_seed() -> void:
	var a := KidHands.new("kid", 5)
	var b := KidHands.new("kid", 5)
	var c := KidHands.new("kid", 6)
	var ga := _drive(a)
	check_eq(ga, _drive(b), "same seed, same presses")
	check_eq(a.log, b.log, "same seed, same choices")
	check(ga != _drive(c), "another seed plays differently")
	check(a.log.size() > 5, "the kid made choices")
	var r := KidHands.new("kid", 1)
	for i in 50:
		var f := r.react_frames()
		check(f >= 21 and f <= 30, "a reaction takes 350-500 ms (%d frames)" % f)


func test_pro_hands_press_exactly() -> void:
	var p := KidHands.new("pro", 5)
	var h := FakeHero.new()
	h.ix = 0.7
	h.jump_pressed = true
	h.jump_held = true
	p.before(h)
	check(h.ix == 0.7 and h.jump_pressed and h.jump_held, "pro: what the robot means")
	check_eq(p.react_frames(), 0, "pro: no thinking pause")


func test_a_run_over_an_easy_cave_writes_its_json() -> void:
	var runner = load("res://tools/playtest/playtest.tscn").instantiate()
	get_tree().root.add_child(runner)          # not inside the test: screens replace the test's children
	runner.shots = false
	runner.setup("pro", 1)
	Game.flags["caves_v3"] = false                 # the old cave, not the one that replaces it
	var r: Dictionary = await runner.play_cave("caves/05_green_lvl_1.txt", "test", Vector2i(-1, -1))
	check(r["completed"], "the robot beats green lvl 1: " + str(r["why"]))
	check(r["rewards"].any(func(w): return w["kind"] == "diamond"), "the diamond is a reward")
	check(r["seconds"] > 1.0, "it took some time")
	var path := "user://playtest_test.json"
	runner.save(path)
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(d is Dictionary and d["areas"].size() == 1 and d["skill"] == "pro", "the JSON has the area")
	DirAccess.remove_absolute(path)
	runner.queue_free()


## 5 hearts: 5 hits make 1 knockout (a hit's hit-stop freezes the hero, so the watcher must see the
## hit on its own frame, not ~10 frames later when the hearts have already moved on).
func test_watch_counts_five_hits_as_one_knockout() -> void:
	Scenes.goto("cave", {"text": "theme: stone\n##########\n#........#\n#S......E#\n##########"})
	await physics_frames(2)
	var cave: CaveScene = Scenes.screen
	cave.hero.set_meta("test", true)
	var rec := {"hits": [], "knockouts": [], "near_misses": [], "rewards": [], "new": [], "frames": 0}
	PlayWatch.pair(cave, cave, rec, {}, func(_k, _d): pass)
	Game.max_hearts = 5
	Game.hearts = 5
	await physics_frames(5)
	for i in 5:
		cave.hero.iframes = 0
		cave.hurt_hero(cave.hero.position + Vector2(20, 0), 1)
		await physics_frames(30)
	check_eq(rec["hits"].size(), 5, "hits")
	check_eq(rec["knockouts"].size(), 1, "knockouts")
	check_eq(Game.hearts, 5, "woke at the shrine with every heart")


func test_outcome_keeps_robot_limits_apart_from_difficulty() -> void:
	const PT := preload("res://tools/playtest/playtest.gd")
	check_eq(PT.outcome({"completed": true, "why": ""}), "done", "done")
	check_eq(PT.outcome({"completed": false, "why": "3 knockouts"}), "too hard", "knockouts ran out")
	check_eq(PT.outcome({"completed": false, "why": "robot: no route from (2, 18)"}), "robot can't", "no route")
	check_eq(PT.outcome({"completed": false, "why": "over 6 minutes"}), "timed out", "time cap")
