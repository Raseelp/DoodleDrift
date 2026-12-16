"""The Doro's trail (scripts/mud_fx.gd): art/ink/mud.png, which repeats along its length.
Six strips, top to bottom: the smear wiped over the road, in three parts, then the tyres' tread print, in three parts.
Each part is a third of the patches, so letting the parts go one after another wears the mud off in bits."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

W, SMEAR, TREAD, PAD = 1024, 152, 44, 8
DRY, WET, DEEP = (np.array(c, float) for c in ((150, 120, 88), (98, 71, 47), (62, 45, 31)))
rng = np.random.default_rng(12)


def noise(h, along, across):
    n = gaussian_filter(rng.normal(0, 1, (h, W)), (across, along), mode=("nearest", "wrap"))
    return (n - n.mean()) / n.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def over(col, a, c, k):  # colour c laid over at strength k
    out = a + k * (1 - a)
    mix = (k / np.maximum(out, 1e-6))[..., None]
    return col * (1 - mix) + c * mix, out


def parts(col, a, wear):  # split into three by which patches wear off first
    lo, hi = np.quantile(wear, [1 / 3, 2 / 3])
    first, last = 1 - step(lo - .15, lo + .15, wear), step(hi - .15, hi + .15, wear)
    for share in (first, np.clip(1 - first - last, 0, 1), last):
        yield np.dstack([col, 255 * a * share])


def smear():
    h = SMEAR
    v = np.abs(np.linspace(-1, 1, h))[:, None]
    fine, mid, big = noise(h, 2, 2), noise(h, 9, 7), noise(h, 34, 20)
    streak = noise(h, 70, 1.5) + .7 * noise(h, 34, 3.2)
    edge = step(0, .16, .9 - v + .07 * noise(h, 16, 9) + .03 * mid)
    col, a = np.ones((h, W, 3)) * DRY, np.zeros((h, W))
    col, a = over(col, a, DRY, edge * np.clip(.34 + .13 * big + .04 * fine, 0, 1))
    col, a = over(col, a, WET, edge * step(-.1, .75, streak) * step(-.75, .25, mid * .5 + fine * .35 + big * .5 + .3) * .78)
    lane = np.exp(-((v - .52) / .17) ** 2)
    col, a = over(col, a, DEEP, edge * lane * step(.1, .9, streak) * step(-.3, .5, mid * .6 + fine * .4) * .62)
    return parts(col, a, mid * .7 + big * .5 + fine * .3)


def tread():
    h = TREAD
    y = np.linspace(-1, 1, h)[:, None]
    x = np.arange(W)[None, :]
    fine, mid, big = noise(h, 1.3, 1.3), noise(h, 5, 5), noise(h, 22, 16)
    v = (x + np.abs(y) * 19) * 24 / W * 2 * np.pi  # (24 blocks: they meet where it repeats)
    block = step(-.1, .2, np.sin(v)) * step(.1, .17, np.abs(y)) * step(0, .14, .95 - np.abs(y) + .05 * mid)
    print_ = block * step(-1.1, -.35, mid * .6 + fine * .45 + big * .35 + .35)
    col, a = np.ones((h, W, 3)) * WET, np.zeros((h, W))
    col, a = over(col, a, DRY, step(0, .3, .92 - np.abs(y) + .1 * mid) * np.clip(.3 + .1 * big, 0, 1))
    col, a = over(col, a, DEEP, print_ * .9)
    return parts(col, a, mid * .6 + big * .5 + fine * .35)


rows = []
for strip in list(smear()) + list(tread()):
    rows += [strip, np.zeros((PAD, W, 4))]
out = np.concatenate(rows)
seen = out[..., 3:] > 0
out[..., :3] = np.where(seen, out[..., :3], WET)
out = np.concatenate([out, np.dstack([np.ones((640 - len(out), W, 3)) * WET, np.zeros((640 - len(out), W))])])
path = os.path.join(os.path.dirname(__file__), "..", "art", "ink", "mud.png")
Image.fromarray(np.clip(out, 0, 255).round().astype("uint8")).save(path)
print(out.shape)
