"""One headlamp's light on the ground (art/ink/beam.png): 11 m ahead (left to right) by 8 m across, the lamp at the middle
of the left edge. A bright low beam, a wide weak spill beside it, both thinning out with distance."""
import numpy as np
from PIL import Image
W, H = 352, 256
x = (np.arange(W) + 0.5) / W * 11.0
y = ((np.arange(H) + 0.5) / H - 0.5) * 8.0
X, Y = np.meshgrid(x, y)
a = np.arctan2(Y, X + 0.35)  # (a lamp has some width: the light doesn't start from a point)
d = np.hypot(X + 0.35, Y)
step = lambda lo, hi, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - lo) / (hi - lo), 0, 1))
start = step(0.15, 1.9, d)  # it meets the ground a little way ahead of the bumper
beam = np.exp(-np.abs(a / 0.25) ** 2.4) * start / (1 + (d / 4.2) ** 2.2) * (1 - step(6.0, 10.6, d))
spill = np.exp(-(a / 0.6) ** 2) * step(0.1, 1.2, d) / (1 + (d / 1.8) ** 2.5) * (1 - step(3.0, 5.5, d))
v = np.clip(beam * 0.95 + spill * 0.3, 0, 1) * (1 - step(3.0, 3.95, np.abs(Y)))
hot = np.clip(v * 1.25, 0, 1)[..., None]
rgb = np.array([255, 214, 120]) * (1 - hot) + np.array([255, 250, 222]) * hot
out = np.dstack([rgb, v * 255]) + np.random.default_rng(3).uniform(-0.5, 0.5, (H, W, 4))  # (no bands)
Image.fromarray(np.clip(out.round(), 0, 255).astype('uint8'), 'RGBA').save('art/ink/beam.png', optimize=True)
