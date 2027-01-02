#!/usr/bin/env python3
"""cave_layers.py: paints and builds the layers of a cave (shadowfall/caves/LAYERS.md), on this Mac.

A cave with levels/polish/<cave>/art.json (what to paint, how the rock looks) and scene.json (what the game
shows: layers, set pieces, lights, specks) gets depth, natural outlines and life. The pictures are made here:

  python3 shadowfall/tools/cave_layers.py paint CAVE [NAME ...] [--redo]   the raw pictures (mflux, slow: use heavy.sh)
  python3 shadowfall/tools/cave_layers.py build CAVE                       raw -> pieces/, layers/, painted.webp
  python3 shadowfall/tools/cave_layers.py cut CAVE                         raw -> pieces/ only (a kit has no layers)
  python3 shadowfall/tools/cave_layers.py sheet CAVE OUT.png               every cut piece on one sheet, with names

CAVE is a file name without .txt (01_the_easy_moss_cave). Needs Pillow and numpy; mflux as in gemini_next.py.
Everything painted stays out of git (levels/polish/.gitignore); art.json and scene.json are kept.

How the rock is drawn (build): the cave file's # and F squares are the mask. Its outline is rounded and
wobbled by up to a quarter square (never where you stand: tops stay flat), filled with a painted texture
through a short colour ramp, lit at the rim and dark inside, with a mossy cap on top, hanging strands below
and a dark outline. Ledges (=) are drawn as beams. A `format: 3` cave (levels/v3/) draws its elements in the game (v3_look.gd) from its kit's
pieces, levels/polish/_kit_<kit>/; art.json `"piece_style"` replaces the words every piece gets, a piece's
`"ramp"` maps it onto that ramp, `"fade"` melts a hanging piece's top into the rock, `"marks"` keeps only the dark cuts of a picture, `"kind": "seam"` is ore set into the rock (its edges melt into it), and `"kind": "strip"` is a bark the game bends along a root. `regions` give parts of the cave another material.
"""
import argparse
import glob
import json
import os
import re
import subprocess
import sys
import time

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LEVELS = os.environ.get("CAVE_LAYERS_LEVELS", os.path.join(ROOT, "levels"))
MFLUX = os.path.expanduser("~/.local/bin/mflux-generate-flux2")
MODELS = "~/.cache/huggingface/hub/models--mflux-community--flux2-klein-4b-mflux-q8/snapshots/*"
T = 32                         # a square, in game pixels
VIEW = (960, 540)
PIECE = ("Game asset sprite for a 2D side-view platform adventure game, like a richly hand-painted modern "
         "pixel-art adventure game. Seen exactly from the side, flat, no perspective. Detailed hand-painted pixel "
         "art, crisp pixels, a dark outline of even thickness all around, 4 shades per colour, light from the top "
         "left. Dark fantasy: weathered, worn and old, melancholy and beautiful, muted earthy colours, strong light and shadow, still clearly readable. One "
         "single object, centred, the whole object inside the frame with a margin. No ground, no floor, no base, "
         "no shadow. The background is one flat solid pure magenta colour (#FF00FF) everywhere. No text, no "
         "people, no animals.")
TEXTURE = ("Seamless tileable texture for a 2D side-view platform adventure game, seen straight on, flat. "
           "Hand-painted pixel art, even flat light, clear medium contrast, small detail only, no big shapes, no "
           "objects, no shadows, no border, no text. It fills the whole picture edge to edge.")
WIDE = ("Far background painting for a 2D side-view platform adventure game. Hand-painted pixel art, soft and "
        "hazy, everything far away and small, low contrast, dim moody light, dark fantasy, melancholy and mysterious, muted colours. No characters, "
        "no animals, no text, no foreground, no floor, nothing close to the viewer.")
SOLID = "#F"
SPILL = 16


def polish(cave):
    return os.path.join(LEVELS, "polish", cave)


def cave_rows(cave):
    """The cave's drawing: every line of its file that is not a `key: value` setting."""
    for path in glob.glob(os.path.join(LEVELS, "*", cave + ".txt")):
        rows = [l.rstrip("\n") for l in open(path, encoding="utf-8")]
        rows = [re.sub("(?<==)#(?==)", ".", r) for r in rows if r and ":" not in r]      # a tally beam's stone is no rock: the game draws it
        if os.sep + "v3" + os.sep in path:
            rows = [r.replace("F", ".") for r in rows]      # a web curtain is air: the game hangs it
        width = max(len(r) for r in rows)
        return [r.ljust(width, ".") for r in rows]
    sys.exit("no cave file named %s.txt under %s" % (cave, LEVELS))


def load(cave, name):
    with open(os.path.join(polish(cave), name), encoding="utf-8") as f:
        return json.load(f)


def rgb(hexa):
    return [int(hexa[i:i + 2], 16) for i in (0, 2, 4)]


# ---------------------------------------------------------------- painting (mflux)

def model():
    found = sorted(glob.glob(os.path.expanduser(MODELS)))
    return found[0] if found else ""


def cmd_paint(cave, names, redo):
    art = load(cave, "art.json")
    raw = os.path.join(polish(cave), "raw")
    os.makedirs(raw, exist_ok=True)
    for name, p in art["paint"].items():
        out = os.path.join(raw, name + ".png")
        if (names and name not in names) or (os.path.exists(out) and not redo and not (names and name in names)):
            continue
        kind = p.get("kind", "piece")
        size = p.get("size", {"piece": [512, 512], "texture": [512, 512], "wide": [1024, 576], "strip": [384, 768], "seam": [512, 512]}[kind])
        style = {"piece": art.get("piece_style", PIECE), "texture": TEXTURE, "wide": WIDE, "strip": TEXTURE, "seam": art.get("piece_style", PIECE)}[kind]
        if p.get("alive"):                                    # a little creature
            style = style.replace(" No text, no people, no animals.", " One small wild creature, no text.")
        text = "%s %s %s" % (p["words"], art.get("style", "") if kind not in ("texture", "strip") else "", style)
        if os.path.exists(out):
            os.remove(out)
        t = time.time()
        r = subprocess.run([MFLUX, "--model", model(), "--base-model", "flux2-klein-4b", "--prompt", text,
                            "--width", str(size[0]), "--height", str(size[1]), "--steps", "4",
                            "--seed", str(p.get("seed", 7)), "--output", out],
                           env=dict(os.environ, HF_HUB_OFFLINE="1"), capture_output=True, text=True, check=False)
        ok = r.returncode == 0 and os.path.exists(out)
        print("%-22s %s %.0f s" % (name, "ok" if ok else "NO PICTURE: " + (r.stderr or "").strip()[-200:], time.time() - t),
              flush=True)


# ---------------------------------------------------------------- cutting a piece out of its magenta

def label(mask):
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


def cut_out(img, parts=False):
    """The magenta background -> see-through, specks dropped, pink fringe eaten, cropped. parts: keep every
    big part (a string of lanterns), else only what hangs together with the biggest."""
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    hsv = np.asarray(img.convert("RGB").convert("HSV")).astype(np.float32)
    corners = np.concatenate([hsv[:12, :12], hsv[:12, -12:], hsv[-12:, :12], hsv[-12:, -12:]]).reshape(-1, 3)
    hue = np.median(corners[:, 0])
    away = np.abs((hsv[..., 0] - hue + 128) % 256 - 128)
    if not (195 < hue < 252):          # the object covers the corners: the background is still the pink
        pink = (hsv[..., 0] > 195) & (hsv[..., 0] < 252) & (hsv[..., 1] > 90) & (hsv[..., 2] > 120)
        if pink.mean() > 0.05:
            hue = np.median(hsv[..., 0][pink])
            away = np.abs((hsv[..., 0] - hue + 128) % 256 - 128)
    key = (away < 14) & (hsv[..., 1] > 140) & (hsv[..., 2] > 100)
    solid = np.asarray(Image.fromarray((~key * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))) > 0
    lab = label(solid)
    if lab.max() == 0:
        return None
    sizes = np.bincount(lab.ravel())[1:]
    keep = np.isin(lab, [k + 1 for k, n in enumerate(sizes) if n >= (0.02 if parts else 0.08) * sizes.max()])
    pink = keep & (away < SPILL) & (hsv[..., 1] > 60) & (hsv[..., 2] > 60)
    near = lambda m: np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)   # noqa: E731
    out = ~keep
    for _ in range(40):                                    # the pink halo that touches the outside goes
        grow = pink & near(out)
        if not grow.any():
            break
        out |= grow
        pink &= ~grow
    keep = ~out
    for _ in range(40):                                    # pink inside: the colour next to it
        if not pink.any():
            break
        clean = keep & ~pink
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            fill = pink & np.roll(clean, step, axis)
            a[fill] = np.roll(a, step, axis)[fill]
            pink &= ~fill
    out = Image.fromarray(np.dstack([a, keep * 255.0]).astype(np.uint8))
    return out.crop(out.getbbox())


def scale_to(img, width, edge_light=0.36):
    """Shrinks to `width` px wide (premultiplied), hard edge, then a 1-px dark outline of its own colour."""
    h = max(1, round(img.height * width / img.width))
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255.0
    small = np.asarray(Image.fromarray(a.astype(np.uint8)).resize((width, h), Image.LANCZOS)).astype(np.float32)
    alpha = small[..., 3:]
    col = np.clip(np.where(alpha > 0, small[..., :3] * 255.0 / np.maximum(alpha, 1), 0), 0, 255).astype(np.uint8)
    solid = alpha[..., 0] > 127
    col = np.pad(col, ((1, 1), (1, 1), (0, 0)))
    solid = np.pad(solid, 1)
    out, mask = col.copy(), solid.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        edge = np.roll(solid, (dy, dx), axis=(0, 1)) & ~solid & ~mask
        out[edge] = (np.roll(col, (dy, dx), axis=(0, 1))[edge] * edge_light).astype(np.uint8)
        mask |= edge
    return Image.fromarray(np.dstack([out, mask * 255]).astype(np.uint8))


def tapered(cut, start, end):
    """A root that was painted as a post: from `start` of its height it narrows to `end` of its width, bending a little."""
    a = np.asarray(cut)
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    for y in range(h):
        k = max(0.0, (y / h - start) / (1.0 - start))
        s = 1.0 - (1.0 - end) * k ** 1.3
        mid = w / 2.0 + np.sin(k * 5.0) * w * 0.05 * k
        x = ((np.arange(w) - mid) / s + w / 2.0).round().astype(int)
        ok = (x >= 0) & (x < w)
        out[y, ok] = a[y, x[ok]]
    return Image.fromarray(out)


def graded(img, p, ramps=None):
    """A piece's own grade: ramp [name, share] (its light and dark on the cave's colours), light (x),
    tint [hex, share], silhouette alpha."""
    a = np.asarray(img).astype(np.float32)
    if ramps and "ramp" in p:
        name, share = p["ramp"]
        stops = np.array([rgb(c) for c in ramps[name]], dtype=np.float32)
        lum = a[..., :3] @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
        on = a[..., 3] > 0
        lo, hi = np.percentile(lum[on], 3), np.percentile(lum[on], 97)
        v = np.clip((lum - lo) / max(hi - lo, 1), 0, 1) * (len(stops) - 1)
        col = np.stack([np.interp(v, np.arange(len(stops)), stops[:, k]) for k in range(3)], axis=-1)
        a[..., :3] += (col - a[..., :3]) * share
    if "tint" in p:
        a[..., :3] += (np.array(rgb(p["tint"][0])) - a[..., :3]) * p["tint"][1]
    a[..., :3] *= p.get("light", 1.0)
    a[..., 3] *= p.get("alpha", 1.0)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def seam(img, p, ramps):
    """Ore set into the rock: a cut through the ground (crack in the middle) whose edges melt into the cave's own
    rock. p: "box" [left, top, right, bottom] of the raw picture, "lip" the y of the ground's surface in it, "w" its
    width in game px. Returns the piece and its gold alone (which glints through the dark)."""
    l, t, r, b = p["box"]
    w, h = p.get("w", 48), round((b - t) * p.get("w", 48) / (r - l))
    raw = np.asarray(img.convert("RGB").crop((l, t, r, b))).astype(np.float32)
    air = (np.minimum(raw[..., 0], raw[..., 2]) - raw[..., 1] > 46) & (raw[..., 2] > 50)
    col = np.where(air[..., None], np.array([9, 6, 5], dtype=np.float32), raw)              # an open crack is black inside
    small = np.asarray(Image.fromarray(col.astype(np.uint8)).resize((w, h), Image.LANCZOS)).astype(np.float32)
    open_ = np.asarray(Image.fromarray((air * 255).astype(np.uint8)).resize((w, h), Image.BOX)).astype(np.float32) / 255 > 0.5
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    lip = (p["lip"] - t) * h / (b - t)                                                      # the surface, in game px
    gold = (small[..., 0] - small[..., 2] > 58) & (small[..., 1] - small[..., 2] > 34)
    lum = small @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    stops = np.array([rgb(c) for c in ramps["earth"]], dtype=np.float32)
    v = np.clip(lum / 135.0, 0, 1) * (len(stops) - 1)
    rock = np.stack([np.interp(v, np.arange(len(stops)), stops[:, k]) for k in range(3)], axis=-1)
    deep = np.clip(1.0 - (y - lip) / (h - lip), 0, 1)[..., None]
    out = np.where(gold[..., None], small * (0.72 + 0.28 * deep), rock * (0.45 + 0.55 * deep))
    side = np.abs(x - w / 2 + 0.5) / (w / 2)
    down = np.clip((y - lip) / (h - lip), 0, 1)
    rough = noise(h, w, 5, 3) * 0.30 - 0.15
    alpha = np.clip((1.0 - np.maximum(side ** 1.3, down ** 1.5) + rough) * 2.6, 0, 1)      # melts at the sides and below
    alpha = np.where(open_ & (y < lip + 1.5), 0, alpha)
    alpha = np.where(gold & (side < 0.62) & (down < 0.93), 1.0, alpha)
    whole = np.dstack([out, alpha * 255.0])
    only = np.dstack([small, gold * (alpha > 0.5) * 255.0])
    return [Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)) for a in (whole, only)]


def cut_pieces(cave, art):
    raw, out = os.path.join(polish(cave), "raw"), os.path.join(polish(cave), "pieces")
    os.makedirs(out, exist_ok=True)
    done = {}
    for name, p in art["paint"].items():
        src = os.path.join(raw, name + ".png")
        if p.get("kind") == "strip" and os.path.exists(src):          # mirrored down its length, so it repeats
            img = graded(Image.open(src).convert("RGBA").resize((p.get("w", 32), 128), Image.LANCZOS), p, art.get("ramps"))
            two = Image.new("RGBA", (img.width, 256))
            two.paste(img, (0, 0))
            two.paste(img.transpose(Image.FLIP_TOP_BOTTOM), (0, 128))
            two.save(os.path.join(out, name + ".webp"), lossless=True)
        if p.get("kind") == "seam" and os.path.exists(src):
            for tail, img in zip(("", "_gold"), seam(Image.open(src), p, art.get("ramps"))):
                img.save(os.path.join(out, re.sub(r"(_\d+)?$", lambda m: tail + (m.group(1) or ""), name, count=1) + ".webp"), lossless=True)
            continue
        if p.get("kind", "piece") != "piece" or not os.path.exists(src):
            continue
        cut = cut_out(Image.open(src), p.get("parts", False))
        if cut is None:
            print("  nothing left of", name)
            continue
        if p.get("crop"):                                  # [left, top, right, bottom] shares of the cut picture
            l, t, r, b = p["crop"]
            cut = cut.crop((int(l * cut.width), int(t * cut.height), int(r * cut.width), int(b * cut.height)))
            cut = cut.crop(cut.getbbox())
        if p.get("taper"):
            cut = tapered(cut, *p["taper"])
        if p.get("rot"):                                   # painted the wrong way up
            cut = cut.rotate(p["rot"], expand=True)
        if p.get("h"):                                     # its height in game px, else its own shape is kept
            cut = cut.resize((cut.width, round(cut.width * p["h"] / p.get("w", 64))), Image.LANCZOS)
        img = graded(scale_to(cut, p.get("w", 64), p.get("edge", 0.36)), p, art.get("ramps"))
        if p.get("fade") or p.get("marks"):
            a = np.asarray(img).astype(np.float32)
            if p.get("fade"):                              # its top this share of it melts away: it comes out of the rock
                a[..., 3] *= np.clip(np.arange(a.shape[0])[:, None] / (p["fade"] * a.shape[0]), 0, 1) ** 1.5
            if p.get("marks"):                             # only the dark cuts in it, for any wall; their right lip catches light
                cuts = (a[..., :3].max(-1) < p["marks"]) & (a[..., 3] > 0)
                cuts[:3], cuts[-3:], cuts[:, :3], cuts[:, -3:] = False, False, False, False      # not the picture's own outline
                lip = np.roll(cuts, 1, 1) & ~cuts
                a = np.dstack([np.where(lip[..., None], np.array([120, 92, 66]), np.array([12, 7, 5])), cuts * 230.0 + lip * 120.0])
            img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        img.save(os.path.join(out, name + ".webp"), lossless=True)
        done[name] = img
    return done


# ---------------------------------------------------------------- the rock

def noise(h, w, scale, seed):
    """Smooth value noise in 0..1."""
    rng = np.random.default_rng(seed)
    small = rng.random((h // scale + 3, w // scale + 3)).astype(np.float32)
    big = Image.fromarray((small * 255).astype(np.uint8)).resize(((w // scale + 3) * scale, (h // scale + 3) * scale), Image.BICUBIC)
    return np.asarray(big).astype(np.float32)[:h, :w] / 255.0


def blur(a, sigma):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(sigma))).astype(np.float32) / 255.0


def run_up(m):
    """For every pixel: how many rock pixels from here up to the nearest air above (0 in air)."""
    out = np.zeros(m.shape, dtype=np.float32)
    row = np.full(m.shape[1], 999.0, dtype=np.float32)       # above the picture is rock
    for y in range(m.shape[0]):
        row = np.where(m[y], row + 1.0, 0.0)
        out[y] = row
    return out


def depths(m):
    """Distance to the air above, below, left and right (pixels of rock)."""
    return (run_up(m), run_up(m[::-1])[::-1], run_up(m.T).T, run_up(m.T[::-1])[::-1].T)


def tiled(path, h, w, size, wrap=False):
    """A painted texture as luminance 0..1, mirrored so it tiles, stretched to full contrast. wrap: not mirrored (stones
    mirrored at a seam make crosses) but laid over its own edge where it fits best."""
    if not os.path.exists(path):                           # not painted yet: plain grain
        return noise(h, w, 4, 1) * 0.5 + noise(h, w, 16, 2) * 0.5
    lap = size // 5 if wrap else 0
    g = Image.open(path).convert("L").resize((size + lap, size + lap), Image.LANCZOS)
    a = np.asarray(g).astype(np.float32)
    lo, hi = np.percentile(a, 2), np.percentile(a, 98)
    a = np.clip((a - lo) / max(hi - lo, 1), 0, 1)
    if wrap:
        for _ in range(2):                                 # its right edge, then (turned) its lower one
            cost = (a[:, :lap] - a[:, -lap:]) ** 2 + 0.02        # the line where the two copies differ least
            for y in range(1, len(cost)):
                up = np.pad(cost[y - 1], 1, constant_values=1e9)
                cost[y] += np.minimum.reduce([up[:-2], up[1:-1], up[2:]])
            at = [int(cost[-1].argmin())]
            for y in range(len(cost) - 2, -1, -1):
                x = max(at[-1] - 1, 0)
                at.append(x + int(cost[y, x:at[-1] + 2].argmin()))
            cut = np.arange(lap)[None, :] > np.array(at[::-1])[:, None]
            a = np.hstack([np.where(cut, a[:, :lap], a[:, -lap:]), a[:, lap:-lap]]).T
        return np.tile(a, (h // a.shape[0] + 1, w // a.shape[1] + 1))[:h, :w]
    a = np.vstack([np.hstack([a, a[:, ::-1]]), np.hstack([a[::-1], a[::-1, ::-1]])])
    return np.tile(a, (h // a.shape[0] + 1, w // a.shape[1] + 1))[:h, :w]


def ramp_colours(art, name, v):
    """v 0..1 -> the ramp's colours (hard steps, a little dither)."""
    ramp = np.array([rgb(c) for c in art["ramps"][name]], dtype=np.float32)
    idx = np.clip((v * len(ramp)).astype(int), 0, len(ramp) - 1)
    return ramp[idx]


def materials(art, rows):
    """Per square: the index of its material (0 = the default; regions later in the list win)."""
    base = dict(art["terrain"])
    regions = base.pop("regions", [])
    mats = [base] + [dict(base, **r) for r in regions]
    grid = np.zeros((len(rows), len(rows[0])), dtype=np.int32)
    for i, r in enumerate(regions):
        c0, r0, c1, r1 = r["rect"]
        grid[r0:r1 + 1, c0:c1 + 1] = i + 1
    return mats, grid


def terrain(cave, art, rows, seed=3):
    """The rock as an RGBA picture, and its pixel mask."""
    raw = os.path.join(polish(cave), "raw")
    hh, ww = len(rows), len(rows[0])
    H, W = hh * T, ww * T
    cells = np.array([[ch in SOLID for ch in row] for row in rows])
    mats, grid = materials(art, rows)
    m0 = np.kron(cells, np.ones((T, T), dtype=bool))
    pad = np.pad(m0.astype(np.float32), 24, mode="edge")
    soft = blur(pad, 7.0)[24:-24, 24:-24]
    wob = np.clip((noise(H, W, 16, seed) - 0.5) * 0.4 + (noise(H, W, 56, seed + 1) - 0.5) * 1.0, -0.46, 0.46)   # up to about 8 px
    amount = np.kron(np.array([[mats[g].get("wobble", 1.0) for g in row] for row in grid], dtype=np.float32), np.ones((T, T), dtype=np.float32))
    flat = np.zeros((H, W), dtype=np.float32)                 # where you stand: no wobble
    for r in range(hh):
        for c in range(ww):
            if cells[r, c] and r > 0 and not cells[r - 1, c]:
                flat[max(0, r * T - 9):r * T + 9, c * T:(c + 1) * T] = 1.0
    amount = blur(np.clip(amount, 0, 1), 6) * (1.0 - blur(flat, 3))
    m = (soft + wob * amount) > 0.5
    up, down, left, right = depths(m)
    d = np.minimum(np.minimum(up, down), np.minimum(left, right))
    big_mat = np.kron(grid, np.ones((T, T), dtype=np.int32))   # one material runs into the next along a ragged line
    sy = np.clip(np.arange(H)[:, None] + (noise(H, W, 40, seed + 8) - 0.5) * 90 + (noise(H, W, 7, seed + 9) - 0.5) * 26, 0, H - 1).astype(int)
    sx = np.clip(np.arange(W)[None, :] + (noise(H, W, 40, seed + 10) - 0.5) * 90 + (noise(H, W, 7, seed + 11) - 0.5) * 26, 0, W - 1).astype(int)
    big_mat = big_mat[sy, sx]
    out = np.zeros((H, W, 4), dtype=np.float32)
    grain = noise(H, W, 3, seed + 2)
    capn = noise(H, W, 9, seed + 3)
    rng = np.random.default_rng(seed + 4)
    rimn = noise(H, W, 40, seed + 5)
    yy, xx = np.mgrid[0:H, 0:W]
    strata = np.clip(noise(H, W, 70, seed + 6) * 0.6 + 0.4 * (0.5 + 0.5 * np.sin((yy + 0.35 * xx) / 13.0 + 6.0 * noise(H, W, 90, seed + 7))), 0, 1)
    for i, mat in enumerate(mats):
        here = m & (big_mat == i)
        if not here.any():
            continue
        lum = tiled(os.path.join(raw, mat["texture"] + ".png"), H, W, mat.get("grain", 192))
        inside = blur(np.pad(m.astype(np.float32), 48, mode="edge"), float(mat.get("rim", 46)) / 2.4)[48:-48, 48:-48]
        rim = np.clip((1.0 - inside) * 2.0 * (0.75 + 0.5 * rimn), 0, 1)       # 1 at the edge, 0 deep inside
        deep = mat.get("deep", 0.10) * (0.5 + 1.4 * strata)        # inside: dark, with faint slanting bands
        v = (deep + (1 - deep) * rim ** 1.25) * (0.30 + 0.70 * lum)
        v += 0.22 * np.clip(1.0 - up / 14.0, 0, 1) - 0.16 * np.clip(1.0 - down / 12.0, 0, 1)
        v += (grain - 0.5) * 0.06
        col = ramp_colours(art, mat["ramp"], np.clip(v, 0, 0.999))
        cap = mat.get("cap")
        if cap:
            depth = cap.get("depth", 7) * (0.45 + 1.1 * capn)
            on = here & (up <= depth)
            cv = np.clip(1.0 - (up - 1) / np.maximum(depth, 1), 0, 1) * 0.75 + lum * 0.25
            col[on] = ramp_colours(art, cap["ramp"], np.clip(cv, 0, 0.999))[on]
        out[here, :3] = col[here]
        out[here, 3] = 255
        edge = here & (d <= 1.0)
        out[edge, :3] = np.array(rgb(art["ramps"][mat["ramp"]][0])) * 0.55
        if cap:                                               # blades on top, strands below
            lightest, dark = np.array(rgb(art["ramps"][cap["ramp"]][-2])), np.array(rgb(art["ramps"][cap["ramp"]][1]))
            ys, xs = np.nonzero(here & (up == 1) & (np.roll(m, 1, 0) == 0))
            for y, x in zip(ys, xs):
                if rng.random() < cap.get("blades", 0.3):
                    for k in range(1, rng.integers(2, 5)):
                        if y - k >= 0 and not m[y - k, x]:
                            out[y - k, x] = [*(lightest if k > 1 else dark), 255]
        strands = mat.get("strands", 0.0)
        if strands:
            tone = np.array(rgb(art["ramps"][mat.get("strand_ramp", mat["ramp"])][2]))
            ys, xs = np.nonzero(here & (down == 1) & (up > 6))
            for y, x in zip(ys, xs):
                if rng.random() < strands:
                    n = int(rng.integers(3, mat.get("strand_len", 16)))
                    for k in range(1, n):
                        if y + k < H and not m[y + k, x] and out[y + k, x, 3] == 0:
                            out[y + k, x] = [*(tone * (1.0 - 0.4 * k / n)), 255]
                        else:
                            break
    ledges(art, rows, out, rng)
    return out, m


def ledges(art, rows, out, rng):
    """= squares as beams: flat on top (that is where you stand), lumpy below."""
    spec = art["terrain"].get("ledge")
    if not spec:
        return
    ramp = [np.array(rgb(c), dtype=np.float32) for c in art["ramps"][spec["ramp"]]]
    thick = spec.get("thick", 9)
    for r, row in enumerate(rows):
        c = 0
        while c < len(row):
            if row[c] != "=":
                c += 1
                continue
            c0 = c
            while c < len(row) and row[c] == "=":
                c += 1
            x0, x1, y0 = c0 * T, c * T, r * T
            open_l = c0 > 0 and row[c0 - 1] not in SOLID
            open_r = c < len(row) and row[c] not in SOLID
            if spec.get("hang"):                               # held from above: a rope up to the rock from each free end
                for x, free in ((x0 + 5, open_l), (x1 - 6, open_r)):
                    y = y0 - 1
                    while free and y > 0 and y > y0 - spec.get("hang", 12) * T and out[y, x, 3] == 0:
                        xx = x + int(round(1.5 * np.sin(y * 0.05 + x)))
                        out[y, xx] = [*ramp[2 if (y // 3) % 2 else 1], 255]
                        out[y, xx + 1] = [*ramp[1], 255]
                        y -= 1
            for x in range(x0, x1):
                end = min(x - x0 if open_l else 99, x1 - 1 - x if open_r else 99)
                knot = max(0.0, np.sin(x * 0.045 + r * 1.7)) ** 6 * 5          # a knot now and then
                t = thick + int(2.5 * np.sin(x * 0.21) + 1.5 * np.sin(x * 0.07 + r) + knot) - (4 - end if end < 4 else 0)
                t = max(t, 4)
                for k in range(t):
                    grain_line = (k + int(2 * np.sin(x * 0.11 + k))) % 5 == 0
                    tone = ramp[-1] if k < 2 else ramp[-2] if k < 4 else ramp[3] if k < t * 0.6 else ramp[2]
                    if grain_line and 2 < k < t - 2:
                        tone = ramp[1]
                    if k == 0 or k >= t - 1 or end == 0:
                        tone = ramp[0] * 0.6
                    out[y0 + k, x] = [*tone, 255]
                if spec.get("strands", 0.0) and rng.random() < spec["strands"] and end > 1:
                    for k in range(int(rng.integers(3, 12))):
                        if out[y0 + t + k, x, 3] == 0:
                            out[y0 + t + k, x] = [*ramp[1], 255]


def walls(cave, art, rows, m, seed=11):
    """The near back wall: rooms that were built (a cellar, a house) get their own wall behind the air."""
    raw = os.path.join(polish(cave), "raw")
    H, W = len(rows) * T, len(rows[0]) * T
    out = np.zeros((H, W, 4), dtype=np.float32)
    shade = 1.0 - 0.55 * blur(np.pad(m.astype(np.float32), 24, mode="edge"), 14)[24:-24, 24:-24]   # dark next to the rock
    rag = np.minimum(noise(H, W, 14, seed), 0.84)          # never so far out that the wall's own box cuts it straight
    for w in art.get("walls", []):
        c0, r0, c1, r1 = w["rect"]
        y0, y1, x0, x1 = r0 * T, (r1 + 1) * T, c0 * T, (c1 + 1) * T
        lum = tiled(os.path.join(raw, w["texture"] + ".png"), H, W, w.get("grain", 256), w.get("wrap", False))[y0:y1, x0:x1]
        v = np.clip((0.25 + 0.75 * lum) * w.get("light", 0.6) * shade[y0:y1, x0:x1] * 1.35, 0, 0.999)
        col = ramp_colours(art, w["ramp"], v)
        yy, xx = np.mgrid[0:y1 - y0, 0:x1 - x0].astype(np.float32)
        edge = float(w.get("edge", 0))
        a = np.ones_like(yy)
        if edge:                                              # a ragged edge where the wall just stops
            near = np.minimum.reduce([yy if "t" in w.get("open", "") else yy * 0 + 999, (y1 - y0 - 1 - yy) if "b" in w.get("open", "") else yy * 0 + 999,
                                      xx if "l" in w.get("open", "") else yy * 0 + 999, (x1 - x0 - 1 - xx) if "r" in w.get("open", "") else yy * 0 + 999])
            a = blur(((near / edge + rag[y0:y1, x0:x1] - 0.6) > 0.25).astype(np.float32), 9) > 0.5
            lab = label(a)
            a &= lab == np.bincount(lab[a]).argmax()             # no loose bits in the air
        out[y0:y1, x0:x1, :3] = np.where(a[..., None] > 0, col, out[y0:y1, x0:x1, :3])
        out[y0:y1, x0:x1, 3] = np.maximum(out[y0:y1, x0:x1, 3], a * 255.0)
    return out


def over(dst, src, x, y):
    """Pastes an RGBA picture onto an RGBA float array at x, y (its top-left), alpha blended."""
    s = np.asarray(src.convert("RGBA")).astype(np.float32)
    h, w = s.shape[:2]
    x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, dst.shape[1]), min(y + h, dst.shape[0])
    if x1 <= x0 or y1 <= y0:
        return
    s = s[y0 - y:y1 - y, x0 - x:x1 - x]
    a = s[..., 3:] / 255.0
    d = dst[y0:y1, x0:x1]
    d[..., :3] = s[..., :3] * a + d[..., :3] * (1 - a)
    d[..., 3:] = np.maximum(d[..., 3:], s[..., 3:])


def place(dst, img, at, hang=False, scale=1.0, flip=False, unit=T):
    """A piece with its bottom middle (or, hanging, its top middle) at `at`."""
    if scale != 1.0:
        img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.NEAREST if unit == T else Image.BILINEAR)
    if flip:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    x, y = at[0] * unit, at[1] * unit
    over(dst, img, round(x - img.width / 2), round(y if hang else y - img.height))


def back_layer(cave, art, spec, pieces, size):
    """A far layer: a wide painting (and silhouettes of pieces) at the size its scroll speed needs."""
    W, H = [n * T for n in spec["size"]] if "size" in spec else size      # "size": painted when the cave was this big, and kept as it was
    s = spec.get("scroll", 1.0)
    w, h = round(VIEW[0] + s * (W - VIEW[0])), round(VIEW[1] + s * (H - VIEW[1]))
    out = np.zeros((h, w, 4), dtype=np.float32)
    if spec.get("image") and os.path.exists(os.path.join(polish(cave), "raw", spec["image"] + ".png")):
        img = Image.open(os.path.join(polish(cave), "raw", spec["image"] + ".png")).convert("RGB")
        k = spec["w"] / img.width if "view" in spec else max(w / img.width, h / img.height)
        img = img.resize((round(img.width * k) + 1, round(img.height * k) + 1), Image.LANCZOS)
        if "view" in spec:                                     # its middle shows when you stand there
            sky = Image.new("RGB", (w, h), tuple(rgb(art.get("sky", "0b0a12"))))
            sky.paste(img, tuple(round(spec["view"][i] * T * s + VIEW[i] / 2 * (1 - s) - img.size[i] / 2) for i in (0, 1)))
            img = sky
        x0, y0 = (img.width - w) // 2, (img.height - h) // 2
        if "ramp" in spec:
            img = graded(img.convert("RGBA"), {"ramp": spec["ramp"]}, art.get("ramps")).convert("RGB")
        a = np.asarray(img).astype(np.float32)[y0:y0 + h, x0:x0 + w]
        if "tint" in spec:
            a += (np.array(rgb(spec["tint"][0])) - a) * spec["tint"][1]
        a *= spec.get("light", 1.0)
        if spec.get("steps"):                                  # fewer colours: flat painted bands, not a photo
            q = 255.0 / spec["steps"]
            a = np.round(a / q) * q
        out[..., :3] = np.clip(a, 0, 255)
        out[..., 3] = 255
    for p in spec.get("pieces", []):                           # "at" is where it shows when you stand there
        if p["piece"] not in pieces:
            continue
        img = graded(pieces[p["piece"]], p)
        if p.get("soft"):                                      # its top comes up out of the dark: no cut edge in the open
            a = np.asarray(img).copy()
            far = lambda n, px: np.clip(np.arange(n) * p.get("scale", 1.0) / px, 0, 1)
            ph, pw = a.shape[:2]                                 # nor at its foot or sides
            a[..., 3] = (a[..., 3] * (far(ph, p["soft"]) * far(ph, 90)[::-1])[:, None] * (far(pw, 24) * far(pw, 24)[::-1])[None, :]).astype(np.uint8)
            img = Image.fromarray(a)
        at = [p["at"][0] * T * s + VIEW[0] / 2 * (1 - s), p["at"][1] * T * s + VIEW[1] / 2 * (1 - s)]
        place(out, img, at, p.get("hang", False), p.get("scale", 1.0), p.get("flip", False), unit=1)
    for side, (at, px) in spec.get("fade", {}).items():         # "top": [row, px], "left": [col, px]: it comes up out of the layer behind it; "bottom": [row, px]: it goes back into it
        i = 0 if side == "left" else 1
        mid = at * T * s + VIEW[i] / 2 * (1 - s)
        ramp = np.clip((np.arange([w, h][i]) - mid) / px + 0.5, 0, 1)
        ramp = 1 - ramp if side == "bottom" else ramp
        out[..., 3] *= ramp[None, :] if i == 0 else ramp[:, None]
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def cmd_build(cave):
    art, scene = load(cave, "art.json"), load(cave, "scene.json")
    rows = cave_rows(cave)
    W, H = len(rows[0]) * T, len(rows) * T
    if scene.get("size") != [len(rows[0]), len(rows)]:
        sys.exit("scene.json says size %s, the cave is %s" % (scene.get("size"), [len(rows[0]), len(rows)]))
    layers = os.path.join(polish(cave), "layers")
    os.makedirs(layers, exist_ok=True)
    pieces = cut_pieces(cave, art)
    rock, m = terrain(cave, art, rows)
    wall = walls(cave, art, rows, m)
    flat = np.zeros((H, W, 4), dtype=np.float32)
    flat[..., :3] = rgb(art.get("sky", "0b0a12"))
    flat[..., 3] = 255
    for spec in art.get("back", []):
        img = back_layer(cave, art, spec, pieces, (W, H))
        img.save(os.path.join(layers, spec["name"] + ".webp"), quality=88, method=6)
        over(flat, img.resize((W, H), Image.BILINEAR), 0, 0)
    for name, a in (("wall", wall), ("terrain", rock)):
        img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        img.save(os.path.join(layers, name + ".webp"), quality=92, method=6, exact=False)
        if name == "terrain":                                 # the set pieces behind the Hero go under the rock's edge?
            for p in scene.get("pieces", []):                 # no: over the wall, under nothing (as in the game)
                if p.get("z", "back") == "back" and p.get("scroll", 1.0) == 1.0 and not p.get("over"):
                    piece = pieces.get(os.path.basename(p["image"])[:-5])
                    if piece is not None:
                        place(flat, graded(piece, p), p["at"], p.get("hang", False), p.get("scale", 1.0), p.get("flip", False))
        over(flat, img, 0, 0)
    Image.fromarray(flat[..., :3].astype(np.uint8)).save(os.path.join(polish(cave), "painted.webp"), quality=86, method=6)
    missing = [l["image"] for l in scene.get("layers", []) if not os.path.exists(os.path.join(polish(cave), l["image"]))]
    missing += sorted({p["image"] for p in scene.get("pieces", []) if not os.path.exists(os.path.join(polish(cave), p["image"]))})
    size = sum(os.path.getsize(f) for f in glob.glob(os.path.join(polish(cave), "layers", "*")) + glob.glob(os.path.join(polish(cave), "pieces", "*")))
    print("%s: %d pieces, layers %s, %.0f KB in all%s" % (cave, len(pieces), [l["image"] for l in scene.get("layers", [])],
                                                      size / 1024, ", MISSING " + ", ".join(missing) if missing else ""))


def cmd_sheet(cave, out):
    files = sorted(glob.glob(os.path.join(polish(cave), "pieces", "*.webp")))
    cell, cols = 150, 8
    sheet = Image.new("RGB", (cols * cell, ((len(files) + cols - 1) // cols) * cell), (60, 70, 62))
    from PIL import ImageDraw
    draw = ImageDraw.Draw(sheet)
    for i, f in enumerate(files):
        img = Image.open(f).convert("RGBA")
        img.thumbnail((cell - 8, cell - 22))
        x, y = (i % cols) * cell, (i // cols) * cell
        sheet.paste(img, (x + (cell - img.width) // 2, y + 4), img)
        draw.text((x + 4, y + cell - 14), "%s %d" % (os.path.basename(f)[:-5], Image.open(f).width), fill=(255, 255, 255))
    sheet.save(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("what", choices=["paint", "build", "cut", "sheet"])
    ap.add_argument("cave")
    ap.add_argument("names", nargs="*")
    ap.add_argument("--redo", action="store_true")
    a = ap.parse_args()
    if a.what == "paint":
        cmd_paint(a.cave, a.names, a.redo)
    elif a.what == "build":
        cmd_build(a.cave)
    elif a.what == "cut":
        print("%s: %d pieces" % (a.cave, len(cut_pieces(a.cave, load(a.cave, "art.json")))))
    else:
        cmd_sheet(a.cave, a.names[0])


if __name__ == "__main__":
    main()
