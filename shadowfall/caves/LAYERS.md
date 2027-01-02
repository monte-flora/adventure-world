# Cave layers: depth, natural outlines, set pieces, light and life

Optional, per cave. A cave without `scene.json` (or without its pictures) looks exactly as before, so tests
and the web build work without any painted art. Code: `caves/cave_layers.gd` (one call at the end of
`CaveScene.build`); pictures: `tools/cave_layers.py`; filming: `tools/cave_film.tscn`. Pilot: caves 01 and 02
(`docs/teen/redesign/under_emberhold.md`).

## Files, in `levels/polish/<cave>/`

| File | In git | What |
|---|---|---|
| `art.json` | yes | what to paint (words per piece, texture and far view), the colour ramps, how the rock is drawn |
| `scene.json` | yes | what the game shows, back to front: layers, set pieces, lines, lights, shafts, specks |
| `painted.webp` | no | the flat picture of it all: a play copy with older code shows this; it also hides the `# F =` tiles |
| `layers/*.webp`, `pieces/*.webp`, `raw/*.png` | no | built / cut / painted on this Mac |

The layers are used only when `painted.webp`, `scene.json` and every picture in `"layers"` are there and
`"size"` is the cave's size in squares. A missing set piece is skipped.

## scene.json (positions in squares: `[col, row]`, fractions allowed; row 26 = the top of row 26)

- `layers`: `{"image", "scroll"}` whole pictures. `scroll` 1 (default) sits on the blocks (the rock, the near
  wall); under 1 it slides slower (far): the picture is then `960 + scroll x (cave width - 960)` px wide.
  `"clip": [c0, r0, c1, r1]` shows it in that part of the cave only (its own far view; let the edges lie in rock).
  An edge in open air: `"soft": [left, top, right, bottom]` squares it melts over, to each side of the clip's edge (0: hard).
- `pieces`: `{"image", "at"}` stands with its bottom middle at `at`; `"hang": true` hangs from `at`. Also
  `scale`, `flip`, `alpha`, `over: true` (on top of the rock; by default a piece is behind the rock's edge), `z: "front"` (in front of the Hero; fades while the Hero is behind it), `scroll`
  (not 1: slides against the cave), `sway` (radians) with `speed` and `brush: true` (the Hero's passing kicks
  it), `shy: px` (a little creature that moves off when you come close and comes back).
  `edge`: `top` | `bottom`: a dark shape close to the camera (use `z: "front"`). It keeps to that edge of the screen, slides by faster than
  the cave and goes when the Hero is at another height; only the top of a low one shows, so it never hides a landing. Such a piece and one with
  `scroll` hold nothing up: a shelf above them still hangs by its roots. `depth: true` marks those ~/local-art-test/depth/depth.py placed.
- `lines`: `{"from", "to", "color", "width"}` a rope or chain.
- `lights`: `{"at", "radius", "color", "alpha", "flicker"}` a pool of light (added on top, no collision).
- `shafts`: `{"at", "size": [w, h], "color", "alpha"}` a shaft of light falling from `at`.
- `motes`: `{"rect": [col, row, w, h], "kind": dust | firefly | ember | drip, "count", "color", "alpha"}`.

Rules: front pieces never cover a pickup, a hazard or a monster's floor; keep them short and on ceilings and
thick rock. What you see must match where you can stand within a quarter square: the builder keeps every
top you stand on flat. Don't repaint things the tile sheet draws (lava, spikes, chests, ladders, gems).

## art.json and the builder

```sh
~/local-art-test/tools/heavy.sh python3 shadowfall/tools/cave_layers.py paint 01_the_easy_moss_cave      # mflux, ~15 s a picture
python3 shadowfall/tools/cave_layers.py build 01_the_easy_moss_cave    # pieces/, layers/, painted.webp
python3 shadowfall/tools/cave_layers.py sheet 01_the_easy_moss_cave /tmp/sheet.png
~/local-art-test/tools/heavy.sh godot --path shadowfall --audio-driver Dummy res://tools/cave_film.tscn -- \
    --file=caves/01_the_easy_moss_cave.txt --out=/tmp --shots="start:3,25;hearth:44,19"
```

- `paint`: `name: {"kind": piece | texture | wide, "words", "w": width in game px, "seed", "size", "parts",
  "crop", "tint", "light", "alive"}`. Pieces are painted alone on magenta and cut out; never a whole level.
- `terrain`: the rock from the cave's `#` squares: `texture` + `ramp` (5-6 colours, dark to light), `rim`
  (px of lit edge), `deep` (how dark inside), `wobble` (0 = straight, built walls), `cap` (moss on top),
  `strands` (hanging below), `ledge` (the `=` beams). `regions: [{"rect": [c0, r0, c1, r1], ...}]` give a part
  of the cave another material.
- `walls`: `{"rect", "texture", "ramp", "light", "edge", "open"}` a near back wall for rooms that were built.
- `back`: far layers: `{"name", "scroll", "image" (a wide painting), "tint", "light", "pieces"}`. `"view": [col, row]` and
  `"w"` (px): the painting is that wide and its middle shows when you stand there (else it covers the whole layer).

Web: everything is at 1 game pixel (a 72 x 27 cave: rock 2304 x 864, far layers about 1300 x 620); keep any
picture under 4096 px a side and a cave's pictures under about 2 MB.
