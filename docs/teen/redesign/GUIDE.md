# Shadowfall redesign: the one standard (2026-12-19)

The ask: "redesign the visuals and solidify that; Emberhold and all its lands; each cave; completely redesign
the caves; there is so much empty space and playability is not enjoyable." The player is 7-8.
Baseline to beat: [before.md](before.md). Checker: `shadowfall/tools/redesign_check.py` (its `CAVE` and `LAND`
tables are these numbers; change both together).

## (a) Caves

A screen = 30 × 17 squares (one 960 × 540 view). The route = the shortest way S → lever → (s) → * → E.

**Rules**
1. **Every screen has something to do**: a pickup, a foe, a jump, a secret. No sky you only look at: fill it
   with rock, or put a ledge path with gems in it.
2. **Beats: teach → test → reward.** One idea per cave (its `about:` line names it). Teach it over safe floor,
   test it over a hazard, then pay out: a chest `T` or a gem run `$$$`. 3-5 beats per cave, each harder.
3. **Rest at half way**: a shrine `C` or a spring `u` by the route, 35-65 % along it. Put one before the
   hardest beat too (kids quit after 3 knockouts: Secret Mine, Fire Mountain).
4. **Gems lead the way**: the next `$` is always in view, on the line the kid should jump.
5. **Kind hazards**: 2 safe squares between hazard runs; a hazard is never the first thing after a drop;
   foes stand on flat floor with room to swing, never on a jump's landing square.
6. **Fixed spawn and exit**: one `S` and one `E`, both on floor; S stays bottom-left as today (the Mine door and
   the map depend on them); one `*` (shadow caves also one `s`). Keep `theme:`, `land:`, `stone:`, `needs:`.

**Targets** (FAIL if broken)

| Number | Target | Why (playtest report, kid run) |
|---|---|---|
| air: `.` in one screen | ≤ 60 % | green lvl 2 82 %, Secret Mine 81 % |
| empty: air with only air 2 squares round it, one screen | ≤ 10 % | "so much empty space" |
| quiet: route with nothing to do within 2 squares | ≤ 10 squares | a kid moves ~1 square/s (Vigil 197 s) |
| gap: route with no pickup `$ T * s` within 2 squares | ≤ 20 squares | gaps of 64-223 s; > 45 s is long |
| pickups per screen the route crosses | ≥ 3 | 0 rewards in many places |
| kinds of thing per screen (pickup, foe, hazard, jump, climb, secret, rest) | ≥ 3 | variety |
| foes per screen / on the first screen | ≤ 3 / ≤ 2 | Secret Mine: Spider 10 of 18 hits |
| hazard run (side by side, no ledge, platform or vine in the 5 rows above) | ≤ 3 wide | lava 17, spikes 12 of the kid's hits |
| rest `C` or `u` at 35-65 % of the route | yes | fix 1 of the report |
| size, mine caves (`caves/ secret/ shadow/`) | 800-2000 squares, 14-30 tall (2-4 screens) | kid gives up at 6 min |
| size, stone caves (`stone/`) | 1500-3200 squares (3-6 screens) | same |
| `S`, `E`, `*` | one each, S and E on floor | |
| beatable | robot: yes | every cave must still be beatable |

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
