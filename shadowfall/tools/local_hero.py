"""pixi run local-hero [pose ...] [--list] [--redo]: paint the hero's missing poses on this Mac, no website.

Gemini drew the hero standing, walking, swinging and raising the lantern (art/gemini/in/hero_*). The cave
hero also jumps, falls, crawls, swims..., and the map hero rolls and walks toward you. For each such pose the
local model (mflux, FLUX.2 klein, gemini_next.mflux) paints from one of Gemini's own frames (so it stays the
same hero: hood, jerkin, pauldrons, chainmail, red belt, cloak, lantern), the background is made flat magenta,
and it is saved as art/gemini/local/<name>.png (git-ignored: it is made from your Gemini art). Poses already
there are kept (--redo paints them again, with the next seed). Then `import-hero-side` and `import-hero` run.
About 2 minutes a pose.
"""

import os
import subprocess
import sys

os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")      # never any sound from a tool
import pygame  # noqa: E402

import gemini_next as gn  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(gn.SHADOWFALL, "art", "gemini")
IN = os.path.join(ART, "in")
LOCAL = os.path.join(ART, "local")
MAGENTA = (255, 0, 255)
SEED = 1
SIZE = 1024
HERO = ("The same hooded hero from the reference picture: same dark navy hood and long dark-blue cloak, brown "
        "leather jerkin, steel shoulder pauldrons, chainmail skirt, red belt, brown boots, glowing lantern, "
        "sword. Same pixel-art style. Full body, one figure only, centred, on a flat pure magenta #FF00FF "
        "background, no shadow, no ground. ")
SIDE = "Side view facing right. Pose: "
BACK = "Seen from behind (back view, no face visible). Pose: "
# name: (Gemini picture, which figure, of how many, mirror it to face right, words, [w, h])
POSES = {
    "hero_side_jump": ("hero_idle_side", 0, 4, True, HERO + SIDE + "jumping up into the air, knees tucked up, "
                       "cloak flowing down behind, lantern in the back hand, sword sheathed at hip."),
    "hero_side_fall": ("hero_idle_side", 0, 4, True, HERO + SIDE + "falling down through the air, legs "
                       "dangling, arms raised up a little, cloak billowing up above."),
    "hero_side_land": ("hero_idle_side", 0, 4, True, HERO + SIDE + "landing from a jump, crouched low with bent "
                       "knees, one hand down, cloak settling."),
    "hero_side_pogo": ("hero_idle_side", 0, 4, True, HERO + SIDE + "in mid-air, stabbing the sword straight "
                       "down below his feet with both hands, blade pointing to the ground, knees bent."),
    "hero_side_wall_slide": ("hero_idle_side", 0, 4, True, HERO + SIDE + "sliding down a wall on his right "
                             "side, back hand and boot pressed against an invisible wall to the right, body "
                             "crouched, cloak flapping up."),
    "hero_side_dash": ("hero_idle_side", 0, 4, True, HERO + SIDE + "dashing forward fast, body leaning far "
                       "forward to the right, one leg stretched back, cloak streaming behind."),
    "hero_side_swim": ("hero_idle_side", 0, 4, True, HERO + SIDE + "swimming, body horizontal, arms stroking "
                       "forward to the right, legs kicking behind, cloak trailing."),
    "hero_side_crawl": ("hero_idle_side", 0, 4, True, HERO + SIDE + "crawling on hands and knees low to the "
                        "ground, body horizontal, head forward to the right, lantern in one hand."),
    "hero_side_hurt": ("hero_idle_side", 0, 4, True, HERO + SIDE + "hit and knocked back, leaning backwards, "
                       "arms flung out, one foot lifted, face wincing."),
    "hero_side_death": ("hero_idle_side", 0, 4, True, HERO + SIDE + "collapsed, kneeling and slumping forward "
                        "onto the ground, defeated, lantern dropped beside him."),
    "hero_side_climb": ("hero_walk_up", 0, 4, False, HERO + BACK + "climbing a ladder, left arm reaching high "
                        "up, right arm lower gripping, right knee raised, lantern hanging from the belt.", None, 2),
    "hero_top_roll": ("hero_idle_side", 0, 4, True, HERO + SIDE + "curled up into a tight round ball "
                      "mid-somersault, tumbling forward, knees to chest, head tucked, cloak wrapped around the body."),
    "hero_top_walk_down": ("hero_idle_down", -1, 4, False, "The same hooded hero from the reference picture, "
                           "four times side by side, same outfit and same pixel-art style, facing the viewer, on "
                           "a flat pure magenta #FF00FF background. A walking cycle toward the viewer: frame 1 "
                           "left foot forward, frame 2 feet together, frame 3 right foot forward, frame 4 feet "
                           "together. Lantern in his left hand, sword at the hip.", (1376, 768)),
}
# climb is two pictures side by side (left arm up, right arm up): painted one by one, then joined
CLIMB_B = ("climbing a ladder, left arm reaching high up", "climbing a ladder, right arm reaching high up")


def source(name, folder=IN):
    """The Gemini picture called `name` in in/, or None."""
    for e in gn.IMAGE_EXTS:
        p = os.path.join(folder, name + e)
        if os.path.exists(p):
            return p
    return None


def reference(src, index, count, mirror, dst, size=(SIZE, SIZE)):
    """One figure of a Gemini picture (index -1: the whole picture) on magenta, `size`, as the model's
    reference: the figure fills 90% of the height, centred."""
    pic = pygame.image.load(src)
    w, h = pic.get_size()
    part = pic if index < 0 else pic.subsurface((index * w // count, 0, w // count, h)).copy()
    if mirror:
        part = pygame.transform.flip(part, True, False)
    out = pygame.Surface(size)
    out.fill(MAGENTA)
    k = min(size[1] * 0.9 / part.get_height(), size[0] / part.get_width())
    p = pygame.transform.smoothscale(part, (int(part.get_width() * k), int(part.get_height() * k)))
    out.blit(p, ((size[0] - p.get_width()) // 2, (size[1] - p.get_height()) // 2))
    pygame.image.save(out, dst)
    return dst


def join(paths, dst):
    """Pictures side by side (the climb's two frames)."""
    pics = [pygame.image.load(p) for p in paths]
    out = pygame.Surface((sum(p.get_width() for p in pics), max(p.get_height() for p in pics)))
    x = 0
    for p in pics:
        out.blit(p, (x, 0))
        x += p.get_width()
    pygame.image.save(out, dst)
    return dst


def paint(name, seed=SEED, folder=IN, local=LOCAL, run_cmd=subprocess.run):
    """Paints one pose into local/<name>.png. None when it worked, else why not."""
    pic, index, count, mirror, words, *rest = POSES[name]
    size = rest[0] if rest and rest[0] else (SIZE, SIZE)
    parts = rest[1] if len(rest) > 1 else 1
    src = source(pic, folder)
    if not src:
        return "no Gemini picture %s in %s" % (pic, folder)
    os.makedirs(local, exist_ok=True)
    ref = reference(src, index, count, mirror, os.path.join(local, name + ".ref.png"), size)
    made = []
    for k in range(parts):
        text = words.replace(CLIMB_B[0], CLIMB_B[1]).replace("right knee", "left knee") if k else words
        raw = os.path.join(local, "%s.raw%d.png" % (name, k))
        if os.path.exists(raw):
            os.remove(raw)                              # mflux never writes over a file
        why = gn.mflux(text, size[0], size[1], seed, raw, run_cmd, images=[ref])
        if why:
            return why
        gn.fix_background(raw, raw, MAGENTA)
        made.append(raw)
    out = os.path.join(local, name + ".png")
    if len(made) > 1:
        join(made, out)
    else:
        os.replace(made[0], out)
    for p in made + [ref]:
        if os.path.exists(p):
            os.remove(p)
    with open(os.path.join(local, name + ".local.txt"), "w") as f:
        f.write("seed: %d\nfrom: %s\n%s\n" % (seed, os.path.basename(src), words))
    return None


def seed_of(name, local=LOCAL):
    """The seed the last painting of `name` used (SEED - 1 when there is none)."""
    try:
        with open(os.path.join(local, name + ".local.txt")) as f:
            return int(f.readline().split(":")[1])
    except (OSError, ValueError, IndexError):
        return SEED - 1


def main(argv, folder=IN, local=LOCAL, run_cmd=subprocess.run):
    names = [a for a in argv if not a.startswith("--")] or list(POSES)
    unknown = [n for n in names if n not in POSES]
    if unknown:
        print("local-hero: no pose %s (there are: %s)" % (", ".join(unknown), ", ".join(POSES)))
        return 2
    if "--list" in argv:
        for n in POSES:
            print("%-22s %s" % (n, "made" if os.path.exists(os.path.join(local, n + ".png")) else "missing"))
        return 0
    redo = "--redo" in argv
    if not redo and gn.mflux_missing() and any(not os.path.exists(os.path.join(local, n + ".png")) for n in names):
        print(gn.mflux_missing())
        return 1
    failed = []
    for n in names:
        if os.path.exists(os.path.join(local, n + ".png")) and not redo:
            continue
        print("local-hero: painting %s ..." % n, flush=True)
        why = paint(n, seed_of(n, local) + 1 if redo else SEED, folder, local, run_cmd)
        if why:
            print("  ! %s: %s" % (n, why))
            failed.append(n)
    if run_cmd is subprocess.run and "--no-import" not in argv:
        godot = os.environ.get("GODOT", "godot")
        run_cmd([godot, "--headless", "--path", gn.SHADOWFALL, "--import"], capture_output=True, check=False)
        run_cmd([godot, "--headless", "--audio-driver", "Dummy", "--path", gn.SHADOWFALL, "--script",
                 "res://tools/import_hero_side.gd"], check=False)
        run_cmd(["sh", os.path.join(HERE, "import_characters.sh"), "--hero"], check=False)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
