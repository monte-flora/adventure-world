# Under Emberhold: the two-cave pilot (2026-12-29)

The ask: "These caves look too bland and uninspired ... lets create some levels ... Lets just start with 2 caves.
Remember these caves are sitting under Emberhold." Both caves are the Mines of Emberhold, so the village is
always felt above: its well, its cellars, its oak, its first houses. Craft rules used (all art original):
depth in layers, natural outlines, a place with a story and one landmark, light that shows the way, life,
and a rhythm of tight -> great chamber -> climb with a view -> cosy rest. Built with the cave layer system
(`shadowfall/caves/LAYERS.md`); the look is `levels/polish/<cave>/scene.json` plus painted pieces (not in git).

## 01 The Easy Moss Cave: the root cellars (72 x 27)

**Story.** You come down Emberhold's well. Under the village are its old cellars; the great oak's roots grew
through them and wrapped the first hearthstone, which still glows.

| Room | What you do | Feeling |
|---|---|---|
| Well bottom | start in a shaft of daylight, bucket and rope; ledge hops up the well for gems | safe, "look up!" |
| Cellar passage | low tunnel: shelves, barrels, lantern string; a step, a barrel stack with a ladder | tight, warm |
| Great root chamber | the cave opens: root bridges, ladders, a vine; Zombie on the flat floor; mushroom to a chest | wow, lots to climb |
| Lantern nook (top right) | shrine + lever at the top of the climb, the whole chamber below | cosy rest with a view |
| Hearthstone (landmark) | the root knot's gate opens: the diamond sits in the glowing hearth | the reward |
| Exit tunnel | Spider on flat floor, door out | short wind-down |

**Route.** S -> passage -> chamber -> right-wall climb -> lever and shrine -> drop down the bridges -> hearth
(diamond) -> exit. **Loop / shortcut:** the high gallery runs back over the cellar to a one-way door into the
well: it opens from the gallery side, then the well's ledges link start and chamber top for good.
**Secret:** the old pantry (chest) is seen over the passage; gems on the well's ledge lead through the wall to it.
**Palette.** Deep moss green and brown earth; one accent: ember gold (lanterns, hearth).

## 02 The Vine Garden: the buried first Emberhold (74 x 23)

**Story.** The first village sank long ago. Its garden never died: the vines glow now, and hold the houses up.
In the middle the first beacon still stands.

| Room | What you do | Feeling |
|---|---|---|
| Buried street | start between leaning house fronts; climb the vine up the house wall (safe ground) | tight, curious |
| Rooftops | crooked roofs, a chimney you climb down inside (house: Zombie, gems) | a view, a dare |
| Hidden room | gems on the house floor lead through the wall to a chest | secret |
| Roof shrine | lantern shrine before the hops | cosy rest |
| Sunken garden | hop glowing vine to vine over two thorn patches; fountain terrace with a spring | the great chamber |
| First beacon (landmark) | climb the last vine; the diamond sits in the beacon's bowl | the reward |
| Fallen bell tower | a tunnel inside the tower lying on its side, back over the garden to the roofs (one-way door) | loop, shortcut |
| Way out | Skeleton on flat floor, door | wind-down |

**Route.** S -> vine -> roofs -> shrine -> three vines -> terrace -> beacon vine -> diamond -> drop -> exit.
**Palette.** Slate blue-grey stone and old timber; one accent: glowing vine green-gold (and the beacon's flame).

## Numbers (redesign_check.py, robot included)

Both PASS every row of the GUIDE, sizes included (1944 and 1702 squares); no limit had to be broken.
