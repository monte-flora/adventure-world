# Under Emberhold: the two-cave pilot (2026-12-29)

The ask: "These caves look too bland and uninspired ... lets create some levels ... Lets just start with 2 caves.
Remember these caves are sitting under Emberhold." Both caves are the Mines of Emberhold, so the village is
always felt above: its well, its cellars, its oak, its first houses. Craft rules used (all art original):
depth in layers, natural outlines, a place with a story and one landmark, light that shows the way, life,
and a rhythm of tight -> great chamber -> climb with a view -> a quiet place to rest.

**Audience (user, 2026-12-29): teens to adults; "tough but fair".** Tone: melancholy and mystery. People lived in
both places and were lost; nothing is cute. Muted colour, one accent, deep shadow with light that has a purpose.
You die, you see why, and a shrine puts you back within about 20-30 s. The GUIDE's kid caps (foes a screen,
hazard width) no longer bind; robot-beatable, fair shrines and no dead space do. Built with the cave layer system
(`shadowfall/caves/LAYERS.md`); the look is `levels/polish/<cave>/scene.json` plus painted pieces (not in git).

## 01 The Easy Moss Cave: the root cellars (72 x 27)

**Story.** You come down Emberhold's well. Under the village are its old cellars; the great oak's roots grew
through them and wrapped the first hearthstone, which still glows.

| Room | What you do | Feeling |
|---|---|---|
| Well bottom | start in a shaft of grey daylight, bucket and rope; ledge hops up the well; shrine | stillness; the way down was the only way |
| Cellar passage | low tunnel: shelves, barrels, dead lanterns and one lit; spikes under the low roof, a ladder | tight; someone stacked these and never came back |
| Great root chamber | hung root bridges, ladders, a vine; Zombie on the floor, Spider on the root knot, a spike trap at the gate; shrine at the gallery mouth | scale after the squeeze |
| Lantern nook (top right) | shrine + lever at the top of the climb, the whole chamber below | a watchman's rest, the chamber below |
| Hearthstone (landmark) | the root knot's gate opens: the diamond sits in the glowing hearth | the thing that was kept |
| Exit tunnel | Spider, door out | last bite |

**Route.** S -> passage -> chamber -> right-wall climb -> lever and shrine -> drop down the bridges -> hearth
(diamond) -> exit. **Loop / shortcut:** the high gallery runs back over the cellar to a one-way door into the
well: it opens from the gallery side, then the well's ledges link start and chamber top for good.
**Secret:** the old pantry (chest) is seen over the passage; gems on the well's ledge lead through the wall to it.
**Palette.** Dark earth and dull moss; one accent: ember gold (the hearth, the few lanterns still lit).

## 02 The Vine Garden: the buried first Emberhold (74 x 23)

**Story.** The first village sank long ago. Its garden never died: the vines glow now, and hold the houses up.
In the middle the first beacon still stands.

| Room | What you do | Feeling |
|---|---|---|
| Buried street | start between leaning house fronts; climb the vine up the house wall (safe ground) | tight; a Zombie in the street |
| Rooftops | crooked roofs, a chimney you climb down inside (house: Zombie, gems) | exposure; a spike trap |
| Hidden room | the cellar behind an iron gate in the sunken house: its lever is in the fallen bell tower | a secret that takes thought |
| Roof shrine | lantern shrine before the hops | rest before the crossing |
| Sunken garden | vine to vine over a floor of thorns (9 wide); a Spider and a shrine on the fountain terrace | the great chamber; skill |
| First beacon (landmark) | climb the last vine; the diamond sits in the beacon's bowl | the thing that was kept |
| Fallen bell tower | inside the tower on its side: two Skeletons, the lever, a shrine; back over the garden to the roofs (one-way door) | loop, shortcut |
| Way out | two spike traps and a Skeleton, shrine before them | wind-down |

**Route.** S -> vine -> roofs -> shrine -> three vines -> terrace -> beacon vine -> diamond -> drop -> exit.
**Palette.** Slate blue-grey stone and old timber; one accent: the vines' pale green-gold (and the beacon's flame).

## Numbers (redesign_check.py, robot included)

01 PASSES every row (1944 squares). 02 (1702 squares) is beaten by the robot and passes all rows but two kid caps
that no longer bind: 4 foes on one screen (cap 3) and a 9-wide thorn floor under the vines (cap 3).
