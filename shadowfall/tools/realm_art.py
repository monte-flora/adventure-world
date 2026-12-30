#!/usr/bin/env python3
"""realm_art.py: the overworld's art as ONE matching set, painted on this Mac (mflux, FLUX.2 klein).

Every picture goes through the same steps, so the set matches:
  props:   one shared style prompt -> text-to-image on flat magenta -> cut out (no ground patch) ->
           scale to the size table (SPEC) -> shared master palette -> same dark coloured outline ->
           same soft contact shadow -> <name>.png + <name>.json (foot, anchor, lights; realm/README.md).
  grounds: a flat texture -> 256 px, made seamless -> pulled to its target colour, low contrast.
           Variants are <name>_2.png, <name>_3.png: realm_ground.gdshader mixes them, so no repeat shows.

  python3 shadowfall/tools/realm_art.py paint [NAME|LAND ...] [--seed N] [--redo]   paint the raw pictures (slow)
  python3 shadowfall/tools/realm_art.py build [NAME|LAND ...]                       raw -> the finished set
  python3 shadowfall/tools/realm_art.py sheet [LAND] [OUT.png]                      a land's set on its ground, one picture
  python3 shadowfall/tools/realm_art.py install DIR                                 copy the set into DIR/realm/{props,ground}

A land (LANDS) is every SPEC and GROUNDS row named <land>_...; the rows without a land's name are Emberhold's and
the shared ones ("emberhold"). A new land = a LANDS row (its mood) + its rows in SPEC and GROUNDS.

Needs Pillow and numpy (python3 -m pip install pillow numpy) and mflux (see gemini_next.py). Nothing is
written into the game: the set lands in $REALM_ART_OUT (default ~/local-art-test/ow_v2): raw/ and set/.
Painting is a heavy job: run it through ~/local-art-test/tools/heavy.sh (one at a time).
"""
import argparse
import colorsys
import glob
import json
import os
import shutil
import subprocess
import sys
import time

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.expanduser(os.environ.get("REALM_ART_OUT", "~/local-art-test/ow_v2"))
RAW, SET = os.path.join(OUT, "raw"), os.path.join(OUT, "set")
MFLUX = os.path.expanduser("~/.local/bin/mflux-generate-flux2")
MODELS = "~/.cache/huggingface/hub/models--mflux-community--flux2-klein-4b-mflux-q8/snapshots/*"

# ---------------------------------------------------------------- the one style

STYLE = ("Game asset sprite for a top-down adventure RPG overworld, like a richly painted modern pixel-art "
         "adventure game. View: straight from the front, square-on and symmetrical, seen from slightly above "
         "so the top is visible; NOT isometric, no corner view, no perspective angle. Detailed hand-painted "
         "pixel art, crisp pixels, a dark outline of even thickness all around, 4 shades per colour, light "
         "from the top left, strong light and deep shadow. Weathered, melancholy dark fantasy for teens and "
         "adults: old, worn, cracked, stained and mossy, muted desaturated earthy colours, clear readable mid-tones "
         "(never black), grim and beautiful, not cute, not cartoon, not cheerful, not toy-like. One single object, centred, the whole object inside the frame with a "
         "margin. No ground, no grass under it, no dirt, no base, no shadow. The background is one flat solid "
         "pure magenta colour (#FF00FF) everywhere. No text, no people, no animals.")
GROUND_STYLE = ("Seamless tileable ground texture for a top-down adventure RPG, seen exactly from above, flat. "
                "Hand-painted pixel art, calm and even, low contrast, muted weathered desaturated colours of a "
                "melancholy dark fantasy world, medium brightness, "
                "small scattered detail only, no big shapes, no objects, no shadows, no border, no text. "
                "It fills the whole picture edge to edge.")

# land: its mood, added to every prop prompt of the land. Its rows in SPEC and GROUNDS are named <land>_...
LANDS = {
    "emberhold": "Mood: the last warm hearth of a dying realm, an old poor village in autumn, worn and patched but "
                 "still lived in and safe.",
    "weepingwold": "Mood: an old wet grieving forest in endless drizzle, dripping moss and rot, grey-green and cold "
                   "brown, melancholy, eerie and quiet.",
    "hollowcrown": "Mood: a windswept high heath among the ruins of a fallen kingdom, bleached bone-grey stone, dry "
        "heather and tattered banners, lonely, proud and long dead.",
}
# Only the LIT props hear about fire (said to all, the model hangs lanterns and embers in trees and bushes).
FIRELIGHT = "The only strong colour is the warm amber firelight, bright against the dull worn rest."
HOME = "emberhold"            # the rows with no land's name: Emberhold and what every land shares


def land_of(name):
    return next((l for l in LANDS if l != HOME and name.startswith(l + "_")), HOME)


# The gates' words: a gate's variants are the SAME words painted with other seeds (SEEDS), so a run is one mass.
THORNS = ("A tall wall of tangled giant bramble seen from the front: many thick twisting thorny canes rising from the ground, "
          "crossing and curling outwards, some canes much taller than others so the top is ragged and spiky, canes arching "
          "out to both sides, gaps to see through, long thorns, dull violet-grey canes with paler lilac tips, no ball, no "
          "straight sides.")
RUBBLE = ("A wide heap of collapsed masonry and big cracked angular grey-brown boulders, broken slabs leaning on each other, "
          "an uneven top, dust and moss, as tall as it is wide.")
IVY = ("A steep cracked grey-brown rock face, a blocky upright mass a little taller than wide, overgrown with hanging "
       "ivy in dull olive green and bare brown vines, ragged edges.")
# kind "litter": loose small things, drawn by litter() (the model lays them in a ring, a ball or a coin)
LEAVES, STONES, MOSS, FUNGI = "leaves", "stones", "moss", "fungi"
FERN = ("A big bushy fern plant seen from the side: many long arching feathery green fronds with rows of tiny "
        "leaflets, drooping outwards.")
PUDDLE = "drawn by code"      # kind "water": the model paints a round pool with a mud rim (an egg in the game), so water_blob() draws it
SEEDS = {"weepingwold_ferns": 35, "weepingwold_ferns_2": 49}                    # name: its own seed. Else --seed, + 14 for a <name>_2, + 28 for a <name>_3 (seed_of)

# name: (what, width px, kind[, {"foot": [x, y, w, h] as shares of the picture, "front": share of the height,
# "cut": the share cut off at the bottom}]).
# 32 px = one square; the map hero is 27 x 51 px.
# kind sets the foot (what you bump into): house, tree, block, post, fence, gate, flat (walk over it), water (flat,
# no outline, a soft edge), litter (flat too, drawn by code), wading (stands in water: no foot, no shadow, its bottom rows fade into the ripples).
SPEC = {
    "cottage_a": (
        "An old poor village cottage: a crooked timber-framed front wall of cracked, stained "
        "grey-cream plaster with patches fallen off, a round-topped dark wooden door in the middle "
        "and two small windows glowing warm amber from a fire inside, a big sagging steep roof of old "
        "grey-brown rotting thatch with moss and a patched hole, a sooty leaning stone chimney.", 150, "house"),
    "cottage_b": (
        "An old poor village cottage: a front wall of rough dark grey fieldstone with moss and soot "
        "stains, a patched dark wooden door on the left and one small window on the right glowing "
        "warm amber from a fire inside, a sagging steep roof of dull faded brown clay tiles with some "
        "missing and moss on it, a cracked sooty brick chimney.", 150, "house"),
    "cottage_c": (
        "An old poor village cottage: a front wall of weathered grey-brown wooden planks, some "
        "patched with mismatched boards, a dark wooden door in the middle and one small window "
        "glowing warm amber from a fire inside, a sagging steep roof of dark grey mossy wooden "
        "shingles with some missing, a sooty leaning stone chimney.", 150, "house"),
    "tavern": (
        "A wide two-storey old village tavern: a front of dark weathered crooked timber beams and "
        "dirty stained grey-brown plaster with cracks and damp marks, a big dark double wooden door "
        "in the middle, four small windows glowing warm amber from firelight inside, a crooked old "
        "hanging wooden sign with a faded mug, a sagging steep roof of dark grey slate with some "
        "missing slates and moss, a sooty stone chimney.", 200, "house"),
    "smithy": (
        "An old village blacksmith's forge: a low building of soot-stained cracked grey stone with an "
        "open front showing a glowing orange forge fire and an anvil, a sagging lean-to roof of old "
        "mossy wooden shingles on weathered beams, a sooty leaning stone chimney.", 160, "house"),
    "oak": (
        "A big old gnarled oak tree: an uneven lumpy crown of muted moss-green and olive leaves in "
        "three shades with gaps where bare crooked branches show, a thick twisted grey-brown trunk "
        "with knots and roots.", 100, "tree"),
    "oak_2": (
        "A big old half-dead oak tree: a wide sparse ragged crown of dull olive and brown withered "
        "leaves, many bare twisted branches sticking out, a thick gnarled grey-brown trunk with "
        "roots.", 104, "tree"),
    "oak_3": (
        "A crooked wind-bent young tree with a thin leaning twisted grey-brown trunk and a small sparse uneven "
        "crown of muted olive-green and yellow-brown leaves with gaps, some bare twigs.", 76, "tree"),
    "pine": ("A tall old pine tree: a ragged pointed cone of layered drooping dark grey-green branches, a few bare broken branches, a short grey-brown trunk.", 64, "tree"),
    "pine_2": ("A slim tall old fir tree with sparse layered drooping muted green branches, bare near the bottom, a thin grey-brown trunk.", 54, "tree"),
    "dead_tree": ("A bare leafless old tree with twisting grey-brown branches.", 72, "tree"),
    "bush": (
        "A wild leafy hawthorn shrub seen from the side at eye level, many thin bare stems fanning out from "
        "one point at the bottom, wider than tall, irregular lopsided outline, clusters of muted olive-green "
        "and a few rust leaves with see-through gaps, dry twigs sticking out.", 48, "block", {"cut": 0.17}),
    "bush_2": (
        "A wild leafy hawthorn shrub seen from the side at eye level, many thin bare stems fanning out from "
        "one point at the bottom, wider than tall, irregular lopsided outline, clusters of muted olive-green "
        "and a few rust leaves with see-through gaps, dry twigs sticking out.", 44, "block", {"cut": 0.17}),
    "bush_3": (
        "A wild leafy hawthorn shrub seen from the side at eye level, many thin bare stems fanning out from "
        "one point at the bottom, wider than tall, irregular lopsided outline, clusters of muted olive-green "
        "and a few rust leaves with see-through gaps, dry twigs sticking out.", 38, "block", {"cut": 0.17}),
    "rocks": (
        "A weathered cracked grey-brown boulder with an angular broken face and a smaller chipped rock beside "
        "it, lichen stains and a little moss.", 44, "block"),
    "rocks_2": (
        "One big angular weathered grey-brown rock, split and chipped, lichen spots, moss in a crack.", 38, "block"),
    "rocks_3": ("Four small broken angular grey-brown stones lying in a loose uneven group.", 34, "block"),
    "fence": (
        "A long low section of an old wooden field fence seen from the front, three times as wide as it is "
        "tall: three short leaning weathered grey-brown posts and two long warped horizontal rails, moss.", 56, "fence"),
    "well": (
        "An old round village well of cracked mossy grey-brown stone with a small sagging roof of rotten "
        "wooden shingles on two weathered posts, a rope and a worn bucket.", 54, "block"),
    "cart": (
        "An old broken wooden farm hand cart seen from the side: weathered grey planks, one big "
        "spoked wheel and one wheel missing so it tilts, empty, a rotten board hanging.", 76, "block"),
    "lamppost": (
        "A tall dark iron street lamp post with one lit warm yellow lantern on top, no glow halo around it.", 18, "post"),
    "campfire": ("A campfire: a ring of stones with burning logs and bright orange and yellow flames.", 44, "block"),
    "fallen_log": (
        "A fallen rotten tree log lying on its side, dark wet grey-brown bark, dull moss, a broken "
        "stub of a branch.", 62, "block"),
    "mine_mouth": (
        "The entrance to an old mine in a low rocky mound: a dark tunnel opening framed by thick old rotten "
        "splintered timber beams, cracked grey-brown boulders around it, moss and dead grass on top, a small "
        "rusted lit lantern hanging on the beam, a broken cart rail in front.", 116, "block"),
    "waystone": (
        "A tall weathered cracked grey-brown standing stone, chipped at the top, lichen and moss, carved with "
        "a faintly glowing warm golden spiral rune.", 32, "block"),
    # the gates: one sprite on EVERY gate square (realm_props.gd GATE_PROPS), wider and taller than a square so
    # neighbours overlap into one mass. <name>_2, <name>_3 are variants: realm_props.gd picks one per square.
    "shadow_thorns": (THORNS, 50, "gate"),
    "shadow_thorns_2": (THORNS, 48, "gate"),
    "shadow_thorns_3": (THORNS, 50, "gate"),
    "rubble_heap": (RUBBLE, 50, "gate"),
    "rubble_heap_2": (RUBBLE, 48, "gate"),
    "rubble_heap_3": (RUBBLE, 50, "gate"),
    "ivy_cliff": (IVY, 44, "gate"),
    "ivy_cliff_2": (IVY, 44, "gate"),
    "ivy_cliff_3": (IVY, 44, "gate"),
    "riven_boulder": (
        "A huge weathered angular grey-brown boulder split from top to bottom by a deep jagged crack, lichen, "
        "moss in the crack.", 46, "block"),
    # small things you walk over: natural GROUPS, about a square, with variants (use them in clusters, calm ground between)
    "tuft": (
        "A loose clump of wild grass blades of different lengths, muted olive green with dry tips, seen from "
        "the side.", 26, "flat"),
    "tuft_2": (
        "A sparse group of tall wild grass blades with seed heads, muted olive green and straw, seen from the "
        "side.", 28, "flat"),
    "tuft_3": ("A small tuft of green grass blades.", 14, "flat"),
    "flowers": (
        "Four thin green stalks with tiny white wild flowers and a few pale dry grass blades between "
        "them, a loose sparse group seen from the side, only the plants.", 30, "flat"),
    "flowers_2": (
        "A small group of three wild thistles seen from the side: spiky grey-green leaves and dull "
        "purple thistle heads.", 30, "flat"),
    "flowers_3": (
        "A low clump of withered heather seen from the side: grey-brown twigs with a few tiny faded "
        "dusty mauve flowers.", 32, "flat"),
    "pebbles": (STONES, 34, "litter"),
    "pebbles_2": ("Three grey stones of different sizes, one bigger and two tiny, lying apart, seen from "
                   "above.", 24, "flat"),
    "pebbles_3": (STONES, 26, "litter"),
    "leaves": (LEAVES, 40, "litter"),
    "leaves_2": (LEAVES, 32, "litter"),
    "mushrooms": (
        "A small group of five thin wild mushrooms of different sizes with pale bone-white stems and "
        "drooping pale grey-brown caps.", 30, "flat"),
    "mushrooms_2": (
        "A small group of four thin old brown wild mushrooms with torn drooping caps, seen from the side.", 24, "flat"),
    "puddle": (PUDDLE, 26, "water"),
    "puddle_2": (PUDDLE, 32, "water"),
    # worn things: what is left of better days
    "thistles": ("A clump of tall dry thistles and dead weeds seen from the side, grey-green and brown, spiky.", 26, "flat"),
    "dry_grass": ("A loose clump of tall dry yellowed grass blades bending to one side.", 30, "flat"),
    "dry_grass_2": ("A small tuft of dry pale straw-coloured grass blades.", 16, "flat"),
    "bones": ("A few old animal bones lying flat on the ground: a small horned animal skull and three scattered rib "
              "bones, dull ivory grey, seen from above.", 30, "flat"),
    "broken_wheel": ("One old broken wooden cart wheel lying flat on the ground, grey weathered wood, two spokes and a "
                     "piece of the rim missing, seen from above.", 34, "flat"),
    "old_tool": (
        "An old rusty spade with a cracked grey wooden handle lying flat on the ground at a slant, seen from "
        "above.", 32, "flat"),
    "carved_stone": ("A low old weathered grey stone block, cracked and half sunken, with a worn carved spiral and "
                     "lichen and moss on it.", 34, "block"),
    "grave": ("A small old weathered grey stone grave marker with a rounded top, leaning to one side, cracked, a worn "
              "carved line, moss at its foot.", 24, "block"),
    "grave_2": ("A small old crooked wooden grave marker: a simple cross of two weathered grey sticks tied with rope, "
                "leaning.", 22, "post"),
    "twigs": ("Two small broken brown twigs lying flat.", 16, "flat"),
    "clover": ("A flat patch of green clover leaves, a loose group seen from above.", 26, "flat"),

    # ---- the Weepingwold: a wet, grieving forest (accent soft green 8bbd5a)
    "weepingwold_willow": (
        "An old weeping willow, long thin hanging curtains of muted sage-green leaves with gaps between them, "
        "bare drooping branches showing, a twisted grey-brown trunk split with age.", 104, "tree"),
    "weepingwold_willow_2": (
        "An old weeping willow, half bare: long thin drooping bare branches, only a few hanging curtains of "
        "muted olive leaves left, a bent split grey-brown trunk with roots.", 96, "tree"),
    "weepingwold_willow_3": (
        "A small leaning weeping willow, long thin hanging strands of muted sage and olive leaves with gaps, a "
        "crooked thin grey-brown trunk.", 84, "tree"),
    "weepingwold_mossy_tree": (
        "A gnarled old alder tree, an uneven sparse olive-green crown with gaps and bare branches, thick moss "
        "sleeves on the crooked grey-brown trunk, exposed roots.", 88, "tree"),
    "weepingwold_mossy_tree_2": (
        "A tall crooked old forest tree with a broken top, a sparse ragged crown of muted olive leaves on one "
        "side only, bare branches on the other, a mossy grey-brown trunk.", 84, "tree"),
    "weepingwold_grieving_oak": (
        "A colossal ancient dying oak tree, an enormous old trunk split open by one long dark crack, one side "
        "of the crown bare broken twisted grey branches, the other side sparse dull olive leaves, long grey "
        "moss hanging like tears, wet black sap running down the bark, thick spreading gnarled roots, natural "
        "bark with folds, no holes, no eyes.", 196, "tree"),
    "weepingwold_hollow_stump": (
        "A wide old rotten tree stump, splintered jagged broken top, a dark ragged rotten hollow in its front, "
        "grey-brown bark peeling, dull moss, a few pale thin fungi.", 58, "block"),
    "weepingwold_standing_stone": ("A tall narrow old standing stone, grey and weathered, half covered in green "
                                   "moss, with one simple carved spiral.", 34, "block"),
    "weepingwold_woodcutter_hut": (
        "A low woodcutter's hut of weathered grey-brown logs, a sagging moss-covered shingle roof with a hole "
        "patched by boards, a crooked stone chimney, a plank door in the middle, one small window glowing warm "
        "amber, a chopping block and stacked firewood by the door.", 132, "house"),
    "weepingwold_mossy_rock": (
        "A big angular weathered grey-brown rock, cracked, dull green moss hanging over its top and one side, "
        "wet streaks.", 46, "block"),
    "weepingwold_mossy_rock_2": (
        "Two low angular weathered grey-brown rocks of different size leaning together, cracked, dull moss in "
        "the gaps.", 50, "block"),
    "weepingwold_fern_bush": (
        "A wild clump of bracken fern seen from the side at eye level, seven long lacy feathery fronds growing "
        "upward from one point at the bottom and arching over to the left and right, tall in the middle and "
        "low at both sides, muted olive green, two fronds brown and dead.", 52, "block", {"cut": 0.2}),
    "weepingwold_fern_bush_2": (
        "A wild clump of bracken fern seen from the side at eye level, seven long lacy feathery fronds growing "
        "upward from one point at the bottom and arching over to the left and right, tall in the middle and "
        "low at both sides, muted olive green, two fronds brown and dead.", 46, "block", {"cut": 0.2}),
    "weepingwold_mossy_log": ("A fallen tree log lying on its side, covered in thick green moss, with small ferns "
                              "growing on it.", 64, "block"),
    # small things you walk over
    "weepingwold_toadstools": (
        "A loose uneven cluster of six pale thin grey-white fungi with small caps on thin stems, seen from the "
        "side.", 30, "flat"),
    "weepingwold_toadstool_ring": (FUNGI, 44, "litter"),
    "weepingwold_toadstool_ring_2": (FUNGI, 36, "litter"),
    "weepingwold_ferns": (
        "A wild clump of bracken fern seen from the side at eye level, seven long lacy feathery fronds growing "
        "upward from one point at the bottom and arching over to the left and right, tall in the middle and "
        "low at both sides, muted olive green, two fronds brown and dead.", 36, "flat", {"cut": 0.2}),
    "weepingwold_ferns_2": (
        "A wild clump of bracken fern seen from the side at eye level, seven long lacy feathery fronds growing "
        "upward from one point at the bottom and arching over to the left and right, tall in the middle and "
        "low at both sides, muted olive green, two fronds brown and dead.", 30, "flat", {"cut": 0.2}),
    "weepingwold_ferns_3": ("One small feathery green fern frond plant, seen from the side.", 18, "flat"),
    "weepingwold_moss_patch": (MOSS, 34, "litter"),
    "weepingwold_moss_patch_2": (MOSS, 42, "litter"),
    "weepingwold_fallen_leaves": (LEAVES, 42, "litter"),
    "weepingwold_fallen_leaves_2": (LEAVES, 36, "litter"),
    "weepingwold_fallen_leaves_3": (LEAVES, 24, "litter"),
    "weepingwold_puddle": (PUDDLE, 30, "water"),
    "weepingwold_puddle_2": (PUDDLE, 38, "water"),
    "fence_broken": (
        "A long low section of an old collapsed wooden field fence seen from the front, three times as wide as "
        "it is tall: three short leaning grey-brown posts, one long rail snapped and its end hanging to the "
        "ground.", 56, "fence"),
    "dead_tree_2": (
        "A bare leafless old tree with a split hollow trunk leaning to one side, broken crooked grey-brown "
        "branches.", 66, "tree"),
    "dead_tree_3": (
        "A tall broken dead tree snag, grey-brown, the top snapped off, only three bare crooked branches.", 50, "tree"),
    "ruined_wall": (
        "A stretch of ruined low old stone wall seen from the front, uneven broken top, missing stones, moss "
        "and ivy, grey-brown.", 64, "block"),
    "ruined_wall_2": (
        "A stretch of ruined low old stone wall seen from the front, crumbling down to a few stones at one "
        "end, moss, grey-brown.", 64, "block"),

    # ---- the Weepingwold, later additions
    "weepingwold_root_tangle": (
        "A tangle of thick exposed tree roots arching out of the ground, wet, grey-brown and mossy, wide and "
        "low.", 56, "block"),
    "weepingwold_root_tangle_2": (
        "A tangle of thick exposed tree roots arching out of the ground, wet, grey-brown and mossy, wide and "
        "low.", 56, "block"),
    "weepingwold_sap_pool": (PUDDLE, 28, "water"),
    "weepingwold_cairn": (
        "A small cairn of five stacked mossy grey-brown stones, uneven, with a faded grey ribbon tied round "
        "it.", 34, "block"),
    "weepingwold_hanging_charm": (
        "A twig charm of tied sticks and grey thread hanging from a tall crooked stick.", 22, "post"),
    "weepingwold_dead_fern": ("A dead withered brown fern with drooping broken fronds, seen from the side.", 28, "flat"),
    "weepingwold_dead_fern_2": (
        "A dead withered brown fern with drooping broken fronds, seen from the side.", 28, "flat"),

    # ---- Hollowcrown: a windswept heath of ruins (accent wine red, on cloth only)
    "hollowcrown_broken_tower": (
        "The stump of a round old stone watchtower, bone-grey weathered blocks, the top broken off and jagged, "
        "a dark empty arched doorway in the middle, ivy and cracks, a few fallen blocks leaning at its side.", 128, "house"),
    "hollowcrown_broken_tower_2": (
        "A narrow leaning ruined round stone turret, bone-grey weathered blocks, broken jagged top, an empty "
        "arrow slit, a big crack, dry ivy.", 96, "house"),
    "hollowcrown_throne": (
        "A tall weathered bone-grey stone throne on three worn steps, a high cracked back carved with a crown, "
        "one arm broken off, moss in the carving, empty.", 80, "block"),
    "hollowcrown_statue": (
        "A weathered bone-grey stone statue of a medieval king with a crown and a heavy cloak standing on a "
        "plinth, his hands on a sword hilt, the face worn completely smooth, one arm broken off at the elbow, "
        "cracks, lichen.", 40, "block"),
    "hollowcrown_statue_2": (
        "A weathered bone-grey stone statue of a headless knight on a plinth, both hands leaning on a sword, "
        "cracked, lichen.", 44, "block"),
    "hollowcrown_statue_3": (
        "A broken old bone-grey stone plinth with only two broken stone feet of a lost statue left on top, "
        "cracks, lichen.", 44, "block"),
    "hollowcrown_pillar": (
        "A broken fluted old stone column, bone-grey, jagged top, cracked, on a square base.", 30, "block"),
    "hollowcrown_pillar_2": (
        "A tall fluted old stone column with a worn carved capital, bone-grey, cracked, ivy at the bottom.", 30, "block"),
    "hollowcrown_pillar_3": (
        "Three fallen drum sections of a fluted stone column lying on their side in a row, bone-grey, chipped, "
        "moss.", 50, "block"),
    "hollowcrown_fallen_arch": (
        "A ruined bone-grey stone archway seen from the front: the left side still standing with the start of "
        "the arch, the right side collapsed into a heap of blocks.", 96, "block"),
    "hollowcrown_banner": (
        "A tall crooked weathered wooden pole with a crossbar and a long tattered faded dark red cloth banner "
        "hanging from it, torn in strips at the bottom, a worn dull gold crown painted on the cloth.", 40, "post"),
    "hollowcrown_banner_2": (
        "A tall crooked weathered wooden pole with a crossbar, only two torn faded dark red cloth rags hanging "
        "from it.", 34, "post"),
    "hollowcrown_heather": (
        "A sparse low clump of dry dusty mauve heather stalks and straw-coloured grass blades seen from the "
        "side, thin separate stems with gaps, only the plants, no earth.", 42, "flat"),
    "hollowcrown_heather_2": (
        "A sparse low clump of dry dusty mauve heather stalks and straw-coloured grass blades seen from the "
        "side, thin separate stems with gaps, only the plants, no earth.", 36, "flat"),
    "hollowcrown_heather_3": (
        "A sparse low clump of dry dusty mauve heather stalks and straw-coloured grass blades seen from the "
        "side, thin separate stems with gaps, only the plants, no earth.", 30, "flat"),
    "hollowcrown_wall": (
        "A long stretch of ruined low stone wall, its left end crumbling down to the ground, its right end cut "
        "straight, seen from the front, plain broken masonry with no towers and no battlements, bone-grey "
        "blocks, missing stones, cracks, lichen and dry ivy.", 68, "block"),
    "hollowcrown_wall_2": (
        "A long stretch of ruined low stone wall with an uneven broken top, both ends cut straight, seen from "
        "the front, plain broken masonry with no towers and no battlements, bone-grey blocks, missing stones, "
        "cracks, lichen and dry ivy.", 68, "block"),
    "hollowcrown_wall_3": (
        "A long stretch of ruined low stone wall, its right end crumbling down to the ground, its left end cut "
        "straight, seen from the front, plain broken masonry with no towers and no battlements, bone-grey "
        "blocks, missing stones, cracks, lichen and dry ivy.", 68, "block"),
    "hollowcrown_grave_slab": (
        "A cracked royal grave slab of bone-grey stone lying flat, a worn carved knight on it, moss in the "
        "cracks, seen from above.", 40, "flat"),
    "hollowcrown_grave_slab_2": (
        "A broken royal grave slab of bone-grey stone lying flat in two pieces, a worn carved crown and sword "
        "on it, seen from above.", 40, "flat"),
    "hollowcrown_rusted_helm": ("An old rusted dented knight's helmet lying on its side.", 22, "flat"),
    "hollowcrown_broken_sword": (
        "A rusted broken old sword stuck upright in the earth, notched blade, worn hilt.", 14, "post"),
    "hollowcrown_wind_pine": (
        "A wind-swept dying old pine tree on a moor, the bare crooked trunk leaning hard to the right, all "
        "branches blown to the right side, ragged thin dark olive needles, many bare broken twigs, "
        "asymmetrical.", 80, "tree"),
    "hollowcrown_wind_pine_2": (
        "A wind-bent stunted old pine tree leaning hard to the left, twisted bare grey-brown trunk, a few "
        "sparse flat tufts of muted olive needles.", 70, "tree"),
    "hollowcrown_scree": (STONES, 44, "litter"),
    "hollowcrown_scree_2": (STONES, 34, "litter"),
    "hollowcrown_heath_grass": (
        "A sparse clump of tall windblown straw-coloured grass bending to one side, only the plants.", 30, "flat"),
    "hollowcrown_heath_grass_2": (
        "A sparse clump of tall windblown straw-coloured grass bending to one side, only the plants.", 24, "flat"),
    "hollowcrown_heath_rock": (
        "A big angular weathered bone-grey rock split into two slabs, flat broken faces, orange-brown lichen "
        "patches.", 46, "block"),
    "hollowcrown_heath_rock_2": ("Two low weathered angular bone-grey rocks leaning together, lichen.", 48, "block"),
}

# name: (what, target colour, contrast kept 0..1, variants). The colours are lifted (bright, a little yellow): the
# game's dusk tint (RealmLight.TINT, x0.54 0.52 0.72 at gloom 0) darkens and blues everything it draws.
GROUNDS = {
    "grass": ("Short meadow grass, soft mid green, a few tiny lighter blades.", (150, 186, 92), 0.45, 3),
    "forest_floor": ("Forest floor: dark green moss and short grass with tiny brown leaves.", (122, 148, 80), 0.42, 3),
    "dirt_road": ("Trodden earth path: warm light brown packed dirt with tiny pebbles.", (218, 166, 104), 0.42, 3),
    "cobblestone": (
        "Old village cobblestones: small worn uneven warm grey-brown paving stones, tightly packed, moss and "
        "dirt in the joints.", (196, 182, 146), 0.55, 2),
    "cliff": (
        "The rough top of a rock plateau: broken grey-brown stone, deep cracks, scree and small loose stones, "
        "patches of dull moss.", (142, 130, 104), 0.7, 3),
    "rocky_ground": ("Rough stony ground: grey-brown gravel and small stones.", (164, 150, 126), 0.45, 2),
    # the Weepingwold (its `paint:` lines: grass -> moss, forest_floor -> leaf litter)
    "weepingwold_ground_moss": (
        "A plain even carpet of short soft moss, cool green, with tiny darker and lighter specks only, "
        "completely flat and uniform, no bushes, no plants, no clumps.", (122, 180, 112), 0.6, 3),
    "weepingwold_ground_leaf_litter": (
        "Forest floor of wet fallen leaves: warm brown earth covered with small flat brown and dull yellow "
        "leaves.", (188, 148, 98), 0.42, 3),

    # ---- Hollowcrown: a windswept heath of ruins (accent wine red, on cloth only)
    "hollowcrown_ground_heath": (
        "Windblown dry heath grass, olive and straw, tiny mauve heather specks, flat and even.", (172, 166, 102), 0.5, 3),
    "hollowcrown_ground_kings_road": (
        "An ancient road of large worn pale flagstones, cracked, grass in the joints, some slabs missing.", (192, 174, 142), 0.5, 3),
    "hollowcrown_ground_cliff": ("Weathered pale ruin-stone and scree, deep cracks, lichen.", (142, 134, 120), 0.65, 2),
}

FOOT = {"house": (0.05, 0.42), "block": (0.08, 0.5), "gate": (0.08, 0.5)}      # kind: (inset as a share of the width, depth as a share of the height)
GATE_TALL = 1.3               # a gate sprite is at most this many times as tall as wide
SPILL_HUE = 16                # hue steps (of 256) round the key colour that count as its spill
VARIANT_LIGHT = (1.0, 1.05, 0.93)      # a ground's 2nd variant is a bit lighter, its 3rd a bit darker: gentle patches
OUTLINE = 0.38                # the outline is the neighbouring colour times this
SHADOW = (24, 22, 46, 70)     # the contact shadow (r, g, b, alpha at its middle)
PALETTE_SAT = (0.20, 0.42)    # the two colour strengths of the master palette (the storybook set had 0.30, 0.56)
GRADE_SAT = 0.82              # the grade keeps this much colour ...
GRADE_GAMMA = 1.12            # ... deepens the shadows (value ** gamma) ...
GRADE_COOL = (0.97, 1.0, 1.02)   # ... and cools the base a little. Fire-coloured pixels skip all three.
GRADE_RANGE = (20, 228)       # darkest and lightest value after the grade (no pure black, no white)
FIRE = [[255, 236, 150], [255, 208, 96], [250, 170, 60], [232, 126, 40], [196, 86, 30], [140, 56, 26]]   # light -> ember
# A prop's cold glow: name -> the glow's hue (0..1) and its colours, bright -> deep. Kept like fire, only on GLOW props.
GLOWS = {"violet": (0.77, [[232, 214, 255], [196, 160, 255], [156, 112, 232], [110, 74, 178], [70, 46, 122]]),
         "pale": (0.55, [[236, 248, 255], [192, 226, 246], [140, 188, 226], [92, 136, 184], [56, 86, 128]]),
         "wisp": (0.17, [[252, 252, 190], [226, 232, 124], [178, 194, 78], [120, 140, 52], [74, 90, 38]])}
GLOW = {}                     # name: a GLOWS key (each land's rows below)
GREEN_KEY = ("hollowcrown_banner", "hollowcrown_banner_2")                # props painted on flat green, not magenta (violet, wine red: too near the magenta key)
LAND_TINT = {"hollowcrown": (1.07, 1.0, 0.86), "weepingwold": (1.0, 1.08, 0.86)}      # a land whose stone is not the shared cool grey (bone)
LIFT_TO = 0.42                # a prop darker than this (mean value 0..1, fire left out) is lifted to it: worn, never black
WATER = ((92, 106, 138), (62, 74, 108), (168, 184, 210))    # a puddle: shallow edge, deep middle, reflection (before the dusk tint)
GROUND_SAT = 0.85             # a ground's target colour keeps this much colour (its brightness stays)
LIGHT_RADIUS = {"lamppost": 80, "campfire": 72, "smithy": 60, "waystone": 40, "mine_mouth": 36}
LIT = ("cottage_a", "cottage_b", "cottage_c", "tavern", "weepingwold_woodcutter_hut") + tuple(LIGHT_RADIUS)      # only these glow


def master_palette():
    """The set's one palette, muted: 13 hues x 2 low strengths x 6 values (deep shadows), 8 cool greys, and the
    FIRE colours (the only strong ones: lit windows, lamps, flames, embers)."""
    out = []
    for hue in (0, 18, 32, 45, 62, 90, 120, 150, 185, 212, 245, 278, 320):
        for sat in PALETTE_SAT:
            for k, val in enumerate((0.11, 0.23, 0.37, 0.52, 0.68, 0.84)):
                s = sat * (1.0 - 0.35 * max(0, k - 3) / 2)        # the brightest steps wash out a little
                out.append([round(255 * v) for v in colorsys.hsv_to_rgb(hue / 360, s, val)])
    out += [[round(255 * v * w) for w in (0.96, 0.98, 1.0)] for v in (0.07, 0.17, 0.29, 0.42, 0.55, 0.68, 0.80, 0.90)]
    out += FIRE
    return np.array(out, dtype=np.float32)


MASTER = master_palette()

# ---------------------------------------------------------------- painting


def model():
    found = sorted(glob.glob(os.path.expanduser(MODELS)))
    return found[0] if found else None


def paint(text, out, seed, size=512):
    """One picture from the local model. Returns the seconds it took, or None when it failed."""
    if os.path.exists(out):
        os.remove(out)
    t = time.time()
    cmd = [MFLUX, "--model", model() or "", "--base-model", "flux2-klein-4b", "--prompt", text, "--width", str(size),
           "--height", str(size), "--steps", "4", "--seed", str(seed), "--output", out]
    r = subprocess.run(cmd, env=dict(os.environ, HF_HUB_OFFLINE="1"), capture_output=True, text=True, check=False)
    if r.returncode != 0 or not os.path.exists(out):
        print("  no picture:", (r.stderr or "").strip().splitlines()[-1:] or r.returncode)
        return None
    return time.time() - t


def ground_files(name):
    return [name] + ["%s_%d" % (name, k) for k in range(2, GROUNDS[name][3] + 1)]


def raw_path(name):
    return os.path.join(RAW, name + ".png")


def seed_of(name, seed):
    """A variant with the same words needs another seed: _2 -> + 14, _3 -> + 28."""
    return SEEDS.get(name, seed + (14 * (int(name[-1]) - 1) if name[-2:] in ("_2", "_3") else 0))


DRAWN = ("water", "litter")    # kinds drawn by code: no raw picture


def cmd_paint(names, seed, redo):
    os.makedirs(RAW, exist_ok=True)
    took = []
    for name in names:
        if name in SPEC and SPEC[name][2] in DRAWN:
            continue
        if name in SPEC:
            jobs = [(name, " ".join([SPEC[name][0], LANDS.get(land_of(name), ""), FIRELIGHT if name in LIT and name not in GLOW else "",
                               STYLE.replace("magenta colour (#FF00FF)", "green colour (#00FF00)") if name in GREEN_KEY else STYLE]),
                     seed_of(name, seed))]
        else:
            jobs = [(f, GROUNDS[name][0] + " " + GROUND_STYLE, seed + k) for k, f in enumerate(ground_files(name))]
        for f, text, sd in jobs:
            if os.path.exists(raw_path(f)) and not redo:
                continue
            s = paint(text, raw_path(f), sd)
            if s is not None:
                took.append(s)
                print("%-18s %.0f s" % (f, s), flush=True)
    if took:
        print("%d pictures, %.0f s each" % (len(took), sum(took) / len(took)))


# ---------------------------------------------------------------- props: raw -> sprite


def cut_out(img):
    """The magenta background -> see-through (hard edge), the biggest piece only, cropped."""
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    hsv = np.asarray(img.convert("RGB").convert("HSV")).astype(np.float32)
    corners = np.concatenate([hsv[:12, :12], hsv[:12, -12:], hsv[-12:, :12], hsv[-12:, -12:]]).reshape(-1, 3)
    hue = np.median(corners[:, 0])                         # the model's "magenta" drifts to pink: take its real hue
    away = np.abs((hsv[..., 0] - hue + 128) % 256 - 128)
    key = (away < 14) & (hsv[..., 1] > 150) & (hsv[..., 2] > 110)
    solid = Image.fromarray((~key * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))   # eat the pink fringe
    lab = label(np.asarray(solid) > 0)
    if lab.max() == 0:
        return None
    sizes = np.bincount(lab.ravel())[1:]
    keep = np.isin(lab, [k + 1 for k, n in enumerate(sizes) if n >= 0.04 * sizes.max()])    # drop specks
    pale = (away < SPILL_HUE * 1.5) & (hsv[..., 1] < 150) & (hsv[..., 2] > 200)      # a glow mixed into the key: salmon pink
    a, keep = despill(a, keep, (hsv[..., 1] > 40) & (((away < SPILL_HUE) & (hsv[..., 2] > 60)) | pale))
    rgba = np.dstack([a, keep * 255.0]).astype(np.uint8)
    out = Image.fromarray(rgba)
    return out.crop(out.getbbox())


def despill(rgb, keep, pink):
    """Key colour left in the cut (a glow's pink halo, a pale fringe): gone where it touches the outside,
    else repainted with the colour next to it. `pink`: the pixels whose hue is the key's."""
    spill = keep & pink
    near = lambda m: (np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1))      # noqa: E731
    out = ~keep
    while True:                                           # the halo: every spill pixel joined to the outside
        grow = spill & near(out)
        if not grow.any():
            break
        out |= grow
        spill &= ~grow
    keep = ~out
    rgb = rgb.copy()
    for _ in range(64):                                   # inside the object: the nearest clean colour
        if not spill.any():
            break
        clean = keep & ~spill
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            fill = spill & np.roll(clean, step, axis)
            rgb[fill] = np.roll(rgb, step, axis)[fill]
            spill &= ~fill
    return rgb, keep


def label(mask):
    """Connected pieces of a boolean picture (4 neighbours): 0 = none, 1.. = the pieces."""
    lab = np.zeros(mask.shape, dtype=np.int32)
    n = 0
    h, w = mask.shape
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        n += 1
        stack = [(y0, x0)]
        lab[y0, x0] = n
        while stack:
            y, x = stack.pop()
            for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n
                    stack.append((yy, xx))
    return lab


def to_palette(rgb, solid=None, glow=None, tint=(1, 1, 1)):
    """Every colour -> the nearest master colour, after one shared grade: muted (less colour, deeper shadows, a
    little cool). Bright warm yellow-orange pixels (firelight: windows, lamps, flames) keep their colour."""
    a = rgb.astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    if solid is not None and solid.any():                # a dark picture: lift its mid-tones (the model paints "worn" as black)
        dull = solid & ~((r > 205) & (r - b > 80))
        mean = float((a[dull] / 255.0).mean()) if dull.any() else 1.0
        if 0.02 < mean < LIFT_TO:
            a = 255.0 * (a / 255.0) ** max(0.5, np.log(LIFT_TO) / np.log(mean))
            r, g, b = a[..., 0], a[..., 1], a[..., 2]
    fire = np.clip((r - 205) / 30, 0, 1) * np.clip((r - b - 80) / 40, 0, 1) * np.clip((g - 120) / 30, 0, 1) * (g > b)
    if glow:                                             # a cold glow: bright, coloured pixels of its hue
        hue, colours = GLOWS[glow]
        hsv = np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("HSV")).astype(np.float32) / 255.0
        off = np.abs((hsv[..., 0] - hue + 0.5) % 1.0 - 0.5)
        lit = (off < 0.10) & (hsv[..., 1] > 0.22) & (hsv[..., 2] > 0.62) | (off < 0.14) & (hsv[..., 2] > 0.9) & (hsv[..., 1] > 0.05)
        fire = np.where(lit, 1.0, 0.0 if glow != "wisp" else fire)
    fire = fire[..., None]
    grey = a @ np.array([0.30, 0.59, 0.11], dtype=np.float32)
    grey = grey[..., None]
    m = grey + (a - grey) * GRADE_SAT
    m = 255.0 * (m / 255.0) ** GRADE_GAMMA * np.array(GRADE_COOL, dtype=np.float32) * np.array(tint, dtype=np.float32)
    lo, hi = GRADE_RANGE
    m = lo + np.clip(m, 0, 255) * (hi - lo) / 255.0
    a = m * (1 - fire) + a * fire
    master = np.concatenate([MASTER, np.array(GLOWS[glow][1], dtype=np.float32)]) if glow else MASTER
    flat = a.reshape(-1, 3)
    w = np.array([0.9, 1.2, 0.8], dtype=np.float32)
    idx = np.concatenate([np.argmin((((flat[i:i + 4096, None, :] - master[None]) * w) ** 2).sum(-1), axis=1)
                          for i in range(0, len(flat), 4096)])
    return master[idx].reshape(rgb.shape).astype(np.uint8)


def scale_to(img, width):
    """Shrinks to `width` px (premultiplied, so no key colour bleeds in), hard edge again."""
    h = max(1, round(img.height * width / img.width))
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255.0
    small = np.asarray(Image.fromarray(a.astype(np.uint8)).resize((width, h), Image.LANCZOS)).astype(np.float32)
    alpha = small[..., 3:]
    rgb = np.where(alpha > 0, small[..., :3] * 255.0 / np.maximum(alpha, 1), 0)
    return np.clip(rgb, 0, 255).astype(np.uint8), (alpha[..., 0] > 127)


def outline(rgb, solid):
    """A 1-px outline all round: each edge pixel's own colour, darkened (the same rule for every prop)."""
    h, w = solid.shape
    rgb = np.pad(rgb, ((1, 1), (1, 1), (0, 0)))
    solid = np.pad(solid, 1)
    out, mask = rgb.copy(), solid.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        near = np.roll(solid, (dy, dx), axis=(0, 1)) & ~solid & ~mask
        out[near] = (np.roll(rgb, (dy, dx), axis=(0, 1))[near] * OUTLINE).astype(np.uint8)
        mask |= near
    return out, mask


def lights_of(rgb, solid, name):
    """Where the prop glows: the middles of its bright warm patches (windows, a lantern, a fire)."""
    if name not in LIT:
        return []
    r, g, b = [rgb[..., k].astype(int) for k in range(3)]
    warm = solid & (r > 205) & (g > 140) & (r - b > 80)
    if name in GLOW:                                     # the glow's three brightest colours
        warm = solid & np.isin(r * 65536 + g * 256 + b, [c[0] * 65536 + c[1] * 256 + c[2] for c in GLOWS[GLOW[name]][1][:3]])
    lab = label(np.asarray(Image.fromarray(warm).filter(ImageFilter.MaxFilter(5))))     # a window's panes are one light
    out = []
    for k in range(1, lab.max() + 1):
        ys, xs = np.nonzero(lab == k)
        if len(ys) >= 6:
            out.append((len(ys), [int(xs.mean()), int(ys.mean()), LIGHT_RADIUS.get(name, 44)]))
    out.sort(reverse=True)
    return [l for _, l in out[:1 if name in LIGHT_RADIUS else 4]]


def foot_of(kind, w, h):
    if kind in ("flat", "water", "litter", "wading"):
        return []
    if kind == "tree":
        fw = max(12, round(w * 0.22))
        return [(w - fw) // 2, h - 12, fw, 12]
    if kind in ("post", "fence"):
        return [0, h - 10, w, 10]
    inset, depth = FOOT[kind]
    d = round(h * depth)
    return [round(w * inset), h - d, w - 2 * round(w * inset), d]


def water_blob(name, width):
    """A small puddle, drawn: a ragged lobed shape (a few overlapping ovals, the name is the seed) of dark still
    water with a pale reflection streak. RGBA, key-free; build_prop gives it the soft edge."""
    rnd = np.random.default_rng(sum(name.encode()))
    w, h = width * 8, round(width * 0.6) * 8
    yy, xx = np.mgrid[0:h, 0:w]
    inside = np.zeros((h, w), dtype=bool)
    for k in range(6):
        cx, cy = (0.5 + rnd.uniform(-0.28, 0.28)) * w, (0.5 + rnd.uniform(-0.2, 0.2)) * h
        rx, ry = rnd.uniform(0.14, 0.26) * w, rnd.uniform(0.16, 0.3) * h
        inside |= ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 < 1
    rgb = np.empty((h, w, 3), dtype=np.float32)
    rgb[:] = WATER[0]
    deep = np.asarray(Image.fromarray((inside * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(w * 0.07))) > 215
    rgb[deep] = WATER[1]
    sx, sy = (0.5 + rnd.uniform(-0.1, 0.1)) * w, (0.42 + rnd.uniform(-0.05, 0.05)) * h
    rgb[deep & (np.abs(yy - sy + (xx - sx) * 0.15) < h * 0.035) & (np.abs(xx - sx) < w * 0.16)] = WATER[2]
    out = Image.fromarray(np.dstack([rgb, inside * 255.0]).astype(np.uint8))
    return out.crop(out.getbbox())


LITTER = {LEAVES: ((118, 84, 58), (134, 98, 60), (104, 82, 72), (92, 86, 84), (128, 78, 56)),
          STONES: ((128, 122, 114), (112, 106, 102), (142, 134, 120)),
          MOSS: ((96, 122, 72), (110, 134, 78), (84, 108, 74)), FUNGI: ((176, 170, 158), (160, 152, 146))}


def litter(name, what, width):
    """A loose drift of dead leaves or stones, drawn at game size: thick in the middle, a few strays outside; each
    with a lit upper left and a dark lower edge. (rgb, solid)"""
    rnd = np.random.default_rng(sum(name.encode()) + 5)
    w, h = width, round(width * 0.62)
    rgb, solid = np.zeros((h, w, 3), dtype=np.uint8), np.zeros((h, w), dtype=bool)
    yy, xx = np.mgrid[0:h, 0:w]
    lean = rnd.uniform(-0.5, 0.5)
    many = {LEAVES: 0.75, STONES: 0.26, MOSS: 1.3, FUNGI: 0.32}[what]
    for k in range(round(width * many)):
        u, v = np.clip(rnd.normal(0, 0.2, 2), -0.42, 0.42)
        x, y = (0.5 + u) * w, (0.5 + v * 0.9 + u * lean) * h
        size, a = rnd.uniform(2.0, 3.1), rnd.uniform(0, np.pi)
        if what == STONES:
            size, a = rnd.uniform(1.7, 4.2) * (1.2 - abs(u)), rnd.uniform(-0.3, 0.3)
        if what == FUNGI:                                 # a broken ring of small pale caps on stems
            turn = 2 * np.pi * (k + rnd.uniform(-0.3, 0.3)) / round(width * many)
            x, y = (0.5 + 0.4 * np.cos(turn)) * w, (0.45 + 0.32 * np.sin(turn)) * h
            size, a = rnd.uniform(1.6, 2.7), 0.0
            if k % 5 == 3:
                continue
        p, q = (xx - x) * np.cos(a) + (yy - y) * np.sin(a), (yy - y) * np.cos(a) - (xx - x) * np.sin(a)
        round_ = what in (STONES, FUNGI)
        far = (p / size) ** 2 + (q / (size * 0.75)) ** 2 if round_ else np.abs(p / (size * 1.25)) + np.abs(q / (size * 0.7))
        one = far < 1
        if x < 3 or y < 3 or x > w - 3 or y > h - 3 or not one.any():
            continue
        c = np.array(LITTER[what][rnd.integers(len(LITTER[what]))], dtype=np.float32) * rnd.uniform(0.85, 1.12)
        if what == FUNGI:
            stem = (np.abs(xx - x) < 1) & (yy > y) & (yy < y + size + 2.5)
            rgb[stem], solid[stem] = (c * 0.7).astype(np.uint8), True
        low = np.roll(one, 1, 0)                           # its own shadow, one pixel under it; a stone has its outline
        if round_:
            low = low | np.roll(one, -1, 0) | np.roll(one, 1, 1) | np.roll(one, -1, 1)
        low &= ~one
        rgb[low], solid[low] = (c * (0.6 if what == MOSS else 0.42)).astype(np.uint8), True
        rgb[one], solid[one] = np.clip(c, 0, 255).astype(np.uint8), True
        lit = one & ((xx - x) + (yy - y) < -size * (0.2 if round_ else 0.35))
        rgb[lit] = np.clip(c * 1.28, 0, 255).astype(np.uint8)
    return rgb, solid


def build_prop(name):
    what, width, kind = SPEC[name][:3]
    more = SPEC[name][3] if len(SPEC[name]) > 3 else {}
    if kind == "litter":
        rgb, solid = litter(name, what, width)
    else:
        cut = water_blob(name, width) if kind == "water" else cut_out(Image.open(raw_path(name)))
        if cut is None:
            return None
        if kind == "gate" and cut.height > GATE_TALL * cut.width:    # a gate's variants: about one height (its bottom kept)
            cut = cut.crop((0, cut.height - round(GATE_TALL * cut.width), cut.width, cut.height))
        if "cut" in more:                                  # a shrub's trunk: its bottom share goes, the leaves sit on the ground
            cut = cut.crop((0, 0, cut.width, round(cut.height * (1 - more["cut"]))))
        rgb, solid = scale_to(cut, width - 2)
    if kind == "water":                                  # still water: its own colours, no outline, the edge fades into the ground
        soft = Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.6))
        alpha = np.round(np.asarray(soft) / 255.0 * 4) * 51 * solid                     # 4 steps: chunky, not a blur
    elif kind == "litter":
        rgb, alpha = to_palette(rgb), solid * 255
    else:
        rgb, solid = outline(to_palette(rgb, solid, GLOW.get(name), LAND_TINT.get(land_of(name), (1, 1, 1))), solid)
        alpha = solid * 255
        if kind == "wading":
            alpha[-4:] = alpha[-4:] * np.array([[0.8], [0.6], [0.4], [0.2]])
    h, w = solid.shape
    sprite = Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8))
    foot = [round(v * (w, h)[k % 2]) for k, v in enumerate(more["foot"])] if "foot" in more else foot_of(kind, w, h)
    pad = 0
    if kind not in ("flat", "water", "litter", "wading"):          # the same soft contact shadow under everything that stands
        sw = foot[2] + 8 if kind != "tree" else round(w * 0.6)
        sh = max(6, min(18, round(sw * 0.3)))
        pad = sh // 2
        canvas = Image.new("RGBA", (w, h + pad), (0, 0, 0, 0))
        shadow = Image.new("RGBA", (w, h + pad), (0, 0, 0, 0))
        ImageDraw.Draw(shadow).ellipse([(w - sw) // 2, h - sh // 2 - 1, (w + sw) // 2, h + pad - 1], fill=SHADOW)
        canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(1.2)))
        canvas.alpha_composite(sprite)
        sprite = canvas
    os.makedirs(os.path.join(SET, "props"), exist_ok=True)
    sprite.save(os.path.join(SET, "props", name + ".png"))
    meta = {"name": name, "size": [w, h + pad], "placeholder": False, "keep": False,
            "front": round(h * more.get("front", 0)), "lights": lights_of(rgb, solid, name), "foot": foot,
            "anchor": [w // 2, h], "base": h}
    with open(os.path.join(SET, "props", name + ".json"), "w") as f:
        json.dump(meta, f, indent=1)
    return meta


# ---------------------------------------------------------------- grounds: raw -> seamless, calm


def seamless(a):
    """Cross-fades the picture with itself moved half way, so its edges join."""
    h, w = a.shape[:2]
    moved = np.roll(a, (h // 2, w // 2), axis=(0, 1))
    ramp = lambda n: np.clip((1 - np.abs(np.linspace(-1, 1, n))) * 3.0, 0, 1)      # noqa: E731
    m = np.minimum.outer(ramp(h), ramp(w))[..., None]
    return a * m + moved * (1 - m)


def build_ground(name):
    what, colour, keep, _ = GROUNDS[name]
    made = []
    for k, f in enumerate(ground_files(name)):
        if not os.path.exists(raw_path(f)):
            continue
        a = np.asarray(Image.open(raw_path(f)).convert("RGB").resize((256, 256), Image.LANCZOS)).astype(np.float32)
        a = seamless(a)
        colour = np.array(colour, dtype=np.float32)
        colour = colour.mean() + (colour - colour.mean()) * GROUND_SAT                  # muted: moody through colour, not darkness
        a = colour * VARIANT_LIGHT[k] + (a - a.mean(axis=(0, 1))) * keep                # its colour, calm
        a = np.round(np.clip(a, 0, 255) / 6.0) * 6.0                                    # a few flat steps: pixel art, not a photo
        os.makedirs(os.path.join(SET, "ground"), exist_ok=True)
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(SET, "ground", f + ".png"))
        made.append(f)
    return made


def cmd_build(names):
    for name in names:
        if name in GROUNDS:
            print("%-18s ground: %s" % (name, " ".join(build_ground(name)) or "no raw picture"))
        elif os.path.exists(raw_path(name)) or SPEC[name][2] in DRAWN:
            m = build_prop(name)
            print("%-18s %s" % (name, "%dx%d foot %s lights %d" % (*m["size"], m["foot"], len(m["lights"])) if m else "nothing cut out"))
        else:
            print("%-18s no raw picture" % name)


# ---------------------------------------------------------------- look at it


def cmd_sheet(land, dst):
    """Every prop of one land on that land's first ground, at 2x. The ground is shown at 3/4 brightness: about how
    it reads in the game next to the props (the ground textures are lifted for the dusk tint, see GROUNDS)."""
    ground = next(g for g in GROUNDS if land_of(g) == land)
    grass = Image.open(os.path.join(SET, "ground", ground + ".png")).convert("RGB").point(lambda v: v * 3 // 4).convert("RGBA")
    names = [n for n in SPEC if land_of(n) == land and os.path.exists(os.path.join(SET, "props", n + ".png"))]
    pics = [(n, Image.open(os.path.join(SET, "props", n + ".png")).convert("RGBA")) for n in names]
    rows, x = [[]], 0
    for n, pic in sorted(pics, key=lambda p: -p[1].height):              # shelves: tall ones first
        w = max(pic.width, 44) + 12
        if x + w > 960:
            rows.append([])
            x = 0
        rows[-1].append((n, pic, x + (w - pic.width) // 2))
        x += w
    tall = [max(p.height for _, p, _ in r) + 18 for r in rows]
    sheet = Image.new("RGBA", (960, sum(tall)))
    for y in range(0, sheet.height, 256):
        for x in range(0, sheet.width, 256):
            sheet.paste(grass, (x, y))
    notes, y = [], 0
    for r, t in zip(rows, tall):
        for n, pic, x in r:
            sheet.alpha_composite(pic, (x, y + t - 10 - pic.height))
            notes.append((x, y + t - 8, n[len(land) + 1:] if land != HOME else n))
        y += t
    sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
    d = ImageDraw.Draw(sheet)
    for x, y, n in notes:
        d.text((x * 2, y * 2), n, fill=(255, 255, 255))
    sheet.convert("RGB").save(dst)
    print(dst)


def cmd_install(dst):
    for kind in ("props", "ground"):
        os.makedirs(os.path.join(dst, "realm", kind), exist_ok=True)
        for f in glob.glob(os.path.join(SET, kind, "*")):
            shutil.copy(f, os.path.join(dst, "realm", kind))
    print("copied the set into", os.path.join(dst, "realm"))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("cmd", choices=["paint", "build", "sheet", "install"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--redo", action="store_true")
    a = ap.parse_args(argv)
    if a.cmd == "install":
        return cmd_install(a.names[0])
    lands = [HOME] + list(LANDS)
    if a.cmd == "sheet":
        land = next((n for n in a.names if n in lands), HOME)
        return cmd_sheet(land, next((n for n in a.names if n not in lands), os.path.join(OUT, land + "_props.png")))
    names = []
    for n in a.names or lands:                            # a land's name = all its rows
        names += [k for k in list(GROUNDS) + list(SPEC) if land_of(k) == n] if n in lands else [n]
    unknown = [n for n in names if n not in SPEC and n not in GROUNDS]
    if unknown:
        sys.exit("not in the size table: " + " ".join(unknown))
    (cmd_paint(names, a.seed, a.redo) if a.cmd == "paint" else cmd_build(names))


if __name__ == "__main__":
    main()
