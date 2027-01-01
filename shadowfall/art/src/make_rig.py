"""The Hero's sheets from the rig (hero_rig.py): every pose of every move, as numbers.
  hero_big    84 px, `format: 3` caves          hero_small  56 px, the older caves and the throne room
  hero_map    52 px, the realm map
Beside the usual JSON each sheet says where things are, in its own pixels from the feet (x forward, y down):
"travel" (pixels he moves in one frame of a stride, so his feet don't slide), "lantern", "feet", "blade", "head", and
"lip" (where the edge he pulls himself up onto is, frame by frame)."""
import math

import hero_rig as rig
from sfart import Sheet

G = 1.0 / 84.0


def wave(i, n, k=1.0, off=0.0):
    return math.sin((i / n + off) * math.tau * k)


def up(x, y, pitch):
    """A lifted foot, said by its ankle: the shin goes there, the boot turns with it (90: toes down, more: sole up)."""
    a = rig.turn((-6.0, -rig.FOOT), pitch)
    return x - 6.0 - a[0], y - a[1], pitch


# x, lift, pitch of one foot over a stride. The first steps stand on the ground and go back evenly: that is the travel.
# Then the shin swings up behind him, the whole boot in sight, and through under the hip.
RUN = ((13, 0, 0), (-2, 0, 0), (-17, 0, 28), up(-16, -13, 74), up(-22, -19, 112), up(-13, -18, 88), up(7, -13, 20), (18, -4, -12))
RUN_TRAVEL = 15.0
WALK = ((12, 0, -8), (4, 0, 0), (-4, 0, 0), (-12, 0, 24), up(-18, -10, 62), up(-11, -12, 56), up(3, -10, 18), (12, -3, -12))
WALK_TRAVEL = 8.0
MAP_WALK = ((13, 0, -6), (0, 0, 0), (-13, 0, 24), up(-20, -9, 60), up(-15, -12, 66), up(-4, -11, 38), up(7, -8, 8), (14, -2, -10))
MAP_TRAVEL = 13.0               # on the map he covers 5.5 squares a second: a longer step than the cave's slow walk


def stride(gait, i):
    return gait[i % 8], gait[(i + 4) % 8]


def foot(f, dx=0.0):
    return (f[0] + dx, f[1], f[2])


def idle():
    return [dict(hip=(0, -30.5 + b), near=(-5, 0, 0), far=(4, 0, 0), arm=(-6 - b * 2, 10), off=(8, 22), cloak=(-5, -7 - w, -8 - w, -6 - 2 * w), swing=w * 1.5,
                 head=b * 1.5) for b, w in ((0, -1), (0.5, 0), (1.0, 1), (0.5, 0.5))]


def run():
    out = []
    for i in range(8):
        n, f = stride(RUN, i)
        a = -math.cos((i + 0.5) / 8 * math.tau) * 46
        b = -a
        out.append(dict(hip=(0, (-27.5, -26.0, -28.5, -31.0)[i % 4]), lean=13, head=-6, near=n, far=f, arm=(a - 8, a + 62 + max(0, a) * 0.5),
                        off=(b - 8, b + 62 + max(0, b) * 0.5), swing=-14 + 14 * wave(i, 8, 2),
                        cloak=(-28, -44 + 5 * wave(i, 8, 1), -54 + 9 * wave(i, 8, 1, -0.15), -58 + 13 * wave(i, 8, 1, -0.3))))
    return out


def walk(gait=WALK, **more):
    out = []
    for i in range(8):
        n, f = stride(gait, i)
        a = -math.cos(i / 8 * math.tau) * 26
        p = dict(hip=(0, (-28.6, -29.0, -29.8, -30.2)[i % 4]), lean=5, head=-2, near=n, far=f, arm=(a - 4, a + 16 + max(0, a) * 0.4), off=(-a - 2, -a + 18 + max(0, -a) * 0.4),
                 swing=8 * wave(i, 8, 2), cloak=(-10, -16 + 3 * wave(i, 8, 1), -21 + 6 * wave(i, 8, 1, -0.15), -22 + 9 * wave(i, 8, 1, -0.3)))
        p.update({k: (v(i) if callable(v) else v) for k, v in more.items()})
        out.append(p)
    return out


# the slash, 10 pictures: two of wind-up (the blade high over his shoulder), five that sweep it down across the whole front
# of him (one a tick), three to come back. Near arm (upper, forearm), the blade's angle (180 up, 90 forward, 0 down) and how
# long we see it: low down it points partly away from us.
CUT = (((60, 150), 172, 38), ((128, 162), 214, 38), ((138, 142), 160, 38), ((108, 108), 106, 38), ((76, 76), 62, 38), ((50, 48), 34, 35), ((34, 30), 16, 25),
       ((30, 28), 14, 24), ((14, 34), 38, 33), ((4, 40), 64, 38))
# UP: from low beside his leg, up the front and over his head
RISE = (((0, 20), 20, 32), ((-28, -8), -22, 33), ((30, 40), 36, 36), ((78, 82), 88, 38), ((116, 120), 132, 38), ((146, 150), 168, 38), ((160, 166), 192, 38), ((158, 168), 194, 38), ((124, 152), 170, 38),
        ((66, 112), 130, 38))
# hips x, y, lean, and how far the shoulders are turned
LUNGE = ((-2, -30, -3, -2), (-4, -29.5, -6, -3), (0, -28.5, 0, 1), (6, -26.5, 10, 6), (9, -24.5, 17, 9), (10, -23.5, 22, 11), (10, -23, 24, 12), (9, -23.5, 22, 11), (6, -27, 13, 6), (2, -29.5, 5, 1))
NEAR = ((-8, 0, 0), (-12, 0, 0), (-12, 0, 8), (-12, 0, 20), (-12, 0, 30), (-12, 0, 34), (-12, 0, 36), (-12, 0, 34), (-9, 0, 20), (-6, 0, 6))
FAR = ((8, -1, -4), (7, -5, -10), (16, -4, -12), (25, 0, -6), (27, 0, 0), (27, 0, 0), (27, 0, 0), (26, 0, 0), (17, -1, 0), (9, 0, 0))
# the cloak hangs behind the move: it wraps forward in the wind-up, then streams out and swings through after the cut
TAIL = ((-6, -4, 0, 4), (-2, 4, 10, 16), (-10, -8, -2, 6), (-24, -34, -34, -28), (-34, -54, -64, -64), (-38, -62, -78, -86), (-38, -60, -78, -92), (-34, -52, -66, -80), (-22, -34, -44, -52), (-10, -16, -22, -26))
OFF = ((30, 70), (62, 92), (40, 66), (6, 34), (-26, 2), (-44, -16), (-52, -26), (-48, -22), (-24, 4), (0, 18))
FIRST = (LUNGE, NEAR, FAR, TAIL, OFF)
# the second slash, when he strikes again at once: a rising one. From a low coil, the blade back by his boot, he steps through on
# the other leg and rips it up across the whole front of him; he ends tall, leaning back, the blade high before him.
BACK = (((18, 34), 16, 28), ((-34, -14), -40, 32), ((28, 46), 20, 31), ((52, 60), 62, 38), ((84, 90), 104, 38), ((112, 118), 142, 38), ((128, 138), 170, 38), ((130, 140), 174, 38), ((96, 120), 150, 38),
        ((50, 80), 110, 36))
SECOND = (((4, -27, 14, 8), (2, -23.5, 20, 11), (6, -23, 18, 8), (12, -23.5, 15, 6), (16, -25.5, 9, 4), (16, -27.5, 0, 1), (15, -28.5, -7, 0), (13, -29, -7, 0), (5, -30.5, -3, 0), (2, -30.5, 0, 0)),
          ((0, 0, 0), (4, -2, -6), (16, -4, -12), (28, 0, -6), (31, 0, 0), (31, 0, 0), (31, 0, 0), (29, 0, 0), (16, -1, 0), (4, 0, 0)),
          ((4, 0, 0), (-3, 0, 8), (-8, 0, 16), (-11, 0, 24), (-12, 0, 30), (-12, 0, 34), (-12, 0, 36), (-12, 0, 34), (-7, 0, 18), (0, 0, 4)),
          ((-14, -20, -26, -30), (-24, -34, -40, -42), (-32, -48, -58, -62), (-34, -56, -72, -78), (-30, -54, -76, -88), (-24, -46, -70, -88), (-18, -36, -58, -78), (-14, -28, -46, -62), (-10, -18, -26, -34),
           (-7, -12, -16, -18)),
          ((12, 30), (44, 74), (24, 54), (-4, 22), (-30, -8), (-46, -24), (-54, -32), (-50, -28), (-26, 0), (0, 16)))


def swing(table, gold, air=False, up=False, body=FIRST):
    lunge, near, far, tail, off = body
    out = []
    for i, (arm, ang, long) in enumerate(table):
        x, y, lean, twist = lunge[i]
        p = dict(hip=(x, y), lean=lean, twist=twist, near=near[i], far=far[i], sword=ang, long=long, gold=gold, arm=arm, off=off[i], cloak=tail[i], swing=-lean * 1.4)
        if up:
            p.update(lean=(4, 10, 6, 0, -5, -8, -9, -8, -4, 0)[i], hip=(x * 0.5, y))
        if air:
            p.update(hip=(x, -33), near=(-9, -7, 48), far=(9, -11, 8), lean=lean * 0.8, cloak=tuple(c - k for c, k in zip(tail[i], (12, 20, 26, 30))))
        out.append(p)
    return out


def pogo(gold):
    return [dict(hip=(-2, -37 + d), lean=16, head=8, near=(-11, -15, 55), far=(10, -21, 20), sword=2, gold=gold, arm={"hand": (9, -19 + d), "bend": -1},
                 off={"hand": (10, -23 + d), "bend": -1}, cloak=(-40, -80 - 8 * d, -105, -115 + 10 * d), swing=-20) for d in (0, 1)]


def side_moves(wall):
    m = {"idle": (idle(), 4, True), "run": (run(), 14, True), "walk": (walk(), 13, True)}
    m["jump"] = ([dict(hip=(0, -34), lean=6, near=(-9, -2, 50), far=(6, -13, 12), arm=(-35, 10), off=(60, 120), cloak=(-8, -10, -8, -4), swing=-6),
                  dict(hip=(0, -32), lean=9, near=(-6, -9, 40), far=(9, -14, 6), arm=(-20, 40), off=(50, 105), cloak=(-18, -28, -34, -36), swing=6),
                  dict(hip=(0, -32), lean=5, near=(-7, -6, 36), far=(9, -10, 0), arm=(-42, 5), off=(62, 100), cloak=(-32, -58, -74, -84), swing=16)], 10, False)
    m["fall"] = ([dict(hip=(0, -33), lean=2 + k, near=(-8, -4, 34), far=(8, -7, 4), arm=(-62 - 6 * k, -30), off=(82 + 6 * k, 125), cloak=(-55, -100 - 6 * k, -128, -138 + 14 * k),
                       swing=22 - 6 * k) for k in (0, 1)], 8, True)
    m["land"] = ([dict(hip=(-3, -18), lean=34, head=4, near=up(-23, -8, 88), far=(8, 0, 0), arm={"hand": (13, -4), "bend": -1}, off=(20, 70), cloak=(-30, -34, -48, -70), swing=20),
                  dict(hip=(-1, -24), lean=18, near=(-7, 0, 0), far=(6, 0, 0), arm=(-10, 30), off=(12, 50), cloak=(-14, -16, -20, -26), swing=-8)], 12, False)
    # a jump under a low roof: knees up under him, the lower the roof the smaller
    m["tuck"] = ([dict(hip=(-4, -27), lean=20, head=0, near=up(-19, -11, 82), far=(8, -5, 4), arm=(-30, 15), off=(45, 105), cloak=(-22, -34, -44, -50), swing=0),
                  dict(hip=(-6, -20), lean=34, head=0, near=up(-22, -9, 92), far=(7, -3, 4), arm=(-20, 35), off=(35, 95), cloak=(-34, -44, -54, -60), swing=-10),
                  dict(hip=(-9, -13), lean=54, head=-8, near=up(-29, -6, 98), far=(7, -1, 4), arm=(5, 60), off=(25, 85), cloak=(-52, -58, -64, -66), swing=-30, headoff=(-2, 0))], 8, True)
    for gold in (False, True):
        tag = "_sunfang" if gold else ""
        m["attack" + tag] = (swing(CUT, gold), 36, False)
        m["attack_up" + tag] = (swing(RISE, gold, up=True), 36, False)
        m["air_attack" + tag] = (swing(CUT, gold, air=True), 36, False)
        m["attack_2" + tag] = (swing(BACK, gold, body=SECOND), 36, False)
        m["air_attack_2" + tag] = (swing(BACK, gold, air=True, body=SECOND), 36, False)
        m["pogo" + tag] = (pogo(gold), 12, True)
    m["wall_slide"] = ([dict(hip=(wall - 17, -32 + k * 0.6), lean=3, head=-4, near=(wall - 3, -3, -38), far=(wall - 1, -15, -46), arm={"hand": (wall - 1, -56 + k * 0.6), "bend": -1},
                             off={"hand": (wall, -76), "bend": -1}, cloak=(-14, -30 - 4 * k, -42, -50 + 8 * k), swing=8 - 6 * k) for k in (0, 1)], 6, True)
    m["dash"] = ([dict(hip=(-2 + k, -24), lean=46, head=-22, near=up(-26, -13, 102), far=(15, -4 + k, -6), arm=(-66, -40), off=(-52, -26),
                       cloak=(-66, -80 + 4 * k, -88 - 4 * k, -86 + 6 * k), swing=-55) for k in range(3)], 14, False)
    # under water, lying level (the game turns him the way he swims): both arms reach, pull down and back to the hips, and slip forward again
    pull = ((94, 92), (92, 90), (72, 48), (36, 6), (-8, -40), (-58, -78), (-34, 40), (46, 96))
    m["swim"] = ([dict(hip=(-12, -22 + 1.2 * wave(i, 8, 1, 0.1)), lean=78, head=-44, near=(-50, -21 + 5 * wave(i, 8, 2), 165), far=(-50, -21 - 5 * wave(i, 8, 2), 165), arm=(u, f),
                       off=(u - 9, f - 9), cloak=(-74, -84 + 5 * wave(i, 8), -88, -86 - 7 * wave(i, 8)), swing=-60 + 6 * wave(i, 8)) for i, (u, f) in enumerate(pull)], 11, True)
    m["tread"] = ([dict(hip=(-2, -31), lean=8, head=-8, near=(-6 + 6 * wave(i, 8), -5 - 3 * wave(i, 8, 1, 0.25), 40), far=(5 - 6 * wave(i, 8), -5 + 3 * wave(i, 8, 1, 0.25), 25),
                        arm=(48 + 22 * wave(i, 8), 88 + 12 * wave(i, 8, 1, -0.1)), off=(52 - 22 * wave(i, 8), 92 - 12 * wave(i, 8, 1, -0.1)),
                        cloak=(-20, -36, -50 + 8 * wave(i, 8), -56 - 8 * wave(i, 8)), swing=10 * wave(i, 8)) for i in range(8)], 9, True)
    raise_at = [((14, -40), -8), ((21, -56), 6), ((25, -79), 0)]
    m["lantern_raise"] = ([dict(near=(-5, 0, 0), far=(4, 0, 0), arm=(-6, 10), off={"hand": h, "bend": -1}, lamp="far", swing=s, head=-3 * j, cloak=(-5, -7, -8, -6))
                           for j, (h, s) in enumerate(raise_at)], 10, False)
    m["raise_walk"] = (walk(off={"hand": (25, -79), "bend": -1}, lamp="far", swing=lambda i: 5 * wave(i, 8, 2), head=-6), 13, True)
    # a round stone: leaning into it with both hands, and backing off with it, his weight on his heels
    m["shove"] = (walk(hip=lambda i: (-7, (-25.5, -26.0, -26.8, -27.0)[i % 4]), lean=30, head=-22, arm={"hand": (17, -19), "bend": -1}, off={"hand": (18, -25), "bend": -1},
                       cloak=lambda i: (-22, -28 + 2 * wave(i, 8), -32 + 4 * wave(i, 8), -34 + 5 * wave(i, 8))), 13, True)
    back = walk(hip=lambda i: (-13, (-24.5, -25.0, -26.0, -26.2)[i % 4]), lean=-13, head=8, arm={"hand": (17, -21), "bend": 1}, off={"hand": (18, -26), "bend": 1},
                cloak=lambda i: (-4, 2 * wave(i, 8), 3 + 3 * wave(i, 8), 5 + 4 * wave(i, 8)))
    m["drag"] = (back[::-1], 13, True)
    c = []
    for i in range(8):
        step = lambda o: (5 * math.cos((i / 8 + o) * math.tau), -3.0 * max(0.0, -math.sin((i / 8 + o) * math.tau)))
        (ax, ay), (bx, by) = step(0), step(0.5)
        c.append(dict(hip=(-13, -16 - 0.5 * abs(wave(i, 8))), lean=77, head=-36, near=(-40 + bx, -5 + by * 0.5, 165), far=(-39 + ax, -5 + ay * 0.5, 165), arm={"hand": (15 + ax, -2.5 + ay), "bend": -1},
                      off={"hand": (19 + bx, -2.5 + by), "bend": -1}, cloak=(-62, -66, -58 + 2 * wave(i, 8), -50), swing=-68 + 5 * wave(i, 8, 2), sheath=False, headoff=(0, -2)))
    m["crawl"] = (c, 10, True)
    ouch = dict(hip=(-2, -29.5), lean=-20, head=-8, near=(-4, 0, 0), far=(14, -7, -24), arm=(-70, -45), off=(95, 130), cloak=(12, 2, -8, -14), swing=24)
    m["hurt"] = ([dict(ouch, white=True), ouch], 12, False)
    down = dict(near=(-29, -5, 165), far=(-26, -5, 165))
    m["death"] = ([ouch, dict(hip=(-2, -17), lean=6, head=14, arm=(0, 12), off=(6, 20), cloak=(-20, -26, -40, -60), **down), dict(hip=(-2, -17), lean=26, head=24, arm=(6, 10), off=(14, 22), cloak=(-30, -34, -48, -66), **down),
                   dict(hip=(-3, -14), lean=56, head=18, arm={"hand": (18, -3)}, off={"hand": (24, -3)}, cloak=(-50, -52, -58, -70), swing=-40, **down)]
                  + [dict(hip=(-12, -11 + 0.5 * k), lean=86, head=-4, near=(-50, -6, 170), far=(-49, -8, 170), arm=(84, 88), off=(96, 92), cloak=(-82, -84, -84, -80), swing=-88, sheath=False,
                          headoff=(0, 2)) for k in (0, 1)], 8, False)
    # the hanging root: both fists over his head on it (x 0), arms long, legs behind or ahead of the swing
    m["hang"] = ([dict(hip=(-5 + k * 1.5, -28), lean=k * 5, head=-4, near=(-9 - k * 5, -abs(k), 40), far=(-1 - k * 6, -3 - abs(k), 30), arm={"hand": (0, -83), "bend": 1}, off={"hand": (0.5, -89), "bend": 1},
                       cloak=(-6 - k * 7, -10 - k * 12, -12 - k * 15, -12 - k * 17), swing=-k * 10) for k in (-2, -1, 0, 1, 2)], 8, True)
    # going under: he folds forward from the top, arms together ahead of him, and kicks up his legs
    m["dive"] = ([dict(hip=(-6, -34), lean=30, head=-6, near=(-14, -7, 60), far=(4, -7, 20), arm=(118, 112), off=(108, 104), cloak=(-30, -44, -52, -56), swing=-16),
                  dict(hip=(-9, -33), lean=58, head=-20, near=(-34, -13, 110), far=(-22, -8, 80), arm=(108, 102), off=(98, 94), cloak=(-54, -64, -72, -76), swing=-36),
                  dict(hip=(-12, -28), lean=82, head=-34, near=(-48, -25, 150), far=(-46, -18, 145), arm=(96, 92), off=(88, 86), cloak=(-74, -82, -86, -84), swing=-56)], 18, False)
    return m


# the pull-up: a pose and where the lip's edge is in it. Fists on the lip until he stands over it.
LIP = ((12, -86), (12, -77), (12, -62), (12, -46), (8, -28), (-7, 0), (-13, 0), (-15, 0))
PULL = [dict(hip=(-6, -34), lean=1, head=-14, near=(5, -3, 18), far=(8, -12, -20), off={"hand": (17, -88), "bend": -1}, arm={"hand": (14, -87), "bend": -1}, cloak=(-4, -3, -2, 0)),
        dict(hip=(-6, -35), lean=2, head=-12, near=(7, -14, -10), far=(6, -4, 20), off={"hand": (17, -79), "bend": -1}, arm={"hand": (14, -78), "bend": -1}, cloak=(-6, -5, -6, -6), swing=6),
        dict(hip=(-5, -33), lean=7, head=-6, near=(4, -5, 24), far=(8, -15, -10), off={"hand": (18, -64), "bend": -1}, arm={"hand": (15, -63), "bend": -1}, cloak=(-8, -8, -10, -12), swing=-6),
        dict(hip=(-5, -32), lean=20, head=-4, near=(1, -7, 24), far=(4, -18, 10), off={"hand": (22, -48), "bend": -1}, arm={"hand": (17, -47), "bend": -1}, cloak=(-14, -14, -18, -22), swing=-14),
        dict(hip=(-2, -36), lean=44, head=-14, near=(-10, -9, 40), far=(13, -28, 0), off={"hand": (28, -30), "bend": -1}, arm={"hand": (18, -30), "bend": -1}, cloak=(-30, -28, -26, -26), swing=-30),
        dict(hip=(-3, -19), lean=44, head=-12, near=up(-22, -8, 88), far=(9, 0, 0), off={"hand": (22, -3), "bend": -1}, arm={"hand": (14, -3), "bend": -1}, cloak=(-34, -36, -44, -54), swing=-10),
        dict(hip=(-1, -25), lean=20, near=(-6, 0, 10), far=(6, 0, 0), arm=(-2, 34), off=(10, 40), cloak=(-16, -20, -26, -30), swing=8),
        dict(hip=(0, -30), lean=3, near=(-5, 0, 0), far=(4, 0, 0), arm=(-6, 10), off=(8, 22), cloak=(-7, -10, -12, -12), swing=3)]


def between(poses):
    """The poses with one more half-way between each two."""
    def mid(a, b):
        if isinstance(a, dict) and isinstance(b, dict):
            return {k: mid(a.get(k, b.get(k)), b.get(k, a.get(k))) for k in {**a, **b}}
        if isinstance(a, tuple) and isinstance(b, tuple):
            return tuple(mid(x, y) for x, y in zip(a, b))
        return (a + b) / 2 if isinstance(a, (int, float)) and isinstance(b, (int, float)) else b
    out = [poses[0]]
    for a, b in zip(poses, poses[1:]):
        out += [mid(a, b), b]
    return out


CLIMB_TRAVEL = 5.0
GRIP = (-88, -83, -78, -73, -76, -81, -86, -90)       # a fist: holds on for four frames while he rises past it, then reaches
RUNG = (-16, -11, -6, -1, -4, -9, -14, -18)            # the other side's boot, the same
SIDE_TRAVEL = 3.0


def climb():
    out = []
    for i in range(8):
        l, r = i, (i + 4) % 8
        out.append(dict(hip=(1.2 * wave(i, 8, 1, 0.12), -34), hands=((-12, GRIP[l]), (12, GRIP[r])), feet=((-11, RUNG[r]), (11, RUNG[l])), climb=True, lamp="belt",
                        tilt=3 * wave(i, 8, 1, 0.12), sway=3 * wave(i, 8, 1, -0.1), swing=7 * wave(i, 8, 1, -0.2), wide=0.64))
    return out


def climb_side():
    out = []
    reach = (4.5, 1.5, -1.5, -4.5, -3, 0, 3, 5)               # hold for four frames, then the next hold
    for i in range(8):
        a, b = reach[i], reach[(i + 4) % 8]
        up = lambda k: -3 if k % 8 > 3 else 0
        out.append(dict(hip=(0, -33 - 0.6 * abs(wave(i, 8))), hands=((-11 + a, -80 + up(i)), (11 + b, -80 + up(i + 4))), feet=((-9 + b, -6 + up(i + 4)), (9 + a, -6 + up(i))), climb=True, lamp="belt",
                        tilt=2 * wave(i, 8), sway=3 * wave(i, 8, 1, -0.2), swing=8 * wave(i, 8, 2), wide=0.64))
    return out


def record(extra, name, infos, s):
    r = lambda p: [round(p[0] * s, 1), round(p[1] * s, 1)]
    for key, get in (("lantern", lambda f: r(f["lamp"])), ("feet", lambda f: [r(q) for q in f["feet"]]), ("head", lambda f: [round(v * s, 1) for v in f["head"]])):
        extra.setdefault(key, {})[name] = [get(f) for f in infos]
    if infos and "blade" in infos[0]:
        extra.setdefault("blade", {})[name] = [[r(q) for q in f["blade"]] for f in infos]


class Maker:
    def __init__(self, name, cell, origin, height, kits, palette):
        self.sh = Sheet(name, *cell, origin=list(origin))
        self.sh.checked = palette
        self.cell, self.origin, self.s, self.palette = cell, origin, height * G, palette
        self.kit = kits(self.s * rig.SS)
        self.extra = {"height": height, "travel": {}, "lantern": {}, "feet": {}, "head": {}, "blade": {}}

    def add(self, name, view, poses, fps, loop):
        cells, infos = [], []
        for p in poses:
            p = dict(p)
            white = p.pop("white", False)
            cv = rig.Canvas(self.cell, self.origin, self.s)
            infos.append(view(cv, self.kit, **p))
            cells.append(cv.small(self.palette, white))
        self.sh.add(name, cells, fps, loop)
        record(self.extra, name, infos, self.s)

    def travel(self, **units):
        for k, u in units.items():
            self.extra["travel"][k] = round(u * self.s, 2)


def cave_sheet(name, cell, origin, height, wall, kits, palette):
    m = Maker(name, cell, origin, height, kits, palette)
    for a, (poses, fps, loop) in side_moves(wall / (height * G)).items():
        m.add(a, rig.side, poses, fps, loop)
    m.add("mantle", rig.side, between(PULL), 36, False)
    m.add("climb", rig.back, climb(), 12, True)
    m.add("climb_side", rig.back, climb_side(), 12, True)
    m.travel(run=RUN_TRAVEL, walk=WALK_TRAVEL, raise_walk=WALK_TRAVEL, shove=WALK_TRAVEL, drag=WALK_TRAVEL, climb=CLIMB_TRAVEL, climb_side=SIDE_TRAVEL, crawl=5.0)
    m.extra["lip"] = [[round(x * m.s, 1), round(y * m.s, 1)] for x, y in between(LIP)]
    return m


# ---------------------------------------------------------------- the realm map

NEARER = (5, 0.5, -4, -8, -10, -7, -1, 4)            # a boot going down the screen: on the ground for three, then swung through
LIFT = (0, 0, 0, 2, 6, 7, 4, 1)
HELD = {"off": {"hand": (22, -44), "bend": -1}, "lamp": "far"}
MAP_CELL, MAP_ORIGIN = (112, 96), (56, 73)
# toward us: high over his sword shoulder (the left of the picture), out to that side, low across the whole front of him and
# up on the other side. Away from us: from low at his right, out and high over the ground ahead, down to his left. Fist, blade, length seen.
MAP_STEP = (((-14, -50), 176, 38), ((-19, -72), 158, 38), ((-31, -72), 222, 38), ((-38, -52), 272, 38), ((-29, -35), 316, 38), ((-5, -27), 362, 38), ((15, -32), 410, 38), ((16, -33), 416, 38), ((2, -31), 392, 35),
            ((-8, -32), 350, 30))
MAP_AWAY = (((21, -40), 84, 38), ((23, -36), 46, 36), ((32, -48), 84, 38), ((29, -64), 118, 38), ((20, -76), 150, 38), ((8, -82), 186, 38), ((-3, -80), 226, 38), ((-3, -79), 230, 38), ((10, -76), 196, 38),
            ((19, -54), 150, 38))


def map_swings(gold):
    """The slash seen from the front, from behind and from the side."""
    d, u = [], []
    for i in range(10):
        hand, ang, long = MAP_STEP[i]
        d.append(dict(hip=((1, 2, 0, -1, -1, 1, 2, 2, 1, 0)[i], (-30, -30.5, -29.5, -28, -26.5, -25.5, -25.5, -26, -28, -30)[i]), feet=((-6, (0, -1, 2, 5, 6, 6, 6, 6, 4, 1)[i]), (5.5, -1)), arm={"hand": hand, "bend": -1},
                      sword_at=ang, long=long, gold=gold, sway=(4, 8, 6, 0, -8, -14, -18, -16, -8, -2)[i], tilt=(3, 6, 1, -5, -6, 0, 6, 6, 3, 1)[i], swing=(-4, -8, -4, 4, 10, 14, 12, 6, 0, -2)[i]))
        hand, ang, long = MAP_AWAY[i]
        u.append(dict(hip=((-1, -2, 0, 1, 1, 0, -1, -1, 0, 0)[i], (-30, -29, -29, -30, -30.5, -30.5, -30, -30, -30, -30)[i]), feet=((-5.5, 1), (6, (0, 1, -1, -4, -5, -5, -5, -5, -3, -1)[i])), hands=(None, hand),
                      sword_at=ang, long=long, gold=gold, sway=(-1, -2, -1, 0, 2, 4, 5, 4, 2, 1)[i], tilt=(2, 5, 3, 0, -3, -6, -7, -6, -3, 0)[i], swing=(3, 6, 3, -4, -9, -12, -10, -5, 0, 1)[i]))
    return [(rig.front, d), (rig.back, u), (rig.side, [dict(p, **HELD) for p in swing(CUT, gold)])]


def map_sheet(kits, palette):
    m = Maker("hero_map", MAP_CELL, MAP_ORIGIN, 52, kits, palette)
    breathe = ((0, -1), (0.5, 0), (1.0, 1), (0.5, 0.5))
    feet = ((-4.6, 0), (4.6, 1.0))
    m.add("idle_down", rig.front, [dict(hip=(0, -30.5 + b), feet=feet, sway=w * 1.5, swing=w * 2, arm=(-6 - b, 4)) for b, w in breathe], 4, True)
    m.add("idle_up", rig.back, [dict(hip=(0, -30.5 + b), sway=w * 0.8, swing=w * 2) for b, w in breathe], 4, True)
    m.add("idle_side", rig.side, [dict(p, **HELD) for p in idle()], 4, True)
    down, up = [], []
    for i in range(8):
        a, b = i, (i + 4) % 8
        bob = (0.0, 1.4, 0.0, -1.6)[i % 4]
        s = wave(i, 8, 1, 0.1)
        arm = -math.cos(i / 8 * math.tau) * 20
        down.append(dict(hip=(-1.0 * s, -30 + bob), feet=((-4.6, NEARER[a] - LIFT[a]), (4.6, NEARER[b] - LIFT[b])), arm=(-8 + arm * 0.5, 6 + arm), sway=4 * wave(i, 8, 1, -0.1), tilt=-1.8 * s,
                         swing=9 * wave(i, 8, 2)))
        up.append(dict(hip=(-1.0 * s, -30 + bob), feet=((-5.4, -NEARER[a] - LIFT[a] + 1), (5.4, -NEARER[b] - LIFT[b] + 1)), sway=4 * wave(i, 8, 1, -0.1), tilt=-1.8 * s, swing=9 * wave(i, 8, 2)))
    m.add("walk_down", rig.front, down, 12, True)
    m.add("walk_up", rig.back, up, 12, True)
    m.add("walk_side", rig.side, [dict(p, **HELD) for p in walk(MAP_WALK, lean=3, head=-1, hip=lambda i: (0, (-28.2, -29.2, -28.2, -29.4)[i % 4]),
                                                                    cloak=lambda i: (-6, -9 + 2 * wave(i, 8), -12 + 4 * wave(i, 8, 1, -0.15), -12 + 6 * wave(i, 8, 1, -0.3)))], 12, True)
    for gold in (False, True):
        tag = "_sunfang" if gold else ""
        for way, (view, poses) in zip(("down", "up", "side"), map_swings(gold)):
            m.add("attack_" + way + tag, view, poses, 36, False)
    ball = dict(hip=(-9, -20), lean=86, head=22, headoff=(-13, -4), near=(4, -8, 30), far=(8, -10, 20), arm={"hand": (10, -10), "bend": -1}, off={"hand": (13, -12), "bend": -1},
                cloak=(-78, -60, -10, 40), sheath=False, swing=-60)
    for d in ("down", "up", "side"):
        m.add("roll_" + d, rig.side, [dict(ball, roll=(-90 if d == "up" else 90) * k) for k in range(4)], 20, False)
    m.add("hurt", rig.front, [dict(tilt=-9, white=True, feet=feet), dict(tilt=-9, feet=feet, arm=(-50, -30), sway=8)], 12, False)
    m.add("lantern_raise", rig.front, [dict(feet=feet, lamp=(0, -y)) for y in (6, 18, 34)], 10, False)
    m.travel(walk_down=16.0, walk_up=16.0, walk_side=MAP_TRAVEL)
    return m


def write(kits=rig.drawn, folder=None, palette=True):
    for m in (cave_sheet("hero_big", (176, 144), (88, 118), 84, 12.0, kits, palette), cave_sheet("hero_small", (120, 96), (60, 78), 56, 10.0, kits, palette), map_sheet(kits, palette)):
        m.sh.extra = m.extra
        m.sh.save(*([folder] if folder else []))


def main():
    write()


if __name__ == "__main__":
    main()
