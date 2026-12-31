"""Vargoth's hall and every dodge, replayed with the hero's own numbers (shadowfall/caves/tests/check_vargoth.py)."""
import pathlib, subprocess, sys

CHECK = pathlib.Path(__file__).parents[1] / "shadowfall/caves/tests/check_vargoth.py"


def test_every_dodge_has_frames_to_spare():
    r = subprocess.run([sys.executable, str(CHECK)], capture_output=True, text=True)
    assert r.returncode == 0, r.stdout[-2000:] + r.stderr[-2000:]
