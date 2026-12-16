"""The Hayate's trail (scripts/slick_fx.gd): art/ink/slick.png, which repeats along its length.
Two strips: a slick tyre's mark (wide smooth rubber, worn darker at its edges, the red line of a soft tyre along its
outer side, at the bottom), in two halves: each has half of the patches, so that it wears off in bits."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

W, TALL, PAD = 1024, 56, 12
RUBBER, EDGE, RED, PALE = (np.array(c, float) for c in ((50, 48, 56), (24, 23, 31), (214, 38, 42), (132, 131, 142)))
rng = np.random.default_rng(21)


def noise(along, across):
    n = gaussian_filter(rng.normal(0, 1, (TALL, W)), (across, along), mode=("nearest", "wrap"))
    return (n - n.mean()) / n.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def over(col, a, c, k):
    out = a + k * (1 - a)
    mix = (k / np.maximum(out, 1e-6))[..., None]
    return col * (1 - mix) + c * mix, out


y = np.linspace(-1, 1, TALL)[:, None]
x = np.arange(W)[None, :] / W * 2 * np.pi
fine, mid, big, streak = noise(1.3, 1.3), noise(8, 5), noise(34, 14), noise(80, 1.1)
body = step(0, .1, .72 - np.abs(y) + .012 * mid)
chatter = .5 + .5 * np.sin(x * 30 + 1.3 * np.sin(x * 4))  # (the tyre hopping a little as it slides)
col, a = np.ones((TALL, W, 3)) * RUBBER, np.zeros((TALL, W))
col, a = over(col, a, RUBBER, body * np.clip(.8 + .1 * streak + .05 * big - .13 * chatter + .05 * fine, 0, 1))
col, a = over(col, a, EDGE, np.exp(-((np.abs(y) - .6) / .1) ** 2) * body * .75)
for at in (-.22, .26):
    line = step(.05, .0, np.abs(y - at - .03 * np.sin(x * 2 + at * 9)))
    col, a = over(col, a, PALE, line * step(-.2, .6, mid + big) * .6)
col, a = over(col, a, RED, step(.11, .05, np.abs(y - .87 - .012 * mid)) * step(-.75, -.35, big * .7 + mid * .5) * .95)
wear = mid * .6 + big * .6 + fine * .3
first = step(-.2, .2, wear)
rows = []
for share in (1 - first, first):
    rows += [np.dstack([col, 255 * a * share]), np.zeros((PAD, W, 4))]
out = np.concatenate(rows)
out[..., :3] = np.where(out[..., 3:] > 0, out[..., :3], RUBBER)
path = os.path.join(os.path.dirname(__file__), "..", "art", "ink", "slick.png")
Image.fromarray(np.clip(out, 0, 255).round().astype("uint8")).save(path)
print(out.shape)
