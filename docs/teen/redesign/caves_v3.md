# Caves v3: design (step 1 of caves_v3_brief.md), 2026-12-30

Design only. Builder: Opus 5.6, from this file. Base: origin/phase-2 (2bcb841), Godot 4.7.2, `shadowfall/`.
Read with: `caves_v3_brief.md` (the job), `handoff/under_emberhold.md` + `shadowfall/caves/LAYERS.md` (layer look,
branch monte-flora/under-emberhold), `docs/teen/redesign/difficulty.md` (fairness, branch monte-flora/difficulty-teen).

Sections: 0 summary, 1 movement measured, 2 inventory and verdicts, 3 mechanics, 4 powers, 5 feel changes,
6 element kit and paint words, 7 cave concepts, 8 format / robot / editor / save, 9 build plan, 10 THE SLICE, 11 risks, 12 user decisions.

## 0. Summary

- **Five systems, about 30 letters** replace today's 40: **Light** (the lantern), **Weight** (things that sag, break, roll),
  **Water** (wade, drain, flood, float), **Climb** (roots, rope, rough rock, mantling), **Falling rock and sound**.
- Every element is a natural thing with one rule a player can read from its look. Seven land kits skin the same rules.
- Movement gets heavier: slower run, lower jump, faster fall, and a **mantle** (pull up onto a lip), so rough rock plays well.
- v3 caves are new files in `levels/v3/` with `format: 3`. Old caves, old feel and the pygame game keep working until each is replaced.
- The Godot robot (`caves/robot/cave_robot.gd`) becomes the one robot for v3. The python solver does not play v3.
- **Slice: cave 01 rebuilt as "The Taproot"** (66 x 22, about 3 minutes, no powers needed). It shows the look and all five
  systems once: mantle, sagging fungus, a lantern niche and light-shy roots, a loose stalactite used as a step, a silt dam
  that drains one pool and floods another, a floating log. Grid in section 10.

## 1. Today's movement, measured from the code

Source: `shadowfall/caves/hero_side.gd`, `cave.gd`, `props.gd`, `monster.gd` at 2bcb841. Derived numbers are from a
frame-by-frame replay of `_normal_step` at 60 fps (same order: jump cut, gravity scale, clamp, move). T = 32 px. View 960 x 540 = 30 x 16.9 squares.

| Thing | Constant | Value | In play |
|---|---|---|---|
| Hit box | `SIZE` | 20 x 28 px | 0.63 x 0.88 squares; the painted hero is 27 x 51 px, so the head stands 23 px above the box |
| Run | `RUN_SPEED` | 7.5 sq/s | 0 to full in 6 f, stop in 5 f |
| Air steering | `AIR_CONTROL` | 0.67 | full speed in 9 f |
| Ice | `ICE_CONTROL` | 0.15 | 40 f to full, 33 f to stop |
| Gravity | `GRAVITY` (h 3.4, t 0.38) | 1507 px/s² = 47.1 sq/s² | rising |
| Jump speed | `JUMP_SPEED` | 572.6 px/s = 17.9 sq/s | |
| Full jump | | **3.29 squares high**, 43 f in the air, **5.38 squares** flat at full run | apex float 0.6 g under 2.5 sq/s while held |
| Jump, landing higher | | +1: 5.0, +2: 4.5, +3: 3.75 squares across | |
| Jump, landing lower | | -1: 5.75, -2: 6.1, -4: 6.9, -6: 7.6 | |
| Short hop | `JUMP_CUT` 0.45 | release at 3 f: 1.28 high, 2.9 far; 6 f: 1.84, 3.4; 10 f: 2.44, 3.9 | |
| Fall | `FALL_GRAVITY` 1.6 | 75.3 sq/s²; cap 20 sq/s after 16 f (2.8 squares) | |
| Forgiveness | coyote 6 f, buffer 8 f | | |
| Double jump | `DOUBLE_JUMP_HEIGHT` 2.25 | 14.6 sq/s | |
| Dash | 30 sq/s x 11 f | **5.5 squares**, no gravity, cooldown 21 f, one in the air | |
| Wall | slide 4.5 sq/s; jump out 9, up 15 sq/s | 2.39 squares up, 8 f steer lock | `%` for all, any wall with climb |
| Pound | 22 sq/s straight down | breaks `B` under the 3 foot points | |
| Sword | 2 f start, 5 f active, 8 f recover | reach 1.5 squares (48 px); 15 f a swing | pogo 15.5 sq/s = 2.55 squares |
| Hurt | knock 7 sq/s out, 9 sq/s up (0.86 high) | 12 f no control, 60 f safe | hazards put you back on the last safe ground |
| Ladder / vine | `CLIMB_SPEED` 4 sq/s (sideways 2.4) | jump off at 0.8 jump, pop over the top at 0.5 | `%` hold UP: 3 sq/s |
| Rope `R` | pump 3.5 rad/s², damp 0.15, angle ±1.3 rad | grab keeps half your speed; release adds half a jump | |
| Platforms `P U` | 2.5 sq/s | | |
| Mushroom / geyser | 6.3 / 7.4 squares (24.4 / 26.4 sq/s) | | |
| Traps `A J M` | 78 f off, 54 f on, 24 f warning, one shared clock | jet 3 squares tall | |
| Crumbly `-` | shakes 54 f, back after 180 f | | |
| Rising lava | waits 240 f, 0.6 sq/s (difficulty branch: 150 f, 0.85) | | |
| Lantern | `LightPool.LANTERN` 170 px (difficulty branch: 150) | dark caves only | |
| Camera | smoothing 10, no look-ahead | | |
| Hit-stop | 3 f hit, 6 f kill, 10 f hurt | | |
| Foes | zombie 3 hp, walk 1.5, tell 45 f, lunge 5.5 x 10 f; skeleton 2 hp, tell 120 f, arrow 6.5; skull 1 hp, flare 90 f, blast 2.2; spider 2 hp, tell 24 f, drop 14 | difficulty branch tightens all four | sees 9 squares |

What this feels like: quick and light. The run is fast for a 30-square screen (4 s across), the jump is high and long,
stopping is instant. It suits bright block levels. It does not suit a heavy, careful, earthy cave, and a 3.29 jump over
flat-topped blocks is why every cave is stairs of 2-3 squares. Not there today: ledge grab, slopes, water (no letter; `swim`
does nothing in caves), fall weight, look-ahead, pushing, any use of the lantern except showing a dark cave.

## 2. Inventory of today's elements, with a verdict

keep = same rule, new skin. rework = new rule and skin. replace = gone, a v3 element does its job. drop = gone.
v3 letters are in section 8. "Uses today" counts files of 33 (17 caves, secret, 7 stone, 3 shadow, 5 castle).

| Old | What | Uses | Verdict | v3 |
|---|---|---|---|---|
| `#` | rock, 32 px tiles | all | **rework** | rock mass with a wobbling outline and rim light (cave_layers terrain); collision stays the grid |
| `F` | secret wall | 8 | **rework** | veil: a hanging curtain of roots, moss or dripstone you walk through |
| `B` | cracked rock (dig, strike, pound) | 24 | **replace** | rubble `B` (2 strikes) and thin floor `t` (pound or falling rock only) |
| `=` | floating ledge | 16 | **rework** | shelf: always grows from a wall or hangs from the roof (rock shelf, wedged boulder, beam) |
| `-` | crumbly ledge, comes back | 13 | **rework** | sag bracket `-` (living fungus, springs back) and rotten span `_` (breaks for the visit) |
| `^` | spike row | 23 | **replace** | shard bed `^`: broken stalagmites, flint, bone, splintered timber, by kit |
| `A` | pop-up spike trap | 17 | **replace** | drip spike `i` (grows, trembles, falls) or scald vent `J` |
| `!` | fire | 7 | **drop** | fire lands use `J` and `~`. The letter `!` becomes the loose stalactite |
| `~` | lava pool | 20 | **rework** | molten seep, Cinder kit only: black crust, glowing cracks. Elsewhere pools are water `w` |
| `J` | flame jet (iron nozzle) | 6 | **rework** | scald vent: a crack that breathes steam or fire |
| `M` | steam geyser | 8 | **rework** | breath vent: lifts 6 squares, own clock |
| `o` | bouncy mushroom | 10 | **rework** | spring cap: a broad fungus; pound it for a higher bounce |
| `H` | ladder | 29 | **replace** | root tangle `H` (any shape, 4 directions); a half-rotten mine ladder skin only in miner kits |
| `V` | green vine (a ladder) | 5 | **replace** | root tangle `H` |
| `R` | swinging vine (green line and dots) | 4 | **rework** | hanging root or old rope: swings, sags, you can climb along it |
| `%` | climbing wall | 6 | **rework** | rough rock face |
| `I` | ice | 9 | **rework** | slick rock (wet flowstone, 0.25) everywhere; true ice (0.15) in the frost kit |
| `P` | platform, side to side | 8 | **drop** | floating log `L`, boulder, hanging root |
| `U` | lift | 6 | **replace** | ore bucket pair `U` (miner kits), rising water, breath vent |
| `G` `L` | iron gate, lever | 14 | **replace** | pale roots `r` + lantern niche; tied rope `Y`; silt dam `d` |
| `<` `>` | one-way door | 2 | **replace** | a 4+ drop, a rotten span, or a niche whose light opens roots behind you |
| `C` | lantern shrine (stone prop) | 24 | **rework** | lantern niche `N`: checkpoint AND a lasting light |
| `u` | healing spring basin | 30 | **rework** | seep: clear water down a wall into a hollow |
| `T` | chest | 33 | **replace** | a dead miner's pack (or, by kit, a cairn, a boat wreck, a frozen satchel) |
| `$` | floating gem | 33 | **replace** | ore glint: a vein in the back wall, taken by touch |
| `*` | diamond ore block | 33 | **rework** | the lode: a rough crystal mass in the rock; in the 7 Stone caves, the Stone in its seat |
| `s` | Sun Shard ore | 3 | **keep** | new skin: a pale warm vein in black rock |
| `n` | shadow thorns | 1 | **keep** | black thorn: only the flare burns it |
| `S` `E` | start, exit door | all | **rework** | no doors. `S`: the way in (rope, slope, crack). `E`: a crack with grey daylight |
| `z k c x` | zombie, skeleton, ember skull, spider | most | **keep** | painted foes and the difficulty branch's numbers; natural posts (section 3.6) |
| `K D + i w f` | castle key, door, shard, torch, window, banner | castle | **keep for now** | the castle gets its own built-stone pass after the caves |
| lava rises | chase | 2 | **rework** | `water rises: yes` outside the Cinder Wastes; lava stays there |
| `dark: yes` | pitch dark | 2 | **rework** | every v3 cave is dim; `dark: yes` is deeper (section 3.1) |
| Sheets `tiles_<theme>.png` | 32 px stamps | all | **drop for v3** | per-kit piece sets, cut and joined (section 6) |
| Layered look (cave_layers, scene.json, art.json) | pilot 01, 02 | 2 | **keep, extend** | the base of the v3 look |
| Soft lantern light (cave-objects branch) | | | **keep** | needed by 3.1 |
| Hit-stop, dust, sparks (cave_juice) | | | **keep** | add water and rock-fall effects |

Old layout ideas worth keeping (they return in section 7): 01's "see the treasure room before you can reach it";
04's vertical shaft; 09's maze with one landmark seen from three sides; 11's and Bellows Road's chase; 14's chain of
swings; 16's long crossing; Vigil's collapsing causeway; Weeping Deep's dark; Wintermarch Climb's wall climb.

## 3. The mechanics

Rules for all: one look, one rule. First meeting is safe (nothing to lose), second has a cost, third is combined.
Every hurt has a warning of at least 30 f that can be seen (and heard). Frames are at 60 fps; sq = 32 px.

### 3.1 Light (the lantern)

Every v3 cave is dim: darkness ink 0.30 (today 0 outside `dark: yes`), `dark: yes` 0.55 (as now). The hero's lantern,
niches and a few natural lights cut it (soft smoothstep glow of the cave-objects branch). Hazards, foes and pickups keep
a rim light at 0.7 of the dark so they are always readable.

| Thing | Numbers |
|---|---|
| Lantern, carried | radius 150 px; opens nothing |
| **Raise** (hold `tool`: E / LT) | after 8 f the pool grows 150 to 240 px over 12 f; **reach 4 sq** (128 px, needs a clear line: grid ray, rock blocks it). While raised: run x0.5 (3.25 sq/s), no jump, sword, climb or mantle. Lowering takes 6 f |
| **Lantern niche `N`** | touch it: lit for good (saved for the visit), hearts refilled, checkpoint, game saved. Light radius 190 px, **reach 5 sq**, same line rule |
| **Pale root `r`** | solid. Lit: curls away in 30 f (hiss), the cell is air. Unlit for 120 f: tips creep 30 f (warning), then solid again; it waits while the hero is in the cell. As a floor it is a bridge that light removes |
| Glow cap `g` | dark fungus. Lit: glows 600 f with reach 3 sq, then fades over 60 f. A light you can leave behind for 10 s |
| Bat roost `b` | asleep on a ceiling. Raised light or a flare within reach, or a loud sound (3.5): 40 f of rustle, then the flock crosses 8 sq level, 10 sq/s: a shove of 3 sq, no heart lost |
| Flare (Sun stone, `tool` tap with the stone) | 20 f wind-up, then reach 7 sq for 90 f: every pale root in reach stays open 480 f, black thorns `n` burn for good, glow caps light, roosts wake, foes in reach stagger 90 f. Cooldown 360 f |

Used three ways: **opens** (roots, a niche as a key that stays), **wakes** (glow caps help, roosts hinder, late foes sleep until lit),
**drives off** (raised light makes zombies and spiders in reach back away at 1.5 sq/s; skeletons ignore it; ember skulls come to it).
Taught: a niche beside the first roots (free). Then roots with no niche (raise, walk slowly). Then a choice: the niche that
opens the door also dissolves the root bridge you came by. Later: glow-cap chains, a roost over a narrow ledge, raising it
with a zombie behind you (it will not follow, but you cannot fight).

### 3.2 Weight (things that sag, break and roll)

The hero has weight 1 whenever standing or hanging. **A dash has no weight** (Wraithstep). A boulder has weight 2.

| Thing | Numbers |
|---|---|
| Sag bracket `-` | one-way shelf. Loaded: sags 6 px over 54 f (creak, spores), tips, no collision for 180 f, springs back in 30 f |
| Rotten span `_` | one-way, any length. Each loaded square creaks 40 f, then breaks for the visit (comes back when you re-enter, or use "Back to the last niche"). Never the only way back |
| Thin floor `t` | solid. Breaks only from a pound, a loose stalactite, or a boulder falling 2+ sq. Tell: a hairline crack, a hollow thud when landed on; clear under truesight |
| Rubble `B` | solid. 2 sword hits (dust after the first) or 1 pound |
| Boulder `O` | 28 px round. Walk into it 12 f, then it rolls 2 sq/s while pushed; stops when you stop; never uphill. Falls at 1.3 g. Landing: 3 damage to a foe, breaks `t` `_` `-` `d`, flattens a shard bed square to safe rubble, plugs a vent, sound 5. You can stand on it (+1 step) |
| Ore bucket pair `U` | two buckets on one rope. The heavier side sinks 2.5 sq/s, the other rises; equal: still. You alone ride down. To ride up, roll a boulder into the high bucket while you stand in the low one |
| Tied rope `Y` | a taut rope from rock to a load (boulder, log, stalactite, beam). One sword hit cuts it: the load falls |

Taught: one bracket over flat ground, then two over shards. Combined: a dash crosses a rotten span without breaking it;
a boulder dropped through a thin floor opens the level below; a bracket tips a boulder; cut a rope to drop a log as a bridge.

### 3.3 Water

Water is an overlay on air squares (`w`), not a block. The surface is the top of the highest water square in a pool.

| Thing | Numbers |
|---|---|
| Wading (feet in, chest out: 1 sq deep) | run x0.6, jump 0.75 of its height, dash x0.6; splashes |
| Deep water (2+ sq), no swim | you sink 2 sq/s. Hold jump to tread at the surface: 150 f, drifting 1 sq/s (so about 2.5 sq), the lantern gutters at 90 f. Then: 1 heart, back to the last safe ground |
| Deep water with swim (Tide stone) | 4 sq/s in 8 directions, no limit; jump from the surface as from ground |
| Silt dam `d` | 2 sword hits, or a pound, stalactite or boulder. 30 f of rumble and trickle, then the pool behind it **drains** down to the dam's lowest square (top row first, 20 f a row) and the bed past it **floods** up to its high-water mark `,` (bottom row first, 20 f a row) |
| Floating log `L` | 2 sq wide, one-way top 8 px above the surface, dips 6 px under weight. Rises and falls with the water. On a dry bed it is just a log |
| Rising water (`water rises: yes`) | starts 150 f after the lode is taken, 0.7 sq/s, stops just under `E`. With swim it carries you: a lift |
| Slick rock `I` | steering x0.25 (true ice in the frost kit x0.15); no mantle onto it |
| Seep `u` | touch: hearts full; dry for 3600 f (as today) |
| What water does to others | puts out `J` and `M` under it; a stalactite landing in 1 sq of water is a stepping stone; boulders sink and stay; pale roots do not grow under water; foes other than skulls do not enter deep water |

Taught: a puddle to wade (free), then a dam whose drain shows the prize and whose flood floats a log. Combined: flood a
bed to put out a vent line; drain a pool to bare a thin floor; ride rising water with swim while roots close above.

### 3.4 Climb (hands)

| Thing | Numbers |
|---|---|
| **Mantle** (new, all caves in v3 feel) | in the air, steering at a wall, not rising faster than 2 sq/s, the box top between 8 px under and 12 px over a free lip: grab, 14 f pull-up, stand on the lip. DOWN or away in the first 4 f lets go. Not on slick rock, shards, a veil, or with the lantern raised. So: a jump clears 2, a mantle makes 3, 4 is never possible |
| Root tangle `H` | any shape. UP grabs when the hands (top 6 px of the box) are in it. Up 3.5, down 4.5, sideways 2.5 sq/s. Jump off at 0.8 jump. The top square of a column is a one-way step. You can strike sideways while holding on |
| Hanging root / old rope `R` | as today's swing (pump 3.5 rad/s², ±1.3 rad), plus: stretches 8 px under weight in 10 f; UP and DOWN move the grip 2.5 sq/s along it; grab keeps 0.5 of your speed |
| Rough rock `%` | hold toward it: cling, slide 2 sq/s. UP climbs 2.5 sq/s. Jump: out 8, up 14 sq/s (2.1 sq). With Ironclaw: any wall slides and wall-jumps, and `%` climbs at 4 sq/s |

Taught: a 3-high earth step at the start of the slice (nothing below). Combined: a spider over a root tangle (strike while
hanging); a root tangle that pale roots have overgrown; a swing whose landing is a sag bracket.

### 3.5 Falling rock and sound

| Thing | Numbers |
|---|---|
| Loose stalactite `!` | hangs under rock. Trigger: the hero under it (within 24 px of its column, clear air between), a sword hit on it, or a sound in range. Then 40 f warning (a thread of dust, three ticks, 1 px shake), then it falls: 1.3 g, cap 18 sq/s, box 16 x 28. Hits the hero: 1 heart, knock, no reset. Lands: a **stub**, a solid square with a flat top, for good. Breaks `t` `d` `-` `_`; 3 damage to a foe; sound 5. A dash under it does not trigger it |
| Drip spike `i` | regrows: 90 f growing, 60 f hanging, 30 f trembling (warning), falls and shatters (no stub). Each has its own clock, offset by column so a row ripples |
| Scald vent `J` | 96 f quiet, 30 f warning (hiss, drops glow), 54 f on: 3 sq of steam or flame. Own clock per group: neighbours share one |
| Breath vent `M` | same clock; a puff lifts 6 sq; harmless |
| Sound | pound 6 sq, boulder or stalactite landing 5, sword on rock 3, landing after a fall of 6+ sq 3. A dust ring shows the range. Hearers: loose stalactites (start their warning), roosts (wake), sleeping foes (wake), rotten spans (lose 20 f) |

Taught: one stalactite over an empty floor on the path; its stub is the step you need. Combined: bait a foe under one;
strike one to break a dam or a thin floor below; a pound in a hall brings three down as stairs (and wakes the roost).

### 3.6 Hazards, pickups, foes (rules unchanged, new bodies)

- Shard bed `^`: as spikes (1 heart, back to safe ground; pogo works on stone, flint and bone, not on thorn). Half-square hit box as today.
- Black thorn `n`: as today; only the flare burns it.
- Molten seep `~` and lava that rises: Cinder Wastes only.
- Ore glint `$` 1 gold, pack `T` 10 gold (+ a line of text from its owner, section 7), lode `*` 25 gold or the Stone.
- Foes: where they would be. Zombies in mud and old camps, skeletons where miners died (on a far shelf), ember skulls over
  heat, spiders over climbs. Fairness rules of difficulty.md hold: none on a blind landing, at the way in or out, or within 3 sq of a niche.

## 4. The seven powers in v3 (each opens things in every system)

| Power | Does | Opens in old ground (reasons to return) |
|---|---|---|
| Dash (Wraithstep) | 4.3 sq, no gravity, **no weight, no sound**: rotten spans hold, stalactites and roosts do not notice | spans too long to walk; a stalactite corridor |
| Climb (Ironclaw) | any wall slides and wall-jumps; rough rock at 4 sq/s; mantle from a wall slide | sheer shafts between levels |
| Pound (Kingsfall) | breaks thin floors and dams from above; sound 6 (drops every loose stalactite in range); a pounded spring cap throws 8 sq instead of 6; drives a boulder through a span | floors that sounded hollow since cave 01 |
| Swim (Tidebinder) | deep water is a road; rising water is a lift; sumps (flooded tunnels) join rooms | every pool that was a wall |
| Double jump (Stormwing) | +2.0 sq once in the air; resets on a rope, a root, a pogo | lips at 4-5; gaps of 6 |
| Flare (Dawnbrand) | section 3.1: mass light | black thorn, root mazes with no niche, sleeping halls |
| Truesight (Veilsight) | while the lantern is raised: veils shimmer, thin floors show their cracks, loose stalactites outline, and **false lights** go cold and grey | veils everywhere; the Mirefen's lights |

False lights (Mirefen and Nightfall only): a warm glow ahead that looks like a niche and stands over thin ground or deep
water. Tell without truesight: it does not flicker in time with the lantern and throws no shadow of the hero. It is
never the only light on screen. This is the land's own danger ("a lantern in the fog that no one is holding").

## 5. Movement: what changes

A second feel, used only by `format: 3` caves, so old caves and their tests are untouched until replaced.
Builder: turn the HeroSide constants below into a `feel` dictionary (`FEEL_2`, `FEEL_3`); the cave sets it in `build`.
The throne room has its own hero (`boss/arena_hero.gd`: run 6 sq/s, gravity 61 sq/s²): not touched now.

| Number | Today | v3 | Why |
|---|---|---|---|
| Run | 7.5 sq/s, 6 f up, 5 f stop | **6.5 sq/s, 8 f up, 6 f stop** | weight; 4.6 s across a screen |
| Air steering | 0.67 | 0.6 | commit to a jump |
| Jump constants | h 3.4, apex 0.38 s | **h 2.8, apex 0.35 s** | g 45.7 sq/s², v0 16.0 sq/s |
| Full jump, measured | 3.29 high, 43 f, 5.38 flat | **2.69 high, 38 f, 4.12 flat** | +1: 3.79, +2: 3.36; -1: 4.44, -2: 4.77, -4: 5.31 |
| Short hop (release at 3 / 6 / 10 f) | 1.28 / 1.84 / 2.44 | 1.09 / 1.58 / 2.09 | |
| Fall gravity, apex gravity, cap | 1.6, 0.6, 20 sq/s | **1.8, 0.7, 22 sq/s** | falls land hard |
| Coyote, buffer | 6 f, 8 f | same | fairness |
| Mantle | none | section 3.4 | makes irregular rock kind |
| Heavy landing | dust only | a fall of 5+ sq: 8 f crouch (no run; a buffered jump still fires), thud, camera dips 3 px; 9+ sq: 14 f. No heart lost | weight without unfair hits |
| Double jump | 2.25 sq | 2.0 | scale |
| Dash | 30 sq/s x 11 f = 5.5 | 26 sq/s x 10 f = 4.33; cooldown 21 f | scale |
| Wall jump | out 9, up 15 | out 8, up 14 | scale |
| Pogo | 15.5 sq/s (2.55) | 14.5 sq/s (2.30) | scale |
| Sword | 2 + 5 + 8 f | 3 + 5 + 9 f; hit-stop 4 f | a little heft |
| Camera | smoothing 10 | smoothing 8; looks 1.5 sq ahead of the facing (eases 0.08 a frame); DOWN held 20 f on the ground looks 2 sq down | see the landing |
| Hurt | knock 7 / 9, 12 f, 60 f safe | same | |

Level rules that follow (the robot uses the same): step up 1-2 = jump, 3 = mantle, never 4. Gap on the level at most 3 sq
(2 if the landing is 1-2 higher, 4 if it is 2+ lower). Head room 3 sq over any jump. A shard run is at most 3 sq without a foothold.

**The lantern's weight** (story: heavier with each Stone). Felt, never in the way: per Stone held, the landing dust is 8 %
bigger, the thud 3 % lower, the lantern's sway 4 % slower, raising it takes 1 f longer (12 to 19 f), the heavy-landing
crouch lasts 0.5 f longer (8 to 11.5 f) and starts 0.15 sq sooner (5 to 3.95 sq). Run speed, jump height, reach and every
number the level rules use never change. At a niche the hero sets the lantern down; leaving, takes it up (a 20 f pose
when you stand still there, skipped by any input).

## 6. The natural element kit

### 6.1 How an element is drawn (the rules that end the "placed by a game" look)

1. **No square is a picture.** An element is a *run*: the code finds each run of the same letter (a shard bed 4 wide, a
   root tangle 2 x 8) and draws it as one thing from a middle piece (3-4 variants, picked by a hash of the column), two
   end pieces and, for hanging or standing things, a root or foot piece. Pieces overlap 6-10 px; none ends on a square line.
2. **It grows out of the rock.** Every piece is drawn behind the rock's rim (cave_layers default) and sunk 6-10 px into
   the surface it stands on or hangs from, with a soft contact shadow (multiply, 40 %, 12 px). The collision stays the grid.
3. **One ramp.** Each piece is painted in greys-browns and mapped through the cave's 6-colour ramp (art.json `ramp`), then
   lit by the same rule as the rock: bright within 40 px of open air, near-black inside. No element brings its own colour,
   except the cave's one accent (the lode, embers, daylight).
4. **Readable.** Things that hurt carry a thin pale edge (bone-white, flint-grey, ember) and are 20 % lighter than the rock
   behind them. Things you can hold (roots, rope) are warmer and lighter than the wall. Things that give way (bracket,
   span, thin floor, loose stalactite) share one sign: a hairline crack with a pale dust mark under it. Pickups are the only
   things that glint (a 2-frame sparkle every 90 f).
5. **Irregular but honest.** Tops you stand on are flat to within 3 px and as wide as the squares say (LAYERS.md: within a
   quarter square). Wobble goes on sides and undersides.
6. **It moves a little.** Hanging things sway 0.03-0.07 rad and brush aside; water has a 2 px swell; dust falls where rock is loose.

Pictures are painted locally (mflux FLUX.2 klein, `tools/cave_layers.py paint`), one object a picture on magenta, cut out,
never a whole level. New kind in art.json: `"kind": "run"` with `"mid": n, "ends": true` (the tool cuts a wide strip into
middle variants and ends). Water, light, dust, steam, the lava crust and ropes are drawn in code.

Shared style words (append to every piece; replaces the PIECE block for v3):
"Side view, flat, no perspective. Hand-painted pixel art, chunky pixels, no outline, soft dark edges. Wet, worn, heavy,
natural. Muted earth colours: umber, clay, slate, bone, rust, dull moss. No bright colour, no glow, no symmetry. Lit dimly
from the upper left. One object, filling the frame. Flat pure magenta (#FF00FF) background. No text."

### 6.2 The seven kits (one per land; same rules, different bodies)

| Kit | Lands | Rock (ramp, dark to light) | Accent, light | Shard bed `^` | Shelf `=` / bracket `-` | Climb `H` / `R` | Pack `T` | Who was here |
|---|---|---|---|---|---|---|---|---|
| **earth** | Emberhold | packed brown earth over grey cobble: 120a08, 2a1c12, 4a3423, 6b4e33, 8f7350, b79a6c | ember gold, from above | broken root stumps and flint | root-bound earth shelf / grey oyster fungus | hairy tree roots / one long root | a miner's canvas pack | villagers, long ago |
| **root** | Weepingwold | black loam and wet bark: 0b100c, 18241a, 2b3a27, 46553a, 6d7a52, 9aa37a | pale green-white fungus light | thorn root knots | living root bridge / bracket fungus | woven roots / vines that drip | a weaver's basket | weavers, spiders |
| **workings** | Hollowcrown | grey limestone, cut faces, rust stains: 0e0e11, 23232a, 3f3d42, 5e5850, 85796a, b3a48c | rust orange, cold daylight shafts | splintered pit props, bone | wedged beam / rotten plank | half-rotten mine ladder, iron staples / hemp rope | a soldier's satchel | miners and a king's men |
| **drowned** | Drowned Mere | dark wet limestone, flowstone, green scum line: 070d10, 12222a, 213a42, 3a5a5c, 5e8580, 9db8aa | pale teal water light | mussel-crusted masonry, broken stalagmites | flowstone shelf / shelf of pale coral fungus | chain grown over with weed / mooring rope | a ferryman's box | a drowned city |
| **frost** | Wintermarch | blue-grey gneiss, rime, clear ice: 0b0f16, 1b2533, 34455a, 5a6f85, 93a9ba, d6e4ec | cold white-blue | ice splinters, frozen bone | ice shelf / snow cornice | frozen roots, rough ice / frozen rope | a frozen satchel | a hunter's clan |
| **cinder** | Cinder Wastes | black basalt, ash, sulphur crust: 0c0908, 1f1512, 3a241b, 5e3a26, 8a5a35, c08a4a | ember red-orange from below | obsidian shards, clinker | basalt column top / ash crust | cooled lava ropes, chain / none (heat) | a smith's tool roll | smiths at the First Light's forge |
| **mire** | Mirefen | black peat, pale clay, reed roots: 0a0b08, 1a1c12, 30321f, 4c4c30, 74704a, a39c70 | sick yellow-green; false lights | sharpened old stakes, reed stubble | peat shelf / bog bracket | reed-root mats / eel-trap rope | a lamplighter's oil can | lamplighters |
| **shadow** (variant) | Umbral Reach | pale ash stone veined violet-black: 08060c, 15101d, 2a2036, 453a55, 75708a, b0aebf | the lantern is the only warm thing | black thorn, glass | pale stone shelf / none | dead white roots / grey rope | a cold lamp | the prisoners of the dark |

### 6.3 Paint words per element (earth kit; other kits swap the nouns from the table above)

| Element | Piece sizes (game px) | Words (before the shared style) |
|---|---|---|
| Rock texture | 512 tile | "Packed dark earth with small stones, thin white rootlets and clay streaks, seamless" |
| Shard bed `^` | mid 32 x 30 (x4), ends 20 x 24 | "A cluster of broken tree-root stumps and sharp flint flakes sticking up out of dark earth, uneven heights, pale splintered tips, dirt heaped at the base" |
| Shelf `=` | mid 32 x 22 (x3), ends 28 x 30 | "A shelf of earth and flat stones held together by tree roots, flat top with thin moss, rootlets hanging under it, one end growing out of a wall" |
| Sag bracket `-` | 64 x 26 (x3) | "A broad grey-brown oyster fungus bracket growing from a wall, flat on top, gilled underneath, a hairline crack near the wall" |
| Rotten span `_` | mid 32 x 14 (x3), ends 24 x 20 | "An old plank, grey and soft with rot, split along the grain, wet fungus spots, lashed with frayed cord" |
| Thin floor `t` | mid 32 x 12 overlay (x3) | "A thin crust of dried mud over a hollow, fine cracks, a dark gap at one edge" |
| Rubble `B` | 40 x 40 (x3) | "A plug of loose stones, clay and broken roots packed into a gap" |
| Boulder `O` | 30 x 30 (x2) | "A single rounded river stone, wet, scratched, a patch of lichen" |
| Pale root `r` | mid 36 x 40 (x4), tips 36 x 30; 4 frames curled to full | "A dense curtain of pale, bloodless, finger-thick roots hanging and knotting together, a few fine hairs, sickly white against dark" |
| Black thorn `n` | 40 x 40 (x3) | "A knot of black bramble with long thorns, dull violet sheen" |
| Root tangle `H` | mid 40 x 48 (x4), top 44 x 30, foot 40 x 36 | "A thick tangle of brown tree roots running down a wall like a rope net, knuckles and loops a hand could hold, soil caught in it" |
| Hanging root `R` | 14 x 32 segments (x3), tip 18 x 36 | "A single long hanging tree root, thick as a wrist, twisted, a few side hairs, a knotted end" |
| Rough rock `%` | 32 x 48 overlay (x3) | "A rough stone face with deep cracks, ledges and finger holds, worn pale where hands have been" |
| Tied rope `Y` | code line + 16 x 16 knot | (drawn in code: 2 px rope, sag 0, frayed knot piece) |
| Spring cap `o` | 44 x 30, 2 frames (squash) | "A wide low rubbery cave fungus, dull brown cap, thick stem, flat on top" |
| Vent `J` `M` | 40 x 20 | "A crack in the ground with a crust of pale mineral around it, wet, stained" |
| Dam `d` | 36 x 40 a square (x2) | "A wall of dried silt, clay and wedged sticks, damp dark at the bottom, a wet seep line" |
| Log `L` | 68 x 22 | "A fallen tree trunk, bark half gone, soaked dark, one broken branch stub" |
| Loose stalactite `!` | 22 x 44 (x3); stub 30 x 22 | "A long stone stalactite hanging from the top edge, a visible crack near its root, a drop of water at the tip" / stub: "a broken stalactite lying as a flat-topped stump" |
| Drip spike `i` | 14 x 34, 4 growth frames | "A thin wet stone spike" (frost: "an icicle") |
| Slick rock `I` | top strip 32 x 10 (x3) | "A smooth wet flowstone surface with a dull sheen" |
| Niche `N` | 44 x 56; unlit and lit | "A small rough niche cut into an earth wall, an old iron hook in it, soot above, a stub of old wax" (lit: the code adds the flame and light) |
| Seep `u` | 40 x 48 | "Clear water running down a mossy stone into a small hollow" (water motion in code) |
| Glow cap `g` | 24 x 24 (x3) | "A cluster of small pale cave mushrooms" (glow in code) |
| Roost `b` | 64 x 24 | "A row of small bats asleep hanging under a ledge, wings folded" |
| Pack `T` | 40 x 30 | "A dead miner's canvas pack slumped against a wall, a broken pick handle, a tin cup, long abandoned" (no body) |
| Ore glint `$` | 20 x 14 (x4) | "A thin vein of dull yellow ore in a crack of dark rock" (sparkle in code) |
| Lode `*` | 40 x 40 | "A rough fist of pale crystal grown into dark rock, a faint light at its heart" |
| Way in `S` / out `E` | 64 x 96 | "A narrow crack in rock" (the code adds a grey daylight shaft, dust, and a hanging rope for `S`) |
| Ore bucket `U` | 44 x 36; wheel 40 x 40 | "A dented iron ore bucket hanging from a chain" / "an old wooden pulley wheel on a beam" |

Code-drawn: water (a dark body 85 % the rock's shadow colour, a 2 px lighter swell line, a 10 px band of the cave's
reflected light, bubbles when the hero is under), the drain and flood (falling threads, foam for 90 f), steam, the lava
crust (cave_objects.md), dust threads under loose rock, the sound ring, rope lines.

## 7. Every cave: one paragraph

Format: **v3 name** (old file; kit; size; powers the robot may use) verdict. Place. Idea. Landmark. New.
Old files stay until their v3 twin is approved. Names and numbers of old files are not changed (tests depend on them).
Land order = play order: Emberhold, Weepingwold, Hollowcrown, Drowned Mere, Wintermarch, Cinder Wastes, Mirefen, Umbral Reach.

**Emberhold (earth; no powers).**
- **The Taproot** (01 Easy Moss Cave; 66 x 22; none) **rework. THE SLICE**, section 10. Under the village oak. Teaches all five systems once, safely. Landmark: the oak's taproot coming through the roof, ember light in its cracks. Keeps 01's "you see the prize before you can reach it" (the lode under water). Drops the lift, lever, gate, pantry and lantern strings.
- **The Root Cellars** (02 Vine Garden; 60 x 22; none) **rework.** Forgotten cellars of the first houses, fallen into a cave. Idea: weight. A chain of sag brackets and rotten floors between cellar rooms; the first boulder, rolled off a shelf to flatten a shard bed. Landmark: a collapsed stair with one cold lamp hook, which becomes the niche. Keeps 02's vertical garden climb as root tangles; drops the roofs and the beacon bowl.
- **The Crumbling Vigil** (stone 1; workings over earth; 90 x 22; none; Dawnstone) **rework.** The old hall, carved lanterns on every wall. Idea: light. Niches and pale roots as the hall's locks; a causeway of rotten spans that falls away behind you (the old layout's best beat, kept); the first roost. Landmark: the wall of carved lanterns, with one real niche among them. Ends at Vargoth's chamber (boss facts unchanged).

**The Weepingwold (root; dash).**
- **The Loomways** (03 blue lvl 1; 64 x 22; dash) **new.** Root halls hung with old web. Idea: hanging roots that swing and sag, and dashing rotten spans (a dash has no weight). Landmark: a loom frame grown through by roots. First spiders over climbs.
- **The Dripping Stair** (05 green lvl 1; 48 x 26; dash) **rework.** A wet root shaft. Idea: water from above: drips mark loose stalactites; wade pools; a dam that floods the shaft's foot and floats a log up to the way on. Landmark: a waterfall thread down the whole shaft. Keeps 05's compact climb.
- **The Sister's Garden** (Secret Mine; 60 x 20; dash) **rework.** A hidden garden cave. Idea: veils (hanging root curtains) and glow caps: light one, run to the next before it fades. Landmark: a ring of pale flowers that open in lantern light. Keeps the old secret-wall maze as veils.
- **The Weeping Deep** (stone 2; root; 90 x 26; dash; dark; Thornheart) **rework.** The drop where "the vines swing out". Idea: the dark and the swing: a chain of hanging roots over a pit, lit only by you and by glow caps; pale roots close behind. Landmark: Ysmera's web across the last gulf. Old layout's swing chain kept.

**Hollowcrown (workings; dash, climb).**
- **The Old Shaft** (04 Old Mine Shaft; 40 x 32; dash, climb) **rework.** A vertical mine. Idea: the ore bucket pair and a boulder: ride down by your weight, send a boulder to come up. Rotten ladders, pit props as shard beds. Landmark: the great pulley wheel. Keeps 04's shaft shape.
- **The Deep Stone Maze** (09; 80 x 22; dash, climb) **rework.** Collapsed galleries. Idea: sound and falling rock: stalactite halls, a tied rope that drops a beam as a bridge, thin floors between two levels. Landmark: a fallen headframe seen from three sides (09's idea, kept).
- **The Sunken Bell** (stone 3; workings; 60 x 30; dash, climb; Crown of Ash) **rework.** The hall under the ruins. Idea: everything breaks: thin floors down through four levels, each drop a choice; a guard post of skeletons on far shelves. Landmark: a cracked bronze bell half buried, hollow, climbed through. Ends at Kael's throne.

**The Drowned Mere (drowned; dash, climb, pound).**
- **The Tide Cellars** (10 green lvl 2; 60 x 22; + pound) **new.** Flooded cellars of the drowned city. Idea: two dams, three pools: the order you break them decides which rooms are wet. Pound breaks dams from above. Landmark: a tilted doorway arch, half under water.
- **The Glass Pools** (12 Crystal Cave; 60 x 22; + pound) **rework.** Clear pools over pale crystal. Idea: logs and treading: short deep crossings, logs raised and lowered by dams, spring caps on the banks (12's bounce line kept). Landmark: a pool so clear the lode shows through it from the first screen.
- **The Drowned Bell Road** (stone 4; drowned; 90 x 26; + pound; Drowned Pearl) **rework.** The road to the bell tower. Idea: rising water as the clock: each bell you pass is rung by the water reaching it; rotten spans and logs over it (replaces 74 squares of moving platform). Landmark: the bell rope hanging down the whole last shaft. Ends at Dunmoor.

**The Wintermarch (frost; + swim).**
- **The Icy Steps** (06; 76 x 22; + swim) **rework.** A frozen stream bed. Idea: slick rock and drip spikes in rows that ripple; a sump to swim under an ice wall. Landmark: a frozen waterfall with a dark shape in it. Keeps 06's long descending steps.
- **The Frozen Falls** (13; 60 x 24; + swim) **rework.** Behind the falls. Idea: ice that holds water: break an ice dam, the fall runs again and the lower cave floods: swim up it. Landmark: the falls themselves, frozen then running.
- **The Glacier Crossing** (16; 60 x 22; + swim) **rework.** A crevasse. Idea: weight on snow cornices (sag brackets that do not come back) and boulders that break bridges of ice; one long crossing (16's idea), no platforms. Landmark: a blue light crack running the full width overhead.
- **The Wintermarch Climb** (stone 5; frost; 60 x 32; + swim; Wintermark) **rework.** The wall to the top. Idea: rough rock and ice: cling, slide, wall-jump between drip spike rows; wind is not added. Landmark: the clan's cairn half way, the only niche. Ends on Skaldra's ice floor.

**The Cinder Wastes (cinder; + double jump).**
- **The Clinker Beds** (07 red lvl 1; 60 x 22; + double jump) **rework.** Old slag heaps. Idea: vents: breath vents lift, scald vents bar; a boulder plugs one to open a way. Landmark: a cracked anvil stone. 
- **The Seep** (08 Lava Cave; 76 x 22) **rework.** Where the rock bleeds. Idea: molten seeps under basalt column tops, ash crust that sags, obsidian beds; double jumps between vent puffs. Landmark: a slow lava fall behind black columns (far layer).
- **The Lava Escape** (11; 60 x 22; lava rises) **keep the idea, rework the body.** The chase up, on root-less ground: cooled lava ropes to climb, columns that tip. Landmark: the vent you came in by, glowing below you all the way.
- **The Fire Mountain** (17; 60 x 24) **rework.** The forge's chimney. Idea: all vents on one visible rhythm, like a bellows; flood a side bed to put out a vent line (water meets fire). Landmark: the chimney throat, sky at the top.
- **The Bellows Road** (stone 6; cinder; 90 x 22; lava rises; Sunforge Ember) **rework.** Steam, flame and the lava behind (story). Idea: the chase flat and long; breath vents carry you over seeps, thin crust breaks behind. Landmark: the great bellows frame. Ends at Sarkhaal.

**The Mirefen (mire; + flare).**
- **The Stake Road** (14 Scorching Swings; 60 x 22; + flare) **rework.** An old causeway through the bog, staked. Idea: 14's chain of swings on eel-trap ropes over stake beds and black water; first false lights; flare to stagger what follows. Landmark: a lamp post, leaning, long dead.
- **The Reed Tunnels** (15 Icicle Tunnels; 50 x 22; + flare) **new.** Low peat tunnels. Idea: pale roots everywhere, no niche: the flare opens them for 8 s at a time; roosts that the flare wakes. Landmark: a lamplighter's ladder cart, sunk to its axle.
- **The Mirefen Maw** (stone 7; mire; 90 x 26; + flare; dark; Ravenmoon) **rework.** "Every light failed but one." Idea: the false light going on ahead, over thin ground and deep water; the true way is the dark one, marked only by old lamp hooks (niches). Landmark: Gloamwick's lamp. Ends with him.

**The Umbral Reach (shadow; all seven).**
- **The Whisper Hollow** (shadow 1; 80 x 22) **rework.** Idea: light and sound together: sleeping halls, roosts, a pound that brings the roof down as stairs. Landmark: the dead shrine, which is the last niche: kindling it shows the grey people (story), and the man with the candle.
- **The Hollow Stair** (shadow 2; 84 x 24) **rework.** Idea: weight and water: a stair that floods behind you; you ride it with swim; ore buckets of the builders. Landmark: the stair seen from below, impossibly long (far layer).
- **The Shadow Stairs** (shadow 3; 62 x 26) **rework.** Idea: everything, with truesight: veils, false lights, thin floors, black thorn. The exam before the castle. Landmark: the third shrine and the words cut into it.

**The castle (5 levels):** not in this redesign. It follows as a built-stone version of the same systems (chains for
roots, portcullis counterweights for buckets, cisterns for pools, braziers for niches) after the user has judged the caves.

Themes, felt and never named: the lantern taken up at every niche, and heavier; packs of those who went before, each
with one plain line ("Three days. The roots will not let me by.") and the gold they no longer need; the false light that
is easier to follow than the dark road; the dead shrines kindled for those who cannot leave.

## 8. Level format, robot, editor, save

### 8.1 Files

- v3 caves live in **`levels/v3/`** (`NN_name.txt`, `stone_N_name.txt`, `shadow_N_name.txt`, `secret_1_name.txt`). The python game, its
  solver and the pytest robot never look there, so nothing old breaks. `LevelFile` reads them as it is (no parser change).
- Header: `format: 3` (required: picks the v3 letter table, the v3 feel, dim light), `kit: earth | root | workings | drowned | frost | cinder | mire | shadow`,
  `replaces: caves/01_the_easy_moss_cave.txt` (the old file whose Mine it takes, and whose `cave_done:` flag it writes),
  and as today `name`, `land`, `stone`, `needs`, `dark`, `about`. New: `water rises: yes`. `theme:` is not used by v3 (the kit sets palette and art).
- Which file a Mine plays: where the overworld picks a cave file, use the v3 file whose `replaces:` names it, if one exists
  and `Game.flags.get("caves_v3", true)`. For the slice this switch is **off by default** (`--scene=cave --file=v3/01_the_taproot.txt`,
  or flag `caves_v3: true` in a dev save), so the play copy does not change until the user says so.
- Art: `levels/polish/<v3 file name>/art.json` and `scene.json` as in LAYERS.md, plus `"kit": "earth"` (shared kit pieces live in
  `levels/polish/_kit_<kit>/art.json`; pictures are not in git, as now). Without pictures a v3 cave draws flat coloured shapes
  per element from the kit ramp (so tests and the web build run): never magenta.

### 8.2 The v3 letters (table `CaveTiles.V3`; a letter means only what this table says)

| Letter | Thing | Solid | Notes |
|---|---|---|---|
| `#` `.` | rock, air | yes / no | |
| `S` `E` | way in, way out | no | off the left edge is no longer an exit in v3 |
| `F` | veil | no | drawn as a curtain; `needs: truesight` not required to pass, only to see it marked |
| `B` | rubble | yes | 2 strikes or a pound |
| `t` | thin floor | yes | pound, stalactite, boulder |
| `=` | shelf | one-way top 8 px | must touch rock on a side or have rock above within 6 sq (drawn hung by roots); the checker fails a floating one |
| `-` | sag bracket | one-way | must touch rock on one side |
| `_` | rotten span | one-way | |
| `^` | shard bed | no | on a floor |
| `n` | black thorn | no (hurts) | |
| `r` | pale root | yes until lit | |
| `H` | root tangle | no | any shape |
| `R` | hanging root / rope | no | a column under rock, as today |
| `%` | rough rock | yes | |
| `Y` | tied rope | no | a straight line of `Y` from rock to an `O`, `L`, `!` or `_` |
| `o` | spring cap | yes | |
| `M` `J` | breath vent, scald vent | yes | in the floor row |
| `~` | molten seep | no (hurts) | cinder kit only |
| `w` | water | no | an air square that starts wet |
| `,` | high-water mark | no | air. When a dam next to this bed breaks, water fills every non-solid square joined to a `,` at its row or below |
| `d` | silt dam | yes | squares of `d` that touch are one dam |
| `L` | floating log | node | draw `LL` where it starts (on water or a dry bed) |
| `O` | boulder | node | |
| `U` | ore bucket | node | two columns of `U` of equal length = one pair; the left starts high |
| `!` | loose stalactite | node | under rock |
| `i` | drip spike | node | under rock |
| `I` | slick rock | yes | |
| `N` | lantern niche | no | stands on a floor, against a wall |
| `u` `g` `b` | seep, glow cap, bat roost | no | `b` under rock |
| `T` `$` `*` `s` | pack, ore glint, lode or Stone, Sun Shard ore | `*` `s` yes | |
| `z` `k` `c` `x` | foes | | |

Water is a set of squares beside the grid (`water: Dictionary`), so a wet square keeps its letter (`H` under water still
climbs, `^` under water still hurts). Draining: every water square joined to the broken dam at or above the dam's lowest
row dries. Flooding: as `,` says. Both run a row every 20 f.

### 8.3 The robot

- **One robot for v3: the Godot `CaveRobot`** (real physics, presses buttons only). The python `cave_solver.py` simulates the
  pygame physics and is not extended; `redesign_check.py` skips beat for v3 and gets the static columns only (later PR).
- New test `caves/tests/test_v3_robot.gd`: for every file in `levels/v3/`, the robot takes `*` and leaves by `E` within
  3600 f x (width / 30), with the powers in `needs:` only, **0 hearts lost**, run with foes left out (`foes: false` arg: the robot proves the ground, the playtester proves the fights). It replaces `test_cave_robot.gd` cave by cave.
- Planner changes (grid rules of section 5): jump lift 2; `mantle` move: lip exactly 3 up (or 1-3 up across a gap of up to 3)
  when the lip square and two above are free; reach across 3 on the level, 2 going up, 4 going 2+ down.
- New moves, in the order the slice needs them (the rest come with their elements):
  `light` (stand where a pale root in the way is in reach and in line; hold `tool` until it is air; keep holding and walk until past it),
  `bait` (a loose stalactite over the route or wanted as a step: walk under its column, walk 2 sq back out, wait until its stub exists),
  `strike` (face a dam or rubble square within 1 sq, press attack until it is gone; then wait until the water sets hold still),
  `sag` (today's crumbly timing: never stand on a `-` longer than 40 f),
  `climb` on any `H` shape (a 4-neighbour walk over `H` squares),
  `wait` for a drip spike or vent clock (today's `_wait_trap_safe`, per clock),
  `float` (water squares are not walkable; a log's top is a standable square at the current surface).
  Later: `swing` (never had one: sample the release angle from the pump phase), `push` (boulders: plan over at most 3 resting spots a boulder), `ride` (bucket pair), `swim`, `tread` (at most 2 sq of deep water).
- The robot still ignores foes except to strike one in its way (`_fight`), as today. The playtester (`tools/playtest`) measures tries.
- Known debt: on phase-2 the Godot robot fails cave 01 (moving platforms) and the "ride" move is unverified (difficulty.md hand-over).
  The slice has no platforms, so it does not depend on either.

### 8.4 The editor

Not needed for the slice (the grid in section 10 is typed). After approval, one PR: `editor.py` gets a "v3" switch (reads
`format: 3`): its palette shows the v3 letters with small drawn icons, grouped Rock / Hazard / Climb / Weight / Water /
Light / Things / Foes; it checks what the table in 8.2 says (floating shelf, `R` `!` `i` `b` not under rock, a dam with no
`,` bed, a `U` pair of unequal length, a `Y` line with no load); "Can it be beaten?" runs
`godot --headless --path shadowfall res://caves/robot/check.tscn -- --file=<path> --json` and shows the robot's log.
It saves into `levels/v3/` or `my_caves/` and keeps every header line.

### 8.5 Save

No new save fields, `SAVE_VERSION` unchanged. `cave_done:<old file>` is written under the `replaces:` name, so a save
moves between old and v3 caves. Per visit only (not saved): lit niches, broken dams, stubs, broken spans, boulders. One
new flag, `caves_v3` (default true once the user approves; false = old caves). "Back to the last niche" in the pause menu
rebuilds the cave's movable things and puts the hero at the niche: no heart lost.

## 9. Build plan (small PRs, base phase-2, auto-merge rules of AGENTS.md)

Before anything: the slice needs two branches that have **no PR yet**: `monte-flora/under-emberhold` (cave_layers) and
`monte-flora/cave-objects` (soft lantern light, commit 1ef0a3e, marked WIP). Base the slice branch on under-emberhold and
merge cave-objects into it; if either is merged to phase-2 first, rebase on that.

**The slice = one DRAFT PR (`hold` label), five commits, each green on its own:**

| # | Commit | Files | Check |
|---|---|---|---|
| S1 | v3 feel: `feel` dictionary, mantle, heavy landing, camera look-ahead | `hero_side.gd`, `cave.gd` (camera) | `test_v3_feel.gd`: full jump 2.69 ±0.05 sq and 4.12 ±0.1 flat; 3-lip mantled, 4-lip not; old `test_hero_feel.gd` unchanged and green |
| S2 | Format 3: `CaveTiles.V3`, water overlay, the slice's elements (`N r - ^ ! H R d , L T u $ * S E`), raise lantern, dim light | `tiles.gd`, `cave.gd` split: new `cave_v3.gd` (elements), `props.gd` (log, stalactite), `light/` (reach, raise) | `test_v3_elements.gd`: one test per row of sections 3.1-3.5 used by the slice, numbers as written |
| S3 | Robot: planner rules + moves `mantle light bait strike sag climb float` | `robot/cave_robot.gd` | `test_v3_robot.gd` beats `v3/01_the_taproot.txt`, 0 hearts lost, 5 runs of 5 |
| S4 | Look: run drawing, earth kit, the Taproot's art.json and scene.json | `cave_layers.gd`, `tools/cave_layers.py` (`kind: run`), `levels/polish/…` | `test_cave_layers.gd` + a test that no element square is undrawn; film |
| S5 | Level file, 8 shots (section 10.5), a 60-90 s walk video, a before/after sheet against old 01 | `levels/v3/01_the_taproot.txt`, docs | the user looks |

Keep `cave.gd` (865 lines, a hot file) nearly untouched: v3 behaviour goes in new files that `build` calls when `format` is 3.

**After the user approves the slice** (order matters; each is one PR):
1. Rest of the elements in three PRs: weight (`O U Y t B _`), water (deep water, swim, rising water, `I u`), light and sound (`g b i J M o n ~ F %`, flare, truesight, foes and light).
2. Robot: `swing push ride swim tread`; `check.tscn`; redesign_check static columns for v3.
3. Editor v3.
4. Caves, one land a PR (2-4 caves), in land order; each PR: files, art.json, scene.json, robot green, playtester tries inside difficulty.md's band, shots. Emberhold first (Root Cellars, Vigil).
5. Turn `caves_v3` on; the castle's built-stone pass; then delete old cave files, the python solver's Shadowfall rules and `tiles_<theme>` sheets.

## 10. THE SLICE: The Taproot (`levels/v3/01_the_taproot.txt`)

Under Emberhold's oak. 66 x 22 squares (2.2 screens wide, 1.3 tall). No powers. Target: a first-time player 3-4 minutes,
1-2 tries (difficulty.md land 1); the robot about 60 s. Foes: 1 zombie, 1 spider. Hazard run: 4 (one shard bed), under a foothold.

### 10.1 The file (type exactly; every row is 66 long; column ruler above is not part of the file)

```
        000000000011111111112222222222333333333344444444445555555555666666
        012345678901234567890123456789012345678901234567890123456789012345
format: 3
kit: earth
name: The Taproot
land: emberhold
replaces: caves/01_the_easy_moss_cave.txt
needs: none
about: Under the village oak. The slice of caves v3.
 0      ##################################################################
 1      ##################################################################
 2      ##################################################################
 3      ###############################...R.!.......######################
 4      ###############################...R.........x..rr................#
 5      ############################......R............rr................#
 6      ############################...$..R......$...$.rr..$.............#
 7      ############################Tu....R..HH........rr................#
 8      ###############################...R..HH##############............#
 9      ###############################......HH##############............#
10      ###############################......HH...!.#wwwwwwwd$......$....#
11      #######................########......HH.....#wwwwwwwd..........$.#
12      #######....................rr.......$HH.....#wwwwwwwd...........E#
13      #######...........$........rr........HH.....#wwwww*wd..N......####
14      #.........$.....$...$....$.rr.$......HH.....############H,,,,,####
15      #...........$...........N..rr...............############H.....####
16      #.......$######.--.--..########.............############H.....####
17      .........######........########.........$...############H.....####
18      ..S..$...######...^^^^.########..$....$..z.$############H.....####
19      ########################################################H.LL..####
20      ##################################################################
21      ##################################################################
```

(Row and column numbers at the left and top are for this document only. A copy without them: generate from the block by
dropping the first 8 characters of each grid row. Squares are written (column, row).)
Note: with `needs: none` today's python robot treats `F` as rock; v3 has no `F` here and the Godot robot reads the v3 table.

### 10.2 Beat by beat

| # | Squares | What is there | What the player learns | Numbers |
|---|---|---|---|---|
| 1 | (0-8, 14-18) | The way in: a crack at the left, grey daylight, a rope down. `S` (2,18). Floor row 19. Glints at (5,18), (8,16) | Run, jump. The glint at (8,16) hangs by a wall 3 high | |
| 2 | (9-14, 11-15) | An earth step: solid (9-14, 16-18), lip 3 above the floor | **Mantle**: a jump alone (2.69) does not make 3; holding toward the lip pulls you up. Nothing below to lose | 14 f pull-up |
| 3 | (15-22, 11-18) | A pit 3 deep, floor row 19. Brackets `-` at (16-17, 16) and (19-20, 16). Shards `^` (18-21, 18) | **Weight**: the first bracket hangs over bare floor (15-17): if it tips you only fall and mantle out at (15) or (22). The second hangs over shards | sag 54 f; gaps 1, 1, 2 sq |
| 4 | (23-30, 12-15) | A root tunnel, floor row 16. Niche `N` (24,15). Pale roots `r` fill (27-28, 12-15) | **Light opens**: touching the niche lights it (checkpoint, hearts); its light reaches the roots (3-4 sq, clear line) and they curl away for good | roots open in 30 f |
| 5 | (31-43, 3-18) | The Taproot chamber, 13 x 16, floor row 19; you drop 3 into it from (30,15). Root tangle `H` (37-38, 7-14): its foot is 5 above the floor, out of reach. Loose stalactite `!` (36,3) | **Falling rock**: walking toward the root you pass under the stalactite: dust, ticks, it falls (about 1.7 s after the trigger) and its stub at (36,18) is the step. From the stub, jump: hands reach row 14 | warning 40 f; fall 15 sq |
| 6 | (39-43, 10-18) | Under the rock shelf: a zombie `z` (41,18) in the dark, a glint (40,17), a second stalactite `!` (42,10) | Optional. Bait the zombie under the stone (3 damage = dead), or fight it. The stone over the glint is warned like the first | zombie: difficulty.md numbers |
| 7 | `H` (37-38, 7-14), shelf top (39-43, 7) | Climb the taproot 8 squares to the shelf (floor row 8) | **Climb** any shape of roots; strike while hanging | 3.5 sq/s up: 2.3 s |
| 8 | (34, 3-8) rope `R`; alcove (28-30, 5-7): pack `T` (28,7), seep `u` (29,7) | Secret, off the route: from the top of the roots (37,7) jump left to the hanging root (3 sq out), swing, let go into the alcove. Drop back into the chamber (11 sq: a heavy landing, no heart) | A swing that sags; the first pack and its line: "Left my light at the bottom. Could not carry both." | the robot does not do this |
| 9 | (39-52, 4-7) | The gallery, floor row 8. A spider `x` hangs at (44,4). Pale roots (47-48, 4-7), no niche in reach | **Raise the lantern** (hold E): the roots open while it is up; you walk through at half speed and cannot strike, so deal with the spider first | reach 4 sq; regrow after 120 f |
| 10 | (53-55, 4-13) | The gallery ends over a shaft: drop 6 to a ledge (floor row 14). Niche `N` (55,13). Daylight comes down from the far side | A one-way drop, and a checkpoint before the last beat | heavy landing 8 f |
| 11 | dam `d` (52, 10-13); pool `w` (45-51, 10-13); lode `*` (50,13) | From (53,13) the silt wall is on your left, wet at its foot; a glint (53,10) above it. The lode shows as a faint light inside the rock mass, through the dam's seep line | **Water**: two strikes break the dam: the pool drains past you (80 f), the lode stands bare 2 sq inside | 30 f rumble first |
| 12 | sump (57-61, 14-19), marks `,` (57-61, 14), roots `H` (56, 14-19), log `LL` (58-59, 19) | Before: a dry pit 6 deep with a log lying in it and roots down its near wall (the way out if you fall in). After the dam: it floods to row 14 (120 f) and the log floats level with the ledge | The same water, used twice: what drained there fills here | log top 8 px over the surface |
| 13 | exit ledge (62-64, floor row 13), `E` (64,12) | Step from the root top (56) over 1 sq of water to the log (58-59), then jump 2 sq and 1 up to the ledge. A crack, grey daylight, dust | Leaving with the lode ends the cave (`cave_done`) | the dry pit is 5 wide: not jumpable (4.12 + coyote) |

Order is forced without any gate or lever: step (mantle) → brackets → niche (roots) → stalactite (root foot) → raised lantern
(gallery roots) → dam (lode, log) → out. The lode can be skipped only by not finishing the cave.

### 10.3 Fairness check (difficulty.md)

- Every hurt is warned: shards are seen from the lip; brackets sag 54 f; the stalactites tick for 40 f; the zombie's arms and the spider's rear-up are the difficulty branch's tells; deep water gives 150 f of treading and roots to climb out at (56).
- No foe or trap on a blind landing: the chamber drop lands on (31-32, 18), the zombie is 9 sq away; the shaft drop lands on (53-55, 13), nothing there.
- Niches at (24,15) and (55,13): nothing hostile within 3 sq. The longest walk back after a knockout is beats 5-9, about 25 s.
- No dead end: pit (mantle out both sides), chamber (stub is for good; mantle back to the tunnel at (30)), dry sump (roots), drained pool (walk out). After the shaft drop you cannot go back for the pack: it is optional, and re-entering resets the cave.
- Nothing needs a power. With dash (a return visit) the sump can be crossed dry: allowed.

### 10.4 The robot's script (what `test_v3_robot.gd` should see)

walk (2→8) · mantle (9,15) · walk to (14,15) · jump (16,15) · jump (19,15) within 40 f · jump (23,15) · walk onto (24,15) [niche] ·
wait until (27-28) are air · walk to (30,15) · drop (31,18) · walk to (36,18) · walk back to (34,18) · wait for the stub at (36,18) ·
jump onto (36,17) · jump to `H` (37,14) · climb to (37,7) · walk to (43,7) · stop at (45,7) ·
hold tool until (47-48) are air · walk, tool held, to (49,7) · walk to (52,7) · drop (53,13) · touch (55,13) [niche] · back to (53,13) facing left ·
strike x2 · wait until no water square changes for 30 f · walk to (51,13) · touch `*` · walk to (56,13) · jump to the log (58,13) ·
jump to (62,12) · walk to `E`.

### 10.5 The look (scene.json and art.json; rules of LAYERS.md and section 6)

Mood: under a great tree, wet, close, brown-black; the village's warmth is far above and reaches down only through the
taproot. Ramp: the earth kit. Accent: ember gold, used three times only: the taproot's cracks, the two niches once lit.
Grey daylight at the way in and the way out. Everything else is the lantern.

| Layer | What |
|---|---|
| far (scroll 0.25) | one wide painting: "the underside of an enormous tree's root mass in black earth, huge roots going away into darkness, a few pale stones caught in them, very dim", tinted 25 % to 120a08 |
| mid (0.55) | 4 silhouettes painted at size: two root columns, a slumped earth bank, a hanging root curtain; tint 0.7 |
| rock (1) | terrain from `#`: earth texture, `rim` 44, `deep` 0.16, `wobble` 1.0, cap: thin dull moss only where daylight falls (columns 0-8, 56-64), elsewhere bare wet earth with rootlets; `strands` under every overhang. Region (44-56, 8-21): grey cobble (the pool's bowl) |
| landmark | the taproot: one piece 110 x 400 px, hung from the roof at (37.9, 3), `over: true`, with the `H` run drawn into its lower half so the climb is the root itself; ember glow in its cracks (code light: radius 6 sq, alpha 0.5, flicker 0.2, colour e8a04a) and 25 ember motes drifting down. The only strong light in the cave |
| set pieces (earth-coloured, 4-6 a screen, none cosy) | a cracked clay jar on its side (4,18); a rotted basket (11,15); three hanging rootlet clumps over the pit; old candle stubs and soot at each niche; a broken pick and a rusted lamp hook at (26,15); a nest of dry roots under the shelf (40,18); pale mushrooms where water seeps at (53,13); a heap of silt and sticks at the dam's foot; bark and leaf litter under the exit crack |
| lights | daylight shaft at the way in (1, 13) 2 x 5 sq, grey-blue, alpha 0.35; the same at the exit (64, 4) 2 x 9 sq; niches (lit only): radius 190 px; the lode: radius 2 sq, pale, alpha 0.3, seen through the water |
| life | dust in both shafts; a drip at (36,3) and (42,10) (the loose stones) and at the dam; 2 `shy` pale beetles on the tunnel wall; sway 0.05 on every hanging root, `brush` on the three over the pit |
| front | two dark root loops on thick rock at (26, 9) and (46, 16): never over a pickup, hazard or foe |

Shots for the user (8): way in · the step (mid-mantle) · the pit with a sagging bracket · niche lit, roots half curled ·
the chamber with the taproot (stalactite falling) · gallery with the lantern raised · the dam breaking · the log afloat and the way out.

### 10.6 Done when

1. `test_v3_feel`, `test_v3_elements`, `test_v3_robot` green; every old Godot test and `pixi run test` unchanged and green (2 known `test_web` ffmpeg errors aside).
2. The robot beats the Taproot 5 of 5 (foes left out), no heart lost; a run with the mantle switched off fails at beat 2, with `r` made rock fails at beat 4, with the first `!` removed fails at beat 5, with the dam made rock fails at beat 11 (each mechanic is load-bearing).
3. `tries.sh avg "1 2 3" v3/01_the_taproot`: 1-2 tries.
4. In the 8 shots: no square edge, flat one-colour block or icon can be found; danger, path and pickups are told apart at a glance at gloom stage 0 and stage 3.
5. Old cave 01 still plays as before; the play copy is not changed.

## 11. Biggest risks

1. **Two feels at once.** Old caves keep 3.29 jumps until replaced; a bug in the switch breaks 33 levels. Guard: old `test_hero_feel.gd` must pass untouched.
2. **The robot.** The Godot robot is weak today (fails 01, no swing, "ride" unverified) and v3 leans on it alone. Push, swing and bucket moves are real work; if they slip, those elements wait, not the caves that do not use them.
3. **Unmerged ground.** cave_layers and the soft light are on branches without PRs; the difficulty branch too. Three merges before the slice is clean.
4. **Dim caves vs "seen at once".** Ink 0.30 everywhere may hide hazards on some screens; rule 4 of 6.1 and done-check 4 are the guard. Fall-back: 0.20.
5. **Art joins.** Runs of painted pieces can still read as tiles if variants repeat; mflux fails at small things and at "hanging" (under_emberhold.md). Budget 2-3 paint rounds for the kit.
6. **Scope.** About 30 letters. If the slice shows the builder is slow, cut in this order: bat roost, glow cap, ore buckets, tied rope, drip spike (use scald vents).
7. **Softlocks** from boulders, broken spans and one-way drops. Guards: "Back to the last niche", per-visit reset, robot checks.
8. **Slower hero** may feel sluggish to someone used to today's. The numbers are one dictionary: tune after the user plays.

## 12. Decisions that are the user's

1. **Heavier movement** (run 6.5, jump 2.69, mantle): yes as designed, or keep today's speed and add only the mantle? Pick taken: heavier.
2. **Every cave dim** (the lantern always matters), not only `dark: yes` caves. Pick taken: dim.
3. **The old pilot look of 01 and 02 goes** (pantry, lantern strings, tiled roofs, beacon bowl) in favour of bare earth. Pick taken: yes, per "more gritty, more earthy".
4. Nothing else needs you before the slice. After it: whether old caves are deleted or kept as a "Classic caves" option.
