"""The Hero as one jointed figure: a small skeleton, posed by numbers, so he is the same man in every frame and his
feet plant. One set of poses (hero_poses.py), three sheets (make_rig.py), two kits of body parts:
  Drawn    plain shapes in the Shadowfall palette (the sheets in git)
  Painted  the same parts cut from the big Gemini pictures (tools/hero_paint.py; those sheets are never in git)

Units: the hero stands 84 units tall, (0, 0) is the ground between his feet, x forward, y down. A limb's angle is 0
hanging down, 90 straight forward, 180 straight up; a lean is + forward. Everything is drawn SS times too big, then
averaged down to the pixel grid (hard edges) and rimmed with one dark pixel."""
import math

import pygame

from sfart import P, rgb  # noqa: F401  (P: the palette by name)

SS = 6                        # drawn this many times bigger than the sheet, then averaged down
THIGH, SHIN, FOOT = 14.5, 12.5, 4.0       # hip to knee, knee to ankle, ankle to sole
UPPER, FORE = 15.0, 12.5      # shoulder to elbow, elbow to the middle of the fist
HIP = (0.0, -30.5)            # standing
SHOULDER = {"near": (-7.5, -27.0), "far": (8.5, -27.0)}     # from the hips, torso upright
NECK = (1.0, -28.5)
BELT = (9.5, -12.0)           # where the lantern hangs from the belt
SHEATH = (3.0, -12.5)
BLADE = 34.0                  # guard to tip
NAVY = ((21, 28, 48), (34, 47, 70), (46, 63, 90))
LINE = (11, 10, 18)
STEEL = ((120, 130, 145), (205, 214, 224), (240, 244, 248))
GOLD = ((150, 92, 24), (240, 176, 56), (255, 234, 150))


def turn(p, deg):
    """p turned by deg, + tips a standing thing forward (to the right)."""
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


class Canvas:
    """One frame, SS times too big. `scale`: sheet pixels per unit."""

    def __init__(self, cell, origin, scale):
        self.cell, self.scale, self.k = cell, scale, scale * SS
        self.o = ((origin[0] + 0.5) * SS, (origin[1] + 1) * SS)
        self.s = pygame.Surface((cell[0] * SS, cell[1] * SS), pygame.SRCALPHA)

    def at(self, p):
        return (self.o[0] + p[0] * self.k, self.o[1] + p[1] * self.k)

    def part(self, part, p, deg=0.0, dark=1.0, sx=1.0, sy=1.0):
        """A kit part with its pivot on p, turned by a limb's angle (+ swings a hanging limb forward)."""
        img, (px, py) = part
        if sx != 1.0 or sy != 1.0:
            img = pygame.transform.scale(img, (max(1, int(img.get_width() * abs(sx))), max(1, int(img.get_height() * abs(sy)))))
            px, py = px * abs(sx), py * abs(sy)
            if sx < 0:
                img = pygame.transform.flip(img, True, False)
                px = img.get_width() - px
        if dark != 1.0:
            img = img.copy()
            v = int(255 * dark)
            img.fill((v, v, min(255, int(v * 1.06)), 255), special_flags=pygame.BLEND_RGBA_MULT)
        r = pygame.transform.rotate(img, deg)
        cx, cy = img.get_width() / 2 - px, img.get_height() / 2 - py
        cx, cy = turn((cx, cy), -deg)
        x, y = self.at(p)
        self.s.blit(r, (x + cx - r.get_width() / 2, y + cy - r.get_height() / 2))

    def poly(self, col, pts, line=0.9):
        q = [self.at(p) for p in pts]
        pygame.draw.polygon(self.s, col, q)
        if line:
            w = max(1, int(line * self.k))
            for i in range(len(q)):
                pygame.draw.line(self.s, LINE, q[i], q[(i + 1) % len(q)], w)
                pygame.draw.circle(self.s, LINE, q[i], w / 2)

    def stroke(self, col, pts, w):
        q = [self.at(p) for p in pts]
        for i in range(len(q) - 1):
            pygame.draw.line(self.s, col, q[i], q[i + 1], max(1, int(w * self.k)))

    def whole(self, deg, about):
        """Everything so far turned about a point (the roll)."""
        r = pygame.transform.rotate(self.s, -deg)
        x, y = self.at(about)
        cx, cy = turn((self.s.get_width() / 2 - x, self.s.get_height() / 2 - y), deg)
        out = pygame.Surface(self.s.get_size(), pygame.SRCALPHA)
        out.blit(r, (x + cx - r.get_width() / 2, y + cy - r.get_height() / 2))
        self.s = out

    def small(self, palette=False, white=False):
        """The finished cell."""
        im = pygame.transform.smoothscale(self.s.premul_alpha(), self.cell)
        w, h = self.cell
        out = pygame.Surface(self.cell, pygame.SRCALPHA)
        for y in range(h):
            for x in range(w):
                r, g, b, a = im.get_at((x, y))
                if a >= 128:
                    c = (min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a))
                    out.set_at((x, y), P["ink7"] if white else nearest(c) if palette else (*c, 255))
        src = out.copy()
        for y in range(h):
            for x in range(w):
                if not src.get_at((x, y))[3] and any(
                        0 <= x + i < w and 0 <= y + j < h and src.get_at((x + i, y + j))[3] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out.set_at((x, y), P["ink0"])
        return out


_near = {}


def nearest(c):
    if c not in _near:
        _near[c] = min(P.values(), key=lambda q: 3 * (q[0] - c[0]) ** 2 + 4 * (q[1] - c[1]) ** 2 + 2 * (q[2] - c[2]) ** 2)
    return _near[c]


# ---------------------------------------------------------------- cloth and steel (the same in both kits)

def cloak(cv, top, angs, wide=(6.5, 13.0), length=44.0, flip=1):
    """The cloak behind him: a strip hung from `top`, one angle a joint (minus: blown back), wider and torn at the hem."""
    n = len(angs)
    mid = [top]
    for a in angs:
        mid.append(limb(mid[-1], a, length / n))
    left, right = [], []
    for i, p in enumerate(mid):
        a = angs[min(i, n - 1)] if i == 0 else angs[i - 1]
        w = wide[0] + (wide[1] - wide[0]) * (i / n) ** 0.8
        side = limb((0, 0), a + 90, w)
        left.append((p[0] - side[0], p[1] - side[1]))
        right.append((p[0] + side[0], p[1] + side[1]))
    hem = []
    a = angs[-1]
    for i in range(1, 6):
        t = i / 6
        q = (left[-1][0] + (right[-1][0] - left[-1][0]) * t, left[-1][1] + (right[-1][1] - left[-1][1]) * t)
        hem.append(limb(q, a, (-2.2, 1.6, -3.0, 1.0, -2.0)[i - 1]))
    cv.poly(NAVY[1], left + hem + right[::-1], 0)
    for t, col, w in ((0.3, NAVY[0], 2.6), (0.62, NAVY[0], 3.4), (0.12, NAVY[2], 1.6), (0.46, NAVY[2], 1.0), (0.85, NAVY[0], 4.5)):
        cv.stroke(col, [(l[0] + (r[0] - l[0]) * t, l[1] + (r[1] - l[1]) * t) for l, r in list(zip(left, right))[1:]], w)
    edge = left + hem + right[::-1]
    cv.stroke(LINE, edge, 1.0)


def sword(cv, hand, ang, gold=False, length=BLADE):
    """A longsword in the fist at `hand`, pointing at `ang` (limb angles: 90 forward, 180 up). Returns the tip."""
    st = GOLD if gold else STEEL
    d = limb((0, 0), ang, 1.0)
    n = (-d[1], d[0])
    at = lambda f, s=0.0: (hand[0] + d[0] * f + n[0] * s, hand[1] + d[1] * f + n[1] * s)
    cv.stroke(LINE, [at(-5.5), at(3)], 3.2)
    cv.stroke((92, 52, 34), [at(-5), at(3)], 1.9)
    cv.poly(st[1], [at(-7, -1.2), at(-7, 1.2), at(-5, 1.2), at(-5, -1.2)], 0.7)
    cv.poly(st[1], [at(3.4, -2.1), at(length - 5, -1.8), at(length, 0), at(length - 5, 1.8), at(3.4, 2.1)], 1.0)
    cv.poly(st[0], [at(4, 0), at(length - 4, 0), at(length - 5, 1.4), at(4, 1.7)], 0)
    cv.stroke(st[2], [at(4, -1.2), at(length - 5, -1.0)], 0.7)
    if gold:
        for i in range(6, int(length) - 5, 5):
            cv.stroke(st[2], [at(i, -0.8), at(i + 2, 0.9)], 1.0)
    cv.stroke(LINE, [at(3, -5), at(3, 5)], 3.0)
    cv.stroke(st[1], [at(3, -4.6), at(3, 4.6)], 1.7)
    return at(length)


def trail(cv, out, hand, ang, back, gold, palette):
    """The path the blade just swept, in broken pixels on the finished cell: at the blade as wide as a third of it, then
    thinner and thinner until it is gone, `back` degrees behind. Duller than the blade, and never over him."""
    col = (P["light0"] if gold else P["ink5"]) if palette else ((214, 150, 46) if gold else (150, 164, 182))
    dots = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
    hx, hy = (v / SS for v in cv.at(hand))
    for y in range(cv.cell[1]):
        for x in range(cv.cell[0]):
            dx, dy = (x + 0.5 - hx) / cv.scale, (y + 0.5 - hy) / cv.scale
            r = math.hypot(dx, dy)
            if r > BLADE - 0.5 or r < BLADE * 0.6 or out.get_at((x, y))[3]:
                continue
            t = (math.degrees(math.atan2(dx, dy)) - ang + 180) % 360 - 180
            t = t / back if back else -1
            if 0 <= t < 1 and r > BLADE - 12.0 * (1 - t) ** 0.8 and dots[y % 4][x % 4] < 16 * (1 - t) ** 1.2:
                out.set_at((x, y), col)


# ---------------------------------------------------------------- the figure from the side

REST = {"hip": HIP, "lean": 0.0, "head": 0.0, "near": (-3.0, 0.0, 0.0), "far": (4.5, -0.5, 0.0), "arm": (-4.0, 12.0),
        "off": (6.0, 14.0), "cloak": (-6.0, -7.0, -6.0, -4.0), "swing": 0.0, "sword": None, "gold": False, "sheath": True,
        "lamp": "belt", "roll": None, "headoff": (0.0, 0.0), "knees": (1, 1)}


def side(cv, kit, **pose):
    """Draws him from the side, facing right. near/far: the feet (x, y, pitch; + lifts the heel). arm/off: the near
    and the far arm as (upper angle, forearm angle), or {"hand": (x, y), "bend": 1}. Returns where things are."""
    p = {**REST, **pose}
    hip = p["hip"]
    lean = p["lean"]
    body = lambda q: (lambda t: (hip[0] + t[0], hip[1] + t[1]))(turn(q, lean))
    info = {"feet": [], "hands": [], "hip": hip}

    def leg(which, knee):
        fx, fy, pitch = p[which]
        far = which == "far"
        root = (hip[0] + (2.2 if far else -1.6), hip[1])
        ball = 6.0 if pitch > 0 else -3.0          # it rolls over the ball of the foot, or stands on the heel
        a = turn((-ball, -FOOT), pitch)
        ankle = (fx + ball + a[0], fy + a[1])
        a1, a2 = reach(root, ankle, THIGH, SHIN, knee)
        k = limb(root, a1, THIGH)
        an = limb(k, a2, SHIN)
        dark = 0.68 if far else 1.0
        cv.part(kit["thigh"], root, a1, dark)
        cv.part(kit["foot"], an, -pitch, dark)
        cv.part(kit["shin"], k, a2, dark)
        sole = turn((ball, FOOT), pitch)
        info["feet"].append((an[0] + sole[0] - ball, an[1] + sole[1]))

    def arm(which, spec, held=None):
        far = which == "far"
        root = body(SHOULDER[which])
        if isinstance(spec, dict):
            a1, a2 = reach(root, spec["hand"], UPPER, FORE, spec.get("bend", -1))
        else:
            a1, a2 = spec[0] + 0.0, spec[1] + 0.0
        dark = 0.7 if far else 1.0
        elbow = limb(root, a1, UPPER)
        hand = limb(elbow, a2, FORE)
        cv.part(kit["upper"], root, a1, dark)
        if held:
            held(hand)
        cv.part(kit["fore"], elbow, a2, dark)
        info["hands"].append(hand)
        return a1, root

    top = body((-3.5, -28.0))
    cloak(cv, top, p["cloak"])
    lamp = p["lamp"]
    if p["sheath"]:
        cv.part(kit["sheath" if p["sword"] is None else "scabbard"], body(SHEATH), -34 - lean * 0.6)
    arm("far", p["off"], (lambda h: info.update(lamp=lantern(cv, kit, h, p["swing"]))) if lamp == "far" else None)
    leg("far", p["knees"][1])
    leg("near", p["knees"][0])
    cv.part(kit["torso"], hip, -lean)
    if lamp == "belt":
        info["lamp"] = lantern(cv, kit, body(BELT), p["swing"], 0.72)
    neck = body(NECK)
    neck = (neck[0] + p["headoff"][0], neck[1] + p["headoff"][1])
    tilt = lean * 0.45 + p["head"]
    cv.part(kit["head"], neck, -tilt)
    info["head"] = [round(v, 1) for v in (neck[0] - 9 + tilt * 0.2, neck[1] - 25, 20, 24)]
    def held(h):
        if p["sword"] is not None:
            info["blade"] = [h, sword(cv, h, p["sword"], p["gold"])]
        elif lamp == "near":
            info["lamp"] = lantern(cv, kit, h, p["swing"])
    a1, root = arm("near", p["arm"], held)
    cv.part(kit["pauldron"], root, max(-40, min(70, a1)) * 0.5 - lean * 0.5)
    if p["roll"] is not None:
        cv.whole(p["roll"], (2, -20))
    return info


def lantern(cv, kit, p, swing, size=1.0):
    """The lantern hung from p; returns the middle of its flame."""
    cv.part(kit["lantern"], p, swing, sx=size, sy=size)
    return limb(p, swing, 12.5 * size)


# ---------------------------------------------------------------- the figure from behind, and from the front

def back(cv, kit, hip=HIP, feet=((-6.0, 0.0), (6.0, 0.0)), hands=None, sway=0.0, tilt=0.0, lamp="hand", swing=0.0,
         climb=False, sword_at=None, gold=False, wide=1.0, lift=(0.0, 0.0)):
    """From behind. feet: left and right (x, y); hands: left and right fist (x, y) or None (under the cloak).
    climb: knees out, boots on the rungs. lamp "hand": in his left hand; "belt": at his left hip."""
    info = {"feet": list(feet), "hands": [], "hip": hip}
    sh = [(hip[0] - 11.0, hip[1] - 25.5), (hip[0] + 11.0, hip[1] - 25.5)]
    for i in (0, 1):
        out = -1 if i == 0 else 1
        root = (hip[0] + out * 4.0, hip[1])
        ankle = (feet[i][0], feet[i][1] - FOOT)
        a1, a2 = reach(root, ankle, THIGH, SHIN, out) if climb else reach(root, ankle, THIGH, SHIN, 0.0)
        k = limb(root, a1, THIGH)
        if not climb:
            k = ((root[0] + ankle[0]) / 2, (root[1] + ankle[1]) / 2)
            a1 = a2 = math.degrees(math.atan2(ankle[0] - root[0], ankle[1] - root[1]))
            cv.part(kit["thigh"], root, a1, 0.7, sx=out)
            k = (ankle[0], ankle[1] - SHIN)
            a2 = 0.0
        else:
            cv.part(kit["thigh"], root, a1, 0.85, sx=out)
        cv.part(kit["backfoot"], limb(k, a2, SHIN), 0.0, sx=out)
        cv.part(kit["shin"], k, a2, 0.92, sx=out)
    if climb:
        cv.part(kit["backtorso"], hip, -tilt)
    if hands and not climb:
        _back_arms(cv, kit, sh, hands, info, sword_at, gold)
    if lamp == "hand":
        cv.part(kit["lamparm"], (hip[0] - 13.5, hip[1] - 17), 0.0)
        info["lamp"] = lantern(cv, kit, (hip[0] - 22.0, hip[1] - 13.5), swing)
    cv.part(kit["backcloak"], (hip[0], hip[1] - 26.5), sway - tilt, sx=wide, sy=0.78 if climb else 1.0)
    if lamp == "belt":
        info["lamp"] = lantern(cv, kit, (hip[0] - 12.5, hip[1] - 11), swing, 0.72)
    cv.part(kit["backhood"], (hip[0], hip[1] - 26.5), -tilt)
    if climb:
        _back_arms(cv, kit, sh, hands, info, None, gold)
    info["head"] = [hip[0] - 10, hip[1] - 53, 20, 26]
    return info


def _back_arms(cv, kit, sh, hands, info, sword_at, gold):
    for i, h in enumerate(hands):
        if h is None:
            continue
        out = -1 if i == 0 else 1
        a1, a2 = reach(sh[i], h, UPPER, FORE, -out)
        el = limb(sh[i], a1, UPPER)
        hand = limb(el, a2, FORE)
        cv.part(kit["upper"], sh[i], a1, 0.9, sx=out)
        if i == 1 and sword_at is not None:
            info["blade"] = [hand, sword(cv, hand, sword_at, gold)]
        cv.part(kit["fore"], el, a2, 0.95, sx=out)
        cv.part(kit["pauldron"], sh[i], max(-70, min(70, a1)) * 0.6, 0.9, sx=out)
        info["hands"].append(hand)


def front(cv, kit, hip=HIP, feet=((-5.0, 0.0), (5.0, 0.0)), arm=(-4.0, 4.0), sway=0.0, swing=0.0, tilt=0.0, sword_at=None,
          gold=False, lamp=(0.0, 0.0)):
    """Toward us (three-quarter): his sword arm on the left of the picture, the lantern in his left hand on the right.
    feet: (x, y) of the left and right boot in the picture; y > 0 is a step nearer to us."""
    info = {"feet": list(feet), "hands": [], "hip": hip}
    body = lambda q: (lambda t: (hip[0] + t[0], hip[1] + t[1]))(turn(q, tilt))
    cloak(cv, body((0, -27)), (sway * 0.3, sway * 0.6, sway, sway * 1.2), (9.0, 17.0), 45.0)
    for i in sorted((0, 1), key=lambda j: feet[j][1]):
        x, y = feet[i]
        out = -1 if i == 0 else 1
        root = (hip[0] + out * 4.2, hip[1])
        knee = (x + out * 0.2, max(hip[1] + 7, y - FOOT - SHIN))
        a = math.degrees(math.atan2(knee[0] - root[0], knee[1] - root[1]))
        dark = 0.8 if feet[i][1] < feet[1 - i][1] - 0.5 else 1.0
        cv.part(kit["thigh"], root, a, dark, sx=out, sy=max(0.35, (knee[1] - root[1]) / THIGH))
        cv.part(kit["frontboot"], knee, 0.0, dark, sx=-out)
    lh = body((19.0, -10.5))
    lh = (lh[0] + lamp[0], lh[1] + lamp[1])
    a1, a2 = reach(body((9.0, -26.0)), lh, UPPER, FORE, -1)
    el = limb(body((9.0, -26.0)), a1, UPPER)
    cv.part(kit["upper"], body((9.0, -26.0)), a1, 0.9)
    cv.part(kit["torso"], hip, -tilt)
    info["lamp"] = lantern(cv, kit, lh, swing)
    cv.part(kit["fore"], el, a2, 0.95)
    info["hands"].append(lh)
    cv.part(kit["fronthead"], body(NECK), -tilt * 1.3)
    info["head"] = [hip[0] - 10, hip[1] - 53, 22, 26]
    root = body((-9.5, -26.5))
    if isinstance(arm, dict):
        a1, a2 = reach(root, arm["hand"], UPPER, FORE, arm.get("bend", -1))
    else:
        a1, a2 = arm
    el = limb(root, a1, UPPER)
    hand = limb(el, a2, FORE)
    cv.part(kit["upper"], root, a1)
    if sword_at is not None:
        info["blade"] = [hand, sword(cv, hand, sword_at, gold)]
    cv.part(kit["fore"], el, a2)
    cv.part(kit["pauldron"], root, max(-40, min(70, a1)) * 0.5)
    info["hands"].append(hand)
    return info


# ---------------------------------------------------------------- the drawn kit

def drawn(k):
    """The parts as plain shapes, k pixels a unit: {name: (surface, pivot)}."""
    c = {n: P[n] for n in P}
    kit = {}

    def part(name, box, *shapes):
        x0, y0, x1, y1 = box
        s = pygame.Surface((int((x1 - x0) * k) + 1, int((y1 - y0) * k) + 1), pygame.SRCALPHA)
        q = lambda pts: [((x - x0) * k, (y - y0) * k) for x, y in pts]
        for col, pts, line in shapes:
            pygame.draw.polygon(s, c[col], q(pts))
            if line:
                pygame.draw.lines(s, c["ink0"], True, q(pts), max(1, int(0.8 * k)))
        kit[name] = (s, (-x0 * k, -y0 * k))

    box = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    part("thigh", (-6, -6, 6, 18), ("earth0", [(-5, -5), (5, -5), (4.4, 15), (-4, 15)], 1), ("ink3", [(-3.5, -4), (0, -4), (0, 13), (-3, 13)], 0))
    part("shin", (-6, -3, 6, 15), ("earth1", [(-3.6, 1), (3.6, 1), (3.2, 13.5), (-3.4, 13.5)], 1), ("earth2", box(-4.4, -1.6, 4.4, 2.4), 1))
    foot = [(-3.6, -3), (3, -3), (4, 0), (9, 1.6), (9.4, 4), (-3.8, 4)]
    part("foot", (-6, -5, 11, 6), ("earth1", foot, 1), ("earth2", [(0, -1), (3, -1), (7, 2), (0, 2)], 0))
    part("backfoot", (-6, -5, 11, 6), ("earth1", [(-3.6, -3), (3, -3), (6, 1.6), (6, 4), (-3.8, 4)], 1))
    part("frontboot", (-6, -3, 7, 18), ("earth1", [(-3.6, 1), (3.6, 1), (4.4, 16.4), (-3.8, 16.4)], 1), ("earth2", box(-4.4, -1.6, 4.4, 2.4), 1),
         ("earth2", box(-2, 11, 3, 14), 0))
    part("torso", (-15, -33, 15, 7), ("ink4", [(-10, -8), (10, -8), (11, 4), (-11, 4)], 1), ("ink5", [(-7, -6), (0, -6), (0, 3), (-8, 3)], 0),
         ("earth1", [(-9, -30), (9, -30), (9.5, -12), (11, -3), (4, -2), (1, -8), (-3, -2), (-11, -3), (-9.5, -12)], 1),
         ("earth2", [(-1, -28), (6, -28), (6, -14), (-1, -14)], 0), ("ember1", box(-9.6, -14.5, 9.6, -10), 1), ("ink6", box(1, -13.6, 4, -11), 0))
    part("backtorso", (-15, -33, 15, 7), ("ink4", [(-10, -8), (10, -8), (11, 4), (-11, 4)], 1),
         ("earth1", [(-11, -30), (11, -30), (9.5, -12), (11, -2), (-11, -2), (-9.5, -12)], 1), ("ember1", box(-9.6, -14.5, 9.6, -10), 1))
    hood = [(-10, 1), (-11, -10), (-9, -20), (-3, -25.5), (4, -25.5), (9, -20), (11, -10), (10, 1), (0, 5)]
    part("head", (-14, -28, 14, 8), ("water1", hood, 1), ("water0", [(-10, 1), (-11, -10), (-9, -20), (-6, -20), (-6, 1)], 0),
         ("earth0", [(1, -14), (6, -17), (10, -12), (9.6, -3), (4, -1), (0, -5)], 1), ("earth3", [(2, -8), (9.4, -8), (9, -3.4), (4, -2), (1.4, -5)], 0),
         ("ink7", box(5.4, -11.4, 8, -9.8), 0))
    part("fronthead", (-14, -28, 14, 8), ("water1", hood, 1), ("water0", [(-10, 1), (-11, -10), (-9, -20), (-6, -20), (-6, 1)], 0),
         ("earth0", [(-4, -14), (1.5, -18), (7, -14), (7, -4), (1.5, -1), (-4, -4)], 1), ("earth3", [(-3, -8), (6, -8), (5.4, -4), (1.5, -2), (-2.6, -4)], 0),
         ("ink7", box(-2, -11.4, 0.4, -9.8), 0), ("ink7", box(3.4, -11.4, 5.8, -9.8), 0))
    part("backhood", (-14, -28, 14, 8), ("water1", hood, 1), ("water0", [(-8, -4), (-7, -18), (-4, -18), (-4, 0)], 0), ("water2", [(3, -20), (6, -17), (7, -4), (4, -4)], 0))
    cl = [(-11, 0), (11, 0), (14, 20), (16, 42), (11, 39), (6, 42), (1, 39), (-5, 42), (-10, 39), (-16, 42), (-14, 20)]
    part("backcloak", (-18, -2, 18, 45), ("water1", cl, 1), ("water0", [(-7, 4), (-4, 4), (-6, 38), (-11, 38)], 0), ("water0", [(5, 4), (7, 4), (10, 38), (5, 38)], 0),
         ("water2", [(-1, 6), (1, 6), (1, 36), (-1, 36)], 0))
    part("upper", (-6, -5, 6, 19), ("earth0", [(-4, -4), (4, -4), (3.4, 16.5), (-3.4, 16.5)], 1), ("ink3", box(-2.6, -2, 0, 15), 0))
    part("fore", (-6, -3, 6, 18), ("earth1", [(-3.6, -1.6), (3.6, -1.6), (3.2, 8.5), (-3.2, 8.5)], 1), ("earth2", box(-2.4, 0, 0.4, 7.5), 0),
         ("earth3", [(-3.2, 8.5), (3.2, 8.5), (3.6, 13), (1.6, 15.4), (-2.4, 15.4), (-3.4, 12)], 1))
    pad = [(-6, 2), (-5, -4), (0, -6.4), (5, -4), (6, 2), (4.4, 6), (4, 10), (-4, 10), (-4.4, 6)]
    part("pauldron", (-8, -8, 8, 12), ("ink5", pad, 1), ("ink7", [(-3, -3), (1, -4), (2, 0), (-2, 1)], 0), ("ink4", box(-4, 5.4, 4, 7), 0))
    part("sheath", (-6, -12, 6, 30), ("earth1", [(-2, 0), (2, 0), (1.6, 23), (0, 26), (-1.6, 23)], 1), ("ink5", box(-5, -1.6, 5, 0.6), 1),
         ("earth0", box(-1.2, -8, 1.2, -1.6), 1), ("ink6", box(-1.6, -10, 1.6, -7.6), 1))
    part("scabbard", (-6, -2, 6, 30), ("earth1", [(-2, 0), (2, 0), (1.6, 23), (0, 26), (-1.6, 23)], 1))
    part("lantern", (-7, -3, 7, 27), ("ink3", [(-2, -1), (2, -1), (3, 5), (-3, 5)], 1), ("ink3", [(-2, 4), (2, 4), (5, 9), (-5, 9)], 1),
         ("light0", box(-4.6, 9, 4.6, 21), 1), ("light1", box(-2.4, 11, 2.4, 18), 0), ("ink7", box(-1, 13, 1, 17), 0),
         ("ink3", box(-0.5, 9, 0.5, 21), 0), ("ink3", box(-5.4, 21, 5.4, 24.4), 1))
    part("lamparm", (-16, -4, 4, 16), ("earth1", [(2, -2), (2, 6), (-9, 12), (-11, 8)], 1), ("earth3", [(-8, 7), (-8, 13), (-13, 13), (-13, 8)], 1))
    return kit
