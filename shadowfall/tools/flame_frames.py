"""The town fire burns: PROP.png -> PROP_burn.png, FRAMES pictures side by side in which only the flame moves.

    python shadowfall/tools/flame_frames.py shadowfall/realm/props/hearth_fire.png      (needs pygame)

The flame (warm bright pixels above the logs) is lifted off, what it hid is filled from the stones beside it, and it is put
back bent: still at the logs, swaying and stretching more the higher it is, with a few sparks. The frames loop."""
import math
import os
import sys

os.environ["SDL_VIDEODRIVER"] = "dummy"
import pygame

FRAMES = 12
LOGS = 54               # the flame's foot (px from the top)
SWAY = 3.2              # px at the tip
STRETCH = 0.1           # of its height, each way (never taller than it was painted: it would leave the picture)
SPARKS = ((40, 0.00, 1), (50, 0.35, -1), (34, 0.60, 1), (56, 0.80, -1))      # x, when in the loop, which way it drifts


def warm(c):
    return c[3] > 0 and c[0] > 105 and c[0] - c[2] > 62 and c[0] - c[1] > 12


def burn(src):
    w, h = src.get_size()
    px = {(x, y): tuple(src.get_at((x, y))) for x in range(w) for y in range(h)}
    # the flame: what hangs together from its heart, above the logs
    heart = [(x, y) for x in range(w // 2 - 6, w // 2 + 7) for y in range(LOGS - 20, LOGS - 4) if warm(px[x, y])]
    flame, todo = set(heart), list(heart)
    while todo:
        x, y = todo.pop()
        for q in ((x + a, y + b) for a in (-1, 0, 1) for b in (-1, 0, 1)):
            if q in px and q not in flame and q[1] < LOGS and warm(px[q]) and abs(q[0] - w / 2) < 20:
                flame.add(q)
                todo.append(q)
    # its dark outline goes with it where it stands free over the stones
    edge = {q for q in px if q not in flame and px[q][3] and q[1] < LOGS - 30
            and any((q[0] + a, q[1] + b) in flame for a in (-1, 0, 1) for b in (-1, 0, 1)) and sum(px[q][:3]) < 200 and px[q][0] > px[q][2]}
    flame |= edge
    base = src.copy()
    for x, y in flame:
        near = [q for d in range(1, 30) for q in ((x - d, y), (x + d, y)) if q in px and q not in flame][:1]
        c = px[near[0]] if near else (0, 0, 0, 0)
        base.set_at((x, y), tuple(int(v * 0.8) for v in c[:3]) + (c[3],))
    top = min(y for _, y in flame)
    out = pygame.Surface((w * FRAMES, h), pygame.SRCALPHA)
    for f in range(FRAMES):
        t = 2 * math.pi * f / FRAMES
        out.blit(base, (f * w, 0))
        for y in range(max(0, top - 6), LOGS):
            for x in range(w):
                up = max(0.0, (LOGS - y) / (LOGS - top))
                bend = SWAY * up ** 1.3 * (0.65 * math.sin(t - up * 5.0) + 0.35 * math.sin(2 * t - up * 9.0 + 1.0))
                tall = 1.0 - STRETCH * up * (1.0 + 0.6 * math.sin(t + x * 0.35) + 0.4 * math.sin(2 * t - x * 0.6))
                q = (int(round(x - bend)), int(round(LOGS - (LOGS - y) / tall)))
                if q in flame:
                    c = px[q]
                    k = 1.0 + 0.07 * math.sin(2 * t + q[0] * 0.9 + q[1] * 0.5)
                    out.set_at((f * w + x, y), tuple(min(255, int(v * k)) for v in c[:3]) + (c[3],))
        for x, at, way in SPARKS:
            s = (f / FRAMES - at) % 1.0
            if s < 0.6:
                p = (int(x + way * (2 + 7 * s) + math.sin(s * 9) * 1.5), int(LOGS - 16 - s * 60))
                if 0 <= p[0] < w and 0 <= p[1] < h:
                    out.set_at((f * w + p[0], p[1]), (255, 196, 92, 255) if s < 0.3 else (206, 92, 38, 255))
    return out


if __name__ == "__main__":
    for path in sys.argv[1:]:
        pygame.image.save(burn(pygame.image.load(path)), path[:-4] + "_burn.png")
        print(path[:-4] + "_burn.png")
