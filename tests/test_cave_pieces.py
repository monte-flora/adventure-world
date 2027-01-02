"""Nothing in a new cave (levels/v3/) floats: every painted piece stands on rock or hangs from it."""
import json
import os

import pytest

ROOT = os.path.join(os.path.dirname(__file__), "..", "levels")
V3 = os.path.join(ROOT, "v3")
SOLID = "#rd*qtBsY"                                  # shadowfall/caves/tiles.gd V3_SOLID
ON_THE_WALL = ("lamp_", "tally", "hook", "rack",     # they are part of the wall behind
               "stair_head", "stump", "rib")        # and these are built into the wall or pillar beside them


def floating(rows, pieces):
    out = []
    for p in pieces:
        name = os.path.basename(p["image"])
        x, y = p["at"]
        if name.startswith(ON_THE_WALL) or p.get("dry"):      # dry: goes on from the piece over it, down to the old bed
            continue
        if "edge" in p or p.get("scroll", 1) != 1:            # not in the cave he walks: close to the camera, or a shape far off in the mist
            continue
        row = rows[int(y)] if 0 <= int(y) < len(rows) else ""
        # its middle, or both its feet when it stands over a small gap
        if not (row[int(x):int(x) + 1] in tuple(SOLID) and any(row[int(x + d):int(x + d) + 1] in tuple(SOLID) for d in (-0.4, 0.4))):
            out.append(f"{name} at {x}, {y}")
    return out


@pytest.mark.parametrize("cave", sorted(f[:-4] for f in os.listdir(V3) if f.endswith(".txt")))
def test_no_piece_floats(cave):
    scene = os.path.join(ROOT, "polish", cave, "scene.json")
    if not os.path.exists(scene):
        pytest.skip("no painted pieces")
    lines = open(os.path.join(V3, cave + ".txt")).read().rstrip("\n").split("\n")
    size, pieces = (json.load(open(scene)).get(k) for k in ("size", "pieces"))
    rows = [r for r in lines if len(r) == size[0]][-size[1]:]
    assert len(rows) == size[1]
    assert floating(rows, pieces) == []


@pytest.mark.parametrize("cave", sorted(f[:-4] for f in os.listdir(V3) if f.endswith(".txt")))
def test_chests_are_few_and_stand_on_rock(cave):
    """Gold comes from a few chests to find (C), not from veins in the rock."""
    lines = open(os.path.join(V3, cave + ".txt")).read().rstrip("\n").split("\n")
    rows = lines[next(i for i, line in enumerate(lines) if line.startswith("####")):]
    chests = [(x, y) for y, row in enumerate(rows) for x, ch in enumerate(row) if ch == "C"]
    assert len(chests) <= (6 if len(rows) * len(rows[0]) > 10000 else 5)      # a maze twice the size has one more
    assert [c for c in chests if rows[c[1] + 1][c[0]] not in SOLID] == []
