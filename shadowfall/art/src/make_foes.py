"""The sheets of the foes in the natural caves (format 3), from the jointed figures of foe_rig.py:
    foe_mud     the mud dead (z)      foe_bone  the bone archer (k)      foe_spider  the root spider (x)
`travel` in the json: how many game pixels it walks in one round of that animation (the game turns the frames by the
way it goes, so feet don't slide). `poof` is its death (the name the other monster sheets use)."""
import math

import foe_rig as rig
from sfart import ART, Sheet  # noqa: F401
from foe_rig import mix


def keys(n, *at):
    """n poses through the given ones: at = (frame, pose), ..."""
    out = []
    for i in range(n):
        a = max((k for k in at if k[0] <= i), key=lambda k: k[0])
        b = min((k for k in at if k[0] >= i), key=lambda k: k[0], default=a)
        t = 0.0 if b[0] == a[0] else (i - a[0]) / (b[0] - a[0])
        out.append(mix(a[1], b[1], t))
    return out


def wave(i, n, times=1, late=0.0):
    return math.sin((i / n * times + late) * math.tau)


def step(t, reach, lift):
    """Where a foot is at t (0..1) of its round: half of it on the ground going back, half swung forward."""
    t %= 1.0
    if t < 0.5:
        return (reach * (1 - 4 * t), 0.0, 0.0)
    u = (t - 0.5) * 2
    return (reach * (-1 + 2 * u), -lift * math.sin(math.pi * u), 26 * (1 - u) * min(1.0, u * 6) if u < 0.75 else -8 * (u - 0.75) * 4)


# ---------------------------------------------------------------- the mud dead

def mud(m):
    draw = "walker", "mud"
    idle = [dict(hip=(-1, -33 + 0.9 * wave(i, 6)), lean=4 + 1.6 * wave(i, 6, 1, 0.1), head=6 + 3 * wave(i, 6, 1, 0.3), arm=(2 + 3 * wave(i, 6), 20 + 4 * wave(i, 6, 1, -0.1)),
                 off=(16 - 3 * wave(i, 6), 40 - 4 * wave(i, 6, 1, -0.1)), near=(-9, 0, 0), far=(8, 0, 0)) for i in range(6)]
    m.add("idle", draw, idle, 6, True)
    walk = []
    for i in range(10):
        t = i / 10
        n, f = step(t, 13, 6.0), step(t + 0.5, 13, 3.0)                  # the far foot drags
        walk.append(dict(hip=(0.8 * wave(i, 10), -33 + 1.3 * wave(i, 10, 2, 0.12)), lean=8 + 3 * wave(i, 10, 1, 0.05), head=4 + 5 * wave(i, 10, 1, -0.15),
                         near=(n[0] - 1, n[1], n[2]), far=(f[0] + 2, f[1], f[2]), arm=(10 - 16 * wave(i, 10, 1, 0.25), 30 - 14 * wave(i, 10, 1, 0.18)),
                         off=(24 + 12 * wave(i, 10, 1, 0.25), 52 + 10 * wave(i, 10, 1, 0.18))))
    m.add("move", draw, walk, 11, True, travel=52.0)
    low = dict(idle[0], hip=(-2, -30), lean=14, head=16, arm=(-20, 0), off=(-4, 20))
    up = dict(hip=(-5, -34), lean=-16, head=-18, arm=(150, 172), off=(138, 164), near=(-12, 0, 0), far=(8, 0, 0))
    m.add("tell", draw, [idle[0]] + keys(5, (0, low), (4, up)) + [dict(up, lean=-18, arm=(154, 178), off=(142, 168)), dict(up, lean=-15, arm=(150, 170), off=(138, 162))], 12, False, hold=2)
    grab = dict(hip=(5, -29), lean=30, head=-6, arm=(84, 96), off=(92, 104), near=(-14, 0, 24), far=(17, 0, 0))
    m.add("attack", draw, keys(5, (0, dict(up, hip=(0, -34), lean=4, arm=(128, 142), off=(120, 136))), (2, grab), (4, dict(grab, hip=(4, -28), lean=34, arm=(52, 60), off=(62, 74), head=4))), 24, False)
    hurt = dict(hip=(-5, -31), lean=-20, head=-24, arm=(40, 70), off=(58, 96), near=(-11, 0, 0), far=(8, 0, -14))
    m.add("hurt", draw, [dict(hurt, clods=((10, -58, 2.2), (15, -48, 1.6), (8, -68, 1.4))), dict(hurt, lean=-14, clods=((17, -60, 2.0), (22, -44, 1.5), (13, -76, 1.3))), dict(hurt, hip=(-3, -32), lean=-6, head=-8, arm=(20, 40), off=(34, 64))], 14, False)
    fall = keys(6, (0, dict(hurt, clods=((10, -60, 2.4), (16, -46, 1.8)))), (2, dict(hip=(-3, -24), lean=6, head=14, arm=(10, 24), off=(30, 50), near=(-13, 0, 10), far=(11, 0, 0))),
                (4, dict(hip=(-2, -13), lean=30, head=30, arm=(30, 50), off=(50, 70), near=(-17, 0, 40), far=(14, 0, 0), heap=0.55)), (5, dict(hip=(-3, -5), lean=46, head=34, arm=(50, 80), off=(60, 84), near=(-18, 0, 60), far=(13, 0, 0), heap=0.85)))
    m.add("poof", draw, fall + [dict(body=False, heap=1.0, clods=((-24, -8, 1.8), (22, -10, 1.6)))] + [dict(body=False, heap=1.0, sink=s) for s in (0, 1, 5, 11, 17)], 12, False)


# ---------------------------------------------------------------- the bone archer

def bone(m):
    draw = "walker", "bone"
    stand = dict(hip=(0, -37), lean=5, head=2, near=(-6, 0, 0), far=(7, 0, 0), arm=(-6, 18), off={"hand": (18, -36), "bend": -1}, bow=0.0)
    m.add("idle", draw, [dict(stand, hip=(0, -37 + 0.6 * wave(i, 6)), lean=5 + 1.2 * wave(i, 6), head=2 + 4 * wave(i, 6, 1, 0.3), arm=(-6 + 3 * wave(i, 6), 18)) for i in range(6)], 6, True)
    walk = []
    for i in range(10):
        n, f = step(i / 10, 12, 7), step(i / 10 + 0.5, 12, 7)
        walk.append(dict(stand, hip=(0, -36.4 + 1.2 * wave(i, 10, 2, 0.12)), lean=7 + 2 * wave(i, 10, 2), head=4 * wave(i, 10, 2, 0.2), near=(n[0], n[1], n[2]), far=(f[0] + 1, f[1], f[2]),
                         arm=(-20 * wave(i, 10, 1, 0.25), 18 - 14 * wave(i, 10, 1, 0.2)), off={"hand": (19 + wave(i, 10, 2), -37 + wave(i, 10, 2)), "bend": -1}))
    m.add("move", draw, walk, 12, True, travel=48.0)
    kneel = dict(hip=(-3, -21), lean=4, head=2, near=(-19, -3, 62), far=(12, 0, 0), knees=(1, 1), off={"hand": (22, -30), "bend": -1})
    nock = dict(kneel, arm={"hand": (17, -30), "bend": -1}, bow=0.02)
    full = dict(kneel, hip=(-4, -21), lean=-3, head=3, arm={"hand": (0, -31), "bend": -1}, bow=1.0, eyes=1.0)
    m.add("tell", draw, keys(9, (0, stand), (3, nock), (4, dict(nock, eyes=0.2)), (8, full)) + [dict(full, eyes=0.7)], 8, False, hold=2)
    m.add("attack", draw, [dict(full, bow=-1.0, arm=(-70, -40), lean=-6, eyes=0.5), dict(full, bow=-1.0, arm=(-86, -60), lean=-5, eyes=0.0), dict(kneel, bow=-1.0, arm=(-40, 0), lean=2), mix(kneel, dict(stand, bow=-1.0, arm=(-10, 14)), 0.6)], 10, False)
    hurt = dict(stand, hip=(-4, -36), lean=-18, head=-22, arm=(30, 60), off={"hand": (14, -46), "bend": -1}, near=(-9, 0, 0), far=(7, 0, -14), bow=-1.0)
    m.add("hurt", draw, [hurt, dict(hurt, lean=-13, headoff=(-1, -2)), dict(hurt, lean=-6, head=-6)], 14, False)
    fall = keys(5, (0, dict(hurt, bow=None, off=(60, 90), headoff=(-1.0, -4.0))), (2, dict(hip=(-3, -25), lean=8, head=20, headoff=(3.0, -3.0), arm=(20, 40), off=(40, 70), near=(-13, 0, 10), far=(11, 0, 0), heap=0.4)),
                (4, dict(hip=(-3, -9), lean=40, head=40, headoff=(4.0, 1.0), arm=(40, 70), off=(60, 80), near=(-19, 0, 50), far=(15, 0, 0), heap=0.8)))
    m.add("poof", draw, fall + [dict(body=False, heap=s) for s in (1.0, 1.0)] + [dict(body=False, heap=1.0, sink=s) for s in (1, 5, 11, 17)], 12, False)


# ---------------------------------------------------------------- the root spider (its box is 30 high)

def gait(i, n, stand, stride, lift, late):
    """Its feet at frame i: neighbours step in turn, and the far side the other way round (late = half a round)."""
    out = []
    for k, (x, y) in enumerate(stand):
        s = step(i / n + 0.5 * (k % 2) + late, stride, lift)
        out.append((x + s[0], y + s[1]))
    return out


def spider(m):
    draw = "spider",
    S = rig.STAND
    F = rig.NARROW
    breathe = [0.7 * wave(i, 6) for i in range(6)]
    m.add("idle", draw, [dict(saddle=(0, -21 + b), belly=2 * b) for b in breathe], 6, True)
    m.add("move", draw, [dict(near=gait(i, 8, S, 6, 7, 0.0), far=gait(i, 8, F, 6, 7, 0.5), saddle=(0, -22 + 0.9 * wave(i, 8, 2)), belly=3 * wave(i, 8, 2)) for i in range(8)], 14, True, travel=24.0)
    still = dict(near=S, far=F, saddle=(0.0, -23.0), pitch=0.0, belly=0.0, roof=True)
    hang = []
    for i in range(8):                                                 # on the roof: it feels the air with one front leg
        up = max(0.0, math.sin((i - 2) / 4 * math.pi)) if 2 <= i <= 6 else 0.0
        near = ((S[0][0] - 3 * up, -13.0 * up),) + S[1:]
        hang.append(dict(still, near=near, saddle=(0.0, -23.0 + 0.5 * wave(i, 8)), belly=1.5 * wave(i, 8)))
    m.add("hang", draw, hang, 6, True)
    rear = dict(near=((42.0, -50.0), (47.0, -27.0), (-15.0, 0.0), (-37.0, 0.0)), far=((27.0, -58.0), (47.0, -40.0), (-6.0, 0.0), (-27.0, 0.0)), saddle=(-4.0, -20.0), pitch=34.0, belly=-14.0, roof=True)
    m.add("tell", draw, keys(5, (0, still), (1, dict(still, saddle=(-2.0, -14.0), pitch=-6.0)), (4, rear)) + [dict(rear, pitch=37.0, near=((45.0, -52.0), (49.0, -25.0)) + rear["near"][2:]), dict(rear, pitch=32.0)], 14, False, hold=2)
    # let go: nose down, all eight legs flung out behind it
    dive = dict(near=((30.0, 12.0), (12.0, 21.0), (-12.0, 21.0), (-31.0, 14.0)), far=((32.0, -30.0), (14.0, -41.0), (-8.0, -43.0), (-29.0, -36.0)), saddle=(0.0, -12.0), bends=(-1, -1, 1, 1), farbends=(1, 1, -1, -1), spin=90.0, by=(0.0, -3.0))
    m.add("drop", draw, [dive, dict(dive, near=((27.0, 14.0), (9.0, 22.0), (-15.0, 20.0), (-34.0, 11.0)), far=((29.0, -33.0), (11.0, -42.0), (-11.0, -42.0), (-32.0, -33.0)))], 14, True)
    flat = dict(near=((45.0, 0.0), (27.0, 0.0), (-22.0, 0.0), (-43.0, 0.0)), saddle=(0.0, -10.0))
    m.add("land", draw, [flat, dict(flat, saddle=(0.0, -12.0)), dict(saddle=(0.0, -23.0)), dict(saddle=(0.0, -20.0))], 14, False)
    climb = []
    for i in range(8):                                                 # up its thread: the front legs haul it in, hand over hand
        a, b = wave(i, 8), wave(i, 8, 1, 0.5)
        climb.append(dict(near=((38.0 + 8 * a, -13.0), (23.0 + 8 * b, -11.0), (-10.0 + 3 * a, 9.0), (-26.0 + 3 * b, 4.0)), far=((36.0 + 8 * b, -14.0), (22.0 + 8 * a, -13.0), (-8.0 + 3 * b, -36.0), (-24.0 + 3 * a, -31.0)),
                          saddle=(-2.0, -12.0), bends=(1, 1, 1, 1), farbends=(1, 1, -1, -1), spin=-90.0, by=(0.0, -3.0)))
    m.add("climb", draw, climb, 14, True)
    shy = dict(near=((27.0, 0.0), (17.0, -5.0), (-11.0, -4.0), (-26.0, 0.0)), saddle=(-3.0, -14.0), pitch=12.0, belly=10.0)
    m.add("hurt", draw, [shy, dict(shy, saddle=(-2.0, -15.0), pitch=6.0)], 12, False)
    m.add("hurt_roof", draw, [dict(shy, roof=True), dict(shy, roof=True, saddle=(-2.0, -15.0), pitch=6.0)], 12, False)
    # it turns on its back and its legs close like a hand
    open_ = dict(shy, spin=0.0, about=(0.0, -14.0), by=(0.0, 0.0), sink=0.0)
    shut = dict(near=((16.0, 3.0), (11.0, 6.0), (4.0, 7.0), (-3.0, 5.0)), far=((20.0, 1.0), (14.0, 5.0), (0.0, 6.0), (-7.0, 4.0)), saddle=(0.0, -15.0), pitch=0.0, belly=0.0, bends=(1, 1, -1, -1), spin=180.0, about=(0.0, -14.0), by=(0.0, 1.0), sink=0.0)
    half = dict(shut, near=((30.0, 4.0), (19.0, 8.0), (-8.0, 8.0), (-22.0, 4.0)), far=((25.0, 2.0), (14.0, 7.0), (-3.0, 7.0), (-17.0, 3.0)))
    m.add("poof", draw, keys(9, (0, open_), (3, dict(half, spin=150.0, by=(0.0, -5.0))), (4, half), (7, shut), (8, shut)) + [dict(shut, sink=s) for s in (4, 10, 17, 23)], 13, False)


SHEETS = {"foe_mud": ((128, 116), (62, 108), mud, "mud"), "foe_bone": ((112, 100), (54, 92), bone, "bone"), "foe_spider": ((128, 116), (62, 76), spider, "spider")}


class Maker:
    def __init__(self, name, cell, origin, kit, palette):
        self.sh = Sheet(name, *cell, list(origin))
        self.cell, self.origin, self.kit, self.palette = cell, origin, kit, palette
        self.edge = 1.5 if name == "foe_spider" else 1.0       # it hangs among roots: a stronger pale rim
        self.travel, self.hold = {}, {}

    def add(self, name, draw, poses, fps, loop, travel=0.0, hold=0):
        """hold: the last frames go on for as long as the thing lasts (a warning trembles until the blow)."""
        frames = []
        for p in poses:
            cv = rig.Canvas(self.cell, self.origin)
            getattr(rig, draw[0])(cv, self.kit, *draw[1:], **p)
            frames.append(cv.small(self.palette, self.edge))
        self.sh.add(name, frames, fps, loop)
        if travel:
            self.travel[name] = travel
        if hold:
            self.hold[name] = hold


def write(kits=rig.drawn, folder=None, palette=True, only=""):
    for name, (cell, origin, poses, kit) in SHEETS.items():
        if only and only not in name:
            continue
        m = Maker(name, cell, origin, kits(kit), palette)
        poses(m)
        m.sh.extra = {"travel": m.travel, "hold": m.hold}
        if folder:
            _save_painted(m.sh, folder)
        else:
            m.sh.save()


def _save_painted(sheet, folder):
    """A painted sheet has its own colours: saved without the palette check."""
    import sfart
    was, sfart.check_palette = sfart.check_palette, lambda *_: None
    try:
        sheet.save(folder)
    finally:
        sfart.check_palette = was


def main():
    write()


if __name__ == "__main__":
    main()
