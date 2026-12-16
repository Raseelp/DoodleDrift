"""Candidates for what the open road was drawn with (map_kit_art.py's hand): roll, watch, book.
Run from the project's folder: python tools/map_kit_road.py <folder>"""
import sys
src = open('tools/map_kit_art.py', encoding='utf8').read()
exec(src[:src.index('# ---------------------------------------------------------------- the three')])
PEN = (.13, .14, .22)

def road_on(s, pts, half, w=4.2, dash=True):
    """A road in pen along pts: its two edges, a broken middle."""
    p = [np.array(q, float) for q in pts]; n = len(p); L, R = [], []
    for k in range(n):
        d = p[min(n - 1, k + 1)] - p[max(0, k - 1)]; d /= np.hypot(*d) + 1e-6; o = np.array([-d[1], d[0]]); L.append(tuple(p[k] + o * half)); R.append(tuple(p[k] - o * half))
    s.line(L, w, PEN, wob=.7); s.line(R, w, PEN, wob=.7)
    if dash:
        for k in range(2, n - 4, 7): s.line([tuple(q) for q in p[k:k + 4]], w * .8, PEN, a=.85, dry=.1)

def house(s, x, y, k=1.0):
    q = lambda *p: [(x + a * k, y + b * k) for a, b in p]
    s.line(q((-13, 0), (-13, -16), (0, -28), (13, -16), (13, 0), (-13, 0)), 2.8 * k, PEN, dry=.1); s.line(q((-3, 0), (-3, -9), (4, -9), (4, 0)), 2.2 * k, PEN, dry=0)
def tree(s, x, y, k=1.0):
    s.line([(x, y), (x, y - 12 * k)], 2.6 * k, PEN, dry=0); s.line(ring((x, y - 20 * k), 9 * k, n=18, wob=.12), 2.6 * k, PEN, dry=.1)

def roll():
    """A roll of paper the road runs along, on and on; the pen at the end of it."""
    s = Art(W, H, hatch=.5)
    mid = lambda x: 150 + 20 * math.sin((x - 150) * .0088) + (x - 150) * .035
    xs = list(range(150, 902, 8)); top = [(x, mid(x) - 78) for x in xs]; low = [(x, mid(x) + 78) for x in xs]
    torn = [(902 + rnd.uniform(-9, 12), mid(902) - 78 + k * 12) for k in range(14)]
    strip = top + torn + low[::-1]; on_paper(s, [strip], 17, .15)
    wave = .16 + .34 * np.clip(np.sin((s.xx - 150) * .0176 + 2.2), 0, 1) + .75 * np.clip(1 - (s.xx - 168) / 80, 0, 1)
    s.paint(s.mask(strip), (.97, .95, .90), np.clip(wave, 0, .8)); s.line(top, 4.2); s.line(low, 4.2); s.line(torn, 3.4, wob=.9)
    path = [(x, mid(x) + 30 * math.sin((x - 180) * .0165)) for x in range(176, 800, 8)]; road_on(s, path, 18)
    for x, dy, f in [(250, -44, house), (300, -48, tree), (432, 66, house), (398, 64, tree), (470, 66, tree), (590, -40, tree), (625, -42, house), (770, -38, tree)]: f(s, x, mid(x) + dy, 1.0)
    # the roll itself, the strip coming off it
    x0, x1, y0, y1 = 62, 172, 48, 262; cyl = [(x0 + 10, y0), (x1 - 8, y0), (x1, y0 + 8), (x1, y1), (x0, y1), (x0, y0 + 8)]
    on_paper(s, [cyl, ring(((x0 + x1) / 2, y1), (x1 - x0) / 2, 30)], 30, .17)
    v = (s.xx - x0) / (x1 - x0); s.paint(s.mask(cyl), (.95, .92, .85), np.clip(.75 * np.abs(v - .34) ** 1.2 * 1.7, 0, .95)); s.line(cyl, 4.8, close=True)
    for x in (84, 128): s.line([(x, y0 + 14), (x + 2, y1 - 8)], 1.8, a=.35)
    c = ((x0 + x1) / 2, y1); end = ring(c, (x1 - x0) / 2, 31); s.paint(s.mask(end), (.93, .89, .80), .28); s.line(end, 4.8)
    sp = [(c[0] + math.cos(t) * (50 - t * 2.1), c[1] + math.sin(t) * (28 - t * 1.17)) for t in np.arange(.4, 15.5, .25)]; s.line(sp, 2.4, a=.8, dry=.1)
    core = ring(c, 18, 10); s.paint(s.mask(core), (.66, .47, .30), .55); s.line(core, 3)
    end = pen(s, (640, 268), -.19, 1.0)
    blot(s, (884, 272), 17, drops=6)
    keep(s, 'road_roll')

def watch(s, c, ang, r=74):
    t = turned(c, ang); q = lambda *p: t(*p); v = across(s, c, ang) / 34
    for sg in (-1, 1):  # the strap, worn pale where it bends
        L = 168 if sg < 0 else 186; st = q((sg * 52, -33), (sg * 96, -27), (sg * L, -23), (sg * (L + 9), 0), (sg * L, 23), (sg * 96, 27), (sg * 52, 33))
        on_paper(s, [st], 18); s.paint(s.mask(st), (.66, .40, .25), np.clip(.35 + v * .35, 0, 1), .05); s.line(st, 4.4, close=True)
        s.line(q((sg * 62, -23), (sg * 100, -19), (sg * (L - 8), -16)), 2.2, (.93, .80, .62), a=.85, dry=.4); s.line(q((sg * 62, 23), (sg * 100, 19), (sg * (L - 8), 16)), 2.2, (.93, .80, .62), a=.85, dry=.4)
        if sg > 0:
            for x in (112, 132, 152): h = ring(q((x, 0))[0], 4.2, n=18); s.paint(s.mask(h), (.2, .13, .1), .8, .3)
        else:
            b = q((-166, -30), (-192, -30), (-192, 30), (-166, 30)); s.line(b, 6.5, (.62, .64, .68), close=True); s.line(b, 2, close=True); s.line(q((-190, 0), (-160, 0)), 4.4, (.62, .64, .68)); s.line(q((-190, 0), (-160, 0)), 1.6)
    o = ring(c, r); on_paper(s, [o], 30, .17); to = ((s.xx - c[0]) * LIGHT[0] + (s.yy - c[1]) * LIGHT[1]) / r
    cr = turned(c, ang - math.pi / 2)((r - 2, -10), (r + 15, -10), (r + 15, 10), (r - 2, 10)); s.paint(s.mask(cr), (.78, .68, .42), .3); s.line(cr, 3.2, close=True)
    s.paint(s.mask(o), (.84, .72, .42), np.clip(.2 + to * .5, 0, 1)); s.line(o, 5)
    d = ring(c, r * .82); s.paint(s.mask(d), (.97, .96, .92), np.clip(.2 - to * .34, 0, .42)); s.line(d, 3.2)
    for k in range(12):
        a = ang + k * math.tau / 12; e = .60 if k % 3 == 0 else .68
        s.line([(c[0] + math.cos(a) * r * e, c[1] + math.sin(a) * r * e), (c[0] + math.cos(a) * r * .75, c[1] + math.sin(a) * r * .75)], 6 if k % 3 == 0 else 3.4, dry=0)
    for a, l, w in [(ang - 1.83, .40, 6.4), (ang - 1.66, .60, 4.6)]: s.line([(c[0] - math.cos(a) * r * .1, c[1] - math.sin(a) * r * .1), (c[0] + math.cos(a) * r * l, c[1] + math.sin(a) * r * l)], w, dry=0)
    a = ang + .5; s.line([(c[0] - math.cos(a) * r * .18, c[1] - math.sin(a) * r * .18), (c[0] + math.cos(a) * r * .64, c[1] + math.sin(a) * r * .64)], 2.2, (.80, .22, .18), dry=0)
    s.paint(s.mask(ring(c, 5.5, n=18)), (.2, .2, .25), .8, .3); s.line(ring(c, r * .72, a0=3.6, a1=4.5), 5, (1, 1, 1), a=.9, dry=.1)

def time_():
    """The pen, the road half drawn, and the watch that says it's late."""
    s = Art(W, H, hatch=.5)
    path = [(x, 250 + 30 * math.sin((x - 30) * .0135) - (x - 30) * .05) for x in range(24, 628, 8)]; road_on(s, path, 22, 4.8)
    for x, y, f in [(96, 208, tree), (126, 212, house), (330, 322, house), (368, 318, tree), (512, 170, tree)]: f(s, x, y, 1.15)
    pen(s, (352, 92), .075, .94); watch(s, (800, 176), .95)
    blot(s, (640, 300), 18, drops=6)
    keep(s, 'road_watch')

def book():
    """A sketchbook the road runs out of, over its edge; a page torn out and thrown away."""
    s = Art(W, H, hatch=.5); c = (262, 176); ang = -.06
    t = turned(c, ang); q = lambda *p: t(*p)
    back = q((-206, -136), (214, -136), (214, 142), (-206, 142)); on_paper(s, [back], 26, .17); s.paint(s.mask(back), (.36, .50, .62), .4); s.line(back, 4.6, close=True)
    for k in (2, 1, 0): pg = q((-198 + k * 2, -140 + k * 3), (202 + k * 4, -138 + k * 3), (200 + k * 4, 130 + k * 4), (-200 + k * 2, 132 + k * 4)); s.paint(s.mask(pg), (.97, .95, .90), .12); s.line(pg, 2.6 if k else 4, close=True)
    for k in range(13):  # its wire
        x = -182 + k * 29.5; h = ring(q((x, -118))[0], 4, n=16); s.paint(s.mask(h), (.25, .25, .3), .7, .2); s.line(q((x, -118), (x - 5, -138), (x + 2, -153), (x + 9, -140), (x + 6, -126)), 3.6, (.42, .44, .50), dry=.05)
    inside = [q((-170 + k * 8, 58 - 46 * math.sin(k * .115) - k * 1.0))[0] for k in range(46)]; last = np.array(inside[-1])
    out = [(last[0] + k * 8, last[1] + 34 * math.sin(k * .1) + k * .9) for k in range(1, 50)]; road_on(s, inside + out, 20, 4.6)
    for x, y, f in [(-150, -24, tree), (-118, -26, house), (-22, 84, house), (14, 88, tree), (60, -44, tree), (92, -48, house), (128, -50, tree)]: p = q((x, y))[0]; f(s, p[0], p[1], 1.15)
    pen(s, (706, 92), .13, .84)
    b = (846, 262); ball = [(b[0] + math.cos(v) * 52 * (1 + .1 * math.sin(v * 5) + .06 * math.sin(v * 9 + 1)), b[1] + math.sin(v) * 46 * (1 + .1 * math.sin(v * 4 + 2))) for v in [k * math.tau / 22 for k in range(22)]]
    on_paper(s, [ball], 26, .16); to = ((s.xx - b[0]) * LIGHT[0] + (s.yy - b[1]) * LIGHT[1]) / 50; s.paint(s.mask(ball), (.96, .94, .89), np.clip(.22 + to * .5, 0, .9)); s.line(ball, 4.4, close=True)
    for f in [[(-36, -18), (-8, -6), (6, -34)], [(-8, -6), (-18, 22), (-40, 14)], [(-18, 22), (10, 38)], [(-8, -6), (26, 8), (48, -8)], [(26, 8), (18, 34)], [(6, -34), (26, 8)]]: s.line([(b[0] + x, b[1] + y) for x, y in f], 2.6, a=.8)
    keep(s, 'road_book')

roll(); time_(); book()
