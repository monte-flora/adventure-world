"""The caves' sounds, made from filtered noise and ringing partials: no samples, nothing to credit.

    pixi run -e music render-cave-sfx

Writes audio/sfx/<name>.ogg, mono: the one-shots in sounds() (Sfx.CAVE plays them) and the loops in loops()
(CaveSound.BEDS). Steps, cuts and drips come in a few takes (`_1`, `_2` ...) so no two in a row are the same.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

from render_music import RATE, tool

OUT = Path(__file__).resolve().parent.parent / "sfx"
RNG = np.random.default_rng(11)


def secs(n: float) -> np.ndarray:
    return np.arange(int(n * RATE)) / RATE


def band(length: float, low: float, high: float, tilt: float = 0.0) -> np.ndarray:
    """Noise between two frequencies (soft edges), loudest 1. tilt < 0: duller. It loops without a seam."""
    n = int(length * RATE)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1.0)
    shape = 1 / (1 + (low / f) ** 4) / (1 + (f / high) ** 4) * (f / 1000) ** tilt
    x = np.fft.irfft(np.fft.rfft(RNG.standard_normal(n)) * shape, n)
    return x / np.abs(x).max()


def decay(length: float, half: float, attack: float = 0.002) -> np.ndarray:
    t = secs(length)
    return np.minimum(1, t / attack) * 0.5 ** (t / half)


def bump(length: float, peak: float, width: float) -> np.ndarray:
    return np.exp(-((secs(length) - peak) / width) ** 2)


def tone(length: float, f0: float, f1: float, half: float) -> np.ndarray:
    f = np.geomspace(f0, f1, int(length * RATE))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * decay(length, half)


def ring(length: float, partials: list[tuple[float, float, float]]) -> np.ndarray:
    return sum(g * np.sin(2 * np.pi * f * secs(length)) * decay(length, h, 0.001) for f, g, h in partials)


def put(length: float, *layers: tuple[float, np.ndarray]) -> np.ndarray:
    out = np.zeros(int(length * RATE))
    for start, x in layers:
        i = int(start * RATE)
        k = min(len(x), len(out) - i)
        out[i:i + k] += x[:k]
    return out


def cave(x: np.ndarray, wet: float, size: float = 0.5) -> np.ndarray:
    """The sound in a stone room: a dull tail of `size` seconds."""
    tail = band(size * 2, 150, 2600, -0.4) * decay(size * 2, size / 4, 0.01)
    n = len(x) + len(tail)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    return np.concatenate([x, np.zeros(len(tail))]) + wet * y / max(1e-9, np.abs(y).max()) * np.abs(x).max()


def whoosh(length: float, mid: float, peak: float) -> np.ndarray:
    """A blade through air: it swells to `mid` Hz half way and falls off after."""
    return sum(g * band(length, mid * k * 0.7, mid * k * 1.4) * bump(length, peak + d, w)
               for k, g, d, w in [(0.45, 0.8, -0.05, 0.07), (1.0, 1.0, 0.0, 0.045), (1.9, 0.45, 0.02, 0.03)])


def grains(length: float, count: int, low: float, high: float, last: float) -> np.ndarray:
    """Grit: little clicks, close together at first."""
    return put(length, *[(last * RNG.random() ** 1.6, RNG.uniform(0.2, 1) * band(0.03, low, high) * decay(0.03, 0.004))
                         for _ in range(count)])


def drops(length: float, count: int, last: float, low: float = 500, high: float = 1900) -> np.ndarray:
    """Water closing over itself: small rising chirps."""
    out = []
    for _ in range(count):
        f = RNG.uniform(low, high)
        out.append((last * RNG.random() ** 1.3, RNG.uniform(0.15, 0.8) * tone(0.07, f, f * 1.7, 0.012)))
    return put(length, *out)


def sounds() -> dict:
    """name -> (loudest sample, the sound)"""
    s: dict = {}
    for i in range(1, 5):                           # boots: on earth a dull thud and grit, on stone a knock
        k = RNG.uniform(0.9, 1.12)
        s[f"step_earth_{i}"] = (0.34, cave(put(0.2, (0, tone(0.1, 130 * k, 62 * k, 0.022)),
            (0.004, 0.5 * band(0.12, 200, 1100) * decay(0.12, 0.02)), (0.01, 0.35 * grains(0.16, 12, 1200, 4200, 0.09))), 0.1, 0.25))
        s[f"step_stone_{i}"] = (0.32, cave(put(0.2, (0, 0.8 * tone(0.08, 210 * k, 110 * k, 0.014)),
            (0, 0.7 * band(0.05, 900 * k, 3200 * k) * decay(0.05, 0.006)), (0.045, 0.3 * band(0.05, 1500, 4500) * decay(0.05, 0.006)),
            (0.02, 0.2 * grains(0.14, 7, 2000, 6000, 0.08))), 0.22, 0.45))
        s[f"step_water_{i}"] = (0.36, cave(put(0.3, (0, 0.8 * band(0.26, 350, 2600) * bump(0.26, 0.05, 0.05)),
            (0.03, 0.8 * drops(0.26, 7, 0.16))), 0.12, 0.3))
    for name, mid, peak in [("swing_a", 1150, 0.13), ("swing_b", 820, 0.15)]:      # down from the shoulder; back up
        s[name] = (0.5, put(0.36, (0, whoosh(0.34, mid, peak)), (peak - 0.02, 0.05 * ring(0.2, [(2650, 1, 0.05), (4130, 0.6, 0.04)]))))
    for i in range(1, 4):                           # the blade bites
        k = RNG.uniform(0.9, 1.1)
        s[f"cut_{i}"] = (0.72, cave(put(0.3, (0, band(0.2, 300 * k, 2600 * k) * decay(0.2, 0.025)), (0, 0.9 * tone(0.2, 150 * k, 55, 0.04)),
            (0.03, 0.4 * band(0.16, 500, 1500) * bump(0.16, 0.05, 0.03))), 0.12, 0.35))
    s["kill"] = (0.8, cave(put(0.8, (0, band(0.3, 250, 2200) * decay(0.3, 0.04)), (0, 1.1 * tone(0.5, 120, 36, 0.1)),
        (0.12, 0.45 * band(0.6, 250, 900) * bump(0.6, 0.18, 0.16))), 0.2, 0.7))
    s["clang"] = (0.5, cave(put(0.5, (0, ring(0.5, [(1830, 1, 0.07), (2790, 0.7, 0.06), (4310, 0.5, 0.04), (6120, 0.3, 0.02)])),
        (0, 0.6 * band(0.04, 2000, 8000) * decay(0.04, 0.005))), 0.25, 0.6))
    s["wound"] = (0.85, cave(put(0.5, (0, 1.2 * tone(0.3, 105, 42, 0.07)), (0, 0.6 * band(0.12, 200, 1400) * decay(0.12, 0.02)),
        (0.07, 0.5 * (band(0.34, 420, 760) + 0.5 * band(0.34, 1050, 1500)) * bump(0.34, 0.09, 0.07))), 0.15, 0.5))   # a blow, and the breath out of him
    s["leap"] = (0.26, put(0.24, (0, 0.8 * band(0.22, 300, 1600) * bump(0.22, 0.05, 0.035)), (0, 0.5 * tone(0.08, 120, 80, 0.02))))
    s["touch_down"] = (0.42, cave(put(0.24, (0, tone(0.16, 120, 48, 0.035)), (0, 0.5 * band(0.12, 200, 1500) * decay(0.12, 0.02)),
        (0.02, 0.3 * grains(0.2, 14, 1000, 4000, 0.13))), 0.14, 0.35))
    s["heavy_landing"] = (0.75, cave(put(0.5, (0, 1.2 * tone(0.4, 95, 34, 0.08)), (0, 0.6 * band(0.25, 150, 1300) * decay(0.25, 0.04)),
        (0.03, 0.4 * grains(0.4, 34, 900, 4200, 0.32))), 0.25, 0.7))
    s["grip"] = (0.24, put(0.22, (0, 0.8 * band(0.2, 500, 2300) * bump(0.2, 0.05, 0.03)), (0.05, 0.5 * tone(0.08, 170, 110, 0.015)),
        (0.03, 0.25 * grains(0.18, 8, 1500, 4500, 0.1))))
    s["rush"] = (0.5, put(0.42, (0, band(0.4, 250, 1400) * bump(0.4, 0.13, 0.08)), (0, 0.4 * band(0.4, 1400, 4200) * bump(0.4, 0.17, 0.06))))
    s["rock_break"] = (0.75, cave(put(0.7, (0, tone(0.3, 140, 45, 0.05)), (0, band(0.2, 300, 3800) * decay(0.2, 0.03)),
        (0.04, 0.7 * grains(0.6, 46, 500, 3800, 0.5))), 0.25, 0.8))
    s["slam"] = (0.9, cave(put(0.8, (0, 1.3 * tone(0.7, 90, 26, 0.14)), (0, 0.7 * band(0.3, 100, 1600) * decay(0.3, 0.05)),
        (0.05, 0.4 * grains(0.7, 40, 500, 3000, 0.6))), 0.3, 1.0))
    s["drag"] = (0.38, put(0.5, (0, band(0.5, 90, 620) * (0.6 + 0.4 * np.abs(band(0.5, 4, 22))) * bump(0.5, 0.25, 0.14)),
        (0.05, 0.3 * grains(0.42, 22, 500, 2400, 0.38))))
    s["splash_in"] = (0.7, cave(put(1.0, (0, band(0.7, 250, 3600, -0.3) * decay(0.7, 0.09, 0.012)), (0, 0.8 * tone(0.3, 170, 60, 0.06)),
        (0.08, 0.6 * drops(0.9, 34, 0.7))), 0.2, 0.7))
    s["splash_out"] = (0.45, cave(put(0.8, (0, 0.7 * band(0.5, 400, 3200) * bump(0.5, 0.12, 0.09)), (0.1, 0.7 * drops(0.7, 26, 0.6))), 0.2, 0.6))
    for i in (1, 2):
        s[f"stroke_{i}"] = (0.34, put(0.6, (0, band(0.58, 160, 900) * bump(0.58, 0.2, 0.11)), (0.12, 0.35 * drops(0.45, 8, 0.3, 250, 800))))
    s["bubbles"] = (0.34, put(1.1, (0, 0.9 * drops(1.1, 22, 0.95, 220, 800)), (0, 0.3 * band(0.5, 120, 500) * bump(0.5, 0.12, 0.1))))
    s["water_rush"] = (0.8, cave(band(3.4, 90, 2400, -0.5) * (0.8 + 0.2 * band(3.4, 1, 7)) * np.minimum(1, secs(3.4) / 0.25)
        * np.minimum(1, (3.4 - secs(3.4)) / 1.8), 0.15, 0.8))
    s["flame"] = (0.36, put(0.8, (0, band(0.7, 120, 900) * bump(0.7, 0.12, 0.1)), (0.1, 0.3 * grains(0.65, 16, 1500, 5000, 0.6))))
    # what the cave does by itself: far away, so dull and wet
    for i, f in enumerate([880, 1180, 690], 1):
        drip = put(0.12, (0, tone(0.05, f, f * 1.5, 0.014)), (0.035, 0.5 * tone(0.06, f * 1.3, f * 2.1, 0.01)))
        s[f"drip_{i}"] = (0.2, cave(drip, 0.35, 1.0))
    t = secs(1.7)
    wings = band(1.7, 350, 1700) * np.maximum(0, np.sin(2 * np.pi * (15 * t + 0.5 * np.sin(5 * t)))) ** 2
    wings += 0.7 * np.roll(band(1.7, 500, 2200) * np.maximum(0, np.sin(2 * np.pi * (18 * t + 0.4 * np.sin(7 * t)))) ** 2, 900)
    chirps = put(1.7, *[(RNG.uniform(0.1, 1.5), RNG.uniform(0.05, 0.14) * tone(0.03, 7200, 5200, 0.008)) for _ in range(11)])
    s["bats"] = (0.3, cave(wings * bump(1.7, 0.75, 0.45) + chirps, 0.25, 0.8))
    s["gust"] = (0.26, band(4.2, 180, 620, -0.5) * bump(4.2, 1.9, 0.9) + 0.35 * band(4.2, 520, 760) * bump(4.2, 2.1, 0.6))
    slips = np.cumsum(0.016 + 0.011 * np.sin(np.linspace(0, 4, 70)) + 0.003 * RNG.random(70))      # wood under load: it sticks and slips
    creak = put(1.5, *[(a, RNG.uniform(0.4, 1) * ring(0.06, [(310, 1, 0.012), (540, 0.7, 0.009), (890, 0.4, 0.006)])) for a in slips if a < 1.4])
    s["creak"] = (0.17, cave(creak * bump(1.5, 0.7, 0.4), 0.3, 0.8))
    return s


def beasts() -> dict:
    """The guardians. Wood, hide and bone: nothing here may ring, or he sounds like a metal bar."""
    s: dict = {}
    for i in range(1, 4):                           # the blade stops in bramble and bark: a dull knock, twigs give
        k = RNG.uniform(0.9, 1.12)
        s[f"bark_{i}"] = (0.55, cave(put(0.34, (0, tone(0.16, 230 * k, 105 * k, 0.02)), (0, 0.7 * band(0.1, 220, 1100) * decay(0.1, 0.012)),
            (0.015, 0.45 * grains(0.26, 9, 500, 1900, 0.16))), 0.12, 0.3))
    for i in range(1, 4):                           # it bites: a heavy blow, bone cracks, and the groan out of his chest
        k = RNG.uniform(0.92, 1.08)
        t = secs(0.75)
        pitch = 2 * np.pi * np.cumsum(82 * k * (1 - 0.35 * t / 0.75) + 3 * np.sin(38 * t)) / RATE
        voice = sum(np.sin(h * pitch) * np.exp(-((h * 82 * k - 300) / 260) ** 2) for h in range(1, 12))
        groan = voice / np.abs(voice).max() * (0.8 + 0.2 * band(0.75, 20, 70)) + 0.25 * band(0.75, 200, 800)
        s[f"gore_{i}"] = (0.9, cave(put(0.95, (0, 1.2 * tone(0.35, 120 * k, 38, 0.06)), (0, 0.8 * band(0.16, 180, 1500) * decay(0.16, 0.022)),
            (0.01, 0.6 * grains(0.2, 16, 500, 2200, 0.1)), (0.07, 0.65 * groan * bump(0.75, 0.2, 0.16))), 0.2, 0.6))
    return s


def hum(length: float, f0: float, f1: float, top: float) -> np.ndarray:
    """Wings: a low buzz from f0 to f1 Hz, nothing over `top` Hz, so it never turns shrill. It loops when f0 == f1."""
    t = secs(length)
    turn = 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** (t / length)) / RATE
    x = sum(np.sin(h * turn + h * h) / h ** 0.8 * np.exp(-(h * f0 / top) ** 2) for h in range(1, 14))
    return x / np.abs(x).max()


def sexton() -> dict:
    """The burying beetle. Wings, a shell and a soft body: dry, low, nothing that rings."""
    shell = put(0.3, (0, band(0.05, 500, 2300) * decay(0.05, 0.005)), (0.018, 0.7 * band(0.05, 350, 1500) * decay(0.05, 0.007)), (0.0, 0.8 * tone(0.12, 210, 90, 0.015)),
                (0.05, 0.25 * grains(0.2, 7, 600, 2200, 0.12)))
    return {"sexton_whine": (0.3, hum(0.7, 118, 262, 620) * np.linspace(0.25, 1, int(0.7 * RATE)) * (0.85 + 0.15 * band(0.7, 20, 60))),
            "sexton_thud": (0.55, put(0.3, (0, tone(0.25, 130, 46, 0.04)), (0, 0.4 * band(0.08, 120, 700) * decay(0.08, 0.012)))),
            "sexton_crack": (0.5, cave(shell, 0.1, 0.3)),
            "sexton_tick": (0.2, put(0.85, *[(0.04 + 0.19 * i, (1 - 0.15 * i) * band(0.03, 400, 1700) * decay(0.03, 0.004)) for i in range(5)]))}


def prize() -> dict:
    """What the cave keeps, as it is taken: its note goes up a fifth, then home to the octave. Breath on glass, no bell."""
    note = lambda f: (np.sin(2 * np.pi * f * secs(1.7)) + 0.18 * np.sin(4 * np.pi * f * secs(1.7))) * bump(1.7, 0.45, 0.28)
    return {"prize_take": (0.34, cave(put(2.9, (0, note(247.5)), (0.35, 0.8 * note(371.25)), (0.75, 0.8 * note(495))), 0.3, 1.2))}


def webs() -> dict:
    """A web line: it snaps like a dry bowstring, and what hung on it comes down: wood on rock, no ring."""
    snap = put(0.4, (0, band(0.03, 900, 4200) * decay(0.03, 0.004)), (0.004, 0.7 * tone(0.3, 420, 150, 0.03)), (0.05, 0.3 * grains(0.2, 8, 700, 2600, 0.14)))
    crash = put(1.1, (0, 1.2 * tone(0.5, 95, 34, 0.09)), (0, 0.9 * band(0.3, 140, 1300) * decay(0.3, 0.035)), (0.03, 0.6 * grains(0.7, 26, 250, 1700, 0.5)))
    return {"thread_snap": (0.5, cave(snap, 0.15, 0.4)), "load_crash": (0.85, cave(crash, 0.25, 0.8))}


def voices() -> dict:
    """Heard from afar, and they loop: the sexton's wings (2 s) and the prize's one held note (8 s, 330 Hz; the game pitches it)."""
    t = secs(8.0)
    swell = lambda k, p: 0.72 + 0.28 * np.sin(2 * np.pi * (k * t / 8 + p))
    note = np.sin(2 * np.pi * 330 * t) * swell(2, 0) + 0.5 * np.sin(2 * np.pi * 330.5 * t) * swell(1, 0.3) + 0.14 * np.sin(2 * np.pi * 660 * t) * swell(3, 0.6) + 0.05 * band(8.0, 250, 900)
    return {"sexton_drone": (0.3, hum(2.0, 92, 92, 380) * (0.8 + 0.2 * np.sin(2 * np.pi * 7 * secs(2.0))) + 0.12 * band(2.0, 90, 500)), "prize_note": (0.22, note),
            "thread_hum": (0.25, hum(2.0, 110, 110, 420) * (0.75 + 0.25 * np.sin(2 * np.pi * 1.5 * secs(2.0))))}


def loops() -> dict:
    """The bed under everything, 16 s round."""
    n = 16.0
    slow = lambda: 0.65 + 0.35 * np.sin(2 * np.pi * (secs(n) * RNG.integers(1, 4) / n + RNG.random()))
    wind = band(n, 70, 380, -0.6) * slow() + 0.22 * band(n, 380, 620) * slow() * slow()
    cold = 0.8 * band(n, 110, 480, -0.5) * slow() + 0.4 * band(n, 620, 940) * slow() * slow() + 0.12 * band(n, 1500, 2600) * slow()
    ember = band(n, 35, 170, -0.5) * slow() + 0.5 * np.roll(grains(n, 90, 900, 4200, n - 0.1), RNG.integers(0, 9999))
    under = band(n, 40, 260, -0.7) * slow() + 0.15 * drops(n, 60, n - 0.2, 180, 520)
    return {"bed_wind": (0.3, wind), "bed_cold": (0.3, cold), "bed_ember": (0.32, ember), "bed_under": (0.4, under)}


def save(name: str, peak: float, x: np.ndarray, loop: bool, tmp: Path) -> int:
    x = x - x.mean()
    if not loop:                                    # cut the silence at the end, and let go softly
        last = np.nonzero(np.abs(x) > 0.004 * np.abs(x).max())[0][-1]
        x = x[:max(last, int(0.21 * RATE))]
        k = min(len(x) // 4, int(0.05 * RATE))
        x[-k:] *= np.linspace(1, 0, k)
    x = x * peak / np.abs(x).max()
    wav, ogg = tmp / "s.wav", OUT / f"{name}.ogg"
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).round().astype("<i2").tobytes())
    subprocess.run([tool("ffmpeg"), "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "2",
                    "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(ogg)], check=True)
    return ogg.stat().st_size


def main() -> None:
    with tempfile.TemporaryDirectory() as d:
        total = 0
        for group, loop in [(sounds(), False), (loops(), True), (beasts(), False), (sexton(), False), (prize(), False), (voices(), True), (webs(), False)]:
            for name, (peak, x) in group.items():
                if sys.argv[1:] and not name.startswith(tuple(sys.argv[1:])):
                    continue
                size = save(name, peak, x, loop, Path(d))
                total += size
                print(f"{name}: {len(x) / RATE:.2f} s, {size // 1024} KB")
        print(f"{total // 1024} KB in all")


if __name__ == "__main__":
    main()
