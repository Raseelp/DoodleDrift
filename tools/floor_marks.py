"""Draws the garage's floor marks (cars/floor_marks.png): rubber laid by drifting on a car park floor,
seen from straight above. 1024 px across 16 m (64 px a metre), the car standing in the middle.

Each mark is a pair of tyre tracks (the rear tyres, 1.5 m apart) following a path: donuts round a
point, a figure of eight, a slide in. A track is not a line: it's a band of rubber about 22 cm wide,
darker at its edges where the tyre's shoulders scrub, streaked along its length by the tread, broken
where the tyre skipped, and fading in and out where the slide began and ended. Old marks lie under
newer ones, paler. Only alpha matters (the colour is set in the game).
"""
import math
import random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

PX = 4096  # (drawn at 4x, then scaled down to 2048: smooth edges)
OUT_PX = 2048
M = PX / 16.0  # pixels a metre
random.seed(11)


def to_px(x, y):
    return (PX / 2 + x * M, PX / 2 + y * M)


def track(layer, path, strength):
    """one tyre's mark along `path` (metres), laid into `layer` (an L image, rubber = white)"""
    d = ImageDraw.Draw(layer)
    w = 0.22 * M
    n = len(path)
    streaks = [(random.uniform(-0.5, 0.5), random.uniform(0.25, 1.0), random.uniform(0.6, 1.6)) for _ in range(9)]
    skip = 0
    for i in range(1, n):
        u = i / (n - 1)
        fade = min(1.0, u / 0.12) * min(1.0, (1.0 - u) / 0.2)  # the slide starts and dies away
        if skip > 0:
            skip -= 1
            continue
        if random.random() < 0.004:
            skip = random.randint(2, 7)  # the tyre skipped
        (x0, y0), (x1, y1) = path[i - 1], path[i]
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy) or 1e-6
        nx, ny = -dy / L, dx / L
        a0 = to_px(x0, y0)
        a1 = to_px(x1, y1)
        base = strength * fade * random.uniform(0.75, 1.0)
        # the band
        quad = [(a0[0] + nx * w / 2, a0[1] + ny * w / 2), (a1[0] + nx * w / 2, a1[1] + ny * w / 2),
                (a1[0] - nx * w / 2, a1[1] - ny * w / 2), (a0[0] - nx * w / 2, a0[1] - ny * w / 2)]
        d.polygon(quad, fill=int(70 * base))
        # the tread's streaks along it, and the shoulders darker
        for off, al, wid in streaks:
            o = off * w
            d.line([(a0[0] + nx * o, a0[1] + ny * o), (a1[0] + nx * o, a1[1] + ny * o)], fill=int(255 * base * al * 0.55), width=max(1, int(wid * PX / 1024)))
        for side in (-0.47, 0.47):
            o = side * w
            d.line([(a0[0] + nx * o, a0[1] + ny * o), (a1[0] + nx * o, a1[1] + ny * o)], fill=int(255 * base * 0.75), width=int(2 * PX / 1024))


def pair(layer, centre_path, strength, half=0.75):
    """both rear tyres: tracks either side of the car's path"""
    left, right = [], []
    for i in range(len(centre_path)):
        a = centre_path[max(0, i - 1)]
        b = centre_path[min(len(centre_path) - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1e-6
        nx, ny = -dy / L, dx / L
        x, y = centre_path[i]
        left.append((x + nx * half, y + ny * half))
        right.append((x - nx * half, y - ny * half))
    track(layer, left, strength)
    track(layer, right, strength * random.uniform(0.8, 1.0))


def donut(cx, cy, r, a0, laps, wobble=0.25):
    pts = []
    n = int(260 * laps)
    for i in range(n):
        a = a0 + math.tau * laps * i / n
        rr = r + math.sin(a * 2.3 + cx) * wobble + random.uniform(-0.02, 0.02)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.95))
    return pts


def eight(cx, cy, r, a0):
    pts = []
    for i in range(520):
        t = math.tau * i / 520
        pts.append((cx + math.sin(t) * r * 1.9, cy + math.sin(t) * math.cos(t) * r * 1.6))
    return pts


def entry(x0, y0, x1, y1, bend):
    pts = []
    for i in range(160):
        u = i / 159
        x = x0 + (x1 - x0) * u + math.sin(u * math.pi) * bend
        y = y0 + (y1 - y0) * u + math.sin(u * math.pi) * bend * 0.4
        pts.append((x, y))
    return pts


old = Image.new('L', (PX, PX), 0)
new = Image.new('L', (PX, PX), 0)
for _ in range(5):  # old marks, worn pale
    pair(old, donut(random.uniform(-4, 4), random.uniform(-4, 4), random.uniform(2.6, 3.8), random.uniform(0, 6), random.uniform(0.6, 1.3)), 0.5)
pair(old, eight(0.5, -0.5, 2.4, 0), 0.45)
pair(new, donut(-2.2, 1.2, 3.1, 0.4, 1.7), 0.9)  # fresh: donuts, a slide in
pair(new, donut(2.6, -1.6, 2.9, 2.0, 1.2), 0.8)
pair(new, entry(-7.5, 5.5, -2.0, 2.4, 1.2), 0.75)
pair(new, entry(7.0, -6.5, 3.0, -3.0, -1.0), 0.6)
old = old.filter(ImageFilter.GaussianBlur(PX / 1024 * 1.6))
new = new.filter(ImageFilter.GaussianBlur(PX / 1024 * 0.8))
grain = Image.effect_noise((PX, PX), 60).filter(ImageFilter.GaussianBlur(1.5)).point(lambda v: 150 + (v - 128) // 2)  # the floor's grain breaks the rubber up
a = ImageChops.lighter(ImageChops.multiply(old, Image.new('L', (PX, PX), 120)), new)
a = ImageChops.multiply(a, grain.point(lambda v: min(255, v + 60)))
# fade towards the edges of the patch (it never ends in a line)
edge = Image.new('L', (PX, PX), 0)
ImageDraw.Draw(edge).ellipse([PX * 0.06, PX * 0.06, PX * 0.94, PX * 0.94], fill=255)
edge = edge.filter(ImageFilter.GaussianBlur(PX * 0.09))
a = ImageChops.multiply(a, edge).point(lambda v: min(255, int(v * 1.8)))
img = Image.new('LA', (PX, PX), 0)
img.putalpha(a)
img = img.resize((OUT_PX, OUT_PX), Image.LANCZOS)
img.save(__file__.replace('tools\\floor_marks.py', 'cars\\floor_marks.png').replace('tools/floor_marks.py', 'cars/floor_marks.png'))
print('ok')
