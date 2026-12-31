"""Vargoth the Thornwarden as a jointed figure: where his parts are, and a plain drawn set of them.
    python art/src/make_vargoth.py        writes art/guardians/vargoth.png and .json (both in git)
    tools/vargoth_paint.py                the same parts cut from the picture painted on this Mac (never in git)
The json is the same for both. All points are in that one picture's pixels (he faces left there), so with no joint
turned the figure is the picture. caves/guardian_rig.gd poses it."""
import json
import math
import os
import random

os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")
import pygame  # noqa: E402

from sfart import P  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "guardians")
UNIT = 5.8                       # picture pixels in a game pixel
FINE = 2.2                       # sheet pixels in one of those
GROW = 1.1                       # he is shown this much bigger: then a sheet pixel is a pixel of the window
ORIGIN = (680, 950)              # under the middle of his trunk, on the ground
BODY = [(352, 345), (385, 318), (430, 300), (480, 282), (545, 285), (600, 312), (680, 302), (790, 268), (890, 280), (965, 330), (1003, 372), (1012, 450), (992, 475), (996, 515),
        (972, 560), (950, 610), (900, 625), (850, 605), (790, 618), (745, 645), (680, 668), (560, 662), (500, 660), (455, 668), (400, 645), (372, 600), (350, 560), (345, 450)]
HOLE = [(560, 548), (570, 490), (574, 440), (580, 408), (598, 383), (622, 360), (650, 352), (700, 352), (750, 357), (800, 356), (850, 375), (872, 400), (876, 430), (866, 455), (850, 480),
        (835, 498), (818, 530), (790, 548), (745, 568), (700, 588), (640, 597), (600, 588), (578, 570)]          # his bare ribs, once the bramble has drawn back
SHOULDER = [(452, 560), (462, 500), (480, 455), (520, 440), (556, 470), (566, 540), (562, 610), (552, 690), (522, 705), (496, 738), (486, 764), (470, 778), (450, 780), (433, 768), (427, 748), (436, 725), (458, 700), (452, 650)]
# name: outline, pivot, the next joint (or None), what it hangs on, where on it (None: at the pivot), copied from, shade
PARTS = {
    "far_hind_upper": ([(745, 610), (752, 480), (790, 440), (840, 460), (850, 640), (882, 688), (882, 722), (862, 742), (838, 742), (818, 728), (803, 692), (768, 645)], (800, 500), (852, 712), "trunk", None, None, 1.0),
    "far_hind_lower": ([(808, 742), (815, 700), (848, 682), (884, 698), (876, 752), (852, 800), (852, 888), (806, 890), (772, 872), (793, 822), (812, 770)], (852, 712), (802, 862), "far_hind_upper", None, None, 1.0),
    "far_hind_hoof": ([(700, 902), (738, 868), (778, 846), (818, 850), (822, 900), (782, 914), (738, 912)], (802, 862), None, "far_hind_lower", None, None, 1.0),
    "far_fore_upper": (SHOULDER, (508, 480), (458, 748), "trunk", (545, 482), None, 0.55),
    "far_fore_lower": ([(490, 722), (498, 694), (538, 688), (548, 730), (543, 790), (562, 830), (572, 872), (556, 902), (500, 898), (503, 860), (510, 800), (498, 762)], (516, 725), (522, 878), "far_fore_upper", None, None, 1.0),
    "far_fore_hoof": ([(464, 927), (483, 890), (515, 868), (555, 890), (560, 912), (542, 932), (480, 932)], (522, 878), None, "far_fore_lower", None, None, 1.0),
    "neck": ([(300, 340), (322, 312), (350, 305), (390, 312), (440, 305), (500, 330), (510, 540), (450, 610), (400, 600), (360, 575), (318, 545), (303, 470)], (450, 440), (320, 352), "trunk", None, None, 1.0),
    "trunk": (BODY, (690, 470), None, "", None, None, 1.0),
    "trunk_open": (HOLE, (690, 470), None, "", None, "open", 1.0),
    "near_hind_upper": ([(838, 560), (842, 480), (868, 425), (925, 392), (966, 430), (972, 520), (958, 600), (966, 640), (988, 672), (1001, 695), (999, 722), (984, 738), (962, 738), (944, 722), (924, 702), (878, 662), (848, 612)], (905, 480), (970, 708), "trunk", None, None, 1.0),
    "near_hind_lower": ([(934, 692), (960, 668), (1002, 690), (1002, 750), (1002, 800), (1026, 860), (1028, 905), (1000, 912), (948, 908), (952, 870), (968, 830), (960, 762), (938, 727)], (970, 708), (985, 885), "near_hind_upper", None, None, 1.0),
    "near_hind_hoof": ([(918, 953), (922, 910), (948, 883), (992, 876), (1022, 898), (1022, 942), (992, 955)], (985, 885), None, "near_hind_lower", None, None, 1.0),
    "near_fore_upper": (SHOULDER, (508, 480), (458, 748), "trunk", None, None, 1.0),
    "near_fore_lower": ([(420, 745), (438, 722), (465, 708), (492, 726), (490, 762), (476, 800), (492, 850), (484, 893), (456, 940), (418, 938), (388, 908), (386, 880), (402, 850), (424, 800), (424, 770)], (458, 748), (425, 885), "near_fore_upper", None, None, 1.0),
    "near_fore_hoof": ([(316, 948), (342, 903), (384, 886), (430, 878), (464, 918), (458, 937), (432, 960), (340, 961)], (425, 885), None, "near_fore_lower", None, None, 1.0),
    "shroud": ([(236, 475), (262, 462), (302, 448), (314, 400), (324, 358), (348, 372), (372, 470), (380, 560), (362, 588), (342, 570), (328, 645), (308, 612), (296, 618), (276, 655), (238, 615), (214, 648), (208, 600), (238, 540)], (318, 400), None, "neck", None, None, 1.0),
    "antlers": ([(92, 240), (92, 358), (165, 358), (212, 337), (236, 334), (262, 322), (292, 316), (306, 332), (326, 306), (345, 296), (400, 288), (462, 270), (470, 240), (545, 102), (532, 32), (300, 32), (180, 85), (118, 150)], (292, 312), None, "skull", None, None, 1.0),
    "skull": ([(166, 455), (174, 499), (210, 509), (238, 503), (266, 472), (308, 448), (316, 398), (334, 352), (350, 330), (378, 283), (345, 283), (318, 300), (300, 318), (270, 308), (244, 318), (222, 340), (202, 360), (202, 385), (186, 420)], (320, 352), (180, 490), "neck", None, None, 1.0),
}
EYE = (271, 372)
HOLLOW = (650, 480)              # where the Stone lies between his ribs


def layout():
    """Where each part goes on the sheet: {name: Rect}, and its size."""
    x = y = tall = 0
    wide, rects = 720, {}
    for n, (pts, *_rest) in PARTS.items():
        x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
        w = math.ceil((max(p[0] for p in pts) - x0) * FINE / UNIT) + 2
        h = math.ceil((max(p[1] for p in pts) - y0) * FINE / UNIT) + 2
        if x + w > wide:
            x, y, tall = 0, y + tall + 2, 0
        rects[n] = pygame.Rect(x, y, w, h)
        x, tall = x + w + 2, max(tall, h)
    return rects, (wide, y + tall)


def meta():
    rects, _size = layout()
    parts = {}
    for n, (pts, a, b, on, at, _src, _shade) in PARTS.items():
        parts[n] = {"rect": list(rects[n]), "corner": [min(p[0] for p in pts), min(p[1] for p in pts)], "a": a, "b": b or a, "on": on, "at": at or a}
    return {"image": "vargoth.png", "unit": UNIT, "fine": FINE, "grow": GROW, "origin": ORIGIN, "eye": EYE, "hollow": HOLLOW, "order": list(PARTS), "parts": parts}


def write(cut, folder, both=True):
    """cut(name, outline, source, shade, (w, h)) gives a part's picture."""
    rects, size = layout()
    sheet = pygame.Surface(size, pygame.SRCALPHA)
    for n, (pts, _a, _b, _on, _at, src, shade) in PARTS.items():
        sheet.blit(cut(n, pts, src, shade, rects[n].size), rects[n])
    os.makedirs(folder, exist_ok=True)
    pygame.image.save(sheet, os.path.join(folder, "vargoth.png"))
    if both:
        with open(os.path.join(folder, "vargoth.json"), "w") as f:
            json.dump(meta(), f, indent=1)
            f.write("\n")


def drawn(n, pts, src, shade, size):
    """A plain part: a dark outline filled with crossing stems; bone where he is bone."""
    k = FINE / UNIT
    x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)

    def at(p):
        return ((p[0] - x0) * k + 1, (p[1] - y0) * k + 1)
    s = pygame.Surface(size, pygame.SRCALPHA)
    rnd = random.Random(n)
    far = shade < 1.0 or n.startswith("far")
    bark, stem, pale, bone, bone2 = P["earth0"], P["earth1"], P["earth2"], P["ink6"], P["ink5"]
    if n == "antlers":
        for path in ([(292, 312), (340, 285), (420, 250), (480, 175), (525, 50)], [(330, 275), (355, 200), (365, 130), (358, 70)], [(362, 185), (440, 150), (465, 85)], [(365, 125), (425, 45)],
                     [(280, 305), (275, 215), (235, 180), (198, 100)], [(280, 205), (315, 130), (305, 45)], [(270, 300), (200, 285), (168, 252)], [(250, 300), (215, 240), (132, 165)],
                     [(245, 310), (160, 300), (105, 252)], [(245, 318), (170, 340), (105, 346)], [(315, 285), (270, 262), (228, 228)]):
            for i in range(len(path) - 1):
                pygame.draw.line(s, bone, at(path[i]), at(path[i + 1]), 5 if i == 0 else 3)
        return s
    if n == "shroud":
        for i in range(16):
            x = 225 + i * 9
            top = 470 - max(0, i - 5) * 11
            pygame.draw.line(s, P["moss1"], at((max(240, x), top)), at((x, min(640, top + 110 + rnd.random() * 90))), 2)
        return s
    pygame.draw.polygon(s, bone if n == "skull" else bark, [at(p) for p in pts])
    mask = pygame.mask.from_surface(s)
    top = pygame.Surface(size, pygame.SRCALPHA)
    w, h = size
    if n == "skull":
        pygame.draw.ellipse(top, bark, (*at((254, 354)), 36 * k, 36 * k))
        pygame.draw.ellipse(top, bark, (*at((186, 446)), 18 * k, 26 * k))
        pygame.draw.line(top, bone2, at((205, 490)), at((300, 420)), 2)
        pygame.draw.line(top, bone2, at((330, 340)), at((362, 295)), 3)
    elif n.endswith("hoof"):
        pygame.draw.line(top, stem, (0, h * 0.3), (w, h * 0.3), 3)
    elif n == "trunk_open":
        top.fill(P["ink0"])
        for i in range(8):
            pygame.draw.arc(top, bone, (*at((540 + i * 36, 345)), 56 * k, 250 * k), -1.5, 1.5, 4)
    else:
        for i in range(int(w * h / 90)):
            a = (rnd.random() * w, rnd.random() * h)
            t = rnd.random() * 2.4 - 1.2 + (1.2 if h > w * 1.4 else 0)
            pygame.draw.line(top, stem if far or i % 3 else pale, a, (a[0] + 22 * math.cos(t), a[1] + 22 * math.sin(t)), 2 if i % 4 == 0 else 1)
        if n == "trunk":
            for i in range(6):
                pygame.draw.arc(top, bone2, (*at((560 + i * 40, 360)), 44 * k, 220 * k), -1.4, 1.4, 3)
        elif not far:
            pygame.draw.line(top, bone2, (w * 0.45, h * 0.35), (w * 0.4, h * 0.8), 5)
    s.blit(mask.to_surface(setcolor=(255, 255, 255, 255), unsetcolor=(0, 0, 0, 0)), (0, 0), special_flags=pygame.BLEND_RGBA_MIN)
    clear = mask.to_surface(setcolor=(255, 255, 255, 255), unsetcolor=(0, 0, 0, 0))
    top.blit(clear, (0, 0), special_flags=pygame.BLEND_RGBA_MIN)
    s.blit(top, (0, 0))
    pygame.draw.lines(s, P["ink0"], True, [at(p) for p in pts], 2)
    return s


if __name__ == "__main__":
    pygame.init()
    write(drawn, OUT)
    print("art/guardians/vargoth.png")
