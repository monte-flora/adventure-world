"""pixi run local-caves [name] [--list] [--count N] [--gain G]: paint the caves on this Mac, no website.

Walks the same caves as gemini-caves (the redo list, levels/polish/redo.txt, first, then every cave with no
painting). For each: the words (polish.py export, if missing) give the place (prompt.txt's "Place:" line);
the local picture model (mflux, FLUX.2 klein, gemini_next.mflux) paints a tileable rock texture and a wide
background; then the cave's own walls (# and the secret walls F in the cave file) are drawn in that rock over that background,
with a lit lip on the ledge tops and a dark rim into the air, at 32 px a block. The picture goes into
levels/polish/<cave>/ and polish.py import makes painted.webp. The parts stay in levels/polish/<cave>/local/
(git-ignored) and are used again next time, so `pixi run local-caves 04 --gain 1.5` only redraws.
A cave on the redo list gets new parts, with what to fix added to the words. Caves with `dark: yes` get
gain 2.0 (brighter), the rest 1.0; --gain sets it. About 72 s a cave.
"""

import math
import os
import shutil
import subprocess
import sys
import time

os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")      # never any sound from a tool
import pygame  # noqa: E402

import gemini_caves as gc  # noqa: E402
import gemini_next as gn  # noqa: E402

TILE = 32                       # a block, in game pixels
REPEAT = 384                    # the rock texture repeats every 12 blocks
AIR_PIXELS = 900_000            # the background's size: about 0.9 MP, the cave's shape
ROCK_SEED, AIR_SEED = 5, 6
STYLE = ("Crisp pixel art, chunky pixels, limited dark palette, grim epic fantasy, 2D side-view platformer "
         "game art. No text, no characters.")
ROCK_WORDS = ("Seamless tileable texture of a solid dark rock wall for this place: %s Many small stones and "
              "rough rock, fine cracks, seen straight on, flat even dim light, no objects, uniform pattern "
              "edge to edge. ")
AIR_WORDS = ("Wide panoramic background deep inside this place: %s Far distant dim walls and small faraway "
             "details, soft light shafts from above, faint warm glow, dusty air, everything small and far "
             "away, nothing in the foreground, no floor. ")
DEFAULT_PLACE = "a dark ancient underground place."
DARK_RIM = (8, 6, 10)


def parts_dir(name, levels=gc.LEVELS):
    return os.path.join(gc.polish_dir(name, levels), "local")


def load_rows(path):
    sys.path.insert(0, gc.ROOT)
    import cave_files
    return cave_files.load_cave(path)[1], cave_files.load_settings(path)


def mask(rows):
    """[[True for rock (# and the secret wall F, which must look like rock), False for anything else]],
    every row as long as the longest."""
    cols = max(len(r) for r in rows)
    return [[ch in "#F" for ch in r.ljust(cols)] for r in rows]


def is_dark(settings):
    return any(line.split(":", 1)[0].strip() == "dark" and line.split(":", 1)[1].strip() == "yes"
               for line in settings if ":" in line)


def place(name, levels=gc.LEVELS):
    """The words after "Place:" in the cave's prompt.txt."""
    try:
        for line in open(os.path.join(gc.polish_dir(name, levels), "prompt.txt"), encoding="utf-8"):
            if line.startswith("Place:"):
                return line[len("Place:"):].strip() or DEFAULT_PLACE
    except OSError:
        pass
    return DEFAULT_PLACE


def air_size(cols, rows):
    """(w, h): about AIR_PIXELS in the cave's shape, each a multiple of 16 from 256 to 2048."""
    h = math.sqrt(AIR_PIXELS / (cols / rows))
    fit = lambda v: max(256, min(2048, int(v) // 16 * 16))  # noqa: E731
    return fit(h * cols / rows), fit(h)


def brighten(surf, f):
    """Every colour times f (kept under 255)."""
    table = bytes(min(255, int(v * f)) for v in range(256))
    return pygame.image.frombytes(pygame.image.tobytes(surf, "RGB").translate(table), surf.get_size(), "RGB")


def runs(m, test):
    """(row, first col, length) for each run of blocks in a row where test(row, col) holds."""
    for r, row in enumerate(m):
        c = 0
        while c < len(row):
            if test(r, c):
                start = c
                while c < len(row) and test(r, c):
                    c += 1
                yield r, start, c - start
            else:
                c += 1


def compose(m, rock_png, air_png, out, gain=1.0):
    """The cave's picture, cols*32 x rows*32: rock texture where m is rock, the background in the air."""
    rows, cols = len(m), len(m[0])
    W, H = cols * TILE, rows * TILE
    tile = brighten(pygame.transform.smoothscale(pygame.image.load(rock_png), (REPEAT, REPEAT)), 0.55 * gain)
    rock = pygame.Surface((W, H))
    for y in range(0, H, REPEAT):
        for x in range(0, W, REPEAT):
            rock.blit(tile, (x, y))
    pic = brighten(pygame.transform.smoothscale(pygame.image.load(air_png), (W, H)), 1.1 * gain)
    for r, c, n in runs(m, lambda r, c: m[r][c]):
        rect = pygame.Rect(c * TILE, r * TILE, n * TILE, TILE)
        pic.blit(rock, rect, rect)
    # lit lip: the top 5 px of rock that has air above it (and 1 px round that), twice as bright, at 70 %
    for r, c, n in runs(m, lambda r, c: r > 0 and m[r][c] and not m[r - 1][c]):
        rect = pygame.Rect(c * TILE - 1, r * TILE - 1, n * TILE + 2, 7).clip(pic.get_rect())
        lit = brighten(pic.subsurface(rect), 2.0)
        lit.set_alpha(178)
        pic.blit(lit, rect)
    # dark rim: air within 4 px of rock, soft-edged, darkened up to 55 % (drawn at 4 px a cell, then smoothed)
    q = TILE // 4
    small = pygame.Surface((cols * q, rows * q))
    for r, c, n in runs(m, lambda r, c: m[r][c]):
        small.fill((255, 255, 255), (c * q, r * q, n * q, q))
    rim = small.copy()
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            rim.blit(small, (dx, dy), special_flags=pygame.BLEND_RGB_MAX)
    rim.blit(small, (0, 0), special_flags=pygame.BLEND_RGB_SUB)
    rim = pygame.transform.smoothscale(pygame.transform.smoothscale(rim, (cols * q // 2 or 1, rows * q // 2 or 1)), (W, H))
    alpha = pygame.image.tobytes(rim, "RGB")[0::3].translate(bytes(int(v * 0.55) for v in range(256)))
    rgba = bytearray(bytes(DARK_RIM) + b"\0") * (W * H)
    rgba[3::4] = alpha
    pic.blit(pygame.image.frombytes(bytes(rgba), (W, H), "RGBA"), (0, 0))
    pygame.image.save(pic, out)
    return out


def make_parts(name, levels=gc.LEVELS, note=None, run_cmd=subprocess.run):
    """rock.png and air.png in the cave's local/ folder (kept from last time unless there is a fix).
    Returns None or what went wrong."""
    d = parts_dir(name, levels)
    os.makedirs(d, exist_ok=True)
    rows, _ = load_rows(dict(gc.caves(levels))[name])
    m = mask(rows)
    where = place(name, levels)
    fix = " Fix from last time: %s." % note if note else ""
    words = []
    for part, text, size, seed in (("rock", ROCK_WORDS % where, (1024, 1024), ROCK_SEED),
                                   ("air", AIR_WORDS % where, air_size(len(m[0]), len(m)), AIR_SEED)):
        text = text + STYLE + fix
        words.append("%s: seed %d, %dx%d\n%s\n" % ((part, seed) + size + (text,)))
        dst = os.path.join(d, part + ".png")
        if os.path.exists(dst) and not note:
            continue
        tmp = os.path.join(d, part + "_new.png")
        if os.path.exists(tmp):
            os.remove(tmp)
        err = gn.mflux(text, size[0], size[1], seed, tmp, run_cmd)
        if err:
            return err
        os.replace(tmp, dst)
    with open(os.path.join(d, "words.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(words))
    return None


def paint(name, levels=gc.LEVELS, gain=None, run_cmd=subprocess.run):
    """One cave, start to end. Returns None or what went wrong."""
    path = dict(gc.caves(levels))[name]
    redo_dir = os.path.join(levels, "polish")
    note = gn.redo_notes(redo_dir).get(name)
    gc.export(name, path, levels, run_cmd)
    err = make_parts(name, levels, note, run_cmd)
    if err:
        return err
    rows, settings = load_rows(path)
    if gain is None:
        gain = 2.0 if is_dark(settings) else 1.0
    d = parts_dir(name, levels)
    compose(mask(rows), os.path.join(d, "rock.png"), os.path.join(d, "air.png"), os.path.join(d, "painted.png"), gain)
    shutil.copy(os.path.join(d, "painted.png"), os.path.join(gc.polish_dir(name, levels), "local_painted.png"))
    if run_cmd([sys.executable, gc.POLISH, "import", path], check=False).returncode != 0:
        return "polish import had a problem (see above)"
    notes = gn.redo_notes(redo_dir)
    if notes.pop(name, None) is not None:
        gn.save_redo(notes, redo_dir)
    return None


def run(name=None, count=None, gain=None, levels=gc.LEVELS, run_cmd=subprocess.run, clock=time.time):
    queue = [name] if name else gc.todo(levels)[:count]
    if not queue:
        print("All %d caves painted. (pixi run gemini-caves --redo NAME \"what to fix\" puts one on the list.)"
              % len(gc.names(levels)))
        return 0
    problem = gn.mflux_missing()
    if problem:
        print(problem)
        return 1
    failed = []
    start = clock()
    for k, cur in enumerate(queue):
        t0 = clock()
        err = paint(cur, levels, gain, run_cmd)
        if err:
            failed.append(cur)
        print("[%d/%d] %-34s %s  %d s" % (k + 1, len(queue), cur, "FAILED: " + err if err else "painted", clock() - t0),
              flush=True)
    print("\n%d painted, %d failed, %d min." % (len(queue) - len(failed), len(failed), round((clock() - start) / 60)))
    if failed:
        print("Failed: " + ", ".join(failed))
    return 1 if failed else 0


def main(argv, levels=gc.LEVELS):
    if "--list" in argv:
        return gc.main(["--list"], levels)
    numbers = {}
    for flag, kind in (("--count", int), ("--gain", float)):
        if flag in argv:
            i = argv.index(flag)
            try:
                numbers[flag] = kind(argv[i + 1])
            except (IndexError, ValueError):
                print("%s needs a number: pixi run local-caves %s %s" % (flag, flag, "3" if kind is int else "1.5"))
                return 1
            argv = argv[:i] + argv[i + 2:]
    cur = gc.find(argv[0], levels) if argv else None
    if argv and not cur:
        print("No cave called %s. Try: pixi run local-caves --list" % argv[0])
        return 1
    try:
        return run(cur, numbers.get("--count"), numbers.get("--gain"), levels)
    except KeyboardInterrupt:
        print("\nStopped.")
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
