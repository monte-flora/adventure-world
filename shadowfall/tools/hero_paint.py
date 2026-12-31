"""The painted kit of art/src/hero_rig.py: the Hero's body parts cut out of your big Gemini pictures
(hero_attack_side, hero_idle_down, hero_idle_up, hero_walk_side). Shapes are in the pictures' own pixels.
The sheets it makes are your art: never in git (`python shadowfall/tools/hero_paint.py --out DIR`)."""
import argparse
import os
import sys

os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")
import pygame  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "art", "src"))
import hero_rig as rig  # noqa: E402
import make_rig  # noqa: E402

UNIT = 14.46                       # picture pixels in one unit (he stands 84 units tall)
A, D, U, W = "hero_attack_side", "hero_idle_down", "hero_idle_up", "hero_walk_side"
# name: (picture, mirror it, outline, pivot, how much longer, turn it upright by)
CUTS = {
    "head": (A, 0, [(318, 480), (310, 440), (325, 400), (347, 372), (347, 338), (362, 296), (400, 262), (440, 246), (490, 250), (545, 290), (592, 340),
                    (614, 400), (614, 530), (578, 556), (540, 622), (500, 652), (430, 650), (378, 618), (340, 582), (308, 515)], (445, 610), 1, 0),
    "torso": (A, 0, [(372, 600), (440, 590), (545, 600), (562, 572), (612, 552), (652, 600), (674, 660), (664, 762), (606, 768), (590, 755), (578, 760),
                     (584, 850), (578, 902), (598, 958), (618, 985), (634, 1030), (634, 1090), (500, 1114), (420, 1114), (330, 1102), (274, 1080),
                     (278, 1020), (300, 960), (324, 915), (318, 830), (325, 790), (318, 705), (368, 692)], (450, 1048), 1, 0),
    "lantern": (A, 0, [(716, 858), (812, 858), (814, 890), (850, 962), (842, 985), (846, 1130), (765, 1168), (676, 1130), (690, 985), (676, 962), (722, 890)], (765, 864), 1, 0),
    "pauldron": (D, 1, [(468, 540), (478, 490), (520, 455), (565, 455), (598, 490), (614, 545), (610, 672), (560, 676), (526, 650), (524, 604), (484, 588)], (545, 540), 1, 0),
    "upper": (D, 1, [(522, 668), (614, 668), (614, 748), (522, 748)], (568, 690), 3.3, 0),
    "fore": (D, 1, [(530, 746), (622, 746), (618, 858), (605, 868), (611, 902), (590, 948), (538, 946), (510, 902), (520, 868), (534, 858)], (574, 752), 1.2, 0),
    "thigh": (W, 1, [(996, 965), (1108, 965), (1098, 1060), (1082, 1136), (984, 1136), (982, 1040)], (1043, 1009), 1.65, 0),
    "shin": (W, 1, [(966, 1138), (1098, 1138), (1096, 1215), (1078, 1270), (1070, 1332), (982, 1332), (984, 1218), (968, 1212)], (1034, 1152), 1, 0),
    "foot": (W, 1, [(984, 1292), (1068, 1292), (1070, 1390), (892, 1392), (882, 1345), (940, 1322), (980, 1308)], (1030, 1333), 1, 0),
    "frontboot": (D, 1, [(434, 1138), (566, 1138), (564, 1200), (550, 1215), (566, 1330), (560, 1374), (470, 1376), (456, 1330), (462, 1215), (438, 1200)], (500, 1152), 1.06, 0),
    "backfoot": (D, 1, [(462, 1275), (556, 1275), (568, 1330), (560, 1374), (470, 1376), (456, 1330)], (508, 1317), 1, 0),
    "fronthead": (D, 1, [(258, 420), (258, 330), (276, 240), (326, 182), (400, 158), (470, 176), (530, 228), (532, 262), (522, 300), (552, 390), (544, 432),
                         (508, 458), (452, 524), (400, 544), (340, 528), (284, 480)], (405, 520), 1, 0),
    "sheath": (D, 1, [(218, 718), (252, 718), (266, 790), (332, 798), (336, 822), (302, 842), (402, 1130), (406, 1192), (366, 1170), (266, 872), (230, 888),
                      (222, 860), (252, 832), (232, 770)], (285, 850), 1, 21),
    "scabbard": (D, 1, [(262, 860), (304, 846), (402, 1130), (406, 1192), (366, 1170)], (285, 850), 1, 21),
    "backhood": (U, 0, [(395, 86), (475, 88), (525, 116), (564, 150), (564, 184), (542, 204), (548, 260), (572, 290), (570, 372), (500, 388), (400, 388),
                        (288, 378), (262, 340), (266, 280), (288, 230), (298, 160), (340, 112)], (420, 360), 1, 0),
    "backcloak": (U, 0, [(288, 366), (568, 366), (580, 470), (650, 528), (684, 560), (704, 680), (724, 800), (760, 900), (784, 1060), (774, 1112), (700, 1148),
                         (672, 1144), (668, 1084), (600, 1054), (430, 1048), (320, 1042), (280, 1062), (234, 1062), (238, 1106), (203, 1094), (186, 1062),
                         (192, 950), (240, 690), (230, 520), (248, 420)], (430, 370), 1, 0),
    "lamparm": (U, 0, [(244, 548), (244, 640), (160, 672), (96, 664), (68, 620), (76, 584), (120, 582), (200, 552)], (235, 600), 1, 0),
}


def key(c, navy=False):
    """A picture's pixel, or None where it is the magenta (or the lantern's pink glow on it)."""
    r, g, b = c[:3]
    m = min(r, b) - g
    if m > 60 and b > 70:
        return None
    if navy and r > g + 25:                # the lantern's light on the cloak's edge: he turns, the light doesn't
        return (36, 44, 66)
    return (min(r, g + 14), g, min(b, g + 22)) if m > 26 and b > g + 26 and r > g + 26 else (r, g, b)


def cut(name, pic, mirror, pts, pivot, longer, upright, k):
    x0, y0 = min(p[0] for p in pts) - 2, min(p[1] for p in pts) - 2
    w, h = max(p[0] for p in pts) + 3 - x0, max(p[1] for p in pts) + 3 - y0
    s = pygame.Surface((w, h), pygame.SRCALPHA)
    mask = pygame.Surface((w, h), pygame.SRCALPHA)
    pygame.draw.polygon(mask, (255, 255, 255), [(x - x0, y - y0) for x, y in pts])
    for y in range(h):
        for x in range(w):
            if mask.get_at((x, y))[3] and 0 <= x + x0 < pic.get_width() and 0 <= y + y0 < pic.get_height():
                c = key(pic.get_at((x + x0, y + y0)), name == "backcloak")
                if c:
                    s.set_at((x, y), (*c, 255))
    px, py = pivot[0] - x0, pivot[1] - y0
    if mirror:
        s = pygame.transform.flip(s, True, False)
        px = w - px
        upright = -upright
    f = k / UNIT
    size = (max(1, round(w * f)), max(1, round(h * f * longer)))
    s = pygame.transform.scale(s, size)
    px, py = px * f, py * f * longer
    if upright:                            # turn it to hang straight down, the pivot stays the pivot
        r = pygame.transform.rotate(s, -upright)
        cx, cy = rig.turn((px - s.get_width() / 2, py - s.get_height() / 2), upright)
        s, px, py = r, r.get_width() / 2 + cx, r.get_height() / 2 + cy
    return s, (px, py)


def painted(folder):
    pics = {}
    for n in (A, D, U, W):
        for e in ("jpeg", "jpg", "png"):
            if os.path.exists(os.path.join(folder, n + "." + e)):
                pics[n] = pygame.image.load(os.path.join(folder, n + "." + e))
    made = {}

    def kit(k):
        if k not in made:
            made[k] = {n: cut(n, pics[c[0]], *c[1:], k) for n, c in CUTS.items()}
            made[k]["backtorso"] = made[k]["torso"]
        return made[k]
    return kit


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pictures", default=os.path.join(HERE, "..", "art", "gemini", "in"))
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    make_rig.write(painted(a.pictures), a.out, palette=False)


if __name__ == "__main__":
    main()
