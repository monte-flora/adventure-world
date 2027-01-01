#!/usr/bin/env python3
"""people_art.py: the map people painted on this Mac in the overworld set's look (see realm_art.py).

One picture per person holds three views side by side (front, side facing right, back). Each view is cut out,
shrunk to the drawn sheet's height x BIG, kept in its own richer colours (people read before props), outlined; the 4 idle and 4 walk frames of each view are made by code (a breath, a step). Same rows as the
drawn sheets; the cell is BIG times theirs and the .json says so ("scale"), so overworld/person.gd doesn't enlarge it again.

  python3 shadowfall/tools/people_art.py paint [WHO ...] [--redo] [--seed N]   (heavy: through ~/local-art-test/tools/heavy.sh)
  python3 shadowfall/tools/people_art.py build [WHO ...]                       -> $REALM_ART_OUT/set/sheets/people_<who>.png + .json
  python3 shadowfall/tools/people_art.py gear                                  what they carry, the drawn sheets at the same size
  python3 shadowfall/tools/people_art.py monsters [WHO ...]                    paints (heavy) and builds the MONSTERS
  python3 shadowfall/tools/people_art.py sheet [OUT.png]                       everyone, 4x
"""
import argparse
import json
import os
import shutil

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import realm_art as ra

RAW = os.path.join(ra.OUT, "raw_people")
SHEETS = os.path.join(ra.SET, "sheets")
OLD = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "sheets")
BIG = 1.3                                    # as overworld/person.gd BIG: people beside the bigger Hero (user, 2026-12-31)
CELL, ORIGIN = (42, 62), (21, 60)            # the drawn sheets' 32x48, feet at 16,46, x BIG
SIZE = (1152, 640)
VIEWS = ("down", "side", "up")               # left to right in the picture
ROWS = ("idle_down", "idle_up", "idle_side", "walk_down", "walk_up", "walk_side")

STYLE = ("Character turnaround sheet for a top-down adventure RPG, detailed hand-painted pixel art, crisp pixels, a dark outline, "
         "light from the top left. The same single %s shown three times side by side, evenly spaced, same size, standing "
         "still, full body from head to feet: on the left the front view facing the viewer, in the middle the side view "
         "facing right, on the right the back view. Melancholy dark fantasy for teens and adults: worn, travel-stained, "
         "patched clothes, muted colours, a tired serious face, realistic proportions, not cute, not cartoon. Arms down, "
         "empty hands. No weapons, no text, no ground, no shadow. The background is one flat solid pure %s everywhere.")
DOG = ("Three pictures of the same %s side by side, evenly spaced, same size, a real animal on all fours, detailed hand-painted pixel "
       "art game sprite, crisp pixels, a dark outline, light from the top left, muted colours, melancholy dark fantasy, no clothes: on "
       "the left it sits facing the viewer, in the middle it stands on four legs seen from the side facing right, on the right it sits "
       "seen from behind. No text, no ground, no shadow. The background is one flat solid pure %s everywhere.")
MAGENTA, GREEN = "magenta colour (#FF00FF)", "green colour (#00FF00)"
# who: (what they look like, height px before BIG, "robe" = no legs to move)
PEOPLE = {
    "bogger": ("stooped old fen man with a grey beard, a battered straw hat, a brown sack coat and muddy olive trousers", 42),
    "child": ("thin girl of ten with long brown hair, a faded rust-orange patched dress and worn boots", 31),
    "deserter": ("lean unshaven soldier with short dark hair, a dented grey breastplate over a torn dark tunic, black trousers and boots", 43),
    "elder": ("old village woman with white hair in a bun, a brown shawl and a long brown wool dress", 42, "robe"),
    "ferryman": ("weathered ferryman with a wide blue-grey hat, a short grey beard, a long faded blue coat and high boots", 43),
    "fisher": ("fisherwoman with long black hair and brown skin, a long faded blue oilcloth coat, a rope belt and boots", 43),
    "hound": ("lean old grey wolfhound dog with rough scarred fur", 30, "dog"),
    "hunter": ("hunter in a mossy green hood and short cloak, a brown leather jerkin, brown trousers and boots", 44),
    "knight": ("old knight in dented tarnished steel plate armour with a closed helmet and a torn pale grey surcoat", 44),
    "mourner": ("tall figure in a long charcoal-grey hooded mourning robe, the face hidden in shadow", 44, "robe"),
    "northman": ("broad northern man with a long pale beard, a thick cream fur mantle, grey wool clothes and fur boots", 44),
    "peasant": ("young peasant man with brown hair, a faded dark red tunic, olive trousers and worn boots", 43),
    "pilgrim": ("bald old man with a short grey beard, a long plain undyed grey-white robe tied with a rope", 43, "robe"),
    "seer": ("woman seer in a long dark violet hooded robe, a pale face half in shadow", 43, "robe"),
    "smith": ("huge broad blacksmith with dark brown skin, a black beard, a rust-red shirt with rolled sleeves and a heavy scorched "
              "brown leather apron", 44),
    "trader": ("travelling merchant woman with long light brown hair, a wide green hat, a green travel coat with many pouches and "
               "tall boots", 44),
    "warden": ("grey-haired woman warden in worn dark steel armour with a long grey cloak", 44),
    "watchman": ("stout town guard with a dark beard, an open iron helmet, a dark red gambeson with leather straps and boots", 43),
    "wayfarer": ("wanderer with brown skin, a wide faded red hat and a long worn dark red cloak over brown clothes", 44),
    "woodsman": ("broad red-bearded woodsman with a flat green cap, a dark green wool shirt with rolled sleeves and brown trousers", 43),
}
# the map monsters repainted for this set (the others keep their old sheets). One side view each; the frames are made by code.
BEAST = ("One single %s, seen exactly from the side, walking to the right, the whole body in view, detailed hand-painted pixel art game "
         "sprite, crisp pixels, a dark outline, light from the top left, muted colours, melancholy dark fantasy, not cute, not cartoon. "
         "No text, no ground, no shadow. The background is one flat solid pure %s everywhere.")
# who: (what it looks like, cell px, width px, a lighter upper edge so a dark beast reads on dark ground,
#       a tint, where its ember eye is: x, y in the cell)
MONSTERS = {
    "thornling": ("small hunched creature like a walking dead thorn bush, its round back a tangle of dry brown twigs, long pale thorns and a few withered "
                  "tan leaves sticking out raggedly, low on four short root legs, a small dark hollow face with one glowing orange eye", 32, 30, None, None, (23, 18)),
    "umbral_hound": ("gaunt shadow hound like a starved wolf, charcoal-grey ragged fur with pale ash-grey fur along its back, visible ribs, "
                     "long legs, a glowing ember-orange eye", 64, 58, (150, 144, 172), (0.70, 0.64, 0.84), (51, 27)),
}
SEEDS = {"smith": 11}
LEFT = ("bogger", "child", "ferryman", "fisher", "hunter", "knight", "mourner", "northman", "peasant", "smith", "trader", "warden",
        "watchman", "wayfarer", "woodsman")       # painted looking left: the side view is mirrored (the game's side rows face right)
GREEN_KEY = ("seer", "wayfarer", "watchman", "smith", "peasant", "child")      # reds and violets sit too near a magenta key


def cmd_paint(names, seed, redo):
    os.makedirs(RAW, exist_ok=True)
    for who in names:
        dst = os.path.join(RAW, who + ".png")
        if os.path.exists(dst) and not redo:
            continue
        s = ra.paint((DOG if PEOPLE[who][2:] == ("dog",) else STYLE) % (PEOPLE[who][0], GREEN if who in GREEN_KEY else MAGENTA), dst, SEEDS.get(who, seed), SIZE)
        if s:
            print("%-10s %.0f s" % (who, s), flush=True)


def cmd_monsters(names, seed, redo):
    """Paints what is missing (heavy) and builds monster_<who>.png: the old sheet's cells, rows and .json."""
    os.makedirs(RAW, exist_ok=True)
    os.makedirs(SHEETS, exist_ok=True)
    for who in names or list(MONSTERS):
        what, cell, width, rim, tint, eye = MONSTERS[who]
        raw = os.path.join(RAW, "monster_%s.png" % who)
        if redo or not os.path.exists(raw):
            ra.paint(BEAST % (what, GREEN), raw, seed, (768, 640))
        cut = ra.cut_out(Image.open(raw).convert("RGB"))
        height = min(cell - 6, round(width * cut.height / cut.width))
        rgb, solid = small(cut, height, width)
        if tint:
            rgb = (rgb * np.array(tint)).astype(np.uint8)
        if rim:                                      # a pale edge just inside the outline, along the back and head
            pad = np.pad(solid, 1)
            ink = solid & pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
            edge = ink & ~np.roll(ink, 1, axis=0)
            rgb = np.where(edge[..., None], (rgb * 0.35 + np.array(rim) * 0.65).astype(np.uint8), rgb)
        h, w = solid.shape
        fig = np.zeros((cell, cell, 4), dtype=np.uint8)
        y, x = cell - h - 1, (cell - w) // 2
        fig[y:y + h, x:x + w] = np.dstack([rgb, solid * 255])
        fig[fig[..., 3] == 0] = 0
        fig[eye[1], eye[0]:eye[0] + 2] = [(255, 176, 74, 255), (240, 96, 40, 255)]
        meta = json.load(open(os.path.join(OLD, "monster_%s.json" % who)))
        sheet = np.asarray(Image.open(os.path.join(OLD, "monster_%s.png" % who)).convert("RGBA")).copy()
        assert meta["cell"] == [cell, cell] and meta["anims"]["poof"]["row"] == 3, who
        flash = fig.copy()
        flash[fig[..., 3] > 0] = (240, 236, 228, 255)
        lunge = max(1, cell // 24)
        rows = [[frame(fig, "dog", "side", k, True) for k in range(4)],
                [shifted(fig, 0, -lunge), shifted(frame(fig, "dog", "side", 0, True), 0, lunge), fig], [flash, fig]]
        for r, cells in enumerate(rows):             # the last row, the puff of smoke, stays
            sheet[r * cell:(r + 1) * cell] = 0
            for k, c in enumerate(cells):
                full = c[..., 3] > 0                 # only what hangs together: a crumb the parted legs left behind goes
                body = np.zeros_like(full)
                body[cell - h // 2 - 1] = full[cell - h // 2 - 1]
                for _ in range(3 * cell):
                    body |= full & sum(np.roll(body, s, axis=a) for s in (1, -1) for a in (0, 1)).astype(bool)
                c = np.where(body[..., None], c, 0)
                sheet[r * cell:(r + 1) * cell, k * cell:(k + 1) * cell] = c
        Image.fromarray(sheet).save(os.path.join(SHEETS, "monster_%s.png" % who))
        shutil.copy(os.path.join(OLD, "monster_%s.json" % who), SHEETS)
        print("%-10s %dx%d" % (who, w, h))


def views(who):
    """The three cut-out figures of the picture, left to right (None when there are not three)."""
    img = Image.open(os.path.join(RAW, who + ".png")).convert("RGB")
    third = img.width // 3
    out = []
    for k in range(3):
        out.append(ra.cut_out(img.crop((k * third, 0, (k + 1) * third, img.height))))
    return out if all(out) else None


def small(cut, height, widest=CELL[0] - 4):
    """A figure at game size: crisper, a step brighter and richer than a prop (no master palette), outlined. (rgb, solid)"""
    height = min(height, round(widest * cut.height / cut.width) + 2)        # a dog from the side is as long as the cell
    width = max(6, round(cut.width * (height - 2) / cut.height))
    rgb, solid = ra.scale_to(cut, width, height - 2)
    img = Image.fromarray(rgb).filter(ImageFilter.UnsharpMask(1.2, 90, 2))      # small faces and folds stay crisp
    a = np.asarray(img).astype(np.float32) / 255.0
    mean = float(a[solid].mean())
    a = a ** min(1.0, np.log(0.40) / np.log(max(mean, 0.05)))      # a dark coat is lifted a little, never black
    a = np.clip((a - 0.5) * 1.12 + 0.52, 0.05, 0.97)
    grey = a.mean(axis=2, keepdims=True)
    a = np.clip(grey + (a - grey) * 0.86, 0, 1)
    rgb = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).quantize(28, dither=Image.Dither.NONE).convert("RGB"))
    rgb, solid = ra.outline(rgb, solid)
    return rgb, solid


def shifted(fig, dy=0, dx=0):
    return np.roll(fig, (dy, dx), axis=(0, 1))


def frame(fig, kind, view, step, walk):
    """One cell (RGBA) of a figure picture `fig` (cell size, feet on ORIGIN): step 0-3."""
    out = fig.copy()
    ys = np.nonzero(fig[..., 3].any(axis=1))[0]
    top, foot = ys[0], ys[-1] + 1
    tall = foot - top
    if not walk:                                     # a breath: the upper body sinks one pixel for two frames
        if step >= 2:
            waist = top + round(tall * (0.55 if kind != "dog" else 0.5))
            out[top + 1:waist] = fig[top:waist - 1]
            out[top] = 0
        return out
    hip = foot - round(tall * (0.3 if kind == "legs" else 0.4 if kind == "dog" else 0.12))
    legs = np.zeros_like(fig)
    body = fig.copy()
    body[hip:] = 0
    cols = np.nonzero(fig[hip:foot, :, 3].any(axis=0))[0]
    mid = (cols[0] + cols[-1] + 1) // 2
    left, right = fig.copy(), fig.copy()
    for part in (left, right):
        part[:hip] = 0
    left[:, mid:] = 0
    right[:, :mid] = 0
    if view == "side":                               # a stride: the two halves part, meet, part the other way
        spread = {0: (-2, 2), 1: (0, 0), 2: (2, -2), 3: (0, 0)}[step] if kind != "robe" else {0: (-1, 1), 1: (0, 0), 2: (0, 0), 3: (0, 0)}[step]
        lift = {1: (0, -1), 3: (-1, 0)}.get(step, (0, 0))
    else:                                            # to or from the viewer: one foot lifts, then the other
        spread = (0, 0)
        up = -2 if kind != "robe" else -1
        lift = {0: (up, 0), 2: (0, up)}.get(step, (0, 0))
    spread, lift = [round(v * BIG) for v in spread], [round(v * BIG) for v in lift]
    for part, dx, dy in ((left, spread[0], lift[0]), (right, spread[1], lift[1])):
        p = shifted(part, dy)
        if dx:                                       # from the hip: the further down, the further out (no gap)
            for y in range(hip, foot):
                p[y] = np.roll(p[y], round(dx * (y - hip + 1) / (foot - hip)), axis=0)
        m = p[..., 3] > 0
        legs[m] = p[m]
    out = legs
    if step in (1, 3):                               # the body is highest as the feet pass
        body = shifted(body, -1)
        body[hip - 1] = fig[hip - 1]
    m = body[..., 3] > 0
    out[m] = body[m]
    return out


def big_json(name):
    """The drawn sheet's .json at BIG times its size."""
    meta = json.load(open(os.path.join(OLD, name + ".json")))
    grow = BIG / meta.get("scale", 1.0)
    meta.update(cell=list(CELL), origin=list(ORIGIN), scale=BIG)
    if "light" in meta:
        meta["light"] = {d: [round(v * grow, 1) for v in at] for d, at in meta["light"].items()}
    with open(os.path.join(SHEETS, name + ".json"), "w") as f:
        json.dump(meta, f, indent=1)
    return meta


def cmd_gear():
    """The drawn gear sheets (art/src/make_people.py) x BIG, cell by cell with the feet kept in place: a pixel takes the
    colour that fills most of it, so lines stay whole and no colour is mixed."""
    os.makedirs(SHEETS, exist_ok=True)
    for path in sorted(os.listdir(OLD)):
        if not (path.startswith("gear_") and path.endswith(".json")):
            continue
        name = path[:-5]
        old = json.load(open(os.path.join(OLD, path)))
        if old.get("scale"):
            print("%-16s is big already" % name)
            continue
        src = np.asarray(Image.open(os.path.join(OLD, name + ".png")).convert("RGBA"))
        (cw, ch), (ox, oy) = old["cell"], old["origin"]
        cols, rows = src.shape[1] // cw, src.shape[0] // ch
        sheet = np.zeros((rows * CELL[1], cols * CELL[0], 4), dtype=np.uint8)
        sub = (np.arange(5) + 0.5) / 5
        for r in range(rows):
            for c in range(cols):
                cell = src[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
                for y in range(CELL[1]):
                    ys = np.floor((y + sub - ORIGIN[1]) / BIG + oy).astype(int)
                    for x in range(CELL[0]):
                        xs = np.floor((x + sub - ORIGIN[0]) / BIG + ox).astype(int)
                        votes = {}
                        for yy in ys[(ys >= 0) & (ys < ch)]:
                            for xx in xs[(xs >= 0) & (xs < cw)]:
                                p = tuple(int(v) for v in cell[yy, xx])
                                votes[p] = votes.get(p, 0) + 1
                        best = max(votes, key=votes.get) if votes else (0, 0, 0, 0)
                        sheet[r * CELL[1] + y, c * CELL[0] + x] = best if best[3] else 0
        Image.fromarray(sheet).save(os.path.join(SHEETS, name + ".png"))
        big_json(name)
        print(name)


def cmd_build(names):
    os.makedirs(SHEETS, exist_ok=True)
    for who in names:
        if not os.path.exists(os.path.join(RAW, who + ".png")):
            print("%-10s no raw picture" % who)
            continue
        cuts = views(who)
        if not cuts:
            print("%-10s not three figures" % who)
            continue
        kind = PEOPLE[who][2] if len(PEOPLE[who]) > 2 else "legs"
        figs = {}
        for view, cut in zip(VIEWS, cuts):
            if view == "side" and who in LEFT:
                cut = cut.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            rgb, solid = small(cut, round(PEOPLE[who][1] * BIG))
            h, w = solid.shape
            cell = np.zeros((CELL[1], CELL[0], 4), dtype=np.uint8)
            y, x = ORIGIN[1] - h + 1, ORIGIN[0] - w // 2
            cell[y:y + h, x:x + w, :3] = rgb
            cell[y:y + h, x:x + w, 3] = solid * 255
            cell[cell[..., 3] == 0] = 0
            figs[view] = cell
        sheet = np.zeros((CELL[1] * len(ROWS), CELL[0] * 4, 4), dtype=np.uint8)
        for r, anim in enumerate(ROWS):
            move, view = anim.split("_")
            for k in range(4):
                sheet[r * CELL[1]:(r + 1) * CELL[1], k * CELL[0]:(k + 1) * CELL[0]] = frame(figs[view], kind, view, k, move == "walk")
        Image.fromarray(sheet).save(os.path.join(SHEETS, "people_%s.png" % who))
        meta = big_json("people_" + who)
        assert all(meta["anims"][a]["row"] == r for r, a in enumerate(ROWS)), who
        print("%-10s %s" % (who, [f[..., 3].any(axis=0).sum() for f in figs.values()]))


def cmd_sheet(dst):
    names = [n for n in PEOPLE if os.path.exists(os.path.join(SHEETS, "people_%s.png" % n))]
    pic = Image.new("RGBA", (6 * 170, (len(names) + 5) // 6 * 146), (92, 98, 92, 255))
    for i, n in enumerate(names):
        s = Image.open(os.path.join(SHEETS, "people_%s.png" % n))
        x, y = i % 6 * 170, i // 6 * 146
        for k, row in enumerate((0, 2, 1)):          # front, side, back
            pic.alpha_composite(s.crop((0, row * CELL[1], CELL[0], (row + 1) * CELL[1])), (x + 4 + k * CELL[0], y + 2))
        for k in range(4):                           # the walk, side
            pic.alpha_composite(s.crop((k * CELL[0], 5 * CELL[1], (k + 1) * CELL[0], 6 * CELL[1])), (x + k * CELL[0], y + 68))
    pic = pic.resize((pic.width * 2, pic.height * 2), Image.NEAREST)
    d = ImageDraw.Draw(pic)
    for i, n in enumerate(names):
        d.text((i % 6 * 340 + 6, (i // 6 + 1) * 292 - 16), n, fill=(255, 255, 255))
    pic.convert("RGB").save(dst)
    print(dst)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("cmd", choices=["paint", "build", "gear", "sheet", "monsters"])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--redo", action="store_true")
    a = ap.parse_args(argv)
    if a.cmd == "sheet":
        return cmd_sheet(a.names[0] if a.names else os.path.join(ra.OUT, "people.png"))
    if a.cmd == "gear":
        return cmd_gear()
    if a.cmd == "monsters":
        return cmd_monsters(a.names, a.seed, a.redo)
    names = a.names or list(PEOPLE)
    (cmd_paint(names, a.seed, a.redo) if a.cmd == "paint" else cmd_build(names))


if __name__ == "__main__":
    main()
