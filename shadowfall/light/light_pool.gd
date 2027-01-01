class_name LightPool
extends Node2D
## A pool of light that cuts the dark (the hero's lantern, a crystal). Put it anywhere in the world;
## GloomLight finds every pool in the "light_pools" group. Radius in world pixels.

const GROUP := "light_pools"
const LANTERN := 170.0               # the hero's lantern (was 130; playtest 2026-12-18: a bigger pool for 7-8)
const CRYSTAL := 36.0                # crystals: 30-40

@export var radius := LANTERN
var cold := false                    # a cave's prize: no warm wash, a pale one
var gain := 1.0                      # drawn this many times wider (the lantern grows: Story.lantern_gain)


func _init(r := LANTERN) -> void:
	radius = r


func _enter_tree() -> void:
	add_to_group(GROUP)
