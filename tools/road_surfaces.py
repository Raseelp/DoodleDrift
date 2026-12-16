"""The city lap's road surfaces (art/ink/road_*.png): ink and watercolour, see-through, 512 px along the road by 256 across,
tiling along it. Each also has a second half below with part of it missing, for where one surface goes over into the next."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
W, H, S = 512, 256, 3
INK = (44, 44, 54)
def wob(d, pts, w, a, rng, col=INK):
    out = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = max(2, int(np.hypot(x1 - x0, y1 - y0) / 14))
        for k in range(n):
            t = k / n; out.append(((x0 + (x1 - x0) * t + rng.normal() * .55) * S, (y0 + (y1 - y0) * t + rng.normal() * .55) * S))
    out.append((pts[-1][0] * S, pts[-1][1] * S)); d.line(out, fill=col + (int(a),), width=max(1, int(w * S)), joint='curve')
def cloud(rng, cells, amp):
    n = np.zeros((H, W))
    for c, w in cells:
        g = rng.normal(size=(c // 2 + 1, c)); g = np.hstack([g, g, g])
        n += w * np.asarray(Image.fromarray(g.astype('float32')).resize((W * 3, H), Image.BICUBIC))[:, W:2 * W]
    return np.clip(1 + n * amp, 0, 2)
def finish(im, rng, amp=.22):
    a = np.asarray(im.resize((W, H), Image.LANCZOS)).astype(float); a[..., 3] *= cloud(rng, ((6, 1), (14, .6), (40, .35)), amp); a = np.clip(a, 0, 255)
    return Image.fromarray(a.round().astype('uint8'), 'RGBA')
def each(seed, stones, join, amp=.2):
    """stones: list of (polygon, colour, alpha). Drawn three times along, so that it tiles."""
    halves = []
    for part in (1.0, .5):
        rng = np.random.default_rng(seed); im = Image.new('RGBA', (W * S, H * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im, 'RGBA')
        for poly, col, al in stones:
            cx = sum(p[0] for p in poly) / len(poly) % W; cy = sum(p[1] for p in poly) / len(poly)
            keep = part == 1.0 or .5 + .5 * np.sin(cx * 2 * np.pi / W * 3 + cy * .03) * np.cos(cy * .05 + cx * 2 * np.pi / W * 2) + rng.normal() * .22 > .52
            if not keep: continue
            for off in (-W, 0, W):
                q = [((x + off) * S, y * S) for x, y in poly]
                if max(p[0] for p in q) < 0 or min(p[0] for p in q) > W * S: continue
                d.polygon(q, fill=col + (al,)); r2 = np.random.default_rng(int(abs(cx * 7 + cy * 131))); wob(d, [(x / S, y / S) for x, y in q + q[:1]], join[0], join[1], r2)
        halves.append(finish(im, rng, amp))
    o = Image.new('RGBA', (W, H * 2)); o.paste(halves[0], (0, 0)); o.paste(halves[1], (0, H)); return o
def jig(rng, p, j): return [(x + rng.normal() * j, y + rng.normal() * j) for x, y in p]
def cobble():
    rng = np.random.default_rng(3); st = []; rows = 32; cw = W / rows
    for r in range(rows):
        y = -rng.uniform(0, 16)
        while y < H:
            h = rng.uniform(15, 25); x = r * cw; g = 1.1; bow = 0
            c = [(150, 146, 146), (172, 160, 142), (134, 138, 150), (184, 172, 152), (158, 140, 130)][rng.integers(5)]
            p = [(x + g + 2, y + g), (x + cw - g - 2, y + g), (x + cw - g, y + h * .5), (x + cw - g - 2, y + h - g), (x + g + 2, y + h - g), (x + g, y + h * .5)]
            st.append((jig(rng, p, .6), c, int(rng.uniform(95, 160)))); y += h
    return each(5, st, (.75, 105))
def brick():
    rng = np.random.default_rng(6); st = []; u = 16
    for gx in range(-2, W // u + 2):   # herringbone, two bricks to an L
        for gy in range(-4, H // u + 4):
            k = (gx - gy) % 4
            if k == 0: p = [(0, 0), (2 * u, 0), (2 * u, u), (0, u)]
            elif k == 2: p = [(0, 0), (u, 0), (u, 2 * u), (0, 2 * u)]
            else: continue
            if not 0 <= gx < W // u: continue
            c = [(190, 120, 98), (204, 142, 112), (176, 110, 96), (212, 160, 128)][rng.integers(4)]
            st.append((jig(rng, [(gx * u + x + (1 if x == 0 else -1), gy * u + y + (1 if y == 0 else -1)) for x, y in p], .4), c, int(rng.uniform(85, 145))))
    return each(8, st, (.7, 85))
def slabs():
    rng = np.random.default_rng(9); st = []
    for i in range(4):
        for j in range(2):
            p = [(i * 128 + 1.5, j * 128 + 1.5), (i * 128 + 126.5, j * 128 + 1.5), (i * 128 + 126.5, j * 128 + 126.5), (i * 128 + 1.5, j * 128 + 126.5)]
            st.append((p, [(176, 178, 176), (190, 186, 174), (164, 170, 176)][rng.integers(3)], int(rng.uniform(90, 140))))
    o = each(11, st, (1.3, 150)); top = Image.new('RGBA', (W * S, H * S)); d = ImageDraw.Draw(top, 'RGBA')
    for k in range(5):  # cracks, and rust running from the joints
        x, y = rng.uniform(40, W - 90), rng.uniform(20, H - 20); pts = [(x, y)]; a = rng.uniform(0, 6.28)
        for q in range(6): a += rng.normal() * .6; x += np.cos(a) * 11; y += np.sin(a) * 11; pts.append((np.clip(x, 4, W - 4), np.clip(y, 4, H - 4)))
        wob(d, pts, .9, 130, rng)
    for k in range(9):
        x, y = rng.integers(4) * 128, rng.uniform(10, H - 10); r = rng.uniform(5, 13); d.ellipse([(x - r) * S + 40, (y - r * .5) * S, (x + r * 2) * S + 40, (y + r * .5) * S], fill=(176, 112, 76, 46))
    top = top.filter(ImageFilter.GaussianBlur(S * .5)).resize((W, H), Image.LANCZOS); o.alpha_composite(top, (0, 0)); return o
def fresh():
    halves = []
    for part in (1.0, .5):
        rng = np.random.default_rng(14); im = Image.new('RGBA', (W * S, H * S), (74, 80, 98, int(122 * (1 if part == 1 else .55)))); d = ImageDraw.Draw(im, 'RGBA')
        for k in range(int(2600 * part)):
            x, y = rng.uniform(0, W), rng.uniform(0, H); r = rng.uniform(.3, .95); c = INK if rng.random() < .65 else (236, 236, 232); d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=c + (int(rng.uniform(50, 130)),))
        halves.append(finish(im, rng, .16))
    o = Image.new('RGBA', (W, H * 2)); o.paste(halves[0], (0, 0)); o.paste(halves[1], (0, H)); return o
def worn():
    rng = np.random.default_rng(21); halves = []
    for part in (1.0, .5):
        im = Image.new('RGBA', (W * S, H * S), (156, 148, 138, int(80 * part))); d = ImageDraw.Draw(im, 'RGBA')
        for k in range(int(6 * part)):  # squares of newer tar
            x, y, w, h = rng.uniform(10, W - 150), rng.uniform(6, H - 80), rng.uniform(60, 130), rng.uniform(34, 70); p = jig(rng, [(x, y), (x + w, y), (x + w, y + h), (x, y + h)], 2)
            d.polygon([(a * S, b * S) for a, b in p], fill=(84, 90, 106, 95)); wob(d, p + p[:1], 1.1, 120, rng)
        for k in range(int(10 * part)):  # seams of poured tar, winding
            x, y = rng.uniform(20, W - 150), rng.uniform(8, H - 8); a = rng.uniform(-.6, .6); pts = [(x, y)]
            for q in range(9): a += rng.normal() * .4; x += np.cos(a) * 14; y += np.sin(a) * 14; pts.append((np.clip(x, 3, W - 3), np.clip(y, 3, H - 3)))
            wob(d, pts, 2.2, 135, rng, (58, 60, 72))
        for k in range(int(900 * part)):
            x, y = rng.uniform(0, W), rng.uniform(0, H); r = rng.uniform(.3, .9); d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=INK + (90,))
        halves.append(finish(im, rng, .2))
    o = Image.new('RGBA', (W, H * 2)); o.paste(halves[0], (0, 0)); o.paste(halves[1], (0, H)); return o
def deck():
    rng = np.random.default_rng(31); st = []; n = 16; w = W / n
    for k in range(n): st.append((jig(rng, [(k * w + 1, 2), (k * w + w - 1, 2), (k * w + w - 1, H - 2), (k * w + 1, H - 2)], .5), [(196, 166, 128), (182, 152, 118), (206, 180, 144)][rng.integers(3)], int(rng.uniform(90, 135))))
    o = each(33, st, (1.1, 130)); d = ImageDraw.Draw(o, 'RGBA')
    for k in range(n):
        for y in (9, 13, H - 13, H - 9, H // 2 - 2, H // 2 + 2): d.ellipse([k * w + w / 2 - 1.4, y - 1.4, k * w + w / 2 + 1.4, y + 1.4], fill=INK + (150,))
    return o
for name, fn in dict(cobble=cobble, brick=brick, slabs=slabs, fresh=fresh, worn=worn, deck=deck).items(): fn().save('art/ink/road_%s.png' % name, optimize=True)
