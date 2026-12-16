"""Draws art/ink/leaves.png: four maple leaves in a row, each in a 128 px cell, in white with their pen line and
veins (the game colours them: scripts/leaf_fx.gd). Run from the project's folder: python tools/leaf_texture.py"""
import numpy as np
from PIL import Image, ImageDraw

CELL, BIG = 128, 8  # the cell, and how much larger it's drawn before it's shrunk
INK = (38, 38, 48, 255)
out = Image.new('RGBA', (CELL * 4, CELL), (255, 255, 255, 0))
for k in range(4):
    rng = np.random.default_rng(40 + k)
    im = Image.new('RGBA', (CELL * BIG, CELL * BIG), (255, 255, 255, 0))
    d = ImageDraw.Draw(im)
    s, c = 47.0 * BIG, np.array([64.0, 68.0]) * BIG
    pt = lambda r, a: tuple(c + np.array([np.sin(a), -np.cos(a)]) * r * s)
    lobes = [(a + rng.uniform(-.09, .09), l * rng.uniform(.9, 1.08)) for a, l in ((-2.1, .6), (-1.2, .95), (0, 1.15), (1.2, .95), (2.1, .6))]
    edge = []
    for i, (a, l) in enumerate(lobes):  # each lobe: broad in the middle, a small tooth on each side, a long tip
        edge += [pt(l * .5, a - .44), pt(l * .72, a - .32), pt(l * .74, a - .18), pt(l, a), pt(l * .74, a + .18), pt(l * .72, a + .32), pt(l * .5, a + .44)]
        if i < 4:
            edge.append(pt(.36, (a + lobes[i + 1][0]) / 2))
    edge += [pt(.2, np.pi - .25), pt(.2, np.pi + .25)]
    stem = [pt(.1, np.pi), pt(.55, np.pi - .1 * (k - 1.5)), pt(.98, np.pi - .2 * (k - 1.5))]
    d.line(stem, fill=INK, width=int(6.5 * BIG), joint='curve')
    d.polygon(edge, fill=(255, 255, 255, 255))
    d.polygon([edge[j] for j in range(len(edge) // 2, len(edge))] + [pt(1.0 * lobes[2][1], lobes[2][0])], fill=(226, 222, 224, 255))  # (one half in shade)
    d.line(edge + edge[:2], fill=INK, width=int(4.6 * BIG), joint='curve')
    for a, l in lobes:
        d.line([pt(0, 0), pt(l * .72, a)], fill=(120, 112, 120, 255), width=int(2.6 * BIG))
    out.paste(im.resize((CELL, CELL), Image.LANCZOS), (k * CELL, 0))
a = np.array(out)
a[a[..., 3] == 0, :3] = (38, 38, 48)  # (no pale rim when it's drawn small)
Image.fromarray(a).save('art/ink/leaves.png')
