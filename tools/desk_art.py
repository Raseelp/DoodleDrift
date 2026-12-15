"""Paints the desk the whole sheet lies on (scripts/home_menu.gd) with the buildings' own marks: the same washes and
hatching out of art/ink/ink.png, put together the way ink.gd's shader does. Makes art/menu/desk.png (boards, repeating),
crease.png (how the light falls on handled paper, repeating) and tin, cup, pencil, rubber, ink (things left on the desk).
Run from the project's folder: python tools/desk_art.py"""
import math, random
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom
from scipy.spatial import cKDTree

rnd, rng = random.Random(4), np.random.default_rng(4)
SHEET = np.asarray(Image.open('art/ink/ink.png').convert('RGB'), float) / 255
T = 512
pic = lambda k: SHEET[(k // 4) * T:(k // 4 + 1) * T, (k % 4) * T:(k % 4 + 1) * T]
PAPER, INK = np.array([.978, .973, .957]), np.array([.15, .15, .19])
LIGHT = np.array([.92, .31])  # the way shadows fall on the screen (drift.gd YAW)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

def tile(a, w, h, scale=1.0, dx=0, dy=0):
    y, x = np.mgrid[0:h, 0:w]
    return a[((y / scale + dy) % T).astype(int), ((x / scale + dx) % T).astype(int)]

def noise(h, w, s, sy=None):
    a = gaussian_filter(rng.standard_normal((h, w)), (sy or s, s), mode='wrap')
    return np.clip((a - a.mean()) / a.std() * .22 + .5, 0, 1)

class Art:
    def __init__(s, w, h, big=3, hatch=0.6):
        s.w, s.h, s.b, s.hs = w, h, big, hatch
        s.col, s.a = np.zeros((h, w, 3)), np.zeros((h, w))
        s.yy, s.xx = np.mgrid[0:h, 0:w].astype(float)
    def mask(s, *polys):
        im = Image.new('L', (s.w * s.b, s.h * s.b), 0); d = ImageDraw.Draw(im)
        for p in polys: d.polygon([(x * s.b, y * s.b) for x, y in p], fill=255)
        return np.asarray(im.resize((s.w, s.h), Image.LANCZOS), float) / 255
    def put(s, col, a):
        n = a + s.a * (1 - a)
        s.col = (col * a[..., None] + s.col * (s.a * (1 - a))[..., None]) / np.maximum(n, 1e-6)[..., None]
        s.a = n
    def paint(s, m, tint, shade=0.2, full=0.0):
        """Ink.gd's shader: paper, a wash of the colour, hatching by how deep the shade is."""
        shade = np.broadcast_to(np.asarray(shade, float), (s.h, s.w))
        t = tile(pic(10), s.w, s.h, .8, rnd.randrange(T), rnd.randrange(T)); l = tile(pic(3), s.w, s.h, s.hs)
        one = step(-.13, .13, l[..., 0] - 1.14 + shade * .95); two = step(-.13, .13, l[..., 1] - 1.14 + (shade - .5) * 1.1)
        k = np.clip(.42 + full + t[..., 1] * .42 + shade * .3, 0, 1)[..., None]
        c = PAPER * (1 - k) + np.array(tint) * k
        i = (np.maximum(one, two) * .7)[..., None]
        s.put(c * (1 - i) + INK * i, m)
    def line(s, pts, w=3.4, col=INK, close=False, a=.93, wob=.5, dry=.3):
        """A stroke of the brush: pressed in the middle, lifting at its ends, never quite even."""
        p = [np.array(q, float) for q in pts]
        if close: p = p + p[:2]
        out = []
        for a0, b0 in zip(p, p[1:]):
            n = max(1, int(np.hypot(*(b0 - a0)) / 7))
            out += [a0 + (b0 - a0) * k / n for k in range(n)]
        out.append(p[-1]); n = len(out); L, R, j, ph = [], [], 0, rnd.random() * 9
        for k, q in enumerate(out):
            d = out[min(n - 1, k + 1)] - out[max(0, k - 1)]; d = d / (np.hypot(*d) + 1e-6); o = np.array([-d[1], d[0]])
            t = k / max(1, n - 1); j = j * .8 + rnd.uniform(-wob, wob) * .4
            e = 1 if close else min(1, t * 5 + .25, (1 - t) * 5 + .25)
            h = w * .5 * e * (.78 + .3 * math.sin(k * .21 + ph)) * rnd.uniform(.88, 1.1)
            L.append(tuple(q + o * (h + j))); R.append(tuple(q - o * (h - j)))
        m = s.mask(*[[L[i], L[i + 1], R[i + 1], R[i]] for i in range(n - 1)])
        if dry: m = m * (1 - dry * np.clip((noise(s.h, s.w, 5, 1.2) - .56) * 6, 0, 1))
        s.put(np.broadcast_to(np.array(col), s.col.shape), np.clip(m, 0, 1) * a)
    def shadow(s, polys, d, a=.34, h=.95):
        """On the desk: a soft wash the shape of the thing moved away from the light, hatched."""
        m = np.zeros((s.h, s.w))
        for k in range(0, 9): m = np.maximum(m, s.mask(*[[(x + LIGHT[0] * d * k / 8, y + LIGHT[1] * d * k / 8) for x, y in p] for p in polys]))
        m = gaussian_filter(m, 1.5); l = tile(pic(3), s.w, s.h, s.hs)
        one = step(-.13, .13, l[..., 0] - 1.14 + h * .95)
        s.put(np.array([.16, .12, .15]) * np.ones_like(s.col), m * np.clip(a + one * .34, 0, 1))
    def save(s, name):
        rgba = np.dstack([s.col, s.a]); rgba[..., :3] = np.where(s.a[..., None] > .004, rgba[..., :3], INK)
        Image.fromarray((np.clip(rgba, 0, 1) * 255).astype('uint8')).save('art/menu/%s.png' % name)

def ring(c, rx, ry=None, n=72, wob=.006, a0=0.0, a1=math.tau):
    ry = ry or rx; f = rnd.random() * 9
    return [(c[0] + math.cos(t) * rx * (1 + wob * math.sin(3 * t + f)), c[1] + math.sin(t) * ry * (1 + wob * math.cos(2 * t + f)))
        for t in [a0 + (a1 - a0) * k / n for k in range(n + 1)]]
def turned(c, ang):
    ca, sa = math.cos(ang), math.sin(ang)
    return lambda *p: [(c[0] + x * ca - y * sa, c[1] + x * sa + y * ca) for x, y in p]

# ---------------------------------------------------------------- the boards
def desk():
    N = 1024; rows = 5; H = N / rows
    y, x = np.mgrid[0:N, 0:N].astype(float)
    col = np.zeros((N, N, 3)); ink = np.zeros((N, N)); light = np.zeros((N, N))
    warp = (noise(N, N, 130, 26) - .5) * 3.2
    tone = noise(N, N, 60, 20); fine = noise(N, N, 70, 1.3); pores = noise(N, N, 16, .8)
    wash = np.tile(pic(10)[..., 1], (2, 2)); hatch = np.tile(pic(3), (2, 2, 1))
    base = [(.70, .50, .33), (.64, .44, .28), (.74, .55, .37), (.67, .47, .30), (.61, .42, .27)]
    for r in range(rows):
        cut = rnd.randrange(N)
        for half in range(2):
            x0 = (cut + half * N * rnd.uniform(.45, .55)) % N if half else cut
            if half == 0: xa = x0
            else: xb = x0
        for part, (a, b) in enumerate([(xa, xb), (xb, xa)]):
            inx = ((x - a) % N) < ((b - a) % N)
            m = inx & (y >= r * H) & (y < (r + 1) * H)
            c = np.array(base[(r * 2 + part * 3) % 5]) * rnd.uniform(.95, 1.05)
            v = (y - r * H) / H; u = (x - a) % N
            # the grain runs along, parting round a knot or two
            f = v * 7.5 + warp * 1.1 + rnd.random() * 9
            for k in range(rnd.choice([0, 1, 1])):
                kx, ky, kr = rnd.uniform(110, 330), rnd.uniform(.3, .7), rnd.uniform(26, 40)
                d = np.hypot((u - kx) / 2.6, (v - ky) * H)
                near = np.exp(-(d / (kr * 1.5)) ** 2)
                f = f * (1 - near) + (d / 8.0) * near
                dark = np.exp(-(d / (kr * .36)) ** 2)
                ink = np.where(m, np.maximum(ink, dark * .8), ink)
            g = np.abs((f % 1) - .5) * 2
            wide = .10 + .16 * noise(N, N, 60, 8)
            ink = np.where(m, np.maximum(ink, step(1 - wide, 1 - wide * .3, g) * (.25 + .6 * step(.4, .62, fine))), ink)
            k = np.clip(.62 + wash * .34 + (tone - .5) * .9, 0, 1.15)[..., None]
            col = np.where(m[..., None], PAPER * np.array([.97, .9, .8]) * (1 - np.clip(k, 0, 1)) + c * np.clip(k, 0, 1), col)
            # a board is a little rounded: lit along its top, hatched along its bottom
            sh = np.clip((v - .74) * 3.4, 0, 1) * .62 + np.clip((.06 - v) * 8, 0, 1) * .2
            h = np.maximum(step(-.13, .13, hatch[..., 0] - 1.14 + sh * .95), 0) * .5
            ink = np.where(m, np.maximum(ink, h), ink)
            light = np.where(m, np.exp(-((v - .09) / .035) ** 2) * (.25 + .5 * step(.45, .6, noise(N, N, 50, 4))), light)
            for e in (a,):  # where two boards meet, and their nails
                d = np.minimum((x - e) % N, (e - x) % N)
                row = (y >= r * H) & (y < (r + 1) * H)
                ink = np.where(row, np.maximum(ink, step(3.4, 1.4, d + (fine - .5) * 2)), ink)
                for sx in (-15, 15):
                    for sy in (.2, .8):
                        q = np.hypot((x - e - sx + N / 2) % N - N / 2, y - (r + sy) * H)
                        ink = np.maximum(ink, step(4.6, 3.0, q) * .85); light = np.maximum(light, step(2.2, 1.0, np.hypot((x - e - sx + 1.3 + N / 2) % N - N / 2, y - (r + sy) * H + 1.3)) * .7)
        e = np.minimum((y - r * H) % N, (r * H - y) % N)  # the gap between boards: a pressed, broken line of the brush
        w = 2.6 + 2.6 * noise(N, N, 40, 400)
        ink = np.maximum(ink, step(w + 1.2, w - .6, e + (fine - .5) * 2.2))
    ink = np.maximum(ink, step(.80, .9, pores) * .45)
    col = col * (1 - light[..., None] * .5) + np.array([1, .93, .8]) * light[..., None] * .5
    brown = np.array([.2, .13, .12])
    col = col * (1 - ink[..., None] * .86) + brown * ink[..., None] * .86
    Image.fromarray((np.clip(col, 0, 1) * 255).astype('uint8')).save('art/menu/desk.png')

# ---------------------------------------------------------------- handled paper
def crease():
    N = 1024
    y, x = np.mgrid[0:N, 0:N].astype(float)
    height = np.zeros((N, N))
    for n, k in [(16, 1.0), (60, .34)]:  # flat faces meeting in sharp ridges, as paper does once it has been crumpled
        p = rng.random((n, 2)) * N; hs = rng.random(n)
        q = np.concatenate([p + np.array([i, j]) * N for i in (-1, 0, 1) for j in (-1, 0, 1)]); hq = np.tile(hs, 9)
        wx = x + (noise(N, N, 60) - .5) * 60; wy = y + (noise(N, N, 60) - .5) * 60
        d, i = cKDTree(q).query(np.dstack([wx, wy]).reshape(-1, 2), k=2)
        height += ((d[:, 1] - d[:, 0]).reshape(N, N) / math.sqrt(N * N / n) * .5 + hq[i[:, 0]].reshape(N, N) * .0) * k * math.sqrt(N * N / n)
    height = gaussian_filter(height, 1.6, mode='wrap')
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2; gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
    s = -(gx * LIGHT[0] + gy * LIGHT[1]); s = gaussian_filter(s, 2.0, mode='wrap') * (.35 + 1.1 * noise(N, N, 150))
    s = s + (noise(N, N, 170) - .5) * .5
    l = np.tile(pic(3)[..., 0], (2, 2))
    dark = np.clip(s * .30, 0, .2)
    hatch = step(-.13, .13, l - 1.14 + np.clip(s - .42, 0, 1) * 1.5) * .22 * step(.3, .55, s)  # a few strokes in the deepest folds
    dark = np.maximum(dark, hatch); bright = np.clip(-s * .42, 0, .4)
    a = np.maximum(dark, bright); c = np.where((dark >= bright)[..., None], np.array([.30, .26, .28]), np.array([1, 1, .995]))
    Image.fromarray((np.dstack([c, a]) * 255).astype('uint8')).save('art/menu/crease.png')

# ---------------------------------------------------------------- things on the desk
def cup():
    s = Art(640, 560); c = (290, 270)
    sau = ring(c, 222); s.shadow([sau], 46)
    ang = np.arctan2(s.yy - c[1], s.xx - c[0]); rad = np.hypot(s.xx - c[0], s.yy - c[1])
    to = np.cos(ang - math.atan2(LIGHT[1], LIGHT[0]))
    s.paint(s.mask(sau), (.90, .87, .80), np.clip(.16 + .34 * to * step(120, 222, rad), 0, 1)); s.line(sau, 5.2)
    s.line(ring(c, 205, a0=-2.6, a1=1.5), 2.2, (.36, .50, .66)); s.line(ring(c, 196, a0=.3, a1=5.3), 1.6, (.36, .50, .66))
    s.line(ring(c, 150, a0=2.4, a1=5.4), 2.2, a=.5)
    body = ring(c, 132)
    s.shadow([body], 52, .24, .8)
    t = turned(c, -.62); h = t((118, -30), (170, -38), (196, -20), (200, 0), (196, 20), (170, 38), (118, 30)); hole = t((126, -13), (165, -18), (178, -8), (178, 8), (165, 18), (126, 13))
    s.paint(s.mask(h), (.36, .55, .66), .34); s.line(h, 4.4); s.paint(s.mask(hole), (.80, .77, .70), .55); s.line(hole, 3, close=True)
    s.paint(s.mask(body), (.36, .56, .68), np.clip(.25 + .4 * to, 0, 1)); s.line(body, 5.4)
    lip = ring(c, 117); s.paint(s.mask(lip), (.95, .93, .88), np.clip(.35 - .55 * to, 0, .9)); s.line(lip, 3.4)
    tea = ring((c[0] + 3, c[1] + 2), 100); s.paint(s.mask(tea), (.36, .20, .11), np.clip(.55 - .5 * to * step(30, 100, rad), 0, .8) * .6, .45); s.line(tea, 3.2)
    s.line(ring(c, 90, a0=-.4, a1=2.5), 6, (.76, .55, .33), a=.8)
    for k, r in enumerate((62, 44, 27)):  # the cream, stirred in
        s.line(ring((c[0] - 6 + k * 3, c[1] + 4), r, r * .9, a0=k * 1.9, a1=k * 1.9 + 3.6), 6 - k, (.86, .68, .46), a=.75)
    s.line(ring(c, 80, a0=3.5, a1=4.5), 8, (1, .96, .88), a=.85, dry=.1)
    for k in range(9): s.line([(c[0] + math.cos(v) * 8 + 40 * math.cos(v * 3), c[1] - 40 + 16 * math.sin(v * 2)) for v in (k * .7, k * .7 + .12)], 3.5, (.86, .68, .46), a=.7)
    s.save('cup')

def stick(name, w, h, draw):
    s = Art(w, h); draw(s); s.save(name)

def pencil(s):
    L = 830; t = turned((58, 22), math.pi / 2)  # its point at the bottom
    q = lambda *p: t(*[(a, -b) for a, b in p])
    body = q((40, -19), (690, -19), (690, 19), (40, 19)); tipp = q((690, -19), (752, 0), (690, 19)); cap = q((0, -18), (10, -20), (10, 20), (0, 18)); fer = q((10, -20), (46, -20), (46, 20), (10, 20)); rub = q((-10, -15), (0, -19), (12, -19), (12, 19), (0, 19), (-10, 15))
    s.shadow([q((-10, -17), (690, -19), (752, 0), (690, 19), (-10, 17))], 22)
    s.paint(s.mask(rub), (.90, .48, .44), .3); s.line(rub, 3, close=True)
    s.paint(s.mask(fer), (.74, .75, .76), .35); s.line(fer, 3, close=True)
    for k in (18, 25, 33): s.line(q((k, -20), (k + 1, 20)), 2)
    for (a, b, sh) in [(-19, -7, .62), (-7, 8, .2), (8, 19, .0)]:
        s.paint(s.mask(q((46, a), (690, a), (690, b), (46, b))), (.95, .70, .20), sh)
    s.line(q((46, -7), (684, -7)), 1.7, a=.7); s.line(q((46, 8), (684, 8)), 1.4, a=.5); s.line(q((60, 13), (420, 13)), 3, (1, .95, .7), a=.8)
    s.paint(s.mask(tipp), (.90, .73, .52), .22)
    for k in range(3): s.line(q((690, -19 + k * 12.7), (700, -13 + k * 12.7), (690, -6.5 + k * 12.7)), 2.2)
    lead = q((731, -6.5), (754, 0), (731, 6.5)); s.paint(s.mask(lead), (.2, .2, .25), .9)
    s.line(q((46, -19), (690, -19), (752, 0)), 4.2); s.line(q((752, 0), (690, 19), (46, 19)), 3.2)
    s.line(q((110, 0), (190, 1)), 5, (.5, .3, .1), a=.6); s.line(q((205, 0), (235, 1)), 5, (.5, .3, .1), a=.6)

def rubber(s):
    t = turned((150, 105), -.42)
    top = t((-92, -44), (80, -44), (92, -34), (92, 34), (80, 44), (-92, 44)); side = [(x + 9, y + 16) for x, y in top]
    s.shadow([side], 24)
    s.paint(s.mask(side, top), (.80, .78, .74), .7); s.line(side, 3.6, close=True)
    s.paint(s.mask(top), (.97, .95, .92), .12)
    sl = t((-92, -45), (28, -45), (28, 45), (-92, 45)); s.paint(s.mask(sl), (.30, .50, .76), .3)
    s.paint(s.mask(t((-92, -15), (28, -15), (28, 14), (-92, 14))), (.97, .96, .93), .05)
    s.line(t((-74, 1), (-40, -2), (-30, 2), (8, 0)), 6); s.line(t((28, -45), (28, 45)), 3.4); s.line(top, 4.4, close=True)
    s.line(t((62, -40), (84, -30), (88, 10)), 7, (.45, .45, .5), a=.35, dry=.8)
    for k in range(26):  # crumbs
        a, r = rnd.uniform(-.6, 1.6), rnd.uniform(80, 150); p = (150 + math.cos(a) * r * 1.05, 112 + math.sin(a) * r * .75)
        s.line([p, (p[0] + rnd.uniform(-8, 8), p[1] + rnd.uniform(-4, 5))], rnd.uniform(2.5, 4.5), (.42, .42, .48), a=.8, dry=0)

def tin(s):
    """A tin of watercolours, open, the brush that painted all this lying across it."""
    x0, y0, w, h = 34, 34, 300, 640
    r = lambda x, y, a, b: [(x, y), (x + a, y), (x + a, y + b), (x, y + b)]
    box = r(x0, y0, w, h); s.shadow([box], 34)
    s.paint(s.mask(box), (.20, .21, .26), .25, .35); s.line(box, 6, close=True)
    inn = r(x0 + 13, y0 + 13, w - 26, h - 26); s.paint(s.mask(inn), (.95, .94, .91), .16); s.line(inn, 3, close=True)
    cols = [(.86, .26, .20), (.95, .55, .18), (.97, .79, .24), (.50, .70, .30), (.22, .50, .36), (.30, .60, .80), (.22, .34, .66), (.52, .34, .62), (.88, .50, .58), (.56, .36, .22), (.80, .62, .40), (.22, .22, .28)]
    for k, c in enumerate(cols):
        cx, cy = x0 + 26 + (k % 2) * 62, y0 + 28 + (k // 2) * 98
        pan = r(cx, cy, 54, 88); s.paint(s.mask(pan), c, np.clip(.75 - ((s.xx - cx) / 54 * .5 + (s.yy - cy) / 88 * .5) * .75, 0, 1)); s.line(pan, 3.4, close=True)
        s.line([(cx + 14, cy + 70), (cx + 30, cy + 76), (cx + 42, cy + 66)], 5, (1, 1, 1), a=.55)
        s.line(ring((cx + 27, cy + 40), 13, 19, a0=.5, a1=4.6), 2.4, a=.4)
    for k in range(3):  # the mixing wells, with what was mixed last
        cx, cy = x0 + 214, y0 + 118 + k * 200; o = ring((cx, cy), 62, 84)
        s.paint(s.mask(o), (.93, .92, .89), np.clip(.5 - ((s.xx - cx) * LIGHT[0] + (s.yy - cy) * LIGHT[1]) / 90 * .5, 0, .8))
        bl = ring((cx - 4 + k * 5, cy + 12 - k * 8), 40 - k * 4, 52 - k * 7, wob=.09); s.paint(s.mask(bl), [(.42, .60, .80), (.86, .48, .30), (.46, .60, .36)][k], .0); s.line(bl, 1.8, [(.22, .36, .6), (.6, .24, .14), (.24, .36, .2)][k], a=.7); s.line(o, 3.2)
    t = turned((300, 690), -1.83); q = lambda *p: t(*p)
    s.shadow([q((0, -9), (460, -5), (560, -3), (560, 3), (460, 5), (0, 9))], 24, .3)
    han = q((90, -10), (200, -13), (560, -4), (560, 4), (200, 13), (90, 10)); s.paint(s.mask(han), (.72, .22, .18), np.clip(.2 + .0 * s.xx, 0, 1)); s.line(han, 3.6, close=True); s.line(q((130, -4), (430, -2)), 3, (1, .8, .7), a=.8)
    fe = q((34, -11), (92, -10), (92, 10), (34, 11)); s.paint(s.mask(fe), (.80, .78, .70), .35); s.line(fe, 3.2, close=True); s.line(q((76, -10), (76, 10)), 2); s.line(q((82, -10), (82, 10)), 2)
    hair = q((36, -11), (6, -15), (-44, 0), (6, 15), (36, 11)); s.paint(s.mask(hair), (.30, .22, .18), .6); s.paint(s.mask(q((0, -14), (-44, 0), (0, 14))), (.30, .42, .70), .4); s.line(hair, 3.4, close=True); s.line(q((32, 3), (-30, 1)), 1.8)

def bottle(s):
    c = (165, 160)
    o = [(c[0] + x, c[1] + y) for x, y in [(-104, -78), (-78, -104), (78, -104), (104, -78), (104, 78), (78, 104), (-78, 104), (-104, 78)]]
    s.shadow([o], 44)
    dx = ((s.xx - c[0]) * LIGHT[0] + (s.yy - c[1]) * LIGHT[1]) / 104
    s.paint(s.mask(o), (.30, .38, .52), np.clip(.45 + dx * .4, 0, 1)); s.line(o, 5, close=True)
    for a, b in [((-104, -78), (-54, -46)), ((104, -78), (54, -46)), ((104, 78), (54, 46)), ((-104, 78), (-54, 46))]: s.line([(c[0] + a[0], c[1] + a[1]), (c[0] + b[0], c[1] + b[1])], 2.4)
    s.line([(c[0] - 88, c[1] - 60), (c[0] - 90, c[1] + 50)], 8, (.9, .95, 1), a=.75)
    lid = ring(c, 66); s.shadow([lid], 20, .3); s.paint(s.mask(lid), (.17, .17, .21), np.clip(.2 + dx, 0, .7), .42)
    for k in range(40):
        v = k * math.tau / 40; s.line([(c[0] + math.cos(v) * 58, c[1] + math.sin(v) * 58), (c[0] + math.cos(v) * 66, c[1] + math.sin(v) * 66)], 2.6, (.5, .5, .56), a=.7, dry=0)
    s.line(lid, 4); s.line(ring(c, 50, a0=2.4, a1=5.2), 4, (.75, .76, .82), a=.75); s.line(ring(c, 50), 1.8, (.5, .5, .56), a=.7)
    for p, r in [((300, 250), 17), ((332, 282), 8), ((286, 292), 5), ((330, 236), 4)]:  # a spill
        s.paint(s.mask(ring(p, r, r * .85, 26, .07)), (.16, .17, .24), .8)
        s.line(ring(p, r * .6, a0=3.4, a1=4.6), 2, (.8, .85, 1), a=.6, dry=0)

desk(); crease(); cup()
stick('pencil', 120, 810, pencil); stick('rubber', 330, 270, rubber); stick('tin', 420, 740, tin); stick('ink', 370, 320, bottle)
