"""What the winter village was drawn with, for the choose-a-map page: coloured pencils worn to different lengths, a sharpener
and its shavings. Makes art/menu/kit_winter.png with map_kit_art.py's hands. Run from the project's folder."""
import sys
kit = open('tools/map_kit_art.py', encoding='utf8').read()
exec(kit[:kit.rindex('\nopen_road(); city(); mall()')])
WOOD = (.90, .74, .52)

def pencil(s, c, ang, long, col, k=1.0):
    """A coloured pencil, its point at c."""
    t = turned(c, ang); q = lambda *p: t(*[(x * k, y * k) for x, y in p]); v = across(s, c, ang) / (17 * k)
    on_paper(s, [q((-long, -16), (-62, -16), (0, 0), (-62, 16), (-long, 16))], 18 * k)
    body = q((-long, -16), (-62, -16), (-62, 16), (-long, 16)); s.paint(s.mask(body), col, np.clip(.2 + v * .5, 0, 1)); s.line(body, 4.2 * k, close=True)
    for y in (-5.5, 5.5): s.line(q((-long + 4, y), (-66, y)), 2 * k, a=.55)
    s.line(q((-long + 16, -10.5), (-84, -10.5)), 3.6 * k, (1, 1, 1), a=.8)
    cone = q((-66, -16), (-57, -10), (-63, -5), (-55, 0), (-63, 5), (-57, 10), (-66, 16), (0, 0)); s.paint(s.mask(cone), WOOD, np.clip(.15 + v * .5, 0, 1)); s.line(cone, 3.4 * k, close=True)
    tip = q((-22, -5.4), (0, 0), (-22, 5.4)); s.paint(s.mask(tip), col, .35, .1); s.line(tip, 3 * k, close=True)
    end = q((-long, -16), (-long - 7, -9), (-long - 7, 9), (-long, 16)); s.paint(s.mask(end), tuple(np.array(col) * .7), .3); s.line(end, 3.4 * k, close=True)

s = Art(W, H, hatch=.5)
BLUE, GREEN, RED, YEL, SKY = (.24, .42, .74), (.42, .68, .26), (.82, .26, .20), (.96, .76, .20), (.60, .80, .94)
for a, b, c, w in (((600, 58), (742, 44), SKY, 30), ((590, 132), (720, 126), GREEN, 26), ((606, 214), (736, 214), RED, 22)): swipe(s, a, b, c, w, .5, .7)
for tip, ang, long, col in (((590, 50), -.04, 470, SKY), ((548, 114), .03, 400, GREEN), ((602, 184), -.02, 520, RED), ((470, 244), .05, 330, YEL), ((560, 302), -.03, 430, BLUE)): pencil(s, tip, ang, long, col)
# the sharpener
t = turned((812, 226), -.22); q = lambda *p: t(*p); v = across(s, (812, 226), -.22) / 44
box = q((-66, -42), (-30, -34), (30, -34), (66, -42), (66, 42), (30, 34), (-30, 34), (-66, 42)); on_paper(s, [box], 22); s.paint(s.mask(box), (.70, .74, .80), np.clip(.2 + v * .4, 0, 1)); s.line(box, 4.6, close=True)
blade = q((-50, -24), (48, -14), (48, 12), (-50, 6)); s.paint(s.mask(blade), (.90, .92, .95), .08); s.line(blade, 3.2, close=True); s.line(q((-46, -17), (44, -8)), 2, a=.6)
d = ring(q((0, -4))[0], 8); s.paint(s.mask(d), (.45, .47, .52), .4); s.line(d, 2.8)
# curls of what came off
for c, r, col, a0 in (((700, 292), 26, RED, .3), ((764, 318), 20, SKY, 2.0), ((884, 128), 27, GREEN, 4.0), ((930, 206), 18, YEL, 1.0), ((850, 316), 24, BLUE, 5.2)):
    o = ring(c, r, a0=a0, a1=a0 + 4.6); i = ring((c[0] + 3, c[1] + 2), r * .5, a0=a0, a1=a0 + 4.6); p = list(o) + list(i)[::-1]
    on_paper(s, [p], 8); s.paint(s.mask(p), WOOD, .12); s.line(p, 2.6, close=True); s.line(o, 5.5, col, a=.95, dry=.1)
    for k in range(3, len(o) - 2, 7): s.line([o[k], i[min(k, len(i) - 1)]], 1.5, a=.4)
keep(s, 'winter')
