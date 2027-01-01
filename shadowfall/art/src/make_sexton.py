"""foe_sexton: the burying beetle that flies (`f`, caves/v3_flyer.gd). One body, and legs and wings drawn on, so no
frame has a leg too many: three near, three far.
    python shadowfall/art/src/make_sexton.py                         the drawn one, in the game's palette (in git)
    python shadowfall/art/src/make_sexton.py --body PIC --out DIR    its body cut from a picture painted here (never in git)
Drawn at 8 times the size, then shrunk. The bands on the wing cases are its only colour."""
import argparse
import json
import math
import os

from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
S = 8                                              # work pixels in a game pixel
CELL, MID = (76, 72), (38, 38)
LONG = 38                                          # game pixels from tail to jaw
# shapes in the picture's own pixels (768 x 576, facing right)
CASES = [(58, 290), (82, 232), (152, 172), (245, 150), (414, 142), (461, 152), (478, 230), (484, 295), (455, 340), (400, 368), (306, 398), (230, 408), (138, 398), (84, 360)]
FRONT = [(461, 152), (530, 151), (591, 181), (630, 187), (668, 230), (676, 262), (640, 262), (604, 277), (545, 296), (520, 320), (494, 345), (450, 352), (480, 300), (478, 230)]
FUR = [(95, 372), (230, 395), (400, 355), (478, 290), (590, 276), (535, 315), (495, 350), (440, 345), (400, 372), (320, 404), (232, 428), (140, 412)]
HINGE = (455, 165)
BAND = [(372, 144), (420, 143), (414, 190), (430, 228), (412, 270), (424, 322), (404, 364), (366, 378), (380, 330), (362, 286), (384, 240), (366, 196)]
NOSE_UP = 20                                       # how it hangs in the air
LEGS = [(130, 42), (275, 4), (425, -38)]           # where they leave the body, and which way they hang (+ back)
# name: frames of (body angle, cases raised, legs trail, wing stroke -1..1, drop)
LOOKS = {
    "move": [(NOSE_UP + 1.5 * math.sin(i * math.pi / 2), 24, 4 * math.sin(i * math.pi / 2), [1, 0.1, -0.7, 0.3][i], 0) for i in range(4)],
    "tell": [(NOSE_UP + 8, 58, -16, 0.9, 0), (NOSE_UP + 10, 64, -20, -0.5, 0)],
    "dart": [(4, 15, 46, 0.5, 0), (3, 17, 50, -0.3, 0)],
    "daze": [(-12, 9, -2, 0.0, 1), (-16, 6, 5, -0.9, 2)],
    "hurt": [(40, 40, -30, 0.2, 0)],
    "poof": [(60, 46, -24, 0.0, 0), (115, 30, -30, None, 2), (165, 12, -34, None, 6), (180, 4, -40, None, 9)],
}
FPS = {"move": 24, "tell": 18, "dart": 24, "daze": 9, "hurt": 10, "poof": 7}
INK, LEG, LEG_FAR, BACK, WING = (10, 8, 9), (66, 56, 54), (40, 34, 34), (54, 40, 32), (150, 122, 92)


def drawn_body():
    """Without a picture: flat shapes, a light along the back."""
    im = Image.new("RGB", (768, 576), (200, 200, 200))
    d = ImageDraw.Draw(im)
    d.polygon(FUR, fill=(183, 154, 108))
    d.polygon(CASES, fill=(26, 20, 24))
    d.polygon(FRONT, fill=(26, 20, 24))
    d.polygon([(200, 158), (262, 150), (250, 230), (268, 300), (240, 400), (170, 400), (196, 320), (172, 250)], fill=(112, 60, 34))
    d.line([(120, 215), (200, 172), (330, 158), (440, 158)], fill=(74, 70, 80), width=14)
    d.line([(500, 172), (560, 182)], fill=(74, 70, 80), width=14)
    return im


def cut(im, shape):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).polygon(shape, fill=255)
    out = im.convert("RGBA")
    out.putalpha(mask)
    return out


def matt(im):
    """No shine, and bands no brighter than the rock it hangs before (the user's eye, 2027-01-01): grey-black shell, dull orange."""
    out = []
    for r, g, b in im.getdata():
        v = (r * 3 + g * 5 + b * 2) / 10
        warm = min(1.0, max(0.0, (r - b - 24) / 50))
        dark = v * 0.45 if v < 70 else 31 + (v - 70) * 0.16
        band = 0.30 + min(r, 220) / 220 * 0.70
        out.append(tuple(int(dark * k * (1 - warm) + c * band * warm) for k, c in ((1.02, 112), (0.97, 60), (0.98, 34))))
    im = im.copy()
    im.putdata(out)
    return im


def parts(path):
    im = Image.open(path).convert("RGB") if path else drawn_body()
    warm = ImageChops.multiply(im.point(lambda v: min(255, int(v * 1.1 + 105))), Image.new("RGB", im.size, (196, 92, 40)))     # the second band keeps the shell's shading
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).polygon(BAND, fill=235)
    banded = Image.composite(warm, im, mask)
    im, banded = (matt(im), matt(banded)) if path else (im, banded)
    k = LONG * S / 618.0
    size = (int(768 * k), int(576 * k))
    return k, [cut(p, s).resize(size, Image.LANCZOS) for p, s in ((banded, CASES), (im, FRONT), (im, FUR))]


def frame(k, kit, look):
    """The body lies level while it is put together, then the whole turns nose up."""
    angle, raised, trail, beat, drop = look
    cases, front, fur = kit
    big = Image.new("RGBA", (CELL[0] * S * 2, CELL[1] * S * 2), (0, 0, 0, 0))
    o = (big.width / 2 - 360 * k, big.height / 2 - 270 * k)
    at = lambda p: (o[0] + p[0] * k, o[1] + p[1] * k)
    hang = math.radians(-angle)                     # legs hang down whichever way the body points

    def legs(far):
        d = ImageDraw.Draw(big)
        for i, (x, lean) in enumerate(LEGS):
            x0, y0 = at((x + (66 if far else 0), 335 if x > 300 else 385))
            a = math.radians(lean * 0.8 + trail - (18 if far else 0)) - hang * 0.7
            points = [(x0, y0)]
            for part, turn in ((5.0, 0.3), (5.4, -0.25), (2.0, -0.9)):
                b = a + turn * (1 if i < 2 else -1)
                points.append((points[-1][0] - math.sin(b) * part * S, points[-1][1] + math.cos(b) * part * S))
            col = LEG_FAR if far else LEG
            for j, w in enumerate((1.5, 1.15, 1.0)):
                d.line(points[j:j + 2], fill=col + (255,), width=int(w * S))
                d.ellipse([points[j + 1][0] - w * S / 2, points[j + 1][1] - w * S / 2, points[j + 1][0] + w * S / 2, points[j + 1][1] + w * S / 2], fill=col + (255,))

    def wing(far):
        if beat is None:
            return
        hx, hy = at(HINGE)
        up = math.radians(62 + 34 * beat - (14 if far else 0))
        layer = Image.new("RGBA", big.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for smear, alpha in ((0.34, 60), (0.17, 85), (0.0, 120)):       # only a blur
            a = up - smear
            tip = (hx - math.cos(a) * 25 * S, hy - math.sin(a) * 25 * S)
            n = (math.sin(a) * 4.4 * S, -math.cos(a) * 4.4 * S)
            m = (hx + (tip[0] - hx) * 0.62, hy + (tip[1] - hy) * 0.62)
            d.polygon([(hx, hy), (m[0] + n[0], m[1] + n[1]), tip, (m[0] - n[0], m[1] - n[1])], fill=WING + (alpha,))
        big.alpha_composite(layer)

    def case(turn, dark):
        layer = Image.new("RGBA", big.size, (0, 0, 0, 0))
        layer.paste(cases, (int(o[0]), int(o[1])))
        if dark:
            layer = Image.merge("RGBA", [c.point(lambda v: int(v * 0.55)) for c in layer.split()[:3]] + [layer.getchannel("A")])
        big.alpha_composite(layer.rotate(-turn, Image.BICUBIC, center=at(HINGE)))

    legs(True)
    case(raised * 1.25, True)
    wing(True)
    d = ImageDraw.Draw(big)
    x0, y0 = at((90, 215))
    x1, y1 = at((480, 400))
    d.ellipse([x0, y0, x1, y1], fill=BACK + (255,))      # the soft back under the cases
    for i in range(1, 5):
        x = x0 + (x1 - x0) * i / 5
        d.line([(x, y0 + S), (x - S, y1 - S)], fill=(34, 25, 21, 255), width=S // 2)
    for p in (fur, front):
        big.alpha_composite(p, (int(o[0]), int(o[1])))
    jaw = at((655, 205))
    d.line([jaw, (jaw[0] + 2.5 * S, jaw[1] - 3 * S), (jaw[0] + 5 * S, jaw[1] - 3.5 * S)], fill=LEG + (255,), width=int(0.9 * S))
    d.ellipse([jaw[0] + 4.2 * S, jaw[1] - 4.6 * S, jaw[0] + 6.4 * S, jaw[1] - 2.6 * S], fill=(112, 60, 34, 255))
    legs(False)
    wing(False)
    case(raised, False)
    big = big.rotate(angle, Image.BICUBIC)
    w, h = CELL[0] * S, CELL[1] * S
    left, top = (big.width - w) // 2 + (CELL[0] // 2 - MID[0]) * S, (big.height - h) // 2 + (CELL[1] // 2 - MID[1] - drop) * S
    return big.crop((left, top, left + w, top + h)).resize(CELL, Image.BOX)


def finish(im, palette):
    """A dark line round it. The drawn one: hard edges and the palette's colours."""
    a = im.getchannel("A")
    body = a.point(lambda v: 255 if v > 125 else 0)
    if palette:
        out = Image.new("RGBA", im.size, (0, 0, 0, 0))
        for y in range(im.height):
            for x in range(im.width):
                p = im.getpixel((x, y))
                if p[3] > 125:
                    out.putpixel((x, y), min(palette, key=lambda c: sum((c[i] - p[i]) ** 2 for i in range(3))) + (255,))
        return out
    edge = Image.new("L", im.size, 0)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge = ImageChops.lighter(edge, ImageChops.offset(body, dx, dy))
    out = Image.new("RGBA", im.size, INK + (0,))
    out.putalpha(edge.point(lambda v: 150 if v else 0))
    out.alpha_composite(im)
    return out


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--body")
    a.add_argument("--out", default=os.path.join(HERE, "..", "sheets"))
    a = a.parse_args()
    palette = None
    if not a.body:
        names = ["ink0", "ink1", "ink2", "ink3", "earth0", "earth1", "earth2", "earth3", "ink5"]
        found = json.load(open(os.path.join(HERE, "..", "palette.json")))
        palette = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for n, h in zip(found["names"], found["hex"]) if n in names]
    k, kit = parts(a.body)
    wide = max(len(f) for f in LOOKS.values())
    sheet = Image.new("RGBA", (CELL[0] * wide, CELL[1] * len(LOOKS)), (0, 0, 0, 0))
    meta = {"image": "foe_sexton.png", "kind": "sprite", "cell": list(CELL), "origin": list(MID), "anims": {}}
    for row, (name, looks) in enumerate(LOOKS.items()):
        for i, look in enumerate(looks):
            sheet.paste(finish(frame(k, kit, look), palette), (i * CELL[0], row * CELL[1]))
        meta["anims"][name] = {"row": row, "col": 0, "frames": len(looks), "fps": FPS[name], "loop": name not in ("hurt", "poof")}
    sheet.save(os.path.join(a.out, "foe_sexton.png"))
    with open(os.path.join(a.out, "foe_sexton.json"), "w") as f:
        f.write(json.dumps(meta, indent=1) + "\n")


if __name__ == "__main__":
    main()
