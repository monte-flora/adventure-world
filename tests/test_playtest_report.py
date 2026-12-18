"""The playtest report builder (shadowfall/tools/playtest/report.py) works on a small fixture run."""
import importlib.util
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = importlib.util.spec_from_file_location(
    "playtest_report", os.path.join(HERE, "..", "shadowfall", "tools", "playtest", "report.py"))
report = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(report)


def _area(order, name, completed, hits, kos=0, gave_up=False, rewards=(), seconds=60.0, why=None):
    return {"file": f"caves/{order:02d}_{name}.txt", "name": name, "land": "emberhold", "kind": "caves",
            "order": order, "completed": completed, "gave_up": gave_up, "why": why if why is not None else ("3 knockouts" if gave_up else ""),
            "seconds": seconds, "hits": [{"t": 5.0 * i, "cause": "spike trap"} for i in range(hits)],
            "knockouts": [{"t": 1.0, "cause": "spike trap"}] * kos, "near_misses": [{"t": 2.0, "what": "spikes"}],
            "rewards": [{"t": t, "kind": "gem", "gold": 1} for t in rewards], "new": [], "lines": [],
            "shots": ["001_kid_hit"] if order == 1 else []}


def _run(skill, areas):
    return {"skill": skill, "seed": 1, "date": "2026-12-17T00:00:00Z", "godot": "4.7.2",
            "model": {"react_ms": [350, 500], "jump_late_frames": 5, "late_chance": 0.12, "aim_noise": 0.3,
                      "overhold_chance": 0.3, "short_hop_chance": 0.15, "give_up_knockouts": 3, "area_minutes": 8},
            "areas": areas, "legs": [{"to": "x", "walked": True, "seconds": 10.0, "why": ""},
                                      {"to": "y", "walked": False, "seconds": 0.0, "why": "no path"}],
            "story": [{"t": 1.0, "where": "opening (in data)", "who": "Before the dark", "text": "Seven lands", "shown": False},
                      {"t": 30.0, "where": "emberhold", "who": "Warden Maera", "text": "So. You are the one", "shown": True}],
            "shots": [{"name": "001_kid_hit", "tag": "hit", "what": "first hit", "t": 5.0, "area": "a", "order": 1,
                       "brightness": 0.05, "contrast": 0.1, "colourful": 0.1, "near_black": 0.7, "print": [0] * 64},
                      {"name": "002_kid_entry", "tag": "entry", "what": "entry", "t": 9.0, "area": "b", "order": 2,
                       "brightness": 0.4, "contrast": 0.2, "colourful": 0.3, "near_black": 0.1, "print": [0] * 64}],
            "notes": ["a note"]}


def test_report_builds_from_a_fixture(tmp_path):
    run = tmp_path / "run"
    (run / "shots").mkdir(parents=True)
    (run / "shots" / "001_kid_hit_t.jpg").write_bytes(b"\xff\xd8\xff\xd9")
    kid = _run("kid", [_area(1, "a", False, 9, kos=3, gave_up=True, rewards=[50.0], seconds=90.0),
                       _area(2, "b", True, 1, rewards=[5.0, 10.0]),
                       _area(3, "ropes", False, 0, why="robot: no route from (2, 18)")])
    pro = _run("pro", [_area(1, "a", True, 1, rewards=[20.0]), _area(2, "b", True, 0, rewards=[5.0]),
                       _area(3, "ropes", False, 0, why="robot: no route from (2, 18)")])
    (run / "run_kid.json").write_text(json.dumps(kid))
    (run / "run_pro.json").write_text(json.dumps(pro))
    findings = tmp_path / "findings.json"
    findings.write_text(json.dumps({"fixes": [{"area": "story", "score": 9, "problem": "p", "evidence": "e",
                                               "change": "c", "effort": "S"}]}))
    out = tmp_path / "page" / "report.html"
    out.parent.mkdir()
    path, n = report.build(str(run), str(out), str(findings))
    page = out.read_text()
    assert n >= 4
    assert "Difficulty curve" in page and "<svg" in page
    assert "A kid gives up in 1 place" in page          # a kid gives up where the pro wins
    assert "never shown" in page                           # the story card in data only
    assert (tmp_path / "page" / "thumbs" / "001_kid_hit_t.jpg").exists()
    assert "Robot can't play 1 place" in page             # a robot limit, kept apart from difficulty
    assert report.status(kid["areas"][0]) == "too hard" and report.status(kid["areas"][2]) == "robot can't"
    path, n = report.build(str(run), str(out), str(findings), before_dir=str(run))
    page = out.read_text()
    assert "Before → after" in page and "places cleared" in page
    assert report.summary(kid)["places cleared"] == 1 and report.summary(kid)["gave up (too hard)"] == 1
    assert report.reward_gaps(kid["areas"][0]) == [50.0, 40.0]
    assert len(report.repeated(kid["shots"])) == 1        # two screens with the same thumbprint
