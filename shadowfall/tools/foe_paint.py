"""The painted kits of art/src/foe_rig.py: the cave foes' body parts, cut out of pictures painted on this Mac.
Shapes are in the pictures' own pixels. The sheets it makes are never in git:
    python shadowfall/tools/foe_paint.py --pictures ~/local-art-test/cave_foes/raw --out DIR"""
import argparse
import os
import sys

os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")
import pygame  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "art", "src"))
import foe_rig as rig  # noqa: E402
import make_foes  # noqa: E402

Z, K, KH, XA, XH = "zombie_a_12", "k_whole_1", "k_head_2", "spider_a_2", "x_head_1"
ALL = None                       # the whole picture
# name: (picture, outline or ALL, pivot, picture pixels in a unit, the picture's own limb angle, light)
CUTS = {
    "mud": {
        "head": (Z, [(425, 160), (445, 122), (470, 92), (510, 74), (560, 74), (612, 105), (645, 150), (652, 180), (640, 250), (618, 330), (610, 400), (562, 458), (545, 400), (530, 330),
                     (528, 300), (520, 425), (492, 420), (495, 292), (470, 275), (440, 280), (415, 250), (425, 200)], (470, 250), 11.2, 0, 1.0),
        "torso": (Z, [(385, 130), (430, 160), (450, 215), (480, 270), (492, 330), (500, 400), (485, 445), (455, 478), (425, 505), (422, 560), (415, 610), (385, 655), (340, 640), (290, 600), (225, 560), (215, 500), (245, 440),
                      (240, 380), (205, 368), (148, 322), (220, 235), (300, 168), (330, 165)], (330, 590), 11.2, 0, 1.0),
        "upper": (Z, [(295, 265), (345, 250), (395, 268), (408, 320), (390, 357), (345, 377), (310, 412), (255, 442), (205, 462), (165, 435), (175, 392), (215, 362), (270, 322)], (340, 310), 11.2, -50.4, 1.0),
        "fore": (Z, [(150, 390), (200, 385), (240, 410), (246, 455), (238, 492), (200, 540), (197, 600), (197, 665), (180, 698), (120, 726), (64, 650), (90, 590), (112, 530), (125, 450)], (190, 425), 11.2, -13.0, 1.0),
        "farfore": (Z, [(470, 455), (530, 450), (562, 465), (620, 540), (690, 575), (728, 620), (718, 672), (680, 692), (636, 675), (595, 612), (540, 567), (488, 530)], (500, 480), 11.2, 50.5, 1.0),
        "thigh": (Z, [(210, 560), (240, 520), (300, 508), (345, 570), (352, 680), (328, 770), (290, 792), (250, 785), (242, 720), (210, 660)], (285, 575), 11.2, 0, 1.0),
        "shin": (Z, [(405, 722), (430, 690), (500, 688), (506, 760), (502, 805), (522, 850), (490, 892), (446, 892), (438, 850), (400, 780)], (460, 705), 11.2, 9.0, 1.0),
        "foot": (Z, [(432, 895), (448, 840), (510, 842), (560, 866), (610, 852), (657, 868), (663, 897), (625, 926), (580, 934), (456, 936), (438, 915)], (485, 875), 11.2, 0, 1.0),
        "heap": ("z_heap_21", ALL, (0.5, 0.96), 0, 0, 1.0),
    },
    "bone": {
        "head": (KH, ALL, (0.36, 0.80), 20.5, 0, 0.92),
        "torso": (K, [(303, 228), (345, 218), (400, 252), (425, 245), (448, 280), (451, 430), (443, 480), (470, 570), (489, 622), (440, 645), (400, 640), (340, 658), (268, 638), (285, 540), (250, 560), (248, 490), (300, 465),
                      (312, 430), (290, 350), (275, 300), (330, 290), (325, 245)], (370, 520), 11.6, 0, 1.05),
        "upper": (K, [(272, 262), (290, 235), (315, 235), (333, 260), (326, 287), (302, 292), (245, 388), (215, 396), (193, 375), (200, 358), (230, 343), (272, 292)], (300, 264), 10.6, -36.5, 1.05),
        "thigh": (K, [(272, 262), (290, 235), (315, 235), (333, 260), (326, 287), (302, 292), (245, 388), (215, 396), (193, 375), (200, 358), (230, 343), (272, 292)], (300, 264), 8.4, -36.5, 0.95),
        "fore": (K, [(193, 365), (230, 372), (242, 395), (200, 442), (157, 482), (152, 548), (135, 554), (112, 580), (68, 562), (73, 520), (118, 468), (170, 408)], (212, 380), 11.6, -37.6, 1.05),
        "farfore": (K, [(488, 375), (515, 378), (560, 405), (612, 458), (662, 498), (687, 530), (682, 562), (645, 562), (628, 545), (603, 502), (560, 472), (500, 437), (478, 410)], (497, 392), 11.6, 49.6, 1.05),
        "shin": (K, [(433, 650), (490, 648), (501, 680), (498, 762), (487, 772), (486, 850), (494, 865), (482, 892), (450, 892), (447, 785), (427, 772), (433, 700)], (466, 684), 11.6, 2.8, 1.05),
        "foot": (K, [(448, 878), (492, 882), (540, 893), (602, 938), (598, 954), (430, 937), (396, 931), (428, 905)], (472, 888), 11.6, 0, 1.05),
        "heap": ("k_heap_21", ALL, (0.5, 0.96), 0, 0, 1.0),
    },
    "spider": {
        "thorax": (XH, ALL, (0.03, 0.62), 16.5, 0, 1.0),
        "abdomen": ("x_abd_21", ALL, (0.95, 0.55), 0, 0, 1.0),
        "femur": (XA, [(430, 195), (455, 186), (500, 240), (533, 330), (508, 347), (478, 292), (450, 250)], (447, 205), 6.6, 29.0, 1.0),
        "tibia": (XA, [(432, 195), (455, 188), (490, 226), (528, 318), (565, 392), (586, 470), (560, 478), (520, 405), (490, 350), (465, 300), (448, 250)], (450, 205), 10.0, 24.8, 1.0),
    },
}
EYES = {"mud": [(9.7, -3.2), (14.6, -3.4)], "bone": [(6.2, -7.4)]}
WIDE = {"mud": {"heap": 58}, "bone": {"heap": 54}, "spider": {"abdomen": 34}}        # a whole picture's width in units
MUTE = {"mud": 0.30, "bone": 0.45, "spider": 0.25}               # how far its colours go to the earth kit's
EARTH = ((18, 10, 8), (42, 28, 18), (74, 52, 35), (107, 78, 51), (143, 115, 80), (183, 154, 108), (221, 208, 176))


def key(c):
    """A picture's pixel, or None where it is the magenta or the shadow on it."""
    r, g, b = c[:3]
    m = min(r, b) - g
    if m > 46 and b > 50:
        return None
    return (min(r, g + 14), g, min(b, g + 8)) if m > 14 else (r, g, b)


def graded(c, share, light):
    """Part of the way to the earth kit's ramp at the same brightness: one kit, no colour of its own."""
    v = min(0.999, (c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11) / 215.0) * (len(EARTH) - 1)
    lo, hi, t = EARTH[int(v)], EARTH[int(v) + 1], v % 1
    return tuple(max(0, min(255, int((a + (l + (h - l) * t - a) * share) * light))) for a, l, h in zip(c, lo, hi))


def cut(pic, pts, pivot, unit, angle, light, share, wide):
    if pts is ALL:
        seen = [(x, y) for y in range(0, pic.get_height(), 2) for x in range(0, pic.get_width(), 2) if 6 < x < pic.get_width() - 7 and 6 < y < pic.get_height() - 7 and key(pic.get_at((x, y)))]
        x0, x1 = min(p[0] for p in seen), max(p[0] for p in seen) + 2
        y0, y1 = min(p[1] for p in seen), max(p[1] for p in seen) + 2
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        pivot = (x0 + (x1 - x0) * pivot[0], y0 + (y1 - y0) * pivot[1])
        unit = unit or (x1 - x0) / wide
    x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
    w, h = max(p[0] for p in pts) - x0 + 1, max(p[1] for p in pts) - y0 + 1
    s, mask = pygame.Surface((w, h), pygame.SRCALPHA), pygame.Surface((w, h), pygame.SRCALPHA)
    pygame.draw.polygon(mask, (255, 255, 255), [(x - x0, y - y0) for x, y in pts])
    for y in range(h):
        for x in range(w):
            if mask.get_at((x, y))[3] and 0 <= x + x0 < pic.get_width() and 0 <= y + y0 < pic.get_height():
                c = key(pic.get_at((x + x0, y + y0)))
                if c:
                    s.set_at((x, y), (*graded(c, share, light), 255))
    f = rig.SS / unit
    s = pygame.transform.scale(s, (max(1, round(w * f)), max(1, round(h * f))))
    px, py = (pivot[0] - x0) * f, (pivot[1] - y0) * f
    if angle:                              # turn it to hang straight down, the pivot stays the pivot
        r = pygame.transform.rotate(s, -angle)
        cx, cy = rig.turn((px - s.get_width() / 2, py - s.get_height() / 2), angle)
        s, px, py = r, r.get_width() / 2 + cx, r.get_height() / 2 + cy
    return s, (px, py)


def painted(folder):
    pics = {}

    def pic(n):
        if n not in pics:
            pics[n] = pygame.image.load(os.path.join(folder, n + ".png"))
        return pics[n]

    def kit(which):
        out = {n: cut(pic(c[0]), *c[1:], MUTE[which], WIDE[which].get(n)) for n, c in CUTS[which].items()}
        out["eyes"] = EYES.get(which, [])
        return out
    return kit


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--pictures", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    make_foes.write(painted(os.path.expanduser(a.pictures)), os.path.expanduser(a.out), palette=False, only=a.only)


if __name__ == "__main__":
    main()
