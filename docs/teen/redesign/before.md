# Before the redesign: the baseline (2026-12-19, phase-2 at 7310921)

`~/try-shadowfall/.pixi/envs/default/bin/python shadowfall/tools/redesign_check.py --md` (about 7 minutes with the robot). Targets: [GUIDE.md](GUIDE.md).

**Caves: 28 of 28 FAIL. Lands: 7 of 9 FAIL.** The robot beats 27 of 28 caves; stone 7 is `hand` (the robot ran out of time; the cave needs double jump).

Worst 5 caves (most targets failed): stone/7_the_mirefen_maw.txt (9); secret/1_the_secret_mine.txt (8); stone/4_the_drowned_bell_road.txt (8); stone/5_the_wintermarch_climb.txt (8); stone/6_the_bellows_road.txt (8).

Columns: air%, empty% = the worst screen; quiet, gap = squares of route; pick, kinds = the worst screen on the route; foes/scr, foes1 = most foes in a screen, in the first screen; haz = widest hazard run.

## Caves

| cave | size | scr | air% | empty% | quiet | gap | pick | kinds | foes/scr | foes1 | haz | rest | S/E | beat | result | fails |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| caves/01_the_easy_moss_cave.txt | 48x20 | 2 | 55 | 2 | 4 | 26 | 4 | 5 | 5 | 5 | 2 | NO | yes | yes | FAIL | gap foes_screen foes_first rest |
| caves/02_the_vine_garden.txt | 52x20 | 2 | 52 | 1 | 0 | 15 | 4 | 6 | 3 | 2 | 9 | NO | yes | yes | FAIL | hazard_run rest |
| caves/03_blue_lvl_1.txt | 52x20 | 2 | 57 | 2 | 10 | 24 | 4 | 7 | 5 | 5 | 12 | yes | yes | yes | FAIL | gap foes_screen foes_first hazard_run |
| caves/04_the_old_stone_cave.txt | 72x20 | 2 | 52 | 0 | 5 | 43 | 16 | 6 | 4 | 3 | 2 | NO | yes | yes | FAIL | gap foes_screen foes_first rest |
| caves/05_green_lvl_1.txt | 44x20 | 1 | 69 | 18 | 25 | 54 | 6 | 6 | 3 | 3 | 1 | NO | yes | yes | FAIL | air empty quiet gap foes_first rest |
| caves/06_the_icy_steps.txt | 69x20 | 2 | 49 | 6 | 41 | 43 | 6 | 4 | 5 | 0 | 10 | NO | yes | yes | FAIL | quiet gap foes_screen hazard_run rest |
| caves/07_red_lvl_1.txt | 40x14 | 1 | 73 | 23 | 12 | 13 | 6 | 6 | 3 | 3 | 1 | NO | yes | yes | FAIL | air empty quiet foes_first size rest |
| caves/08_the_lava_cave.txt | 74x20 | 2 | 57 | 10 | 17 | 46 | 5 | 6 | 2 | 2 | 6 | NO | yes | yes | FAIL | quiet gap hazard_run rest |
| caves/09_the_old_stone_maze.txt | 120x20 | 4 | 54 | 4 | 10 | 46 | 3 | 4 | 3 | 1 | 11 | NO | yes | yes | FAIL | gap hazard_run size rest |
| caves/10_green_lvl_2.txt | 60x20 | 2 | 82 | 43 | 14 | 18 | 5 | 5 | 2 | 2 | 1 | NO | yes | yes | FAIL | air empty quiet rest |
| caves/11_the_lava_escape.txt | 50x20 | 2 | 74 | 35 | 8 | 23 | 1 | 6 | 3 | 3 | 13 | yes | yes | yes | FAIL | air empty gap foes_first hazard_run pickups |
| caves/12_the_crystal_cave.txt | 60x20 | 2 | 77 | 34 | 21 | 41 | 4 | 7 | 5 | 1 | 2 | NO | yes | yes | FAIL | air empty quiet gap foes_screen rest |
| caves/13_the_frozen_falls.txt | 64x20 | 2 | 56 | 9 | 17 | 31 | 5 | 4 | 3 | 1 | 14 | NO | yes | yes | FAIL | quiet gap hazard_run rest |
| caves/14_the_scorching_swings.txt | 84x20 | 3 | 68 | 24 | 13 | 26 | 2 | 4 | 2 | 1 | 8 | yes | yes | yes | FAIL | air empty quiet gap hazard_run pickups |
| caves/15_the_icicle_tunnels.txt | 60x20 | 2 | 71 | 5 | 4 | 18 | 5 | 5 | 5 | 2 | 2 | NO | yes | yes | FAIL | air foes_screen rest |
| caves/16_the_glacier_crossing.txt | 76x20 | 3 | 62 | 25 | 7 | 19 | 3 | 4 | 2 | 1 | 1 | yes | yes | yes | FAIL | air empty |
| caves/17_the_fire_mountain.txt | 64x20 | 2 | 58 | 22 | 6 | 40 | 4 | 5 | 2 | 0 | 2 | yes | yes | yes | FAIL | empty gap |
| secret/1_the_secret_mine.txt | 132x20 | 4 | 81 | 46 | 49 | 103 | 4 | 2 | 2 | 0 | 6 | NO | yes | yes | FAIL | air empty quiet gap hazard_run kinds size rest |
| shadow/1_the_whisper_hollow.txt | 82x20 | 3 | 50 | 4 | 18 | 34 | 2 | 3 | 2 | 0 | 2 | NO | yes | yes | FAIL | quiet gap pickups rest |
| shadow/2_the_hollow_stair.txt | 85x20 | 3 | 51 | 4 | 22 | 46 | 8 | 4 | 2 | 1 | 2 | NO | yes | yes | FAIL | quiet gap rest |
| shadow/3_the_shadow_throne_stairs.txt | 100x20 | 3 | 49 | 6 | 15 | 59 | 2 | 4 | 4 | 1 | 2 | NO | yes | yes | FAIL | quiet gap foes_screen pickups rest |
| stone/1_the_crumbling_vigil.txt | 100x20 | 3 | 59 | 8 | 56 | 56 | 1 | 5 | 1 | 0 | 2 | yes | yes | yes | FAIL | quiet gap pickups |
| stone/2_the_weeping_deep.txt | 100x27 | 6 | 71 | 26 | 20 | 21 | 6 | 3 | 0 | 0 | 5 | NO | yes | yes | FAIL | air empty quiet gap hazard_run rest |
| stone/3_the_sunken_bell.txt | 40x38 | 2 | 69 | 13 | 6 | 79 | 3 | 6 | 2 | 0 | 2 | yes | yes | yes | FAIL | air empty gap size |
| stone/4_the_drowned_bell_road.txt | 132x29 | 8 | 65 | 26 | 34 | 41 | 0 | 1 | 0 | 0 | 2 | NO | yes | yes | FAIL | air empty quiet gap pickups kinds size rest |
| stone/5_the_wintermarch_climb.txt | 100x39 | 6 | 62 | 16 | 36 | 55 | 0 | 1 | 0 | 0 | 2 | NO | yes | yes | FAIL | air empty quiet gap pickups kinds size rest |
| stone/6_the_bellows_road.txt | 110x26 | 8 | 79 | 24 | 54 | 101 | 0 | 1 | 1 | 0 | 7 | NO | yes | yes | FAIL | air empty quiet gap hazard_run pickups kinds rest |
| stone/7_the_mirefen_maw.txt | 128x29 | 8 | 65 | 30 | 22 | 45 | 0 | 2 | 0 | 0 | 5 | NO | yes | hand | FAIL | air empty quiet gap hazard_run pickups kinds size rest |

## Lands

bare%, dress, props, kinds = the worst screen (named in the `at` column after each).

| land | scr | props | bare% | at | dress/100 | at | props/100 | at | kinds | at | own% | painted | missing | result | fails |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| realm/1_emberhold.txt | 3 | 71 | 4 | A3 | 9.5 | B2 | 3.1 | B2 | 7 | A3 | 100 | yes | 0 | PASS |  |
| realm/2_weepingwold.txt | 3 | 68 | 0 | A1 | 31.1 | A1 | 2.4 | A1 | 5 | A1 | 67 | yes | 0 | FAIL | props kinds |
| realm/3_hollowcrown.txt | 3 | 91 | 1 | C1 | 9.9 | C1 | 3.9 | C1 | 8 | D1 | 82 | yes | 0 | PASS |  |
| realm/4_drowned_mere.txt | 6 | 71 | 50 | D3 | 0.8 | D3 | 0.8 | D3 | 2 | D3 | 100 | yes | 0 | FAIL | dress props kinds bare |
| realm/5_shadowgate.txt | 1 | 16 | 0 | D3 | 17.8 | D3 | 11.9 | D3 | 4 | D3 | 100 | yes | 0 | FAIL | kinds |
| realm/6_wintermarch.txt | 4 | 67 | 4 | F2 | 8.6 | F1 | 2.5 | F1 | 6 | F1 | 100 | yes | 0 | FAIL | props |
| realm/7_cinder_wastes.txt | 6 | 66 | 11 | F5 | 4.7 | F4 | 1.6 | F4 | 5 | E4 | 100 | yes | 0 | FAIL | dress props kinds bare |
| realm/8_mirefen.txt | 5 | 58 | 13 | B4 | 6.1 | A4 | 1.8 | A4 | 4 | B5 | 100 | yes | 0 | FAIL | props kinds bare |
| realm/9_umbral_reach.txt | 9 | 65 | 30 | E3 | 2.5 | D3 | 0.4 | D4 | 2 | C4 | 100 | yes | 0 | FAIL | dress props kinds bare |

## Kid evidence (playtest report, 2026-12-18, kid model)

| Place | Kid | Longest gap with no reward |
|---|---|---|
| secret/1_the_secret_mine | gave up: 18 hits, 3 knockouts, 263 s (pro 27 s) | 149 s |
| caves/17_the_fire_mountain | gave up: 15 hits, 3 knockouts | 27 s |
| stone/3_the_sunken_bell | 12 hits, 1 knockout | 64 s |
| caves/07_red_lvl_1 | 11 hits, 2 knockouts (lava 7) | 25 s |
| caves/12_the_crystal_cave | 10 hits, 1 knockout | 93 s |
| stone/1_the_crumbling_vigil | 6 hits (spikes 5), 197 s (pro 37 s) | 112 s |

All caves: kid hits by lava 17, spikes 12, arrows 11, Spider 10. 27 of 74 screenshots are over 45 % near-black; 54 screen pairs look alike.
