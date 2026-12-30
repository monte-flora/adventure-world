# Shadowfall difficulty pass: tough but fair (2026-12-29)

The user: "I want this game for teenages to adults." and "tough but fair". You die, you see why, you are back
at the fight in 20-30 s, and you do better. This replaces the 7-8 year old targets of GUIDE.md (a).

**Fairness rules (never broken):** every hit has a warning you can see and an answer; no foe or trap on a blind
landing, at a door or at a respawn point; a death costs at most 20-30 s of walk back; gold is kept.

**Goals** (the playtester, `shadowfall/tools/playtest/tries.sh`): the average player (`--skill=avg`: reacts in
200-300 ms, small timing and aim mistakes, learns 20 % per knockout) beats each early cave in 1-3 tries, each
late cave in 3-8, the King in 4-10. The pro robot (frame-perfect) takes hits late in the game.

## 1. PR #100's easings

| Easing (PR #100) | Was → kid value | Now | Why |
|---|---|---|---|
| The castle square opens the castle | - | **keep** | a bug fix |
| Gold kept after a knockout (`KEEP_GOLD`) | Lost Light → kept | **keep** | fairness rule |
| Castle and cave rewards (`$$$`, chests) | - | **keep** | they lead the way |
| Halfway shrines `C`, springs `u` | - | **keep**, and add one before each hard beat | the 20-30 s rule |
| Guards taken out (castle 1, 5; Sunken Bell) | 3 fewer | **undo**, and more (section 4) | the castle is the exam |
| Zombie: arms up, lunge | 30 f, 7 t/s × 12 f → 45 f, 5.5 × 10 | **tighten**: 36 f (0.6 s), 6.5 t/s × 12 f (1.3 squares) | 0.6 s is 2 reactions; answer: step back, jump it, or strike first |
| Skeleton: bow glow, reload, arrow, keep-away | 72 f, 132 f, 9 t/s, 4 → 120, 180, 6.5, 3 | **tighten**: 84 f (1.4 s), 150 f, 8 t/s, 3.5 | answer: jump, duck behind rock, or reflect it (R) |
| Rising lava | 2 s, 1 t/s → 4 s, 0.6 | **tighten**: 2.5 s, 0.85 t/s | a chase, not a stroll; a ladder climbs 4 t/s |
| The King's phase-1 hit | 2 → 1 heart | **undo**: 2 hearts in every phase | a real final boss; telegraphs unchanged (≥ 30 f) |
| Lantern reach | 130 → 170 px | **tighten**: 150 px | the dark should press; 150 px still shows a jump's landing (4 squares = 128 px) |
| Dark cave ink (`DARK_PLACE`) | 0.75 → 0.55 | **keep** (the light agent's file) | readable beats dark |
| Gloom never past stage 1 (`GLOOM_LIMIT`) | 1.0 → 0.5 | **undo**: 1.0 | the falling dark is the game's clock; stones still push it back |

## 2. The curve, land by land

| # | Land (its power) | Caves (play order) | New danger, built on the power | Foes a screen | Hazard run | Avg tries |
|---|---|---|---|---|---|---|
| 1 | Emberhold (dash) | 01, 02 (pilot, untouched), Vigil | teaches, with bite: one real jump, one zombie in the way | ≤ 3 | ≤ 4 | 1-2 |
| 2 | Weepingwold (climb) | 03, 05, Secret Mine, Weeping Deep | spiders over climbs; first archer across a gap | ≤ 3 | ≤ 4 | 1-3 |
| 3 | Hollowcrown (pound) | 04, 09, Sunken Bell | crumbling floors with a foe waiting below | ≤ 4 | ≤ 5 | 1-3 |
| 4 | Drowned Mere (swim) | 10, 12, Bell Road | moving platforms over long pools; archers on far ledges | ≤ 4 | ≤ 5 | 2-4 |
| 5 | Wintermarch (double jump) | 06, 13, 16, Climb | ice into spikes; skulls over the jump | ≤ 4 | ≤ 6 | 2-5 |
| 6 | Cinder Wastes (flare) | 07, 08, 11, 17, Bellows | flame jets timed with traps; lava escapes | ≤ 5 | ≤ 6 | 3-6 |
| 7 | Mirefen (truesight) | 14, 15, Maw | swings over spikes; mixed packs | ≤ 5 | ≤ 6 | 3-8 |
| 8 | Nightfall | shadow 1-3 | combines them: dark, thorns, packs, lava | ≤ 5 | ≤ 6 | 3-8 |
| 9 | The castle | castle 1-5 | the exam: 8-10 guards a level, an archer at each bridge and ladder top | ≤ 6 | ≤ 6 | 3-8 |
| 10 | The Shadow King | throne | 3 phases, each attack a warning and an answer | - | - | 4-10 |

Early = lands 1-3; late = lands 6-10; lands 4-5 are the ramp (2-5 tries).

## 3. Values, before → after

| Thing | Before | After |
|---|---|---|
| Zombie (3 hp) | tell 45 f, lunge 0.9 squares | tell 36 f, lunge 1.3 squares |
| Skeleton (2 hp) | glow 2 s, an arrow every 3 s at 6.5 t/s | glow 1.4 s, every 2.5 s at 8 t/s |
| Ember Skull (1 hp) | floats 2.2 t/s, flare 1.5 s, blast 2.2 squares | floats 2.6 t/s, flare 1.2 s (72 f) |
| Spider (2 hp) | rear-up 24 f, drops at once | rear-up 30 f (it now hangs over climbs: a clearer tell) |
| Shadow-touched foes (Nightfall caves, the castle) | same as everywhere | +1 hp, tells 20 % shorter (never under 30 f) |
| Rising lava | waits 4 s, 0.6 t/s | waits 2.5 s, 0.85 t/s |
| Spike traps, jets | 1.3 s quiet, 0.9 s up, 0.4 s warning | unchanged (the levels pair them instead) |
| Lantern | 170 px | 150 px |
| Gloom limit | stage 1 | none (stage 3 at full dark) |
| Shadow King: hit | 1 heart (phase 1), 2 (phases 2-3) | 2 in every phase |
| Shadow King: phases | 90 hp, phase 2 at 60 %, 3 at 30 %, crown 3 pogos | tuned in step 6 to 4-10 tries (telegraphs stay ≥ 30 f, punish windows ≥ 0.8 s) |
| Checkpoints | half way | half way and before each hard beat; a shrine never has a foe or trap within 3 squares |

## 4. Levels (inside today's `#` walls where possible)

Foes moved to where they matter (a bridge end, a ladder top, the far side of a jump: never the landing square);
hazard runs widened to 4-6 with a crumbly ledge or platform that needs a jump; jets paired with traps; an
optional hard room with a chest in most caves; a shrine before each hard beat. Caves 01 and 02 are not touched.
Per-file numbers and the before/after playtest table: section 5 (added when the runs are in).
