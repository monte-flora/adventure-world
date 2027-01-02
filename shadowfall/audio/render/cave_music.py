"""The caves' music: slow, sad and quiet, for violin, flute, harp, low strings and a soft drum.

    pixi run -e music render-caves [tune ...]

One tune per cave (`music: <name>` in its level file) and one per land for the caves that have none yet
(CaveSound.tune_of). Each is a loop of a minute or more: chords (one a bar), a melody in turns between two
instruments, harp and a soft beat. Written below as text, played on the same SoundFont as render_music.py, saved as
audio/music/cave_<name>.ogg (one stem: a cave has no gloom layer, the low-pass does that).

A new cave: add a TUNES entry, run this, commit the .ogg. Melody text: "A4:2 C5:1 r:1" = note:beats, `|` is a bar.
"""
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np

import render_music as rm
from render_music import BASSES, BELLS, CELESTA, CELLO, CHOIR, HARP, PPQ, RATE, SLOW_STRINGS, TAIKO, VIOLIN, midi_note, track

FLUTE, PAN_FLUTE, MUSIC_BOX, DRUM = (0, 73), (0, 75), (0, 10), (8, 116)
LOUD, PEAK = 0.1, 0.6                         # under the old tunes' 0.13: the steps and the drips are heard over it
VEL = {VIOLIN: 66, FLUTE: 70, PAN_FLUTE: 68, CELLO: 82, HARP: 46, MUSIC_BOX: 40, CELESTA: 36}

# beats: of the drum, in the bar -> how hard (1 = the soft full stroke)
HEART = {0: 1.0, 0.5: 0.55}
WALTZ = {0: 0.9, 2: 0.45}
MARCH = {0: 1.0, 1.5: 0.4, 2: 0.7}
SLOW = {0: 0.9}

TUNES = {
    # Something old is growing down here. Flute over roots of strings; the violin answers.
    "the_taproot": dict(bpm=60, bar=3, beat=HEART, every=2, pluck=HARP, pad=SLOW_STRINGS,
        chords="Dm Dm C C Am Am Dm Dm F F C C Gm Gm Am Am Dm Dm Bb Bb Gm Am Dm Dm",
        parts=[(FLUTE, "r:3 | A4:2 D5:1 | E5:2 C5:1 | G4:3 | A4:1 C5:1 E5:1 | D5:2 C5:1 | A4:3 | r:3 |"
                       "r:24 | D5:2 F5:1 | A5:2 G5:1 | F5:2 D5:1 | A#4:3 | r:12"),
               (VIOLIN, "r:24 | F4:2 A4:1 | C5:3 | E5:2 D5:1 | C5:2 G4:1 | A#4:2 D5:1 | G5:2 F5:1 | E5:3 | r:3 |"
                        "r:12 | G4:1 A#4:1 D5:1 | C5:2 E5:1 | D5:3 | r:3")]),
    # A house with nobody in it: a cradle song, a music box that still turns.
    "the_root_cellars": dict(bpm=54, bar=4, beat=SLOW, every=1, pluck=MUSIC_BOX, pad=SLOW_STRINGS,
        chords="Am F C G Am F Dm E F C Dm Am F C E Am",
        parts=[(VIOLIN, "E5:3 D5:1 | C5:2 A4:2 | G4:3 E4:1 | D5:3 r:1 | C5:2 B4:1 A4:1 | F4:3 A4:1 | D5:2 F5:1 E5:1 | E5:2 G#4:2 |"
                        "r:16 | F5:2 E5:1 C5:1 | G4:3 E5:1 | D5:1 C5:1 B4:2 | A4:3 r:1"),
               (FLUTE, "r:32 | A5:2 G5:1 F5:1 | E5:3 C5:1 | D5:2 F5:2 | E5:4 | r:16")]),
    # A prison and a watch: a cello under voices, a far bell, a slow march.
    "the_crumbling_vigil": dict(bpm=50, bar=4, beat=MARCH, every=1, pluck=None, pad=CHOIR, bell="E4",
        chords="Em Em F Em Am Am Dm Em C G Am Em F F Em Em",
        parts=[(CELLO, "E3:3 G3:1 | B3:4 | A3:2 C4:2 | B3:4 | C4:2 E4:2 | D4:1 C4:1 A3:2 | F3:3 A3:1 | G3:2 E3:2 | r:32"),
               (VIOLIN, "r:32 | E5:3 G5:1 | D5:4 | C5:2 A4:1 C5:1 | B4:4 | r:16"),
               (FLUTE, "r:48 | A4:2 C5:2 | F5:3 E5:1 | B4:4 | r:4")]),
    # A hall whose lanterns are dead: slow steps under a low cello, a violin far down it, and much silence.
    "the_lampless_walk": dict(bpm=52, bar=4, beat=MARCH, every=2, pluck=None, pad=SLOW_STRINGS, bell="D4",
        chords="Dm Dm Gm Dm Bb F Gm Am Dm Dm C Gm Bb Am Dm Dm",
        parts=[(CELLO, "D3:3 F3:1 | A3:4 | G3:2 A#3:2 | A3:4 | r:16 | F3:2 D3:2 | A3:3 G3:1 | E3:2 G3:2 | D3:4 | r:16"),
               (VIOLIN, "r:16 | D5:3 F5:1 | C5:4 | A#4:2 D5:2 | E5:4 | r:16 | D5:2 A#4:2 | C5:3 A4:1 | D5:4 | r:4")]),
    # The last hearth under everything, cold: a cradle song on a music box, a flute that remembers it. The one tune down here that is nearly warm.
    "the_low_hearth": dict(bpm=54, bar=3, beat=SLOW, every=2, pluck=MUSIC_BOX, pad=SLOW_STRINGS,
        chords="F F Dm Dm Bb Bb C C F F Am Am Bb C F F Dm Dm Gm Gm Bb C F F",
        parts=[(FLUTE, "A4:2 C5:1 | F5:3 | E5:2 D5:1 | A4:3 | A#4:2 D5:1 | F5:2 D5:1 | C5:3 | r:3 |"
                       "r:24 | F5:2 E5:1 | D5:3 | A#4:2 D5:1 | G4:3 | A#4:1 D5:1 F5:1 | E5:2 C5:1 | F5:3 | r:3"),
               (VIOLIN, "r:24 | C5:2 F5:1 | A5:3 | G5:2 E5:1 | C5:3 | D5:2 A#4:1 | G4:2 C5:1 | A4:3 | r:3 | r:24")]),
    # Looms in the dark: harp threads that go round and round, a violin that lets each one down; the flute looks for the way home.
    "loomways": dict(bpm=63, bar=3, beat=HEART, every=2, pluck=HARP, pad=SLOW_STRINGS,
        chords="Cm Cm Ab Ab Fm Fm G G Cm Cm Eb Eb Bb Bb Fm G Ab Ab Eb Eb Fm G Cm Cm",
        parts=[(VIOLIN, "G5:2 F5:1 | D#5:3 | D#5:2 D5:1 | C5:3 | G#4:2 C5:1 | F5:2 D#5:1 | D5:3 | r:3 |"
                        "r:24 | C5:2 D#5:1 | G#5:3 | G5:2 D#5:1 | A#4:3 | G#4:1 C5:1 F5:1 | D5:2 B4:1 | C5:3 | r:3"),
               (FLUTE, "r:24 | D#5:2 G5:1 | C6:3 | A#5:2 G5:1 | D#5:3 | F5:2 D5:1 | A#4:3 | C5:2 G#5:1 | G5:3 | r:24")]),
    # A dry well that remembers water: the tune comes down a stair, a step at a time, and never quite reaches the floor.
    "stair": dict(bpm=50, bar=4, beat=SLOW, every=2, pluck=HARP, pad=SLOW_STRINGS,
        chords="Fm Fm C# Ab Bbm Fm C C Ab Eb Bbm Fm C# C Fm Fm",
        parts=[(VIOLIN, "C6:3 A#5:1 | G#5:4 | G#5:2 F5:2 | D#5:4 | r:16 | C5:2 D#5:2 | G5:3 D#5:1 | F5:2 C#5:2 | C5:4 | r:16"),
               (FLUTE, "r:16 | C#5:2 A#4:2 | C5:3 G#4:1 | G4:2 A#4:2 | E5:4 | r:16 | G#5:2 F5:2 | E5:2 G5:2 | F5:4 | r:4")]),
    # ----- one per land, until each of its new caves has its own -----
    "weepingwold": dict(bpm=66, bar=3, beat=WALTZ, every=2, pluck=HARP, pad=SLOW_STRINGS,   # everything falls
        chords="Gm Gm Eb Eb Cm Cm D D Gm Gm Bb Bb F F Cm D Eb Eb Bb Bb Cm D Gm Gm",
        parts=[(VIOLIN, "D5:2 C5:1 | A#4:3 | G5:2 F5:1 | D#5:3 | C5:2 D#5:1 | D5:1 C5:1 G4:1 | A4:3 | r:3 | r:24 |"
                        "G5:2 D#5:1 | A#4:3 | D5:2 F5:1 | D5:3 | D#5:1 D5:1 C5:1 | A4:2 F#4:1 | G4:3 | r:3"),
               (FLUTE, "r:24 | A#5:2 A5:1 | G5:3 | F5:2 D5:1 | A#4:3 | C5:2 F5:1 | A5:2 F5:1 | D#5:2 C5:1 | D5:3 | r:24")]),
    "hollowcrown": dict(bpm=56, bar=4, beat=MARCH, every=2, pluck=HARP, pad=SLOW_STRINGS,   # a guard with no king
        chords="Cm Ab Eb Bb Cm Fm G G Ab Eb Fm Cm Ab Bb Cm Cm",
        parts=[(VIOLIN, "G4:3 C5:1 | D#5:2 C5:2 | A#4:3 G4:1 | F4:4 | D#5:2 D5:1 C5:1 | G#4:2 C5:2 | B4:4 | r:4 | r:16 |"
                        "D#5:2 C5:2 | D5:2 F5:2 | C5:4 | r:4"),
               (FLUTE, "r:32 | C5:2 D#5:2 | G5:3 D#5:1 | F5:2 G#5:2 | G5:4 | r:16")]),
    "drowned_mere": dict(bpm=72, bar=3, beat=WALTZ, every=2, pluck=HARP, pad=SLOW_STRINGS, bell="F#4",   # bells under water
        chords="F#m F#m D D A A E E F#m F#m D D Bm Bm C# C# D D A A Bm C# F#m F#m",
        parts=[(FLUTE, "C#5:3 | A4:2 B4:1 | A4:3 | F#4:3 | E5:3 | C#5:2 D5:1 | B4:3 | r:3 | r:24 |"
                       "A5:2 F#5:1 | D5:3 | E5:2 C#5:1 | A4:3 | B4:1 C#5:1 D5:1 | C#5:2 G#4:1 | F#4:3 | r:3"),
               (VIOLIN, "r:24 | F#5:2 E5:1 | C#5:3 | D5:2 F#5:1 | A5:3 | B4:2 D5:1 | F#5:2 D5:1 | F5:3 | r:3 | r:24")]),
    "wintermarch": dict(bpm=50, bar=4, beat=SLOW, every=2, pluck=CELESTA, pad=SLOW_STRINGS,   # cold, high, far apart
        chords="Bm Bm G G Em Em F# F# G D Em Bm G A Bm Bm",
        parts=[(VIOLIN, "r:4 | F#5:4 | D5:3 B4:1 | G5:4 | E5:2 G5:2 | B5:3 A5:1 | F#5:4 | r:4 | r:16 |"
                        "B4:2 D5:2 | C#5:2 E5:2 | D5:1 C#5:1 B4:2 | r:4"),
               (FLUTE, "r:32 | D5:2 B4:2 | A4:4 | G4:2 B4:1 E5:1 | D5:4 | r:16")]),
    "cinder_wastes": dict(bpm=58, bar=4, beat=MARCH, every=1, pluck=None, pad=SLOW_STRINGS,   # ash, and a drum
        chords="Dm Dm Eb Dm Gm Gm Eb A Bb F Gm Dm Eb Eb A Dm",
        parts=[(CELLO, "D3:3 F3:1 | A3:4 | G3:2 A#3:2 | A3:3 F3:1 | G3:2 D4:2 | A#3:3 A3:1 | G3:2 D#3:2 | E3:4 | r:32"),
               (FLUTE, "r:32 | D5:2 F5:2 | C5:3 A4:1 | A#4:2 D5:2 | A4:4 | r:16"),
               (VIOLIN, "r:48 | G4:2 A#4:2 | D#5:3 D5:1 | C#5:4 | D5:3 r:1")]),
    "mirefen": dict(bpm=54, bar=3, beat=HEART, every=2, pluck=HARP, pad=CHOIR,   # a pipe in the fog
        chords="Em Em C C Am Am B B Em Em G G D D Am B C C G G Am B Em Em",
        parts=[(PAN_FLUTE, "B4:2 C5:1 | B4:3 | G4:2 A4:1 | G4:3 | C5:2 B4:1 | A4:3 | F#4:3 | r:3 | r:24 |"
                           "E5:2 G5:1 | E5:3 | B4:2 D5:1 | B4:3 | A4:1 C5:1 E5:1 | D#5:2 B4:1 | E4:3 | r:3"),
               (VIOLIN, "r:24 | E5:2 F#5:1 | G5:3 | D5:2 B4:1 | G4:3 | F#4:2 A4:1 | D5:3 | C5:2 E5:1 | D#5:3 | r:24")]),
    "umbral_reach": dict(bpm=46, bar=4, beat=HEART, every=1, pluck=None, pad=CHOIR, bell="A3",   # his motif, on one violin
        chords="Am Am F Dm Am Am E E F C Dm Am Bb Bb E Am",
        parts=[(VIOLIN, "A4:3 G#4:1 | F4:2 D#4:2 | E4:4 | r:4 | A4:2 C5:1 E5:1 | D5:2 B4:2 | B4:4 | r:4 | r:16 |"
                        "A#4:2 D5:2 | F5:3 D5:1 | E5:2 G#4:2 | A4:4"),
               (FLUTE, "r:32 | F5:2 E5:1 C5:1 | G4:4 | A4:2 D5:2 | C5:4 | r:16")]),
}

ROOTS = {"C": 0, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}


def chord(name: str) -> list[int]:
    """[bass, then three notes around middle C], so one chord moves to the next by small steps."""
    minor = name.endswith("m")
    root = ROOTS[name.removesuffix("m")]
    tones = [root, root + (3 if minor else 4), root + 7]
    return [36 + root if root < 9 else 24 + root] + sorted(55 + (t - 55) % 12 for t in tones)


def melody(text: str) -> list[tuple[float, float, str]]:
    out, at = [], 0.0
    for tok in text.replace("|", " ").split():
        note, beats = tok.split(":")
        if note != "r":
            out.append((at, float(beats), note))
        at += float(beats)
    return out


def length(text: str) -> float:
    return sum(float(t.split(":")[1]) for t in text.replace("|", " ").split())


def midi(name: str, t: dict) -> tuple[bytes, float]:
    rng = np.random.default_rng(sum(map(ord, name)))
    bar, chords = t["bar"], t["chords"].split()
    beats = bar * len(chords)
    for _, text in t["parts"]:
        assert length(text) == beats, f"{name}: a part is {length(text)} beats long, want {beats}"
    end = int((beats + 8) * PPQ)
    tracks = [track([(0, b"\xff\x51\x03" + int(60e6 / t["bpm"]).to_bytes(3, "big")), (end, b"\xff\x01\x03end")])]
    free = [c for c in range(16) if c != 9]

    def voice(preset, pan, reverb) -> tuple[int, list]:
        ch = free.pop(0)
        return ch, [(0, bytes([0xB0 | ch, 0, preset[0]])), (0, bytes([0xC0 | ch, preset[1]])), (0, bytes([0xB0 | ch, 7, 110])),
                    (0, bytes([0xB0 | ch, 10, round(64 + 63 * pan)])), (0, bytes([0xB0 | ch, 91, reverb]))]

    def play(ev, ch, note, vel, at, dur, loose=0.012) -> None:
        on = max(0, int((at + rng.normal(0, loose)) * PPQ))
        v = int(np.clip(vel + rng.integers(-4, 5), 1, 120))
        ev.extend([(on, bytes([0x90 | ch, note, v])), (on + max(30, int(dur * PPQ)), bytes([0x80 | ch, note, 0]))])

    # the melody, leaning into every long note and letting it go
    for i, (preset, text) in enumerate(t["parts"]):
        ch, ev = voice(preset, [-0.3, 0.3, 0.1][i], 105)
        for at, dur, note in melody(text):
            play(ev, ch, midi_note(note), VEL[preset], at, dur * 0.97)
            for k in range(9):
                swell = 78 + 40 * np.sin(np.pi * min(1.0, (k / 8) ** 0.7)) * min(1.0, dur / 2)
                ev.append((int((at + dur * k / 9) * PPQ), bytes([0xB0 | ch, 11, int(swell)])))
        tracks.append(track(ev))
    # chords: held while they stay the same
    runs, i = [], 0
    while i < len(chords):
        n = 1
        while i + n < len(chords) and chords[i + n] == chords[i]:
            n += 1
        runs.append((i * bar, n * bar, chord(chords[i])))
        i += n
    ch, ev = voice(t["pad"], -0.15, 110)
    low, lev = voice(CELLO, 0.2, 90)
    deep, dev = voice(BASSES, 0.0, 80)
    for at, dur, notes in runs:
        for n in notes[1:]:
            play(ev, ch, n, 44 if t["pad"] != CHOIR else 50, at, dur * 1.02)
        play(lev, low, notes[0] + 12, 48, at, dur)
        play(dev, deep, notes[0], 44, at, dur)
    tracks += [track(ev), track(lev), track(dev)]
    # the harp (or music box): broken chords, with a breath at the end of every other bar
    if t["pluck"]:
        ch, ev = voice(t["pluck"], 0.45, 120)
        shape = [0, 2, 3, 1, 3, 2, 1, 2] if bar == 4 else [0, 2, 3, 1, 3, 2]
        up = 12 if t["pluck"] != HARP else 0
        for b, c in enumerate(chords):
            notes = chord(c)
            notes[0] += 12 + up
            for k, step in enumerate(shape):
                if (b % 2 == 1 and k >= bar) or (up and k % 2 == 1):
                    continue
                play(ev, ch, notes[step] + (up if step else 0), VEL[t["pluck"]] - 2 * k, b * bar + k / 2, 1.5, 0.02)
        tracks.append(track(ev))
    ch, ev = voice(DRUM, 0.0, 95)
    tk, tev = voice(TAIKO, 0.1, 100)
    for b in range(0, len(chords), t["every"]):
        for at, hard in t["beat"].items():
            play(ev, ch, 36, 58 * hard, b * bar + at, 1.5)
            if hard < 0.8:
                play(tev, tk, 41, 44 * hard, b * bar + at, 0.8)
    tracks += [track(ev), track(tev)]
    if t.get("bell"):
        ch, ev = voice(BELLS, -0.5, 127)
        for b in range(0, len(chords), 8):
            play(ev, ch, midi_note(t["bell"]), 34, b * bar, 4)
        tracks.append(track(ev))
    return b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks), PPQ) + b"".join(tracks), beats * 60 / t["bpm"]


def main() -> None:
    sf = rm.soundfont()
    rm.OGG_QUALITY = "1"
    with tempfile.TemporaryDirectory() as d:
        tmp = Path(d)
        for name in sys.argv[1:] or TUNES:
            data, seconds = midi(name, TUNES[name])
            (tmp / "t.mid").write_bytes(data)
            x = rm.fold_loop(rm.render(tmp / "t.mid", tmp / "t.wav", sf), round(seconds * RATE))
            x -= x.mean(axis=0)
            x *= min(LOUD / np.sqrt(np.mean(x ** 2)), PEAK / np.abs(x).max())
            ogg = rm.OUT / f"cave_{name}.ogg"
            rm.save_ogg(x, ogg, tmp)
            print(f"{ogg.name}: {seconds:.1f} s, rms {np.sqrt(np.mean(x ** 2)):.3f}, peak {np.abs(x).max():.2f}, "
                  f"{ogg.stat().st_size // 1024} KB, seam {np.abs(x[0] - x[-1]).max():.4f}")


if __name__ == "__main__":
    main()
