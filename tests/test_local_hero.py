"""local-hero (shadowfall/tools/local_hero.py): paints the hero's missing poses on this Mac from Gemini's own
frames. mflux is faked (a small picture on dull pink): no model or Godot ever runs here."""

import os
import sys
from types import SimpleNamespace

from conftest import GAME_FOLDER
from helpers import ok

sys.path.insert(0, os.path.join(GAME_FOLDER, "shadowfall", "tools"))
import gemini_next as gn  # noqa: E402
import local_hero as lh  # noqa: E402
import pygame  # noqa: E402


def gemini_strip(path, n=4, size=(400, 200)):
    """A Gemini-like picture: n figures on magenta, each dark on its left half."""
    s = pygame.Surface(size)
    s.fill((255, 0, 255))
    w = size[0] // n
    for i in range(n):
        pygame.draw.rect(s, (20, 20, 30), (i * w + 30, 20, 20, 160))
        pygame.draw.rect(s, (200, 150, 90), (i * w + 50, 20, 20, 160))
    pygame.image.save(s, path)


def fake_edit(calls):
    def run_cmd(cmd, **kw):
        calls.append(cmd)
        out = cmd[cmd.index("--output") + 1]
        w, h = int(cmd[cmd.index("--width") + 1]), int(cmd[cmd.index("--height") + 1])
        s = pygame.Surface((w, h))
        s.fill((184, 72, 120))                        # the dull pink the model paints
        pygame.draw.rect(s, (120, 80, 40), (w // 3, h // 4, w // 3, h // 2))
        pygame.image.save(s, out)
        return SimpleNamespace(returncode=0, stderr="")
    return run_cmd


def setup(tmp_path, monkeypatch):
    folder, local = tmp_path / "in", tmp_path / "local"
    folder.mkdir()
    for n in ("hero_idle_side", "hero_walk_up", "hero_idle_down"):
        gemini_strip(str(folder / (n + ".png")))
    monkeypatch.setattr(gn, "MFLUX", str(tmp_path / "mflux"))
    (tmp_path / "mflux").write_text("")
    monkeypatch.setenv("MFLUX_MODEL", str(tmp_path))
    return str(folder), str(local)


def test_reference_is_one_figure_mirrored(tmp_path):
    src = str(tmp_path / "s.png")
    gemini_strip(src)
    ref = pygame.image.load(lh.reference(src, 0, 4, True, str(tmp_path / "r.png"), (256, 256)))
    ok(ref.get_size() == (256, 256), "the model's size")
    ok(ref.get_at((0, 0))[:3] == (255, 0, 255), "on magenta")
    row = [ref.get_at((x, 128))[:3] for x in range(256)]
    xs = [x for x, c in enumerate(row) if c != (255, 0, 255)]
    ok(xs and row[xs[3]][0] > 100 and row[xs[-4]][0] < 60, "mirrored: the dark half is on the right now")


def test_paint_uses_the_edit_model_with_the_reference(tmp_path, monkeypatch):
    folder, local = setup(tmp_path, monkeypatch)
    calls = []
    ok(lh.paint("hero_side_jump", 1, folder, local, fake_edit(calls)) is None, "painted")
    cmd = calls[0]
    ok(cmd[0] == gn.MFLUX + "-edit" and "--image-paths" in cmd, "the edit model, from a picture")
    ok("jumping" in cmd[cmd.index("--prompt") + 1] and "facing right" in cmd[cmd.index("--prompt") + 1], "the pose's words")
    out = pygame.image.load(os.path.join(local, "hero_side_jump.png"))
    ok(out.get_at((0, 0))[:3] == (255, 0, 255), "the background made pure magenta")
    ok(sorted(os.listdir(local)) == ["hero_side_jump.local.txt", "hero_side_jump.png"], "no leftovers: %s" % os.listdir(local))


def test_climb_is_two_pictures_joined(tmp_path, monkeypatch):
    folder, local = setup(tmp_path, monkeypatch)
    calls = []
    ok(lh.paint("hero_side_climb", 1, folder, local, fake_edit(calls)) is None, "painted")
    ok(len(calls) == 2, "two paintings")
    p0, p1 = (c[c.index("--prompt") + 1] for c in calls)
    ok("left arm reaching high" in p0 and "right arm reaching high" in p1, "one arm up, then the other")
    ok(pygame.image.load(os.path.join(local, "hero_side_climb.png")).get_size() == (2048, 1024), "side by side")


def test_main_skips_made_poses_and_lists(tmp_path, monkeypatch, capsys):
    folder, local = setup(tmp_path, monkeypatch)
    calls = []
    ok(lh.main(["hero_side_fall"], folder, local, fake_edit(calls)) == 0, "made")
    ok(lh.main(["hero_side_fall"], folder, local, fake_edit(calls)) == 0 and len(calls) == 1, "made already: kept")
    ok(lh.main(["hero_side_fall", "--redo"], folder, local, fake_edit(calls)) == 0 and len(calls) == 2, "--redo paints again")
    ok("seed: 2" in open(os.path.join(local, "hero_side_fall.local.txt")).read(), "with the next seed")
    lh.main(["--list"], folder, local, fake_edit(calls))
    out = capsys.readouterr().out
    ok("hero_side_fall" in out and "made" in out and "missing" in out, "--list says which")
    ok(lh.main(["nope"], folder, local, fake_edit(calls)) == 2, "an unknown pose")


def test_no_gemini_picture_says_why(tmp_path, monkeypatch):
    _, local = setup(tmp_path, monkeypatch)
    ok("no Gemini picture" in lh.paint("hero_side_jump", 1, str(tmp_path / "none"), local, fake_edit([])), "says why")


def test_every_pose_has_a_row():
    rows = open(os.path.join(GAME_FOLDER, "shadowfall", "tools", "hero_rows.gd")).read()
    for name in lh.POSES:
        ok('"%s"' % name in rows, "%s is used by hero_rows.gd" % name)
