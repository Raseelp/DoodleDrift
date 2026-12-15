"""Seamless ground for the meet and the gymkhana (art/ink/tarmac.png, art/ink/grass.png), near white so that the game tints
it: asphalt's fine grain, pale stones and dark pits with only the softest mottling; grass as short brush flecks."""
import numpy as np
from PIL import Image, ImageDraw
N = 512
rng = np.random.default_rng(12)
fy, fx = np.fft.fftfreq(N)[:, None] * N, np.fft.fftfreq(N)[None] * N
F = np.hypot(fx, fy)
def band(lo, hi):  # tileable noise of one range of sizes, about -2..2
    f = np.fft.fft2(rng.normal(size=(N, N))) * np.exp(-(F / hi) ** 2) * (1 - np.exp(-(F / lo) ** 2))
    v = np.fft.ifft2(f).real
    return v / v.std()
def dots(n, r0, r1):  # soft round specks
    im = np.zeros((N, N))
    for _ in range(n):
        x, y, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(r0, r1)
        k = int(r + 2)
        for yy in range(int(y) - k, int(y) + k + 1):
            for xx in range(int(x) - k, int(x) + k + 1):
                im[yy % N, xx % N] = max(im[yy % N, xx % N], np.clip(r + 0.5 - np.hypot(xx - x, yy - y), 0, 1))
    return im
v = 0.93 + 0.022 * band(90, 170) + 0.012 * band(25, 60) + 0.007 * band(2, 6)
v += 0.05 * dots(2600, 0.5, 1.3) - 0.11 * dots(2200, 0.5, 1.2) - 0.07 * dots(260, 1.2, 2.2)
rgb = np.clip(np.dstack([v, v * 0.998, v * 0.99]), 0, 1)
Image.fromarray((rgb * 255).round().astype('uint8')).save('art/ink/tarmac.png', optimize=True)
S = 3
im = Image.new('L', (N * S, N * S), 128)
d = ImageDraw.Draw(im)
for _ in range(2600):
    x, y, l = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(4, 11)
    a = rng.normal(-1.45, 0.4)
    c = int(rng.choice([70, 95, 168, 188]))
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            if -12 < x + ox < N + 12 and -12 < y + oy < N + 12:
                d.line([((x + ox) * S, (y + oy) * S), ((x + ox + np.cos(a) * l) * S, (y + oy + np.sin(a) * l) * S)], fill=c, width=int(rng.integers(3, 6)))
t = (np.asarray(im.resize((N, N), Image.LANCZOS)) / 255.0 - 0.5) * 0.3 + 0.035 * band(3, 9)
rgb = np.clip(np.dstack([0.9 + t * 1.1, 0.95 + t * 0.7, 0.88 + t * 1.2]), 0, 1)
Image.fromarray((rgb * 255).round().astype('uint8')).save('art/ink/grass.png', optimize=True)
