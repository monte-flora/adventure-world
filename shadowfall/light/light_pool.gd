class_name LightPool
extends Node2D
## A pool of light that cuts the dark (the hero's lantern, a crystal). Put it anywhere in the world;
## GloomLight finds every pool in the "light_pools" group. Radius in world pixels.

const GROUP := "light_pools"
const LANTERN := 150.0               # the hero's lantern (first 130, kids 170; difficulty pass 2026-12-29: 150)
const CRYSTAL := 36.0                # crystals: 30-40

@export var radius := LANTERN


func _init(r := LANTERN) -> void:
	radius = r


func _enter_tree() -> void:
	add_to_group(GROUP)
