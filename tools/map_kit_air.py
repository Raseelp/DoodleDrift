"""What the airport was drawn with, for the choose-a-map page: a boarding pass with a plane drawn on it, a blue pen, a red one and
a yellow marker. Makes art/menu/kit_airport.png with map_kit_art.py's hands. Run from the project's folder."""
import sys
kit = open('tools/map_kit_art.py', encoding='utf8').read()
exec(kit[:kit.rindex('\nopen_road(); city(); mall()')])
BLUE, RED, YEL = (.16, .27, .66), (.80, .18, .18), (.98, .80, .16)

def biro(s, c, ang, k, col):
    """A plain pen with its cap on the other end."""
    t = turned(c, ang); q = lambda *p: t(*[(x * k, y * k) for x, y in p]); v = across(s, c, ang) / (16 * k)
    on_paper(s, [q((-250, -15), (180, -15), (240, 0), (180, 15), (-250, 15))], 18 * k)
    body = q((-250, -13), (180, -13), (180, 13), (-250, 13)); s.paint(s.mask(body), (.93, .94, .96), np.clip(.1 + v * .45, 0, .8)); s.line(body, 4 * k, close=True)
    s.line(q((-110, 0), (178, 0)), 6 * k, col, a=.9); s.line(q((-100, -7), (170, -7)), 3 * k, (1, 1, 1), a=.9)
    cap = q((-262, -16), (-120, -16), (-120, 16), (-262, 16)); s.paint(s.mask(cap), col, np.clip(.3 + v * .5, 0, 1)); s.line(cap, 4 * k, close=True)
    clip = q((-256, -21), (-140, -21), (-136, -15), (-256, -15)); s.paint(s.mask(clip), col, .5); s.line(clip, 2.6 * k, close=True)
    nose = q((180, -13), (226, -4), (226, 4), (180, 13)); s.paint(s.mask(nose), col, np.clip(.3 + v * .5, 0, 1)); s.line(nose, 3.6 * k, close=True)
    s.line(q((226, 0), (242, 0)), 4 * k)

def marker(s, c, ang, k):
    t = turned(c, ang); q = lambda *p: t(*[(x * k, y * k) for x, y in p]); v = across(s, c, ang) / (30 * k)
    on_paper(s, [q((-170, -30), (150, -30), (200, -8), (200, 8), (150, 30), (-170, 30))], 24 * k)
    body = q((-170, -28), (110, -28), (110, 28), (-170, 28)); s.paint(s.mask(body), YEL, np.clip(.15 + v * .5, 0, 1)); s.line(body, 4.6 * k, close=True)
    lab = q((-120, -28), (40, -28), (40, 28), (-120, 28)); s.paint(s.mask(lab), (.97, .97, .95), np.clip(.1 + v * .4, 0, .8)); s.line(lab, 2.4 * k, close=True)
    s.line(q((-96, -8), (10, -8)), 5 * k, BLUE, a=.8); s.line(q((-96, 8), (-20, 8)), 3.4 * k, a=.7)
    neck = q((110, -22), (158, -16), (158, 16), (110, 22)); s.paint(s.mask(neck), (.26, .28, .34), np.clip(.3 + v * .5, 0, 1)); s.line(neck, 4 * k, close=True)
    tip = q((158, -11), (194, -11), (182, 11), (158, 11)); s.paint(s.mask(tip), YEL, .25, .2); s.line(tip, 3.2 * k, close=True)
    s.line(q((-160, -18), (100, -18)), 4 * k, (1, 1, 1), a=.75)

s = Art(W, H, hatch=.5)
ang = -.05; t = turned((330, 172), ang); q = lambda *p: t(*p); r = lambda x, y, a, b: q((x, y), (x + a, y), (x + a, y + b), (x, y + b))
swipe(s, (640, 300), (880, 286), YEL, 38, .6, .7)
card = r(-300, -122, 600, 244); on_paper(s, [card], 14, .15); s.paint(s.mask(card), (.985, .985, .975), .05)
s.paint(s.mask(r(-300, -122, 600, 46)), BLUE, .1, .1); s.line(card, 4.6, close=True); s.line(q((-300, -76), (300, -76)), 2.6)
for k in range(16): s.line(q((148, -70 + k * 12), (148, -64 + k * 12)), 2.4, a=.7)  # where it is torn off
for x0, wide in ((-278, (150, 96)), (166, (104, 70))): 
    s.line(q((x0, -100), (x0 + wide[0], -100)), 9, (1, 1, 1), a=.95, dry=0)
for y, a, b in ((-52, 60, 46), (-18, 44, 70), (16, 80, 34)):  # what is printed on it
    s.line(q((-278, y), (-278 + a, y)), 2.6, a=.55); s.line(q((-278, y + 13), (-278 + a * .7 + b, y + 13)), 5.4, a=.85)
for k in range(3): s.line(q((168, -50 + k * 30), (168 + 60 + k * 14, -50 + k * 30)), 5 - k, a=.75)
x = -278
while x < -110:  # its bars
    w = rnd.choice([2.4, 4.2, 6.4]); s.line(q((x, 58), (x, 106)), w, dry=0); x += w + rnd.uniform(3.4, 6)
x = 170
while x < 280:
    w = rnd.choice([2.4, 4.2]); s.line(q((x, 58), (x, 106)), w, dry=0); x += w + rnd.uniform(3.4, 6)
# the plane drawn over it while waiting
p = turned((20, 0), 0); m = turned(q((18, 24))[0], -.42)
hull = m((118, 0), (104, -12), (70, -16), (-84, -13), (-112, -4), (-112, 4), (-84, 13), (70, 16), (104, 12))
w1 = m((34, -15), (-34, -92), (-56, -92), (-14, -15)); w2 = m((34, 15), (-34, 92), (-56, 92), (-14, 15))
t1 = m((-82, -12), (-112, -42), (-126, -42), (-106, -6)); t2 = m((-82, 12), (-112, 42), (-126, 42), (-106, 6))
for poly in (w1, w2): s.paint(s.mask(poly), (.62, .72, .95), .1, .1); s.line(poly, 3.4, BLUE, close=True)
for poly in (t1, t2): s.paint(s.mask(poly), RED, .1, .1); s.line(poly, 3.2, BLUE, close=True)
s.paint(s.mask(hull), (1, 1, 1), .03); s.line(hull, 3.8, BLUE, close=True); s.line(m((-96, 0), (-60, 0)), 7, RED)
for k in range(8): s.line(m((60 - k * 15, -3), (60 - k * 15, 3)), 3.6, BLUE, dry=0)
for e in (-7, 0, 7): s.line(m((-134, e * 2.4), (-168 - abs(e) * 2, e * 3)), 2.8, YEL if e else BLUE, a=.9)
biro(s, (770, 66), .16, .74, BLUE); biro(s, (800, 138), -.12, .74, RED); marker(s, (782, 226), .06, .82)
for c_, rr, col in (((640, 34), 6, BLUE), ((654, 46), 3.5, BLUE), ((624, 330), 6, RED)):
    d = ring(c_, rr, rr * .85, 24, .05); s.paint(s.mask(d), col, .1, .2)
keep(s, 'airport')
