"""Vargoth's parts (art/src/make_vargoth.py) cut out of the picture painted on this Mac. What it makes is never in git:
    python shadowfall/tools/vargoth_paint.py --whole PIC.png --open PIC.png --out DIR"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "art", "src"), HERE]
import make_vargoth as mv  # noqa: E402
import pygame  # noqa: E402
from foe_paint import key  # noqa: E402

LIGHT = 1.32                     # he stands in the dark: bone and stems a little paler than painted


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--whole", required=True)
    ap.add_argument("--open", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    pygame.init()
    pics = {None: pygame.image.load(a.whole), "open": pygame.image.load(a.open)}

    def cut(n, pts, src, shade, size):
        x0, y0 = min(p[0] for p in pts), min(p[1] for p in pts)
        w, h = round((size[0] - 2) * mv.UNIT / mv.FINE), round((size[1] - 2) * mv.UNIT / mv.FINE)
        s, mask = pygame.Surface((w, h), pygame.SRCALPHA), pygame.Surface((w, h), pygame.SRCALPHA)
        pygame.draw.polygon(mask, (255, 255, 255), [(x - x0, y - y0) for x, y in pts])
        for y in range(h):
            for x in range(w):
                c = key(pics[src].get_at((x + x0, y + y0))) if mask.get_at((x, y))[3] else None
                s.set_at((x, y), (*(min(255, int(v * LIGHT * shade + 3)) for v in c), 255) if c else (26, 20, 16, 0))
        out = pygame.Surface(size, pygame.SRCALPHA)
        out.blit(pygame.transform.smoothscale(s, (size[0] - 2, size[1] - 2)), (1, 1))
        return out
    mv.write(cut, os.path.expanduser(a.out), both=False)


if __name__ == "__main__":
    main()
