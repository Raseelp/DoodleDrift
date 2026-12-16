"""Draws art/ink/dust.png: four 64 px cells in a row, for the game to colour (scripts/dust_fx.gd): two grains of
dust, and two four-pointed stars with their pen line. Run from the project's folder: python tools/dust_texture.py"""
import numpy as np
from PIL import Image, ImageDraw

CELL, BIG = 64, 8
INK = (38, 38, 48, 255)
out = Image.new('RGBA', (CELL * 4, CELL), (255, 255, 255, 0))
for k in range(4):
    rng = np.random.default_rng(5 + k)
    im = Image.new('RGBA', (CELL * BIG, CELL * BIG), (255, 255, 255, 0))
    d = ImageDraw.Draw(im)
    c = CELL * BIG / 2
    if k < 2:
        n = 22 if k == 0 else 8  # a round grain and a chipped one
        q = np.linspace(0, 2 * np.pi, n, endpoint=False)
        rad = 26 * BIG * (1 - (0 if k == 0 else 0.28) * rng.random(n))
        d.polygon([(c + np.cos(a) * s, c + np.sin(a) * s) for a, s in zip(q, rad)], fill=(255, 255, 255, 255))
    else:
        pts = []
        for j in range(8):
            a = j * np.pi / 4 + (0 if k == 2 else 0.12)
            s = (29 if j % 4 == 2 else 24) * BIG if j % 2 == 0 else (9.5 if k == 2 else 11.5) * BIG
            pts.append((c + np.cos(a) * s, c + np.sin(a) * s))
        d.polygon(pts, fill=(255, 255, 255, 255))
        d.line(pts + pts[:2], fill=INK, width=int(2.6 * BIG), joint='curve')
    out.paste(im.resize((CELL, CELL), Image.LANCZOS), (k * CELL, 0))
a = np.array(out)
a[a[..., 3] == 0, :3] = 255
a[:, CELL * 2:][a[:, CELL * 2:, 3] == 0, :3] = (38, 38, 48)
Image.fromarray(a).save('art/ink/dust.png')
