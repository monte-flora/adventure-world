"""pixi run foes-local [paint|build|install|compare|all] [name ...] [--redo]: the Shadow King and the monsters in
the painted style of the Gemini villagers, made on this Mac (no website).

paint   the local picture model (mflux, FLUX.2 klein, gemini_next.mflux) paints one picture per pose into
        art/gemini/foes/<pose>.png (git-ignored; words and seed in <pose>.txt). The King is painted from his
        portrait (art/gemini/in/portrait_shadow_king.*, image-conditioned edit) so he stays on-model; each
        monster from words. A pose that has a picture is kept unless --redo (then the next seed).
build   each sheet's frames are made in code from its pose(s) (bob, squash and stretch, lean, a white hurt
        flash, a dissolve), keyed off the flat background, fit into the old sprite's size (so the game reads
        the same) and stood on the same feet, in the layout its .json already has (the .json is not touched).
        The old poof row (smoke) is kept. Out: art/sheets/candidates/foes/<sheet>.png (git-ignored).
install backs the drawn sheet up once (~/local-art-test/foes_backup/), copies the candidate over
        art/sheets/<sheet>.png and lists it in art/gemini/painted.json (ArtCheck lets its colours through).
        Undo one: copy its backup back (or git checkout art/sheets/<sheet>.png).
compare old (backup, else the sheet) next to new, 1x and 4x: art/sheets/candidates/foes/compare_<sheet>.png.
all     paint, build, compare (not install).
About 40 s a monster picture and 130 s a King pose.
"""

import json
import os
import random
import shutil
import subprocess
import sys

os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")      # never any sound from a tool
import pygame  # noqa: E402

import gemini_next as gn  # noqa: E402

SHADOWFALL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(SHADOWFALL, "art")
SHEETS = os.path.join(ART, "sheets")
FOES = os.path.join(ART, "gemini", "foes")
OUT = os.path.join(SHEETS, "candidates", "foes")
PAINTED = os.path.join(ART, "gemini", "painted.json")
BACKUP = os.path.expanduser("~/local-art-test/foes_backup")
MFLUX_EDIT = os.path.join(os.path.dirname(gn.MFLUX), "mflux-generate-flux2-edit")
MAGENTA, GREEN = (255, 0, 255), (0, 255, 0)
WORK = 8                        # frames are moved at 8x the sheet's size, then shrunk (smooth squash and lean)

STYLE = ("Style: hand-painted pixel art game sprite matching a painted pixel realm: clean 1-pixel dark outlines, "
         "crisp pixels (no blur, no anti-aliasing haze, no photo texture), chunky readable shapes and a clear "
         "silhouette. Muted earthy colours with one strong accent colour, even neutral light, no glow haze, no fog. "
         "Fantasy adventure for kids aged 7-8: cool and a bit spooky, never gory or nightmare-scary. A completely "
         "original design. No text, no letters, no logos, no watermark, no border, no frame.")
MONSTER = ("A single monster sprite for a 2D game, seen from the side, facing right: %s One creature only, centred, "
           "the whole body with nothing cut off. It must still read when shrunk to a %dx%d-pixel sprite.\n"
           "The background is one flat solid pure %s colour (%s) everywhere around it: no ground, no shadow, no "
           "gradient, no other objects. Do not use %s anywhere on the creature.")
KING = ("The same Shadow King as in the picture (the same tall spiked crown, dark bronze-grey spiked plate armour, "
        "glowing violet eyes in the black helm slit, the violet crystal on his chest, torn dark purple cloak), now "
        "drawn as a FULL-BODY game sprite from the top of the crown to the boots, seen from the side in 3/4 view "
        "facing right, %s One figure only, centred, nothing cut off.\n"
        "The background is one flat solid pure green colour (#00FF00) everywhere around him: no ground, no "
        "shadow, no gradient, no other objects. Do not use green anywhere on him.")
KING_POSES = {
    "king_idle": "standing tall and still, holding a long dark greatsword point-down at his side.",
    "king_cast": "standing, one armoured hand raised high above his head holding a glowing violet orb of magic, "
                 "the greatsword point-down in the other hand.",
    "king_blade": "swinging his long dark greatsword forward in a big two-handed overhead slash, the blade held "
                  "out in front of him.",
}

# sheet id: (what it looks like, gait, key). gait: walk (feet on the ground), fly (floats), slide (no legs).
# Purple or green monsters are painted on the other key colour.
MONSTERS = {
    "cave_bat": ("a cave bat flying, seen from the front with its leathery wings spread wide like a V, dusky "
                 "purple-grey fur, big pointed ears, two tiny fangs and big glowing yellow eyes.", "fly", MAGENTA),
    "bone_crawler": ("a bone crawler: a grinning skull on a little body of old bones, scuttling on four bony "
                     "legs, glowing red eye sockets, cartoonish not creepy.", "walk", MAGENTA),
    "ember_imp": ("a small red ember imp with little horns, a crackling flame for hair, a cheeky grin, glowing "
                  "yellow eyes and a thin tail.", "walk", MAGENTA),
    "barrow_wight": ("a barrow wight: a floating ghost in a dark tattered violet hooded robe, the hood EMPTY and "
                     "pitch black inside (no face, no skin, no person), just two glowing pale blue eyes in the dark, "
                     "the robe's ragged hem fading into wisps, a small bone pendant.", "slide", GREEN),
    "gloom_slime": ("a gloom slime: a round wobbly dark blue jelly blob with two big glowing eyes and a small "
                    "frown.", "slide", MAGENTA),
    "ice_mite": ("an ice mite: a beetle-like bug of pale blue ice with sharp ice crystals on its back and six "
                 "little legs.", "walk", MAGENTA),
    "mire_toad": ("a mire toad: a big fat warty green swamp toad with yellow eyes and mossy spots.", "walk",
                  MAGENTA),
    "shade": ("a shade: a living shadow, a hunched wispy creature of dark purple smoke with glowing yellow eyes "
              "and long smoky claws.", "fly", GREEN),
    "sand_wyrm": ("a sand wyrm: a big brown sand worm rising up out of a small mound of sand, a ridged armoured "
                  "body, a round mouth with little teeth, tiny eyes.", "slide", MAGENTA),
    "thornling": ("a thornling: a small walking thorny bush creature of dark green leaves and brown thorns, two "
                  "glowing orange eyes, little twig legs.", "walk", MAGENTA),
    "mere_lurker": ("a mere lurker: a long dark blue-green eel-like water beast swimming, a fin along its back, "
                    "glowing yellow eyes, low and flat.", "slide", MAGENTA),
    "frost_wolf": ("a frost wolf with shaggy pale grey-blue fur, icy blue eyes and frosty spikes of fur along "
                   "its back, walking.", "walk", MAGENTA),
    "ash_scarab": ("an ash scarab: a big dark grey beetle with a hard shell cracked with glowing orange-red "
                   "lines, six legs and small pincers.", "walk", MAGENTA),
    "bog_wisp": ("a bog wisp: a floating will-o'-the-wisp, a bright swamp-green and yellow flame shaped like a "
                 "teardrop, with two dark eyes and a small mouth, a flickering green flame tail.", "fly", MAGENTA),
    "umbral_hound": ("an umbral hound: a lean shadow dog of dark purple smoke and black fur, glowing violet "
                     "eyes, wisps of shadow trailing from its back.", "walk", GREEN),
    "stone_warden": ("a stone warden: a big stone golem of grey carved blocks with moss, a glowing orange rune "
                     "core in its chest and glowing eyes, standing on two thick legs.", "walk", MAGENTA),
    "frost_matriarch": ("the frost matriarch: a huge ice spider queen made of pale blue crystal, a crown of ice "
                        "spikes, eight long icy legs, glowing blue eyes, regal not creepy.", "walk", MAGENTA),
    "cinder_drake": ("a cinder drake: a red young dragon with orange belly scales, black horns, glowing ember "
                     "cracks, wings up, standing on its hind legs.", "walk", MAGENTA),
}

# Each frame: (dx, dy, sx, sy, deg) in sheet pixels / factors / degrees (positive deg leans forward).
GAITS = {
    "walk": [(0, 0, 1, 1, 0), (0, -1, 0.97, 1.03, 3), (0, 0, 1.03, 0.97, 0), (0, -1, 0.97, 1.03, -3)],
    "fly": [(0, 0, 1, 1, 0), (0, -2, 1.03, 0.9, 0), (0, -3, 1, 1, 0), (0, -1, 0.97, 1.06, 0)],
    "slide": [(0, 0, 1, 1, 0), (0, 0, 1.04, 0.96, 0), (1, 0, 1, 1, 0), (0, 0, 0.97, 1.04, 0)],
}
ATTACK = [(-1, 0, 1.04, 0.94, -5), (3, 0, 1.08, 0.97, 7), (1, 0, 1, 1, 2)]
HURT_KNOCK = (-2, 0, 1, 1, -7)


def poses_of(sheet):
    return list(KING_POSES) if sheet == "shadow_king" else [sheet.removeprefix("monster_")]


def sheet_of(pose):
    return "shadow_king" if pose in KING_POSES else pose if pose.startswith("monster_") else "monster_" + pose


def words(pose):
    """The model's words, its key colour, and the reference picture (or None)."""
    if pose in KING_POSES:
        return STYLE + "\n\n" + KING % KING_POSES[pose], GREEN, king_ref()
    look, _, key = MONSTERS[pose.removeprefix("monster_")]
    cell = meta(sheet_of(pose))["cell"]
    name, code = ("green", "#00FF00") if key == GREEN else ("magenta", "#FF00FF")
    avoid = "green" if key == GREEN else "magenta or pink"
    return STYLE + "\n\n" + MONSTER % (look, cell[0], cell[1], name, code, avoid), key, None


def king_ref():
    for ext in gn.IMAGE_EXTS:
        p = os.path.join(ART, "gemini", "in", "portrait_shadow_king" + ext)
        if os.path.exists(p):
            return p
    return None


def meta(sheet):
    return json.load(open(os.path.join(SHEETS, sheet + ".json")))


# ---- paint ----

def paint(pose, redo=False, run_cmd=subprocess.run):
    """Paints art/gemini/foes/<pose>.png. None when it worked (or was there already), else what went wrong."""
    out = os.path.join(FOES, pose + ".png")
    note = os.path.join(FOES, pose + ".txt")
    if os.path.exists(out) and not redo:
        return None
    text, key, ref = words(pose)
    seed = gn.LOCAL_SEED
    if os.path.exists(note):
        try:
            seed = int(open(note).read().split("seed: ")[1].split()[0]) + (1 if redo else 0)
        except (IndexError, ValueError):
            pass
    os.makedirs(FOES, exist_ok=True)
    raw = os.path.join(FOES, pose + ".raw.png")
    if os.path.exists(raw) and redo:
        os.remove(raw)
    if os.path.exists(raw):                          # painted before but not keyed yet (or dropped in by hand)
        err = None
    elif ref:
        miss = gn.mflux_missing()
        if miss:
            return miss
        cmd = [MFLUX_EDIT, "--model", gn.local_model(), "--base-model", "flux2-klein-4b", "--prompt", text,
               "--image-paths", ref, "--width", "768", "--height", "1024", "--steps", "4", "--seed", str(seed),
               "--output", raw]
        r = run_cmd(cmd, env=dict(os.environ, HF_HUB_OFFLINE="1"), capture_output=True, text=True, check=False)
        err = None if r.returncode == 0 and os.path.exists(raw) else "the model made no picture"
    else:
        err = gn.mflux(text, 1024, 1024, seed, raw, run_cmd)
    if err:
        return err
    gn.fix_background(raw, out, key)
    os.remove(raw)
    with open(note, "w") as f:
        f.write("seed: %d\nkey: %s\nref: %s\n\n%s\n" % (seed, "green" if key == GREEN else "magenta", ref, text))
    return None


# ---- build ----

def keyed(path, key):
    """The picture with its key-coloured background see-through, cut to the biggest figure (specks dropped)."""
    surf = pygame.image.load(path)
    w, h = surf.get_size()
    px = pygame.image.tobytes(surf, "RGB")
    rgba = bytearray(w * h * 4)
    for i in range(w * h):
        r, g, b = px[3 * i], px[3 * i + 1], px[3 * i + 2]
        k = (g - max(r, b)) if key == GREEN else (min(r, b) - g)
        if k < 90:                                   # pure (or near) key colour -> see-through (rgb 0: premultiplied)
            rgba[4 * i:4 * i + 4] = bytes((r, g, b, 255))
    return trim_specks(pygame.image.frombytes(bytes(rgba), (w, h), "RGBA"))


def trim_specks(surf, grid=4):
    """Crops to the figure: the blobs (on a grid x grid coarse map) at least 3 % the size of the biggest."""
    w, h = surf.get_size()
    gw, gh = w // grid, h // grid
    alpha = pygame.image.tobytes(surf, "RGBA")[3::4]
    on = bytearray(gw * gh)
    for gy in range(gh):
        row = gy * grid * w
        for gx in range(gw):
            if alpha[row + gx * grid] > 127:
                on[gy * gw + gx] = 1
    seen = bytearray(gw * gh)
    blobs = []
    for start in range(gw * gh):
        if not on[start] or seen[start]:
            continue
        stack, cells = [start], []
        seen[start] = 1
        while stack:
            i = stack.pop()
            cells.append(i)
            x = i % gw
            for n in (i - gw, i + gw, i - 1 if x else -1, i + 1 if x < gw - 1 else -1):
                if 0 <= n < gw * gh and on[n] and not seen[n]:
                    seen[n] = 1
                    stack.append(n)
        blobs.append(cells)
    if not blobs:
        return surf
    big = max(len(b) for b in blobs)
    keep = [c for b in blobs if len(b) >= big * 0.03 for c in b]
    xs = [c % gw for c in keep]
    ys = [c // gw for c in keep]
    r = pygame.Rect(min(xs) * grid, min(ys) * grid, (max(xs) - min(xs) + 1) * grid, (max(ys) - min(ys) + 1) * grid)
    return surf.subsurface(r.clip(surf.get_rect())).copy()


def shrink(surf, size):
    """Smooth shrink (premultiplied: see-through pixels are black at alpha 0), then hard alpha like pixel art."""
    small = pygame.transform.smoothscale(surf, size)
    data = bytearray(pygame.image.tobytes(small, "RGBA"))
    for i in range(0, len(data), 4):
        a = data[i + 3]
        if a < 128:
            data[i:i + 4] = b"\0\0\0\0"
        else:
            data[i] = min(255, data[i] * 255 // a)
            data[i + 1] = min(255, data[i + 1] * 255 // a)
            data[i + 2] = min(255, data[i + 2] * 255 // a)
            data[i + 3] = 255
    return pygame.image.frombytes(bytes(data), size, "RGBA")


def outline(surf, colour=(11, 10, 18)):
    """A 1-pixel ink0 line round the figure (the old sprites' outline: it reads on any cave or ground)."""
    w, h = surf.get_size()
    data = bytearray(pygame.image.tobytes(surf, "RGBA"))
    a = data[3::4]
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if a[i]:
                continue
            if any(0 <= x + dx < w and 0 <= y + dy < h and a[(y + dy) * w + x + dx]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                data[4 * i:4 * i + 4] = bytes(colour + (255,))
    return pygame.image.frombytes(bytes(data), (w, h), "RGBA")


def white(surf):
    """The hurt flash: the figure's shape in light1."""
    data = bytearray(pygame.image.tobytes(surf, "RGBA"))
    for i in range(0, len(data), 4):
        if data[i + 3]:
            data[i:i + 3] = b"\xf4\xf1\xea"
    return pygame.image.frombytes(bytes(data), surf.get_size(), "RGBA")


def tint(surf, rgb, amount):
    """Mixes `amount` of rgb into every opaque pixel (the King's spell glow)."""
    data = bytearray(pygame.image.tobytes(surf, "RGBA"))
    for i in range(0, len(data), 4):
        if data[i + 3]:
            for c in range(3):
                data[i + c] = int(data[i + c] * (1 - amount) + rgb[c] * amount)
    return pygame.image.frombytes(bytes(data), surf.get_size(), "RGBA")


def dissolve(surf, share, seed):
    """Drops `share` of the opaque pixels at random (the King's fade_out), the rest go violet by as much."""
    rng = random.Random(seed)
    data = bytearray(pygame.image.tobytes(tint(surf, (90, 31, 120), share * 0.6), "RGBA"))
    for i in range(0, len(data), 4):
        if data[i + 3] and rng.random() < share:
            data[i:i + 4] = b"\0\0\0\0"
    return pygame.image.frombytes(bytes(data), surf.get_size(), "RGBA")


def old_box(sheet, anim="move"):
    """The old sprite's used rect in its first frame (sheet pixels inside the cell)."""
    m = meta(sheet)
    cw, ch = m["cell"]
    a = m["anims"][anim]
    img = pygame.image.load(os.path.join(SHEETS, m["image"]))
    if os.path.exists(os.path.join(BACKUP, m["image"])):
        img = pygame.image.load(os.path.join(BACKUP, m["image"]))
    cell = img.subsurface((a["col"] * cw, a["row"] * ch, cw, ch))
    return cell.get_bounding_rect()


def place(fig, box, move, foot_y, centre_x, cell, line=True):
    """One frame: the figure (big) moved by (dx, dy, sx, sy, deg), shrunk into box and stood on (centre_x, foot_y)."""
    dx, dy, sx, sy, deg = move
    fw, fh = fig.get_size()
    s = min(box[0] / fw, box[1] / fh)
    work = pygame.transform.smoothscale(fig, (max(1, round(fw * s * WORK * sx)), max(1, round(fh * s * WORK * sy))))
    if deg:
        work = pygame.transform.rotozoom(work, -deg, 1.0)
    size = (max(1, round(work.get_width() / WORK)), max(1, round(work.get_height() / WORK)))
    small = shrink(work, size)
    frame = pygame.Surface(cell, pygame.SRCALPHA)
    x = min(max(0, round(centre_x - size[0] / 2 + dx)), max(0, cell[0] - size[0]))   # a lunge stays in its cell
    frame.blit(small, (x, round(foot_y - size[1] + dy)))
    return outline(frame) if line else frame


def build(sheet):
    """The new sheet (a Surface) in the old layout, from its pose picture(s). None if a pose is missing."""
    m = meta(sheet)
    cell = tuple(m["cell"])
    poses = {}
    for pose in poses_of(sheet):
        path = os.path.join(FOES, pose + ".png")
        if not os.path.exists(path):
            return None
        _, key, _ = words(pose)
        poses[pose] = keyed(path, key)
    old = old_box(sheet, "idle" if sheet == "shadow_king" else "move")
    cols = max(a["col"] + a["frames"] for a in m["anims"].values())
    rows = max(a["row"] for a in m["anims"].values()) + 1
    out = pygame.Surface((cols * cell[0], rows * cell[1]), pygame.SRCALPHA)
    if sheet == "shadow_king":
        frames = king_frames(poses, old, cell)
    else:
        frames = monster_frames(sheet, poses[sheet.removeprefix("monster_")], old, cell)
    oldimg = pygame.image.load(os.path.join(BACKUP if os.path.exists(os.path.join(BACKUP, m["image"])) else SHEETS,
                                            m["image"]))
    for anim, a in m["anims"].items():
        for i in range(a["frames"]):
            at = ((a["col"] + i) * cell[0], a["row"] * cell[1])
            f = frames.get(anim)
            if f is None:                            # poof: the old smoke, as it was
                out.blit(oldimg, at, pygame.Rect(at, cell))
            else:
                out.blit(f[i % len(f)], at)
    return out


def monster_frames(sheet, fig, old, cell):
    line = cell[0] <= 64
    gait = MONSTERS[sheet.removeprefix("monster_")][1]
    # the old size: as tall as the old one (and no wider than the cell, less the outline)
    box = (min(cell[0] - 2, max(old.w + 4, round(old.w * 1.15))), old.h - (2 if line else 0))
    foot = old.bottom - (1 if line else 0)
    cx = old.centerx

    def f(move):
        return place(fig, box, move, foot, cx, cell, line)

    move = [f(mv) for mv in GAITS[gait]]
    hurt = [white(move[0]), f(HURT_KNOCK)]
    return {"move": move, "attack": [f(mv) for mv in ATTACK], "hurt": hurt}


def king_frames(poses, old, cell):
    idle, cast, blade = poses["king_idle"], poses["king_cast"], poses["king_blade"]
    box = (cell[0] - 8, old.h)
    foot, cx = old.bottom, old.centerx

    def f(fig, move=(0, 0, 1, 1, 0)):
        return place(fig, box, move, foot, cx, cell, False)

    base = f(idle)
    breath = [base, f(idle, (0, 0, 1, 1.01, 0)), f(idle, (0, 0, 1, 1.015, 0)), f(idle, (0, 0, 1, 1.005, 0))]
    float_ = [f(idle, (0, -dy, 1, 1, 0)) for dy in (2, 5, 7, 4)]
    c = f(cast)
    violet = (160, 76, 224)
    cast6 = [base, c, c, tint(c, violet, 0.15), tint(c, violet, 0.3), c]
    summon = [base] + [tint(f(cast, (0, -dy, 1, 1, 0)), violet, t) for dy, t in ((2, 0.1), (4, 0.2), (6, 0.3), (4, 0.2))] + [c]
    blade4 = [base, f(blade, (-3, 0, 1, 1, -3)), f(blade, (6, 0, 1, 1, 6)), f(blade, (2, 0, 1, 1, 0))]
    hurt = [white(base), f(idle, (-4, 0, 1, 1, -4))]
    fade = [dissolve(base, i / 8.0, i) for i in range(8)]
    return {"idle": breath, "float": float_, "cast": cast6, "summon": summon, "blade": blade4, "hurt": hurt,
            "fade_out": fade}


def all_sheets():
    return ["shadow_king"] + ["monster_" + k for k in sorted(MONSTERS)]


# ---- install / compare ----

def install(sheet, sheets=SHEETS, backup=BACKUP, painted=PAINTED):
    """Backs the old sheet up (once), copies the candidate in, lists it in painted.json. Returns what it did."""
    src = os.path.join(OUT, sheet + ".png")
    if not os.path.exists(src):
        return "%s: no candidate (build first)" % sheet
    dst = os.path.join(sheets, sheet + ".png")
    os.makedirs(backup, exist_ok=True)
    keep = os.path.join(backup, sheet + ".png")
    if not os.path.exists(keep):
        shutil.copy2(dst, keep)
    shutil.copy2(src, dst)
    doc = json.load(open(painted)) if os.path.exists(painted) else {
        "about": "Art made from Gemini pictures (tools/char_import.gd writes this). ArtCheck lets these use any colour.",
        "files": []}
    res = "res://art/sheets/%s.png" % sheet
    if res not in doc["files"]:
        doc["files"] = sorted(doc["files"] + [res])
        with open(painted, "w") as f:
            json.dump(doc, f, indent=1)
            f.write("\n")
    return "%s: installed (old one in %s)" % (sheet, keep)


def compare(sheet):
    """Old above new, at 1x and at 4x (2x for the King), on a mid grey."""
    m = meta(sheet)
    new_p = os.path.join(OUT, sheet + ".png")
    if not os.path.exists(new_p):
        return None
    old_p = os.path.join(BACKUP, m["image"])
    old = pygame.image.load(old_p if os.path.exists(old_p) else os.path.join(SHEETS, m["image"]))
    new = pygame.image.load(new_p)
    k = 1 if sheet == "shadow_king" else 4
    big_o, big_n = pygame.transform.scale_by(old, k), pygame.transform.scale_by(new, k)
    w = old.get_width() + 8 + big_o.get_width()
    h = max(2 * old.get_height(), 2 * big_o.get_height()) + 8
    out = pygame.Surface((w, h))
    out.fill((96, 96, 108))
    out.blit(old, (0, 0))
    out.blit(new, (0, old.get_height() + 4))
    out.blit(big_o, (old.get_width() + 8, 0))
    out.blit(big_n, (old.get_width() + 8, big_o.get_height() + 4))
    path = os.path.join(OUT, "compare_%s.png" % sheet)
    pygame.image.save(out, path)
    return path


def main(argv):
    redo = "--redo" in argv
    args = [a for a in argv if not a.startswith("--")]
    cmd = args[0] if args and args[0] in ("paint", "build", "install", "compare", "all") else "all"
    names = args[1:] if args and args[0] == cmd else args
    sheets = [sheet_of(n) if n != "shadow_king" else n for n in names] or all_sheets()
    os.makedirs(OUT, exist_ok=True)
    bad = 0
    for sheet in sheets:
        if not os.path.exists(os.path.join(SHEETS, sheet + ".json")):
            print("%s: no such sheet" % sheet)
            bad += 1
            continue
        if cmd in ("paint", "all"):
            for pose in poses_of(sheet):
                err = paint(pose, redo)
                print("%s: %s" % (pose, err or "painted"), flush=True)
                bad += bool(err)
        if cmd in ("build", "all"):
            img = build(sheet)
            if img is None:
                print("%s: a pose has no picture yet (paint first)" % sheet)
                bad += 1
                continue
            pygame.image.save(img, os.path.join(OUT, sheet + ".png"))
            print("%s: built" % sheet, flush=True)
        if cmd in ("compare", "all"):
            print("%s: %s" % (sheet, compare(sheet)))
        if cmd == "install":
            print(install(sheet))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
