# Shadowfall redesign: the one standard (2026-12-19)

The ask: "redesign the visuals and solidify that; Emberhold and all its lands; each cave; completely redesign
the caves; there is so much empty space and playability is not enjoyable." The player is a teenager or an
adult who plays games (user, 2026-12-29: "tough but fair"; [difficulty.md](difficulty.md) has the plan and the playtest table).
Baseline to beat: [before.md](before.md). Checker: `shadowfall/tools/redesign_check.py` (its `CAVE` and `LAND`
tables are these numbers; change both together).

## (a) Caves

A screen = 30 × 17 squares (one 960 × 540 view). The route = the shortest way S → lever → (s) → * → E.

**Rules**
1. **Every screen has something to do**: a pickup, a foe, a jump, a secret. No sky you only look at: fill it
   with rock, or put a ledge path with gems in it.
2. **Beats: teach → test → reward.** One idea per cave (its `about:` line names it). Teach it over safe floor,
   test it over a hazard, then pay out: a chest `T` or a gem run `$$$`. 3-5 beats per cave, each harder.
3. **Back at the fight in 20-30 s**: a shrine `C` before each hard beat, and never more than 70 route squares
   without one. A spring `u` after a hard beat, 0-2 a cave.
4. **Gems lead the way**: the next `$` is always in view, on the line the kid should jump.
5. **Fair hazards and foes**: every hit can be seen coming and avoided. No foe or trap on a blind landing (after
   a drop, a jump or a ladder top), at a door or at a respawn point; zombies and skeletons stand on flat floor
   3 wide; a spider hangs where its thread shows. Foes are placed to matter: a bridge end, the far side of a
   gap, covering a ladder top. Jets go with spike traps (timing); wide runs get a crumbly ledge or platform.
7. **An optional hard room** with a chest, where the layout has a side pocket.
6. **Fixed spawn and exit**: one `S` and one `E`, both on floor; S stays bottom-left as today (the Mine door and
   the map depend on them); one `*` (shadow caves also one `s`). Keep `theme:`, `land:`, `stone:`, `needs:`.

**Targets** (FAIL if broken)

| Number | Target | Why |
|---|---|---|
| air: `.` in one screen | ≤ 60 % | "so much empty space" |
| empty: air with only air 2 squares round it, one screen | ≤ 10 % | same |
| quiet: route with nothing to do within 2 squares | ≤ 10 squares | no dead walk |
| gap: route with no pickup `$ T * s` within 2 squares | ≤ 20 squares | gems lead the way |
| pickups / kinds of thing per screen the route crosses | ≥ 3 / ≥ 3 | variety |
| foes on the first screen | ≤ 2 (castle ≤ 3) | the first screen teaches |
| plain hazard run (no ledge, platform or vine in the 5 rows above) | ≤ 4 wide | the jump is 4 |
| back: route with no shrine `C` within 3 squares | ≤ 70 squares | a death costs 20-30 s |
| guard: foes within 4 columns, hazards within 2, of `S C E D` (rows -1..+1) | none | no hit at a door or a respawn |
| flat: `z` and `k` on floor 3 wide | yes | not on a landing square |
| size, mine caves / stone caves | 800-2000, 14-30 tall / 1500-3200 | 2-6 screens |
| `S`, `E`, `*` (castle: `S`, `D`, `K` or `L`) | one each, on floor | |
| beatable | robot: yes | every cave must still be beatable |

**By how far into the game** (the cave's `land:` line; `TEEN` in the checker)

| Tier | Lands | Foes in the cave | Most foes a screen | Widest hazard run (any) | Average player, tries |
|---|---|---|---|---|---|
| first | Emberhold | ≥ 2 | 3 | ≥ 2 | 1-2 |
| early | Weepingwold, Hollowcrown | ≥ 3 | 3 | ≥ 3 | 1-3 |
| mid | Drowned Mere, Wintermarch | ≥ 5 | 4 | ≥ 4 | 2-5 |
| late | Cinder Wastes, Mirefen, the Umbral Reach | ≥ 7 | 5 | ≥ 5 | 3-8 |
| castle | the Shadow Castle | ≥ 8 | 6 | ≥ 5 | 3-8 |

Tries are measured, not checked: `sh shadowfall/tools/playtest/tries.sh avg "1 2 3" <place>` (the average
player: reacts in 200-300 ms, small mistakes, learns from each knockout) and `... pro 1 <place>`.

**Tiles: only these** (`levels/README.md`, `shadowfall/caves/README.md`; no new letters, no engine changes)

| Kind | Letters |
|---|---|
| ground | `#` rock · `.` air · `B` cracked rock · `I` ice · `F` secret wall |
| pickups | `$` gem · `T` chest · `*` diamond / Light Stone · `s` Sun Shard (shadow caves) |
| jump | `=` ledge · `-` crumbly ledge · `o` mushroom · `M` geyser · `P` `U` moving platforms · `R` swinging vine |
| climb | `H` ladder · `V` vine · `%` climbing wall (needs climb) |
| hazards | `^` spikes · `A` spike trap · `!` fire · `~` lava · `J` flame jet · `n` shadow thorns · `lava rises: yes` |
| foes | `z` Zombie · `k` Skeleton · `c` Ember Skull · `x` Spider |
| doors, rest | `S` `E` · `L` lever + `G` gate · `>` `<` one-way door · `C` shrine · `u` spring |

Not in caves: `K D + i w f` (castle). No water letter, so no swim rooms. Jump = 2 up, 4 across; README
"Tips the robot taught us" still holds. Powers only as the cave's `needs:` line allows.

## (b) Visual bible: Emberhold and the 9 lands

**One painted style everywhere** (`shadowfall/realm/gemini/STYLE.txt`, the Gemini hero and the painted monsters
in `shadowfall/art/sheets/`): hand-painted pixel art, crisp pixels, a 1-px dark outline on anything you touch,
3 shading steps, light from the top-left, muted earthy colour with **one accent per land**, no blur, no photo
texture, no text. Top-down 3/4 on the map, side view in caves. Dark, never gory.

**"Solidify" means**: (1) every land is `ground: painted` and every screen passes the land targets; (2) no
placeholder or missing prop, no code-drawn tile beside a painted prop; (3) a land uses its own kit and its one
accent, so two lands never look alike (the report found 54 look-alike screens); (4) bright enough for 7-8: at
gloom stage 1 a screenshot is ≤ 45 % near-black and mean brightness ≥ 0.20 (27 of 74 screens fail today);
(5) each cave has a painted backdrop in its land's palette (`levels/polish/<cave>/painted.webp`), blocks unchanged.

| # | Land | Mood | Ground → accent (Shadowfall 32) | Prop kit (`shadowfall/realm/props/`) |
|---|---|---|---|---|
| 1 | Emberhold | the last warm hearth | moss `2f6142`, earth `74482f` → gold `f7c64a` | cottage_a/b, tavern, smithy, well, lamppost, campfire, fence, cart, flowers, bush, oak, pine, fallen_log, rocks |
| 2 | Weepingwold | wet, grieving forest | deep moss `1f4031`, leaf earth `4a2f25` → `8bbd5a` | weepingwold_ willow, grieving_oak, hollow_stump, toadstools, standing_stone, woodcutter_hut |
| 3 | Hollowcrown | windy heath of fallen kings | heath olive, road grey `9c93b0` → banner red `c23a3a` | hollowcrown_ pillar, statue, banner, broken_tower, fallen_arch, heather, throne |
| 4 | Drowned Mere | black water, far bells | water `0f1d33`-`2c5a85` → `8fd0e0` | drowned_mere_ reeds, sunken_spire, drowned_statue, stilt_house, dock, sea_crag, lighthouse |
| 5 | Shadowgate | the silent gate island | ink `1a1626`, black turf → violet `a04ce0` | shadowgate_ portal_arch, rune_brazier, broken_pillar, watcher_statue, black_crag |
| 6 | Wintermarch | hard, bright cold | snow `d6d0e0`, ice `8fd0e0` → brazier `f0784a` | wintermarch_ snow_pine, ice_crag, snow_drift, rune_stone, brazier, longhouse, ice_fortress |
| 7 | Cinder Wastes | ash and old fire | ash `4a2f25`, basalt `2b2540` → ember `f0784a` | cinder_wastes_ lava_crack, charred_tree, obsidian_crag, beast_skull, ash_shrine, forge_temple, wyrm_ribs |
| 8 | Mirefen | fog and a far lantern | bog `1f4031`, mud `2a1b17` → wisp `fff2a8` | mirefen_ hag_tree, mire_crag, boardwalk, wisp_lantern, sunken_idol, stilt_hut, hag_hut |
| 9 | Umbral Reach | the land with no dawn | ink `0b0a12`-`463d5e` → violet `5a1f78` | umbral_reach_ shadow_tree, shadow_crag, wisp_fire, king_banner, ruined_shrine, ruined_arch, weeping_throne |

Shared by all: `mine_mouth`, `waystone`, the gates (`ivy_cliff`, `rubble_heap`, `shadow_thorns`, `riven_boulder`).

**Map density** (per screen with ≥ 100 of the land's squares)

| Number | Target |
|---|---|
| bare: squares with no prop or feature tile within 3 squares | ≤ 10 % |
| dress: props + half the forest `F` and crag `X` squares, per 100 squares | ≥ 6 |
| props: hand-placed `prop:` lines per 100 squares (15 on a full screen) | ≥ 3 |
| kinds: different props on the screen | ≥ 6 |
| own: props from the land's kit (not counting mine_mouth, waystone) | ≥ 50 % |
| `ground: painted`; every prop has a file in `props/` | yes |

Compose each screen: one landmark or cluster (a hut + fence + cart), a path that leads to it, 2-3 small groups
of 3 (tree, bush, rock), and a clear walking lane 2 squares wide. Water and ice count as ground: dress them
(crags, spires, reeds, drifts). Never cover `M S L H T + P`. Don't change the letters (gates, Mines, paths
are tested); add and move `prop:` lines.

## (c) How a builder verifies

```sh
PY=~/try-shadowfall/.pixi/envs/default/bin/python
$PY shadowfall/tools/redesign_check.py --no-solve levels/caves/03_blue_lvl_1.txt   # while drawing (instant)
$PY shadowfall/tools/redesign_check.py levels/caves/03_blue_lvl_1.txt levels/realm/2_weepingwold.txt   # before the PR: must print PASS (exit 0)
$PY -m pytest -q -n 4 tests                                                        # the suite stays green
```

- **Done** = PASS for every file you own, and no number worse than its row in `before.md`. Put the
  before → after rows in your PR.
- **beat = hand** (the robot has no dash, swim or double jump; today only stone 7): play it once in Godot
  (`godot --path shadowfall --audio-driver Dummy -- --scene=cave --file=stone/2_the_weeping_deep.txt`) and say so
  in the PR, or add it to `shadowfall/caves/tests/test_cave_robot.gd`. All 37 files with the robot take about 7 minutes.
- **Look**: one screenshot per screen or cave you changed, at gloom 1:
  `godot --path shadowfall --audio-driver Dummy -- --scene=overworld --shot=/abs/x.png --gloom=1 --cell=c,r`.
- **Heavy jobs**: Godot (screenshots, tests, play) and mflux are OK by day, but always through
  `~/local-art-test/tools/heavy.sh <command>`: one at a time across all agents (RAM). Always `--audio-driver Dummy`.
- **Art**: never commit the user's art; the repo's props stay as they are. One agent per file; keep the
  user's hand edits; one PR per land or cave set into `phase-2`; auto-merge merges it, never by hand.
