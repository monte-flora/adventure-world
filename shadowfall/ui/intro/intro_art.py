"""The opening movie's pictures (ui/intro.gd): the stills each shot moves with camera, light and dust.

  python shadowfall/ui/intro/intro_art.py placeholders        the plain stand-ins in ui/intro/ (committed)
  python shadowfall/ui/intro/intro_art.py paint [name ...] [--seed N]
        paints the real pictures on this Mac (mflux, FLUX.2 klein, 1-2 minutes each) into ui/intro/painted/,
        which git ignores: the game shows a painted picture when it is there, else the stand-in.
        Run it through ~/local-art-test/tools/heavy.sh (one heavy job at a time).

The prince is one man in every shot: `prince_sun` is painted from words alone, and the other pictures of
him are painted FROM that picture (mflux's edit tool), so paint it first and look at it. His last form is
painted from the game's own Shadow King portrait (art/ui/shadow_king_portrait.png), and the hero from
art/ui/hero_portrait.png. All are 1344x768 (the view is 960x540, so there is room to move).
The look is charcoal and ink; intro.gd's shader also takes out the colour that is left, but for gold and violet.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
SIZE = (1344, 768)
UI_ART = os.path.join(HERE, "..", "..", "art", "ui")

STYLE = ("Style: a rough charcoal and ink drawing on grey-brown paper for a sombre dark fantasy film: heavy black "
         "shadows, scratchy charcoal strokes, smudges, paper grain, drifting ash and dust, almost no colour, only "
         "greys and dull browns%s. Strong simple shapes, serious, melancholy and restrained, realistic "
         "proportions, no gore. No wings, no halo, no religious symbols. No text, no letters, no logos, "
         "no signatures, no watermark, no border, no frame.")
GOLD = ", with pale warm gold only in the sunlight"
VIOLET = ", with glowing violet only in the gem and the eyes"
PRINCE = ("the same young prince as in the picture: the same gentle face, the same long fair wavy hair, the same "
          "thin silver circlet, the same white and gold robes and white cloak, the same clear diamond-shaped gem "
          "on his chest")

# name -> (seed, pictures it is painted from, accent colour, words)
LAYERS = {
    # (the cross tips of two spires in prince_sun and prince_reach were taken off by hand)
    "prince_sun": (21, [], GOLD,
                   "A beautiful gentle young prince with a kind face and long fair wavy hair to his shoulders, a thin "
                   "silver circlet on his brow, in simple white and gold robes and a white cloak, one clear diamond-shaped crystal gem on the "
                   "middle of his chest. He stands on the left on a high stone terrace at the edge of a bright "
                   "city of tall towers, seen from the side from the knees up, his face lifted with closed eyes "
                   "into the warm light of a big low sun on the right. Peaceful."),
    "cast_out": (41, ["prince_sun"], GOLD,
                 "A new scene with " + PRINCE.replace("young prince", "young prince, about twenty-five years old,") +
                 ". He stands alone in the dark on the left, seen from the side, both empty hands held out open. On "
                 "the right is a huge stone gate full of blinding pale sunlight. In the gate a wall of soldiers, flat "
                 "black faceless shapes, charge their pikes at him: the long pikes lie horizontal, all parallel to the "
                 "ground, stretching from the soldiers across the middle of the picture to the left, their sharp points "
                 "stopping just before his chest. No pike stands upright. His hands hold nothing. His ear is small and "
                 "round."),
    # (the one in use is then turned 20 degrees, head down)
    "prince_fall": (52, ["prince_sun"], GOLD,
                    "The same young prince, the same face, long fair hair, silver circlet, white and gold tunic, white "
                    "cloak and gem, drawn small and whole in the middle of plain pure black. He has been dropped from a "
                    "great height and falls backwards: his body is bent like a V seen from the side, hips lowest, both "
                    "knees and both feet up on the right, both arms and hands reaching up on the left, hair and torn cloak "
                    "whipping upwards past him. Two legs in white trousers, two arms, no more. Limp, helpless, stricken. "
                    "Nothing else, only black."),
    "kneel_1": (24, ["prince_sun"], "",
                "A new scene with " + PRINCE + ", now dusty and torn. He kneels alone in the middle of the "
                "picture on bare black rock in a huge dark cavern, seen whole from the front, head bowed, broken, hands "
                "on the ground, one thin grey beam of light on him. Ash drifts down."),
    # (the crown of the one in use was then repainted, seed 61, from a cut-out of the crown in kneel_3)
    "kneel_2": (34, ["kneel_1", "king"], VIOLET,
                "The first picture, the same man with the same face, the same long fair wavy hair falling over his "
                "shoulders and the same thin silver circlet, still kneeling on the same rock in the same dark cave, seen "
                "from the front. Now black iron armour plates like those in the second picture cover his shoulders, arms "
                "and chest over his torn white robes, and the gem on his chest glows violet. In the upper right a long "
                "thin black arm comes out of the darkness and holds out a crown of black iron spikes to him. Only the arm "
                "and hand are seen, the rest is lost in black. He looks up at the crown and stretches one open hand "
                "towards it, not yet touching it; his other hand hangs down and rests on his knee. He has exactly two "
                "arms. His head is bare but for the circlet."),
    "kneel_3": (26, ["kneel_1", "king"], VIOLET,
                "The same dark cavern and place as the first picture, but now the armoured king from the second "
                "picture stands up there, seen whole from the front in the middle: the same black spiked armour, "
                "the same tall crown of black spikes, the same closed helmet with two glowing violet eyes, the "
                "same violet gem on his chest, a torn dark cloak. No beam of light."),
    "lands": (27, [], "",
              "A wide high view over many dark lands at dusk under a heavy sky: rolling hills, forests, a river, "
              "far mountains, and a few tiny villages as small dark clusters of roofs. No lights, no fires, no "
              "sun. Empty and quiet."),
    "hero_lantern": (28, ["hero"], ", with warm gold only in the lantern's light",
                     "A new scene with the same hooded traveller as in the picture: the same dark hood and cloak, "
                     "the same leather coat, the same lantern, but the lantern is large and heavy. Seen from the "
                     "side from the knees up on the left, on a bare dark hill at night, bent a little under its "
                     "weight, heaving the lantern up onto one shoulder with both hands. It is the only light: "
                     "everything else is darkness, empty black hills and a huge black sky."),
    "prince_reach": (31, ["prince_sun"], GOLD,
                "Keep this picture exactly as it is: the same prince in the same place, the same terrace, the same city, "
                "the same sun in the same spot in the sky. Change only two things: his eyes are open, and his near arm is "
                "stretched out straight in front of him, the palm open and empty, the fingers spread, reaching out over "
                "the city. He holds nothing. The sun stays far away in the sky above his hand."),
    # not in the movie: a story card's picture (rules/data/story.json). No stand-in: without it the card is black
    # (the one in use is put together by ~/local-art-test/story_cards/eight/build.py: a crown each for two kings, and the
    # eighth throne empty (Hesperon was not asked); with it come mem_eight_front, the kings on the left cut out, and mem_shade, who moves behind them)
    "mem_eight": (3, [], ", with warm gold only in the flame, its light and the crowns; faint colour in the kings' clothes",
                  "A secret meeting of exactly eight kings at night on a small rocky island in a vast black lake, in the open under an enormous storm "
                  "sky. A ring of colossal ancient standing stones towers round them and fades into mist. In the exact middle a great low stone bowl "
                  "holds one tall golden fire. The eight kings sit on rough stone thrones in mirror symmetry, four on the left and four on the right, "
                  "nobody in the middle, every one a completely different man in face, age, clothes and crown. No woman, nobody standing."),
    # the other Stones' memories (rules/data/story.json), no stand-ins either
    # (the one in use: a crease across the cloth's fold taken out by hand)
    "mem_shroud": (204, [], ", with warm gold only in the hearth fire and its light on the faces",
                   "Four women weavers of an old northern village sing together as they sew, in plain medieval wool dresses, their long hair in braids, "
                   "bareheaded. They sit side by side behind one long low wooden table in a dark hall at night, seen whole from a little way off, small in a "
                   "huge dark space, a hearth fire glowing low on the far left. Their faces are lifted and calm, eyes closed, mouths open in a "
                   "slow song, not afraid. They sew one enormous plain black cloth that covers the table, spills off it and lies in heavy folds "
                   "across the whole floor towards us; both hands of each woman rest on it, a needle and thread stands in it. Nobody looks at the cloth. Exactly four women, "
                   "each with one head, two arms and two hands. The cloth is empty black, no pattern. The drawing is dark right out to every edge and corner: "
                   "no bare paper, no pale margin."),
    "mem_bells": (214, [], ", with warm gold only in the distant lit doorway of the feast",
                  "A dark stone hall at night. On the far left, small and distant, an open arched doorway glows gold: through it a "
                  "feast is seen, a long table with a few tiny guests as simple black shapes, and three big bronze bells swinging above them. "
                  "On the right, near us and in deep shadow, stands one colossal shut door, many times taller than a man: one single "
                  "smooth flat slab of bare black stone, plain and blank, no bars, no straps, no panels, no lines, no studs on it. "
                  "At its foot one small thin person in a ragged cloak, seen from behind, beats on the door with one raised clenched fist; the other arm hangs down. "
                  "Exactly one person at the door, two arms. The drawing is dark right out to every edge and corner: no bare paper, no pale margin."),
    # (the one in use: the windows at the edges taken into the dark; moved up 55 pixels, so the words do not cover the shards)
    "mem_hammer": (225, [], ", with blinding white-gold only in the fire on the anvil and in the shards",
                   "A vast black forge hall. In the middle one heavy iron anvil with a blinding white-gold fire burning on top of it. One big medieval smith in a tunic and a long leather apron, "
                   "a flat black shape seen from the side on the right of the anvil, holds one great hammer high above his head with both hands, about to strike. Two "
                   "more smiths stand back on the left as still black shapes with their arms at their sides. On the dark floor in front of the anvil lie exactly "
                   "seven small bright glowing shards, apart from each other. Exactly three people, every one has one head, two arms and two legs. Everything is small and in the upper "
                   "half of a huge dark space; the lower third is only empty black floor. The drawing is dark right out to every edge and corner: no bare paper, no pale margin."),
    "mem_lamplighter": (236, [], ", with warm gold only in the one ember inside the lantern",
                        "One medieval lamplighter, a man in a long worn dark wool cloak with a hood over his head, walks away from us into thick grey fog on a narrow marsh path, seen whole from behind, "
                        "small, in the middle of the picture, already half lost in the fog. One hand carries a small old square iron lantern with one gold ember "
                        "glowing in it, the other arm hangs at his side, empty. Tall dark reeds stand on both sides. Exactly one man, two arms, two legs. "
                        "No posts, no buildings. Night, quiet and empty. The drawing is dark right out to every edge and corner: no bare paper, no pale margin."),
    # (the one in use: his right hand mirrored from the left, which has all its fingers; the gem made plain)
    "kneel_old": (102, ["kneel_1", "third_morning"], "",
                  "The first picture again, the same dark cavern, the same thin grey beam of light, the same kneeling pose seen whole "
                  "from the front, both hands on the ground, but the man is now the extremely old man of the second picture: the same "
                  "gaunt deeply wrinkled face, sunken cheeks, long thin white hair and white beard, thin bony arms, the same thin plain silver "
                  "circlet, torn grey rags. Head bowed, broken. Around him on the rock lie broken pieces of black armour crumbling into "
                  "heaps of grey ash. One man alone, exactly two arms and two hands with five fingers each."),
    # (the crown of the one in use is the intro's own crown, set on the hood by hand)
    "stair_down": (72, [], ", with warm gold only in the lantern's light and one small violet glint on the crown",
                   "A narrow steep stone stair goes straight down between two bare black rock walls into total blackness. "
                   "One small hooded traveller in a long dark cloak, seen from behind and above, walks down it in the middle "
                   "of the picture. On top of the hood sits a crown of black iron spikes. The left hand holds a small lit "
                   "lantern at arm's length, the right hand holds a plain drawn sword pointing down and away to the right, low beside the leg. "
                   "Exactly one person, two arms. The lantern lights only a few steps; all below is black. The drawing is "
                   "dark right out to every edge and corner: no bare paper, no pale margin."),
    # (the one in use is moved up 170 pixels, dark below, so the words do not cover the sword)
    "blade_breaks": (112, [], ", with bright warm gold only in the fire",
                     "At the foot of a narrow stone stair in total darkness, close to the ground: a small old iron lantern stands on the stone "
                     "floor, its glass burst, and a sword has been broken over it: the blade is snapped in two, the hilt half lies on the floor "
                     "on the left, the point half lies on the floor on the right, apart from each other. Out of the broken lantern a great "
                     "stream of golden fire and sparks rushes up and spreads out to both sides through the dark, lighting the lowest steps. "
                     "No people, no hands. The drawing is dark right out to every edge and corner: no bare paper, no pale margin."),
    "beacon_lantern": (121, [], ", with warm gold only in the lantern's flame and a little in the dawn sky",
                       "A small old iron lantern with a handle hangs, lit, from one curved iron hook set in the rough stone wall of an old "
                       "watch tower on the right. It is dawn: behind it a wide pale sky over low misty hills and a few small village roofs far "
                       "below. The small flame is steady and gold. Nobody is there: no people, no birds. No posts, no beams, no "
                       "signs. Quiet and empty."),
    "third_morning": (92, [], ", with soft warm gold in the sunrise and on everything it touches",
                      "Exactly three people stand in a huge plain stone gateway at the edge of a dark hall, small in the picture, seen from the side "
                      "in profile, all facing right towards a pale gold sunrise over low misty hills. In front an extremely old frail man, thin and bent, "
                      "with long white hair and a thin silver circlet, in torn grey rags, both thin arms stretched out in front of him, "
                      "his open empty hands held out to the sunlight. Close behind him two thin people in hooded grey "
                      "cloaks hold him upright by his back and shoulders. Everyone has two arms and two legs. The left half is dark. Quiet, warm, the end of a long night."),
    "hands": (72, [], ", with warm gold only in the fire and its light on the skin",
              "A close view of two open human hands, palms turned up, side by side, held out to the warmth of a small campfire "
              "at the bottom of the picture. Exactly two hands, each with four fingers and one thumb, worn and rough. Across the "
              "middle of each palm runs one straight dark worn stripe, an old callus from carrying a heavy iron handle. The "
              "sleeves are dark cloth. Everything behind is black. No face, no other people, right out to every edge dark."),
    # (Shadowfall's own people, by the shrines' light: seen again with fewer in it, story_card.gd "reach";
    # the one in use is moved up 150 pixels, dark below, so the words do not cover the lamps)
    "vision_people": (154, [], ", with warm gold only in the one candle's flame and its light on the nearest faces",
                      "Exactly eight very thin gaunt grey people in worn ragged cloaks, men and women, old and young, sit on the ground in a half "
                      "ring behind one single small lit candle on the bare rock floor of a vast black ruined hall, seen from far off, small in a huge "
                      "dark space, high black emptiness above them. Each one holds in the lap one old square iron lantern with glass panes and a ring "
                      "handle; every lantern is dark, empty and unlit. Calm, patient, tired faces lit only by the candle. The candle is the only light. "
                      "Every person sits apart from the next, everyone has one head and two arms. Everything behind them is lost in black. The drawing "
                      "is dark right out to every edge and corner: no bare paper, no pale margin."),
    # (the one in use: moved up 90 pixels; the doors' iron straps painted out; a soft light added in the basket)
    "basket": (162, [], ", with warm white-gold light only in the crack and inside the basket",
               "Two colossal shut stone doors of a black gate in total darkness, and where they meet one long narrow jagged crack, through "
               "which comes a thin line of gold daylight. On the ground in front of the crack one thin woman in a plain ragged grey hooded cloak kneels, "
               "seen from the side in profile, facing right, small in a huge dark space. Her two arms are stretched out in front of her, and with both hands she "
               "pushes a small woven baby basket, a cradle filled with folded cloth, into the foot of the crack: the front half of the basket is already inside the light. "
               "A soft round white-gold glow comes from inside the cloth, not a flame, not a candle. Exactly one woman, two arms, two hands. The crack "
               "is far too narrow for her. Everything else is black. The drawing is dark right out to every edge and corner: no bare paper, no pale margin."),
}
REFS = {"king": os.path.join(UI_ART, "shadow_king_portrait.png"), "hero": os.path.join(UI_ART, "hero_portrait.png")}

# the painter tore the paper's edge round these: cut to x, y, w, h (then made full size again)
CROP = {"lands": (98, 45, 1164, 665), "beacon_lantern": (24, 8, 1230, 703)}


def paint(names, seed=None):
    os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
    import pygame
    import gemini_next
    out_dir = os.path.join(HERE, "painted")
    os.makedirs(out_dir, exist_ok=True)
    for name in names or LAYERS:
        base_seed, refs, accent, words = LAYERS[name]
        images = []
        for r in refs:
            if r in REFS:                       # a small game portrait: make it big enough to paint from
                big = os.path.join(out_dir, "_ref_%s.png" % r)
                p = pygame.image.load(REFS[r])
                pygame.image.save(pygame.transform.scale(p, (p.get_width() * 4, p.get_height() * 4)), big)
                images.append(big)
            else:
                images.append(os.path.join(out_dir, r + ".png"))
        raw = os.path.join(out_dir, name + "_raw.png")
        if os.path.exists(raw):
            os.remove(raw)                      # mflux never writes over a file
        err = gemini_next.mflux(words + " " + STYLE % accent, SIZE[0], SIZE[1],
                                base_seed if seed is None else seed, raw, images=images or None)
        for i in images:
            if os.path.basename(i).startswith("_ref_"):
                os.remove(i)
        if err:
            print("%s: FAILED: %s" % (name, err), flush=True)
            continue
        if name in CROP:
            pic = pygame.image.load(raw).subsurface(CROP[name])
            pygame.image.save(pygame.transform.smoothscale(pic, SIZE), raw)
        os.replace(raw, os.path.join(out_dir, name + ".png"))
        print("%s: ok" % name, flush=True)


def placeholders():
    """Plain grey stand-ins: a dark ground, a paler sky, and a rough figure where the painting has one."""
    os.environ.setdefault("PYGAME_HIDE_SUPPORT_PROMPT", "1")
    import pygame
    w, h = SIZE

    def back(top, low):
        s = pygame.Surface(SIZE)
        for y in range(h):
            t = y / float(h)
            pygame.draw.line(s, [int(a + (b - a) * t) for a, b in zip(top, low)], (0, y), (w, y))
        return s

    def figure(s, x, y, tall, colour, kneel=False):
        tall = tall * (0.6 if kneel else 1.0)
        pygame.draw.ellipse(s, colour, (x - tall * 0.2, y - tall * 0.8, tall * 0.4, tall * 0.8))
        pygame.draw.circle(s, colour, (int(x), int(y - tall * 0.88)), int(tall * 0.11))

    pale, dark, iron = (200, 196, 186), (60, 56, 54), (34, 30, 38)
    pics = {}
    s = back((214, 204, 176), (120, 112, 100)); pygame.draw.circle(s, (240, 226, 170), (1125, 145), 90)
    figure(s, 380, 800, 640, pale); pics["prince_sun"] = s
    s = back((40, 38, 36), (20, 19, 18)); pygame.draw.rect(s, (226, 214, 170), (820, 120, 380, 560))
    for x in range(840, 1200, 60):
        figure(s, x, 680, 330, (12, 12, 12)); pygame.draw.line(s, (12, 12, 12), (x + 26, 680), (x + 26, 250), 5)
    figure(s, 330, 720, 300, pale); pics["cast_out"] = s
    s = pygame.Surface(SIZE); s.fill((0, 0, 0)); figure(s, 672, 600, 420, pale); pics["prince_fall"] = s
    for i, c in enumerate((pale, (110, 104, 104), iron)):
        s = back((30, 28, 30), (14, 13, 14)); figure(s, (660, 647, 681)[i], (620, 620, 720)[i], 670, c, kneel=i < 2)
        if i:
            pygame.draw.circle(s, (150, 80, 220), ((647, 354), (681, 267))[i - 1], 10)
        if i == 1:                              # an arm out of the dark, and the crown
            pygame.draw.line(s, (6, 6, 8), (w, 40), (920, 165), 44)
            pygame.draw.polygon(s, (6, 6, 8), [(830, 190), (820, 90), (850, 140), (880, 70), (905, 140), (940, 90), (930, 190)])
            pygame.draw.line(s, c, (720, 400), (850, 260), 34)
        pics["kneel_%d" % (i + 1)] = s
    s = back((70, 68, 70), (30, 29, 28))
    for i, x in enumerate(range(-100, w, 190)):
        pygame.draw.ellipse(s, (36, 35, 34), (x, 380 - 30 * (i % 3), 420, 320))
    pics["lands"] = s
    s = back((26, 26, 34), (12, 12, 14)); figure(s, 380, 800, 620, dark)
    pygame.draw.circle(s, (240, 190, 90), (567, 225), 22); pygame.draw.circle(s, (200, 140, 60), (1040, 600), 8)
    pics["hero_lantern"] = s
    pics["prince_reach"] = pics["prince_sun"].copy()
    pygame.draw.line(pics["prince_reach"], pale, (420, 400), (850, 340), 40)
    for name, pic in pics.items():
        pygame.image.save(pygame.transform.smoothscale(pic, (w // 2, h // 2)), os.path.join(HERE, name + ".png"))
        print(name)


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["placeholders"]:
        placeholders()
    elif args[:1] == ["paint"]:
        seed = int(args[args.index("--seed") + 1]) if "--seed" in args else None
        paint([a for a in args[1:] if a in LAYERS], seed)
    else:
        print(__doc__)
