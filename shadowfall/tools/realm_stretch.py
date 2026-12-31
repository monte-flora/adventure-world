"""One-off (2026-12-29): made the realm a tad bigger, 30 x 17 -> 38 x 21 squares per screen (180 x 85 -> 228 x 105).

    python shadowfall/tools/realm_stretch.py            # rewrites levels/realm/*.txt and rules/data/people.json
    python shadowfall/tools/realm_stretch.py --check    # changes nothing: prints the plan and checks it

It is kept as the record of how the map grew: run it ONLY on the old 30 x 17 files (it refuses the new ones).

How: in every screen band it picks 8 columns (4 rows), one in each window of about 4, the most open line
of the window (most grass, path, ice and reeds, least wall; never a `gate:` line), and doubles that line across the
whole realm, so the lands still fit together. In the new line a forest square, a small crag and anything
there is one of (Mine, waystone, house, chest, sign, Portal, vent) becomes open ground: the extra room
is open ground, walls only get longer, never thicker. Paths are then widened to 3 squares. Every
coordinate line (at, home, village, mine, gate, castle, prop) and each person's place moves along.
The Umbral Reach's drawing is rebuilt from the screens it mirrors (C2..E4), as the game does.
Checked here: with each set of abilities, the same Mines, waystones, chests and houses can be reached
as before.
"""

import collections
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REALM = os.path.join(ROOT, "levels", "realm")
PEOPLE = os.path.join(ROOT, "shadowfall", "rules", "data", "people.json")
OLD = (30, 17)                      # columns, rows per screen
ADD = (8, 4)
GRID = (6, 5)
MIRROR = (2, 1, 3, 3)               # the Umbral Reach: screens from column 2, row 1; 3 x 3
PLAIN = "GRIB"                      # open ground
ONE_OF = "MSLHT+PCV"                # never doubled
GATES = "YOK"
FORCED_ROWS = {41}                  # Emberwick: a free row between the street and the cottages above it
CRAG = 6                            # an X group this small is a crag, not a wall
ORDER = ["", "dash", "climb", "pound", "swim", "double_jump", "flare", "truesight"]
GRID_LINE = re.compile(r"^[A-Za-z.#+=~]{2,}$")


def read(path):
    head, rows = [], []
    for line in open(path, encoding="utf-8").read().split("\n"):
        (rows if GRID_LINE.match(line) else head).append(line)
    while head and head[-1] == "":
        head.pop()
    return head, rows


def setting(head, key):
    return [line.split(":", 1)[1].strip() for line in head if line.startswith(key + ":")]


def windows(size, count):
    """`count` windows that cover 0..size-1, as even as they can be."""
    edges = [round(i * size / count) for i in range(count + 1)]
    return [range(a, b) for a, b in zip(edges, edges[1:])]


def pick(lines, banned, per_band, add, forced=()):
    """The lines to double: lines[i] is line i's letters. One per window, the most open one (or a forced one)."""
    out = []
    for band in range(len(lines) // per_band):
        for win in windows(per_band, add):
            def score(i):
                s = lines[band * per_band + i]
                return (sum(ch in PLAIN for ch in s) + 3 * s.count("R") - 4 * s.count("X")
                        - 5 * sum(ch in GATES for ch in s) - 2 * sum(ch in ONE_OF for ch in s))
            ok = [i for i in win if band * per_band + i not in banned]
            must = [i for i in win if band * per_band + i in forced]
            out.append(band * per_band + (must[0] if must else max(ok, key=score)))
    return out


def groups(grid, letter):
    """Each square of `letter` -> the size of its group (4-way)."""
    size, seen = {}, set()
    for r, row in enumerate(grid):
        for c, ch in enumerate(row):
            if ch != letter or (r, c) in seen:
                continue
            todo, group = [(r, c)], []
            seen.add((r, c))
            while todo:
                p = todo.pop()
                group.append(p)
                for q in ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)):
                    if 0 <= q[0] < len(grid) and 0 <= q[1] < len(row) and grid[q[0]][q[1]] == letter and q not in seen:
                        seen.add(q)
                        todo.append(q)
            for p in group:
                size[p] = len(group)
    return size


def ground_near(grid, r, c):
    """The open ground a doubled square turns into: the commonest round the old one (grass if none)."""
    near = collections.Counter(grid[rr][cc] for rr in range(max(r - 1, 0), min(r + 2, len(grid)))
                               for cc in range(max(c - 1, 0), min(c + 2, len(grid[0]))) if grid[rr][cc] in PLAIN)
    near.pop("R", None) if len(near) > 1 else None      # a path only where there is nothing else
    return near.most_common(1)[0][0] if near else "G"


def stretch(grid, rows, cols, gates=()):
    """The bigger grid, and where each old row and column went. `rows`, `cols`: the lines to double."""
    crag = groups(grid, "X")
    new_r = [r + sum(d < r for d in rows) for r in range(len(grid) + 1)]
    new_c = [c + sum(d < c for d in cols) for c in range(len(grid[0]) + 1)]
    out = []
    for r, row in enumerate(grid):
        for copy_r in ([False, True] if r in rows else [False]):
            line = []
            for c, ch in enumerate(row):
                for copy_c in ([False, True] if c in cols else [False]):
                    if (copy_r or copy_c) and (ch in ONE_OF or ch == "F" or (ch == "X" and crag[(r, c)] <= CRAG
                                                                             and (r, c) not in gates)):
                        line.append(ground_near(grid, r, c))
                    else:
                        line.append(ch)
            out.append(line)
    return out, new_r, new_c


def widen_paths(grid, keep=()):
    """Every path (R) at least 3 squares wide: a thin run takes the grass, reeds or forest beside it."""
    def run(r, c, dr, dc):
        n = 1
        for sign in (1, -1):
            rr, cc = r + sign * dr, c + sign * dc
            while 0 <= rr < len(grid) and 0 <= cc < len(grid[0]) and grid[rr][cc] == "R":
                n += 1
                rr, cc = rr + sign * dr, cc + sign * dc
        return n
    for _ in range(2):
        take = set()
        for r, row in enumerate(grid):
            for c, ch in enumerate(row):
                if ch != "R":
                    continue
                across, down = run(r, c, 0, 1), run(r, c, 1, 0)
                if min(across, down) >= 3 or max(across, down) < 3:
                    continue
                dr, dc = (1, 0) if down < across else (0, 1)
                for sign in (-1, 1):                         # the first free side: above or left, else below or right
                    rr, cc = r, c
                    while 0 <= rr < len(grid) and 0 <= cc < len(grid[0]) and grid[rr][cc] == "R":
                        rr, cc = rr + sign * dr, cc + sign * dc
                    if 0 <= rr < len(grid) and 0 <= cc < len(grid[0]) and grid[rr][cc] in "GBF" and (rr, cc) not in keep:
                        take.add((rr, cc))
                        break
        for r, c in take:
            grid[r][c] = "R"
    for r, row in enumerate(grid):                           # no grass hole left inside a path
        for c, ch in enumerate(row):
            if ch in "GBF" and (r, c) not in keep and 0 < c < len(row) - 1 and 0 < r < len(grid) - 1 and (
                    row[c - 1] + row[c + 1] == "RR" or grid[r - 1][c] + grid[r + 1][c] == "RR"):
                row[c] = "R"


def walk(grid, gates, have):
    """Squares you can reach from the home (the first H) with these abilities: the game's rules, no props."""
    need = {"Y": "climb", "K": "flare", "O": "pound"}
    def ok(p):
        ch = grid[p[0]][p[1]]
        if p in gates:
            return gates[p] in have
        if ch in "X#":
            return False
        if ch in need:
            return need[ch] in have
        return "swim" in have if ch in "W~.=" else True
    start = next((r, c) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch == "H")
    seen, todo = {start}, [start]
    while todo:
        p = todo.pop()
        for q in ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)):
            if 0 <= q[0] < len(grid) and 0 <= q[1] < len(grid[0]) and q not in seen and ok(q):
                seen.add(q)
                todo.append(q)
    return seen


def fmt(v):
    return ("%g" % v) if v != int(v) else str(int(v))


def main(argv=None):
    check_only = "--check" in (argv if argv is not None else sys.argv[1:])
    files = sorted(glob.glob(os.path.join(REALM, "*.txt")))
    lands = [(f,) + read(f) for f in files]
    light = [l for l in lands if not setting(l[1], "world")]
    W, H = OLD[0] * GRID[0], OLD[1] * GRID[1]
    if max(int(setting(h, "at")[0].split()[1]) + len(rows[0]) for _, h, rows in light) != W:
        print("These files are not the old 30 x 17 realm: nothing done.")
        return 1
    grid = [["."] * W for _ in range(H)]
    owner, gates = {}, {}
    for f, head, rows in light:
        r0, c0 = [int(v) for v in setting(head, "at")[0].split()]
        for r, row in enumerate(rows):
            for c, ch in enumerate(row):
                if ch != ".":
                    grid[r0 + r][c0 + c] = ch
                    owner[(r0 + r, c0 + c)] = f
        for line in setting(head, "gate"):
            parts = line.split()
            gates[(r0 + int(parts[-3]), c0 + int(parts[-2]))] = parts[-1]
    cols = pick(["".join(row[c] for row in grid) for c in range(W)], {c for _, c in gates}, OLD[0], ADD[0])
    rows_ = pick(["".join(row) for row in grid], {r for r, _ in gates}, OLD[1], ADD[1], FORCED_ROWS)
    big, new_r, new_c = stretch(grid, rows_, cols, gates)
    big_gates = {(new_r[r], new_c[c]): need for (r, c), need in gates.items()}
    one_of = {(new_r[r], new_c[c]) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch in ONE_OF + GATES}
    widen_paths(big, one_of)
    print("doubled columns: %s\ndoubled rows: %s" % (cols, rows_))
    print("%d x %d -> %d x %d squares" % (W, H, len(big[0]), len(big)))

    # the same places open with the same abilities, before and after
    bad = 0
    for i in range(len(ORDER)):
        have = set(ORDER[1:i + 1])
        was, now = walk(grid, gates, have), walk(big, big_gates, have)
        for r, row in enumerate(grid):
            for c, ch in enumerate(row):
                if ch in ONE_OF and ((r, c) in was) != ((new_r[r], new_c[c]) in now):
                    bad += 1
                    print("NOT THE SAME with %s: %s at %d %d" % (sorted(have), ch, r, c))
    for letter in ONE_OF + GATES:
        was, now = sum(row.count(letter) for row in grid), sum(row.count(letter) for row in big)
        if letter in ONE_OF and was != now:
            bad += 1
            print("NOT THE SAME: %d %s, now %d" % (was, letter, now))
    print("reach check: %s" % ("FAILED" if bad else "same places with every set of abilities"))
    if bad or check_only:
        return 1 if bad else 0

    def move(r, c):                     # an old realm row and column (may have decimals) -> the new ones
        return new_r[int(r)] + (r - int(r)), new_c[int(c)] + (c - int(c))

    for f, head, rows in lands:
        r0, c0 = [int(v) for v in setting(head, "at")[0].split()]
        R0, C0 = new_r[r0], new_c[c0]
        mirror = bool(setting(head, "world"))
        if mirror:                      # the Umbral Reach: the game draws the screens it mirrors, so the file does too
            fc, fr, nc, nr = MIRROR
            sw, sh = OLD[0] + ADD[0], OLD[1] + ADD[1]
            cut = [row[fc * sw:(fc + nc) * sw] for row in big[fr * sh:(fr + nr) * sh]]
            body, mines = [], []
            for r, row in enumerate(cut):
                line = []
                for c, ch in enumerate(row):
                    if ch == "M":
                        mines.append((r, c))
                        ch = "M" if len(mines) <= 3 else "G"
                    line.append("W" if ch == "." else ch)
                body.append(line)
            portal = next((r, c) for r, row in enumerate(cut) for c, ch in enumerate(row) if ch == "P")
            mines = sorted(mines[:3], key=lambda m: ((m[1] - portal[1]) ** 2 + (m[0] - portal[0]) ** 2, m[0], m[1]))
        else:
            h, w = len(rows), len(rows[0])
            body = [[big[R][C] if owner.get(old) == f else "." for C, old in
                     ((C, (r, c)) for c in range(c0, c0 + w) for C in range(new_c[c], new_c[c + 1]))]
                    for r in range(r0, r0 + h) for R in range(new_r[r], new_r[r + 1])]
        out, mine_i = [], 0
        for line in head:
            key, _, val = line.partition(":")
            parts = val.split()
            if key == "at":
                line = "at: %d %d" % (R0, C0)
            elif key in ("home", "village", "mine", "castle", "prop", "gate"):
                i = len(parts) - (3 if key == "gate" else 2)
                r, c = move(r0 + float(parts[i]), c0 + float(parts[i + 1]))
                if mirror and key == "mine":
                    r, c = mines[mine_i][0] + R0, mines[mine_i][1] + C0
                    mine_i += 1
                parts[i], parts[i + 1] = fmt(r - R0), fmt(c - C0)
                line = "%s: %s" % (key, " ".join(parts))
            elif key == "painted_screen":       # a 30 x 17 painting no longer fits its screen (painted/realm_screen.gd still can)
                continue
            out.append(line)
        if mirror:
            cr, cc = [int(v) for v in setting(out, "castle")[0].split()[1:]]
            body[cr][cc] = "C"
        with open(f, "w", encoding="utf-8") as fh:
            fh.write("\n".join(out + ["".join(row) for row in body]) + "\n")
        print("%s: %d x %d" % (os.path.basename(f), len(body[0]), len(body)))

    people = json.load(open(PEOPLE, encoding="utf-8"))
    at = {setting(h, "land")[0]: [int(v) for v in setting(h, "at")[0].split()] for _, h, _ in light}
    for p in people["people"]:
        pl = p.get("place", {})
        if pl.get("land") in at:
            r0, c0 = at[pl["land"]]
            r, c = move(r0 + pl.get("row", 0), c0 + pl.get("col", 0))
            pl["row"], pl["col"] = int(r - new_r[r0]), int(c - new_c[c0])
    with open(PEOPLE, "w", encoding="utf-8") as fh:
        fh.write(json.dumps(people, indent=1, ensure_ascii=False) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
