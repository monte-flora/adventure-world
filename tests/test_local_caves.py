"""local-caves (shadowfall/tools/local_caves.py): paints the caves with no painting on this Mac: a rock texture
and a background from the local model, drawn round the cave file's own walls, then polish import.
mflux and polish.py are faked (small flat PNGs): no model or Godot ever runs here."""

import os
import sys
from types import SimpleNamespace

from conftest import GAME_FOLDER
from helpers import ok

sys.path.insert(0, os.path.join(GAME_FOLDER, "shadowfall", "tools"))
import gemini_caves as gc  # noqa: E402
import gemini_next as gn  # noqa: E402
import local_caves as lc  # noqa: E402
import pygame  # noqa: E402

CAVE = "theme: stone\n######\n#S..E#\n#.##.#\n######\n"


def make_levels(tmp_path):
    lv = tmp_path / "levels"
    (lv / "caves").mkdir(parents=True)
    (lv / "shadow").mkdir()
    (lv / "polish").mkdir()
    (lv / "caves" / "01_a.txt").write_text(CAVE)
    (lv / "caves" / "02_b.txt").write_text(CAVE)
    (lv / "shadow" / "1_dark.txt").write_text(CAVE.replace("theme: stone\n", "theme: shadow\ndark: yes\n"))
    return str(lv)


def flat_png(path, grey, size):
    s = pygame.Surface(size)
    s.fill((grey, grey, grey))
    pygame.image.save(s, path)


def fake_run(calls, fail_import=()):
    """mflux paints a flat grey picture of the asked size; polish export writes the words, import the webp."""
    def run_cmd(cmd, **kw):
        calls.append(cmd)
        if cmd[0] == gn.MFLUX:
            w, h = int(cmd[cmd.index("--width") + 1]), int(cmd[cmd.index("--height") + 1])
            flat_png(cmd[cmd.index("--output") + 1], 100, (w, h))
            return SimpleNamespace(returncode=0, stderr="")
        name = os.path.basename(cmd[-1])[:-4]
        out = gc.polish_dir(name, os.path.dirname(os.path.dirname(cmd[-1])))
        if cmd[1:3] == [gc.POLISH, "export"]:
            os.makedirs(out, exist_ok=True)
            open(os.path.join(out, "layout.png"), "wb").write(b"png")
            open(os.path.join(out, "prompt.txt"), "w").write("Paint it.\n\nPlace: a mine of %s.\nMood: grim.\n" % name)
        if cmd[1:3] == [gc.POLISH, "import"]:
            if name in fail_import:
                return SimpleNamespace(returncode=1)
            ok(os.path.exists(os.path.join(out, "local_painted.png")), "the picture is dropped in before the import")
            os.remove(os.path.join(out, "local_painted.png"))
            open(os.path.join(out, "painted.webp"), "wb").write(b"webp")
        return SimpleNamespace(returncode=0)
    return run_cmd


def use_fake_model(monkeypatch, tmp_path):
    monkeypatch.setattr(gn, "MFLUX", str(tmp_path / "mflux"))
    (tmp_path / "mflux").write_text("")
    monkeypatch.setenv("MFLUX_MODEL", str(tmp_path))


def test_mask_size_and_place(tmp_path):
    lv = make_levels(tmp_path)
    rows, settings = lc.load_rows(os.path.join(lv, "caves", "01_a.txt"))
    m = lc.mask(rows)
    ok(m[0] == [True] * 6 and m[1] == [True, False, False, False, False, True] and m[2] == [True, False, True, True, False, True],
       "# is rock, the rest (S, E, air) is not: %s" % m)
    ok(lc.mask(["##", "#"]) == [[True, True], [True, False]], "a short row is padded with air")
    ok(lc.mask(["#F.B"]) == [[True, True, False, False]], "a secret wall (F) is painted as rock, not as a doorway")
    ok(not lc.is_dark(settings) and lc.is_dark(lc.load_rows(os.path.join(lv, "shadow", "1_dark.txt"))[1]), "dark: yes")
    ok(lc.air_size(72, 20) == (1792, 496), "about 0.9 MP in the cave's shape, multiples of 16: %s" % (lc.air_size(72, 20),))
    ok(lc.air_size(1000, 1) == (2048, 256) and lc.air_size(20, 20) == (944, 944), "kept within 256..2048")
    ok(lc.place("01_a", lv) == lc.DEFAULT_PLACE, "no words yet: a plain place")
    os.makedirs(gc.polish_dir("01_a", lv))
    open(os.path.join(gc.polish_dir("01_a", lv), "prompt.txt"), "w").write("Paint.\nPlace: a drowned hall.\n")
    ok(lc.place("01_a", lv) == "a drowned hall.", "the Place: line")


def test_compose(tmp_path):
    rock, air, out = (str(tmp_path / n) for n in ("rock.png", "air.png", "out.png"))
    flat_png(rock, 120, (64, 64))
    flat_png(air, 120, (100, 40))
    m = lc.mask(["########", "#......#", "#......#", "#......#", "#..##..#", "########"])
    lc.compose(m, rock, air, out)
    s = pygame.image.load(out)
    ok(s.get_size() == (8 * 32, 6 * 32), "cols*32 x rows*32: %s" % (s.get_size(),))
    rock_px, air_px = s.get_at((16, 100))[0], s.get_at((112, 80))[0]
    ok(rock_px == int(120 * 0.55) and air_px == int(120 * 1.1), "rock 0.55, air 1.1 (%d, %d)" % (rock_px, air_px))
    ok(s.get_at((112, 130))[0] > rock_px, "a lit lip on top of the ledge")
    ok(s.get_at((36, 80))[0] < air_px, "a dark rim in the air next to the rock")
    lc.compose(m, rock, air, out, gain=2.0)
    s = pygame.image.load(out)
    ok(s.get_at((16, 100))[0] == int(120 * 1.1) and s.get_at((112, 80))[0] == 255, "gain 2: twice as bright (kept under 255)")


def test_run(tmp_path, monkeypatch, capsys):
    lv = make_levels(tmp_path)
    use_fake_model(monkeypatch, tmp_path)
    os.makedirs(gc.polish_dir("02_b", lv))
    open(os.path.join(gc.polish_dir("02_b", lv), "painted.webp"), "wb").write(b"done")
    gn.save_redo({"02_b": "more moss"}, os.path.join(lv, "polish"))
    ok(gc.todo(lv) == ["02_b", "01_a", "1_dark"], "redos first, then the caves with no painting")
    calls, gains = [], []
    real = lc.compose
    monkeypatch.setattr(lc, "compose", lambda *a: gains.append(a[-1]) or real(*a))
    ok(lc.run(count=2, levels=lv, run_cmd=fake_run(calls), clock=lambda: 0) == 0, "two caves painted")
    paints = [c for c in calls if c[0] == gn.MFLUX]
    ok(len(paints) == 4, "a rock and a background each")
    words = [c[c.index("--prompt") + 1] for c in paints]
    ok("this place: a mine of 02_b. Many" in words[0] and "Fix from last time: more moss." in words[0], "Place: and the fix in the words")
    ok(paints[0][paints[0].index("--width") + 1:paints[0].index("--width") + 4] == ["1024", "--height", "1024"], "a 1024 rock tile")
    ok(gn.redo_notes(os.path.join(lv, "polish")) == {}, "the redo is crossed off")
    for n in ("02_b", "01_a"):
        d = lc.parts_dir(n, lv)
        ok(sorted(os.listdir(d)) == ["air.png", "painted.png", "rock.png", "words.txt"], "parts kept in local/: %s" % os.listdir(d))
        ok(pygame.image.load(os.path.join(d, "painted.png")).get_size() == (192, 128), "cave-sized")
    ok(gc.todo(lv) == ["1_dark"] and gains == [1.0, 1.0], "the dark one is left (--count 2); gain 1 for plain caves")
    calls.clear()
    ok(lc.run(levels=lv, run_cmd=fake_run(calls), clock=lambda: 0) == 0 and gains[-1] == 2.0, "dark: yes -> gain 2")
    calls.clear()
    ok(lc.run("01_a", gain=1.5, levels=lv, run_cmd=fake_run(calls), clock=lambda: 0) == 0, "a named cave, painted already")
    ok(not [c for c in calls if c[0] == gn.MFLUX] and gains[-1] == 1.5, "its parts are used again: no model run, --gain")
    ok(lc.run(levels=lv, run_cmd=fake_run([]), clock=lambda: 0) == 0 and "All 3 caves painted" in capsys.readouterr().out, "all done")
    os.remove(os.path.join(gc.polish_dir("01_a", lv), "painted.webp"))
    ok(lc.run(levels=lv, run_cmd=fake_run([], fail_import=["01_a"]), clock=lambda: 0) == 1
       and "FAILED: polish import" in capsys.readouterr().out, "a failed import is said")


def test_missing_mflux_and_main(tmp_path, monkeypatch, capsys):
    lv = make_levels(tmp_path)
    monkeypatch.setattr(gn, "MFLUX", str(tmp_path / "no_mflux"))
    calls = []
    ok(lc.run(levels=lv, run_cmd=fake_run(calls)) == 1 and calls == [], "no mflux: nothing runs")
    out = capsys.readouterr().out
    ok("no local model" in out and "uv tool install --python 3.12 mflux" in out and "HF_HUB_DISABLE_XET=1" in out,
       "says how to get it: %s" % out)
    got = {}
    monkeypatch.setattr(lc, "run", lambda *a: got.update(a=a) or 0)
    ok(lc.main(["02", "--gain", "1.5", "--count", "3"], lv) == 0 and got["a"] == ("02_b", 3, 1.5, lv), "name, --count, --gain")
    ok(lc.main(["--gain", "x"], lv) == 1 and "needs a number" in capsys.readouterr().out, "--gain needs a number")
    ok(lc.main(["nope"], lv) == 1, "an unknown cave")
    ok(lc.main(["--list"], lv) == 0 and "missing  01_a" in capsys.readouterr().out, "--list")
