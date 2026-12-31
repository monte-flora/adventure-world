"""The foes of the natural caves (format 3) as jointed figures, posed by numbers, so the legs really alternate and
no frame has a leg too many. One set of poses (make_foes.py), two kits of body parts for each foe:
  drawn    plain shapes in the Shadowfall palette (the sheets in git)
  painted  the same parts cut from pictures painted on this Mac (tools/foe_paint.py; those sheets are never in git)

Units are game pixels: (0, 0) is the ground under the foe, x forward (right), y down. A limb's angle is 0 hanging
down, 90 straight forward, 180 straight up; a lean is + forward. Drawn SS times too big, then averaged down to
hard pixels with one dark pixel round it and a pale edge where the light comes from (upper left)."""
import math

import pygame

from sfart import P

SS = 6
LINE = (11, 9, 8)
EDGE = (196, 176, 134)            # the pale rim that reads against dark rock


def turn(p, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return (p[0] * c - p[1] * s, p[0] * s + p[1] * c)


def limb(p, ang, length):
    a = math.radians(ang)
    return (p[0] + math.sin(a) * length, p[1] + math.cos(a) * length)


def reach(a, b, l1, l2, bend):
    """Two bones from a to b (or as near as they get): the angles of both. bend 1: the joint sticks out forward."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    d = max(abs(l1 - l2) + 0.01, min(l1 + l2 - 0.01, math.hypot(dx, dy)))
    to = math.degrees(math.atan2(dx, dy))
    k1 = math.degrees(math.acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))
    k2 = math.degrees(math.acos((l2 * l2 + d * d - l1 * l1) / (2 * l2 * d)))
    return to + bend * k1, to - bend * k2


def mix(a, b, t):
    """Between two poses: numbers, tuples and dicts of them; anything else switches half way."""
    if isinstance(a, dict) and isinstance(b, dict):
        return {k: mix(a.get(k, b.get(k)), b.get(k, a.get(k)), t) for k in {**a, **b}}
    if isinstance(a, tuple) and isinstance(b, tuple) and len(a) == len(b):
        return tuple(mix(x, y, t) for x, y in zip(a, b))
    if isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool):
        return a + (b - a) * t
    return a if t < 0.5 else b


class Canvas:
    def __init__(self, cell, origin):
        self.cell = cell
        self.o = (origin[0] * SS, origin[1] * SS)
        self.s = pygame.Surface((cell[0] * SS, cell[1] * SS), pygame.SRCALPHA)

    def at(self, p):
        return (self.o[0] + p[0] * SS, self.o[1] + p[1] * SS)

    def part(self, part, p, deg=0.0, dark=1.0, size=1.0, flip=False):
        """A kit part with its pivot on p, turned by a limb's angle (+ swings a hanging limb forward)."""
        img, (px, py) = part
        if size != 1.0:
            img = pygame.transform.scale(img, (max(1, int(img.get_width() * size)), max(1, int(img.get_height() * size))))
            px, py = px * size, py * size
        if flip:
            img, px = pygame.transform.flip(img, True, False), img.get_width() - px
        if dark != 1.0:
            img = img.copy()
            v = int(255 * dark)
            img.fill((v, v, v, 255), special_flags=pygame.BLEND_RGBA_MULT)
        r = pygame.transform.rotate(img, deg)
        cx, cy = turn((img.get_width() / 2 - px, img.get_height() / 2 - py), -deg)
        x, y = self.at(p)
        self.s.blit(r, (x + cx - r.get_width() / 2, y + cy - r.get_height() / 2))

    def poly(self, col, pts):
        pygame.draw.polygon(self.s, col, [self.at(p) for p in pts])

    def stroke(self, col, pts, w):
        q = [self.at(p) for p in pts]
        for i in range(len(q) - 1):
            pygame.draw.line(self.s, col, q[i], q[i + 1], max(1, int(w * SS)))
        for c in q:
            pygame.draw.circle(self.s, col, c, w * SS / 2)

    def dot(self, col, p, r):
        pygame.draw.circle(self.s, col, self.at(p), r * SS)

    def upside_down(self, y):
        """Everything so far mirrored about the level line y: what stood on a floor hangs from a roof."""
        f = pygame.transform.flip(self.s, False, True)
        self.s = pygame.Surface(self.s.get_size(), pygame.SRCALPHA)
        self.s.blit(f, (0, 2 * self.at((0, y))[1] - f.get_height()))

    def whole(self, deg, about, by=(0, 0)):
        """Everything so far turned about a point (+ tips it forward), then moved."""
        r = pygame.transform.rotate(self.s, -deg)
        x, y = self.at(about)
        cx, cy = turn((self.s.get_width() / 2 - x, self.s.get_height() / 2 - y), deg)
        self.s = pygame.Surface(self.s.get_size(), pygame.SRCALPHA)
        self.s.blit(r, (x + by[0] * SS + cx - r.get_width() / 2, y + by[1] * SS + cy - r.get_height() / 2))

    def sink(self, d):
        """Down into the earth by d: nothing shows under the ground."""
        old, self.s = self.s, pygame.Surface(self.s.get_size(), pygame.SRCALPHA)
        self.s.blit(old, (0, d * SS), (0, 0, old.get_width(), int(self.o[1] + (0.6 - d) * SS)))

    def small(self, palette=False, edge=1.0):
        """The finished cell. edge: how strong the pale rim is."""
        w, h = self.cell
        im = pygame.transform.smoothscale(self.s.premul_alpha(), self.cell)
        px = {}
        for y in range(h):
            for x in range(w):
                r, g, b, a = im.get_at((x, y))
                if a >= 128:
                    px[(x, y)] = tuple(min(255, v * 255 // a) for v in (r, g, b))
        out = pygame.Surface(self.cell, pygame.SRCALPHA)
        for (x, y), c in px.items():
            k = 0.42 * ((x, y - 1) not in px) + 0.24 * ((x - 1, y) not in px)     # lit from the upper left
            c = tuple(int(v + (e - v) * min(k * edge, 0.8)) for v, e in zip(c, EDGE))
            out.set_at((x, y), nearest(c) if palette else (*c, 255))
            for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + i, y + j)
                if q not in px and 0 <= q[0] < w and 0 <= q[1] < h:
                    out.set_at(q, P["ink0"] if palette else LINE)
        return out


_near = {}


def nearest(c):
    if c not in _near:
        _near[c] = min(P.values(), key=lambda q: 3 * (q[0] - c[0]) ** 2 + 4 * (q[1] - c[1]) ** 2 + 2 * (q[2] - c[2]) ** 2)
    return _near[c]


# ---------------------------------------------------------------- a thing on two legs (the mud dead, the bone archer)

BODY = {"mud": {"thigh": 16.0, "shin": 15.0, "foot": 5.0, "upper": 16.5, "fore": 19.0, "neck": (12.3, -29.5),
                "near": (0.9, -24.6), "far": (9.0, -23.0), "legs": (-1.5, 3.0)},
        "bone": {"thigh": 17.0, "shin": 17.0, "foot": 4.0, "upper": 14.0, "fore": 14.5, "neck": (4.0, -27.0),
                 "near": (-1.0, -22.5), "far": (4.5, -22.0), "legs": (-1.0, 2.0)}}
REST = {"hip": (0.0, -34.0), "lean": 0.0, "head": 0.0, "near": (-7.0, 0.0, 0.0), "far": (9.0, 0.0, 0.0),
        "arm": (-8.0, 14.0), "off": (12.0, 34.0), "knees": (1, 1), "sink": 0.0, "heap": 0.0, "bow": None, "eyes": 0.0,
        "clods": (), "body": True, "headoff": (0.0, 0.0)}


def walker(cv, kit, which, **pose):
    """near, far: the feet (x, y, pitch: + lifts the heel). arm, off: the near and the far arm (upper, fore) or
    {"hand": (x, y), "bend": 1}. bow: how far it is drawn, 0..1 (the far hand holds it). heap: how much of it is a heap."""
    b, p = BODY[which], {**REST, **pose}
    hip, lean = p["hip"], p["lean"]

    def body(q):
        t = turn(q, lean)
        return (hip[0] + t[0], hip[1] + t[1])

    def leg(name, knee, i):
        x, y, pitch = p[name]
        dark = 0.62 if i else 1.0
        ball = 5.0 if pitch > 0 else -4.0
        a = turn((-ball, -b["foot"]), pitch)
        ankle = (x + ball + a[0], y + a[1])
        root = (hip[0] + b["legs"][i], hip[1])
        a1, a2 = reach(root, ankle, b["thigh"], b["shin"], knee)
        k = limb(root, a1, b["thigh"])
        cv.part(kit["foot"], limb(k, a2, b["shin"]), -pitch, dark)
        cv.part(kit["shin"], k, a2, dark)
        cv.part(kit["thigh"], root, a1, dark)

    def arm(name, spec, dark):
        root = body(b[name])
        if isinstance(spec, dict):
            a1, a2 = reach(root, spec["hand"], b["upper"], b["fore"], spec.get("bend", -1))
        else:
            a1, a2 = spec
        elbow = limb(root, a1, b["upper"])
        hand = limb(elbow, a2, b["fore"])
        return root, a1, elbow, a2, hand, dark

    def draw_arm(a, fore):
        cv.part(kit["upper"], a[0], a[1], a[5])
        cv.part(kit[fore], a[2], a[3], a[5])

    if p["body"]:
        far, near = arm("far", p["off"], 0.62), arm("near", p["arm"], 1.0)
        draw_arm(far, "farfore" if "farfore" in kit else "fore")
        leg("far", p["knees"][1], 1)
        leg("near", p["knees"][0], 0)
        cv.part(kit["torso"], hip, -lean)
        neck = body(b["neck"])
        neck = (neck[0] + p["headoff"][0], neck[1] + p["headoff"][1])
        tilt = lean * 0.4 + p["head"]
        cv.part(kit["head"], neck, -tilt)
        if p["eyes"] > 0:
            for ex, ey in kit["eyes"]:
                t = turn((ex, ey), tilt)
                cv.dot((150, 70, 24), (neck[0] + t[0], neck[1] + t[1]), 1.1 + 1.2 * p["eyes"])
                cv.dot((255, 214, 130), (neck[0] + t[0], neck[1] + t[1]), 0.5 + 0.7 * p["eyes"])
        if p["bow"] is not None:
            bow(cv, far[4], near[4], p["bow"])
        draw_arm(near, "fore")
    if p["heap"] > 0:
        img, (px, py) = kit["heap"]
        if p["body"]:                                 # its skull is still on its neck: only the rubble under it
            y = img.get_height() // 2
            img, py = img.subsurface((0, y, img.get_width(), img.get_height() - y)), py - y
        cv.part((img, (px, py)), (0.0, 2.0), 0.0, size=p["heap"])
    for x, y, r in p["clods"]:
        cv.poly((74, 60, 48), [(x - r, y), (x - r * 0.3, y - r), (x + r, y - r * 0.4), (x + r * 0.6, y + r * 0.8), (x - r * 0.5, y + r * 0.9)])
    cv.sink(p["sink"])


def bow(cv, grip, hand, drawn):
    """An old root bent into a bow, held upright; drawn 0..1 pulls the string to the near hand. Below 0: it is loose."""
    x, y = grip
    b = 3.0 + 4.0 * max(0.0, drawn)
    limb_ = [(x - b - 1.5, y - 19), (x - b * 0.4, y - 13), (x + 1.5, y - 6), (x + 1.8, y), (x + 1.5, y + 6), (x - b * 0.4, y + 13), (x - b - 1.5, y + 19)]
    cv.stroke(LINE, limb_, 3.4)
    cv.stroke((122, 86, 52), limb_, 2.0)
    nock = hand if drawn > 0.05 else (x - b - 1.0, y)
    cv.stroke((206, 194, 164), [limb_[0], nock, limb_[-1]], 1.15)
    if drawn >= 0:
        cv.stroke(LINE, [nock, (x + 9, y)], 2.4)
        cv.stroke((190, 170, 130), [nock, (x + 9, y)], 1.1)
        cv.poly((210, 204, 190), [(x + 8, y - 2.4), (x + 14, y), (x + 8, y + 2.4)])


# ---------------------------------------------------------------- a thing on eight legs

FEMUR, TIBIA = 20.0, 28.0
MIDDLE = -15.0                          # half the height of its hit box (v3_foe.gd): the roof is as far above it as the floor below
SADDLE = (0.0, -22.0)                   # where its two halves meet
HOLD = (15.0, 11.0, 6.0, 1.0)           # the four legs of a side leave the front half here (from the saddle)
STAND = ((44.0, 0.0), (25.0, 0.0), (-19.0, 0.0), (-42.0, 0.0))
NARROW = ((34.5, 0.0), (15.0, 0.0), (-9.0, 0.0), (-31.0, 0.0))        # the far side stands between them: eight feet to count


def spider(cv, kit, near=STAND, far=None, saddle=SADDLE, pitch=0.0, belly=0.0, bends=(1, 1, -1, -1), farbends=None,
           roof=False, spin=0.0, by=(0, 0), about=(0, -12), sink=0.0, size=1.0):
    """near, far: where the four feet of each side are, front to back. pitch: + lifts its front. belly: the back half's
    own turn. roof: hung upside down under the line its box's top is on. spin: the whole of it turned."""
    far = far or NARROW

    def hung(q):
        t = turn(q, -pitch)
        return (saddle[0] + t[0], saddle[1] + t[1])

    def leg(i, foot, bend, dark, up):
        root = hung((HOLD[i], 2.0 - up))
        a1, a2 = reach(root, foot, FEMUR * size, TIBIA * size, bend)
        k = limb(root, a1, FEMUR * size)
        cv.part(kit["tibia"], k, a2, dark, size)
        cv.part(kit["femur"], root, a1, dark, size)
    fb = farbends or bends
    for i in (3, 0, 2, 1):
        leg(i, far[i], fb[i], 0.45, 2.0)
    cv.part(kit["abdomen"], hung((0, 0)), pitch + belly)
    for i in (3, 0, 2, 1):
        leg(i, near[i], bends[i], 0.8, 0.0)
    cv.part(kit["thorax"], hung((0, 0)), pitch)                  # over its legs: they grow from under it
    for x, y, r in ((16.6, -5.6, 1.3), (19.4, -4.2, 1.0), (14.4, -7.6, 0.9), (17.2, -8.2, 0.8)):      # its eyes catch the light
        cv.dot(LINE, hung((x, y)), r + 0.7)
        cv.dot((232, 214, 170), hung((x, y)), r)
    if spin or by != (0, 0):
        cv.whole(spin, about, by)
    if roof:
        cv.upside_down(MIDDLE)
    if sink:
        cv.sink(sink)


# ---------------------------------------------------------------- the drawn kits

def _maker():
    kit = {}

    def part(name, box, *shapes):
        x0, y0, x1, y1 = box
        s = pygame.Surface((int((x1 - x0) * SS), int((y1 - y0) * SS)), pygame.SRCALPHA)
        for col, pts in shapes:
            q = [((x - x0) * SS, (y - y0) * SS) for x, y in pts]
            pygame.draw.polygon(s, P[col], q)
            if len(pts) > 5:
                pygame.draw.lines(s, P["ink0"], True, q, 3)
        kit[name] = (s, (-x0 * SS, -y0 * SS))
    return kit, part


def egg(cx, cy, rx, ry, n=14, rough=0.0):
    return [(cx + math.cos(i / n * math.tau) * rx * (1 + rough * (-1) ** i), cy + math.sin(i / n * math.tau) * ry * (1 + rough * (-1) ** i)) for i in range(n)]


SKULL = [(-5, -4), (-4, -11), (1, -14), (6, -12), (8, -7), (7, -3), (7.4, 0), (3, 2), (-1, 0)]


def drawn_mud():
    kit, part = _maker()
    part("thigh", (-9, -6, 9, 22), ("earth1", [(-7, -4), (5, -5), (7, 3), (5, 16), (3, 19), (-4, 19), (-5, 8)]), ("earth2", [(-1, 0), (2, 1), (0, 15), (-2, 14)]))
    part("shin", (-9, -5, 9, 20), ("earth1", [(-5, -3), (4, -4), (5, 2), (4, 10), (5, 17), (-4, 17), (-6, 6)]), ("earth2", [(0, 0), (2, 2), (1, 14), (-1, 13)]))
    part("foot", (-8, -5, 16, 7), ("earth1", [(-5, -4), (3, -4), (8, -1), (13, 1), (14, 5), (-6, 5)]), ("earth3", [(12, 2), (15, 5), (11, 5)]))
    part("upper", (-9, -7, 9, 22), ("earth1", [(-7, -3), (-3, -6), (4, -5), (6, 2), (4, 17), (-4, 18), (-5, 6)]), ("earth2", [(-4, -3), (2, -4), (3, 1), (-2, 2)]))
    part("fore", (-9, -4, 9, 29), ("earth1", [(-4, -2), (4, -2), (4, 10), (6, 17), (6, 26), (3, 20), (1, 27), (-1, 20), (-4, 26), (-5, 16)]), ("earth2", [(-1, 0), (1, 0), (2, 14), (0, 14)]))
    part("torso", (-20, -40, 20, 8), ("earth1", [(-7, 4), (-9, -8), (-13, -18), (-11, -29), (-2, -36), (9, -35), (15, -24), (14, -14), (8, -8), (7, 3)]),
         ("earth2", [(-19, -20), (-13, -32), (-3, -38), (8, -39), (4, -33), (-7, -29), (-14, -18)]), ("moss2", [(-14, -26), (-9, -30), (-8, -27)]),
         ("ink6", [(2, -20), (14, -17), (14, -15.4), (3, -18)]), ("ink6", [(2, -16), (13, -13), (12, -11.6), (3, -14)]), ("ink6", [(1, -12), (10, -9.6), (9, -8.4), (2, -10)]))
    part("head", (-13, -19, 17, 18), ("earth1", [(-7, 3), (-6, -8), (-1, -14), (6, -16), (12, -12), (14, -6), (6, -7), (3, 2), (-2, 5)]),
         ("ink6", [(5, -6), (13, -7), (13.4, 0), (12, 6), (6, 5), (4, 0)]), ("ink0", [(6.5, -4.5), (9.6, -4.5), (9.6, -1.4), (6.5, -1.4)]), ("ink0", [(11.4, -2), (13, -1), (12, 1)]),
         ("earth3", [(-5, 2), (-4, 2), (-5, 15), (-7, 13)]), ("earth3", [(-1, 4), (0, 4), (0, 16), (-2, 15)]), ("ink0", [(7, 3), (12, 3), (12, 3.8), (7, 3.8)]))
    kit["eyes"] = [(8.0, -3.0)]
    part("heap", (-28, -18, 28, 4), ("earth1", [(-26, 0), (-18, -6), (-9, -9), (-2, -14), (6, -12), (14, -7), (25, 0)]), ("earth2", [(-12, -6), (-4, -11), (2, -11), (-6, -5)]),
         ("ink6", [(4, -10), (11, -9), (12, -4), (5, -3)]), ("ink0", [(8, -7.6), (10.4, -7.4), (10, -5.4), (8, -5.4)]))
    return kit


def drawn_bone():
    kit, part = _maker()
    bone = lambda w, n: [(-w - 1, -1.6), (w + 1, -1.6), (w, 2), (w * 0.8, n - 2), (w + 1, n + 1), (-w - 1, n + 1), (-w * 0.8, n - 2), (-w, 2)]   # noqa: E731
    root = lambda n: ("earth2", [(-2.4, 2), (2.4, 6), (2.4, 7.4), (-2.4, 3.6)])   # noqa: E731
    part("thigh", (-6, -4, 6, 21), ("ink6", bone(2, 17)), root(1), ("earth2", [(-2.6, 10), (2.6, 13), (2.6, 14.4), (-2.6, 11.6)]))
    part("shin", (-6, -4, 6, 21), ("ink6", bone(1.7, 17)), root(1))
    part("foot", (-6, -4, 13, 6), ("ink6", [(-3, -2), (2, -2), (6, 1), (10, 2.4), (10, 4), (-4, 4)]))
    part("upper", (-6, -4, 6, 18), ("ink6", bone(1.7, 14)), root(1))
    part("fore", (-6, -4, 6, 22), ("ink6", bone(1.5, 13)), ("ink6", [(-2.4, 13), (2.4, 13), (3, 18), (0.6, 16), (0, 19), (-1, 16), (-3, 18)]))
    ribs = [("ink6", [(-6, y), (6, y + 1.4), (7, y + 3), (-5, y + 1.8)]) for y in (-25, -21, -17, -13)]
    part("torso", (-14, -32, 14, 12), ("earth0", [(-6, -28), (5, -28), (7, -14), (4, -6), (-4, -6), (-7, -14)]), ("ink5", [(-4, -28), (-2, -28), (0, 0), (-3, 0)]), *ribs,
         ("earth1", [(-8, -28), (-2, -30), (-3, -4), (-6, 8), (-9, 6), (-9, -14)]), ("ink6", [(-5, -3), (5, -3), (6, 2), (0, 4), (-6, 2)]), ("earth1", [(-6, 0), (6, 0), (5, 9), (1, 5), (-3, 10)]))
    part("head", (-12, -20, 14, 10), ("ink6", SKULL), ("ink0", [(2, -8), (5, -8), (5, -5), (2, -5)]), ("ink0", [(6, -4.6), (7.4, -4), (6.4, -2.6)]), ("ink0", [(2, -1), (7, -1.4), (7, -0.6), (2, 0)]),
         ("ember1", [(-6, -8), (-5, -14), (1, -17), (7, -14), (9, -9), (1, -9)]), ("earth2", [(-6, -7), (-4, -7), (-6, 6), (-8, 5)]))
    kit["eyes"] = [(3.6, -6.4)]
    part("heap", (-26, -18, 26, 4), ("earth0", [(-23, 0), (-14, -4), (-3, -6), (10, -5), (22, 0)]), ("ink6", [(-20, -3), (-4, -8), (-3, -6), (-19, -1)]), ("ink6", [(2, -4), (18, -8), (19, -6), (3, -2)]),
         ("ink6", [(-4, -6), (-3, -12), (2, -14), (7, -12), (7, -6), (2, -4)]), ("ink0", [(3, -10), (5.4, -10), (5, -7.6), (3, -7.6)]))
    return kit


def drawn_spider():
    kit, part = _maker()
    part("abdomen", (-36, -20, 6, 14), ("earth1", egg(-15, -4, 17, 13, 18, 0.04)), ("earth0", egg(-13, 2, 12, 5)), ("earth2", egg(-18, -9, 8, 3.4)), ("earth3", [(-22, -5), (-12, -7), (-11, -5), (-21, -3)]),
         ("earth0", [(-31, -4), (-35, -2), (-31, 0)]))
    part("thorax", (-6, -12, 28, 14), ("earth1", [(-3, -1), (1, -7), (9, -9), (17, -7), (21, -2), (19, 3), (10, 5), (1, 4)]), ("earth2", [(3, -5), (10, -7), (15, -5), (8, -3)]),
         ("ink6", [(16, 2), (19, 1), (20, 6), (18, 11), (17, 6)]), ("ink6", [(20, 1), (22, 0), (24, 5), (22, 9), (21, 5)]), ("ink0", egg(16, -3, 1.8, 1.8, 8)), ("ink0", egg(19.4, -2.4, 1.2, 1.2, 8)), ("ink7", [(16, -4), (16.8, -4), (16.8, -3.2), (16, -3.2)]))
    part("femur", (-5, -4, 5, 27), ("earth1", [(-2.6, -2), (2.6, -2), (3, 6), (2.6, 18), (2.4, 25), (-2.4, 25), (-2.6, 12)]), ("earth2", [(-1, 0), (0.6, 0), (0.4, 22), (-1, 22)]))
    part("tibia", (-5, -4, 5, 32), ("earth1", [(-2.4, -2), (2.4, -2), (2.2, 8), (1.4, 20), (0.6, 30), (-0.8, 30), (-1.6, 18), (-2.4, 8)]), ("earth3", [(-0.8, 1), (0.4, 1), (0, 12), (-0.8, 12)]))
    return kit


def drawn(which):
    return {"mud": drawn_mud, "bone": drawn_bone, "spider": drawn_spider}[which]()
