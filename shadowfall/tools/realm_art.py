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
         "from the top left. Cosy storybook fantasy, friendly and a little magical, natural earthy colours, "
         "medium brightness, not dark. One single object, centred, the whole object inside the frame with a "
         "margin. No ground, no grass under it, no dirt, no base, no shadow. The background is one flat solid "
         "pure magenta colour (#FF00FF) everywhere. No text, no people, no animals.")
GROUND_STYLE = ("Seamless tileable ground texture for a top-down adventure RPG, seen exactly from above, flat. "
                "Hand-painted pixel art, calm and even, low contrast, soft natural colours, medium brightness, "
                "small scattered detail only, no big shapes, no objects, no shadows, no border, no text. "
                "It fills the whole picture edge to edge.")

# land: its mood, added to every prop prompt of the land. Its rows in SPEC and GROUNDS are named <land>_...
LANDS = {
    "weepingwold": "Mood: an old wet mossy forest just after rain, soft greens and warm browns, gentle and a little "
                   "mysterious, friendly, not dark, not scary.",
}
HOME = "emberhold"            # the rows with no land's name: Emberhold and what every land shares


def land_of(name):
    return next((l for l in LANDS if name.startswith(l + "_")), HOME)


# The gates' words: a gate's variants are the SAME words painted with other seeds (SEEDS), so a run is one mass.
THORNS = "A tall dense thicket of twisting dark violet thorn vines."
RUBBLE = ("A tall pile of big cracked grey boulders and broken stone slabs, a wide blocky heap with a flat bottom, "
          "as tall as it is wide.")
IVY = ("A steep grey rock face covered in hanging green ivy vines, a blocky upright slab a little taller than wide "
       "with a flat top and a flat bottom.")
FERN = ("A big bushy fern plant seen from the side: many long arching feathery green fronds with rows of tiny "
        "leaflets, drooping outwards.")
RING = "A ring of seven small tan and orange toadstools, a fairy ring seen from above."
PUDDLE = ("A small flat rain puddle: one smooth irregular blob of soft powder-blue water, wider than tall, soft and "
          "pale, low contrast, no rim, no mud, no stones, seen exactly from above.")
SEEDS = {"weepingwold_fern_bush_2": 21, "weepingwold_toadstool_ring_2": 21, "weepingwold_puddle": 21, "weepingwold_puddle_2": 33,
         "shadow_thorns": 21, "shadow_thorns_3": 33, "rubble_heap": 21, "rubble_heap_3": 33, "ivy_cliff_3": 33}   # else --seed

# name: (what, width px, kind[, lights]).  32 px = one square; the map hero is 27 x 51 px.
# kind sets the foot (what you bump into): house, tree, block, post, fence, gate, flat (walk over it).
SPEC = {
    "cottage_a": ("A small cosy village cottage: a timber-framed cream plaster front wall with a round-topped "
                  "wooden door in the middle and two small warm glowing yellow windows, a big steep thatched "
                  "straw roof above, a stone chimney.", 150, "house"),
    "cottage_b": ("A small cosy village cottage: a grey fieldstone front wall with a wooden door on the left and "
                  "one warm glowing yellow window on the right, a steep roof of red clay tiles above, a brick "
                  "chimney.", 150, "house"),
    "cottage_c": ("A small cosy village cottage: a warm brown wooden plank front wall with a wooden door in the "
                  "middle and one small warm glowing yellow window, a steep slate-blue shingle roof above, a "
                  "stone chimney, a flower box under the window.", 150, "house"),
    "tavern": ("A wide two-storey village tavern: timber-framed cream plaster front, a big double wooden door "
               "in the middle, four warm glowing yellow windows, a hanging wooden sign with a mug, a steep "
               "dark slate-blue shingle roof with a chimney.", 200, "house"),
    "smithy": ("A village blacksmith's forge: a stone building with an open front showing a glowing orange "
               "forge fire and an anvil, a wooden lean-to roof with dark shingles, a stone chimney with a "
               "little smoke.", 160, "house"),
    "oak": ("A big round oak tree: a wide leafy green crown in three shades, a short thick brown trunk.", 100, "tree"),
    "oak_2": ("A big broad oak tree with a lumpy wide green crown and a few yellow-green leaves, a short thick "
              "trunk with roots.", 104, "tree"),
    "oak_3": ("A young round leafy tree with a bright green ball-shaped crown and a thin brown trunk.", 76, "tree"),
    "pine": ("A tall pine tree: a pointed dark blue-green cone of layered branches, a short brown trunk.", 64, "tree"),
    "pine_2": ("A slim tall fir tree with layered drooping dark green branches and a short trunk.", 54, "tree"),
    "dead_tree": ("A bare leafless old tree with twisting grey-brown branches.", 72, "tree"),
    "bush": ("A small round green bush.", 38, "block"),
    "bush_2": ("A small round green bush with little red berries.", 40, "block"),
    "bush_3": ("A low wide leafy shrub with a few small white flowers.", 46, "block"),
    "rocks": ("A grey boulder with a smaller rock beside it, a little moss on top.", 44, "block"),
    "rocks_2": ("One big rounded grey-brown boulder.", 36, "block"),
    "rocks_3": ("Three small grey stones in a little pile.", 34, "block"),
    "fence": ("A short section of rustic wooden fence: three posts and two horizontal rails.", 50, "fence"),
    "well": ("A round stone village well with a small wooden roof on two posts, a bucket on a rope.", 52, "block"),
    "cart": ("A wooden farm hand cart with two big spoked wheels, seen from the side, loaded with hay.", 76, "block"),
    "lamppost": ("A tall dark iron street lamp post with one lit warm yellow lantern on top, no glow halo around it.", 18, "post"),
    "campfire": ("A campfire: a ring of stones with burning logs and bright orange and yellow flames.", 42, "block"),
    "fallen_log": ("A fallen tree log lying on its side, with moss and a few mushrooms.", 62, "block"),
    "mine_mouth": ("The entrance to a mine in a rocky mound: a dark tunnel opening framed by three thick wooden "
                   "beams, grey boulders around it, moss on top, a small lantern on the beam.", 116, "block"),
    "waystone": ("A tall standing stone carved with a glowing warm golden spiral rune.", 30, "block"),
    # the gates: one sprite on EVERY gate square (realm_props.gd GATE_PROPS), wider and taller than a square so
    # neighbours overlap into one mass. <name>_2, <name>_3 are variants: realm_props.gd picks one per square.
    "shadow_thorns": (THORNS, 46, "gate"),
    "shadow_thorns_2": (THORNS, 46, "gate"),
    "shadow_thorns_3": (THORNS, 46, "gate"),
    "rubble_heap": (RUBBLE, 46, "gate"),
    "rubble_heap_2": (RUBBLE, 46, "gate"),
    "rubble_heap_3": (RUBBLE, 46, "gate"),
    "ivy_cliff": (IVY, 44, "gate"),
    "ivy_cliff_2": ("A square block of grey cliff rock overgrown with thick green ivy leaves and hanging vines, a "
                    "little taller than wide, flat top and flat bottom.", 44, "gate"),
    "ivy_cliff_3": (IVY, 44, "gate"),
    "riven_boulder": ("A huge round grey boulder split by a deep crack down the middle.", 44, "block"),
    # small things you walk over: natural GROUPS, about a square, with variants (use them in clusters, calm ground between)
    "tuft": ("A clump of several tufts of green grass blades, a small loose group.", 28, "flat"),
    "tuft_2": ("A loose group of tall light green grass tufts with one tiny white flower.", 30, "flat"),
    "tuft_3": ("A small tuft of green grass blades.", 14, "flat"),
    "flowers": ("A loose patch of many small yellow and white wild flowers with green leaves, a natural wide "
                "group seen from above.", 36, "flat"),
    "flowers_2": ("A loose patch of several red poppy flowers with green leaves, a natural wide group seen from "
                  "above.", 34, "flat"),
    "flowers_3": ("A loose patch of small blue bell flowers with green leaves, a natural wide group seen from "
                  "above.", 32, "flat"),
    "pebbles": ("Five small grey pebbles of different sizes scattered loosely, seen from above.", 32, "flat"),
    "pebbles_2": ("Three grey stones of different sizes, one bigger and two tiny, lying apart, seen from "
                   "above.", 24, "flat"),
    "pebbles_3": ("Four small grey and brown pebbles of different shapes scattered loosely with gaps "
                   "between them, seen from above.", 32, "flat"),
    "leaves": ("Seven separate fallen autumn leaves, orange and brown, lying flat and scattered apart "
                "with gaps between them, seen from above.", 36, "flat"),
    "leaves_2": ("Five separate fallen maple leaves, yellow and red-brown, lying flat and scattered far "
                  "apart, seen from above.", 38, "flat"),
    "mushrooms": ("A ring of six small red mushrooms with white spots, a fairy ring seen from above.", 38, "flat"),
    "mushrooms_2": ("A small group of four brown and tan mushrooms of different sizes.", 28, "flat"),
    "puddle": ("A small flat rain puddle: one smooth irregular blob of soft powder-blue water, soft "
                "and pale, low contrast, no rim, no mud, no stones, seen exactly from above.", 30, "flat"),
    "puddle_2": ("A long flat rain puddle: one smooth irregular kidney-shaped blob of soft powder-blue "
                  "water, pale and calm, no rim, no mud, no stones, seen exactly from above.", 38, "flat"),
    "twigs": ("Two small broken brown twigs lying flat.", 16, "flat"),
    "clover": ("A flat patch of green clover leaves, a loose group seen from above.", 28, "flat"),
    "stone_flat": ("One flat grey stepping stone seen from above.", 18, "flat"),

    # ---- the Weepingwold: a wet, grieving forest (accent soft green 8bbd5a)
    "weepingwold_willow": ("A big weeping willow tree: a wide dome of long hanging leaf curtains in fresh bright "
                           "leaf-green, drooping almost to the ground, a thick dark brown trunk showing in the "
                           "middle.", 104, "tree"),
    "weepingwold_willow_2": ("A tall slim weeping willow tree: a narrow crown of long drooping yellow-green leaf "
                             "strands, a bent brown trunk with roots.", 82, "tree"),
    "weepingwold_willow_3": ("A small young weeping willow tree with a round drooping crown of fresh light green "
                             "leaves and a thin brown trunk.", 66, "tree"),
    "weepingwold_mossy_tree": ("An old gnarled forest tree: a wide deep forest-green leafy crown in three shades of "
                               "green, a thick twisted brown trunk covered in green moss, big roots.", 98, "tree"),
    "weepingwold_mossy_tree_2": ("A tall old beech tree with a lumpy deep green crown with a few yellow leaves, a "
                                 "smooth grey trunk with moss at the foot.", 80, "tree"),
    "weepingwold_grieving_oak": ("A giant ancient oak tree, the oldest tree of the forest: a huge wide crown of rich "
                                 "mid-green leaves in three shades with sunlit light green tops, an enormous gnarled "
                                 "warm brown trunk whose bark forms a gentle sad sleeping face with closed eyes, thick "
                                 "spreading roots, a little hanging moss.", 196, "tree"),
    "weepingwold_hollow_stump": ("A wide old hollow tree stump with a dark round hole in its front, green moss on "
                                 "top, a few small tan mushrooms on its side.", 60, "block"),
    "weepingwold_standing_stone": ("A tall narrow old standing stone, grey and weathered, half covered in green "
                                   "moss, with one simple carved spiral.", 34, "block"),
    "weepingwold_woodcutter_hut": ("A small woodcutter's log cabin: a front wall of round dark brown logs with a "
                                   "plank door in the middle and one small warm glowing yellow window, a steep roof "
                                   "of mossy green wooden shingles, a stone chimney, a stack of firewood beside "
                                   "it.", 132, "house"),
    "weepingwold_mossy_rock": ("A big rounded grey boulder with a thick cap of bright green moss.", 44, "block"),
    "weepingwold_mossy_rock_2": ("Two low grey rocks side by side, covered in green moss, a tiny fern between "
                                 "them.", 50, "block"),
    "weepingwold_fern_bush": (FERN, 46, "block"),
    "weepingwold_fern_bush_2": (FERN, 52, "block"),
    "weepingwold_mossy_log": ("A fallen tree log lying on its side, covered in thick green moss, with small ferns "
                              "growing on it.", 64, "block"),
    # small things you walk over
    "weepingwold_toadstools": ("A small group of five toadstools of different sizes with pale cream stems and "
                               "soft green spotted caps.", 40, "flat"),
    "weepingwold_toadstool_ring": (RING, 38, "flat"),
    "weepingwold_toadstool_ring_2": (RING, 34, "flat"),
    "weepingwold_ferns": ("Three small bracken ferns close together, feathery green fronds with tiny leaflets, "
                          "seen from the side.", 34, "flat"),
    "weepingwold_ferns_2": ("Two small light yellow-green ferns with feathery fronds and curled tips, seen from "
                            "the side.", 30, "flat"),
    "weepingwold_ferns_3": ("One small feathery green fern frond plant, seen from the side.", 18, "flat"),
    "weepingwold_moss_patch": ("A flat soft cushion of bright green moss, an irregular round patch seen exactly "
                               "from above.", 32, "flat"),
    "weepingwold_moss_patch_2": ("A flat irregular splat of soft light green moss with three tiny cream flowers "
                                 "on it, seen exactly from above.", 36, "flat"),
    "weepingwold_fallen_leaves": ("Seven separate fallen willow leaves, long and narrow, yellow and light green, "
                                  "lying flat and scattered apart with gaps between them, seen from above.", 36, "flat"),
    "weepingwold_fallen_leaves_2": ("Six separate fallen oak leaves, golden yellow and warm orange, lying flat "
                                    "and scattered far apart, seen from above.", 36, "flat"),
    "weepingwold_fallen_leaves_3": ("Three small fallen yellow leaves lying flat and apart, seen from above.", 22, "flat"),
    "weepingwold_puddle": (PUDDLE, 30, "flat"),
    "weepingwold_puddle_2": (PUDDLE, 38, "flat"),
}

# name: (what, target colour, contrast kept 0..1, variants). The colours are lifted (bright, a little yellow): the
# game's dusk tint (RealmLight.TINT, x0.54 0.52 0.72 at gloom 0) darkens and blues everything it draws.
GROUNDS = {
    "grass": ("Short meadow grass, soft mid green, a few tiny lighter blades.", (138, 190, 92), 0.42, 3),
    "forest_floor": ("Forest floor: dark green moss and short grass with tiny brown leaves.", (108, 154, 86), 0.42, 3),
    "dirt_road": ("Trodden earth path: warm light brown packed dirt with tiny pebbles.", (218, 170, 106), 0.40, 3),
    "cobblestone": ("Village cobblestones: small rounded warm grey paving stones, tightly packed.", (190, 182, 164), 0.55, 2),
    "cliff": ("The flat top of a rock plateau: warm grey stone slabs with soft cracks, patches of green moss and "
              "a few small loose stones.", (180, 168, 138), 0.5, 3),
    "rocky_ground": ("Rough stony ground: grey-brown gravel and small stones.", (164, 152, 136), 0.45, 2),
    # the Weepingwold (its `paint:` lines: grass -> moss, forest_floor -> leaf litter)
    "weepingwold_ground_moss": ("A plain even carpet of short soft moss, cool green, with tiny darker and lighter "
                                "specks only, completely flat and uniform, no bushes, no plants, no clumps.",
                                (108, 184, 114), 0.60, 3),
    "weepingwold_ground_leaf_litter": ("Forest floor of wet fallen leaves: warm brown earth covered with small "
                                       "flat brown and dull yellow leaves.", (184, 142, 92), 0.42, 3),
}

FOOT = {"house": (0.05, 0.42), "block": (0.08, 0.5), "gate": (0.08, 0.5)}      # kind: (inset as a share of the width, depth as a share of the height)
GATE_TALL = 1.3               # a gate sprite is at most this many times as tall as wide
SPILL_HUE = 16                # hue steps (of 256) round the key colour that count as its spill
VARIANT_LIGHT = (1.0, 1.05, 0.93)      # a ground's 2nd variant is a bit lighter, its 3rd a bit darker: gentle patches
OUTLINE = 0.38                # the outline is the neighbouring colour times this
SHADOW = (24, 22, 46, 70)     # the contact shadow (r, g, b, alpha at its middle)
LIGHT_RADIUS = {"lamppost": 80, "campfire": 72, "smithy": 60, "waystone": 40, "mine_mouth": 36}
LIT = ("cottage_a", "cottage_b", "cottage_c", "tavern", "weepingwold_woodcutter_hut") + tuple(LIGHT_RADIUS)      # only these glow


def master_palette():
    """The set's one palette: 13 earthy hues x 2 strengths x 6 values, plus 8 warm greys."""
    out = []
    for hue in (0, 18, 32, 45, 62, 90, 120, 150, 185, 212, 245, 278, 320):
        for sat in (0.30, 0.56):
            for k, val in enumerate((0.17, 0.31, 0.46, 0.61, 0.77, 0.92)):
                s = sat * (1.0 - 0.35 * max(0, k - 3) / 2)        # the brightest steps wash out a little
                out.append([round(255 * v) for v in colorsys.hsv_to_rgb(hue / 360, s, val)])
    out += [[round(255 * v * w) for w in (1.0, 0.97, 0.93)] for v in (0.1, 0.22, 0.34, 0.47, 0.6, 0.73, 0.86, 0.97)]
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


def cmd_paint(names, seed, redo):
    os.makedirs(RAW, exist_ok=True)
    took = []
    for name in names:
        if name in SPEC:
            jobs = [(name, " ".join([SPEC[name][0], LANDS.get(land_of(name), ""), STYLE]), SEEDS.get(name, seed))]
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


def to_palette(rgb):
    """Every colour -> the nearest master colour (after one shared grade: a little less colour, no black)."""
    a = rgb.astype(np.float32)
    grey = a.mean(axis=-1, keepdims=True)
    a = grey + (a - grey) * 0.9
    a = 26 + a * (236 - 26) / 255.0
    flat = a.reshape(-1, 3)
    w = np.array([0.9, 1.2, 0.8], dtype=np.float32)
    idx = np.concatenate([np.argmin((((flat[i:i + 4096, None, :] - MASTER[None]) * w) ** 2).sum(-1), axis=1)
                          for i in range(0, len(flat), 4096)])
    return MASTER[idx].reshape(rgb.shape).astype(np.uint8)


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
    lab = label(np.asarray(Image.fromarray(warm).filter(ImageFilter.MaxFilter(5))))     # a window's panes are one light
    out = []
    for k in range(1, lab.max() + 1):
        ys, xs = np.nonzero(lab == k)
        if len(ys) >= 6:
            out.append((len(ys), [int(xs.mean()), int(ys.mean()), LIGHT_RADIUS.get(name, 44)]))
    out.sort(reverse=True)
    return [l for _, l in out[:1 if name in LIGHT_RADIUS else 4]]


def foot_of(kind, w, h):
    if kind == "flat":
        return []
    if kind == "tree":
        fw = max(12, round(w * 0.22))
        return [(w - fw) // 2, h - 12, fw, 12]
    if kind in ("post", "fence"):
        return [0, h - 10, w, 10]
    inset, depth = FOOT[kind]
    d = round(h * depth)
    return [round(w * inset), h - d, w - 2 * round(w * inset), d]


def build_prop(name):
    what, width, kind = SPEC[name][:3]
    cut = cut_out(Image.open(raw_path(name)))
    if cut is None:
        return None
    if kind == "gate" and cut.height > GATE_TALL * cut.width:        # a gate's variants: about one height (its bottom kept)
        cut = cut.crop((0, cut.height - round(GATE_TALL * cut.width), cut.width, cut.height))
    rgb, solid = scale_to(cut, width - 2)
    rgb, solid = outline(to_palette(rgb), solid)
    h, w = solid.shape
    sprite = Image.fromarray(np.dstack([rgb, solid * 255]).astype(np.uint8))
    foot = foot_of(kind, w, h)
    pad = 0
    if kind != "flat":                                   # the same soft contact shadow under everything that stands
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
            "front": 0, "lights": lights_of(rgb, solid, name), "foot": foot,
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
        a = np.array(colour, dtype=np.float32) * VARIANT_LIGHT[k] + (a - a.mean(axis=(0, 1))) * keep       # its colour, calm
        a = np.round(np.clip(a, 0, 255) / 6.0) * 6.0                                    # a few flat steps: pixel art, not a photo
        os.makedirs(os.path.join(SET, "ground"), exist_ok=True)
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(SET, "ground", f + ".png"))
        made.append(f)
    return made


def cmd_build(names):
    for name in names:
        if name in GROUNDS:
            print("%-18s ground: %s" % (name, " ".join(build_ground(name)) or "no raw picture"))
        elif os.path.exists(raw_path(name)):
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
    cols, cell_w, cell_h = 8, 210, 230
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h))
    for y in range(0, sheet.height, 256):
        for x in range(0, sheet.width, 256):
            sheet.paste(grass, (x, y))
    for k, n in enumerate(names):
        pic = Image.open(os.path.join(SET, "props", n + ".png")).convert("RGBA")
        x = k % cols * cell_w + (cell_w - pic.width) // 2
        y = k // cols * cell_h + cell_h - 14 - pic.height
        sheet.alpha_composite(pic, (x, y))
    sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
    d = ImageDraw.Draw(sheet)
    for k, n in enumerate(names):
        d.text((k % cols * cell_w * 2 + 6, (k // cols + 1) * cell_h * 2 - 22), n, fill=(255, 255, 255))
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
