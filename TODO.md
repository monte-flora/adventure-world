# Adventure World - to-do list

Everything we've asked for and agreed on, in the order it gets built.
`[ ]` = not started, `[~]` = being built now, `[x]` = done (with the date).

## Phase 2: a bigger game that lasts a few hours (asked 2026-11-13, branch `phase-2`, see PHASE2.md)

Classic stays playable: the title screen offers Classic or Phase 2.

- [x] 2026-11-13 **Stage 1, the base:** title-screen choice, `phase2/` package, world map from files in `levels/world/`, no fog, save and load.
- [x] 2026-11-13 **Stage 2a, the world:** 3-4x bigger map in 6-7 lands, waystones for fast travel, lookouts that point to treasure. A 110x76 world in 8 land files (6 villages, the Desert Gate at level 3, two old bridges), lit waystones and a travel list, lookout towers that spot hidden chests, sand/snow/swamp looks.
- [x] 2026-11-13 **Stage 2b, people:** villages, townsfolk, a shop, a blacksmith, a guide, quest givers, dialogue with choices, a quest log on Q.
- [x] 2026-11-13 **Stage 2c, monsters:** visible on the map (no random fights), patrol and chase, first strike from behind, weak ones flee, a timing strike in fights.
- [x] 2026-11-13 **Stage 3a, the main quest:** Rosa starts it; 7 Light Stones, one per land (Home Meadow, Whispering Woods, Great Lake, Old Ruins, Frost Peaks, Sunscorch Desert at level 3, Murk Swamp), each from a person there for a cave, monsters or a lookout; with all 7 the Portal opens to Nightfall Hollow, the castle and the Shadow King, then a short ending takes you home to keep playing. Quest log and Rosa say where to go next; it's data in `phase2/data/main_quest.json`.
- [x] 2026-11-13 **Stage 3b, side quests:** 12 side quests, 2 in every village (`phase2/data/side_quests.json`, new people in `people_side.json`, goals in `phase2/side_steps.py`): letters between villages, a lost toy boat and a runaway frog to follow, beat Spiders/Sea Serpents/Frost Wolves/Scorpions, climb a lookout and dig up its chest, forge a Great sword for Bram, berries and a potion; rewards of gold, XP, food, arrows, a Great sword, armor, extra lives and treasure maps, and two quests where you pick the reward.
- [x] 2026-11-13 **Pause and save slots:** P/ESC pauses Phase 2 (frozen: Resume, Save game, Save and go to the title, Quit -> Save first?), 3 save slots on the title screen (Load lists them, Phase 2 asks which slot, D deletes), play time, the old save is slot 1 (asked 2026-11-13).
- [x] 2026-11-13 **New side panel and message box (Phase 2):** (asked 2026-11-13) the panel shows only what matters now: a hero card, a NEXT card from the main quest (an arrow, steps, the 7 Light Stones filling in), the pack as icons (nothing says "none"; hover for a tooltip), and the 2-4 keys that work where you stand ("SPACE talk to Rosa"); the newest message is big with a picture and glows, big news pops up as a toast, the little map has a gold pin; L message log, B big map, H every key; the welcome and How to Play goal are the Light Stones. `phase2/hud.py`, `phase2/draw_hud.py`, screenshots in `docs/ui-redesign/`.
- [x] 2026-11-13 **New art for people and the Shadow King (Phase 2):** every look redrawn with an outline, shades and a prop (plus a hunter), a 32x32 face for the dialogue box, and a new 36x36 Shadow King with glowing eyes and gems; Classic keeps the old art; `tools/art_preview.py` saves old-vs-new sheets in `docs/art-refresh/` (asked 2026-11-13).
- [x] 2026-11-13 **People on the map at 32x32 (Phase 2)** (asked 2026-11-13)
- [x] 2026-11-13 **New monster art (Phase 2)**, all but Skeleton and Ember Skull (asked 2026-11-13)
- [x] 2026-11-13 **The Hero at 32x32 (Phase 2)**, plus new monster art in caves and crisp map monsters (asked 2026-11-13)
- [x] 2026-11-13 **Cohesion pass before the first full play-test:** one box look and one key-hint row (`phase2/ui.py`) for the pause menu, save slots, talk, shop, quest log and the L/B/H pages; a face in the shop header; Phase 2 words on the title, Game Over and How to Play (7 Light Stones, Shadow King); the NEXT card's words match its arrow; toasts stay off the Shadow King's bar; a picture of every screen in `docs/cohesion/` (`take_screenshots.py`). Part B adds the play-through test (asked 2026-11-13).
- [x] 2026-11-13 **Phase 2 on its own Restricted itch.io page** (for the Chromebook; asked 2026-11-13): every merge into `phase-2` goes to the page in `ITCH_GAME_PHASE2`, main still goes to `ITCH_GAME`; the web build needed no fix (title choice, 3 save slots and the big world checked in a browser, pictures in `docs/phase2-web/`). **Still for you to do:** make the itch.io page (HTML, Restricted, password) and set `ITCH_GAME_PHASE2` (`web/README.md`, "Phase 2 page").
- [x] 2026-11-13 **5 new caves for the farthest Mines (Phase 2)** (asked 2026-11-13): files 13-17 in `levels/caves/`, hard ones, all beaten by the robot. Frost Peaks gets The Frozen Falls (13), The Icicle Tunnels (15) and The Glacier Crossing (16); Sunscorch Desert gets The Scorching Swings (14, three swinging vines) and The Fire Mountain (17, the lava rises). New rule: Mine i plays file i, so the classic map's 12 Mines keep caves 01-12 and all 17 Phase 2 Mines play a different cave. Pictures in `docs/new-caves/` (`tools/cave_preview.py` makes them). The user does the final editing.
- [ ] **Stage 4, balance:** about 2-4 hours of play, and a robot test that plays the main quest.

## Next: a teen version of Phase 2 (asked 2026-11-15, on `phase-2`)
- [x] 2026-11-14 **T1 Teen look and name.** Darker theme across Phase 2 (palette, UI, music mood), a cooler game name (agent picks one, easy to change; note the choice), and a fuller story (Shadow King backstory and motive, lore, darker but kid-safe tone).
- [ ] **T2 The world grows dark.** The overworld light fades very slowly over the game as the Shadow King pulls light from the world (story-linked; tie to the main quest's Light Stones).
- [x] 2026-11-14 **T3 R attacks everywhere.** Every attack uses R: map fights (Run moves off R, e.g. to X), cave sword swings, castle and throne. Update hints, tips, guide. Done: fights R attack / X run; caves, castle, throne R swing, G dig/open/pull; F stays the bow.
- [ ] **T4 Smooth overworld movement.** The Hero moves smoothly on the Phase 2 map instead of one square per step, and map monsters roam freely (not square by square).
- [ ] **T5 No random effects.** Remove `random_event` (thistle hurts, random heals, random armor) in Phase 2.

## Shadowfall: the redesign and the story (asked 2026-12-29, for teens and adults, on `phase-2`)

- [~] **Redesign:** caves and their mechanics redone, natural and gritty (one slice cave first); a bigger overworld with new art; difficulty for teens; the charcoal opening movie.
- [~] **Story in the game**, one PR each:
  - [~] 1. Story cards and the seven Stone memories; Memories in the pause screen; the blade is Emberwake.
  - [~] 2. The throne, the choice, three endings, Emberhold after.
  - [~] 3. The voice, the lantern's weight, Aldric, the night at the Gate.
  - [~] 4. Everyone's lines, the map's order, a main quest that moves on.
  - [~] 5. Shadowfall: visions, the brother, the Last Forge.
  - [~] Hrefna offers the side quest "Wolves of the Pass" once her chapter is done (asked 2026-12-30).
  - [ ] 6. The seven guardians (after the new caves' slice).
- [~] Play notes on the joined build (user, 2026-12-31):
  - [x] 2026-12-31 The first cave is slow: it drew everything 60 times a second, seen or not (162 ms a frame, now 4).
  - [x] 2026-12-31 The cave feels clunky: quicker start, stop, air steering, climb and pull-up; only long falls crouch.
  - [x] 2026-12-31 The first big root is too high: it hangs within a jump of the floor.
  - [x] 2026-12-31 What to do next is unclear: the first root, pale roots and dam say their key.
  - [x] 2026-12-31 The sword: a quick, big swipe, not a stab.
  - [x] 2026-12-31 Bigger screen: large window and full screen. Title: only the name. People on the map 30% bigger.
  - [x] 2026-12-31 Water: he floats at the top for ever; DOWN dives and he swims under water; five pale blue dots are his breath.
  - [x] 2026-12-31 Out of a cave you stand beside its own mine, also when you started straight in the cave.
  - [x] 2026-12-31 A PlayStation (or any) controller plays it all, from the title and the intro on, and the screen names its buttons.
  - [x] 2026-12-31 The Taproot is longer (robot 110 s, about 6 minutes for a person; not yet timed by one): air bells, the drowned hold, the digger's hollow.
  - [x] 2026-12-31 The Root Cellars and The Crumbling Vigil are longer (asked 2026-12-31: 5-7 minutes). Robot 145 s and 136 s, average test player 184-190 s and 190-220 s; no person has timed them.
  - [~] **One grand cave per land** (asked 2027-01-01): seven massive cave systems, each with a Stone and a boss; the planned caves become their areas, joined by doors, each area with its own background. Replaces the 25 separate caves.
    - [x] 2027-01-02 The plan for all seven (diagrams approved by "go ahead and start with Emberhold"). [x] 2027-01-02 The cave map (CREATE or the touchpad): only rooms he has been in, doors he knows, lit lamps, where he is.
    - [~] Real depth (asked 2027-01-01): something far away, something close to the camera, the hero in between. The three-room sample is loved (2027-01-02). [x] 2027-01-02 Emberhold's five areas. [ ] The other lands, each with its own turn.
    - [~] Thicker walls between sections, so you can't see what is coming (asked 2027-01-01): The shadow over unseen rooms looked weird and is gone (asked 2027-01-02). [x] 2027-01-02 Emberhold: real rock, 10 squares or more beside most rooms. [~] The Loomways and the Dripping Stair.
    - [~] The floor near the foot of the screen, and a sharper background (asked 2027-01-02): [x] 2027-01-02 the camera in every new cave; the pictures in Emberhold. [ ] The Weepingwold's pictures.
    - [~] [x] 2027-01-02 Emberhold is one cave, the Underoak. Next: the Weepingwold (the Spindle joins the Loomways and the Dripping Stair).
  - [~] Every old cave is replaced by a new one in the Taproot's look, before testing (asked 2026-12-31): 25 caves and a secret one, land by land.
    - The Root Cellars are the model from cave 4 on: its length and its kind of layout (asked 2027-01-01). Harder each time, not longer.
    - [~] Weepingwold: The Loomways, The Dripping Stair, The Weeping Deep, The Sister's Garden (secret)
      - [x] 2027-01-01 The Loomways (cave 4): 92 x 86, the thread you cut and ride, the great loom in the mist (background asked and loved 2027-01-01). Robot 163 s, average test player 270-356 s, 6.4 hits, 0 deaths; the user played it 2027-01-01: likes the length, "great maze structure".
      - [x] 2027-01-02 The Dripping Stair (cave 5): let the dam go and the lake fills; a robot and 8 average players finish it, no trap at any water level. [ ] Its depth and thicker walls come with the Weepingwold's turn.
    - [~] Hollowcrown: The Old Shaft, The Deep Stone Maze, The Sunken Bell
    - [ ] Drowned Mere: The Tide Cellars, The Glass Pools, The Drowned Bell Road
    - [ ] Wintermarch: The Frozen Falls, The Glacier Crossing, The Wintermarch Climb
    - [ ] Cinder Wastes: The Clinker Seep, The Fire Mountain, The Bellows Road
    - [ ] Mirefen: The Stake Road, The Reed Tunnels, The Mirefen Maw
    - [ ] Shadowfall: The Whisper Hollow, The Hollow Stair, The Shadow Stairs
  - [~] Then a test player goes through every cave: each can be finished, none is unfair (asked 2026-12-31). The Emberhold ones pass; new files are picked up by themselves.
  - [x] 2026-12-31 A "!" over whoever the main story waits for, first Warden Maera (asked 2026-12-31). It goes once you have talked; side quests get none.
  - [x] 2026-12-31 The Taproot works forwards and backwards (asked 2026-12-31, stuck after diving down the shaft): roots on both sides of the last wall, no spikes there, light down the flooded shaft, the lantern goes up in a dive too. Same rule for every new cave; tests check every place has a way out.
  - [x] 2026-12-31 The well rope in the Taproot leads somewhere: a hollow with a chest and a spider. Rule for every cave: no random features; what invites use leads to a way on, a reward, a danger or the story (asked 2026-12-31).
  - [x] 2026-12-31 Two sword swipes in the caves that take turns when you hammer the button: down, then a rising backhand; in the air too (asked 2026-12-31).
  - [x] 2026-12-31 Spikes in the new caves look deadly, not like plants: thick stained fangs, knee-high, seen in the dark (asked 2026-12-31).
  - [x] 2026-12-31 No gold veins in the new caves; a few chests to find instead (letter `C`, G opens it, 20 gold in Emberhold, once for good). Asked 2026-12-31.
  - [x] 2026-12-31 Taproot: fewer props; keep only what helps the level, the player or the story (asked 2026-12-31). Same rule for every new cave.
  - [x] 2026-12-31 Nothing floats in the caves: roots, pale roots and shelf fungus grow out of rock (asked 2026-12-31); `tests/test_cave_pieces.py` checks every painted piece.
  - [x] 2026-12-31 The mud dead looked torn: a rim drawn 4 pixels off when they face left, and two of them in one spot.
  - [x] 2026-12-31 The map says which key talks ("[CIRCLE] Talk"), until the first talk (asked 2026-12-31).
  - [x] 2026-12-31 Talk boxes say "Press X to continue", bottom right, once the words are all there (asked 2026-12-31). The PS5 cross button is called X everywhere.
  - [x] 2026-12-31 Taproot: no lantern under water; the roots down there let go by themselves once the light is taken (asked 2026-12-31).
  - [x] 2026-12-31 Made for a PS5 pad: PlayStation button pictures everywhere, CIRCLE goes back in menus, L1/R1 turn its tabs, changed buttons are kept (asked 2026-12-31).
  - [x] 2026-12-31 No words for a pocket of air: the player sees it (asked 2026-12-31).
  - [x] 2026-12-31 OPTIONS opens on the pack: gold, hearts, stones, items in pictures. Tonic and Blade Oil are carried and used anywhere, from the pack or with R2 (asked 2026-12-31). No arrows are sold or given: there is no bow.
  - [~] Caves bigger and harder: more climbing and dropping, maze-like, harder jump chains (asked 2026-12-31). The Taproot first as the sample; once liked, every other cave. 2026-12-31: the Taproot maze is built (108 x 107, three new shafts; robot 175 s, test players 4-7 hits, 0 deaths), played by the user in about 5 minutes: right for the first cave. 2027-01-01: Root Cellars (92 x 86; test players 257-294 s, 5-9 hits, 0 deaths) and Crumbling Vigil (110 x 118; 299-322 s, 8-10 hits, 0 deaths) built; waiting for the user's play before cave 4.
  - [x] 2027-01-01 Taproot: stuck at the foot of the left shaft (the Climb Out), reached early (asked 2027-01-01). Its roots now hang into the water, and roots under water are dark and still: no lantern opens those.
  - [x] 2027-01-01 Climbing: hands on the roots, not feet; roots get rungs (asked 2027-01-01). Built and tested.
  - [x] 2027-01-01 Stag fight, second round (asked 2027-01-01): roots one square higher; no blow while you hang on roots; he dies where the last blow lands (no walk home, no lantern); mushroom light 30 % dimmer; climbing sounds every other hand and softer. Built, in test.
  - [x] 2027-01-01 The Dawnstone's vision (asked 2027-01-01): plays in the hall as you take the Stone, and says the Stone is showing you what it saw; seven different kings in a ring of standing stones and an empty eighth throne (Hesperon is not there: they plot against him), a dark figure goes from ear to ear, and all of them say "There is not enough for eight. One must go." Built, in test.
  - [x] 2027-01-01 The whisperer (asked 2027-01-01): black wispy smoke with something of a man in it, no face; it thins out to nothing by one king and slowly gathers by the next, and speaks only once it is there.
  - [~] Cave backgrounds: ethereal, blurred, simple, hinting at a far bigger place (asked 2027-01-01). The three stills are approved (2027-01-01).
    - [x] 2027-01-01 The Crumbling Vigil: one far picture for the whole cave, the stone watcher above and a misty gulf below. Built and tested; the user has not walked through it yet.
    - [x] 2027-01-01 The Taproot and the Root Cellars the same way (asked 2027-01-01): one misty far picture each. The Taproot: one colossal hanging root in cold teal mist. The Root Cellars: tiers of ruined arches, one small lamp far off. The user has played both: drift and brightness are fine.
  - [~] Each cave harder than the one before; the Taproot maze is the easiest (asked 2026-12-31).
  - [~] Shafts less back and forth: wider, with platforms in the middle (held by a root, pillar or chain), in the Taproot and every later cave (asked 2026-12-31). Taproot, Root Cellars and Vigil built 2027-01-01; the user has played the Root Cellars and loves its length and design.
  - [x] 2027-01-01 A few flying bugs that disturb your jumps (asked 2026-12-31): the sexton beetle, three in the Taproot; it shoves, takes no heart, never starts at a man in the air.
  - [x] 2027-01-01 The Light Stone at the bottom of a cave sparkles or shines, so you see it matters (asked 2026-12-31): cold moving light and a note in every cave; 0/7 is hidden where there is no Light Stone.
  - [x] 2026-12-31 Worktrees cleaned up and the finished branches joined into #127 (asked 2026-12-31). Still apart: land borders, Weepingwold and Hollowcrown caves (unfinished).
  - [x] 2026-12-31 The stag Vargoth (asked 2026-12-31): a blow flashes red and knocks him back, a health bar, wood and bone sounds instead of a metal clang.
  - [x] 2026-12-31 The stag's fight is found out, not told (asked 2026-12-31): no tips. Both mushrooms blaze as you come in, so his first charge shows what light does to him; then they die and their spores stream to your lantern; lighting one makes him charge, and its light is used up each time it has opened him; a blow in the dark throws you back; the climbing roots hang two squares lower. The user beat him 2026-12-31 and calls him good to go.
  - [x] 2026-12-31 Cave sound (asked 2026-12-31): steps, sword, hits, hurt, jump, swimming, drips, bats, wind; music quieter; own sad tune for each new Emberhold cave.
  - [ ] Each new cave of the other lands gets its own tune when it is built (its land's tune plays until then).
  - [x] 2026-12-31 "[○] to talk" floats over anyone you are near and can talk to, every time (asked 2026-12-31).
  - [x] 2026-12-31 Maera's new opening (asked 2026-12-31): Wren sings at the well, the lamp by the fire dies, Maera speaks as the one who raised him; what the dark, the King and the Stones are is there to ask.
  - [x] 2026-12-31 The town fire burns: its flame moves (asked 2026-12-31).
  - [x] 2027-01-01 Land borders that make sense as geography: dense forest Emberhold/Weepingwold, river gorges, one escarpment, a mountain range; never lower than the hero (asked 2026-12-31; plan: `~/local-art-test/handoff/land_borders_brief.md`). All eleven are built. Later: vary the Wintermarch gorge's waterfall steps; walls inside one land are still low.
  - [x] 2026-12-31 Emberhold: the town fire bigger, and solid (asked 2026-12-31).
  - [x] 2026-12-31 Root Cellars: the pot shelf looks tilted (repaint it straight on); the painted stairs look walkable: make them real or cut them (asked 2026-12-31).
  - [x] 2026-12-31 Round stones can be pulled as well as pushed: hold G (Circle) beside one and step back (asked 2026-12-31).

## Now: being built in parallel sessions (asked 2026-11-08)

- [~] Go public: new repo monte-flora/adventure-world, name removed
- [x] 2026-12-17 **Shadowfall art without the website: `pixi run gemini-next --local`** (asked 2026-12-16). A picture model on this Mac (mflux, FLUX.2 klein) paints the same to-do list from the same words, the background is made the flat key colour, and the same import runs. It keeps the words and seed per picture, keeps a replaced picture in `rejected/`, and makes `local_sheet.jpg` of the run. Hero rows stay with Gemini unless named.
- [x] 2026-12-17 **Caves painted without the website: `pixi run local-caves`** (asked 2026-12-17). For each cave with no painting (redos first) the local model paints a tileable rock texture and a wide background for its Place:, the rock goes exactly where the cave file has `#` (lit lip on ledge tops, dark rim into the air, `dark: yes` caves brighter), then polish import. About 72 s a cave; the parts stay in `levels/polish/<cave>/local/` (git-ignored).
- [x] 2026-12-17 **Cave hero in the Gemini style (local)** (asked 2026-12-17; map hero too). `pixi run local-hero` paints the poses Gemini has none of (jump, crawl, roll, walk_down...; climb uses the Gemini back view) from Gemini's own frames; `pixi run import-hero-side` builds every row of `hero_side.png` (`tools/hero_rows.gd`), `import-hero` adds walk_down/roll/hurt to the map hero; map attack_side no longer mirrored the wrong way. Art stays local (not committed).
- [x] 2026-12-17 Shadow King and monsters in the painted style (local): `pixi run foes-local`
- [x] 2026-12-17 playtester: `pixi run playtest` plays Shadowfall as a kid (seeded 7-8 model) and a pro robot, writes `docs/teen/playtest/report.html` (difficulty, rewards, visuals, story, ranked fix list; fixes wait for the user's go).
- [x] 2026-12-18 Playtest fix 1: easier Secret Mine, Sunken Bell, Crystal Cave (shrine + spring half way, fewer monsters; Crystal Cave keeps its Skeleton: the robot test needs it) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 2: the Shadow Castle stands in Nightfall; stepping on it opens castle level 1 (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 3: Fire Mountain, Gate and the Lava Moat, Battlements eased (shrines, fewer zombies, slower rising lava) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 4: the Shadow King's first phase hits for 1 heart (PHASE1_HIT) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 5: New journey shows the 5 opening story cards (SPACE next, ESC skip) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 6: zombies tell longer and lunge shorter (ZOMBIE_TELL, ZOMBIE_LUNGE) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 7: a knockout keeps your gold by default (Vitals.KEEP_GOLD) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 8: less dark for 7-8 (GLOOM_LIMIT stage 1, DARK_PLACE 0.55, lantern 170 px; the title's dark art is left for the user) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 9: skeletons glow 2 s before shooting, slower arrows (SKELETON_TELL, ARROW_SPEED) (asked 2026-12-18)
- [x] 2026-12-18 Playtest fix 10: gem trails in long empty stretches and gems + a chest in every castle level (asked 2026-12-18)
- [x] 2026-11-12 **Cave 4, Cave 9 and the 3 Nightfall caves redrawn in the kid's style** (asked 2026-11-12). 20 rows tall, with twists and turns, up and down, and a few minutes of play each: Cave 4 "The Old Mine Shaft" (up the shaft, back along the middle, dig to the lever, down through a gate in the floor), Cave 9 "The Deep Stone Maze" (the exit is locked: climb the wall, swing on vines, crawl to the lever, ride a steam geyser up to the diamond, ride back over the lava), and The Whisper Hollow, The Hollow Stair and The Shadow Stairs (easy to hard, each with a diamond and a harder Sun Shard). Stone caves get a new back wall: layers of rock, cracks, old bricks and cobbles, wooden mine props, roots and fossils.
- [x] 2026-11-11 **Lives.** You start with 3 (a heart and "x3" on the panel). Out of health in a cave: lose a life, wake up outside its Mine with full health. On the map or in Nightfall Hollow: wake up at the nearest house (Nightfall: the nearest shrine). In the castle: back to the start of that level. Out of lives: an "Out of lives!" card, then 3 new lives, keeping everything. A LEVEL UP! card can offer "Extra life" (up to 9).
- [x] 2026-11-11 **The pickaxe lasts forever.** Digging never wears it out or breaks it; the panel says "never breaks". Swords still break. You can still craft one if you somehow have none.

- [x] 2026-11-08 **Mine entrances match their cave.** On the home map, a Mine to a green moss cave looks mossy, a red lava cave's Mine has red moss, and a blue crystal cave's Mine has ice crystals.
- [x] 2026-11-08 **Editor icons.** The editor's palette shows a picture for every block, including chests, platforms and monsters (now some are blank).
- [x] 2026-11-08 **The kid's caves in the game.** The 4 caves in `my_caves` (blue lvl 1, green lvl 1 and 2, red lvl 1) become real caves under Mines, and a review of their design is used to redo the other hand-drawn caves to match.
- [x] 2026-11-08 **A bigger Shadow Castle.** 5 castle levels before the throne room, maybe a maze where you find the right path (decided in a grill first).
- [x] 2026-11-08 **Not every cave has a diamond at the end**, so it pays to explore the map.
- [x] 2026-11-08 **Craft menu without numbers.** Pick an item with the mouse, or move up and down with the arrow keys, then press ENTER to craft it.

- [x] 2026-11-08 **Spooky intro music.** The intro cards get their own mysterious, ominous tune. When the cards end, the screen fades into the home world as its music fades in.
- [x] 2026-11-08 **A new world map** (decided in a grill first). A huge lake with the Portal on an island in the middle, and a brown path that keeps you safe from bad luck but stays far from water and forests, so you have to leave it.

- [x] 2026-11-08 **Automatic tests on GitHub.** The tests live in the repo and run on every push and pull request (GitHub Actions), so a change can't quietly break the game.

- [x] 2026-11-08 **A walking animation in caves and the castle** (scoping first). A side-view (profile) Hero whose legs swing back and forth as he walks.
- [x] 2026-11-08 **Climbing a ladder shows the Hero from the back**, not facing us.
- [x] 2026-11-08 **Hold the sword and pickaxe lower** in the side view, so they don't cover the Hero's face.
- [x] 2026-11-11 **Walking on the world map, old-school style.** The Hero faces the way he walks (front, back or side) and his 2 walking pictures take turns, one every step, then he stands still when he stops. The pictures are `WALK_DOWN_`, `BACK_STAND` and `WALK_UP_` in `sprites.py` (the sides use the cave walk); `MAP_STEP_TIME` in `game.py`.
- [x] 2026-11-08 **Play it in a web browser** (PR #16). `pixi run -e web build-web` makes the page, and GitHub builds it for every PR. It's on itch.io as a Draft.
- [x] 2026-11-08 **New versions go to itch.io by themselves** (PR #17), once the `BUTLER_API_KEY` secret and the `ITCH_GAME` variable are set on GitHub (see web/README.md).
- [x] 2026-11-08 **More engaging caves** (PR #18: three "recipe" caves with vines, slippery ice, healing springs and rising lava), using ideas from two level-design articles: teach one thing at a time, side paths and secrets, gem trails, vertical sections, rests after hard parts, themes that change how a cave plays.
- [x] 2026-11-08 **A more engaging overworld** (PR #21: 7 lands, landmarks that lift the fog, secret chests, signposts; PR #22: the gates, the Frosty Corner and a Secret Mine): regions with their own feel, landmarks, secrets and reasons to explore the new lake map.
- [x] 2026-11-08 **New cave art for the green, blue and red caves** (PR #19, plus PR #20 for the vines, ice, springs and rising lava), in the style of the user's two example sheets: mossy walls, hanging vines and glowing mushrooms; ice bricks, icicles and crystals; black lava rock with glowing cracks, red moss and embers.
- [x] 2026-11-09 **A skippable tutorial** (PR #24). Tip bubbles that pause the game and point at what they explain, the first time it matters: walking, fights, eating, forests, the Craft menu, water, Mines, jumping, ladders, digging and more. ENTER, SPACE or a click closes a bubble, S means "no more tips", and TAB on the title screen turns them on or off. The words live in `TIPS` in `tutorial.py`.
- [x] 2026-11-09 **Save over the game's caves in the editor.** The 10 hand-drawn caves and the 5 castle levels are text files in `levels/`. Open one in the editor and Save changes it in the game (it asks first); Save as still makes your own copy in `my_caves`.
- [x] 2026-11-13 **No spamming A in map fights.** In a fight on the map, A (and R, E and the buttons) wait 0.6 s at the start and after every turn, with the buttons dimmed, so mashing A does nothing. `BATTLE_PAUSE` in `game.py`.
- [x] 2026-11-14 **Play-test shortcuts for each part.** `pixi run nightfall` starts in Nightfall Hollow; `pixi run castle` and `pixi run throne` (already there as `--castle`/`--throne`) start by the castle and at the boss.
- [x] 2026-11-11 **Level up 3 times slower.** `XP_PER_LEVEL` went from 20 to 60: 60 XP to level 2, then 120 more, then 180... (The first ask was 4 times slower; on 2026-11-11 the user chose 3 times.)
- [x] 2026-11-11 **Smarter cave and castle monsters.** They walk back and forth within 2 blocks of their spot, and only come after you once you're within 3 blocks (and no more than 2.5 blocks above or below them), then go back to patrolling when you get away. A Skeleton that sees you stops, draws its bow with a blinking "!", and waits 1.2 s before its first arrow. Settings: `PATROL_RANGE`, `CHASE_RANGE`, `CHASE_HEIGHT`, `SKELETON_AIM` in `caves.py`. (PR #27)
- [x] 2026-11-11 **Shadow monsters in the editor's castle levels.** With the castle look, monsters you paint (and in "Play it!") are Shadow monsters, like in the real castle. (PR #27)
- [x] 2026-11-11 **Monsters only see you on their own level.** Above or below a monster (on a ledge, a step or the floor under it), it can't see you: no chasing, and Skeletons don't aim. `SAME_LEVEL = 0.9` in `caves.py` (your feet must be this close to its feet). (PR #32)
- [x] 2026-11-11 **Pull requests merge by themselves** once the tests and the web version pass (`.github/workflows/auto-merge.yml`), then the branch is deleted and the new version goes to itch.io. Put the `hold` label on a pull request (or make it a draft) to stop it.

## Next: a teen version of Phase 2 (asked 2026-11-15, on `phase-2`)
- [ ] **T1 Teen look and name.** Darker theme across Phase 2 (palette, UI, music mood), a cooler game name (agent picks one, easy to change; note the choice), and a fuller story (Shadow King backstory and motive, lore, darker but kid-safe tone).
- [ ] **T2 The world grows dark.** The overworld light fades very slowly over the game as the Shadow King pulls light from the world (story-linked; tie to the main quest's Light Stones).
- [ ] **T3 R attacks everywhere.** Every attack uses R: map fights (Run moves off R, e.g. to X), cave sword swings, castle and throne. Update hints, tips, guide.
- [ ] **T4 Smooth overworld movement.** The Hero moves smoothly on the Phase 2 map instead of one square per step, and map monsters roam freely (not square by square).
- [ ] **T5 No random effects.** Remove `random_event` (thistle hurts, random heals, random armor) in Phase 2.

## From the play-test on 2026-11-07

- [x] 2026-11-07 **Skip the intro.** Press S on a story card to skip the rest of the cards.
- [x] 2026-11-07 **Restarting skips the intro.** After you die (or win) and press ENTER to play again, the intro cards don't show again.
- [x] 2026-11-07 **Climbing walls work like a ladder.** Touch a climbing wall (`%`) and hold UP to climb its face slowly, DOWN climbs down, SPACE jumps off. Wall jumps still work, and get easier.
- [x] 2026-11-07 **Replace the Creeper with the Ember Skull.** A floating skull wrapped in flames, with glowing eye sockets. Same trick: it drifts at you, its fire flares brighter, then BOOM. New name and picture everywhere (map, caves, fights, title screen, help, guide).
- [x] 2026-11-07 **Background music.** One looping tune per place: the home world, each cave look (stone, crystal, lava, moss), Nightfall Hollow and the castle. Made from math like the sound effects. N turns the music on and off; M still turns off all sound.
- [x] 2026-11-07 **Bug: a Creeper blast can bring you back to life** if it was your 5th monster (finishing the quest heals you after you've already died).
- [x] 2026-11-07 **A cave editor** (`pixi run editor`): a palette of every building block drawn with the game's real art, paint and rub out with the mouse, Box fill, Undo, the look (stone, crystal, lava, moss, castle), 14 or 20 rows tall, any width. Open any cave or piece to start from, Save into the `my_caves` folder (one text file per cave). **Play it!** drops you into your cave, a checklist warns about a missing S/E/* and lava in the air, and **Can it be beaten?** sends a robot through it. Your caves are editor-only for now (the Mines don't use them yet).

## Next: forging swords and pickaxes (agreed in the grill)

- [x] 2026-11-13 Forging stays free, anywhere in a forest or on solid ground in a cave.
- [x] 2026-11-13 The forge game is 3 hammer strikes. Each one is Perfect (a gold zone, 8% of the bar), Good (a green zone, 24%) or Miss. The marker gets 15% faster each strike.
- [x] 2026-11-13 **Sword quality:** at least 2 Perfect and no Miss makes a **Great sword** (+1 damage, 24 hits). 2 or more Misses makes a **Cracked sword** (4 hits). Anything else makes a normal sword (16 hits).
- [x] 2026-11-13 Every forge fills one of your 3 sword slots, so you can only forge again when a sword breaks.
- [ ] ~~**Pickaxes** use the same 3-strike game~~ (dropped 2026-11-11: pickaxes never break now): a Great pickaxe lasts 15 digs, a normal one 10. A crack gives nothing, and you can try again straight away. Free in the forest, 2 wood in a cave.
- [x] 2026-11-13 About 1 in 3 swords ~~and pickaxes~~ in chests are Great (pickaxes never break, so they have no quality).
- [x] 2026-11-13 Tools warn you at 3 uses left (a chip sound, a message, and the pips turn red). The panel shows Great tools in gold and Cracked ones in red.

## Then: new things in caves (agreed in the grill)

- [x] 2026-11-11 Moving platforms that slide side to side (`P`) or up and down (`U`), and carry you.
- [x] 2026-11-11 **Platform range** (asked 2026-11-11): the P's or U's you draw are exactly the track, so you choose where a platform turns around (it never wanders until it bumps into something). The editor draws each track with red turn-around bars, and the checklist warns about tracks that can't move.
- [x] 2026-11-11 **New level parts** (asked 2026-11-11): secret walls (`F`), levers (`L`) that open iron gates (`G`) in caves too, flame jets (`J`) and steam geysers (`M`). All in the editor's palette, and the robot knows them.
- [x] 2026-11-11 **A smarter robot.** Its map of how far knows you can't fly, can't drop down through a ledge, and never touches spikes, lava or fire. So it got through the 5 hand-edited levels it was stuck on, and the editor's "Can it be beaten?" uses the same map now.
- [x] 2026-11-11 **Cave 1's lift** (asked 2026-11-11): the U's by the lever are now a real up-and-down lift from the floor, and the step you could hop over from is gone, so you have to ride it up to the lever. The editor's robot now tries 400,000 moves, like the test robot.
- [x] 2026-11-13 Swinging vines (`R`): you grab one by jumping into it, pump LEFT/RIGHT to swing higher, and SPACE lets go. Two new pieces use them (swing over the spikes, two vines over the lava); the robot can swing too.
- [ ] Falling stalactites: they shake, then drop when you run under them.
- [ ] Water pools you swim in (no breath meter).
- [ ] About 2 new cave files for each (in `levels/caves/`, drawn in the editor), all checked by the solver. The old caves stay as they are.
- [x] 2026-11-13 **Every Mine plays a cave file; the cave pieces are gone** (asked 2026-11-13): every Mine plays a file from `levels/caves/` the editor can open (more Mines than files: the files go round again, nearest Mine first), the Secret Mine gets its own file (`levels/secret/`), and the piece-built caves and the editor's "Cave pieces" list are removed. The 2 swinging-vine pieces live on as demo caves in `my_caves/`; no Mine has a vine (`R`) yet.

## Done: the Sunfang quest in Nightfall Hollow (about 12-18 minutes of play)

- [x] 2026-11-11 A new Nightfall Hollow map: a black river splits it in two, with one broken Shadow Bridge. The straight walk to the castle is gone. The chest in the west holds old planks that fix the bridge.
- [x] 2026-11-11 The Portal swallows the diamonds you bring from home.
- [x] 2026-11-11 **Sunfang's parts:** the Blade (3 diamonds found in Nightfall Hollow), the Hilt (6 dead wood, in the Craft menu) and the Sun Gem (3 Sun Shards).
- [x] 2026-11-11 3 shadow Mines with hand-drawn dark caves (`levels/shadow`, a new spooky look), each with a diamond and a harder-to-reach Sun Shard, easy to hard. The robot checks them.
- [x] 2026-11-11 3 dark shrines, each guarded by a **Shadow Guardian** (24 health, hits for 3-5, stays put). Beat it, then SPACE lights the beacon. Dark shrines don't heal until they're lit.
- [x] 2026-11-11 Each lit beacon makes Nightfall Hollow a little brighter, and all 3 wake the forge at the castle gate.
- [x] 2026-11-11 The Sunfang forge is 3 steps: heat, hammer, cool. A failed step comes again.
- [x] 2026-11-11 A Sunfang checklist in the panel: Blade, Hilt, Sun Gem, Beacons.

## Next: more to do in Nightfall Hollow (the user wants them in this order, one pull request each)

- [x] 2026-11-11 **B. A lantern that grows.** You see 2 squares at first; each lit beacon adds 1 (up to 5). Shadow monsters near a lit beacon hit 1 less and move slower.
- [x] 2026-11-11 **D. Landmarks with secrets.** The Dead Giant Tree (west) and the Black Lighthouse (over the bridge): climb them (SPACE) to lift the fog and make the Mines sparkle (the lighthouse shows every Mine). Two signs point the way, and a hidden chest with a diamond ring is tucked between rocks in the south-east.
- [x] 2026-11-11 **C. Wren the ghost.** She waits near the start and has lost 3 lanterns (two on the west side, one in the north-east corner over the bridge). Bring them back for armor and a map hint.
- [x] 2026-11-11 **E. The Shadow Warden.** A tougher guardian (36 health, hits 4-6) stands in front of the bridge. You have to beat it to cross.
- [x] 2026-11-12 **F. Night events.** Every 40 turns the moon rises for 15 turns: shadow monsters notice you from 2 squares farther (not in beacon light, not on a shrine). A little wisp appears; follow it 3 hops and it leaves a gift (food, armor or gold). Gentle: no new monsters, no extra damage.
- [ ] **G. Treasure map.** Find map pieces; an X shows on the minimap where a chest is buried.
- [ ] **H. A way home** (only if the user asks): the Portal works both ways after the first beacon, and the home world gets something to do.

## Done: the Shadow King (part 6d), PR #14

- [x] 2026-11-08 A boss fight in the throne room (`throne.py`, start it with `--throne`) that lasts about a minute. He slashes his sword with a glowing warning first, throws shadow fireballs you jump over, and gets angrier at half health.
- [x] 2026-11-08 A healing nook he can't reach, with 10 health in total.
- [x] 2026-11-08 Losing wakes you by the throne room door with full health (changed from the castle entrance, since the castle now has 5 levels). He gets all his health back too.
- [x] 2026-11-08 The ending story: the light comes back, then THE END with your stats.

## Last: the guide (part 6e)

- [ ] A guide chapter about the story, Nightfall Hollow, the castle and the boss.
- [ ] Retake every screenshot, since many still show the old Hero and the all-forest map.
- [ ] Update the README.

## Done

- [x] 2026-11-12 **Stronger arrows, and fire arrows in Nightfall Hollow.** Arrows hit 3-5 (was 2-4) and 2-3 on the Shadow King (was 1-2). Stepping through the Portal turns them into fire arrows: +2 damage, a flame on the tip, "fire arrows" in the pack.
- [x] 2026-11-12 **Your sword in map fights.** In a fight on the map you hold your sword (or Sunfang), and it swings down when you attack. No sword, empty hands.

- [x] 2026-11-12 **Every cave is a file you can edit.** The 2 Mines that had caves snapped together from pieces now have their own files (`04_the_old_stone_cave.txt`, `09_the_old_stone_maze.txt`), so `levels/caves` has 12, one per Mine, and every Mine keeps the cave it had. The 3 Nightfall caves show in the editor's Open list too.

- [x] 2026-11-07 Pixi setup, bigger map with a camera, platformer caves, guide chapters, houses, boats, Sea Serpents
- [x] 2026-11-07 Story and Nightfall Hollow (6a), forging Sunfang (6b), the castle level (6c)
- [x] 2026-11-07 Fields and forests (8 wood per tree), fewer dead trees in Nightfall Hollow
- [x] 2026-11-07 XP level-up powers, lava pools in the floor, moss/ice/fire cave looks, the Hero as a knight
- [x] 2026-11-07 Ladders, ledge grab, ground pound, crawling, climbing walls, 8 new cave pieces
- [x] 2026-11-07 One Craft menu on C that stays open, slower leveling (20 XP), swords last 16 hits, pickaxes 10
