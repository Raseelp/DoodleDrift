"""The map pictures of the home menu (art/menu): pictures of the real maps taken in the game, cut out with a loose
watercolour edge. Usage: menu_maps.py <car park picture> <open road picture>"""
import sys
import numpy as np
from PIL import Image, ImageEnhance
N = 900
PAPER = np.array([0.978, 0.973, 0.957])
def cut(src, box, out, seed):
    im = ImageEnhance.Color(ImageEnhance.Contrast(Image.open(src).convert('RGB')).enhance(1.12)).enhance(1.25)
    a = np.asarray(im.crop(box).resize((N, N), Image.LANCZOS)).astype(float) / 255
    rng = np.random.default_rng(seed)
    n = np.zeros((N, N))
    for c, w in ((6, 1.0), (14, 0.5), (40, 0.25), (110, 0.12)):  # the ragged way a wash dries
        n += w * np.asarray(Image.fromarray(rng.normal(size=(c, c)).astype('float32')).resize((N, N), Image.BICUBIC))
    y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1
    r = (np.abs(x) ** 3.2 + np.abs(y) ** 3.2) ** (1 / 3.2)
    m = np.clip((0.9 + n * 0.035 - r) / 0.1, 0, 1)
    m = m * m * (3 - 2 * m)
    Image.fromarray((np.dstack([a, m]) * 255).round().astype('uint8'), 'RGBA').save(out, optimize=True)
cut(sys.argv[1], (20, 80, 980, 1000), 'art/menu/car_park.png', 3)
cut(sys.argv[2], (0, 20, 1000, 1020), 'art/menu/open_road.png', 8)
