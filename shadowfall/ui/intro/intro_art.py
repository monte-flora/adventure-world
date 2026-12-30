"""The opening movie's pictures (ui/intro.gd): the still layers each scene pans, zooms and lights.

  python shadowfall/ui/intro/intro_art.py placeholders        the plain stand-ins in ui/intro/ (committed)
  python shadowfall/ui/intro/intro_art.py paint [name ...] [--seed N]
        paints the real layers on this Mac (mflux, FLUX.2 klein, about a minute each, words only) into
        ui/intro/painted/, which git ignores: the game shows a painted layer when it is there, else the
        stand-in. Run it through ~/local-art-test/tools/heavy.sh (one heavy job at a time).

A layer is one PNG: a back (1344x768, the view is 960x540, so there is room to pan and zoom) or a cut-out
with a see-through background (the gate). The spots the movie puts things on (the gate's foot, the lamp,
the ground line) are in intro.gd; a new painting that moves them needs those numbers checked in game.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
BACK = (1344, 768)

STYLE = ("Style: a wide background painting for a storybook fantasy adventure game for children, hand-painted "
         "pixel art matching a painted pixel realm: clean dark outlines, crisp pixels (no blur, no photo texture), "
         "chunky readable shapes, soft even light, rich but gentle colours, calm and friendly, not scary. "
         "No people, no characters, no animals, no text, no letters, no numbers, no logos, no signatures, "
         "no watermark, no border, no frame.")

# name -> (size the model paints, size kept, key colour or None, seed, words)
LAYERS = {
    "lands_back": (BACK, BACK, None, 11,
                   "A wide sunny view from a grassy hilltop over many different lands stretching to the horizon: "
                   "green meadows with a tiny village, a deep forest, a misty marsh, golden desert dunes, a blue "
                   "lake, snowy mountains and red rocky hills far away. A big warm golden sun high in a clear blue "
                   "sky with soft clouds. A wide flat grassy hilltop fills the bottom third of the picture, empty."),
    "reach_back": (BACK, BACK, None, 12,
                   "A calm twilight land deep underground that has never seen the sun: a huge cavern with a dark "
                   "violet ceiling, a quiet lake, purple and blue rocks, softly glowing blue mushrooms and pale "
                   "violet crystals lighting the ground, a small far-off castle with tiny lit windows. Deep blues "
                   "and purples with a soft teal glow, clear and readable, not too dark. A wide flat stone ledge "
                   "fills the bottom third of the picture, empty."),
    "wold_back": (BACK, BACK, None, 13,
                  "A quiet misty forest at dusk: big old trees, mossy rocks, a small cave mouth in a hillside on "
                  "the right, soft blue-green mist between the trunks, the first stars in a violet evening sky, a "
                  "few fireflies. Gentle and mysterious. A wide flat dirt path fills the bottom third of the "
                  "picture, empty."),
    "emberhold_back": (BACK, BACK, None, 14,
                       "A cosy little village square at night: timber cottages with warm glowing orange windows "
                       "and smoking chimneys, strings of small lanterns between the roofs, one tall iron lamp post "
                       "with a big glowing lantern standing in the middle of the square, a deep blue starry sky, "
                       "dark hills behind. Warm, safe and welcoming. A wide flat cobblestone square fills the "
                       "bottom third of the picture, empty."),
    "gate": ((1024, 1024), (512, 512), (255, 0, 255), 15,
             "One huge ancient stone gate standing alone, seen straight from the front: two thick carved stone "
             "pillars and a round stone arch over them, closed by two heavy dark stone doors with a seam down the "
             "middle. Weathered grey stone with a little moss. The whole gate is in the picture, centred, with "
             "space around it, on a completely flat pure magenta (#FF00FF) background, no ground, no shadow."),
}


def paint(names, seed=None):
    os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
    import pygame
    import gemini_next
    out_dir = os.path.join(HERE, "painted")
    os.makedirs(out_dir, exist_ok=True)
    for name in names or LAYERS:
        made, kept, key, base_seed, words = LAYERS[name]
        raw = os.path.join(out_dir, name + "_raw.png")
        if os.path.exists(raw):
            os.remove(raw)                      # mflux never writes over a file
        err = gemini_next.mflux(words + " " + STYLE, made[0], made[1], base_seed if seed is None else seed, raw)
        if err:
            print("%s: FAILED: %s" % (name, err))
            continue
        pic = pygame.image.load(raw)
        if key:
            w, h = pic.get_size()
            px = bytearray(pygame.image.tobytes(pic, "RGB"))
            mask = gemini_next.background_mask(px, w, h, key=key)
            rgba = bytearray(pygame.image.tobytes(pic, "RGBA"))
            for i in range(w * h):
                r, g, b = rgba[4 * i], rgba[4 * i + 1], rgba[4 * i + 2]
                if mask[i] or (r > g + 50 and b > g + 30):     # the background, and the pink shadow it paints
                    rgba[4 * i + 3] = 0
            pic = pygame.image.frombytes(bytes(rgba), (w, h), "RGBA")
        if pic.get_size() != kept:
            pic = pygame.transform.smoothscale(pic, kept)
        pygame.image.save(pic, os.path.join(out_dir, name + ".png"))
        os.remove(raw)
        print("%s: ok" % name, flush=True)


def placeholders():
    """Plain flat-colour stand-ins with the same sizes and the same spots as the paintings."""
    os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
    import pygame
    w, h = BACK

    def back(sky_top, sky_low, far, ground, extra=None):
        s = pygame.Surface(BACK)
        for y in range(h):
            t = min(1.0, y / (h * 0.62))
            pygame.draw.line(s, [int(a + (b - a) * t) for a, b in zip(sky_top, sky_low)], (0, y), (w, y))
        for i, x in enumerate(range(-100, w, 190)):                      # far hills
            pygame.draw.ellipse(s, far, (x, 380 - 30 * (i % 3), 420, 320))
        pygame.draw.rect(s, ground, (0, 520, w, h - 520))
        pygame.draw.ellipse(s, ground, (-200, 470, w + 400, 200))
        if extra:
            extra(s)
        return s

    def sun(s):
        pygame.draw.circle(s, (255, 236, 150), (1010, 150), 64)

    def glows(s):
        for x, y in ((180, 560), (420, 610), (900, 590), (1180, 560), (660, 480)):
            pygame.draw.circle(s, (90, 200, 220), (x, y), 12)

    def trees(s):
        for x in (60, 250, 480, 860, 1100, 1290):
            pygame.draw.rect(s, (24, 34, 44), (x - 18, 150, 36, 420))
            pygame.draw.circle(s, (30, 56, 60), (x, 170), 110)

    def village(s):
        for x in (140, 380, 900, 1140):
            pygame.draw.rect(s, (52, 44, 60), (x - 90, 330, 180, 200))
            pygame.draw.polygon(s, (74, 50, 54), ((x - 110, 330), (x, 240), (x + 110, 330)))
            pygame.draw.rect(s, (250, 170, 70), (x - 30, 400, 60, 50))
        pygame.draw.rect(s, (30, 28, 40), (666, 300, 12, 240))            # the lamp post
        pygame.draw.circle(s, (255, 214, 120), (672, 290), 26)

    pics = {
        "lands_back": back((92, 164, 232), (198, 226, 240), (96, 150, 120), (98, 160, 84), sun),
        "reach_back": back((30, 22, 60), (62, 48, 110), (48, 40, 92), (56, 52, 96), glows),
        "wold_back": back((58, 50, 110), (110, 120, 150), (40, 70, 80), (74, 86, 70), trees),
        "emberhold_back": back((20, 26, 64), (50, 56, 104), (28, 30, 60), (70, 66, 84), village),
    }
    gate = pygame.Surface((512, 512), pygame.SRCALPHA)
    pygame.draw.rect(gate, (120, 122, 132), (86, 85, 340, 360))          # foot at y 445, arch round (256, 215)
    pygame.draw.rect(gate, (58, 58, 72), (166, 215, 180, 230))
    pygame.draw.circle(gate, (58, 58, 72), (256, 215), 90)
    pygame.draw.line(gate, (30, 30, 40), (256, 125), (256, 445), 4)
    pics["gate"] = gate
    for name, pic in pics.items():
        pygame.image.save(pic, os.path.join(HERE, name + ".png"))
        print(name)


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["placeholders"]:
        placeholders()
    elif args[:1] == ["paint"]:
        seed = int(args[args.index("--seed") + 1]) if "--seed" in args else None
        paint([a for a in args[1:] if a in LAYERS], seed)
    else:
        print(__doc__)
