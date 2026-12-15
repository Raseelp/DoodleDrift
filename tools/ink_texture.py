"""Paints the ink and brush marks the standing buildings are drawn with (scripts/ink.gd): art/ink/ink.png, a sheet of
4 x 3 pictures, 512 px each, every one of them repeating without a seam. Red is ink, green is a watercolour wash.
Run from the project's folder: python tools/ink_texture.py"""
import numpy as np, random
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom
N, S = 512, 3
B = N * S
rnd, rng = random.Random(7), np.random.default_rng(7)

def noise(sx, sy=None, n=N):  # repeating noise, 0..1, blurred sx across and sy down
    a = gaussian_filter(rng.standard_normal((n, n)), (sy or sx, sx), mode='wrap')
    a = (a - a.mean()) / a.std()
    return np.clip(a * 0.22 + 0.5, 0, 1)

class Pic:
    def __init__(s):
        s.im = Image.new('L', (B, B), 0); s.d = ImageDraw.Draw(s.im)
    def poly(s, pts, v=255):
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if max(xs) + ox > 0 and min(xs) + ox < N and max(ys) + oy > 0 and min(ys) + oy < N:
                    s.d.polygon([((x + ox) * S, (y + oy) * S) for x, y in pts], fill=v)
    def brush(s, a, b, w, v=255, bow=0.02, taper=0.35, wob=0.5):
        """One stroke: pressed in the middle, lifting at the ends, its edges never quite straight."""
        a, b = np.array(a, float), np.array(b, float)
        l = np.hypot(*(b - a)); n = max(4, int(l / 9)); u = (b - a) / max(l, 1e-6); o = np.array([-u[1], u[0]])
        c = rnd.uniform(-bow, bow) * l; left, right = [], []
        j = 0.0
        for k in range(n + 1):
            t = k / n; p = a + (b - a) * t + o * (c * 4 * t * (1 - t)); j = j * .7 + rnd.uniform(-wob, wob) * .5
            e = min(1, t / taper if taper else 1, (1 - t) / taper * 1.3 if taper else 1)
            h = w * .5 * (0.3 + 0.7 * max(0, e) ** .6) * rnd.uniform(.82, 1.12)
            left.append(tuple(p + o * (h + j))); right.append(tuple(p - o * (h - j)))
        s.poly(left + right[::-1], v)
    def out(s, dry=0.35, along=(14, 1.1)):
        a = np.asarray(s.im.resize((N, N), Image.LANCZOS), float) / 255
        grain = noise(*along)  # bristles: streaks where the paper shows through
        return np.clip(a * (1 - dry * np.clip((grain - .52) * 5, 0, 1)), 0, 1)

def blobs(cut, sx=34, soft=.05):  # watercolour: patches with a hard, darker edge
    n = noise(sx) * .8 + noise(6) * .2
    m = np.clip((n - cut) / soft, 0, 1)
    edge = np.exp(-((n - cut - .02) / .022) ** 2)
    return np.clip(m * (.55 + .25 * noise(20)) + edge * .35, 0, 1)

def windows(cols, rows, fw, fh, gone):
    p = Pic(); cw, ch = N / cols, N / rows; bare = noise(52)
    for r in range(rows):
        for c in range(cols):
            x, y = (c + (1 - fw) / 2) * cw, (r + (1 - fh) / 2) * ch; w, h = cw * fw, ch * fh
            if bare[int(y) % N, int(x) % N] < gone and rnd.random() < .85: 
                if rnd.random() < .25: p.brush((x, y + h), (x + w, y + h), 2.2)
                continue
            j = lambda: rnd.uniform(-1.9, 1.9)
            q = [(x + j(), y + j()), (x + w + j(), y + j()), (x + w + j(), y + h + j()), (x + j(), y + h + j())]
            k = rnd.random()
            if k < .5:  # a dab of ink
                p.poly(q, rnd.choice([255, 235, 205]))
            elif k < .78:  # its top and one side, shaded
                p.poly([q[0], q[1], ((q[1][0] + q[2][0]) / 2, (q[1][1] * .5 + q[2][1] * .5)), (q[0][0], q[0][1] * .35 + q[3][1] * .65)], 225)
                p.brush(q[3], q[2], 1.8); p.brush(q[1], q[2], 1.8)
            else:  # just its outline and a slash
                for a, b in zip(q, q[1:] + q[:1]): p.brush(a, b, 2.0)
                p.brush(q[3], q[1], 2.0)
    return p.out(.3)

L = []
def add(ink, wash): L.append((np.clip(ink, 0, 1), np.clip(wash, 0, 1)))

add(windows(14, 12, .56, .6, .42), blobs(.5))  # 0 windows
# 1 a glass front: broken floor lines, long slashes of reflection
p = Pic()
for r in range(12):
    y = (r + .5) * N / 12; x = rnd.uniform(0, 80)
    e = x + N
    while x < e:
        l = rnd.uniform(50, 210); p.brush((x, y + rnd.uniform(-2, 2)), (x + l, y + rnd.uniform(-2, 2)), rnd.choice([2.5, 3.5, 12, 15]), taper=.15); x += l + rnd.uniform(6, 50)
for k in range(9):
    x, y = rnd.uniform(0, N), rnd.uniform(0, N); l = rnd.uniform(60, 170)
    for q in range(rnd.randint(2, 4)): p.brush((x + q * 9, y), (x + q * 9 + l * .55, y - l), 3)
add(p.out(.5), blobs(.42))
# 2 fins: long uprights, some thick, some only begun
p = Pic()
for c in range(14):
    x = (c + .5) * N / 14; y = rnd.uniform(0, 200); e = y + N
    while y < e:
        l = min(e - y, rnd.uniform(140, 420)); p.brush((x + rnd.uniform(-2, 2), y), (x + rnd.uniform(-2, 2), y + l), rnd.choice([4, 8, 13, 15]), bow=.006, taper=.12); y += l + rnd.uniform(5, 26)
add(p.out(.5, (1.1, 14)), blobs(.48))
# 3 hatching, kept as "how near the middle of a line": the shader makes the lines thicker as it gets darker
yy, xx = np.mgrid[0:N, 0:N] / N
def lines(kx, ky, wob, brk):
    ph = kx * xx + ky * yy + (noise(40) - .5) * wob + (noise(9) - .5) * .25
    pr = 1 - np.abs(2 * (ph % 1) - 1)
    return np.clip(pr - np.clip(.5 - noise(26), 0, 1) * brk, 0, 1)
add(lines(21, 13, .8, .9), lines(-12, 23, .8, 1.1))
# 4 four long brush strokes, one over the other, left to right
p = Pic()
for k in range(4):
    y = (k + .5) * 128; 
    top, bot = [], []; j1 = j2 = 0
    for i in range(0, 129):
        t = i / 128; e = min(1, t / .04, (1 - t) / [.1, .3, .07, .2][k]); e = max(0, e) ** .6
        j1 = j1 * .85 + rnd.uniform(-5, 5); j2 = j2 * .85 + rnd.uniform(-5, 5)
        c = y + 7 * np.sin(t * [5, 8, 4, 10][k] + k); h = 33 * (.72 + .28 * np.sin(t * 3.1 + k)) * e
        top.append((4 + t * 504, c - h - j1 * e)); bot.append((4 + t * 504, c + h + j2 * e))
    p.d.polygon([(a * S, b * S) for a, b in top + bot[::-1]], fill=255)
a = np.asarray(p.im.resize((N, N), Image.LANCZOS), float) / 255
br = gaussian_filter(rng.standard_normal((N, N)), (1.6, 60)); br /= br.std()
a *= 1 - np.clip((br + (xx - .62) * 2.2) * 1.6, 0, 1) * .85
add(a, a * 0)
# 5 shop fronts, six rows
p = Pic()
for r in range(6):
    y0, y1 = r * N / 6, (r + 1) * N / 6
    p.brush((-8, y0 + 12), (N + 8, y0 + 12), 4, bow=.004, taper=.02)
    for c in range(8):
        x = c * 64 + 9; w = 46
        if rnd.random() < .75: p.poly([(x + rnd.uniform(-2, 2), y0 + 24), (x + w, y0 + 23 + rnd.uniform(-2, 2)), (x + w * rnd.uniform(.35, 1), y1 - 12), (x, y1 - 12)], 235)
        p.brush((x, y0 + 22), (x, y1 - 7), 3); p.brush((x + w, y0 + 22), (x + w, y1 - 7), 3); p.brush((x, y1 - 8), (x + w, y1 - 8), 3)
add(p.out(.45), blobs(.45))
# 6 stands: rows of seats with a scribbled crowd
p = Pic()
for r in range(16):
    y = (r + .9) * 32; x = rnd.uniform(0, 60); e = x + N
    while x < e:
        l = rnd.uniform(70, 260); p.brush((x, y), (x + l, y + rnd.uniform(-1.5, 1.5)), rnd.choice([2, 3, 4]), bow=.004, taper=.1); x += l + rnd.uniform(4, 40)
crowd = noise(42)
for k in range(1500):
    x, r = rnd.uniform(0, N), rnd.randrange(16); y = (r + .5) * 32 + rnd.uniform(-4, 4)
    if crowd[int(y) % N, int(x)] > .5:
        w = rnd.uniform(3, 5.5); p.poly([(x + np.cos(t) * w, y + np.sin(t) * w * 1.25) for t in np.linspace(0, 5.4, 7)], rnd.choice([255, 220, 130]))
add(p.out(.25), blobs(.36, 26))
# 7 open parking decks, eight floors: the slab's edge, the dark behind it, cars looking out
p = Pic()
for r in range(8):
    y0 = r * 64
    x = 0
    while x < N:
        l = rnd.choice([64, 128]); 
        if x + l > N: l = N - x
        p.poly([(x + 5, y0 + 22 + rnd.uniform(-2, 2)), (x + l - 4, y0 + 22 + rnd.uniform(-2, 2)), (x + l - 4, y0 + 56), (x + 5, y0 + 56)], 240)
        x += l
    p.brush((-6, y0 + 4), (N + 6, y0 + 4), 3.5, bow=.003, taper=.02); p.brush((-6, y0 + 19), (N + 6, y0 + 19), 2.5, bow=.003, taper=.02)
    for c in range(5):
        if rnd.random() < .6:
            x = c * 102 + rnd.uniform(8, 30); p.poly([(x, y0 + 57), (x + 3, y0 + 45), (x + 13, y0 + 43), (x + 18, y0 + 36), (x + 38, y0 + 36), (x + 46, y0 + 45), (x + 56, y0 + 47), (x + 57, y0 + 57)], 0)
add(p.out(.3), blobs(.5))
# 8 bricks here and there round a few tall windows
p = Pic(); patch = noise(30)
for r in range(32):
    for c in range(17):
        x, y = c * N / 16 + (r % 2) * 16, (r + .5) * 16
        if patch[int(y) % N, int(x) % N] > .56: p.brush((x + 3, y + 5), (x + 27, y + 5), 2.6, taper=.1); p.brush((x + 2, y - 5), (x + 2, y + 5), 2)
for r in range(4):
    for c in range(8):
        x, y = c * 64 + 20, r * 128 + 34; p.poly([(x - 5, y - 7), (x + 31, y - 7), (x + 31, y + 66), (x - 5, y + 66)], 0)
        p.poly([(x + rnd.uniform(-2, 2), y), (x + 25, y + rnd.uniform(-2, 2)), (x + 25, y + rnd.uniform(38, 60)), (x, y + 60)], 240)
        for q in range(2): p.brush((x, y + 60), (x + 26, y + 60), 3)
add(p.out(.4), blobs(.38))
# 9 a plain wall: upright seams and stray marks
p = Pic()
for c in range(8):
    x = (c + .5) * 64; y = rnd.uniform(0, 300)
    p.brush((x, y), (x + rnd.uniform(-2, 2), y + rnd.uniform(250, 480)), 3, bow=.005, taper=.2)
for k in range(26):
    x, y = rnd.uniform(0, N), rnd.uniform(0, N); p.brush((x, y), (x + rnd.uniform(10, 40), y + rnd.uniform(-3, 3)), 2.4)
add(p.out(.5, (1.1, 14)), blobs(.5))
# 10 a roof: next to nothing, a few quick marks
p = Pic()
for k in range(7):
    x, y = rnd.uniform(0, N), rnd.uniform(0, N)
    for q in range(rnd.randint(2, 5)): p.brush((x + q * 9, y + q * 3), (x + q * 9 + 22, y + q * 3 - 34), 2.4)
add(p.out(.4), blobs(.6))
# 11 a roof of panels (the stadium's): ribs, broken
p = Pic()
for c in range(16):
    x = (c + .5) * 32; y = rnd.uniform(0, 200); e = y + N
    while y < e:
        l = min(e - y, rnd.uniform(90, 300)); p.brush((x, y), (x + rnd.uniform(-1, 1), y + l), rnd.choice([2, 3, 4]), bow=.004, taper=.15); y += l + rnd.uniform(8, 70)
add(p.out(.4, (1.1, 14)), blobs(.46))

# ---- pictures with a shape of their own (trees, rocks, small things): blue is the shape, what lies outside it is clear
class Cut:
    """One picture of n x n px: shapes laid one over another, each with its own outline (heavier away from the light)."""
    def __init__(s, n):
        s.n = n; s.ink = np.zeros((n * S, n * S)); s.mask = np.zeros((n * S, n * S)); s.wash = np.zeros((n * S, n * S))
        s.w = noise(26, n=n * S) if n * S <= 512 else zoom(noise(16, n=n), S, order=1, mode='grid-wrap')
    def im(s, f):
        im = Image.new('L', (s.n * S, s.n * S), 0); f(ImageDraw.Draw(im)); return np.asarray(im, float) / 255
    def shape(s, pts, line=2.2, heavy=2.4, tone=.5, ink=0.0):
        m = s.im(lambda d: d.polygon([(x * S, y * S) for x, y in pts], fill=255)); s.lay(m, line, heavy, tone, ink); return m
    def lay(s, m, line=2.2, heavy=2.4, tone=.5, ink=0.0):
        soft = gaussian_filter(m, line * S * .62); inner = soft > .86
        h = int(heavy * S); moved = np.roll(np.roll(inner, -h, 0), -h, 1) & inner
        edge = np.clip(m - gaussian_filter(moved.astype(float), .8 * S), 0, 1)
        s.ink = s.ink * (1 - m) + np.maximum(edge, ink * m) * m
        s.wash = s.wash * (1 - m) + np.clip(tone + (s.w - .5) * .9, 0, 1) * m
        s.mask = np.maximum(s.mask, m)
    def brush(s, a, b, w, v=1.0, inside=None, bow=0.04, taper=.35, cut=False):
        a, b = np.array(a, float), np.array(b, float); l = np.hypot(*(b - a)); n = max(4, int(l / 5)); u = (b - a) / max(l, 1e-6); o = np.array([-u[1], u[0]])
        c = rnd.uniform(-bow, bow) * l; L_, R_ = [], []
        for k in range(n + 1):
            t = k / n; p = a + (b - a) * t + o * (c * 4 * t * (1 - t)); e = min(1, t / taper, (1 - t) / taper * 1.3)
            h = w * .5 * (.25 + .75 * max(0, e) ** .6) * rnd.uniform(.8, 1.15); L_.append(tuple((p + o * h) * S)); R_.append(tuple((p - o * h) * S))
        m = s.im(lambda d: d.polygon(L_ + R_[::-1], fill=255))
        if inside is not None: m = m * inside
        s.ink = np.maximum(s.ink, m * v)
        if inside is None: s.mask = np.maximum(s.mask, m)
    def hatch(s, m, cx, cy, reach, gap=7, w=2.0, ang=-.9, start=.1):
        """Hatching on the side of shape m away from the light, from `start` of the way out."""
        yy, xx = np.mgrid[0:s.n * S, 0:s.n * S] / S; d = ((xx - cx) * .55 + (yy - cy) * .83) / reach
        lim = gaussian_filter(m, S) * (d + (s.w - .5) * .5 > start); u = np.array([np.cos(ang), np.sin(ang)]); o = np.array([-u[1], u[0]])
        for k in range(-int(reach * 1.5 / gap), int(reach * 1.5 / gap) + 1):
            p = np.array([cx, cy]) + o * k * gap + u * rnd.uniform(-6, 6); s.brush(p - u * reach * 1.3, p + u * reach * 1.3, w, 1.0, lim, .02, .1)
    def out(s):
        f = lambda a: np.asarray(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).resize((s.n, s.n), Image.LANCZOS), float) / 255
        return [f(s.ink), f(s.wash), f(s.mask)]

def blob(cx, cy, rx, ry, bumps, deep=.13, at=0.0):  # a leafy outline: bumps round it
    pts = []; ph = [rnd.uniform(.75, 1.25) for _ in range(bumps)]
    for k in range(bumps * 10):
        t = k / 10; i = int(t); q = t - i; a = at + (i + q) / bumps * 2 * np.pi; rr = 1 - deep + deep * ph[i] * np.sin(q * np.pi) ** .7
        pts.append((cx + np.cos(a) * rx * rr, cy + np.sin(a) * ry * rr))
    return pts

def trunk(c, x, y0, y1, w):
    c.shape([(x - w * .5, y0), (x + w * .5, y0), (x + w * .62, y1 - 4), (x + w * 1.2, y1), (x - w * 1.1, y1), (x - w * .55, y1 - 4)], 1.6, 1.5, .3, .72)

def leafy(clumps, dots=False):
    c = Cut(256); trunk(c, 128, 130, 238, 15)
    for cx, cy, r_, n_, tone in clumps:
        m = c.shape(blob(cx, cy, r_, r_ * .92, n_, at=rnd.uniform(0, 1)), 2.4, 2.8, tone)
        c.hatch(m, cx, cy, r_, 8, 2.4, start=.28)
        for k in range(int(r_ / 7)):  # leaves: little cups
            a = rnd.uniform(0, 6.28); q = rnd.uniform(.1, .75) * r_; x, y = cx + np.cos(a) * q, cy + np.sin(a) * q * .9; w = rnd.uniform(5, 9)
            if dots:
                c.brush((x - 2.5, y), (x + 2.5, y + 1), 5, .0 + 1, m)
            else:
                c.brush((x - w, y - 2), (x, y + 3), 2.6, 1, m, .2); c.brush((x, y + 3), (x + w, y - 3), 2.2, 1, m, .2)
    return c.out()

def fir(tiers, wide):
    c = Cut(256); trunk(c, 128, 200, 242, 13)
    for k in range(tiers):
        t = k / (tiers - 1); y1 = 222 - t * 118; w = wide * (1 - t * .62); top = y1 - 78 + t * 8; n_ = max(5, int(9 - t * 4)); pts = [(128, top)]
        for j in range(n_ + 1):
            x = 128 + w - 2 * w * j / n_; pts.append((x + rnd.uniform(-2, 2), y1 + 10 * np.sin(j / n_ * np.pi) + rnd.uniform(-2, 4)))
            if j < n_: pts.append((x - w / n_, y1 - 13 + 10 * np.sin((j + .5) / n_ * np.pi)))
        m = c.shape(pts, 2.2, 2.6, .62 - t * .2)
        c.hatch(m, 128, y1 - 30, w, 7, 2.6, ang=1.25, start=.05)
        for j in range(4): x = 128 + rnd.uniform(-.55, .2) * w; c.brush((x, y1 - 30), (x - 5, y1 - 10), 2.4, 1, m)
    return c.out()

def palm():
    c = Cut(256); q = [(120, 240), (123, 210), (128, 170), (136, 112)]
    for a, b in zip(q, q[1:]): c.brush(a, b, 15, 1, None, .02, .05)
    for k in range(9):
        a = -.2 + k / 9 * 2 * np.pi; l = 100; tip = np.array([136 + np.cos(a) * l, 104 + np.sin(a) * l * .78 + 14]); r0 = np.array([136., 104.]); m_ = (r0 + tip) / 2 + np.array([0, -20]); up, dn = [], []
        for i in range(13):
            t = i / 12; p = r0 * (1 - t) ** 2 + 2 * m_ * t * (1 - t) + tip * t * t; d = np.array([-(tip - r0)[1], (tip - r0)[0]]) / l; w = 17 * np.sin(min(1, t * 1.15 + .12) * np.pi) ** .8 * (1 if i % 2 else .55)
            up.append(tuple(p + d * w)); dn.append(tuple(p - d * w))
        m = c.shape(up + dn[::-1], 1.8, 1.8, .6); c.brush(r0, tip, 3, 1, m, 0, .05)
    c.shape([(136 + np.cos(a) * 9, 104 + np.sin(a) * 9) for a in np.linspace(0, 6, 10)], 2, 2, .3, .8); return c.out()

def quads(cells, n):
    out = [np.zeros((N, N)) for _ in range(3)]
    for k, c in enumerate(cells):
        y, x = k // (N // n) * n, k % (N // n) * n
        for q in range(3): out[q][y:y + n, x:x + n] = c[q]
    L.append(tuple(out))

# 12, 13 trees, seen from up where the camera is: two round ones, a fir, a palm; blossom, a tall one, a fir, a bushy one
quads([leafy([(78, 128, 56, 9, .5), (180, 132, 54, 9, .55), (128, 92, 68, 10, .42)]), leafy([(128, 112, 92, 13, .48), (106, 92, 42, 8, .3)]), fir(4, 92), palm()], 256)
quads([leafy([(84, 130, 54, 9, .6), (174, 126, 58, 9, .55), (126, 86, 62, 10, .5)], True), leafy([(128, 150, 52, 9, .6), (128, 106, 48, 8, .5), (128, 62, 40, 7, .4)]), fir(3, 74),
    leafy([(70, 150, 50, 8, .6), (186, 154, 48, 8, .6), (98, 98, 50, 8, .45), (160, 94, 52, 9, .5), (128, 140, 50, 8, .4)])], 256)
# 14 roof tiles: rows of cups, many left out
p = Pic(); keep = noise(34)
for r in range(24):
    y = (r + .5) * N / 24; p.brush((-6, y + 8), (N + 6, y + 8), 1.8, bow=.002, taper=.02)
    for c in range(20):
        x = (c + (r % 2) * .5) * N / 20
        if keep[int(y) % N, int(x) % N] > .47: p.brush((x, y - 9), (x + 1, y + 8), 2.6, bow=.1)
add(p.out(.35), blobs(.62))

def rock(n_, rx, ry):
    c = Cut(128); cx, cy = 64, 74; a0 = rnd.uniform(0, 1); ring = [(cx + np.cos(a0 + k / n_ * 6.283) * rx * rnd.uniform(.82, 1.08), cy + np.sin(a0 + k / n_ * 6.283) * ry * rnd.uniform(.85, 1.05)) for k in range(n_)]
    m = c.shape(ring, 2.2, 2.6, .75); c.hatch(m, cx, cy, rx, 5, 2.2, start=.12)
    top = [(cx + (x - cx) * .66 - 6, cy + (y - cy) * .55 - ry * .3) for x, y in ring]; t = c.shape(top, 1.6, 1.0, .22)
    for q in range(2): x = cx + rnd.uniform(-14, 8); c.brush((x, cy - ry * .4), (x + 8, cy - ry * .1), 2, 1, t)
    for k in range(0, n_, 2): c.brush(top[k], ring[k], 2, 1, m)
    return c.out()
def bush():
    c = Cut(128)
    for x, y, r_ in [(38, 80, 25), (90, 82, 25), (64, 64, 32)]: m = c.shape(blob(x, y, r_, r_ * .9, 7), 2, 2.4, .55); c.hatch(m, x, y, r_, 6, 2.2, start=.2)
    return c.out()
def round_(x, y, rx, ry, n_=26): return [(x + np.cos(a) * rx, y + np.sin(a) * ry) for a in np.linspace(0, 6.283, n_, False)]
def can(x, y, rx, h, hoops, c=None, tone=.6):
    c = c or Cut(128); ry = rx * .72; side = round_(x, y + h, rx, ry); low = [p_ for p_ in side if p_[1] > y + h]
    m = c.shape([(x + rx, y)] + sorted(low, key=lambda q: -q[0]) + [(x - rx, y)], 2, 2.6, tone); c.hatch(m, x - rx * .1, y + h * .5, rx, 5, 2, ang=1.57, start=.3)
    for k in range(hoops):
        e = round_(x, y + h * (k + 1) / (hoops + 1), rx, ry); e = [q for q in e if q[1] > y + h * (k + 1) / (hoops + 1) - 1]
        for a, b in zip(e, e[1:]): c.brush(a, b, 2.4, 1, m, 0, .01)
    c.shape(round_(x, y, rx, ry), 2, 1.6, .25); return c
def tyres():
    c = Cut(128)
    for x, y in [(44, 88), (84, 92), (62, 76), (66, 58)]: c.shape(round_(x, y, 27, 19), 2, 3, .3, .78); c.shape(round_(x, y - 2, 11, 7), 2, 1, .2, .25)
    return c.out()
def pallets():
    c = Cut(128)
    for k in range(4):
        y = 96 - k * 12; c.shape([(18, y), (64, y + 18), (110, y), (110, y - 6), (64, y + 12), (18, y - 6)], 1.6, 1.4, .5, .35)
        c.shape([(18, y - 8), (64, y + 10), (110, y - 8), (64, y - 26)], 1.8, 1.2, .5)
    for q in range(1, 5): c.brush((18 + q * 9.2, 44 + q * 3.6), (64 + q * 9.2, 26 + q * 3.6), 2.2)
    return c.out()
def drum_():  # a cable drum on its side
    c = can(64, 48, 40, 34, 0); c.shape(round_(64, 48, 14, 10), 2, 1.4, .3, .7)
    for a in np.linspace(0, 6.28, 6, False): c.brush((64 + np.cos(a) * 16, 48 + np.sin(a) * 11), (64 + np.cos(a) * 37, 48 + np.sin(a) * 26), 2.4)
    return c.out()
def bale():
    c = can(64, 56, 42, 26, 1)
    for r_ in (31, 21, 11): e = round_(64, 56, r_, r_ * .72, 20); [c.brush(a, b, 2, 1, None, 0, .01) for a, b in zip(e, e[1:-int(rnd.uniform(2, 6))])]
    return c.out()
def skip():
    c = Cut(128); c.shape([(14, 46), (64, 70), (114, 46), (102, 78), (64, 98), (26, 78)], 2.2, 2.8, .75); m = c.shape([(14, 46), (64, 70), (114, 46), (64, 24)], 2.4, 1.4, .3, .3)
    for k in range(5): x = 36 + k * 12; c.brush((x, 48 + rnd.uniform(-6, 6)), (x + 14, 40 + rnd.uniform(-8, 10)), 5, 1, m)
    for k in range(5): c.brush((24 + k * 9, 56 + k * 4.4), (32 + k * 7, 80 + k * 3.6), 2.4)
    return c.out()
def tuft():
    c = Cut(128)
    for k in range(11): c.brush((64 + (k - 5) * 3, 96), (64 + (k - 5) * 11 + rnd.uniform(-4, 4), 44 + abs(k - 5) * 6 + rnd.uniform(-8, 8)), 4.5, 1, None, .12)
    return c.out()
def shrub():
    c = Cut(128); m = c.shape(blob(64, 72, 46, 34, 9), 2, 2.6, .5); c.hatch(m, 64, 72, 44, 6, 2.2, start=.15); return c.out()
def oildrum(): return can(64, 40, 28, 44, 2).out()
def crate():
    c = Cut(128); l_ = c.shape([(20, 48), (64, 68), (64, 110), (20, 88)], 2, 1.6, .55); r_ = c.shape([(64, 68), (108, 48), (108, 88), (64, 110)], 2, 2, .8); c.shape([(20, 48), (64, 68), (108, 48), (64, 28)], 2, 1, .3)
    c.hatch(r_, 80, 70, 40, 6, 2, start=-.3); c.brush((20, 88), (64, 68), 3.4, 1, l_); c.brush((22, 50), (64, 108), 3.4, 1, l_); return c.out()
# 15 small things, sixteen of them
quads([rock(8, 44, 32), rock(7, 38, 34), rock(9, 48, 26), rock(6, 34, 30), bush(), tyres(), pallets(), drum_(), bale(), skip(), tuft(), shrub(), oildrum(), crate(), bush(), rock(8, 46, 30)], 128)

sheet = np.zeros((N * 4, N * 4, 3), np.uint8)
for k, t in enumerate(L):
    y, x = k // 4 * N, k % 4 * N
    for q, a in enumerate(t): sheet[y:y + N, x:x + N, q] = a * 255
Image.fromarray(sheet).save('art/ink/ink.png', optimize=True)
# the same brush and wash for what is painted flat on the page (scripts/brush.gd): white, how solid it is in the alpha
white = lambda a: Image.merge('RGBA', [Image.new('L', a.shape[::-1], 255)] * 3 + [Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))])
white(L[4][0]).resize((256, 128), Image.LANCZOS).save('art/ink/brush.png', optimize=True)
white(np.clip(.5 + blobs(.5, 30) * .62, 0, 1)).resize((256, 256), Image.LANCZOS).save('art/ink/wash.png', optimize=True)
