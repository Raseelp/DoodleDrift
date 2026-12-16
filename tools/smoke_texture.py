"""The pieces of the Kumo's smoke (art/ink/smoke.png), white, coloured where they are drawn: four rough round blobs
along the top, four short pen arcs below. scripts/smoke_fx.gd lays them over each other into one bank of smoke."""
import numpy as np
from PIL import Image
C, S = 128, 4
rng = np.random.default_rng(12)
Y, X = (np.mgrid[0:C * S, 0:C * S] + 0.5) / S - C / 2
r, a = np.hypot(X, Y), np.arctan2(Y, X)
out = np.zeros((C * 2, C * 4))
for c in range(4):
    edge = 55 + sum(rng.uniform(0.6, 2.0) / (k ** 0.4) * np.sin(k * a + rng.uniform(0, 6.3)) for k in (2, 3, 5, 7))
    out[:C, c * C:(c + 1) * C] = np.clip((edge - r) + 0.5, 0, 1).reshape(C, S, C, S).mean((1, 3))
    mid, half = rng.uniform(-2.3, -1.6), rng.uniform(0.5, 0.8)
    t = np.clip(1 - np.abs((a - mid) / half), 0, 1)  # the pen pressed in the middle of the stroke, lifted at its ends
    out[C:, c * C:(c + 1) * C] = np.clip(4.2 * t ** 0.6 - np.abs(r - 40 - 3 * np.sin(a * 3 + c)), 0, 1).reshape(C, S, C, S).mean((1, 3))
im = np.full((C * 2, C * 4, 4), 255, 'uint8')
im[..., 3] = (out * 255).round()
Image.fromarray(im, 'RGBA').save('art/ink/smoke.png', optimize=True)
