"""The redesign checker: the numbers in docs/teen/redesign/GUIDE.md for a cave or a land, and PASS/FAIL.

    python shadowfall/tools/redesign_check.py                         # every cave and every land
    python shadowfall/tools/redesign_check.py levels/caves/03_blue_lvl_1.txt levels/realm/2_weepingwold.txt
    python shadowfall/tools/redesign_check.py --no-solve FILE         # skip the robot (fast, while you draw)
    python shadowfall/tools/redesign_check.py --md > before.md        # a markdown table

A screen is 30 x 17 squares (one 960 x 540 view). A cave is cut into screens from its top-left corner;
a last strip under half a screen joins the one before it. The route is the shortest way S -> lever -> (s) ->
* -> E through everything that is not rock: iron gates are shut until the lever, one-way doors until the diamond.
Pickups and kinds are judged on the screens the route crosses. "Beatable" is the cave robot (cave_solver.check, the one the editor
and `pixi run test` use). It has no dash, swim or double jump: a cave whose `needs:` lists one of those
and that the robot can't finish says "hand" (play it, or add it to shadowfall/caves/tests/test_cave_robot.gd).
Exit code: 0 when every file passes, 1 when one fails.
"""

import collections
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
    "foes_first": 2,      # most monsters in the first screen (the one with S): it teaches
    "hazard_run": 4,      # widest row of hazards side by side with no ledge, platform or vine in the 5 rows above (the jump is 4)
    "back": 70,           # longest stretch of the route with no shrine (C) within 3 squares: the walk back after a death (20-30 s)
    "guard_foe": 4,       # no monster this near (columns, rows -1..+1) a start, shrine, exit or door
    "guard_hazard": 2,    # no spikes, trap, fire, jet or thorns this near one
    "cells": {"mine": (800, 2000), "stone": (1500, 3200)},     # width x height
    "height": (14, 30),
}
# Tough but fair (docs/teen/redesign/difficulty.md): by how far into the game the cave is (its `land:` line).
# foes: fewest monsters in the cave; foes_screen: most in one screen; wide: the widest hazard run, with or
# without a ledge over it, must be at least this (a jump that needs skill).
TIER = {"emberhold": "first", "weepingwold": "early", "hollowcrown": "early", "drowned_mere": "mid",
        "wintermarch": "mid", "cinder_wastes": "late", "mirefen": "late", "umbral_reach": "late"}
TEEN = {
    "first": {"foes": 2, "foes_screen": 3, "wide": 2},      # Emberhold teaches
    "early": {"foes": 3, "foes_screen": 3, "wide": 3},
    "mid": {"foes": 5, "foes_screen": 4, "wide": 4},
    "late": {"foes": 7, "foes_screen": 5, "wide": 5},
    "castle": {"foes": 8, "foes_screen": 6, "wide": 5},
}
LAND = {
    "bare": 10,           # most bare ground in one screen, %: squares with no prop or feature within 3
    "dress": 6.0,         # fewest things per 100 squares in one screen: props + half the forest (F) and crag (X) squares
    "props": 3.0,         # fewest hand-placed props per 100 squares in one screen (15 on a full screen)
    "kinds": 6,           # fewest different props in one screen
    "own": 50,            # fewest props from the land's own kit, % (Emberhold: the shared village kit)
}
SMALL_SCREEN = 100        # a land's screen with fewer squares than this is not judged

PICKUPS = "$T*s"
FOES = "zkcx"
HAZARDS = "^A!~Jn"
KINDS = {"pickup": PICKUPS, "foe": FOES, "hazard": HAZARDS, "jump": "=-PUoMR", "climb": "HV%",
         "secret": "FBLG<>", "rest": "uC"}
THINGS = "".join(KINDS.values()) + "I"
WALLS = "#IoM%"           # the route can't go through these
NO_ROBOT = {"dash", "swim", "double_jump"}
PLAIN = "GRWIB"           # a land's plain ground: everything else is a feature
OWN_SHARED = {"mine_mouth", "waystone"}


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
    where = {ch: [(r, c) for r, row in enumerate(rows) for c, x in enumerate(row) if x == ch] for ch in "Ss*EKD"}
    where["E"] = where["E"] or where["D"]            # a castle level: the key (K) or the lever, then the door (D)
    where["*"] = where["*"] or where["K"]
    if not where["S"] or not where["E"]:
        return []
    levers = [(r, c) for r, row in enumerate(rows) for c, x in enumerate(row) if x == "L"]
    gates = any("G" in row for row in rows) or bool(where["D"])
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
    folder = os.path.basename(os.path.dirname(os.path.abspath(path)))
    kind = folder if folder in ("stone", "castle") else "mine"
    tier = "castle" if kind == "castle" else TIER.get((settings(text, "land") or [""])[0].replace("the ", "").strip().lower().replace(" ", "_"), "early")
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
    crossed = [s for s in screens if s["cells"] & set(path_cells)] or screens
    hazard_run = max([len(run) for r, row in enumerate(rows) for run in "".join(
        ch if ch in HAZARDS and not any(rows[rr][c] in "=-PUR" for rr in range(max(0, r - 5), r)) else " "
        for c, ch in enumerate(row)).split()] or [0])
    wide = max([len(run) for row in rows for run in "".join(ch if ch in HAZARDS else " " for ch in row).split()] or [0])
    spawn = [(r, c) for r, row in enumerate(rows) for c, ch in enumerate(row) if ch in "SED"]
    safe = spawn + [(r, c) for r, row in enumerate(rows) for c, ch in enumerate(row) if ch == "C"]

    def beside(r, c, letters, reach):
        return any(rows[rr][cc] in letters for rr in range(max(0, r - 1), min(height, r + 2))
                   for cc in range(max(0, c - reach), min(width, c + reach + 1)))
    guard = not any(beside(r, c, FOES, CAVE["guard_foe"]) or beside(r, c, "^A!Jn", CAVE["guard_hazard"]) for r, c in safe)
    flat = all(r + 1 < height and all(rows[r + 1][cc] in caves.SOLIDS + "=" for cc in (c - 1, c, c + 1) if 0 <= cc < width)
               for r, row in enumerate(rows) for c, ch in enumerate(row) if ch in "zk")
    on_floor = all(r + 1 < height and rows[r + 1][c] in caves.SOLIDS + "=" for r, c in spawn)
    m = {
        "file": short(path), "kind": kind, "size": "%dx%d" % (width, height), "cells": width * height,
        "height": height, "screens": len(screens),
        "air": round(max(s["air"] for s in screens)), "empty": round(max(s["empty"] for s in screens)),
        "quiet": longest_without(rows, path_cells, THINGS) if path_cells else None,
        "gap": longest_without(rows, path_cells, PICKUPS) if path_cells else None,
        "pickups": min(s["pickups"] for s in crossed), "kinds": min(s["kinds"] for s in crossed),
        "tier": tier, "foes": sum(body.count(ch) for ch in FOES),
        "foes_screen": max(s["foes"] for s in screens),
        "foes_first": max([s["foes"] for s in screens if s["start"]] or [0]),
        "hazard_run": hazard_run, "wide": wide,
        "back": longest_without(rows, path_cells, "C", 3) if path_cells else None,
        "guard": guard, "flat": flat,
        "spawn": body.count("S") == 1 and body.count("E") + body.count("D") == 1 and on_floor,
        "ore": body.count("*") == 1 or (kind == "castle" and ("K" in body or "L" in body)),
        "beat": beatable(text, time_limit) if solve and kind != "castle" else "-",   # castle levels: pytest plays them (tests/test_castle*.py)
    }
    fails = []
    teen = TEEN[tier]
    most = dict(CAVE, foes_screen=teen["foes_screen"], foes_first=CAVE["foes_first"] + (kind == "castle"))
    for key in ("air", "empty", "quiet", "gap", "foes_screen", "foes_first", "hazard_run", "back"):
        if m[key] is None or m[key] > most[key]:
            fails.append(key)
    for key in ("pickups", "kinds"):
        if m[key] < CAVE[key]:
            fails.append(key)
    fails += [key for key in ("foes", "wide") if m[key] < teen[key]]
    if kind != "castle":
        small, big = CAVE["cells"][kind]
        if not small <= m["cells"] <= big or not CAVE["height"][0] <= height <= CAVE["height"][1]:
            fails.append("size")
    fails += [key for key in ("guard", "flat", "spawn", "ore") if not m[key]]
    if m["beat"] == "no":
        fails.append("beat")
    m["fails"] = fails
    return m


# ---------------------------------------------------------------- lands

def settings(text, key):
    return [line.partition(":")[2].strip() for line in text.splitlines()
            if ":" in line and line.partition(":")[0].strip() == key]


def check_land(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    grid = realm_editor.grid(text)
    props = realm_editor.read_props(text)
    land = (settings(text, "land") or [""])[0]
    at_r, at_c = [int(v) for v in (settings(text, "at") or ["0 0"])[0].split()]
    spots = set()                                    # squares with a prop or a feature on them
    for r, row in enumerate(grid):
        spots.update((r, c) for c, ch in enumerate(row) if ch not in PLAIN + ".")
    spots.update((int(r), int(c)) for _, r, c in props)
    screens = collections.defaultdict(lambda: {"cells": 0, "bare": 0, "scatter": 0, "props": []})
    name = lambda r, c: "%s%d" % ("ABCDEFGHIJ"[(at_c + c) // SCREEN_W], (at_r + r) // SCREEN_H + 1)  # noqa: E731
    for r, row in enumerate(grid):
        for c, ch in enumerate(row):
            if ch == ".":
                continue
            s = screens[name(r, c)]
            s["cells"] += 1
            s["scatter"] += ch in "FX"
            s["bare"] += not any((rr, cc) in spots for rr in range(r - 3, r + 4) for cc in range(c - 3, c + 4))
    for prop, r, c in props:
        r, c = min(max(int(r), 0), len(grid) - 1), min(max(int(c), 0), len(grid[0]) - 1)
        screens[name(r, c)]["props"].append(prop)
    judged = {k: s for k, s in screens.items() if s["cells"] >= SMALL_SCREEN} or dict(screens)
    kit = [p for p, _, _ in props if p not in OWN_SHARED]
    own = [p for p in kit if p.startswith(land + "_")] if land != "emberhold" else \
        [p for p in kit if "_" not in p or p.split("_")[0] in ("cottage", "fallen", "dead", "ruined")]
    worst = lambda key, pick: pick(judged.items(), key=lambda kv: key(kv[1]))  # noqa: E731
    bare = worst(lambda s: s["bare"] / s["cells"], max)
    thin = worst(lambda s: len(s["props"]) / s["cells"], min)
    dress = worst(lambda s: (len(s["props"]) + s["scatter"] / 2) / s["cells"], min)
    kinds = worst(lambda s: len(set(s["props"])), min)
    m = {
        "file": short(path), "screens": len(judged), "props_total": len(props),
        "bare": round(100 * bare[1]["bare"] / bare[1]["cells"]), "bare_at": bare[0],
        "dress": round(100 * (len(dress[1]["props"]) + dress[1]["scatter"] / 2) / dress[1]["cells"], 1),
        "dress_at": dress[0],
        "props": round(100 * len(thin[1]["props"]) / thin[1]["cells"], 1), "props_at": thin[0],
        "kinds": len(set(kinds[1]["props"])), "kinds_at": kinds[0],
        "own": round(100 * len(own) / len(kit)) if kit else 0,
        "painted": "painted" in settings(text, "ground"),
        "missing": len({p for p, _, _ in props if not os.path.exists(os.path.join(realm_editor.PROPS, p + ".json"))}),
    }
    fails = [key for key in ("dress", "props", "kinds", "own") if m[key] < LAND[key]]
    if m["bare"] > LAND["bare"]:
        fails.append("bare")
    if not m["painted"]:
        fails.append("painted")
    if m["missing"]:
        fails.append("missing")
    m["fails"] = fails
    return m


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
    for folder in ("caves", "secret", "shadow", "stone", "castle", "realm"):
        full = os.path.join(ROOT, "levels", folder)
        found += [os.path.join(full, f) for f in sorted(os.listdir(full)) if f.endswith(".txt")]
    return found


CAVE_COLUMNS = [("file", "cave"), ("size", "size"), ("screens", "scr"), ("air", "air%"), ("empty", "empty%"),
                ("quiet", "quiet"), ("gap", "gap"), ("pickups", "pick"), ("kinds", "kinds"),
                ("tier", "tier"), ("foes", "foes"), ("foes_screen", "foes/scr"), ("foes_first", "foes1"),
                ("hazard_run", "haz"), ("wide", "wide"), ("back", "back"), ("guard", "guard"), ("flat", "flat"),
                ("spawn", "S/E"), ("beat", "beat")]
LAND_COLUMNS = [("file", "land"), ("screens", "scr"), ("props_total", "props"), ("bare", "bare%"),
                ("bare_at", "at"), ("dress", "dress/100"), ("dress_at", "at"), ("props", "props/100"), ("props_at", "at"), ("kinds", "kinds"),
                ("kinds_at", "at"), ("own", "own%"), ("painted", "painted"), ("missing", "missing")]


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
    paths = [a for a in args if not a.startswith("--")] or every_file()
    out, results = report(paths, solve="--no-solve" not in flags, md="--md" in flags)
    print("\n".join(out))
    return 1 if any(m["fails"] for m in results) else 0


if __name__ == "__main__":
    sys.exit(main())
