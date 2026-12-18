extends SceneTree
## pixi run import-hero-side: the cave hero (art/sheets/hero_side.png) from the Gemini hero pictures and
## the poses made on this Mac (HeroRows; art/gemini/README.txt).


func _init() -> void:
	var log := HeroRows.write_side()
	for l in log:
		print(l)
	quit(1 if log.size() > 0 and log[0].begins_with("!") else 0)
