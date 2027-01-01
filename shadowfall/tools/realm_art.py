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
import random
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
    "drowned_mere": "Mood: a drowned city under a still black lake, cold mist, rotting piers and bell towers standing out "
        "of the water, silent and sorrowful.",
    "shadowgate": "Mood: a silent black island where the Shadow King's gate stands, ancient rune stones and watching "
        "statues, cold starlight, dread and awe.",
    "wintermarch": "Mood: a hard bright frozen north, wind-scoured snow, blue ice and black pines, clear cold air, "
        "austere and merciless.",
    "cinder_wastes": "Mood: a burned land of ash and old fire, black basalt, dead forests and the bones of a great beast, "
        "hot wind, ruin and smouldering anger.",
    "mirefen": "Mood: a drowned fog-bound fen of dark pools, leaning dead trees and rotten boardwalks, uneasy and "
        "watchful, olive and rot-brown.",
    "umbral_reach": "Mood: the land with no dawn, a pale ash-grey mirror of the realm under a violet twilight, bone-white "
        "dead trees, broken royal ruins, grief and menace.",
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
RUBBLE_WIDE = ("A long low rockfall seen from the front, four times as wide as it is tall: one continuous heap of collapsed masonry, big "
               "cracked angular grey-brown boulders and broken slabs of very different sizes, highest in the middle, sloping "
               "down to small stones at both ends, dust and moss.")
RUBBLE_TALL = ("A tall solid stack of big cracked angular grey-brown boulders and broken masonry slabs of very different sizes, packed "
               "tight against each other and filling the whole narrow column from top to bottom, no earth, no path, no gaps "
               "between them, uneven sides, deep shadows between the stones, dust and moss.")
IVY = ("A steep cracked grey-brown rock face, a blocky upright mass a little taller than wide, overgrown with hanging "
       "ivy in dull olive green and bare brown vines, ragged edges.")
# kind "litter": loose small things, drawn by litter() (the model lays them in a ring, a ball or a coin)
LEAVES, STONES, MOSS, FUNGI = "leaves", "stones", "moss", "fungi"
TRACKS, ASH, CINDERS, LILY, SNOW, LAVA = "tracks", "ash", "cinders", "lily", "snow", "lava"
FERN = ("A big bushy fern plant seen from the side: many long arching feathery green fronds with rows of tiny "
        "leaflets, drooping outwards.")
PUDDLE = "drawn by code"      # kind "water": the model paints a round pool with a mud rim (an egg in the game), so water_blob() draws it
SEEDS = {"weepingwold_ferns": 35, "weepingwold_ferns_2": 49, "hearth_fire": 60}                    # name: its own seed. Else --seed, + 14 for a <name>_2, + 28 for a <name>_3 (seed_of)

# name: (what, width px, kind[, {"foot": [x, y, w, h] as shares of the picture, "front": share of the height,
# "cut": the share cut off at the bottom, "turn": degrees, "raw": another row's picture, "unlit": its glow gone cold,
# "ring": a round thing: its foot is an oval and its shadow follows it, "height": px (else in proportion), "paint": the raw picture's [w, h]}]).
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
    "hearth_fire": (
        "A big old village bonfire: a ragged ring of rough natural unhewn field boulders of different sizes laid on the ground, "
        "lumpy, soot-stained, not cut, not bricks, no mortar, no wall. The ring is a wide flat oval. It is heaped full of thick "
        "charred logs and glowing embers, and a huge broad roaring orange bonfire fills the ring from side to side, many ragged "
        "tongues of flame, taller than the ring is wide.", 92, "block", {"foot": [0.011, 0.295, 0.978, 0.705], "ring": True}),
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
    "grave_2": (
        "A small old weathered wooden grave board: one single upright plank with a rounded top, split and "
        "leaning, a worn carved line, moss at its foot.", 20, "block"),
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
    # the land borders (RealmBorders): pieces that stand side by side as one wall, and the gorge
    "weepingwold_wall_1": (
        "A very tall narrow ancient forest tree, a straight thick dark mossy trunk, a narrow dense crown of muted deep olive leaves that starts halfway up, its foot packed with dark ferns, brambles and roots so nobody could pass.", 66, "wall"),
    "weepingwold_wall_2": (
        "A very tall narrow old fir tree, ragged dense drooping muted grey-green branches from top to bottom, a dark mossy trunk, a broken top, its foot packed with dark ferns, brambles and roots so nobody could pass.", 62, "wall"),
    "weepingwold_wall_3": (
        "A huge tall ancient oak tree, a massive gnarled mossy trunk, a dense heavy dark olive crown with a ragged outline, its foot packed with dark ferns, brambles and roots so nobody could pass.", 100, "wall"),
    "weepingwold_wall_4": (
        "A huge tall twisted old beech tree, a massive crooked mossy grey trunk that forks low, a dense ragged crown of muted brown-green leaves, its foot packed with dark ferns, brambles and roots so nobody could pass.", 96, "wall"),
    "weepingwold_wall_5": (
        "Two giant ancient trees grown tightly together, their mossy trunks side by side and black dark between them, one shared dense ragged dark olive crown, one side taller than the other, its foot packed with dark ferns, brambles and roots so nobody could pass.", 128, "wall"),
    "weepingwold_wall_6": (
        "Three tall old trees standing tightly packed in a clump, trunks close together with black darkness between them, dense ragged crowns of different heights in muted olive and grey-green, its foot packed with dark ferns, brambles and roots so nobody could pass.", 132, "wall"),
    "weepingwold_wall_low_1": (
        "A thick broken old tree trunk, snapped off high up, wrapped in ivy and moss, with young leafy shoots, its foot buried in brambles.", 56, "wall"),
    "weepingwold_wall_low_2": (
        "A dense tall tangle of young trees and holly grown together, dark muted green leaves, thin dark trunks, brambles at the foot.", 68, "wall"),
    "weepingwold_wall_brush_1": (
        "A low wide dense thicket of brambles, ferns and twisted roots, dark muted green and brown, a ragged outline.", 72, "wall"),
    "weepingwold_wall_brush_2": (
        "A low wide mass of thick twisted mossy tree roots with dark ferns growing between them.", 66, "wall"),
    "mirefen_gorge_1": (
        "A long wide stretch of a high broken cliff seen straight from the front, filling the picture from the left edge to the right edge: dark wet grey-brown rock. Its skyline is very uneven, one tall broken tooth left of the middle, a deep notch to the right of it, then low broken steps. Big rough buttresses stick out towards us at uneven distances with black clefts between them, slabs hang half broken off, heaps of fallen blocks of very different sizes lie along the foot. Strong light on the tops, the lower half in deep shadow. Only bare rock with a little dull moss, no water, no trees, no cave, no buildings, no bricks.", 300, "cliff", {"paint": (1280, 512), "height": 138, "level": 0.85}),
    "mirefen_gorge_2": (
        "A long wide stretch of a high broken cliff seen straight from the front, filling the picture from the left edge to the right edge: dark wet grey-brown rock. Its skyline is very uneven, low on the left, climbing in rough steps to a high leaning crag at the right. Big rough buttresses stick out towards us at uneven distances with black clefts between them, slabs hang half broken off, heaps of fallen blocks of very different sizes lie along the foot. Strong light on the tops, the lower half in deep shadow. Only bare rock with a little dull moss, no water, no trees, no cave, no buildings, no bricks.", 260, "cliff", {"paint": (1280, 512), "height": 140, "level": 0.86}),
    "mirefen_gorge_3": (
        "A long wide stretch of a high broken cliff seen straight from the front, filling the picture from the left edge to the right edge: dark wet grey-brown rock. Its skyline is very uneven, a wide high block in the middle, torn down on both sides, a split pinnacle near the left end. Big rough buttresses stick out towards us at uneven distances with black clefts between them, slabs hang half broken off, heaps of fallen blocks of very different sizes lie along the foot. Strong light on the tops, the lower half in deep shadow. Only bare rock with a little dull moss, no water, no trees, no cave, no buildings, no bricks.", 336, "cliff", {"paint": (1280, 512), "height": 140, "level": 0.84}),
    "mirefen_gorge_4": (
        "A craggy steep rock mass seen from the front, very wide at the foot and narrow at the top, a jagged broken peak left of the middle, a lower shoulder on the right, blocks fallen at its foot. Dark wet grey-brown rock with deep cracks, a little dull moss, strong light on the top left side, the lower half in deep shadow. Only bare rock, no water, no trees, no cave, no face, no buildings.", 92, "cliff", {"height": 124}),
    "mirefen_gorge_5": (
        "A narrow rough cliff buttress of three broken upright rock columns of different heights leaning together, seen from the front, flat broken tops, big fallen blocks at its foot. Dark wet grey-brown rock with deep cracks, a little dull moss, strong light on the top left side, the lower half in deep shadow. Only bare rock, no water, no trees, no cave, no face, no buildings.", 76, "cliff", {"height": 122}),
    "mirefen_gorge_block_1": (
        "One big angular fallen block of rock with two small broken blocks leaning on it. Dark wet grey-brown rock with deep cracks, a little dull moss, strong light on the top left side, the lower half in deep shadow. Only bare rock, no water, no trees, no cave, no face, no buildings.", 50, "cliff", {"height": 34}),
    "mirefen_gorge_block_2": (
        "One big angular fallen block of rock with two small broken blocks leaning on it. Dark wet grey-brown rock with deep cracks, a little dull moss, strong light on the top left side, the lower half in deep shadow. Only bare rock, no water, no trees, no cave, no face, no buildings.", 30, "cliff", {"height": 20, "raw": "mirefen_gorge_block_1"}),
    "mirefen_gorge_bank": (
        "A low wide tangle of thick wet black-brown roots gripping a few flat stones, dull moss.", 70, "cliff", {"paint": (768, 384), "height": 20}),
    "mirefen_gorge_bridge": (
        "A wide old wooden footbridge seen from directly above, like a map. Long heavy weathered grey-brown planks lie horizontally, each plank reaching from the left edge to the right edge, stacked like the rungs of a ladder from top to bottom, dark thin gaps between them, a few cracked and mossy boards, iron nails. One thick vertical log railing with posts runs along the left edge and one along the right edge. The top and bottom edges are open. No water.", 208, "flat", {"paint": (768, 384), "height": 102}),
    "mirefen_gorge_bridge_7": (
        "A wide old wooden footbridge seen from directly above, like a map. Long heavy weathered grey-brown planks lie horizontally, each plank reaching from the left edge to the right edge, stacked like the rungs of a ladder from top to bottom, dark thin gaps between them, a few cracked and mossy boards, iron nails. One thick vertical log railing with posts runs along the left edge and one along the right edge. The top and bottom edges are open. No water.", 240, "flat", {"paint": (768, 384), "height": 102, "raw": "mirefen_gorge_bridge"}),
    # the highland's edge (Hollowcrown): crags one behind the other, and the bluffs over the lake
    "hollowcrown_ridge_1": (
        "One huge steep craggy rock peak, a broad broken mass with one high jagged top left of the middle and a lower shoulder on the right. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow, no buildings, no bricks.", 94, "wall", {"height": 142}),
    "hollowcrown_ridge_2": (
        "One tall narrow jagged rock spire, leaning a little to the right, with a broken notched top. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow, no buildings, no bricks.", 68, "wall", {"height": 138}),
    "hollowcrown_ridge_3": (
        "A short stretch of sheer broken cliff seen flat from the front, wider than tall, upright rock columns of uneven heights side by side, the highest at the right, one deep black cleft. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow, no buildings, no bricks.", 84, "wall", {"height": 126}),
    "hollowcrown_ridge_4": (
        "One wide massive craggy mountain rock with a ragged skyline: one high jagged peak far on the right, a much lower broken shoulder on the left, a steep gully between. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow, no buildings, no bricks.", 102, "wall", {"height": 154}),
    "hollowcrown_ridge_5": (
        "One steep rugged crag of natural rock, a high ragged top on the left falling in rough uneven ledges to the right, deep upright clefts. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow, no buildings, no bricks.", 92, "wall", {"height": 120}),
    "hollowcrown_ridge_low": (
        "A short stretch of low broken cliff seen flat from the front, upright rock columns of uneven heights, a heap of fallen blocks at the left. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow, no buildings, no bricks.", 80, "wall", {"height": 106}),
    "hollowcrown_ridge_ruin": (
        "One steep craggy rock mass with the torn broken end of an ancient fortress wall standing on its top, a few courses of big worn stone blocks, half fallen, no windows, no door. Old weathered pale grey-brown limestone in broken layers, deep dark upright cracks, ledges with a little dull dry grass, strong light on the top left side, deep shadow on the right side and low down, fallen blocks at the foot. Only bare rock, no water, no trees, no cave, no face, no snow.", 96, "wall", {"height": 142}),
    "hollowcrown_bluff_1": (
        "A long wide stretch of a high steep bluff seen straight from the front, filling the picture from the left edge to the right edge: wet streaked grey-brown limestone in broken layers. Its skyline is very uneven, one high broken headland left of the middle, a deep notch right of it. Big rough buttresses stick out at uneven distances with black wet clefts between them, dark wet stains and dull moss run down the rock, fallen blocks of very different sizes lie along the foot. Strong light on the tops, deep shadow low down. Only bare rock, no water, no trees, no cave, no buildings, no bricks.", 290, "wall", {"paint": (1152, 512), "height": 148, "level": 0.76}),
    "hollowcrown_bluff_2": (
        "A long wide stretch of a high steep bluff seen straight from the front, filling the picture from the left edge to the right edge: wet streaked grey-brown limestone in broken layers. Its skyline is very uneven, low on the left, climbing in rough steps to a high leaning crag at the right end. Big rough buttresses stick out at uneven distances with black wet clefts between them, dark wet stains and dull moss run down the rock, fallen blocks of very different sizes lie along the foot. Strong light on the tops, deep shadow low down. Only bare rock, no water, no trees, no cave, no buildings, no bricks.", 236, "wall", {"paint": (1152, 512), "height": 142, "level": 0.76}),
    "hollowcrown_bluff_3": (
        "A long wide stretch of a high steep bluff seen straight from the front, filling the picture from the left edge to the right edge: wet streaked grey-brown limestone in broken layers. Its skyline is very uneven, a wide high block in the middle, torn down on both sides. Big rough buttresses stick out at uneven distances with black wet clefts between them, dark wet stains and dull moss run down the rock, fallen blocks of very different sizes lie along the foot. Strong light on the tops, deep shadow low down. Only bare rock, no water, no trees, no cave, no buildings, no bricks.", 320, "wall", {"paint": (1152, 512), "height": 150, "level": 0.76}),
    # the lake shore (Drowned Mere / Emberhold): drowned willows and the broken flood wall
    "drowned_mere_willow_1": (
        "A huge old half dead weeping willow tree, a thick leaning split trunk, long thin trailing dull grey-green branches hanging almost to the ground. Dark wet grey-brown bark stained by high water, its foot hidden in a dense tangle of roots, dead reeds and sedge so nobody could pass.", 132, "wall", {"height": 150}),
    "drowned_mere_willow_2": (
        "A tall drowned dead willow tree, a thick hollow-looking trunk broken at the top, a few long bare hanging branches with grey moss. Dark wet grey-brown bark stained by high water, its foot hidden in a dense tangle of roots, dead reeds and sedge so nobody could pass.", 92, "wall", {"height": 140}),
    "drowned_mere_willow_3": (
        "Two old weeping willow trees grown tightly together, one much taller, a dense ragged curtain of long trailing muted olive branches. Dark wet grey-brown bark stained by high water, its foot hidden in a dense tangle of roots, dead reeds and sedge so nobody could pass.", 138, "wall", {"height": 160}),
    "drowned_mere_floodwall_1": (
        "The torn broken end of a very high ancient flood wall of big dark wet stone blocks, the left side stands high, the right side has fallen in steps. Green-black water stains and hanging weed on its lower half, a heap of fallen blocks and reeds at its foot. No windows, no door, no arch.", 104, "wall", {"height": 128}),
    "drowned_mere_floodwall_2": (
        "One lone high broken pier of an ancient flood wall, big dark wet stone blocks, leaning a little, its top torn off jagged. Green-black water stains and hanging weed on its lower half, a heap of fallen blocks and reeds at its foot. No windows, no door, no arch.", 72, "wall", {"height": 122}),
    # what shuts a road through a border that runs north-south: one rockslide, one breach, one thicket
    "hollowcrown_slide_1": (
        "One enormous fallen crag of rock lying tilted and broken in two, its flat side leaning up, big angular boulders heaped against its foot. Old weathered pale grey-brown limestone with deep dark cracks, strong light on the top left side, deep shadow low down. Hanging dull olive ivy and bare brown vines climb over it. Seen straight from the front. Only bare rock, no water, no trees, no cave, no face, no buildings, no bricks.", 104, "wall", {"height": 112}),
    "hollowcrown_slide_2": (
        "A big rockslide heap seen from the front, huge cracked angular boulders and leaning slabs of very different sizes piled into one mound, highest left of the middle, small stones at the foot. Old weathered pale grey-brown limestone with deep dark cracks, strong light on the top left side, deep shadow low down. Hanging dull olive ivy and bare brown vines climb over it. Seen straight from the front. Only bare rock, no water, no trees, no cave, no face, no buildings, no bricks.", 112, "wall", {"height": 106}),
    "hollowcrown_slide_3": (
        "One huge leaning broken slab of rock standing up out of a heap of big angular boulders, highest at the right, sloping down to the left. Old weathered pale grey-brown limestone with deep dark cracks, strong light on the top left side, deep shadow low down. Hanging dull olive ivy and bare brown vines climb over it. Seen straight from the front. Only bare rock, no water, no trees, no cave, no face, no buildings, no bricks.", 100, "wall", {"height": 118}),
    "drowned_mere_breach_1": (
        "A massive high leaning chunk of an old flood wall, many courses of big square stone blocks, its right half broken away in big steps, a heap of fallen square blocks along its whole foot. Solid, not round, not hollow, no tower. Big dark wet stone blocks with green-black water stains, hanging weed, dead reeds and tall sedge at the foot. Nobody could pass. No windows, no door, no water.", 108, "wall", {"height": 112}),
    "drowned_mere_breach_2": (
        "A high heap of big square stone blocks fallen from an old flood wall, leaning on each other at all angles, a splintered black wooden pile sticking up, thick reeds growing between them. Big dark wet stone blocks with green-black water stains, hanging weed, dead reeds and tall sedge at the foot. Nobody could pass. No windows, no door, no water.", 104, "wall", {"height": 106}),
    "drowned_mere_breach_3": (
        "A leaning torn piece of an old high flood wall, cracked through the middle and tilted to the right, a heap of big fallen blocks at its right side, reeds in the cracks. Big dark wet stone blocks with green-black water stains, hanging weed, dead reeds and tall sedge at the foot. Nobody could pass. No windows, no door, no water.", 100, "wall", {"height": 114}),
    "mirefen_thicket_1": (
        "A huge high wall-like thicket of giant thorny brambles, canes arching up and crossing, highest at the left. Dull violet-grey canes as thick as an arm with long thorns and paler lilac tips, black dark inside, ragged spiky top, nobody could pass. No flowers, no leaves, no ball.", 104, "wall", {"height": 110}),
    "mirefen_thicket_2": (
        "A wide high hedge of giant wild brambles, as wide as it is tall, long thick thorny canes growing straight up from the ground side by side and arching over at the top, tangled densely. Dull violet-grey canes as thick as an arm with long thorns and paler lilac tips, black dark inside, ragged spiky top, nobody could pass. No flowers, no leaves, no ball.", 110, "wall", {"height": 108}),
    # the chest under the highland's cliff: a lower face
    "hollowcrown_bluff_low": (
        "A long wide stretch of a steep broken cliff seen straight from the front, filling the picture from the left edge to the right edge: weathered grey-brown limestone in broken layers, its foot and its two ends straight and upright, a torn uneven skyline of split blocks, no stairs, black clefts between buttresses, fallen blocks along the foot. Seen straight from the front. Only bare rock, no water, no trees, no cave, no face, no buildings, no bricks.", 250, "wall", {"paint": (1152, 512), "level": 0.95, "height": 114}),
    # Hollowcrown / Wintermarch: a narrow gorge, its river falls south towards the lake in steps; and the ice cliffs over the lake
    "wintermarch_gorge_1": (
        "A narrow mountain gorge seen from the front: a high white waterfall of meltwater plunges down a dark cleft between two high steep rock shoulders that frame it on the left and on the right, the left shoulder a little higher, both with broken jagged crags on top and a ragged outline of rock teeth on their outer sides. The water foams over dark blocks at the foot. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 118, "wall", {"ragged": 13, "height": 136}),
    "wintermarch_gorge_2": (
        "A narrow mountain gorge seen from the front: a half frozen waterfall, thick blue-grey ice columns with one dark running stream in the middle, between two high steep rock shoulders that frame it on the left and on the right, jagged crags with a ragged outline of rock teeth on their outer sides. The left shoulder is much higher. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 112, "wall", {"ragged": 13, "height": 142}),
    "wintermarch_gorge_3": (
        "A narrow mountain gorge seen from the front: a torrent of white meltwater breaks over two black rock steps between two high steep rock shoulders that frame it on the left and on the right, jagged crags with a ragged outline of rock teeth on their outer sides. The right shoulder is much higher. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 116, "wall", {"ragged": 13, "height": 130}),
    "wintermarch_ice_1": (
        "A long wide stretch of a high cliff of ice and rock seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, one high broken headland left of the middle, a deep notch right of it. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 284, "wall", {"paint": (1152, 512), "level": 0.8, "height": 140}),
    "wintermarch_ice_2": (
        "A long wide stretch of a high cliff of ice and rock with one wide frozen waterfall hanging down its middle seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, a wide high block in the middle, torn down on both sides. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 182, "wall", {"part": (0.38, 1.0), "paint": (1152, 512), "level": 0.78, "height": 146}),
    "wintermarch_ice_3": (
        "A long wide stretch of a high cliff of ice and rock seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, low on the left, climbing in rough steps to a high leaning crag at the right end. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot, the foot is one level line. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 236, "wall", {"part": (0.15, 1.0), "paint": (1152, 512), "level": 0.8, "height": 142}),
    "wintermarch_ice_4": (
        "", 152, "wall", {"paint": (1152, 512), "level": 0.84, "height": 136, "raw": "wintermarch_ice_1", "part": (0.0, 0.52)}),
    "wintermarch_crag_1": (
        "One broad steep blocky broken crag with almost upright sides, not a pyramid, a torn crown of several rock teeth: a jagged rock peak with a lower shoulder on the right. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 98, "wall", {"height": 142}),
    "wintermarch_crag_2": (
        "One tall narrow leaning jagged spire of rock and ice with a broken notched top. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 76, "wall", {"height": 136}),
    "wintermarch_crag_3": (
        "One steep rugged mass of split ice blocks and dark rock, high on the left, falling in rough steps to the right. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 96, "wall", {"height": 124}),
    "wintermarch_crag_low": (
        "A short stretch of low broken icy cliff, uneven rock columns, snow on top. Dark blue-grey mountain rock sheathed in thick old pale blue-grey ice, grey snow on the ledges, long icicles, deep dark clefts, strong light on the top left side, deep shadow low down. No trees, no cave, no face, no buildings.", 84, "wall", {"height": 106}),
    # Drowned Mere / Cinder Wastes: old lava that met the water
    "cinder_wastes_basalt_1": (
        "A long wide stretch of a high basalt cliff seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, one high broken headland left of the middle, a deep notch right of it. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 290, "wall", {"paint": (1152, 512), "level": 0.78, "height": 140}),
    "cinder_wastes_basalt_2": (
        "A long wide stretch of a high basalt cliff seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, low on the left, climbing in rough steps to a high leaning crag at the right end. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 240, "wall", {"paint": (1152, 512), "level": 0.78, "height": 144}),
    "cinder_wastes_basalt_3": (
        "A long wide stretch of a high basalt cliff seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, a wide high block in the middle, torn down on both sides. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 316, "wall", {"paint": (1152, 512), "level": 0.78, "height": 146}),
    "cinder_wastes_basalt_4": (
        "", 152, "wall", {"paint": (1152, 512), "level": 0.79, "height": 136, "raw": "cinder_wastes_basalt_2", "part": (0.46, 1.0)}),
    "cinder_wastes_stack_1": (
        "One huge stack of basalt columns, high left of the middle, stepping down to the right like broken organ pipes. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 96, "wall", {"height": 140}),
    "cinder_wastes_stack_2": (
        "One tall narrow leaning bundle of basalt columns with a broken top. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 72, "wall", {"height": 136}),
    "cinder_wastes_stack_3": (
        "A broad solid wall-like mass of tall basalt columns standing tightly shoulder to shoulder, the highest at the right, stepping down to the left, nothing hollow. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 98, "wall", {"height": 128}),
    "cinder_wastes_stack_low": (
        "A short low broken row of basalt columns of uneven heights. Dark charcoal-grey basalt, tightly packed upright six-sided stone columns of very different heights with flat broken tops, deep black gaps, a little grey ash and rust-brown stain, pale edges where the light strikes the tops, broken column pieces at the foot. Only bare rock, no lava, no fire, no water, no trees, no cave, no face, no buildings.", 84, "wall", {"height": 106}),
    # Cinder Wastes / Wintermarch: the range
    "cinder_wastes_range_1": (
        "A long wide stretch of a high mountain wall seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, one high broken headland left of the middle, a deep notch right of it. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Burnt dark red-brown and charcoal mountain rock with deep upright clefts, grey ash on the lower ledges, dirty grey-white snow only on the highest tops, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 300, "wall", {"paint": (1152, 512), "level": 0.76, "height": 152}),
    "cinder_wastes_range_2": (
        "A long wide stretch of a high mountain wall seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, low on the left, climbing in rough steps to a high leaning crag at the right end. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Burnt dark red-brown and charcoal mountain rock with deep upright clefts, grey ash on the lower ledges, dirty grey-white snow only on the highest tops, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 250, "wall", {"paint": (1152, 512), "level": 0.76, "height": 148}),
    "cinder_wastes_range_3": (
        "A long wide stretch of a high mountain wall seen straight from the front, filling the picture from the left edge to the right edge. Its skyline is very uneven, a wide high block in the middle, torn down on both sides. Big rough buttresses stick out at uneven distances, fallen blocks of very different sizes lie along the foot. Burnt dark red-brown and charcoal mountain rock with deep upright clefts, grey ash on the lower ledges, dirty grey-white snow only on the highest tops, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 330, "wall", {"paint": (1152, 512), "level": 0.74, "height": 158}),
    "cinder_wastes_range_4": (
        "", 156, "wall", {"paint": (1152, 512), "level": 0.84, "height": 146, "raw": "cinder_wastes_range_2", "part": (0.44, 1.0)}),
    "cinder_wastes_peak_1": (
        "One massive blocky broken bastion of natural rock, almost as wide at the top as at the foot, its torn flat top stepped like a broken tooth, big split buttresses, fallen blocks at the foot. Not pointed, not a cone. Burnt dark red-brown and charcoal rock with deep upright clefts, grey ash on the lower ledges, a thin crust of dirty grey snow only on the top edges, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 112, "wall", {"height": 168}),
    "cinder_wastes_peak_2": (
        "A bundle of three steep natural rock pillars of very different heights leaning together, blunt broken tops, the highest at the left, fallen blocks at the foot. Not pointed, not a cone. Burnt dark red-brown and charcoal rock with deep upright clefts, grey ash on the lower ledges, a thin crust of dirty grey snow only on the top edges, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 94, "wall", {"height": 158}),
    "cinder_wastes_peak_3": (
        "A broad rugged block of natural rock with almost upright sides, split by one steep black gully, its blunt torn top much higher at the right, heavy ledges, fallen blocks at the foot. Not pointed, not a cone, no peak. Burnt dark red-brown and charcoal rock with deep upright clefts, grey ash on the lower ledges, a thin crust of dirty grey snow only on the top edges, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 116, "wall", {"height": 154}),
    "cinder_wastes_peak_low": (
        "A short stretch of low broken burnt cliff, uneven rock columns. Burnt dark red-brown and charcoal mountain rock with deep upright clefts, grey ash on the lower ledges, dirty grey-white snow only on the highest tops, strong light on the top left side, deep shadow low down. Only bare rock, no lava, no fire, no trees, no cave, no face, no buildings.", 94, "wall", {"height": 120}),
    # Drowned Mere / Mirefen: the drowned forest
    "mirefen_drowned_1": (
        "A huge tall drowned swamp cypress, a massive trunk flaring wide at the foot, a ragged thin crown of dull grey-green. Dark wet grey-brown bark stained black by high water, grey hanging moss, its foot a dense tangle of thick arching roots and dead reeds so nobody could pass. No water.", 106, "wall", {"height": 152}),
    "mirefen_drowned_2": (
        "A tall dead drowned tree, broken at the top, crooked bare branches. Dark wet grey-brown bark stained black by high water, grey hanging moss, its foot a dense tangle of thick arching roots and dead reeds so nobody could pass. No water.", 92, "wall", {"height": 142}),
    "mirefen_drowned_3": (
        "Two tall drowned swamp trees grown tightly together on one mass of roots, one much taller, sparse dull olive leaves. Dark wet grey-brown bark stained black by high water, grey hanging moss, its foot a dense tangle of thick arching roots and dead reeds so nobody could pass. No water.", 122, "wall", {"height": 156}),
    "mirefen_drowned_4": (
        "A whole tall old drowned tree with its complete broken bare crown, the trunk leaning to the left, a high tangled wall of arching roots at its foot. Dark wet grey-brown bark stained black by high water, grey hanging moss, its foot a dense tangle of thick arching roots and dead reeds so nobody could pass. No water.", 118, "wall", {"height": 138}),
    "mirefen_drowned_low": (
        "A high broken drowned tree stump wrapped in roots, splintered top, young grey shoots. Dark wet grey-brown bark stained black by high water, grey hanging moss, its foot a dense tangle of thick arching roots and dead reeds so nobody could pass. No water.", 78, "wall", {"height": 106}),
    # Cinder Wastes / Mirefen: burnt trees over cooled lava
    "cinder_wastes_burnt_1": (
        "A huge tall burnt dead oak, a massive split charred trunk, thick bare broken branches. Charred black and ash-grey bark, split and peeling, a few dull rust-brown embers of colour but no fire, no leaves, its foot packed with fallen burnt branches and lumps of cooled black lava rock so nobody could pass.", 108, "wall", {"height": 148}),
    "cinder_wastes_burnt_2": (
        "A tall narrow burnt dead tree, a charred pointed trunk with short broken branch stumps. Charred black and ash-grey bark, split and peeling, a few dull rust-brown embers of colour but no fire, no leaves, its foot packed with fallen burnt branches and lumps of cooled black lava rock so nobody could pass.", 72, "wall", {"height": 144}),
    "cinder_wastes_burnt_3": (
        "Two tall burnt dead trees leaning against each other, bare twisted black branches. Charred black and ash-grey bark, split and peeling, a few dull rust-brown embers of colour but no fire, no leaves, its foot packed with fallen burnt branches and lumps of cooled black lava rock so nobody could pass.", 112, "wall", {"height": 140}),
    "cinder_wastes_burnt_low": (
        "A high splintered burnt tree stump among lumps of cooled black lava rock. Charred black and ash-grey bark, split and peeling, a few dull rust-brown embers of colour but no fire, no leaves, its foot packed with fallen burnt branches and lumps of cooled black lava rock so nobody could pass.", 76, "wall", {"height": 104}),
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
        "A tall thin weathered wooden spear-like pole leaning over to one side, a torn tattered faded dark red "
        "flag flying from its upper part to the right side only, ripped into long strips, a worn dull gold "
        "crown painted on the cloth, a single slanted pole, no crossbar.", 52, "post"),
    "hollowcrown_banner_2": (
        "A broken old wooden banner pole leaning far over to one side, snapped at the top, one long torn faded "
        "dark red cloth hanging down from its tip, a single slanted pole.", 40, "post"),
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
        "An old rusted sword lying flat on the ground at a slant, its blade snapped in two pieces, notched, "
        "seen from above.", 30, "flat", {"turn": 68}),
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
    "rubble_heap_wide": (RUBBLE_WIDE, 236, "gate", {'height': 64, 'paint': (1280, 512)}),
    "rubble_heap_wide_5": (RUBBLE_WIDE, 174, "gate", {'height': 60, 'raw': 'rubble_heap_wide'}),
    "rubble_heap_tall": (RUBBLE_TALL, 56, "gate", {'height': 250, 'paint': (384, 1280)}),
    "rubble_heap_tall_5": (RUBBLE_TALL, 54, "gate", {'height': 186, 'raw': 'rubble_heap_tall'}),

    # ---- the Drowned Mere: a drowned city (accent pale cold light)
    "drowned_mere_lighthouse": (
        "A tall leaning old round stone lighthouse, cracked and stained with green weed at its foot, a rusted "
        "iron gallery, its glass lamp room at the top glowing pale cold blue-white, a broken door.", 112, "house"),
    "drowned_mere_stilt_house": (
        "A fisher's shack of grey weathered planks standing on tall crooked wooden stilts, a sagging reed "
        "roof, a ladder, nets hanging, one window glowing warm amber.", 112, "house"),
    "drowned_mere_stilt_house_2": (
        "An abandoned fisher's shack of grey rotten planks on tall crooked wooden stilts, the reed roof fallen "
        "in, dark empty window, hanging boards.", 104, "house"),
    "drowned_mere_dock": (
        "A straight section of an old rotting wooden pier seen from directly above, a flat rectangle of grey "
        "weathered planks side by side, two mooring posts at one end.", 56, "flat"),
    "drowned_mere_dock_2": (
        "A straight section of an old rotting wooden pier seen from directly above, a flat rectangle of grey "
        "weathered planks side by side, some gaps, a rope.", 56, "flat"),
    "drowned_mere_dock_3": (
        "A broken end of an old rotting wooden pier seen from directly above, grey weathered planks, half of "
        "them missing or snapped, dark gaps.", 56, "flat"),
    "drowned_mere_sunken_spire": (
        "The pointed top of a drowned old stone bell tower rising out of water, a broken slate roof, an arched "
        "opening with a green bronze bell inside, dark green weed at the bottom edge.", 60, "wading", {'cut': 0.1}),
    "drowned_mere_sunken_spire_2": (
        "The broken roofless top of a drowned old round stone tower rising out of water, jagged wall, an empty "
        "arched window, dark green weed at the bottom edge.", 60, "wading", {'cut': 0.3}),
    "drowned_mere_sunken_spire_3": (
        "The top of a drowned old stone house rising out of water: only a tilted pointed gable wall with a "
        "dark window and a leaning chimney, dark green weed at the bottom edge.", 64, "wading", {'cut': 0.38}),
    "drowned_mere_drowned_statue": (
        "A weathered cracked grey stone statue of an old bearded fisherman in a hat and coat, one hand on a "
        "broken oar, seen only from the waist up, green stains and hanging weed.", 42, "wading"),
    "drowned_mere_drowned_statue_2": (
        "A weathered broken grey stone statue of a crowned king, half of the head and one arm missing, seen "
        "only from the waist up, green stains and hanging weed.", 40, "wading"),
    "drowned_mere_sea_crag": (
        "A low jagged dark grey wet rock, barnacles and dark green weed at the bottom, wide and uneven.", 72, "wading"),
    "drowned_mere_sea_crag_2": (
        "A low jagged dark grey wet rock, barnacles and dark green weed at the bottom, wide and uneven.", 60, "wading"),
    "drowned_mere_sea_crag_3": (
        "Two sharp dark grey wet rocks side by side, one tall and one low, barnacles and dark green weed at "
        "the bottom.", 56, "wading"),
    "drowned_mere_reeds": (
        "A clump of tall grey-green reeds and a few brown bulrushes, separate thin stems with gaps, only the "
        "plants, seen from the side.", 40, "flat"),
    "drowned_mere_reeds_2": (
        "A clump of tall grey-green reeds and a few brown bulrushes, separate thin stems with gaps, only the "
        "plants, seen from the side.", 34, "flat"),
    "drowned_mere_reeds_3": (
        "A clump of tall grey-green reeds and a few brown bulrushes, separate thin stems with gaps, only the "
        "plants, seen from the side.", 30, "flat"),
    "drowned_mere_boat": (
        "A half-sunk rotting old wooden rowing boat seen from the side, tilted with the bow up, broken planks, "
        "weed.", 64, "wading"),
    "drowned_mere_wreck_mast": (
        "One thick broken wooden ship's mast leaning to the right, a jagged splintered top, old rope wrapped "
        "around it in coils with a loose end hanging down, a small scrap of grey sailcloth caught in the rope, "
        "a single thick slanted post and nothing else.", 36, "wading"),
    "drowned_mere_bell": (
        "One single great old bronze bell lying tilted on its side, dull green with age, a long crack.", 42, "block"),
    "drowned_mere_net_rack": (
        "A rack of three crooked wooden poles with an old torn grey fishing net hanging over it, cork floats.", 52, "block"),
    "drowned_mere_lantern_post": (
        "A crooked wooden mooring post with a rusted iron lantern hanging from a hook, a pale cold blue-white "
        "flame inside.", 20, "post"),
    "drowned_mere_lily": (LILY, 36, "litter"),
    "drowned_mere_lily_2": (LILY, 28, "litter"),
    "drowned_mere_driftwood": (
        "One long twisted pale grey driftwood branch with two short side twigs lying flat, seen from above.", 44, "flat"),
    "drowned_mere_driftwood_2": (
        "One long twisted pale grey driftwood branch with two short side twigs lying flat, seen from above.", 34, "flat"),
    "drowned_mere_rooftops": (
        "The long ridge of a drowned old house roof just above the water, seen from the front, dark grey "
        "slates with many missing, a leaning chimney, weed along the bottom edge.", 108, "wading", {'cut': 0.42}),
    "drowned_mere_buoy": (
        "An old barrel-shaped wooden buoy with rusted iron bands and a small ring on top, tilted, weed at the "
        "bottom.", 18, "wading"),
    "drowned_mere_marsh_tree": (
        "A dead drowned leafless old tree, pale grey twisted trunk and bare branches with hanging grey weed.", 80, "tree"),
    "drowned_mere_marsh_tree_2": (
        "A small leaning dead alder tree, pale grey trunk, a few bare branches, sparse grey-green leaves on "
        "one side.", 62, "tree"),

    # ---- the Shadowgate: the black island (accent violet runes, cold flames)
    "shadowgate_portal_arch": (
        "A huge ancient standing stone archway of slate-grey stone, cracked, two stepped plinths, a column of "
        "simple carved spiral and line marks glowing violet on both pillars, nothing carved on the top. The "
        "opening of the arch is empty: the flat background colour is seen through it.", 176, "house", {'foot': []}),
    "shadowgate_rune_brazier": (
        "A tall black iron brazier on a carved stone foot, big tall cold pale blue-white flames rising high "
        "from its basket.", 30, "post"),
    "shadowgate_rune_brazier_2": (
        "A low wide stone fire bowl on a carved slate-grey stone foot burning with a cold pale blue-white "
        "flame.", 34, "post"),
    "shadowgate_broken_pillar": (
        "A broken slate-grey stone pillar carved with a spiral band of runes, jagged top, cracked.", 38, "block"),
    "shadowgate_broken_pillar_2": (
        "A tall leaning slate-grey stone pillar carved with a spiral band of runes, cracked, chipped.", 36, "block"),
    "shadowgate_broken_pillar_3": (
        "A fallen slate-grey stone pillar carved with runes lying on its side, broken in two.", 64, "block"),
    "shadowgate_watcher_statue": (
        "A tall hooded faceless slate-grey stone figure in a long robe, both hands resting on a sword, "
        "weathered, facing forward, pale lichen.", 46, "block"),
    "shadowgate_watcher_statue_2": (
        "A hooded faceless slate-grey stone statue fallen on its side and broken in two, its hood and its "
        "sword apart, pale lichen.", 74, "block"),
    "shadowgate_black_crag": (
        "A jagged outcrop of slate-black glassy rock, several sharp upright shards, pale edges.", 64, "block"),
    "shadowgate_black_crag_2": (
        "A jagged outcrop of slate-black glassy rock, several sharp upright shards, pale edges.", 56, "block"),
    "shadowgate_black_crag_3": (
        "One tall leaning shard of slate-black glassy rock with a smaller one, pale edges.", 48, "block"),
    "shadowgate_rune_slab": (
        "A flat round old stone slab set in the ground, one carved rune glowing faint violet, cracks, seen "
        "from directly above.", 40, "flat"),
    "shadowgate_rune_slab_2": (
        "A flat broken old stone slab, one carved rune glowing faint violet, cracks, seen from directly above.", 36, "flat"),
    "shadowgate_offering": ("A rusted old sword lying across a cracked clay bowl.", 30, "flat"),
    "shadowgate_dead_thorn": (
        "A small dead leafless thorn shrub, many thin grey twigs with long thorns fanning out from one point "
        "at the bottom, seen from the side, no ground.", 36, "flat"),
    "shadowgate_dead_thorn_2": (
        "A small dead leafless thorn shrub, many thin grey twigs with long thorns fanning out from one point "
        "at the bottom, seen from the side, no ground.", 30, "flat"),
    "shadowgate_chain": (
        "A length of heavy rusted iron chain lying on the ground in a loose curve, one broken link, seen from "
        "above.", 36, "flat"),
    "shadowgate_skull_cairn": ("Three old weathered human skulls stacked on a few dark angular stones.", 32, "block"),
    "shadowgate_dead_grass": (
        "A sparse clump of tall dead pale grey grass blades bending to one side, separate thin blades growing "
        "from one point, only the plants, seen from the side.", 28, "flat"),

    # ---- the Wintermarch: a frozen war-torn north (accent brazier orange)
    "wintermarch_ice_fortress": (
        "A grim old northern fortress of dark stone sheathed in ice, seen from the front: a heavy iron-bound "
        "gate in the middle, two squat towers with broken tops, long icicles, snow on every ledge, narrow "
        "arrow slits glowing warm amber.", 232, "house"),
    "wintermarch_longhouse": (
        "A long low northern hall of dark tarred timber, a steep roof of turf and snow, carved crossed gable "
        "beams, a smoke hole, a door with a hide curtain, slit windows glowing warm amber.", 140, "house"),
    "wintermarch_longhouse_2": (
        "The burned-out shell of a long low northern timber hall, charred walls, bare black roof beams with "
        "snow on them, an empty dark doorway.", 136, "house"),
    "wintermarch_snow_pine": (
        "A tall dark spruce tree, black-green boughs weighed down by thick snow, bare lower trunk.", 70, "tree"),
    "wintermarch_snow_pine_2": (
        "A slim tall dark spruce tree, sparse black-green boughs with snow, bare lower trunk.", 56, "tree"),
    "wintermarch_snow_pine_3": (
        "A dead grey spruce snag with a broken top and short bare branches, a little snow on them.", 46, "tree"),
    "wintermarch_ice_crag": (
        "A jagged outcrop of blue glacier ice and dark rock, sharp edges, snow on top.", 64, "block"),
    "wintermarch_ice_crag_2": (
        "A jagged outcrop of blue glacier ice and dark rock, sharp edges, snow on top.", 56, "block"),
    "wintermarch_ice_crag_3": ("A low dark frozen rock with a cap of snow and hanging icicles.", 50, "block"),
    "wintermarch_snow_drift": (SNOW, 58, "litter"),
    "wintermarch_snow_drift_2": (SNOW, 46, "litter"),
    "wintermarch_snow_drift_3": (SNOW, 38, "litter"),
    "wintermarch_rune_stone": (
        "A tall grey weathered standing stone carved with one long coiling serpent, faint pale blue in the "
        "carved lines, snow on its top.", 38, "block"),
    "wintermarch_rune_stone_2": (
        "A leaning cracked grey standing stone carved with a serpent band of runes, snow on its top.", 36, "block"),
    "wintermarch_brazier": (
        "An iron fire basket on three legs, burning with bright orange and yellow flames, a little snow on its "
        "feet.", 30, "post"),
    "wintermarch_frozen_soldier": (
        "A lone soldier statue-still, frozen on one knee, head bowed, cased in pale ice and snow, a round "
        "shield on his back.", 36, "block"),
    "wintermarch_frozen_soldier_2": (
        "A lone soldier frozen standing upright, leaning on his spear, head bowed, cased in pale ice and snow.", 30, "block"),
    "wintermarch_spear_fence": (
        "Six separate old spears and sharpened wooden stakes standing upright in a loose uneven row, some "
        "leaning, gaps between them to see through, a tattered grey pennant on one.", 60, "fence"),
    "wintermarch_spear_fence_2": (
        "Six separate old spears and sharpened wooden stakes standing upright in a loose uneven row, some "
        "leaning, gaps between them to see through, two of them snapped.", 56, "fence"),
    "wintermarch_sled": (
        "An old wooden sled with curved runners seen from the side, loaded with a tied fur bundle, snow on it.", 60, "block"),
    "wintermarch_bone_pile": (
        "A horned old animal skull and two rib bones lying beside it, weathered ivory grey, seen from above.", 32, "flat"),
    "wintermarch_ice_shards": ("A few sharp pale blue ice shards sticking up in a loose group.", 28, "flat"),
    "wintermarch_ice_shards_2": ("A few sharp pale blue ice shards sticking up in a loose group.", 24, "flat"),
    "wintermarch_frozen_shrub": ("A small leafless frozen shrub, thin dark twigs covered in frost.", 34, "flat"),
    "wintermarch_frozen_shrub_2": (
        "A sparse clump of tall dead straw-coloured grass blades with frost on the tips, seen from the side.", 26, "flat"),
    "wintermarch_tracks": (TRACKS, 40, "litter"),
    "wintermarch_snow_rock": ("A weathered angular dark grey rock with a thick cap of snow.", 44, "block"),

    # ---- the Cinder Wastes: ash, basalt and old fire (accent ember orange)
    "cinder_wastes_forge_temple": (
        "A massive ruined forge hall of soot-black stone seen from the front, a great arched mouth glowing "
        "ember-orange and yellow from the fire inside, two cracked chimneys, a carved anvil sign above, soot "
        "streaks.", 168, "house"),
    "cinder_wastes_wyrm_ribs": (
        "The giant old ivory skeleton of a dead dragon lying along the ground, a wide low side view: on the "
        "left the long horned skull resting flat on the ground, behind it a horizontal spine carried by a row "
        "of eight huge curved rib bones that stand on the ground like arches, cracked weathered bone.", 186, "block", {"foot": [0.02, 0.6, 0.3, 0.38], "turn": -21}),
    "cinder_wastes_charred_tree": (
        "A burned dead tree, a cracked charcoal-grey trunk and a few broken limbs, faint orange embers in a "
        "split.", 68, "tree"),
    "cinder_wastes_charred_tree_2": (
        "A burned dead tree, leaning, a cracked charcoal-grey trunk forked in two, broken limbs, no leaves.", 64, "tree"),
    "cinder_wastes_charred_tree_3": (
        "A burned broken tree stump, tall splintered charcoal-grey trunk with one bare limb.", 44, "tree"),
    "cinder_wastes_obsidian_crag": (
        "A jagged outcrop of black obsidian with sharp glassy facets and dull red-brown reflections.", 64, "block"),
    "cinder_wastes_obsidian_crag_2": (
        "A jagged outcrop of black obsidian with sharp glassy facets and dull red-brown reflections.", 54, "block"),
    "cinder_wastes_obsidian_crag_3": (
        "A low broken basalt column cluster, six-sided dark grey-brown pillars of different heights.", 56, "block"),
    "cinder_wastes_beast_skull": (
        "A huge long narrow dragon-like beast skull with two curved horns, no lower jaw, cracked old ivory "
        "bone, facing forward.", 54, "block"),
    "cinder_wastes_beast_skull_2": (
        "A huge long-jawed beast skull with one broken horn, cracked old ivory bone, seen from the side.", 58, "block"),
    "cinder_wastes_ash_shrine": (
        "A small soot-black stone pillar with a stone bowl of glowing orange embers and flame on top, melted "
        "candle stubs on its ledge.", 36, "block"),
    "cinder_wastes_lava_crack": (LAVA, 62, "litter"),
    "cinder_wastes_lava_crack_2": (LAVA, 48, "litter"),
    "cinder_wastes_lava_crack_3": (LAVA, 38, "litter"),
    "cinder_wastes_burned_house": (
        "The burned shell of a cottage seen from the front: broken charred stone walls, bare black roof beams, "
        "a standing sooty chimney, an empty dark doorway.", 124, "house"),
    "cinder_wastes_burned_house_2": (
        "The burned ruin of a cottage, flat front view: a tall sooty stone chimney standing in the middle of "
        "one low broken charred stone wall, two fallen black roof beams leaning on it.", 110, "house"),
    "cinder_wastes_slag_heap": (
        "A heap of dark grey-brown slag and cinders with a few rusty lumps, uneven.", 50, "block"),
    "cinder_wastes_slag_heap_2": (
        "A heap of dark grey-brown slag and cinders with a few rusty lumps, uneven.", 42, "block"),
    "cinder_wastes_chain_post": ("A tall rusted iron post with a heavy broken chain hanging from its ring.", 20, "post"),
    "cinder_wastes_melted_armour": (
        "A crushed rusted old iron breastplate lying on the ground with one dented round open helmet beside "
        "it, half melted, no visor.", 34, "flat"),
    "cinder_wastes_bones": (
        "A few old animal bones lying flat on the ground: a small horned animal skull and three scattered rib "
        "bones, dull ivory grey, seen from above.", 32, "flat"),
    "cinder_wastes_bones_2": ("Three old curved ivory rib bones sticking up in a row.", 30, "flat"),
    "cinder_wastes_cinder_bush": (
        "A small burned thorn bush, bare charcoal-grey twigs, seen from the side.", 36, "flat"),
    "cinder_wastes_cinder_bush_2": (
        "A small burned thorn bush, bare charcoal-grey twigs, seen from the side.", 30, "flat"),
    "cinder_wastes_steam_vent": (
        "A small round cracked mound of grey rock with a dark hole in its top and pale mineral crust round it, "
        "seen from slightly above.", 34, "flat"),
    "cinder_wastes_ash_drift": (ASH, 48, "litter"),
    "cinder_wastes_ash_drift_2": (ASH, 38, "litter"),
    "cinder_wastes_cinders": (CINDERS, 36, "litter"),

    # ---- the Mirefen: a drowned fen (accent sickly yellow-green light)
    "mirefen_hag_hut": (
        "A crooked ancient hut grown into a huge hollow dead tree stump, a heavy sagging roof of rotten thatch "
        "and moss hanging low over the front, broken bare branches rising behind it, small bones and charms "
        "hanging from the eaves, a low dark plank door, one small window glowing sickly yellow-green, "
        "menacing.", 128, "house"),
    "mirefen_stilt_hut": (
        "A fen-dweller's hut of rotten brown planks on crooked wooden stilts, a ragged reed roof, a closed "
        "plank door, a ladder, one small window glowing warm amber.", 104, "house"),
    "mirefen_stilt_hut_2": (
        "A collapsed fen-dweller's hut of rotten brown planks, leaning on broken wooden stilts, the reed roof "
        "slipping off, dark empty window.", 100, "house"),
    "mirefen_hag_tree": (
        "A dead swamp tree, a pale barkless twisted trunk, clawing bare branches hung with grey-green moss, "
        "roots like legs.", 96, "tree"),
    "mirefen_hag_tree_2": (
        "A dead swamp tree, a pale barkless twisted trunk leaning to one side, clawing bare branches hung with "
        "grey-green moss, roots like legs.", 82, "tree"),
    "mirefen_hag_tree_3": (
        "A small dead swamp tree, a thin pale crooked trunk, a few bare branches with hanging grey-green moss.", 62, "tree"),
    "mirefen_boardwalk": (
        "A straight section of a rotten plank boardwalk seen from directly above, a flat rectangle of slimy "
        "grey-brown planks side by side.", 56, "flat"),
    "mirefen_boardwalk_2": (
        "A straight section of a rotten plank boardwalk seen from directly above, a flat rectangle of slimy "
        "grey-brown planks side by side, one missing.", 56, "flat"),
    "mirefen_boardwalk_3": (
        "A broken end of a rotten plank boardwalk seen from directly above, slimy grey-brown planks, half of "
        "them snapped or missing.", 56, "flat"),
    "mirefen_wisp_lantern": (
        "A tall bent wooden pole curved over at the top like a shepherd's hook, a rusted cage lantern hanging "
        "from its tip, a pale yellow-green flame inside.", 30, "post"),
    "mirefen_wisp_lantern_2": (
        "A short leaning wooden stake with a rusted cage lantern on top, a pale yellow-green flame inside.", 22, "post"),
    "mirefen_sunken_idol": (
        "A mossy old stone idol of a squat toad-headed figure, only its head and shoulders, cracked, green "
        "slime at the bottom edge.", 54, "wading"),
    "mirefen_mire_crag": (
        "A low solid mound of dark brown peat, rounded top covered with drooping pale dead grass, a few roots "
        "hanging out of its steep front, seen from the front.", 60, "block"),
    "mirefen_mire_crag_2": (
        "A low solid mound of dark brown peat, rounded top covered with drooping pale dead grass, a few roots "
        "hanging out of its steep front, seen from the front.", 52, "block"),
    "mirefen_mire_crag_3": ("A low mossy grey-brown fen boulder with roots growing over it.", 48, "block"),
    "mirefen_reeds": (
        "A clump of tall pale olive and brown fen reeds, separate thin bent stems with gaps, only the plants, "
        "seen from the side.", 42, "flat"),
    "mirefen_reeds_2": (
        "A clump of tall pale olive and brown fen reeds, separate thin bent stems with gaps, only the plants, "
        "seen from the side.", 36, "flat"),
    "mirefen_reeds_3": (
        "A clump of tall pale olive and brown fen reeds, separate thin bent stems with gaps, only the plants, "
        "seen from the side.", 30, "flat"),
    "mirefen_bog_log": (
        "A long rotten fallen log lying on its side, covered in slime and moss, a few pale shelf fungi, dark "
        "olive and brown.", 64, "block"),
    "mirefen_bog_log_2": (
        "A half-sunken rotten log with one bare branch sticking up, covered in slime, dark olive and brown.", 56, "block"),
    "mirefen_skull_pole": (
        "A tall wooden stake with one animal skull on top and a few feathers tied under it.", 18, "post"),
    "mirefen_fish_trap": ("An old woven willow basket fish trap lying on its side, torn.", 38, "block"),
    "mirefen_dead_fen_bush": (
        "A small leafless fen shrub, many thin grey-brown twigs fanning out from one point, a few dead leaves, "
        "seen from the side.", 40, "flat"),
    "mirefen_dead_fen_bush_2": (
        "A small leafless fen shrub, many thin grey-brown twigs fanning out from one point, a few dead leaves, "
        "seen from the side.", 34, "flat"),
    "mirefen_toad_stone": ("A squat mossy old stone carved roughly like a crouching toad, worn.", 34, "block"),
    "mirefen_drowned_cart": (
        "A half-sunk rotten old wooden cart tilted to one side, one wheel sticking up, slime and weed.", 68, "wading"),
    "mirefen_bubbles": (PUDDLE, 26, "water"),
    "mirefen_fungus_shelf": ("A small cluster of pale bone-coloured shelf fungi on a piece of rotten wood.", 28, "flat"),
    "mirefen_fungus_shelf_2": (
        "A small group of thin pale grey fungi with drooping caps, seen from the side.", 24, "flat"),
    "mirefen_sedge": (
        "A tussock of long olive sedge grass, many separate thin blades growing from one point and drooping to "
        "both sides, only the plant, seen from the side.", 36, "flat"),

    # ---- the dark land, shown to players as Shadowfall (its files stay umbral_reach): Nightfall's mirror (accent cold violet)
    "umbral_reach_weeping_throne": (
        "A vast cracked slate-dark stone throne on a stepped dais, a high back with a broken carved crown, "
        "heavy chains, violet light glowing from its cracks and running down like tears.", 150, "block"),
    "umbral_reach_ruined_shrine": (
        "The front wall of a ruined roofless stone hall, dark violet-grey blocks, one tall broken pointed "
        "doorway in the middle, dark inside, a small pale violet flame in a stone bowl standing on the "
        "threshold, the wall tops jagged and crumbling, dead ivy.", 128, "house"),
    "umbral_reach_ruined_arch": (
        "A broken pointed stone archway of dark violet-grey stone seen from the front, one side crumbling, its "
        "keystone glowing faint violet.", 104, "block"),
    "umbral_reach_ruined_arch_2": (
        "A broken pointed stone archway of dark violet-grey stone, its middle fallen, two uneven leaning "
        "sides, one carved stone glowing faint violet.", 104, "block"),
    "umbral_reach_shadow_tree": (
        "A dead bone-white tree with dark bark peeling off, bare clawing branches, no leaves.", 84, "tree"),
    "umbral_reach_shadow_tree_2": (
        "A dead bone-white tree with dark bark peeling off, a leaning twisted trunk, bare clawing branches, no "
        "leaves.", 76, "tree"),
    "umbral_reach_shadow_tree_3": (
        "A small dead bone-white tree with a broken top and three bare crooked branches.", 56, "tree"),
    "umbral_reach_shadow_crag": ("A jagged dark violet-grey rock spire with smaller shards, pale edges.", 64, "block"),
    "umbral_reach_shadow_crag_2": ("A jagged dark violet-grey rock spire with smaller shards, pale edges.", 54, "block"),
    "umbral_reach_shadow_crag_3": (
        "A low broken dark violet-grey boulder with pale veins and sharp edges.", 48, "block"),
    "umbral_reach_king_banner": (
        "A tall thin dark iron spear-like pole leaning over to one side, a torn tattered charcoal-grey flag "
        "flying from its upper part to the right side only, ripped into long strips, a pale broken crown "
        "painted on the cloth, a single slanted pole, no crossbar.", 48, "post"),
    "umbral_reach_king_banner_2": (
        "A tall thin dark iron spear-like pole leaning over to one side, a torn tattered charcoal-grey flag "
        "flying from its upper part to the right side only, ripped into long strips, worn full of holes, a "
        "single slanted pole, no crossbar.", 44, "post"),
    "umbral_reach_wisp_fire": ("A low stone bowl on a stem holding a cold pale violet flame.", 28, "post"),
    "umbral_reach_wisp_fire_2": (
        "A tall thin iron stand with a small dish holding a cold pale violet flame.", 20, "post"),
    "umbral_reach_grave": ("A leaning old pale grey headstone with a rounded top, cracked.", 28, "block"),
    "umbral_reach_grave_2": (
        "A tall old pale grey headstone with a small carved crown at the top, cracked.", 28, "block"),
    "umbral_reach_grave_3": ("A broken old pale grey headstone, its top half lying beside it.", 34, "block"),
    "umbral_reach_statue": (
        "A weeping hooded grey stone statue, both hands covering its face, on a low plinth.", 42, "block"),
    "umbral_reach_statue_2": (
        "A broken grey stone statue of a hooded figure, only the lower half of the long robe still stands on "
        "its low plinth, the upper half lies in pieces beside it, cracked, mossy.", 50, "block"),
    "umbral_reach_dead_grass": (
        "A sparse tuft of long bone-white dead grass, many separate thin blades growing from one point and "
        "drooping to both sides, only the plant, seen from the side.", 36, "flat"),
    "umbral_reach_dead_grass_2": (
        "A sparse tuft of long bone-white dead grass, many separate thin blades growing from one point and "
        "drooping to both sides, only the plant, seen from the side.", 28, "flat"),
    "umbral_reach_shadow_bramble": (THORNS, 50, "gate"),
    "umbral_reach_shadow_bramble_2": (THORNS, 48, "gate"),
    "umbral_reach_shadow_bramble_3": (THORNS, 50, "gate"),
    "umbral_reach_bone_field": (
        "A small heap of old bone-white bones with one cracked human skull, a few ribs, seen from the front.", 34, "flat"),
    "umbral_reach_bone_field_2": ("Three old bone-white ribs sticking up and a few bones lying around.", 34, "flat"),
    "umbral_reach_cracked_bell": (
        "A large old dark iron bell standing on the ground, split by a wide crack.", 42, "block"),
    "umbral_reach_cage": (
        "An empty rusted round iron cage with an open door hanging by a chain from the tip of a tall iron post "
        "that is bent over at the top like a shepherd's hook.", 44, "post"),
    "umbral_reach_candle_ring": (
        "A loose group of seven melted grey candle stubs of different heights with tiny pale violet flames.", 34, "flat"),
    "umbral_reach_ash_bush": (
        "A small leafless pale grey shrub, many thin twigs fanning out from one point, seen from the side.", 40, "flat"),
    "umbral_reach_fallen_blocks": (
        "A few fallen carved blocks of dark violet-grey stone lying together, cracked.", 48, "block"),
    "umbral_reach_castle": (
        "The looming front gate of a dead king's black stone keep seen straight from the front, two tall "
        "unequal broken square towers with narrow arrow slits, a heavy closed iron portcullis in a deep "
        "pointed gateway between them, one slit glowing faint violet, crumbled battlements, weathered "
        "realistic masonry, grim and very old, no flags.", 186, "house"),
    "portal": (
        "One tall upright oval portal of violet light standing in the air, seen exactly from the front, "
        "perfectly upright and symmetrical, a ragged torn bright violet rim of flickering light, inside it "
        "slow dark violet rings of mist, the middle a soft round pale violet glow, no symbol, no frame, no "
        "stone, no wood, no smoke outside the rim.", 44, "block"),
    "signpost": (
        "An old weathered wooden road sign: one leaning post, and one long plank with its right end cut to a "
        "point like an arrow, fixed to the post by its left end only so the whole plank sticks out to the "
        "right side, like a flag, faint scratched marks, rusted nails, moss.", 40, "post"),
    "chest": (
        "A closed old treasure chest seen straight from the front, warm reddish-brown wood planks, dark iron "
        "bands, a large shining yellow brass lock plate in the middle and yellow brass corners, worn and "
        "scratched.", 34, "block"),
    "chest_open": (
        "An open empty old treasure chest seen straight from the front, the lid tipped back behind it, dark "
        "inside, warm reddish-brown wood planks, dark iron bands, yellow brass corners and a broken yellow "
        "brass lock plate, worn and scratched.", 34, "block"),
    "vent": (
        "A steam vent: a jagged black gash in cracked rock with sharp broken stone splinters tilted up around "
        "it, and a tall thick curling plume of pale grey-white steam rising out of it, seen from the front.", 36, "flat"),
    "vent_2": (
        "A steam vent: a small heap of sharp broken dark stones with a black gap in the middle, and a short "
        "thick curling cloud of pale grey-white steam puffing out of it, seen from the front.", 34, "flat"),
    "waystone_unlit": ("The waystone with its rune gone dark.", 32, "block", {'raw': 'waystone', 'unlit': True}),
}

# name: (what, target colour, contrast kept 0..1, variants). The colours are lifted (bright, a little yellow): the
# game's dusk tint (RealmLight.TINT, x0.54 0.52 0.72 at gloom 0) darkens and blues everything it draws.
GROUNDS = {
    "grass": ("Short meadow grass, soft mid green, a few tiny lighter blades.", (150, 186, 92), 0.45, 3),
    "forest_floor": ("Forest floor: dark green moss and short grass with tiny brown leaves.", (122, 148, 80), 0.42, 3),
    "dirt_road": (
        "Trodden earth path: brown clay, packed dirt with tiny pebbles and faint wheel ruts.", (188, 166, 98), 0.42, 3),
    "cobblestone": (
        "Old village cobblestones: small worn uneven grey paving stones, tightly packed, moss and dirt in the "
        "joints.", (180, 184, 134), 0.55, 2),
    "cliff": (
        "The rough top of a rock plateau: broken grey-brown stone, deep cracks, scree and small loose stones, "
        "patches of dull moss.", (142, 130, 104), 0.7, 3),
    "rocky_ground": ("Rough stony ground: grey-brown gravel and small stones.", (164, 150, 126), 0.45, 2),
    # the Weepingwold (its `paint:` lines: grass -> moss, forest_floor -> leaf litter)
    "weepingwold_ground_moss": (
        "A plain even carpet of short soft moss, cool green, with tiny darker and lighter specks only, "
        "completely flat and uniform, no bushes, no plants, no clumps.", (142, 166, 84), 0.6, 3),
    "weepingwold_ground_leaf_litter": (
        "Forest floor of wet fallen leaves: warm brown earth covered with small flat brown and dull yellow "
        "leaves.", (188, 148, 98), 0.42, 3),

    # ---- Hollowcrown: a windswept heath of ruins (accent wine red, on cloth only)
    "hollowcrown_ground_heath": (
        "Windblown dry heath grass, olive and straw, tiny mauve heather specks, flat and even.", (172, 166, 102), 0.5, 3),
    "hollowcrown_ground_kings_road": (
        "An ancient road of large worn pale flagstones, cracked, grass in the joints, some slabs missing.", (192, 174, 142), 0.5, 3),
    "hollowcrown_ground_cliff": ("Weathered pale ruin-stone and scree, deep cracks, lichen.", (142, 134, 120), 0.65, 2),

    # ---- the Drowned Mere: a drowned city (accent pale cold light)
    "drowned_mere_ground_black_water": (
        "Still deep dark lake water seen from above, slow faint ripples, flat and even.", (74, 110, 116), 0.4, 3),
    "drowned_mere_ground_shallows": (
        "Clear shallow water over pale silt and drowned cobbles, faint ripples.", (116, 150, 138), 0.45, 3),
    "drowned_mere_ground_marsh_grass": ("Wet marsh grass and mud, grey-green, tiny puddles.", (136, 154, 104), 0.5, 3),

    # ---- the Shadowgate: the black island (accent violet runes, cold flames)
    "shadowgate_ground_black_turf": (
        "Short dead dark grass and ash, slate grey-green, flat and even.", (116, 130, 112), 0.45, 3),
    "shadowgate_ground_black_stone": (
        "Smooth dark basalt paving, hairline cracks, faint worn rune grooves.", (118, 114, 124), 0.5, 2),

    # ---- the Wintermarch: a frozen war-torn north (accent brazier orange)
    "wintermarch_ground_snow": (
        "Wind-packed snow, soft blue-grey drifts and faint wind lines, flat and even, a few specks of dead "
        "grass.", (212, 228, 190), 0.4, 3),
    "wintermarch_ground_ice": ("Old lake ice, pale blue-green, white cracks and frost, flat.", (150, 196, 202), 0.45, 3),
    "wintermarch_ground_frozen_rock": ("Dark frozen rock with snow in the cracks.", (128, 132, 136), 0.55, 2),

    # ---- the Cinder Wastes: ash, basalt and old fire (accent ember orange)
    "cinder_wastes_ground_ash": (
        "Fine wind-rippled grey-brown ash and cinders, flat and even, soft low ripple lines.", (176, 160, 128), 0.38, 3),
    "cinder_wastes_ground_basalt": (
        "Cracked dark basalt plates, a few hairline cracks glowing dull ember.", (116, 104, 104), 0.55, 3),
    "cinder_wastes_ground_trail": ("A trail of packed pale ash and bone grit.", (200, 184, 142), 0.4, 2),

    # ---- the Mirefen: a drowned fen (accent sickly yellow-green light)
    "mirefen_ground_bog": (
        "A plain even carpet of short sodden moss, olive-khaki, with tiny darker and lighter specks only, "
        "completely flat and uniform, no plants, no holes, no rings, no clumps.", (148, 148, 88), 0.6, 3),
    "mirefen_ground_murky_shallows": (
        "Murky green-brown shallow water with duckweed specks, flat.", (118, 136, 98), 0.45, 3),
    "mirefen_ground_black_pool": ("Still dark peat water, faint oily sheen, a few bubbles.", (84, 104, 92), 0.4, 3),

    # ---- the dark land, shown to players as Shadowfall (its files stay umbral_reach): Nightfall's mirror (accent cold violet)
    "umbral_reach_ground_ash_grass": (
        "Dead pale ash-grey grass and dust with a faint violet cast, flat and even.", (158, 150, 152), 0.45, 3),
    "umbral_reach_ground_shadow_rock": ("Smooth dark violet-grey rock with pale veins.", (112, 102, 120), 0.5, 3),
    "umbral_reach_ground_black_water": ("Still ink-violet water, faint pale ripples.", (84, 82, 118), 0.4, 3),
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
GLOW = {"drowned_mere_lighthouse": "pale", "drowned_mere_lantern_post": "pale", "shadowgate_rune_brazier": "pale",
        "shadowgate_rune_brazier_2": "pale", "shadowgate_portal_arch": "violet", "shadowgate_rune_slab": "violet",
        "shadowgate_rune_slab_2": "violet", "mirefen_hag_hut": "wisp", "mirefen_wisp_lantern": "wisp",
        "mirefen_wisp_lantern_2": "wisp", "umbral_reach_weeping_throne": "violet", "umbral_reach_castle": "violet", "portal": "violet", "umbral_reach_ruined_shrine": "violet",
        "umbral_reach_ruined_arch": "violet", "umbral_reach_ruined_arch_2": "violet", "umbral_reach_wisp_fire": "violet",
        "umbral_reach_wisp_fire_2": "violet", "umbral_reach_candle_ring": "violet"}      # name: a GLOWS key
GREEN_KEY = ("drowned_mere_wreck_mast", "hollowcrown_banner", "hollowcrown_banner_2") + tuple(n for n, g in GLOW.items() if g == "violet")                # props painted on flat green, not magenta (violet, wine red: too near the magenta key)
LAND_TINT = {"hollowcrown": (1.07, 1.0, 0.86), "weepingwold": (1.0, 1.08, 0.86), "mirefen": (1.06, 1.05, 0.84)}      # a land whose stone is not the shared cool grey (bone)
LIFT_TO = 0.42                # a prop darker than this (mean value 0..1, fire left out) is lifted to it: worn, never black
WATER = ((92, 106, 138), (62, 74, 108), (168, 184, 210))    # a puddle: shallow edge, deep middle, reflection (before the dusk tint)
GROUND_SAT = 0.85             # a ground's target colour keeps this much colour (its brightness stays)
LIGHT_RADIUS = {"portal": 90, "lamppost": 80, "campfire": 72, "hearth_fire": 140, "smithy": 60, "waystone": 40, "mine_mouth": 36,
                "drowned_mere_lighthouse": 110, "drowned_mere_lantern_post": 60, "shadowgate_portal_arch": 100,
                "shadowgate_rune_brazier": 72, "shadowgate_rune_brazier_2": 72, "shadowgate_rune_slab": 30, "shadowgate_rune_slab_2": 30,
                "wintermarch_brazier": 64, "cinder_wastes_forge_temple": 90, "cinder_wastes_ash_shrine": 56,
                "cinder_wastes_lava_crack": 48, "cinder_wastes_lava_crack_2": 40, "cinder_wastes_lava_crack_3": 34,
                "mirefen_wisp_lantern": 70, "mirefen_wisp_lantern_2": 64, "umbral_reach_weeping_throne": 100,
                "umbral_reach_ruined_shrine": 80, "umbral_reach_ruined_arch": 50, "umbral_reach_ruined_arch_2": 50,
                "umbral_reach_wisp_fire": 72, "umbral_reach_wisp_fire_2": 64, "umbral_reach_candle_ring": 36}
LIT = ("cottage_a", "cottage_b", "cottage_c", "tavern", "weepingwold_woodcutter_hut", "drowned_mere_stilt_house",
       "wintermarch_ice_fortress", "wintermarch_longhouse", "mirefen_hag_hut", "mirefen_stilt_hut", "umbral_reach_castle") + tuple(LIGHT_RADIUS)      # only these glow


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


def paint(text, out, seed, size=(512, 512)):
    """One picture from the local model. Returns the seconds it took, or None when it failed."""
    if os.path.exists(out):
        os.remove(out)
    t = time.time()
    cmd = [MFLUX, "--model", model() or "", "--base-model", "flux2-klein-4b", "--prompt", text, "--width", str(size[0]),
           "--height", str(size[1]), "--steps", "4", "--seed", str(seed), "--output", out]
    r = subprocess.run(cmd, env=dict(os.environ, HF_HUB_OFFLINE="1"), capture_output=True, text=True, check=False)
    if r.returncode != 0 or not os.path.exists(out):
        print("  no picture:", (r.stderr or "").strip().splitlines()[-1:] or r.returncode)
        return None
    return time.time() - t


def ground_files(name):
    return [name] + ["%s_%d" % (name, k) for k in range(2, GROUNDS[name][3] + 1)]


def raw_path(name):
    more = SPEC[name][3] if name in SPEC and len(SPEC[name]) > 3 else {}
    return os.path.join(RAW, more.get("raw", name) + ".png")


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
            more = SPEC[name][3] if name in SPEC and len(SPEC[name]) > 3 else {}
            s = paint(text, raw_path(f), sd, more.get("paint", (512, 512)))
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


def scale_to(img, width, height=None):
    """Shrinks to `width` px (premultiplied, so no key colour bleeds in), hard edge again."""
    h = height or max(1, round(img.height * width / img.width))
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
    if kind in ("flat", "water", "litter", "wading", "wall", "cliff"):       # a border piece stands on a wall square: that stops him already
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
          MOSS: ((96, 122, 72), (110, 134, 78), (84, 108, 74)), FUNGI: ((176, 170, 158), (160, 152, 146)),
          ASH: ((138, 130, 122), (150, 142, 132), (124, 116, 110)), CINDERS: ((84, 76, 74), (100, 88, 80), (72, 66, 70)),
          LILY: ((92, 120, 92), (108, 130, 92), (118, 112, 84)), TRACKS: ((132, 142, 166),)}


def litter(name, what, width):
    """A loose drift of dead leaves or stones, drawn at game size: thick in the middle, a few strays outside; each
    with a lit upper left and a dark lower edge. (rgb, solid)"""
    rnd = np.random.default_rng(sum(name.encode()) + 5)
    w, h = width, round(width * 0.62)
    rgb, solid = np.zeros((h, w, 3), dtype=np.uint8), np.zeros((h, w), dtype=bool)
    yy, xx = np.mgrid[0:h, 0:w]
    lean = rnd.uniform(-0.5, 0.5)
    if what == LAVA:                                      # a jagged crack with a few branches: a burnt rim, ember, a bright heart
        heat = np.full((h, w), 99.0)
        line = lambda a, b, bend: [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t       # noqa: E731
                                    + float(np.interp(t * len(bend) + t, range(len(bend) + 2), [0, *bend, 0]))) for t in np.linspace(0, 1, 60)]
        main = line((0.05, rnd.uniform(0.35, 0.65)), (0.95, rnd.uniform(0.35, 0.65)), rnd.uniform(-0.2, 0.2, 5))
        ways = [(main, 2.4)]
        for at, side in ((rnd.integers(12, 22), -1), (rnd.integers(26, 36), 1), (rnd.integers(40, 50), -1)):
            x, y = main[at]                                 # a branch leaves the crack and runs outward and on
            ways.append((line((x, y), (x + rnd.uniform(0.06, 0.16), 0.5 + side * rnd.uniform(0.32, 0.42)), rnd.uniform(-0.05, 0.05, 2)), 1.5))
        for way, wide in ways:
            for k, (x, y) in enumerate(way):
                heat = np.minimum(heat, np.hypot(xx - x * w, yy - y * h) / (wide * (1 - 0.6 * abs(k / 59 - 0.35))))
        solid = heat < 2.1
        for upto, c in ((2.1, (62, 50, 50)), (0.95, FIRE[5]), (0.7, FIRE[4]), (0.45, FIRE[2]), (0.2, FIRE[1])):
            rgb[heat < upto] = c
        return rgb, solid
    if what == SNOW:                                      # a low wind-blown drift: one or two long smooth backs, blue in the lee
        u = (np.arange(w) + 0.5) / w
        back = lambda at, wide: np.exp(-(((u - at) / np.where(u < at, wide * 0.6, wide)) ** 2))      # noqa: E731
        tall = np.maximum(back(rnd.uniform(0.28, 0.4), 0.3), 0.55 * back(rnd.uniform(0.62, 0.75), 0.2)) * np.sin(u * np.pi) ** 0.6
        low, top = h * 0.86 + np.sin(u * np.pi) * h * 0.1, h * 0.86 - tall * h * 0.5
        solid = (yy >= top) & (yy < low) & (low - top > 1.5)
        share = (yy - top) / np.maximum(low - top, 1) + (u - 0.4) * 0.35
        for upto, c in ((9, (166, 178, 204)), (0.8, (198, 208, 224)), (0.45, (228, 233, 238))):
            rgb[solid & (share < upto)] = c
        return rgb, solid
    many = {LEAVES: 0.75, STONES: 0.26, MOSS: 1.3, FUNGI: 0.32, ASH: 1.6, CINDERS: 0.6, LILY: 0.22, TRACKS: 0}[what]
    if what == TRACKS:                                    # a line of paw prints: a pad and three toes each
        for k in range(5):
            x, y = round(4 + k * (w - 9) / 4), round(h * 0.72 - k * h * 0.12 + (k % 2) * 5)
            for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (-1, -2), (1, -3), (2, -1)):
                rgb[y + dy, x + dx], solid[y + dy, x + dx] = LITTER[what][0], True
        return rgb, solid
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
        if what == LILY:                                  # flat round pads, well apart, each with a notch
            u, v = rnd.uniform(-0.38, 0.38), rnd.uniform(-0.3, 0.3)
            x, y, size, a = (0.5 + u) * w, (0.5 + v) * h, rnd.uniform(2.4, 4.4), 0.0
        p, q = (xx - x) * np.cos(a) + (yy - y) * np.sin(a), (yy - y) * np.cos(a) - (xx - x) * np.sin(a)
        round_ = what in (STONES, FUNGI, CINDERS, LILY)
        far = (p / size) ** 2 + (q / (size * 0.75)) ** 2 if round_ else np.abs(p / (size * 1.25)) + np.abs(q / (size * 0.7))
        one = far < 1
        if what == LILY:
            one &= ~((p > 0) & (np.abs(q) < p * 0.35))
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


def ripple_ring(rgb, alpha):
    """Two broken pale rings of water round the foot of a thing that stands in it."""
    w = rgb.shape[1] + 12
    foot = rgb.shape[0] - 3
    rgb, alpha = np.pad(rgb, ((0, 6), (6, 6), (0, 0))), np.pad(alpha, ((0, 6), (6, 6))).astype(np.float32)
    yy, xx = np.mgrid[0:rgb.shape[0], 0:w]
    for grow, a in ((0, 150), (4, 80)):
        far = np.hypot((xx - w / 2 + 0.5) / (w / 2 - 5 + grow), (yy - foot) / (3.5 + grow * 0.8))
        ring = (far < 1) & (np.hypot((xx - w / 2 + 0.5) / (w / 2 - 6.5 + grow), (yy - foot) / (2.4 + grow * 0.8)) >= 1)
        ring &= (alpha < 128) & (yy >= foot - 1) & ((xx * 7 + grow) % 23 > 4)
        rgb[ring], alpha[ring] = WATER[2], a
    return rgb, alpha


def level(cut, least):
    """A cliff's skyline stays broken, but no column of it is lower than `least` of the whole: the low ones are stretched."""
    a = np.asarray(cut).copy()
    full = a.shape[0]
    solid = a[..., 3] > 127
    tall = np.where(solid.any(axis=0), full - solid.argmax(axis=0), 0)
    low = np.percentile(tall[tall > full * 0.3], 4)
    for x in np.flatnonzero(tall > full * 0.3):
        want = round(full * (least + (1 - least) * np.clip((tall[x] - low) / (full - low), 0, 1)))
        col = a[full - tall[x]:, x][np.arange(want) * tall[x] // want]
        a[:, x] = 0
        a[full - want:, x] = col
    return Image.fromarray(a)


def build_prop(name):
    what, width, kind = SPEC[name][:3]
    more = SPEC[name][3] if len(SPEC[name]) > 3 else {}
    if kind == "litter":
        rgb, solid = litter(name, what, width)
    else:
        cut = water_blob(name, width) if kind == "water" else cut_out(Image.open(raw_path(name)))
        if cut is None:
            return None
        if kind == "gate" and "height" not in more and cut.height > GATE_TALL * cut.width:    # a gate's variants: about one height (its bottom kept)
            cut = cut.crop((0, cut.height - round(GATE_TALL * cut.width), cut.width, cut.height))
        if "turn" in more:                                 # degrees, counterclockwise
            cut = cut.rotate(more["turn"], Image.NEAREST, expand=True)
            cut = cut.crop(cut.getbbox())
        if "cut" in more:                                  # a shrub's trunk: its bottom share goes, the leaves sit on the ground
            cut = cut.crop((0, 0, cut.width, round(cut.height * (1 - more["cut"]))))
        if "part" in more:                                 # a shorter face: this share of a long one
            cut = cut.crop((round(cut.width * more["part"][0]), 0, round(cut.width * more["part"][1]), cut.height))
            cut = cut.crop(cut.getbbox())
        if "level" in more:
            cut = level(cut, more["level"])
        rgb, solid = scale_to(cut, width - 2, more.get("height"))
        if "ragged" in more:                               # sides the model cut straight: broken rock again
            dice, most = random.Random(name), more["ragged"]
            for side in (slice(None), slice(None, None, -1)):
                y = 0
                while y < len(solid):
                    step, deep = dice.randrange(5, 17), dice.randrange(0, most)
                    for k in range(y, min(len(solid), y + step)):
                        solid[k][side][:max(0, deep - (k - y) // 3)] = False
                    y += step
    if kind == "water":                                  # still water: its own colours, no outline, the edge fades into the ground
        soft = Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.6))
        alpha = np.round(np.asarray(soft) / 255.0 * 4) * 51 * solid                     # 4 steps: chunky, not a blur
    elif kind == "litter":
        rgb, alpha = rgb if what in (SNOW, LAVA) else to_palette(rgb), solid * 255
    else:
        rgb, solid = outline(to_palette(rgb, solid, GLOW.get(name), LAND_TINT.get(land_of(name), (1, 1, 1))), solid)
        if more.get("unlit"):                              # the same stone with its rune cold: warm light becomes grey stone
            a = rgb.astype(np.float32)
            glow = np.clip((a[..., 0] - a[..., 2] - 26) / 50, 0, 1)[..., None]
            grey = a.mean(axis=2, keepdims=True) * np.array([1.0, 0.97, 1.02])
            rgb = np.clip(a * (1 - glow) + np.minimum(grey, 128) * (1 - 0.45 * glow) * glow, 0, 255).astype(np.uint8)
        alpha = solid * 255
        if kind == "cliff" and "bank" not in name:                                # its foot sinks into the gorge's dark
            deep = np.linspace(0, 1, len(alpha))[:, None]
            rgb = (rgb * np.clip(1.25 - deep[..., None], 0.3, 1.0)).astype(np.uint8)
            first = np.argmax(alpha > 127, axis=0)                # the land runs out to the edge: no dark line along the top
            for x in np.flatnonzero(alpha.max(axis=0) > 127):
                alpha[first[x]:first[x] + 2 + (x // 3 * 7) % 2, x] = 0
            alpha = (alpha * np.ceil(np.clip((1 - deep) * 8, 0, 1) * 5) / 5)
        if kind == "wall" and "level" in more:                 # nor a straight line along its foot
            last = alpha.shape[0] - np.argmax(alpha[::-1] > 127, axis=0)
            for x in np.flatnonzero(alpha.max(axis=0) > 127):
                alpha[last[x] - 2 - (x // 3 * 7 + (x // 9) ** 2) % 6:last[x], x] = 0
        if kind == "wading":
            alpha[-4:] = alpha[-4:] * np.array([[0.8], [0.6], [0.4], [0.2]])
            rgb, alpha = ripple_ring(rgb, alpha)
    h, w = alpha.shape
    if kind == "post":                                             # it stands on its pole: the pole's foot is the middle, not the flag's
        at = np.flatnonzero(alpha[-4:].max(axis=0) > 0)
        middle, base = int(at.mean()), int(np.ptp(at)) + 1
        left, right = max(0, w - 2 * middle), max(0, 2 * middle - w)
        rgb, alpha, solid = (np.pad(a, ((0, 0), (left, right)) + ((0, 0),) * (a.ndim - 2)) for a in (rgb, alpha, solid))
        w += left + right
    sprite = Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8))
    foot = [round(v * (w, h)[k % 2]) for k, v in enumerate(more["foot"])] if "foot" in more else foot_of(kind, w, h)
    if kind == "post" and "foot" not in more:
        fw = min(w, base + 8)
        foot = [(w - fw) // 2, h - 10, fw, 10]
    pad = 0
    if kind not in ("flat", "water", "litter", "wading", "cliff"):          # the same soft contact shadow under everything that stands
        sw = round(w * (0.6 if kind == "tree" else 0.95)) if kind == "tree" or not foot or "foot" in more else foot[2] + 8
        sw = min(sw, base + 14) if kind == "post" else sw
        sh = max(6, min(18, round(sw * 0.3)))
        pad = sh // 2
        canvas = Image.new("RGBA", (w, h + pad), (0, 0, 0, 0))
        shadow = Image.new("RGBA", (w, h + pad), (0, 0, 0, 0))
        if more.get("ring"):
            shadow.paste(SHADOW, (0, 5), Image.fromarray((solid * 255).astype(np.uint8)))
            shadow.paste((0, 0, 0, 0), (0, 0, w, h // 2))
        else:
            ImageDraw.Draw(shadow).ellipse([(w - sw) // 2, h - sh // 2 - 1, (w + sw) // 2, h + pad - 1], fill=SHADOW)
        canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(1.2)))
        canvas.alpha_composite(sprite)
        sprite = canvas
    os.makedirs(os.path.join(SET, "props"), exist_ok=True)
    sprite.save(os.path.join(SET, "props", name + ".png"))
    meta = {"name": name, "size": [w, h + pad], "placeholder": False, "keep": False,
            "front": round(h * more.get("front", 0)), "lights": lights_of(rgb, solid, name), "foot": foot,
            "anchor": [w // 2, h], "base": h}
    if more.get("ring"):
        meta["round"] = True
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
