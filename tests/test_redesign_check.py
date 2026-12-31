"""
The redesign checker (shadowfall/tools/redesign_check.py): the numbers in docs/teen/redesign/GUIDE.md.
A full little cave passes, an empty one fails on the right numbers, and every cave and land in the
game can be measured (without the robot: test_beatable_caves.py already sends it in).
"""

import os
import sys

from helpers import ok

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "shadowfall", "tools"))
import redesign_check  # noqa: E402

FULL = ["#" * 60,
        "#" + "." * 58 + "#",
        "#" + "..$...$...==..$...$...==..$...u...==..$...$...==..$...$..." + "#",
        "#" + ".===..===....===..===....===..===....===..===....===..===." + "#",
        "#" + "..##" * 14 + "..#",
        "#" + "..$...$...==..$...$...==..$...$...==..$...$...==..$...$..." + "#",
        "#" + ".===..===....===..===....===..===....===..===....===..===." + "#",
        "#" + "..##" * 14 + "..#",
        "#" + "..$...$...==..$...$...==..$...$...==..$...$...==..$...$..." + "#",
        "#" + ".===..===....===..===....===..===....===..===....===..===." + "#",
        "#" + "..##" * 14 + "..#",
        "#" + "..$...$...==..$...$...==..$...$...==..$...$...==..$...$..." + "#",
        "#" + ".===..===....===..===....===..===....===..===....===..===." + "#",
        "#" + "." * 58 + "#",
        "#" + "S.$..^.$.z..$..H.$..^..$..T.$.u.$..^..$.z..$..^..$.T..*.E." + "#",
        "#" * 60]


def save(tmp_path, rows, name="cave.txt"):
    path = tmp_path / name
    path.write_text("theme: stone\nneeds: none\n" + "\n".join(rows) + "\n", encoding="utf-8")
    return str(path)


def test_a_full_cave_passes(tmp_path):
    m = redesign_check.check_cave(save(tmp_path, FULL), time_limit=60)
    ok(m["fails"] == [], m)
    ok(m["beat"] == "yes" and m["rest"] and m["screens"] == 2, m)


def test_an_empty_cave_fails_on_air_and_pickups(tmp_path):
    rows = ["#" * 60] + ["#" + "." * 58 + "#"] * 13 + ["#S" + "." * 54 + "*E.#", "#" * 60]
    m = redesign_check.check_cave(save(tmp_path, rows), solve=False)
    for key in ("air", "empty", "quiet", "gap", "pickups", "kinds", "rest"):
        ok(key in m["fails"], "%s should fail: %s" % (key, m))


def test_a_cave_the_robot_cannot_beat_fails(tmp_path):
    rows = ["#" * 40] + ["#" + "." * 38 + "#"] * 4 + ["#" + "." * 20 + "###" + "." * 15 + "#",
                                                      "#S" + "." * 19 + "#*#" + "." * 12 + "E..#", "#" * 40]
    m = redesign_check.check_cave(save(tmp_path, rows), time_limit=5)
    ok(m["beat"] == "no" and "beat" in m["fails"], m)


def test_every_cave_and_land_can_be_measured():
    out, results = redesign_check.report(redesign_check.every_file(), solve=False)
    ok(len(results) >= 28 + 9, len(results))
    ok(all(m["screens"] >= 1 for m in results), "every file has a screen")
    ok(any(line.startswith("lands:") for line in out) and any(line.startswith("caves:") for line in out), out[-4:])


def test_a_land_needs_wide_paths_and_something_near(tmp_path):
    folder = tmp_path / "realm"
    folder.mkdir()
    path = folder / "1_test.txt"
    rows = ["G" * 80 for _ in range(21)]
    rows[10] = "M" + "R" * 79                      # a path 1 square wide between two walls; the far end is 14 s away
    rows[9] = rows[11] = "X" * 40 + "G" * 40
    path.write_text("land: testland\nat: 0 0\nground: painted\n" + "\n".join(rows) + "\n", encoding="utf-8")
    m = redesign_check.check_land(str(path))
    ok(m["paths"] == 39 and "paths" in m["fails"], "39 thin path squares: %s" % m)
    ok(m["reach"] > 10 and "reach" in m["fails"], "the far end is over 10 s from the Mine: %s" % m)
    rows[9] = rows[11] = "G" * 80
    rows[10] = "M" + "R" * 39 + "T" + "R" * 39
    path.write_text("land: testland\nat: 0 0\nground: painted\n" + "\n".join(rows) + "\n", encoding="utf-8")
    m = redesign_check.check_land(str(path))
    ok(not m["fails"] and m["paths"] == 0, "open ground and a chest half way: %s" % m)


def test_walks_from_home():
    walks = redesign_check.walks(os.path.join(redesign_check.ROOT, "levels", "realm"))
    ok(len(walks) >= 30 and all(walks.values()), "every Mine, waystone, village and gate can be walked to: %s" % walks)
