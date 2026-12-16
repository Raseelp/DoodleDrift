"""What each map was drawn with, lying on the choose-a-map page (scripts/home_menu.gd): with the brush, the washes and the
hatching of tools/desk_art.py. Makes kit_open_road.png (a pen), kit_city.png (a pen, a brush, two pots nearly empty) and
kit_mall.png (a paint box, its brush, the water). Run from the project's folder: python tools/map_kit_art.py [folder]"""
import sys
src = open('tools/desk_art.py', encoding='utf8').read()
exec(src[:src.index('\ndesk(); crease(); cup()')])
rnd.seed(11)
OUT = sys.argv[1] if len(sys.argv) > 1 else 'art/menu'
W, H = 980, 350

def keep(s, name):
    rgba = np.dstack([s.col, s.a]); rgba[..., :3] = np.where(s.a[..., None] > .004, rgba[..., :3], INK)
    Image.fromarray((np.clip(rgba, 0, 1) * 255).astype('uint8')).save('%s/kit_%s.png' % (OUT, name))

def on_paper(s, polys, d, a=.13):  # (the page is light: a lighter shadow than the desk's)
    s.shadow(polys, d, a, .72)

def across(s, c, ang):
    """How far each point lies across a thing turned by ang (for the light down its length)."""
    return -(s.xx - c[0]) * math.sin(ang) + (s.yy - c[1]) * math.cos(ang)

def pen(s, c, ang, k=1.0):
    """An old pen, its end chewed: a clear barrel with the ink showing in it, a blue plug, the cap gone."""
    t = turned(c, ang); q = lambda *p: t(*[(x * k, y * k) for x, y in p])
    v = across(s, c, ang) / (19 * k)
    all_ = q((-300, -17), (190, -17), (262, -6), (292, 0), (262, 6), (190, 17), (-300, 17))
    on_paper(s, [all_], 20 * k)
    chew = q((-300, -13), (-318, -17), (-331, -9), (-338, -13), (-347, -4), (-343, 6), (-350, 12), (-335, 14), (-326, 9), (-312, 16), (-300, 13))
    s.paint(s.mask(chew), (.24, .36, .66), np.clip(.35 + v * .4, 0, 1)); s.line(chew, 4.6 * k, close=True)
    for x, y, r in [(-318, -4, 5), (-331, 4, 4), (-311, 5, 3.5)]:  # teeth were here
        s.line(ring(q((x, y))[0], r * k, a0=.4, a1=4.4), 2.6 * k, a=.75, dry=0)
    barrel = q((-300, -17), (190, -17), (190, 17), (-300, 17))
    s.paint(s.mask(barrel), (.86, .89, .92), np.clip(.1 + v * .45, 0, .8))
    s.paint(s.mask(q((-110, -5), (196, -5), (196, 5), (-110, 5))), (.17, .22, .42), .35, .2)  # the ink left in it
    s.line(q((-292, -5), (196, -5)), 1.8 * k, a=.6); s.line(q((-292, 5), (196, 5)), 1.8 * k, a=.6); s.line(q((-110, -5), (-110, 5)), 2.6 * k)
    s.line(q((-270, -11), (120, -11)), 4 * k, (1, 1, 1), a=.85)
    s.line(q((-300, -17), (190, -17)), 4.6 * k); s.line(q((-300, 17), (190, 17)), 4.2 * k); s.line(q((-300, -17), (-300, 17)), 3.4 * k)
    for x in (-214, -206):  # a crack, mended with tape
        s.line(q((x, -17), (x + 9, 2), (x - 2, 17)), 1.8 * k, a=.7)
    tape = q((-236, -20), (-184, -19), (-186, 20), (-238, 19)); s.paint(s.mask(tape), (.93, .86, .66), .12); s.line(tape, 2 * k, close=True, a=.6)
    nose = q((190, -17), (262, -7), (262, 7), (190, 17)); s.paint(s.mask(nose), (.80, .66, .36), np.clip(.3 + v * .6, 0, 1)); s.line(nose, 4 * k, close=True)
    s.line(q((214, -13), (216, 13)), 2 * k); s.line(q((238, -10), (239, 10)), 1.8 * k)
    s.line(q((262, 0), (291, 0)), 5 * k)
    return q((292, 0))[0]

def brush(s, c, ang, k=1.0, wood=(.36, .55, .48), tip=(.30, .42, .70), wet=True):
    t = turned(c, ang); q = lambda *p: t(*[(x * k, y * k) for x, y in p]); v = across(s, c, ang) / (13 * k)
    on_paper(s, [q((-330, -4), (60, -13), (170, -11), (262, 0), (170, 11), (60, 13), (-330, 4))], 20 * k)
    han = q((-330, -4), (-120, -8), (40, -13), (104, -10), (104, 10), (40, 13), (-120, 8), (-330, 4))
    s.paint(s.mask(han), wood, np.clip(.22 + v * .4, 0, 1)); s.line(han, 4 * k, close=True)
    s.line(q((-290, -2), (40, -6)), 3 * k, (1, 1, .95), a=.75)
    for x in (-322, -300, -250): s.line(q((x, -4), (x + 6, 3)), 3 * k, (.86, .73, .52), a=.8)  # the paint worn off the wood
    fe = q((104, -11), (170, -12), (170, 12), (104, 11)); s.paint(s.mask(fe), (.80, .80, .78), np.clip(.2 + v * .5, 0, 1)); s.line(fe, 3.6 * k, close=True)
    for x in (116, 124, 160): s.line(q((x, -11), (x + 1, 11)), 2 * k)
    hair = q((168, -12), (206, -18), (262, 1), (206, 17), (168, 12)); s.paint(s.mask(hair), (.42, .30, .22), .45)
    s.paint(s.mask(q((204, -17), (262, 1), (204, 16), (212, 0))), tip, .3, .2); s.line(hair, 3.8 * k, close=True)
    for y in (-6, 1, 7): s.line(q((176, y), (226, y * .7), (250, 1)), 1.8 * k, a=.7)
    return q((262, 1))[0]

def blot(s, c, r, col=(.15, .17, .30), drops=5):
    b = [(c[0] + math.cos(v) * r * g, c[1] + math.sin(v) * r * .88 * g) for v in [k * math.tau / 60 for k in range(60)] for g in [1 + .07 * math.sin(3 * v + 1) + .06 * math.sin(7 * v)]]; s.paint(s.mask(b), col, .75, .3); s.line(b, 2.4, col, close=True, a=.8)
    s.line(ring((c[0] - r * .1, c[1] - r * .1), r * .55, a0=3.3, a1=4.7), max(2, r * .12), (.82, .86, 1), a=.75, dry=0)
    for k in range(drops):
        v, far = rnd.uniform(0, math.tau), r * rnd.uniform(1.35, 2.5); e = r * rnd.uniform(.07, .2)
        s.paint(s.mask(ring((c[0] + math.cos(v) * far, c[1] + math.sin(v) * far * .8), e, n=24, wob=.03)), col, .8, .4)

def swipe(s, a, b, col, wide, dry=.75, alpha=.62):
    """One stroke of a brush on the paper, its hairs parting as it runs dry."""
    n = int(wide / 4.2); d = np.array(b, float) - np.array(a, float); o = np.array([-d[1], d[0]]) / np.hypot(*d)
    bend = rnd.uniform(-.06, .06) * np.hypot(*d)
    for k in range(n):
        e = (k / (n - 1) - .5) * wide; t0 = rnd.uniform(0, .05); t1 = rnd.uniform(1 - dry, 1.0) if rnd.random() < .8 else 1.0
        pts = [tuple(np.array(a) + d * (t0 + (t1 - t0) * j / 8) + o * (e + bend * math.sin(math.pi * j / 8))) for j in range(9)]
        s.line(pts, rnd.uniform(3.4, 6.4), col, a=alpha * rnd.uniform(.65, 1), wob=.3, dry=.75)

def pot(s, c, r, col, left):
    """A small round pot from above, nearly used up: a rim of paint round its wall, its white bottom scraped clean."""
    o = ring(c, r); on_paper(s, [o], 26)
    rad = np.hypot(s.xx - c[0], s.yy - c[1]); to = ((s.xx - c[0]) * LIGHT[0] + (s.yy - c[1]) * LIGHT[1]) / r
    s.paint(s.mask(o), (.90, .89, .85), np.clip(.15 + to * .35, 0, 1)); s.line(o, 5)
    inn = ring(c, r * .8); s.paint(s.mask(inn), col, np.clip(.45 - to * .45, 0, 1), .15); s.line(inn, 3.2)
    low = ring((c[0] + 3, c[1] + 2), r * .62, wob=.02); s.paint(s.mask(low), (.95, .94, .90), np.clip(.32 - to * .4, 0, .7)); s.line(low, 1.8, a=.5)
    for v, a, b in left:  # what is left of it, scraped into a corner
        p = ring((c[0] + math.cos(v) * r * .34, c[1] + math.sin(v) * r * .34), r * a, r * b, 44, .08); s.paint(s.mask(p), col, .25, .3); s.line(p, 1.8, tuple(np.array(col) * .55), a=.7)
    for k in range(5):
        v = rnd.uniform(0, math.tau); s.line([(c[0] + math.cos(v) * r * .12, c[1] + math.sin(v) * r * .12), (c[0] + math.cos(v + .35) * r * .55, c[1] + math.sin(v + .35) * r * .55)], 2.4, col, a=.55, dry=.5)
    v = rnd.uniform(.6, 1.4); p = [(c[0] + math.cos(v + e) * r * g, c[1] + math.sin(v + e) * r * g) for e, g in [(-.12, .98), (.1, .98), (.07, 1.16), (0, 1.28), (-.07, 1.14)]]
    s.paint(s.mask(p), col, .3, .2); s.line(p, 2, close=True, a=.8)  # a drip over its edge

# ---------------------------------------------------------------- the three
def open_road():
    s = Art(W, H, hatch=.5)
    end = pen(s, (560, 150), .10, 1.08)
    # the last of the road it drew, running out under its point
    for off in (-13, 13):
        pts = [(end[0] + 8 - k * 9.0 + 0, end[1] + 22 + off + 46 * math.sin(k * .085) * (k / 78) + k * .25) for k in range(0, 76)]
        s.line(pts, 4.4, a=.88)
    for k in range(8, 72, 9):
        p = lambda j: (end[0] + 8 - j * 9.0, end[1] + 22 + 46 * math.sin(j * .085) * (j / 78) + j * .25)
        s.line([p(k), p(k + 4)], 3.4, a=.75)
    blot(s, (84, 208), 25, drops=7)
    keep(s, 'open_road')

def city():
    s = Art(W, H, hatch=.5)
    swipe(s, (520, 268), (842, 246), (.62, .47, .70), 40); swipe(s, (566, 300), (742, 292), (.90, .62, .48), 22, .85)
    pen(s, (330, 74), -.06, .86)
    brush(s, (345, 190), .10, .95, (.74, .34, .28), (.62, .47, .70))
    pot(s, (718, 118), 84, (.56, .42, .68), [(2.4, .26, .18)])
    pot(s, (868, 204), 62, (.90, .56, .40), [(.5, .24, .15), (3.6, .1, .08)])
    keep(s, 'city')

def mall():
    s = Art(W, H, hatch=.5); ang = -.035; c = (372, 160)
    t = turned(c, ang); q = lambda *p: t(*p)
    r = lambda x, y, a, b: q((x, y), (x + a, y), (x + a, y + b), (x, y + b))
    # what it came in: a ribbon, and a scrap of its paper
    scrap = turned((838, 66), .3)((-74, -40), (-30, -47), (8, -38), (62, -44), (74, 6), (58, 30), (20, 24), (-18, 40), (-66, 26), (-58, -4))
    on_paper(s, [scrap], 10); s.paint(s.mask(scrap), (.95, .76, .34), .12)
    for k in range(7):
        p = turned((838, 66), .3)((-52 + (k % 4) * 34, -22 + (k // 4) * 30))[0]; s.paint(s.mask(ring(p, 8, n=16)), (.84, .30, .28), .1, .2)
    s.line(scrap, 3.2, close=True, a=.85)
    box = r(-330, -112, 660, 224); on_paper(s, [box], 26, .16)
    s.paint(s.mask(box), (.20, .22, .28), .3, .3); s.line(box, 5.4, close=True)
    inn = r(-317, -99, 634, 198); s.paint(s.mask(inn), (.95, .94, .91), .12); s.line(inn, 3, close=True)
    cols = [(.86, .26, .20), (.95, .55, .18), (.97, .79, .24), (.50, .70, .30), (.22, .50, .36), (.30, .60, .80), (.22, .34, .66), (.52, .34, .62), (.88, .50, .58), (.56, .36, .22), (.80, .62, .40), (.22, .22, .28)]
    for k, col in enumerate(cols):
        x, y = -304 + (k % 6) * 62, -86 + (k // 6) * 88; pan = r(x, y, 54, 78); mid = q((x + 27, y + 39))[0]
        lx = ((s.xx - mid[0]) * LIGHT[0] + (s.yy - mid[1]) * LIGHT[1]) / 34
        s.paint(s.mask(pan), col, np.clip(.4 - lx * .4, 0, 1), .12)
        # used: a hollow worn into each, down to the white tin in the ones that went first
        hol = ring(mid, rnd.uniform(15, 20), rnd.uniform(22, 29), 30, .08); deep = k in (2, 5, 8, 3)
        s.paint(s.mask(hol), col, np.clip(.8 - lx * .5, 0, 1), .25); s.line(hol, 2, tuple(np.array(col) * .5), a=.75)
        if deep:
            bare = ring((mid[0] + rnd.uniform(-3, 3), mid[1] + 4), 9, 13, 30, .07); s.paint(s.mask(bare), (.96, .95, .92), .1); s.line(bare, 1.6, a=.6)
        s.line(pan, 3.2, close=True)
        if k % 3 == 0:  # paint carried over its edge
            p = q((x + 50, y + 70))[0]; s.paint(s.mask(ring(p, 9, 6, 18, .2)), col, .1, .1)
    for k, (cx, col) in enumerate([(112, (.46, .62, .80)), (206, (.84, .52, .40)), (292, (.50, .62, .40))]):  # the wells of its lid, muddy with mixing
        m = q((cx, 0))[0]; o = ring(m, 41 if k < 2 else 30, 78, wob=.01)
        lx = ((s.xx - m[0]) * LIGHT[0] + (s.yy - m[1]) * LIGHT[1]) / 60
        s.paint(s.mask(o), (.93, .92, .89), np.clip(.4 - lx * .45, 0, .8))
        for j in range(3):
            g = ring((m[0] + rnd.uniform(-9, 9), m[1] - 34 + j * 32), rnd.uniform(15, 25) if k < 2 else 15, rnd.uniform(17, 27), 44, .06); tint = tuple(np.clip(np.array(col) + np.array([rnd.uniform(-.16, .14) for _ in 'abc']), 0, 1))
            s.paint(s.mask(g), tint, .02, .05); s.line(g, 1.6, tuple(np.array(tint) * .6), a=.6)
        s.line(o, 3)
    g = (815, 214); o = ring(g, 92); on_paper(s, [o], 34, .15)  # the water, gone cloudy
    to = ((s.xx - g[0]) * LIGHT[0] + (s.yy - g[1]) * LIGHT[1]) / 92
    s.paint(s.mask(o), (.84, .91, .94), np.clip(.1 + to * .3, 0, 1)); s.line(o, 4.8)
    wat = ring((g[0] + 2, g[1] + 2), 77, wob=.012); s.paint(s.mask(wat), (.62, .64, .70), np.clip(.35 - to * .35, 0, 1), .05)
    for k, (col, v) in enumerate([((.50, .60, .80), .4), ((.80, .52, .50), 2.3), ((.54, .64, .44), 4.2)]):  # colours still turning in it
        for j in range(3):
            s.line(ring((g[0] + 2, g[1] + 2), 60 - j * 15 - k * 3, a0=v + j * .7, a1=v + j * .7 + 1.5), 9 - j * 2, col, a=.5, dry=.4)
    s.line(wat, 2.8); s.line(ring(g, 85, a0=3.5, a1=4.7), 4.6, (1, 1, 1), a=.9, dry=.1)
    brush(s, (588, 226), -.27, .84, (.30, .46, .66), (.30, .55, .78))
    for p, rr, col in [((676, 40), 9, (.30, .55, .78)), ((700, 60), 5, (.30, .55, .78)), ((30, 296), 8, (.86, .26, .20)), ((52, 308), 4, (.86, .26, .20)), ((690, 300), 7, (.50, .70, .30))]:
        d = ring(p, rr, rr * .85, 30, .04); s.paint(s.mask(d), col, .1, .2); s.line(d, 1.8, tuple(np.array(col) * .6), a=.7, dry=0)
    keep(s, 'mall')

open_road(); city(); mall()
