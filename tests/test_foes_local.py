"""foes-local (shadowfall/tools/foes_local.py): the Shadow King and the monsters in the painted style, made on
this Mac. mflux is faked (a flat block on the key colour): no model ever runs here."""

import json
import os
import shutil
import sys
from types import SimpleNamespace

from conftest import GAME_FOLDER
from helpers import ok

sys.path.insert(0, os.path.join(GAME_FOLDER, "shadowfall", "tools"))
import foes_local as fl  # noqa: E402
import gemini_next as gn  # noqa: E402
import pygame  # noqa: E402


def block_png(path, size, key):
    """A picture like the model's: a brown block in the middle of a flat key-coloured background."""
    s = pygame.Surface(size)
    s.fill(key)
    w, h = size
    pygame.draw.rect(s, (120, 80, 50), (w // 4, h // 4, w // 2, h // 2))
    pygame.image.save(s, path)


def fake_run(calls):
    def run_cmd(cmd, **kw):
        calls.append(cmd)
        w, h = int(cmd[cmd.index("--width") + 1]), int(cmd[cmd.index("--height") + 1])
        block_png(cmd[cmd.index("--output") + 1], (w // 4, h // 4), (230, 60, 140))   # small; the dull pink
        return SimpleNamespace(returncode=0, stderr="")
    return run_cmd


def use_tmp(monkeypatch, tmp_path):
    monkeypatch.setattr(fl, "FOES", str(tmp_path / "foes"))
    monkeypatch.setattr(fl, "OUT", str(tmp_path / "out"))
    monkeypatch.setattr(fl, "BACKUP", str(tmp_path / "backup"))
    monkeypatch.setattr(gn, "mflux_missing", lambda: None)
    monkeypatch.setattr(gn, "local_model", lambda: "model")
    os.makedirs(fl.OUT)


def test_every_monster_sheet_has_words():
    sheets = sorted(f[:-5] for f in os.listdir(fl.SHEETS) if f.startswith("monster_") and f.endswith(".json"))
    ok(sorted("monster_" + k for k in fl.MONSTERS) == sheets, "every monster sheet has its words, and no more")
    for k, (look, gait, key) in fl.MONSTERS.items():
        ok(gait in fl.GAITS and key in (fl.MAGENTA, fl.GREEN), "%s: a gait and a key colour" % k)
        text, _, ref = fl.words(k)
        ok("#FF00FF" in text or "#00FF00" in text, "%s: asks for the flat key background" % k)
        ok(ref is None, "a monster is painted from words")


def test_king_is_painted_from_his_portrait(monkeypatch, tmp_path):
    use_tmp(monkeypatch, tmp_path)
    monkeypatch.setattr(fl, "king_ref", lambda: "portrait.jpeg")
    calls = []
    ok(fl.paint("king_idle", run_cmd=fake_run(calls)) is None, "painted")
    ok(calls[0][0] == fl.MFLUX_EDIT and "portrait.jpeg" in calls[0], "the edit model, with the portrait")
    ok(os.path.exists(os.path.join(fl.FOES, "king_idle.png")), "the picture is kept")
    ok("seed: 7" in open(os.path.join(fl.FOES, "king_idle.txt")).read(), "its seed is noted")
    ok(fl.paint("king_idle", run_cmd=fake_run(calls)) is None and len(calls) == 1, "a painted pose is kept")
    fl.paint("king_idle", redo=True, run_cmd=fake_run(calls))
    ok("seed: 8" in open(os.path.join(fl.FOES, "king_idle.txt")).read(), "--redo takes the next seed")


def test_build_keeps_the_layout_and_the_size(monkeypatch, tmp_path):
    use_tmp(monkeypatch, tmp_path)
    calls = []
    for pose in ["cave_bat"] + list(fl.KING_POSES):
        ok(fl.paint(pose, run_cmd=fake_run(calls)) is None, "painted " + pose)
    for sheet in ("monster_cave_bat", "shadow_king"):
        m = fl.meta(sheet)
        old = pygame.image.load(os.path.join(fl.SHEETS, m["image"]))
        new = fl.build(sheet)
        ok(new.get_size() == old.get_size(), "%s: the same sheet size, so the .json still fits" % sheet)
        cw, ch = m["cell"]
        box = fl.old_box(sheet, "idle" if sheet == "shadow_king" else "move")
        for anim, a in m["anims"].items():
            cell = new.subsurface((a["col"] * cw, a["row"] * ch, cw, ch)).get_bounding_rect()
            ok(cell.w > 0, "%s %s: frame 0 is drawn" % (sheet, anim))
        first = new.subsurface((0, 0, cw, ch)).get_bounding_rect()
        ok(abs(first.bottom - box.bottom) <= 1 and first.h <= box.h + 1 and first.w <= cw,
           "%s: stands where the old one stood, no taller (%s vs %s)" % (sheet, first, box))


def test_install_backs_up_once_and_lists_it(monkeypatch, tmp_path):
    use_tmp(monkeypatch, tmp_path)
    sheets = tmp_path / "sheets"
    sheets.mkdir()
    block_png(str(sheets / "monster_shade.png"), (8, 8), (0, 0, 0))
    block_png(os.path.join(fl.OUT, "monster_shade.png"), (8, 8), (255, 255, 255))
    painted = str(tmp_path / "painted.json")
    fl.install("monster_shade", str(sheets), fl.BACKUP, painted)
    fl.install("monster_shade", str(sheets), fl.BACKUP, painted)
    kept = pygame.image.load(os.path.join(fl.BACKUP, "monster_shade.png"))
    ok(kept.get_at((0, 0))[:3] == (0, 0, 0), "the backup is the old drawn one, not overwritten by a reinstall")
    ok(pygame.image.load(str(sheets / "monster_shade.png")).get_at((0, 0))[:3] == (255, 255, 255), "new one in")
    files = json.load(open(painted))["files"]
    ok(files == ["res://art/sheets/monster_shade.png"], "listed once in painted.json")
    shutil.rmtree(fl.BACKUP)


def test_a_raw_picture_is_used_without_the_model(monkeypatch, tmp_path):
    use_tmp(monkeypatch, tmp_path)
    os.makedirs(fl.FOES)
    block_png(os.path.join(fl.FOES, "shade.raw.png"), (64, 64), (20, 230, 30))
    calls = []
    ok(fl.paint("shade", run_cmd=fake_run(calls)) is None and calls == [], "keyed from the raw picture, no model")
    ok(os.path.exists(os.path.join(fl.FOES, "shade.png")), "the keyed picture is made")
