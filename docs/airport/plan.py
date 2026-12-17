"""Draws the airport's plan (docs/airport/plan.png) and says how long its lap is."""
import math, re
from PIL import Image, ImageDraw, ImageFont
K, X0, Y0 = 0.27, -1150, -1500
W, H = int(7100 * K), int(5150 * K) + 60
im = Image.new('RGB', (W * 2, H * 2), '#fbfaf5'); d = ImageDraw.Draw(im)
P = lambda x, y: ((x - X0) * K * 2, ((y - Y0) * K + 60) * 2)
F = lambda n: ImageFont.truetype('C:/Windows/Fonts/comic.ttf', n * 2)
PEN, MID, PALE, WASH, RED = '#24408e', '#8fa6d6', '#dfe7f6', '#eef2fa', '#d0342c'
def t(x, y, s, n=15, c=PEN): d.multiline_text(P(x, y), s, font=F(n), fill=c, anchor='mm', align='center')
def b(x0, y0, x1, y1, f=PALE, s='', n=15): d.rounded_rectangle((*P(x0, y0), *P(x1, y1)), 10, fill=f, outline=PEN, width=3); t((x0 + x1) / 2, (y0 + y1) / 2, s, n)
def poly(pts, f): d.polygon([P(*q) for q in pts], fill=f, outline=PEN, width=3)
def plane(x, y, ang, L, f='#ffffff'):
    u = (math.cos(ang), math.sin(ang)); v = (-u[1], u[0]); q = lambda a, s: (x + u[0] * a * L + v[0] * s * L, y + u[1] * a * L + v[1] * s * L)
    for s in (1, -1):
        poly([q(.12, .05 * s), q(-.14, .48 * s), q(-.22, .48 * s), q(-.1, .05 * s)], f); poly([q(-.38, .03 * s), q(-.46, .18 * s), q(-.5, .18 * s), q(-.47, .02 * s)], f)
    poly([q(.5, 0), q(.44, .045), q(-.35, .05), q(-.5, .012), q(-.5, -.012), q(-.35, -.05), q(.44, -.045)], f)
def runway(x0, x1, y, half, f):
    b(x0, y - half, x1, y + half, f)
    for x in range(int(x0) + 350, int(x1) - 300, 260): d.line([P(x, y), P(x + 130, y)], fill=PEN, width=5)
    for e in (x0 + 60, x1 - 200):
        for k in range(-4, 5):
            if k: d.line([P(e, y + k * half / 5), P(e + 140, y + k * half / 5)], fill=PEN, width=6)
t(X0 + 3550, Y0 - 100, 'The airport: one lap, start at the red arrow', 22)
b(-1080, -1430, 5880, 3580, WASH)
runway(-900, 4450, -800, 170, PALE); t(1500, -1060, 'the runway in use: planes land and take off here', 17)
plane(4020, -800, math.pi, 430); plane(5560, -800, math.pi, 520); t(5620, -440, 'landing planes\npass over you', 15, RED)
runway(-900, 4450, 250, 210, PALE)
t(700, -60, 'the closed runway: very wide and fast', 17)
b(1960, 60, 2620, 440, '#f6dcd8', 'dug up:\ndiggers, rollers, cones', 14)
plane(-690, 1130, math.pi / 2, 520); t(-690, 800, 'cargo plane', 14); b(-1000, 1560, -560, 2080, PALE, 'fuel\ntanks'); b(-160, 900, 280, 1370, PALE, 'cargo:\ncrates,\nforklifts'); b(3570, 80, 3890, 440, '#f6dcd8', 'fire crew\npractising', 13)
b(-1000, 2200, -560, 2680, PALE, 'fire\nstation'); b(80, 1640, 440, 2000, PALE, 'control\ntower')
b(700, 1960, 3900, 2430, PALE, 'the terminal', 22)
for px in (1400, 3180):
    b(px - 65, 980, px + 65, 1960, PALE)
    for y in (1150, 1660):
        plane(px - 290, y, 0, 400); plane(px + 290, y, math.pi, 400)
t(1400, 900, 'planes at their gates', 14); t(3180, 900, 'planes at their gates', 14)
b(3760, 620, 4330, 1060, PALE, 'hangars, one plane\nin pieces', 14); b(4810, 1200, 5060, 1560, PALE, 'small\nplanes', 13); plane(4000, 1560, -math.pi / 2, 560); t(4000, 1890, 'the jumbo', 14)
b(5430, 700, 5820, 1500, PALE, 'old planes\non the grass', 14); b(5430, 1700, 5820, 2600, PALE, 'the fence,\npeople\nwatching\nwith\ncameras', 14)
b(4150, 2060, 5000, 2560, PALE, 'rental cars'); b(3080, 2930, 3560, 3150, PALE, 'taxis', 14)
b(760, 3010, 2560, 3500, PALE, 'parking, buses, the train station'); b(3900, 2980, 5100, 3500, PALE, 'hotel with a pool'); b(-1000, 2880, 80, 3500, PALE, 'flight school,\nhelicopter')
R = [[600, 2700, 200], [600, 3290, 200], [210, 3290, 195], [210, 2240, 200], [-250, 2240, 200], [-250, 1480, 200], [400, 1480, 200], [400, 780, 200], [-250, 780, 200], [-250, 250, 400], [1790, 250, 300], [1790, 740, 240], [2100, 740, 200], [2100, 1760, 195], [2490, 1760, 195], [2490, 740, 200], [2800, 740, 240], [2800, 250, 300], [3460, 250, 200], [3460, -190, 200], [4000, -190, 200], [4000, 250, 200], [4780, 250, 330], [4780, -1200, 240], [5260, -1200, 240], [5260, -120, 190], [5660, -120, 190], [5660, 420, 190], [5260, 420, 190], [5260, 1060, 220], [4600, 1060, 220], [4600, 1700, 240], [5260, 1700, 260], [5260, 2720, 230], [3760, 2720, 200], [3760, 3290, 200], [2880, 3290, 200], [2880, 2700, 200]]
def soft(p):
    o = []
    for i in range(len(p)):
        a, c, e = p[i - 1], p[i], p[(i + 1) % len(p)]; r = c[2]
        def to(v):
            l = math.hypot(v[0] - c[0], v[1] - c[1]); k = min(r, l / 2) / l; return (c[0] + (v[0] - c[0]) * k, c[1] + (v[1] - c[1]) * k)
        s, f = to(a), to(e)
        for j in range(13):
            q = j / 12; o.append(((1 - q) ** 2 * s[0] + 2 * q * (1 - q) * c[0] + q * q * f[0], (1 - q) ** 2 * s[1] + 2 * q * (1 - q) * c[1] + q * q * f[1]))
    return o
LEN = lambda L: sum(math.dist(L[i - 1], L[i]) for i in range(len(L)))
L = soft(R); a = LEN(L)
m = re.search(r'const ROUTE := (\[.*?\]\])', open('scripts/mall_land.gd', encoding='utf8').read(), re.S); lot = LEN(soft(eval(m[1])))
print('airport', round(a), 'bends', len(R), '| parking lot', round(lot), '| about', round(89.5 * a / lot), 's')
d.line([P(*q) for q in L + L[:2]], fill='#ffffff', width=38, joint='curve'); d.line([P(*q) for q in L + L[:2]], fill=RED, width=13, joint='curve')
x, y = P(1500, 2700); d.polygon([(x + 22, y - 28), (x - 34, y), (x + 22, y + 28)], fill=RED); t(1500, 2840, 'start', 16, RED)
for n, (x, y) in enumerate([(1000, 2700), (-90, 1480), (700, 250), (2295, 1480), (3730, -190), (5030, -1010), (4730, 1390), (3320, 3290)], 1):
    x, y = P(x, y); d.ellipse((x - 26, y - 26, x + 26, y + 26), fill='#fff', outline=RED, width=5); d.text((x, y), str(n), font=F(16), fill=RED, anchor='mm')
im.resize((W, H), Image.LANCZOS).save('docs/airport/plan.png')
