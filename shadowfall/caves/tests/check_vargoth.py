"""Vargoth: every dodge replayed against the hero's v3 movement (FEEL_3 in caves/hero_side.gd), 60 fps.
Units: squares (32 px) and frames. x is the column (2.0 = west wall face), heights are over the arena floor.
Run: python3 check_vargoth.py   (prints how many frames each dodge has to spare; exits 1 if one has none)"""
import math, os, sys
DT = 1 / 60
RUN, RUN_F, AIR = 6.5, 8, 0.6
G, V0 = 2 * 2.8 / 0.35 ** 2, 2 * 2.8 / 0.35      # 45.71, 16.0
FALL, APEX, APEX_V, MAXF = 1.8, 0.7, 2.5, 22.0
BW, BH = 0.75, 1.3125                             # body 24 x 42 px
HAND = BH / 2 + (BH / 2 - 3 / 32)                 # feet to the top hand point of _holds(): 1.22
CLIMB_UP = 3.5
SWING, HITSTOP = (3, 5, 9), 4
RAISE = 8 + 12; LOWER = 6; ROOT_OPEN = 30; SAG = 54
REACT = 15                                        # a careful person: 250 ms

# ---- the arena (section 3) ----
WALL_W, LINE, POST = 2.0, 5.0, 23.0
W_CAP, W_ROOTS, W_WAIT, ROOT_BOTTOM = 6.5, (7.0, 9.0), 8.0, 1.0
E_CAP, E_LOW, E_HIGH, E_WAIT = 11.5, (15.0, 17.0), (13.0, 15.0), 15.4
ROOST = (11.5, 3.5)
# ---- Vargoth (section 4) ----
C_TELL, C_SPEED, C_ACCEL_F, C_OVER, STOP_MIN = 66, 11.0, 6, 3.0, 5.0
C_FRONT, C_REAR, C_HIGH, C_SPENT, C_FAR = 3.0, 1.5, 3.0, 104, 16.5
TRUNK = 2.0
S_TELL, S_ACTIVE, S_REC, S_NEAR, S_FAR, S_HIGH, S_RANGE = 40, 10, 30, 1.0, 5.0, 1.6, 5.5
B_TELL, B_ACTIVE, B_HALF, B_HIGH, B_SPENT = 54, 30, 2.0, 1.75, 50
FLOCK_W, FLOCK_H, FLOCK_V, FLOCK_LONG = 2.0, 1.375, 10.0, 8.0
HP, DAMAGE = 36, (2, 3, 4, 5, 7)
bad = []
HALL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../levels/v3/guardian_1_vargoth.txt")
rows = [l for l in open(HALL).read().split("\n\n", 1)[1].split("\n") if l]
FLOOR = max(i for i, l in enumerate(rows) if "S" in l) + 1


def cells(ch):
    return [(c, r) for r, l in enumerate(rows) for c, x in enumerate(l) if x == ch]


def check_arena():
    assert len(rows) == 17 and all(len(l) == 30 for l in rows), "30 x 17"
    assert set("".join(rows)) <= set(".#SE^-HRr!w,dLNuT$*zkcxq_tOBsgbG"), "letters"
    free = [c for c, x in enumerate(rows[FLOOR - 1]) if x != "#"]
    inner = [c for c in free if c >= 2]
    assert inner == list(range(2, 26)) and all(x == "#" for x in rows[FLOOR]), "a flat floor 24 wide, no pits"
    assert all(rows[r][c] != "#" for r in range(3, FLOOR) for c in list(range(2, 9)) + list(range(13, 26))), "10 free over the floor"
    assert all(rows[r][c] != "#" for r in range(9, FLOOR) for c in range(9, 13)), "4 free under the rib"
    caps = sorted(c + 0.5 for c, r in cells("g"))
    assert caps == [W_CAP, E_CAP], caps
    hs = cells("H"); assert (min(c for c, _ in hs), max(c for c, _ in hs) + 1) == W_ROOTS and FLOOR - max(r for _, r in hs) - 1 == ROOT_BOTTOM
    br = cells("-")
    low = [c for c, r in br if FLOOR - r == 2]; high = [c for c, r in br if FLOOR - r == 4]
    assert (min(low), max(low) + 1) == E_LOW and (min(high), max(high) + 1) == E_HIGH, br
    (bc, brow), = cells("b"); assert (bc + 0.5, FLOOR - brow - 0.5) == ROOST
    (gc, _), = cells("G"); assert gc + 0.0 == POST
    assert WALL_W == 2.0 and POST + TRUNK <= 26
    print("arena file: 30 x 17, floor 24 wide and flat, 10 free high (4 under the rib); every position matches this script")


def jump(h0=0.0, steer=0.0, land=None):
    """(frame, feet height, x moved) of a held jump from h0; land = [(top, x0, x1)] one-way tops (x from take-off)."""
    y, vy, x, vx, out = h0, V0, 0.0, 0.0, []
    for f in range(1, 200):
        g = FALL if vy < 0 else (APEX if abs(vy) < APEX_V else 1.0)
        vy = max(-MAXF, vy - G * g * DT)
        acc = RUN / (RUN_F / 60) * AIR * DT
        vx += max(-acc, min(acc, steer * RUN - vx))
        ny = y + vy * DT
        x += vx * DT
        tops = [0.0] + [t for (t, a, b) in (land or []) if a - BW / 2 < x < b + BW / 2]
        hit = [t for t in tops if vy < 0 and y >= t - 1e-9 and ny <= t]
        if hit:
            out.append((f, max(hit), x)); return out
        y = ny
        out.append((f, y, x))
    return out


def over_h(h, h0=0.0):
    fa = [f for f, y, _ in jump(h0) if y > h]
    return (fa[0], fa[-1], len(fa)) if fa else (0, 0, 0)


def run_frames(dist):
    x, v, f = 0.0, 0.0, 0
    while x < dist - 1e-9:
        v = min(RUN, v + RUN / (RUN_F / 60) * DT); x += v * DT; f += 1
    return f


def fall_frames(h):
    y, vy, f = h, 0.0, 0
    while y > 0:
        vy = max(-MAXF, vy - G * FALL * DT); y += vy * DT; f += 1
    return f


def charge(lock_x, from_x=POST):
    stop = max(STOP_MIN, lock_x - C_OVER)
    pos, v, out = from_x, 0.0, []
    while pos > stop + 1e-6:
        v = min(C_SPEED, v + C_SPEED / C_ACCEL_F)
        if pos - stop < 1.0:
            v = max(3.0, C_SPEED * (pos - stop))       # the skid
        pos = max(stop, pos - v * DT)
        out.append(pos)
    return out, stop


def reaches(path, x):
    """First frame after the lock that his hurt box is over a hero standing at x (None: never)."""
    return next((i + 1 for i, p in enumerate(path) if p - C_FRONT < x + BW / 2 and p + C_REAR > x - BW / 2), None)


def lit(stop, cap):                                   # nearest point of his trunk (1.5 up) to the cap (0.5 up)
    return math.hypot(max(0.0, abs(cap - stop) - TRUNK), 1.0)


# roots: jump with UP held; the hands catch when they reach the lowest root square; then climb
grab = next(f for f, y, _ in jump() if y + HAND >= ROOT_BOTTOM)
gy = next(y for f, y, _ in jump() if f == grab)
ROOTS_UP = grab + math.ceil((C_HIGH + 0.1 - gy) / CLIMB_UP * 60)
up1 = jump(0.0, land=[(2.0, -9, 9)])[-1][0]
j2 = jump(2.0, steer=-1.0, land=[(4.0, -2.4, -0.4)])
TURN = 4
SAFE2 = up1 + TURN + over_h(C_HIGH, 2.0)[0]           # frames from leaving the floor until the feet are over 3 for good
ON_HIGH = up1 + TURN + j2[-1][0]

check_arena()
print("== the hero (replayed) ==")
j = jump()
print(f"full jump: {max(y for _, y, _ in j):.2f} high, {j[-1][0]} f (caves_v3.md: 2.69, 38)")
for h in (S_HIGH, B_HIGH, 0.656 + FLOCK_H / 2):
    a, b, n = over_h(h); print(f"  feet over {h:.2f}: frames {a}..{b} ({n} f)")
print(f"roots: hands catch at frame {grab} (feet {gy:.2f} up), feet over {C_HIGH} at frame {ROOTS_UP}")
print(f"brackets: floor to low {up1} f; low to high {j2[-1][0]} f (lands {-j2[-1][2]:.2f} sq west, at {j2[-1][1]}); "
      f"feet over {C_HIGH} for good from frame {SAFE2}; standing on the high one at {ON_HIGH}")
if j2[-1][1] != 4.0: bad.append("the second jump does not land on the high bracket")

print("\n== 1. the rush (charge) ==  warning", C_TELL, "f, then", C_SPEED, "sq/s")
for name, x, cap, up, kind in (("west (roots)", W_WAIT, W_CAP, ROOTS_UP, "r"), ("east (brackets)", E_WAIT, E_CAP, SAFE2, "b")):
    path, stop = charge(x)
    hit, done = reaches(path, x), len(path)
    latest = C_TELL + hit - up - 1
    earliest = 0 if kind == "r" else max(0, C_TELL + done - (ON_HIGH + SAG + fall_frames(4.0) - fall_frames(C_HIGH)))
    d = lit(stop, cap)
    print(f"{name}: wait at x={x}. He stops at {stop:.1f} (tail {stop + TRUNK:.1f}), {d:.2f} sq from the cap (reach 3.0)."
          f" Antlers reach you {hit} f after the lock, he has stopped at {done} f.")
    print(f"   leave the floor at frame {earliest}..{latest} of the warning: {latest - earliest + 1} f; after a {REACT} f reaction: {latest - max(earliest, REACT) + 1} f")
    if d > 3.0: bad.append(name + ": he stops in the dark")
    if latest - max(earliest, REACT) + 1 < 20: bad.append(name + ": window under 20 f")
    drop = fall_frames(C_HIGH + 0.1 if kind == "r" else 4.0)
    t, hits = max(ROOT_OPEN, drop + 6 + SWING[0]), 0
    while t <= C_SPENT:
        hits += 1; t += sum(SWING) + HITSTOP
    print(f"   opening: spent {C_SPENT} f, open from {ROOT_OPEN}; drop {drop} f + 6 f step: {hits} hits (robot), {hits - 1} (a person)")
    lan = RAISE + ROOT_OPEN + LOWER + SWING[0]
    print(f"   no cap lit, lantern only: first hit at frame {lan} of {C_SPENT}: {1 + (C_SPENT - lan) // (sum(SWING) + HITSTOP)} hit (robot)")

print("   from every floor spot where he will rush (x 5.0..16.5): frames spare with no reaction time")
worst = (999, 0)
row = []
for x10 in range(int(LINE * 10), int(C_FAR * 10) + 1, 5):
    x = x10 / 10
    best = -999
    # west roots
    d = 0.0 if W_ROOTS[0] + 0.2 <= x <= W_ROOTS[1] - 0.2 else min(abs(x - W_ROOTS[0] - 0.2), abs(x - W_ROOTS[1] + 0.2))
    gx = min(max(x, W_ROOTS[0] + 0.2), W_ROOTS[1] - 0.2)
    need = run_frames(d) + ROOTS_UP
    gone = min(need, C_TELL)                           # he locks on where you are when the warning ends
    lockx = gx if run_frames(d) <= C_TELL else x + (gx - x) * C_TELL / run_frames(d)
    h = reaches(charge(lockx)[0], gx)
    best = max(best, C_TELL + (h or 999) - need)
    # east brackets
    d = 0.0 if E_LOW[0] <= x <= E_LOW[1] else min(abs(x - E_LOW[0] - 0.2), abs(x - E_LOW[1] + 0.2))
    gx = min(max(x, E_LOW[0] + 0.2), E_LOW[1] - 0.2)
    need = run_frames(d) + SAFE2
    lockx = gx if run_frames(d) <= C_TELL else x + (gx - x) * C_TELL / run_frames(d)
    h = reaches(charge(lockx)[0], gx)
    best = max(best, C_TELL + (h or 999) - need)
    row.append(f"{x:4.1f}:{best:3d}")
    worst = min(worst, (best, x))
for i in range(0, len(row), 9): print("   " + "  ".join(row[i:i + 9]))
print(f"   smallest: {worst[0]} f at x={worst[1]}")
if worst[0] < REACT + 5: bad.append("a floor spot with no time to dodge the rush")

print("\n== 2. the antler sweep ==  warning", S_TELL, "f, active", S_ACTIVE, "f, low (", S_HIGH, "sq )")
a, b, n = over_h(S_HIGH)
lo, hi = S_TELL + S_ACTIVE - b, S_TELL + 1 - a
print(f"jump: press at frame {lo}..{hi} of the warning ({hi - lo + 1} f)")
if hi - lo + 1 < 12: bad.append("sweep jump window")
for x in (POST - S_FAR + 0.3, POST - 3.5, POST - TRUNK - 0.4):
    d = x + BW / 2 - (POST - S_FAR)
    print(f"walk out from x={x:.1f}: {d:.2f} sq = {run_frames(d)} f of {S_TELL} (+{LOWER} f if the lantern is up)")
print(f"lantern in its recovery: needs {RAISE + ROOT_OPEN} f, he gives {S_REC}: no hit, and he is not 'spent' (by design)")

print("\n== 3. the bramble (phase 2) ==  warning", B_TELL, "f, stands", B_ACTIVE, "f,", 2 * B_HALF, "sq wide,", B_HIGH, "high")
d = B_HALF + BW / 2
print(f"run out: {d:.2f} sq = {run_frames(d)} f; to react: {B_TELL - run_frames(d)} f; if a swing was just begun ({sum(SWING)} f): {B_TELL - run_frames(d) - sum(SWING)} f")
clear = grab + max(0, math.ceil((B_HIGH + 0.1 - gy) / CLIMB_UP * 60))
print(f"roots (west): hands catch at frame {grab}, feet over {B_HIGH} at frame {clear}: press by frame {B_TELL - clear} of the warning")
if B_TELL - clear < REACT + 3: bad.append("bramble, up the roots")
print(f"low bracket (east): on it {up1} f after the press, 2.0 > {B_HIGH}; it tips {SAG} f after you land: press at frame {max(0, B_TELL + B_ACTIVE - SAG - up1)}..{B_TELL - up1} of the warning")
a, b, n = over_h(B_HIGH)
print(f"a jump alone: feet over {B_HIGH} for {n} f, thorns stand {B_ACTIVE} f: {'enough' if n >= B_ACTIVE else 'not enough (by design: move, do not hop)'}")
if B_TELL - run_frames(d) < REACT + 3: bad.append("bramble run-out")
drop = fall_frames(C_HIGH + 0.1)
t, hits = max(B_ACTIVE, B_ACTIVE - 0 + 0, drop + 6 + SWING[0]), 0
t = max(B_ACTIVE + 0, drop + 6 + SWING[0]); t = max(t, ROOT_OPEN)
while t <= B_ACTIVE + B_SPENT:
    hits += 1; t += sum(SWING) + HITSTOP
print(f"opening after it: he is spent {B_ACTIVE + B_SPENT} f from the stamp, open from {ROOT_OPEN}, thorns down at {B_ACTIVE}: {hits} hits (robot), {max(1, hits - 1)} (a person)")

print("\n== 4. the bats (his bellow: twice in the fight) ==")
top = 0.656 + FLOCK_H / 2
a, b, n = over_h(top)
passing = math.ceil((FLOCK_W + BW) / FLOCK_V * 60)
print(f"flock top {top:.2f}; {passing} f to pass you; feet over it {n} f: jump window {n - passing + 1} f. No heart either way.")
print(f"or hang on the west roots (climbers are not thrown), or stand west of x={ROOST[0] - 7.0:.1f} (they then fly from the roost, 8 sq: to x={ROOST[0] - 1.5 - FLOCK_LONG:.1f})")

print("\n== light ==")
dy = ROOST[1] - 0.656; r = math.sqrt(16 - dy * dy)
c = math.sqrt(16 - (0.656 - 0.5) ** 2)
print(f"a raised lantern wakes the roost from x={ROOST[0] - r:.2f} to {ROOST[0] + r:.2f}; it lights the east cap from {E_CAP - c:.2f} to {E_CAP + c:.2f}")
print(f"so the east cap is lit safely from x={ROOST[0] + r:.2f}..{E_CAP + c:.2f} ({E_CAP + c - ROOST[0] - r:.2f} sq) or {E_CAP - c:.2f}..{ROOST[0] - r:.2f}")
print(f"west cap: lit from x={W_CAP - c:.2f}..{W_CAP + c:.2f}; no bats from {W_CAP - c:.2f}..{ROOST[0] - r:.2f}; both caps with one raise from {E_CAP - c:.2f}..{ROOST[0] - r:.2f}")
print(f"at his post his trunk is {lit(POST, E_CAP):.2f} sq from the east cap (over 3.0: never lit there)")
print(f"stops that a burning cap lights: west cap, he stops at x<={W_CAP + TRUNK + math.sqrt(8):.2f}; east cap, {E_CAP - TRUNK - math.sqrt(8):.2f}..{E_CAP + TRUNK + math.sqrt(8):.2f} (you stood {C_OVER} east of that)")

print("\n== how long (the rise 4 s, the bellow 5 s, the end 14 s are included) ==")
for tier, dmg in enumerate(DAMAGE):
    hits = math.ceil(HP / dmg); h1 = math.ceil(HP / 2 / dmg); h2 = hits - h1
    def secs(x, per1, per2):
        path, stop = charge(x)
        c1 = (POST - stop) / 4.0 * 60 + 24 + 40 + C_TELL + len(path) + C_SPENT
        c2 = (POST - stop) / 5.0 * 60 + 24 + 24 + C_TELL + len(path) + C_SPENT + B_TELL + B_ACTIVE + B_SPENT
        n1, n2 = math.ceil(h1 / per1), math.ceil(h2 / per2)
        return (n1 * c1 + n2 * c2) / 60 + 4 + 5 + 14, n1 + n2
    a, b, c = secs(E_WAIT, 3, 5), secs(W_WAIT, 2, 3), secs(W_WAIT, 1.5, 2)
    print(f"tier {tier} (damage {dmg}): {hits} hits ({h1}+{h2}). robot at the east site {a[0]:.0f} s ({a[1]} rushes); "
          f"careful at the west site {b[0]:.0f} s ({b[1]}); slow {c[0]:.0f} s ({c[1]})")
print("\nFAILED: " + "; ".join(bad) if bad else "\nall dodges hold")
sys.exit(1 if bad else 0)
