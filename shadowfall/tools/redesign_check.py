"""The redesign checker: the numbers in docs/teen/redesign/GUIDE.md for a cave or a land, and PASS/FAIL.

    python shadowfall/tools/redesign_check.py                         # every cave and every land
    python shadowfall/tools/redesign_check.py levels/caves/03_blue_lvl_1.txt levels/realm/2_weepingwold.txt
    python shadowfall/tools/redesign_check.py --no-solve FILE         # skip the robot (fast, while you draw)
    python shadowfall/tools/redesign_check.py --md > before.md        # a markdown table
    python shadowfall/tools/redesign_check.py --walks                 # seconds to walk from home to each main place

A land (overworld v2): its paths are 3 squares wide, little of its open ground is a lane under 3 wide
(between walls, water and props' feet), and no open square is more than 10 s of walking from a thing to
do (a Mine, waystone, house, chest, sign, gate, vent, the Portal). Its screens are 38 x 21 squares.
A cave screen is 30 x 17 squares (one 960 x 540 view). A cave is cut into screens from its top-left corner;
a last strip under half a screen joins the one before it. The route is the shortest way S -> lever -> (s) ->
* -> E through everything that is not rock: iron gates are shut until the lever, one-way doors until the diamond.
Pickups and kinds are judged on the screens the route crosses. "Beatable" is the cave robot (cave_solver.check, the one the editor
and `pixi run test` use). It has no dash, swim or double jump: a cave whose `needs:` lists one of those
and that the robot can't finish says "hand" (play it, or add it to shadowfall/caves/tests/test_cave_robot.gd).
Exit code: 0 when every file passes, 1 when one fails.
"""

import collections
import heapq
import os
import sys

os.environ.setdefault("SDL_VIDEODRIVER", "dummy")
os.environ.setdefault("SDL_AUDIODRIVER", "dummy")
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import cave_files  # noqa: E402
import cave_solver  # noqa: E402
import caves  # noqa: E402
import realm_editor  # noqa: E402

SCREEN_W, SCREEN_H = 30, 17

# ----- the targets (GUIDE.md has the same table; change both together) -----
CAVE = {
    "air": 60,            # most air (.) in one screen, %
    "empty": 10,          # most empty air in one screen, %: air with nothing but air 2 squares round it
    "quiet": 10,          # longest stretch of the route with nothing to do within 2 squares, in squares
    "gap": 20,            # longest stretch of the route with no pickup within 2 squares, in squares
    "pickups": 3,         # fewest pickups ($ T * s) in one screen the route crosses
    "kinds": 3,           # fewest kinds of thing to do in one screen the route crosses (of KINDS)
    "foes_screen": 3,     # most monsters in one screen
    "foes_first": 2,      # most monsters in the first screen (the one with S): it teaches
    "hazard_run": 3,      # widest row of hazards side by side with no ledge, platform or vine in the 5 rows above
    "rest": (35, 65),     # a shrine (C) or spring (u) by the route, this far along it, %
    "cells": {"mine": (800, 2000), "stone": (1500, 3200)},     # width x height
    "height": (14, 30),
}
# Lands (overworld v2, 2026-12-29: room and lanes instead of "more dress"; levels/realm/README.md)
LAND_SCREEN = (38, 21)    # a land's screen (A1 .. F5), in squares: bigger than the 30 x 17 the camera shows
SMALL_LAND = 400          # an island this small (the Shadowgate) is all shore: its pinch is shown, not judged
WALK = 5.5                # the map hero's speed, squares a second (overworld/hero_top.gd WALK)
LAND = {
    "paths": 0,           # most path (R) squares in a lane under 3 squares wide
    "pinch": 5,           # most open ground in a lane under 3 squares wide, % (lands of SMALL_LAND squares or more)
    "reach": 10.0,        # longest walk from any open square to the nearest thing to do, seconds
}

PICKUPS = "$T*s"
FOES = "zkcx"
HAZARDS = "^A!~Jn"
KINDS = {"pickup": PICKUPS, "foe": FOES, "hazard": HAZARDS, "jump": "=-PUoMR", "climb": "HV%",
         "secret": "FBLG<>", "rest": "uC"}
THINGS = "".join(KINDS.values()) + "I"
WALLS = "#IoM%"           # the route can't go through these
NO_ROBOT = {"dash", "swim", "double_jump"}
LAND_BLOCK = "X#W~."      # a land's walls and water: lanes run between these and the props' feet
LAND_TODO = "MSLHT+PCV"   # things to do on the map: Mine, Secret Mine, waystone, house, chest, sign, Portal, castle, vent
LAND_GATES = "YOK"        # ... and the ability gates
LAND_OPEN = "MSPLHT+C"     # squares a prop never blocks (overworld/world_map.gd OPEN)


# ---------------------------------------------------------------- caves

def cave_rows(text):
    rows = [row for row in caves.level_lines(text) if row]
    width = max(len(row) for row in rows)
    return [row.ljust(width, ".") for row in rows]


def cuts(size, step):
    """[(start, end)] strips of `step`; a last strip under half a step joins the one before."""
    edges = list(range(0, size, step)) + [size]
    if len(edges) > 2 and edges[-1] - edges[-2] < step / 2:
        del edges[-2]
    return list(zip(edges, edges[1:]))


def near(rows, r, c, letters, radius):
    for rr in range(max(0, r - radius), min(len(rows), r + radius + 1)):
        if any(ch in letters for ch in rows[rr][max(0, c - radius):c + radius + 1]):
            return True
    return False


def route(rows):
    """The shortest way S -> (s) -> * -> E, as a list of squares ([] if there is none)."""
    where = {ch: [(r, c) for r, row in enumerate(rows) for c, x in enumerate(row) if x == ch] for ch in "Ss*E"}
    if not where["S"] or not where["E"]:
        return []
    levers = [(r, c) for r, row in enumerate(rows) for c, x in enumerate(row) if x == "L"]
    gates = any("G" in row for row in rows)
    at, path = where["S"][0], []
    legs = [(levers if gates else [], WALLS + "G<>"), (where["s"], WALLS + "<>"), (where["*"], WALLS + "<>"),
            (where["E"], WALLS)]
    for goals, walls in legs:
        if not goals:
            continue
        seen, todo, end = {at: None}, collections.deque([at]), None
        while todo:
            cur = todo.popleft()
            if cur in goals:
                end = cur
                break
            r, c = cur
            for nxt in ((r + 1, c), (r - 1, c), (r, c + 1), (r, c - 1)):
                if (0 <= nxt[0] < len(rows) and 0 <= nxt[1] < len(rows[0]) and nxt not in seen
                        and rows[nxt[0]][nxt[1]] not in walls):
                    seen[nxt] = cur
                    todo.append(nxt)
        if end is None:
            return []
        leg = []
        while end is not None:
            leg.append(end)
            end = seen[end]
        path += leg[::-1]
        at = path[-1]
    return path


def longest_without(rows, path, letters, radius=2):
    best = run = 0
    for r, c in path:
        run = 0 if near(rows, r, c, letters, radius) else run + 1
        best = max(best, run)
    return best


def beatable(text, time_limit):
    """"yes", "no" or "hand" (the robot can't, but the cave needs a power the robot doesn't have)."""
    result = cave_solver.check(text, chest_tries=0, time_limit=time_limit)
    goals = [result[k] for k in ("lever", "sun shard", "diamond", "exit") if result.get(k) is not None]
    if goals and all(goals) and result["exit"]:
        return "yes"
    return "hand" if (cave_files.needs_of(text) or set()) & NO_ROBOT else "no"


def check_cave(path, solve=True, time_limit=120):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    rows = cave_rows(text)
    height, width = len(rows), len(rows[0])
    kind = "stone" if os.path.basename(os.path.dirname(os.path.abspath(path))) == "stone" else "mine"
    body = "".join(rows)
    screens = []
    for top, bottom in cuts(height, SCREEN_H):
        for left, right in cuts(width, SCREEN_W):
            cells = [(r, c) for r in range(top, bottom) for c in range(left, right)]
            letters = "".join(rows[r][c] for r, c in cells)
            screens.append({
                "air": 100 * letters.count(".") / len(cells),
                "empty": 100 * sum(not near(rows, r, c, "#" + THINGS + "SE", 2) for r, c in cells
                                   if rows[r][c] == ".") / len(cells),
                "pickups": sum(letters.count(ch) for ch in PICKUPS),
                "foes": sum(letters.count(ch) for ch in FOES),
                "kinds": sum(any(ch in letters for ch in group) for group in KINDS.values()),
                "start": "S" in letters, "cells": set(cells)})
    path_cells = route(rows)
    lo, hi = CAVE["rest"]
    middle = path_cells[len(path_cells) * lo // 100:len(path_cells) * hi // 100 + 1]
    crossed = [s for s in screens if s["cells"] & set(path_cells)] or screens
    hazard_run = max([len(run) for r, row in enumerate(rows) for run in "".join(
        ch if ch in HAZARDS and not any(rows[rr][c] in "=-PUR" for rr in range(max(0, r - 5), r)) else " "
        for c, ch in enumerate(row)).split()] or [0])
    spawn = [(r, c) for r, row in enumerate(rows) for c, ch in enumerate(row) if ch in "SE"]
    on_floor = all(r + 1 < height and rows[r + 1][c] in caves.SOLIDS + "=" for r, c in spawn)
    m = {
        "file": short(path), "kind": kind, "size": "%dx%d" % (width, height), "cells": width * height,
        "height": height, "screens": len(screens),
        "air": round(max(s["air"] for s in screens)), "empty": round(max(s["empty"] for s in screens)),
        "quiet": longest_without(rows, path_cells, THINGS) if path_cells else None,
        "gap": longest_without(rows, path_cells, PICKUPS) if path_cells else None,
        "pickups": min(s["pickups"] for s in crossed), "kinds": min(s["kinds"] for s in crossed),
        "foes_screen": max(s["foes"] for s in screens),
        "foes_first": max([s["foes"] for s in screens if s["start"]] or [0]),
        "hazard_run": hazard_run,
        "rest": any(near(rows, r, c, "uC", 3) for r, c in middle),
        "spawn": body.count("S") == 1 and body.count("E") == 1 and on_floor,
        "ore": body.count("*") == 1,
        "beat": beatable(text, time_limit) if solve else "-",
    }
    fails = []
    for key in ("air", "empty", "quiet", "gap", "foes_screen", "foes_first", "hazard_run"):
        if m[key] is None or m[key] > CAVE[key]:
            fails.append(key)
    for key in ("pickups", "kinds"):
        if m[key] < CAVE[key]:
            fails.append(key)
    small, big = CAVE["cells"][kind]
    if not small <= m["cells"] <= big or not CAVE["height"][0] <= height <= CAVE["height"][1]:
        fails.append("size")
    fails += [key for key in ("rest", "spawn", "ore") if not m[key]]
    if m["beat"] == "no":
        fails.append("beat")
    m["fails"] = fails
    return m


# ---------------------------------------------------------------- lands

def settings(text, key):
    return [line.partition(":")[2].strip() for line in text.splitlines()
            if ":" in line and line.partition(":")[0].strip() == key]


def land_blocked(grid, props):
    """Squares nobody walks on: walls, water, and the squares under a prop's foot (world_map.gd add_prop)."""
    blocked = {(r, c) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch in LAND_BLOCK}
    t = float(realm_editor.TILE)
    for name, row, col in props:
        meta = realm_editor.load_meta(name) or {}
        foot = meta.get("foot") or []
        if len(foot) != 4:
            continue
        x = (col + 0.5) * t + foot[0] - meta["anchor"][0] - 1
        y = (row + 0.5) * t + foot[1] - meta["anchor"][1] - 1
        for r in range(int(y // t), int((y + foot[3] + 2) // t) + 1):
            for c in range(int(x // t), int((x + foot[2] + 2) // t) + 1):
                mid = ((c + 0.5) * t, (r + 0.5) * t)
                if x <= mid[0] < x + foot[2] + 2 and y <= mid[1] < y + foot[3] + 2 and 0 <= r < len(grid) \
                        and 0 <= c < len(grid[0]) and grid[r][c] not in LAND_OPEN:
                    blocked.add((r, c))
    return blocked


def lane_width(grid, blocked, r, c):
    """How wide the lane through an open square is: the shorter of its open runs across and down."""
    def run(dr, dc):
        n = 1
        for sign in (1, -1):
            rr, cc = r + sign * dr, c + sign * dc
            while 0 <= rr < len(grid) and 0 <= cc < len(grid[0]) and (rr, cc) not in blocked:
                n += 1
                rr, cc = rr + sign * dr, cc + sign * dc
        return n
    return min(run(0, 1), run(1, 0))


def walk_from(grid, blocked, starts):
    """{square: squares walked} from the nearest of `starts`, 8 ways (a diagonal is 1.4, never round a corner)."""
    dist = {p: 0.0 for p in starts}
    heap = [(0.0, p) for p in starts]
    heapq.heapify(heap)
    while heap:
        d, (r, c) = heapq.heappop(heap)
        if d > dist[(r, c)]:
            continue
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                q = (r + dr, c + dc)
                if (dr or dc) and 0 <= q[0] < len(grid) and 0 <= q[1] < len(grid[0]) and q not in blocked \
                        and (r + dr, c) not in blocked and (r, c + dc) not in blocked:
                    nd = d + (1.414 if dr and dc else 1.0)
                    if nd < dist.get(q, 1e9):
                        dist[q] = nd
                        heapq.heappush(heap, (nd, q))
    return dist


def check_land(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    grid = realm_editor.grid(text)
    props = realm_editor.read_props(text)
    at_r, at_c = [int(v) for v in (settings(text, "at") or ["0 0"])[0].split()]
    blocked = land_blocked(grid, props)
    gates = set()
    for line in settings(text, "gate"):                  # "Riven Gap 12 63 dash": a rock that opens
        parts = line.split()
        gates.add((int(parts[-3]), int(parts[-2])))
    blocked -= gates
    ground = [(r, c) for r, row in enumerate(grid) for c, ch in enumerate(row) if (r, c) not in blocked]
    thin = [p for p in ground if grid[p[0]][p[1]] not in LAND_GATES and p not in gates
            and lane_width(grid, blocked, p[0], p[1]) < 3]
    todo = [p for p in ground if grid[p[0]][p[1]] in LAND_TODO + LAND_GATES] + sorted(gates)
    dist = walk_from(grid, blocked, todo)
    far = max((p for p in ground if p in dist), key=lambda p: dist[p], default=None)
    name = lambda r, c: "%s%d" % ("ABCDEFGHIJ"[(at_c + c) // LAND_SCREEN[0]], (at_r + r) // LAND_SCREEN[1] + 1)  # noqa: E731
    screens = {name(r, c) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch != "."}
    m = {
        "file": short(path), "size": "%dx%d" % (len(grid[0]), len(grid)), "screens": len(screens),
        "props_total": len(props), "props": round(100 * len(props) / max(1, len(ground)), 1),
        "paths": sum(grid[r][c] == "R" for r, c in thin),
        "pinch": round(100 * len(thin) / max(1, len(ground)), 1),
        "reach": round(dist[far] / WALK, 1) if far else 0.0, "reach_at": name(*far) if far else "",
        "cut_off": sum(p not in dist for p in ground),       # open squares no walk reaches (behind water: swim)
        "painted": "painted" in settings(text, "ground"),
        "missing": len({p for p, _, _ in props if not os.path.exists(os.path.join(realm_editor.PROPS, p + ".json"))}),
    }
    fails = [key for key in ("paths", "pinch", "reach") if m[key] > LAND[key] and (key != "pinch" or len(ground) >= SMALL_LAND)]
    if not m["painted"]:
        fails.append("painted")
    if m["missing"]:
        fails.append("missing")
    m["fails"] = fails
    return m


def realm(folder):
    """The light realm stitched from a folder of land files: (grid, props, {name: (row, col)} of its main places)."""
    cells, props, places = {}, [], {}
    for f in sorted(os.listdir(folder)):
        text = open(os.path.join(folder, f), encoding="utf-8").read() if f.endswith(".txt") and f[0].isdigit() else ""
        if not settings(text, "at") or settings(text, "world"):
            continue
        r0, c0 = [int(v) for v in settings(text, "at")[0].split()]
        land = settings(text, "land")[0]
        for r, row in enumerate(realm_editor.grid(text)):
            for c, ch in enumerate(row):
                if ch != ".":
                    cells[(r0 + r, c0 + c)] = ch
                if ch == "L":
                    places["%s waystone" % land] = (r0 + r, c0 + c)
                if ch == "P":
                    places["the Portal"] = (r0 + r, c0 + c)
        props += [(name, r0 + r, c0 + c) for name, r, c in realm_editor.read_props(text)]
        for key in ("home", "village", "mine", "gate"):
            for line in settings(text, key):
                parts = line.split()
                i = len(parts) - (3 if key == "gate" else 2)
                label = {"home": "home", "mine": os.path.basename(parts[0])[:-4]}.get(key, " ".join(parts[:i]))
                places.setdefault(label if key != "gate" else "%s (gate)" % label, (r0 + int(parts[i]), c0 + int(parts[i + 1])))
    h, w = max(r for r, _ in cells) + 1, max(c for _, c in cells) + 1
    return ["".join(cells.get((r, c), ".") for c in range(w)) for r in range(h)], props, places


def walks(folder):
    """Seconds to walk from home to each main place, with every ability (water is swum), props in the way."""
    grid, props, places = realm(folder)
    blocked = {p for p in land_blocked(grid, props) if grid[p[0]][p[1]] not in "W~."} - set(places.values())
    dist = walk_from(grid, blocked, [places["home"]])
    return {label: round(dist[p] / WALK, 1) if p in dist else None for label, p in places.items() if label != "home"}


# ---------------------------------------------------------------- the report

def short(path):
    path = os.path.abspath(path)
    return os.path.relpath(path, os.path.join(ROOT, "levels")) if path.startswith(ROOT) else path


def is_land(path):
    with open(path, encoding="utf-8") as f:
        return any(line.startswith("land:") and "at:" in text for text in [f.read()] for line in text.splitlines()) \
            and os.path.basename(os.path.dirname(os.path.abspath(path))) == "realm"


def every_file():
    found = []
    for folder in ("caves", "secret", "shadow", "stone", "realm"):
        full = os.path.join(ROOT, "levels", folder)
        found += [os.path.join(full, f) for f in sorted(os.listdir(full)) if f.endswith(".txt")]
    return found


CAVE_COLUMNS = [("file", "cave"), ("size", "size"), ("screens", "scr"), ("air", "air%"), ("empty", "empty%"),
                ("quiet", "quiet"), ("gap", "gap"), ("pickups", "pick"), ("kinds", "kinds"),
                ("foes_screen", "foes/scr"), ("foes_first", "foes1"), ("hazard_run", "haz"),
                ("rest", "rest"), ("spawn", "S/E"), ("beat", "beat")]
LAND_COLUMNS = [("file", "land"), ("size", "size"), ("screens", "scr"), ("props_total", "props"),
                ("props", "props/100"), ("paths", "thin path"), ("pinch", "pinch%"), ("reach", "reach s"),
                ("reach_at", "at"), ("cut_off", "cut off"), ("painted", "painted"), ("missing", "missing")]


def table(results, columns, md):
    def cell(v):
        return {True: "yes", False: "NO", None: "none"}.get(v, str(v)) if isinstance(v, (bool, type(None))) else str(v)
    head = [title for _, title in columns] + ["result", "fails"]
    lines = [[cell(m[key]) for key, _ in columns] + ["FAIL" if m["fails"] else "PASS", " ".join(m["fails"])]
             for m in results]
    if md:
        out = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
        return out + ["| " + " | ".join(line) + " |" for line in lines]
    widths = [max(len(row[i]) for row in [head] + lines) for i in range(len(head))]
    return ["  ".join(v.ljust(w) for v, w in zip(row, widths)).rstrip() for row in [head] + lines]


def report(paths, solve=True, md=False, time_limit=120):
    cave_results, land_results = [], []
    for path in paths:
        if is_land(path):
            land_results.append(check_land(path))
        else:
            cave_results.append(check_cave(path, solve, time_limit))
    out = []
    for results, columns, what in ((cave_results, CAVE_COLUMNS, "caves"), (land_results, LAND_COLUMNS, "lands")):
        if results:
            failed = sum(bool(m["fails"]) for m in results)
            out += table(results, columns, md) + ["", "%s: %d of %d FAIL" % (what, failed, len(results)), ""]
    return out, cave_results + land_results


def main(argv=None):
    args = list(sys.argv[1:] if argv is None else argv)
    flags = {a for a in args if a.startswith("--")}
    if "--walks" in flags:                               # --walks [FOLDER]: home to each main place, in seconds
        for label, secs in sorted(walks(([a for a in args if not a.startswith("--")] or [os.path.join(ROOT, "levels", "realm")])[0]).items(),
                                  key=lambda kv: kv[1] or 0):
            print("%6s s  %s" % (secs, label))
        return 0
    paths = [a for a in args if not a.startswith("--")] or every_file()
    out, results = report(paths, solve="--no-solve" not in flags, md="--md" in flags)
    print("\n".join(out))
    return 1 if any(m["fails"] for m in results) else 0


if __name__ == "__main__":
    sys.exit(main())
