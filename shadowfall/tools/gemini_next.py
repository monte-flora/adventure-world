"""pixi run gemini-next [name] [--list] [--redo NAME "what to fix"] [--downloads DIR] [--set characters]
[--local [--count N] [--seed N]]: make the realm's Gemini art (or, with --set characters, the characters'
in art/gemini/) one picture at a time.

First the pictures on the redo list (realm/gemini/redo.txt, one "name: what to fix" per line; the fix is
added to the prompt and the line is crossed off once the new picture is imported), then each prompt with
no picture in realm/gemini/in/ yet: put STYLE.txt + the prompt on the clipboard,
open Gemini in the browser (once), wait for the picture to land in ~/Downloads, move it to
in/<name>.<ext> and run import_art.sh on it. macOS (pbcopy, open). It never touches the website
beyond opening it: no clicking, no scraping, no API, no keys.

--local: no website at all. A picture model on this Mac (mflux, FLUX.2 klein) paints every picture on the
same to-do list from the same words, the background is made the flat key colour the import wants, and the
same import runs. Each picture's words and seed are kept in in/<name>.local.txt (a remake takes the next
seed), a picture it replaces goes to rejected/, and local_sheet.jpg shows all it made this run.
"""

import glob
import os
import re
import select
import shutil
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
SHADOWFALL = os.path.dirname(HERE)
GEMINI = os.path.join(SHADOWFALL, "realm", "gemini")
IMPORT_ART = os.path.join(HERE, "import_art.sh")
# --set NAME: which Gemini folder and import script (realm is the default)
SETS = {
    "realm": (GEMINI, IMPORT_ART),
    "characters": (os.path.join(SHADOWFALL, "art", "gemini"), os.path.join(HERE, "import_characters.sh")),
}
GEMINI_URL = "https://gemini.google.com/app"
IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".webp")
MOVING_EXTS = (".gif", ".mp4", ".webm")  # a face_* may be Gemini's "animate" GIF or video
PARTIAL_EXTS = (".crdownload", ".part", ".download")
# --local: the picture model on this Mac (uv tool install mflux; the model is already downloaded)
MFLUX = os.environ.get("MFLUX") or next((p for p in (os.path.expanduser("~/.local/bin/mflux-generate-flux2"),
                                                     shutil.which("mflux-generate-flux2")) if p and os.path.exists(p)),
                                          os.path.expanduser("~/.local/bin/mflux-generate-flux2"))
MODEL_ID = "mflux-community/flux2-klein-4b-mflux-q8"    # found offline in the Hugging Face cache
LOCAL_MODELS = "~/.cache/huggingface/hub/models--mflux-community--flux2-klein-4b-mflux-q8/snapshots/*"
INSTALL = ("  uv tool install --python 3.12 mflux\n"
           "  HF_HUB_DISABLE_XET=1 uv run --with huggingface_hub python -c "
           "\"from huggingface_hub import snapshot_download; snapshot_download('%s')\"" % MODEL_ID)
LOCAL_SEED = 7
KEYS = {"#FF00FF": (255, 0, 255), "#00FF00": (0, 255, 0)}  # the flat background a prompt asks for


def is_ground(name):
    """ground_grass, or a land's own ground like wintermarch_ground_snow."""
    return name.startswith("ground_") or "_ground_" in name


def prompt_names(gemini=GEMINI):
    names = [f[:-4] for f in os.listdir(os.path.join(gemini, "prompts")) if f.endswith(".txt")]
    return sorted(names, key=lambda n: (not is_ground(n), n))


def exts_for(name):
    return IMAGE_EXTS + MOVING_EXTS if name.startswith("face_") else IMAGE_EXTS


def done_file(name, gemini=GEMINI):
    for ext in exts_for(name):
        p = os.path.join(gemini, "in", name + ext)
        if os.path.exists(p):
            return p
    return None


def missing(gemini=GEMINI):
    return [n for n in prompt_names(gemini) if not done_file(n, gemini)]


def redo_notes(gemini=GEMINI):
    """{name: what to fix} from redo.txt, in file order."""
    p = os.path.join(gemini, "redo.txt")
    notes = {}
    if os.path.exists(p):
        for line in open(p):
            if ":" in line and not line.lstrip().startswith("#"):
                n, note = line.split(":", 1)
                notes[n.strip()] = note.strip()
    return notes


def save_redo(notes, gemini=GEMINI):
    with open(os.path.join(gemini, "redo.txt"), "w") as f:
        f.writelines("%s: %s\n" % kv for kv in notes.items())


def todo(gemini=GEMINI):
    """Redos first, then the missing ones."""
    redo = [n for n in redo_notes(gemini) if n in prompt_names(gemini)]
    return redo + [n for n in missing(gemini) if n not in redo]


def full_name(name, gemini=GEMINI):
    """dirt_road -> ground_dirt_road (the name import-art uses also works)."""
    names = prompt_names(gemini)
    return name if name in names or "ground_" + name not in names else "ground_" + name


def style_file(name, gemini=GEMINI):
    """STYLE.txt; the characters' folder has STYLE_portraits.txt (portrait_*, face_*) and STYLE_characters.txt."""
    if name.startswith(("portrait_", "face_")) and os.path.exists(os.path.join(gemini, "STYLE_portraits.txt")):
        return "STYLE_portraits.txt"
    return "STYLE_characters.txt" if os.path.exists(os.path.join(gemini, "STYLE_characters.txt")) else "STYLE.txt"


def clip_text(name, gemini=GEMINI, note=None):
    style = open(os.path.join(gemini, style_file(name, gemini))).read().strip()
    prompt = open(os.path.join(gemini, "prompts", name + ".txt")).read().strip()
    fix = "\n\nFix from last time: " + note if note else ""
    return style + "\n\n" + prompt + fix + "\n"


def images_in(folder, exts=IMAGE_EXTS):
    out = {}
    for f in os.listdir(folder):
        p = os.path.join(folder, f)
        low = f.lower()
        if low.startswith(".") or low.endswith(PARTIAL_EXTS) or not low.endswith(exts):
            continue
        try:
            st = os.stat(p)
        except OSError:
            continue
        out[p] = (st.st_mtime, st.st_size)
    return out


def check_download(folder, before, since, sizes, exts=IMAGE_EXTS):
    """One look at the folder. A new picture counts once its size is the same as last look.
    before: {path: (mtime, size)} at the start; sizes: {path: size} from the last look (updated)."""
    for p, (mtime, size) in sorted(images_in(folder, exts).items()):
        if p in before and mtime <= since:
            continue
        if size > 0 and sizes.get(p) == size:
            return p
        sizes[p] = size
    return None


def read_key():
    """n or q if one was pressed, else None. Needs a terminal in cbreak mode."""
    if sys.stdin.isatty() and select.select([sys.stdin], [], [], 0)[0]:
        c = sys.stdin.read(1).lower()
        if c in ("n", "q"):
            return c
    return None


def wait_download(folder, before, since, exts=IMAGE_EXTS, key=read_key, poll=0.5, sleep=time.sleep):
    """Returns the settled picture's path, or "n" / "q" if that key was pressed."""
    sizes = {}
    while True:
        k = key()
        if k:
            return k
        p = check_download(folder, before, since, sizes, exts)
        if p:
            return p
        sleep(poll)


def move_in(src, name, gemini=GEMINI):
    old = done_file(name, gemini)
    while old:
        os.remove(old)
        old = done_file(name, gemini)
    ext = os.path.splitext(src)[1].lower()
    dst = os.path.join(gemini, "in", name + ext)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.move(src, dst)
    return dst


def out_path(name):
    sub = "ground" if is_ground(name) else "props"
    return os.path.join(SHADOWFALL, "realm", sub, name.removeprefix("ground_") + ".png")


# ---- --local: paint the pictures on this Mac ----

def local_model():
    """$MFLUX_MODEL, or MODEL_ID once it is downloaded. None when there is none."""
    return os.environ.get("MFLUX_MODEL") or (MODEL_ID if glob.glob(os.path.expanduser(LOCAL_MODELS)) else None)


def picture_size(text):
    """(w, h) from the prompt's "1024x1024" (each a multiple of 16, as the model needs), else a square."""
    m = re.search(r"\b(\d{3,4})x(\d{3,4})\b", text)
    w, h = (int(m.group(1)), int(m.group(2))) if m else (1024, 1024)
    return w // 16 * 16, h // 16 * 16


def key_colour(text):
    """The flat background colour the prompt asks for, or None (a ground texture has none)."""
    for code, rgb in KEYS.items():
        if code in text.upper():
            return rgb
    return None


def background_mask(px, w, h, far=45, step=12, hole=24, key=None):
    """Which pixels are background: 1 or 0 for each pixel of the RGB bytes px.
    The background colour is the middle colour of the picture's rim. A flood from the 4 edges takes every
    pixel that is close to its neighbour (step: follows a soft gradient) and not too far from the rim
    colour (far: stops at an outline). Then closed-in gaps (between legs, under a bridge) that are very
    near the flooded colour (hole) are taken too, but only when the rim is the key's kind of colour (given
    a key): now and then the model paints grey instead, and then grey mail would go with it."""
    rim = [i for x in range(w) for i in (x, (h - 1) * w + x)] + [i for y in range(h) for i in (y * w, y * w + w - 1)]
    ref = [sorted(px[3 * i + c] for i in rim)[len(rim) // 2] for c in range(3)]

    def near(i, r, g, b, lim):
        j = 3 * i
        return abs(px[j] - r) <= lim and abs(px[j + 1] - g) <= lim and abs(px[j + 2] - b) <= lim

    mask = bytearray(w * h)
    stack = []
    for i in rim:
        if not mask[i] and near(i, ref[0], ref[1], ref[2], far):
            mask[i] = 1
            stack.append(i)
    total = [0, 0, 0]
    count = 0
    while stack:
        i = stack.pop()
        j = 3 * i
        r, g, b = px[j], px[j + 1], px[j + 2]
        total[0] += r
        total[1] += g
        total[2] += b
        count += 1
        x = i % w
        for n in (i - w, i + w, i - 1 if x else -1, i + 1 if x < w - 1 else -1):
            if 0 <= n < w * h and not mask[n] and near(n, r, g, b, step) and near(n, ref[0], ref[1], ref[2], far):
                mask[n] = 1
                stack.append(n)
    hi = [ref[c] for c in range(3) if (key or (255, 255, 255))[c]]
    lo = [ref[c] for c in range(3) if not (key or (255, 255, 255))[c]]
    if count and (not lo or min(hi) - max(lo) > 30):
        r, g, b = (t // count for t in total)
        for i in range(w * h):
            if not mask[i] and near(i, r, g, b, hole):
                mask[i] = 1
    return mask


def fix_background(src, dst, key):
    """The model paints a dull pink where the prompt says pure magenta, and the import keys out the pure
    colour: paint the background the key colour. Returns the share of the picture that was background."""
    os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
    import pygame
    surf = pygame.image.load(src)
    w, h = surf.get_size()
    px = bytearray(pygame.image.tobytes(surf, "RGB"))
    mask = background_mask(px, w, h, key=key)
    for i in range(w * h):
        if mask[i]:
            px[3 * i:3 * i + 3] = bytes(key)
    pygame.image.save(pygame.image.frombytes(bytes(px), (w, h), "RGB"), dst)
    return sum(mask) / float(w * h)


def local_notes(name, gemini=GEMINI):
    return os.path.join(gemini, "in", name + ".local.txt")


def next_seed(name, gemini=GEMINI):
    """LOCAL_SEED the first time; a remake takes the seed after the last one, so it comes out different."""
    try:
        return int(re.search(r"^seed: (\d+)", open(local_notes(name, gemini)).read(), re.M).group(1)) + 1
    except (OSError, AttributeError):
        return LOCAL_SEED


def keep_old(name, gemini=GEMINI, stamp=None):
    """A picture --local is about to replace is kept: in/oak.jpeg -> rejected/oak_was_<date>.jpeg."""
    kept = []
    old = done_file(name, gemini)
    while old:
        stamp = stamp or time.strftime("%Y%m%d_%H%M%S")
        dst = os.path.join(gemini, "rejected", "%s_was_%s%s" % (name, stamp, os.path.splitext(old)[1]))
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.move(old, dst)
        kept.append(dst)
        old = done_file(name, gemini)
    return kept


def mflux_missing():
    """None when mflux and its model are on this Mac, else what is missing and how to get it."""
    if local_model() and os.path.exists(MFLUX):
        return None
    what = MODEL_ID if os.path.exists(MFLUX) else MFLUX
    return "no local model: %s is missing. Get mflux and the model with:\n%s" % (what, INSTALL)


def mflux(text, w, h, seed, out, run_cmd=subprocess.run, images=None):
    """Runs the local picture model (gemini-next --local, local-caves, local-hero): text -> a w x h picture at
    `out` (a fresh path: mflux never writes over a file). With `images` (paths) it paints from those
    pictures (mflux's -edit tool), which keeps a character the same. None when it worked, else what went wrong."""
    missing_model = mflux_missing()
    if missing_model:
        return missing_model
    cmd = [MFLUX + "-edit" if images else MFLUX, "--model", local_model(), "--base-model", "flux2-klein-4b",
           "--prompt", text, "--width", str(w), "--height", str(h), "--steps", "4", "--seed", str(seed), "--output", out]
    if images:
        cmd += ["--image-paths", *images]
    r = run_cmd(cmd, env=dict(os.environ, HF_HUB_OFFLINE="1"), capture_output=True, text=True, check=False)
    if r.returncode != 0 or not os.path.exists(out):
        lines = (getattr(r, "stderr", "") or "").strip().splitlines()
        return "the model made no picture (%s)" % (lines[-1] if lines else "exit %d" % r.returncode)
    return None


def paint_local(text, seed, out, run_cmd=subprocess.run):
    """The prompt's picture, at the size it asks for."""
    return mflux(text, *picture_size(text), seed, out, run_cmd)


def contact_sheet(paths, dst, cell=256, cols=6):
    """All the pictures in one JPG, each with its name under it."""
    os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
    import pygame
    pygame.font.init()
    font = pygame.font.Font(None, 20)
    cols = min(cols, len(paths))
    rows = (len(paths) + cols - 1) // cols
    sheet = pygame.Surface((cols * cell, rows * (cell + 20)))
    sheet.fill((24, 24, 28))
    for k, p in enumerate(paths):
        pic = pygame.image.load(p)
        s = min(cell / pic.get_width(), cell / pic.get_height())
        small = pygame.transform.smoothscale(pic, (max(1, int(pic.get_width() * s)), max(1, int(pic.get_height() * s))))
        x, y = k % cols * cell, k // cols * (cell + 20)
        sheet.blit(small, (x + (cell - small.get_width()) // 2, y + (cell - small.get_height()) // 2))
        sheet.blit(font.render(os.path.basename(p).rsplit(".", 1)[0], True, (230, 230, 230)), (x + 4, y + cell + 3))
    pygame.image.save(sheet, dst)
    return dst


def run_local(name=None, count=None, seed=None, gemini=GEMINI, importer=IMPORT_ART, run_cmd=subprocess.run,
              fix=fix_background, sheet=contact_sheet, clock=time.time):
    """--local: paint each picture on the to-do list (or the named one) here, fix its background, put it
    in in/ and import it. A picture that fails is passed over; the end says which."""
    if name:
        queue = [name]
    else:
        # a hero row is 3-4 figures who must be the same person: the local model does not hold that
        heroes = [n for n in todo(gemini) if n.startswith("hero_")]
        queue = [n for n in todo(gemini) if n not in heroes][:count]
        if heroes:
            print("Left for Gemini: %d hero rows (name one to try it here: --local %s)." % (len(heroes), heroes[0]))
    if not queue:
        print("Nothing to make. (pixi run gemini-next --redo NAME \"what to fix\" puts one on the list.)")
        return 0
    made, failed, good = [], [], 0
    tmp = tempfile.mkdtemp(prefix="gemini_local_")
    start = clock()
    try:
        for k, cur in enumerate(queue):
            note = redo_notes(gemini).get(cur)
            text = clip_text(cur, gemini, note)
            s = next_seed(cur, gemini) if seed is None else seed
            t0 = clock()
            raw = os.path.join(tmp, "%s_%d_raw.png" % (cur, k))
            err = paint_local(text, s, raw, run_cmd)
            if not err:
                key = key_colour(text)
                if key:
                    fixed = os.path.join(tmp, "%s_%d.png" % (cur, k))
                    share = fix(raw, fixed, key)
                    if share < 0.05:
                        err = "no flat background found around it"
                else:
                    fixed = raw
            if not err:
                keep_old(cur, gemini)
                dst = os.path.join(gemini, "in", cur + ".png")
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.move(fixed, dst)
                with open(local_notes(cur, gemini), "w") as f:
                    f.write("seed: %d\nmodel: flux2-klein-4b, 4 steps, %dx%d\n\n%s" % ((s,) + picture_size(text) + (text,)))
                # import-art knows ground textures without the prefix: ground_grass -> grass
                if run_cmd(["sh", importer, cur.removeprefix("ground_")], check=False).returncode != 0:
                    err = "the import had a problem (the picture is in in/)"
                else:
                    notes = redo_notes(gemini)
                    if notes.pop(cur, None) is not None:
                        save_redo(notes, gemini)
                made.append(dst)
            if err:
                failed.append(cur)
            else:
                good += 1
            print("[%d/%d] %-34s %s  %d s  (seed %d)" % (k + 1, len(queue), cur, "FAILED: " + err if err else "ok", clock() - t0, s),
                  flush=True)
    except KeyboardInterrupt:
        print("\nStopped.")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    print("\n%d made, %d failed, %d min." % (good, len(failed), round((clock() - start) / 60)))
    if failed:
        print("Failed: " + ", ".join(failed))
    if made:
        print("Look at them all: " + sheet(made, os.path.join(gemini, "local_sheet.jpg")))
    return 1 if failed else 0


def cbreak():
    """Put the terminal in cbreak mode so n/q work without Enter. Returns an undo function."""
    if not sys.stdin.isatty():
        return lambda: None
    import termios
    import tty
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    tty.setcbreak(fd)
    return lambda: termios.tcsetattr(fd, termios.TCSADRAIN, old)


def run(name=None, downloads=None, gemini=GEMINI, run_cmd=subprocess.run, wait=wait_download, importer=IMPORT_ART):
    downloads = downloads or os.path.expanduser("~/Downloads")
    opened = False
    skipped = set()
    made = 0
    while True:
        if name:
            queue = [name]
        else:
            queue = [n for n in todo(gemini) if n not in skipped]
        if not queue:
            left = len(todo(gemini))
            if left:
                print("Done for now. %d still to make (pixi run gemini-next --list)." % left)
            else:
                print("All %d done." % len(prompt_names(gemini)))
            return 0
        cur = queue[0]
        note = redo_notes(gemini).get(cur)
        left = len(todo(gemini))
        print("\n== %s%s  (%d left)" % (cur, "  (redo: %s)" % note if note else "", left))
        run_cmd(["pbcopy"], input=clip_text(cur, gemini, note).encode(), check=True)
        since = time.time()
        exts = exts_for(cur)
        before = images_in(downloads, exts)
        print("Copied. Paste into Gemini, send, then download the picture you like. (n = skip, q = quit)")
        if not opened:
            run_cmd(["open", GEMINI_URL], check=False)
            opened = True
        got = wait(downloads, before, since, exts)
        if got == "q":
            print("Bye. %d made this time." % made)
            return 0
        if got == "n":
            print("Skipped %s." % cur)
            skipped.add(cur)
            if name:
                return 0
            continue
        dst = move_in(got, cur, gemini)
        print("Got it: in/%s" % os.path.basename(dst))
        # import-art knows ground textures without the prefix: ground_grass -> grass
        r = run_cmd(["sh", importer, cur.removeprefix("ground_")], check=False)
        if r.returncode != 0:
            print("The import had a problem with %s (see above)." % cur)
        else:
            print("Made %s" % (os.path.relpath(out_path(cur), os.path.dirname(SHADOWFALL)) if importer == IMPORT_ART else cur))
            notes = redo_notes(gemini)
            if notes.pop(cur, None) is not None:
                save_redo(notes, gemini)
        made += 1
        if name:
            return 0


def main(argv, gemini=None):
    downloads = None
    which = "realm"
    if "--set" in argv:
        i = argv.index("--set")
        which = argv[i + 1] if len(argv) > i + 1 else ""
        argv = argv[:i] + argv[i + 2:]
        if which not in SETS:
            print("No set called %s. Try: --set %s" % (which, " or --set ".join(SETS)))
            return 1
    folder, importer = SETS[which]
    gemini = gemini or folder
    if "--downloads" in argv:
        i = argv.index("--downloads")
        downloads = argv[i + 1]
        argv = argv[:i] + argv[i + 2:]
    local = "--local" in argv
    argv = [a for a in argv if a != "--local"]
    numbers = {}
    for flag in ("--count", "--seed"):
        if flag in argv:
            i = argv.index(flag)
            if len(argv) < i + 2 or not argv[i + 1].isdigit():
                print("%s needs a number: pixi run gemini-next --local %s 20" % (flag, flag))
                return 1
            numbers[flag] = int(argv[i + 1])
            argv = argv[:i] + argv[i + 2:]
    if "--redo" in argv:
        i = argv.index("--redo")
        if len(argv) < i + 3:
            print('Say what to fix: pixi run gemini-next --redo dirt_road "no stripes, even all over"')
            return 1
        name = full_name(argv[i + 1], gemini)
        if name not in prompt_names(gemini):
            print("No prompt called %s. Try: pixi run gemini-next --list" % name)
            return 1
        notes = redo_notes(gemini)
        notes[name] = argv[i + 2]
        save_redo(notes, gemini)
        print("On the redo list: %s (%s). Run pixi run gemini-next to make it." % (name, argv[i + 2]))
        return 0
    if "--list" in argv:
        notes = redo_notes(gemini)
        for n in prompt_names(gemini):
            if n in notes:
                print("redo     %s  (%s)" % (n, notes[n]))
            else:
                print(("done     " if done_file(n, gemini) else "missing  ") + n)
        print("%d of %d done." % (len(prompt_names(gemini)) - len(missing(gemini)), len(prompt_names(gemini))))
        return 0
    name = full_name(argv[0], gemini) if argv else None
    if name and name not in prompt_names(gemini):
        print("No prompt called %s. Try: pixi run gemini-next --list" % name)
        return 1
    if local:
        return run_local(name, numbers.get("--count"), numbers.get("--seed"), gemini, importer)
    undo = cbreak()
    try:
        return run(name, downloads, gemini, importer=importer)
    except KeyboardInterrupt:
        print("\nBye.")
        return 0
    finally:
        undo()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
