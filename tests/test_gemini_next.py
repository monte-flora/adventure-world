"""gemini-next (shadowfall/tools/gemini_next.py): picks the next missing prompt, spots a finished
download in a folder (not a half-done one), moves it into in/<name>.<ext> and runs import-art.
pbcopy, open and import_art.sh are faked: no browser ever opens here. --local (pictures painted on this Mac):
mflux is faked too, so no model runs."""

import os
import sys
import time
from types import SimpleNamespace

from conftest import GAME_FOLDER
from helpers import ok

sys.path.insert(0, os.path.join(GAME_FOLDER, "shadowfall", "tools"))
import gemini_next as gn  # noqa: E402


def make_gemini(tmp_path, names):
    g = tmp_path / "gemini"
    (g / "prompts").mkdir(parents=True)
    (g / "in").mkdir()
    (g / "STYLE.txt").write_text("STYLE\n")
    for n in names:
        (g / "prompts" / (n + ".txt")).write_text("draw " + n + "\n")
    return str(g)


def test_next_missing_order_ground_first(tmp_path):
    g = make_gemini(tmp_path, ["oak", "ground_mud", "bush", "ground_grass"])
    ok(gn.missing(g) == ["ground_grass", "ground_mud", "bush", "oak"], "ground_* first, then sorted")
    open(os.path.join(g, "in", "ground_grass.webp"), "wb").write(b"x")
    ok(gn.missing(g)[0] == "ground_mud", "a done prompt is skipped")
    ok(gn.clip_text("oak", g) == "STYLE\n\ndraw oak\n", "STYLE, blank line, prompt")


def test_download_detection(tmp_path):
    d = tmp_path / "dl"
    d.mkdir()
    (d / "old.png").write_bytes(b"old")
    before = gn.images_in(str(d))
    since = time.time() + 1  # anything older than this that was there before is ignored
    sizes = {}
    ok(gn.check_download(str(d), before, since, sizes) is None, "an old file is not new")
    (d / "pic.png.crdownload").write_bytes(b"half")
    (d / "notes.txt").write_text("hi")
    ok(gn.check_download(str(d), before, since, sizes) is None, "partial and non-image files ignored")
    (d / "pic.png").write_bytes(b"ab")
    ok(gn.check_download(str(d), before, since, sizes) is None, "first look: size not settled yet")
    (d / "pic.png").write_bytes(b"abcd")
    ok(gn.check_download(str(d), before, since, sizes) is None, "still growing")
    ok(gn.check_download(str(d), before, since, sizes) == str(d / "pic.png"), "settled file picked")


def test_a_face_may_move(tmp_path):
    """A face_* download may be Gemini's animate GIF or video; other pictures stay still images."""
    d = tmp_path / "dl"
    d.mkdir()
    before = gn.images_in(str(d), gn.exts_for("face_seer"))
    (d / "seer.gif").write_bytes(b"GIF89a")
    (d / "seer.mp4.crdownload").write_bytes(b"half")
    ok(gn.check_download(str(d), before, 0, {}, gn.exts_for("people_seer")) is None, "a GIF is not a villager picture")
    sizes = {}
    gn.check_download(str(d), before, 0, sizes, gn.exts_for("face_seer"))
    ok(gn.check_download(str(d), before, 0, sizes, gn.exts_for("face_seer")) == str(d / "seer.gif"), "settled GIF counts for a face")
    g = make_gemini(tmp_path, ["face_seer", "people_seer"])
    dst = gn.move_in(str(d / "seer.gif"), "face_seer", g)
    ok(dst.endswith(os.path.join("in", "face_seer.gif")) and gn.done_file("face_seer", g) == dst, "a face done as a GIF")
    ok("face_seer" not in gn.missing(g) and "people_seer" in gn.missing(g), "missing list knows it")


def test_wait_download_keys(tmp_path):
    d = tmp_path / "dl"
    d.mkdir()
    ok(gn.wait_download(str(d), {}, 0, key=lambda: "q", sleep=lambda s: None) == "q", "q quits")
    keys = iter([None, None, "n"])
    ok(gn.wait_download(str(d), {}, 0, key=lambda: next(keys), sleep=lambda s: None) == "n", "n skips")


def test_move_in_replaces_old(tmp_path):
    g = make_gemini(tmp_path, ["oak"])
    open(os.path.join(g, "in", "oak.png"), "wb").write(b"old")
    src = tmp_path / "Gemini_Image.JPEG"
    src.write_bytes(b"new")
    dst = gn.move_in(str(src), "oak", g)
    ok(dst == os.path.join(g, "in", "oak.jpeg"), "renamed to in/oak.jpeg (%s)" % dst)
    ok(not src.exists() and not os.path.exists(os.path.join(g, "in", "oak.png")), "moved, old one gone")
    ok(open(dst, "rb").read() == b"new", "the new picture")


def fake_run(calls):
    def run_cmd(cmd, **kw):
        calls.append(cmd)
        return SimpleNamespace(returncode=0)
    return run_cmd


def test_run_loop_and_name_pick(tmp_path, capsys):
    g = make_gemini(tmp_path, ["oak", "ground_grass", "bush"])
    d = tmp_path / "dl"
    d.mkdir()
    calls = []
    answers = iter(["pic1", "n", "pic2"])

    def wait(folder, before, since, exts=gn.IMAGE_EXTS):
        a = next(answers)
        if a == "n":
            return a
        p = d / (a + ".png")
        p.write_bytes(b"img")
        return str(p)

    ok(gn.run(downloads=str(d), gemini=g, run_cmd=fake_run(calls), wait=wait) == 0, "runs")
    ok(sorted(os.listdir(os.path.join(g, "in"))) == ["ground_grass.png", "oak.png"], "bush skipped")
    ok([c[-1] for c in calls if c[0] == "sh"] == ["grass", "oak"], "each one imported (ground by its import name)")
    ok(sum(c[0] == "open" for c in calls) == 1, "Gemini opened once")
    ok(calls[1] == ["open", gn.GEMINI_URL], "only the Gemini page")
    ok("1 still to make" in capsys.readouterr().out, "says what is left")

    calls.clear()
    p = d / "redo.png"
    p.write_bytes(b"again")
    gn.run("oak", downloads=str(d), gemini=g, run_cmd=fake_run(calls), wait=lambda *a: str(p))
    ok(open(os.path.join(g, "in", "oak.png"), "rb").read() == b"again", "name pick redoes oak")
    ok([c[-1] for c in calls if c[0] == "sh"] == ["oak"], "imports oak")

    p = d / "b.png"
    p.write_bytes(b"b")
    gn.run("bush", downloads=str(d), gemini=g, run_cmd=fake_run([]), wait=lambda *a: str(p))
    gn.run(downloads=str(d), gemini=g, run_cmd=fake_run([]), wait=lambda *a: "q")
    ok("All 3 done." in capsys.readouterr().out, "All N done line")


def test_redo_list(tmp_path, capsys):
    g = make_gemini(tmp_path, ["oak", "ground_dirt_road", "bush"])
    for n in ("oak", "ground_dirt_road"):
        open(os.path.join(g, "in", n + ".png"), "wb").write(b"old")
    ok(gn.main(["--redo", "dirt_road", "no stripes"], gemini=g) == 0, "short name works")
    ok(gn.redo_notes(g) == {"ground_dirt_road": "no stripes"}, "saved in redo.txt")
    ok(gn.clip_text("ground_dirt_road", g, "no stripes").endswith("Fix from last time: no stripes\n"), "fix added")
    ok(gn.todo(g) == ["ground_dirt_road", "bush"], "redos first, then missing")
    gn.main(["--list"], gemini=g)
    ok("redo     ground_dirt_road  (no stripes)" in capsys.readouterr().out, "--list shows redos")

    d = tmp_path / "dl"
    d.mkdir()
    calls = []
    n = iter(range(9))

    def wait(folder, before, since, exts=gn.IMAGE_EXTS):
        p = d / ("p%d.png" % next(n))
        p.write_bytes(b"new")
        return str(p)

    gn.run(downloads=str(d), gemini=g, run_cmd=fake_run(calls), wait=wait)
    clips = [kw for kw in calls if kw[0] == "pbcopy"]
    ok(len(clips) == 2, "redo + missing done in one run")
    ok(open(os.path.join(g, "in", "ground_dirt_road.png"), "rb").read() == b"new", "redo replaced")
    ok(gn.redo_notes(g) == {}, "crossed off after import")
    ok([c[-1] for c in calls if c[0] == "sh"] == ["dirt_road", "bush"], "both imported")


def test_a_lands_own_ground_counts_as_ground(tmp_path):
    g = make_gemini(tmp_path, ["willow", "wintermarch_ground_snow", "ground_grass"])
    ok(gn.missing(g) == ["ground_grass", "wintermarch_ground_snow", "willow"], "land ground goes with the ground")
    ok(gn.out_path("wintermarch_ground_snow").endswith(os.path.join("realm", "ground", "wintermarch_ground_snow.png")),
       "into realm/ground/, its name kept")
    ok(gn.out_path("ground_grass").endswith(os.path.join("realm", "ground", "grass.png")), "ground_grass -> grass.png")


def test_set_characters(tmp_path, monkeypatch):
    """--set characters uses art/gemini/ and import_characters.sh; its portraits get STYLE_portraits.txt."""
    folder, importer = gn.SETS["characters"]
    ok(folder.endswith(os.path.join("shadowfall", "art", "gemini")), "the characters' folder")
    ok(importer.endswith("import_characters.sh") and os.path.exists(importer), "its import script")
    ok("people_smith" in gn.prompt_names(folder) and "portrait_hero" in gn.prompt_names(folder), "its prompts")
    g = make_gemini(tmp_path, ["portrait_hero", "people_smith"])
    (tmp_path / "gemini" / "STYLE_portraits.txt").write_text("PORTRAIT\n")
    (tmp_path / "gemini" / "STYLE_characters.txt").write_text("SPRITE\n")
    ok(gn.clip_text("portrait_hero", g).startswith("PORTRAIT\n\n"), "portrait style")
    ok(gn.clip_text("people_smith", g).startswith("SPRITE\n\n"), "sprite style")
    got = {}
    monkeypatch.setattr(gn, "run", lambda name, downloads, gemini, importer: got.update(g=gemini, i=importer) or 0)
    monkeypatch.setattr(gn, "cbreak", lambda: (lambda: None))
    ok(gn.main(["--set", "characters"]) == 0 and got == {"g": folder, "i": importer}, "main picks the set")
    ok(gn.main([]) == 0 and got == {"g": gn.GEMINI, "i": gn.IMPORT_ART}, "realm stays the default")
    ok(gn.main(["--set", "nope"]) == 1, "an unknown set is refused")


# ---- --local: the pictures painted on this Mac (mflux faked) ----

PINK = (184, 72, 120)  # the dull pink the model paints where the prompt says #FF00FF


def pink_picture(path, size=(64, 48), hole=True, back=PINK):
    """A dark-outlined brown box on dull pink that shades a little, with a pink gap inside the box."""
    import pygame
    s = pygame.Surface(size)
    for x in range(size[0]):
        pygame.draw.line(s, (back[0] - x // 4, back[1], back[2] + x // 8), (x, 0), (x, size[1]))
    pygame.draw.rect(s, (20, 16, 18), (20, 12, 24, 24))
    pygame.draw.rect(s, (120, 80, 40), (21, 13, 22, 22))
    pygame.draw.rect(s, (150, 60, 70), (22, 14, 4, 4))  # a dull red patch on the object: not background
    if hole:
        pygame.draw.rect(s, (back[0] - 8, back[1], back[2] + 4), (30, 20, 6, 6))
    pygame.image.save(s, path)


def fake_mflux(calls, fail=()):
    """Stands in for subprocess.run: "paints" the --output picture; the import always works."""
    def run_cmd(cmd, **kw):
        calls.append((cmd, kw))
        if cmd[0] == gn.MFLUX:
            if any(f in cmd[cmd.index("--prompt") + 1] for f in fail):
                return SimpleNamespace(returncode=1, stderr="boom\nout of memory")
            pink_picture(cmd[cmd.index("--output") + 1])
        return SimpleNamespace(returncode=0, stderr="")
    return run_cmd


def use_fake_model(monkeypatch, tmp_path):
    monkeypatch.setattr(gn, "MFLUX", str(tmp_path / "mflux"))
    (tmp_path / "mflux").write_text("")
    monkeypatch.setenv("MFLUX_MODEL", str(tmp_path))


def test_local_fixes_the_background(tmp_path):
    import pygame
    src, dst = str(tmp_path / "raw.png"), str(tmp_path / "fixed.png")
    pink_picture(src)
    share = gn.fix_background(src, dst, (255, 0, 255))
    s = pygame.image.load(dst)
    ok(all(s.get_at(p)[:3] == (255, 0, 255) for p in ((0, 0), (63, 0), (0, 47), (63, 47), (19, 24), (44, 24))),
       "the shaded pink all round is pure magenta, right up to the outline")
    ok(s.get_at((20, 12))[:3] == (20, 16, 18) and s.get_at((43, 35))[:3] == (20, 16, 18), "the dark outline is kept")
    ok(s.get_at((40, 30))[:3] == (120, 80, 40) and s.get_at((23, 15))[:3] == (150, 60, 70), "the object is kept")
    ok(s.get_at((32, 22))[:3] == (255, 0, 255), "a closed-in gap of background goes too")
    ok(abs(share - (64 * 48 - 24 * 24 + 36) / (64 * 48.0)) < 0.001, "says how much was background (%s)" % share)
    gn.fix_background(src, dst, (0, 255, 0))
    s = pygame.image.load(dst)
    ok(s.get_at((0, 0))[:3] == (0, 255, 0), "a green-key picture gets green")
    ok(s.get_at((32, 22))[:3] != (0, 255, 0), "pink is not green's kind of colour: only the flood, no gaps")
    pink_picture(src, back=(90, 90, 96))  # the model painted grey, not the magenta it was asked for
    gn.fix_background(src, dst, (255, 0, 255))
    s = pygame.image.load(dst)
    ok(s.get_at((0, 0))[:3] == (255, 0, 255), "a grey background is still flooded from the edges")
    ok(s.get_at((32, 22))[:3] == (82, 90, 100), "but grey inside the figure (mail, steel) is left alone")


def test_local_reads_the_prompt():
    ok(gn.picture_size("A sprite sheet, 2048x1024: a hero") == (2048, 1024), "size from the prompt")
    ok(gn.picture_size("A portrait, 1024x1280 (taller)") == (1024, 1280) and gn.picture_size("a tree") == (1024, 1024), "or a square")
    ok(gn.picture_size("1000x1000") == (992, 992), "multiples of 16")
    ok(gn.key_colour("pure magenta colour (#FF00FF)") == (255, 0, 255), "magenta key")
    ok(gn.key_colour("pure green colour (#00ff00)") == (0, 255, 0), "green key")
    ok(gn.key_colour("A seamless tileable texture") is None, "a ground texture has no key")
    real = gn.clip_text("portrait_shadow_king", gn.SETS["characters"][0])
    ok(gn.key_colour(real) == (0, 255, 0) and gn.picture_size(real) == (1024, 1280), "the Shadow King: green, tall")
    ok(gn.key_colour(gn.clip_text("oak")) == (255, 0, 255) and gn.key_colour(gn.clip_text("ground_grass")) is None, "the realm's own prompts")


def test_local_run(tmp_path, monkeypatch, capsys):
    """--local: every picture on the list painted, fixed, put in in/ and imported; a failed one is passed over."""
    import pygame
    use_fake_model(monkeypatch, tmp_path)
    g = make_gemini(tmp_path, ["oak", "ground_grass", "bush", "hero_walk_down"])
    for n in ("oak", "bush", "hero_walk_down"):
        open(os.path.join(g, "prompts", n + ".txt"), "a").write("on flat #FF00FF\n")
    open(os.path.join(g, "in", "oak.jpeg"), "wb").write(b"the Gemini one")
    gn.main(["--redo", "oak", "rounder"], gemini=g)
    calls = []
    sheets = []
    made = gn.run_local(gemini=g, run_cmd=fake_mflux(calls, fail=["draw bush"]), sheet=lambda paths, dst: sheets.append(paths) or dst)
    out = capsys.readouterr().out
    ok(made == 1, "a failed picture makes the run fail")
    paints = [c for c, kw in calls if c[0] == gn.MFLUX]
    ok(len(paints) == 3 and "hero_walk_down" not in sheets[0], "redo, ground and bush tried; the hero row is left for Gemini")
    ok("Left for Gemini: 1 hero rows" in out, "and it says so")
    words = paints[0][paints[0].index("--prompt") + 1]
    ok(words == gn.clip_text("oak", g, "rounder") and "Fix from last time: rounder" in words, "same words as the clipboard, with the fix")
    ok(paints[0][paints[0].index("--seed") + 1] == str(gn.LOCAL_SEED) and "--steps" in paints[0], "first seed")
    ok(calls[0][1]["env"]["HF_HUB_OFFLINE"] == "1", "the model runs offline")
    ok(len({c[c.index("--output") + 1] for c in paints}) == 3 and not any(os.path.exists(c[c.index("--output") + 1]) for c in paints),
       "each to a fresh temp file, cleaned up")
    ok([c[-1] for c, kw in calls if c[0] == "sh"] == ["oak", "grass"], "the two that worked are imported")
    ins = sorted(os.listdir(os.path.join(g, "in")))
    ok(ins == ["ground_grass.local.txt", "ground_grass.png", "oak.local.txt", "oak.png"], "in/: %s" % ins)
    ok(pygame.image.load(os.path.join(g, "in", "oak.png")).get_at((0, 0))[:3] == (255, 0, 255), "oak's background fixed")
    ok(pygame.image.load(os.path.join(g, "in", "ground_grass.png")).get_at((0, 0))[:3] != (255, 0, 255), "a ground is left as painted")
    kept = os.listdir(os.path.join(g, "rejected"))
    ok(len(kept) == 1 and kept[0].startswith("oak_was_") and kept[0].endswith(".jpeg"), "the old oak is kept: %s" % kept)
    ok(open(os.path.join(g, "rejected", kept[0]), "rb").read() == b"the Gemini one", "untouched")
    note = open(gn.local_notes("oak", g)).read()
    ok(note.startswith("seed: 7\n") and note.endswith(words), "words and seed saved beside it")
    ok(gn.redo_notes(g) == {} and gn.todo(g) == ["bush", "hero_walk_down"], "the redo is crossed off; bush is still to make")
    ok("FAILED: the model made no picture (out of memory)" in out and "2 made, 1 failed" in out and "Failed: bush" in out, out)
    ok(sheets == [[os.path.join(g, "in", "oak.png"), os.path.join(g, "in", "ground_grass.png")]], "one sheet of what it made")

    calls.clear()
    ok(gn.run_local("oak", gemini=g, run_cmd=fake_mflux(calls), sheet=lambda paths, dst: dst) == 0, "a named one, again")
    ok(calls[0][0][calls[0][0].index("--seed") + 1] == "8", "a remake takes the next seed")
    ok(len(os.listdir(os.path.join(g, "rejected"))) == 2, "and the one before is kept too")
    calls.clear()
    gn.run_local("hero_walk_down", seed=40, gemini=g, run_cmd=fake_mflux(calls), sheet=lambda paths, dst: dst)
    ok(calls[0][0][calls[0][0].index("--seed") + 1] == "40" and gn.done_file("hero_walk_down", g), "a named hero row is made; --seed picks the seed")
    calls.clear()
    gn.run_local(count=0, gemini=g, run_cmd=fake_mflux(calls))
    ok(calls == [] and "Nothing to make" in capsys.readouterr().out, "nothing to do: no model run")


def test_local_main_and_sheet(tmp_path, monkeypatch, capsys):
    import pygame
    got = {}
    monkeypatch.setattr(gn, "run_local", lambda *a: got.update(a=a) or 0)
    monkeypatch.setattr(gn, "run", lambda *a, **k: got.update(web=True) or 0)
    g = make_gemini(tmp_path, ["oak", "ground_grass"])
    ok(gn.main(["--local", "--count", "20"], gemini=g) == 0 and got == {"a": (None, 20, None, g, gn.IMPORT_ART)}, "--local --count 20")
    ok(gn.main(["grass", "--seed", "3", "--local", "--set", "characters"], gemini=g) == 0
       and got["a"] == ("ground_grass", None, 3, g, gn.SETS["characters"][1]), "a name, a seed, a set")
    ok("web" not in got, "the website helper never starts")
    ok(gn.main(["--local", "--count", "lots"], gemini=g) == 1 and "needs a number" in capsys.readouterr().out, "--count needs a number")
    use_fake_model(monkeypatch, tmp_path)
    monkeypatch.delenv("MFLUX_MODEL")
    monkeypatch.setattr(gn, "LOCAL_MODELS", str(tmp_path / "none" / "*"))
    ok("no local model" in gn.paint_local("words", 7, str(tmp_path / "x.png"), fake_mflux([])), "no model: says so, runs nothing")
    pics = []
    for k in range(7):
        pics.append(str(tmp_path / ("p%d.png" % k)))
        pink_picture(pics[-1])
    dst = gn.contact_sheet(pics, str(tmp_path / "sheet.jpg"))
    ok(pygame.image.load(dst).get_size() == (6 * 256, 2 * 276), "7 pictures: 6 across, 2 rows, names under")
