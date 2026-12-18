"""What the car can knock about on the winter lap, taken out of the painted ground and painted on its own (2026-12-19).

    python lap_loose.py split          which triangles come out: geo2.npz (the lap without them), loose.json (the pieces)
    python lap_loose.py tiles <me> <of>  the tiles they were in, painted again without them, into lap/t2 (workers, as lap_bake)
    python lap_loose.py sheets         the pieces' own pictures: loose_sheets.npz, loose_sprites.json
    then lap_pack.py pack <game>/art/winter, which uses all of these when they are there.

What comes out:
- everything small near the road (rocks, clods of snow, posts, people at work, barrows): one piece each. Clods burst when hit.
- the barrows by the giant snowman, each with its load of snow and the one pushing it: one picture while it stands, and three
  pieces once it is hit.
- the giant snowman with its arms, the planks that hold it up, the ladder and the man on it: one picture while it stands, and
  once the car hits any of it, its pieces (bottom, middle, head with its hat and scarf, the arms, each plank, the ladder, the man).
Each piece: [name, x, y, ground z, its own bottom z, hit radius (m), what it is made of, its group ("" alone), 1 if the whole].
"""
import sys
from lap_paint import *
import lap_scene as L

GX, GY = 128.0, 228.0  # the giant snowman (lap_scene.py, 9: 97, 179 in its own place, which is moved by 31, 49)
BARROWS = [(GX - 16, GY - 9), (GX - 20.5, GY - 10.5), (GX - 25, GY - 11), (GX - 13, GY - 13.5)]
PARASOLS = [(-10.5, -6.5, '#e8a92c', 11, (2, 1.2)), (-4, -12, '#d0432f', 7.5, (1, 1.6)), (8.5, -11.5, '#2f8f95', 9, (-1, 1.5)), (-14, 2, '#8a4f93', 10.5, (2.2, 0))]  # (as lap_scene.py)
PLANKS = [((17, -5, 0), (7, -1.6, 13.5)), ((18.5, 1, 0), (8, 0, 15.)), ((14.5, -9.5, 0), (6.6, -3.6, 17)), ((19, 5, 0), (8, 1.5, 12))]
NEAR = 29.0  # m from the road's middle: further than 27 the car never goes (lap_pack walls it off)
TALL = 2.6  # m: what is taller stays where it is (trees, lamps, houses)
WIDE = 3.4  # m across at most


def hexc(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
def iscol(c, h, e=.02): return np.all(np.abs(c - hexc(h)) < e, -1)
def seg_d(P, a, b):
    a, b = np.array(a, float), np.array(b, float); d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1); return np.linalg.norm(P - (a + t[:, None] * d), axis=1)


def load():
    z = np.load(D + '/geo.npz'); J = json.load(open(D + '/lap.json')); return z, J


def split():
    z, J = load(); T, A, hm, hr, p = z['T'], z['A'], z['hm'], float(z['hr']), z['p']; X0, X1, Y0, Y1, R = J['box']
    gz = lambda x, y: hm[np.clip(((np.asarray(y) - Y0) * hr).astype(int), 0, hm.shape[0] - 1), np.clip(((np.asarray(x) - X0) * hr).astype(int), 0, hm.shape[1] - 1)]
    c = T.mean(1); col = A[:, 3:6]; n = len(T); lo = T[:, :, 2].min(1) - gz(c[:, 0], c[:, 1]); hi = T[:, :, 2].max(1) - gz(c[:, 0], c[:, 1])
    owner = np.full(n, -1); pieces = []
    def piece(name, m, mat, group='', whole=0, r=None):
        idx = np.where(m & (owner == -1))[0]
        if len(idx) == 0: print('empty', name); return
        if name[0] == 'k' and (hi[idx].max() < .5 or len(idx) < 4 and hi[idx].max() < 1.0): return  # (flat on the ground, or a crumb: not solid, it stays painted)
        if name[0] == 'k' and rdist[np.clip(((c[idx, 1] - Y0) * 4).astype(int), 0, rdist.shape[0] - 1), np.clip(((c[idx, 0] - X0) * 4).astype(int), 0, rdist.shape[1] - 1)].min() > NEAR * 4: return  # (where the car never comes: it stays)
        owner[idx] = len(pieces); P = T[idx].reshape(-1, 3); x, y = (P[:, 0].min() + P[:, 0].max()) / 2, (P[:, 1].min() + P[:, 1].max()) / 2; g = float(gz(x, y))
        r = r or max(.35, .5 * max(np.ptp(P[:, 0]), np.ptp(P[:, 1])))
        pieces.append(dict(name=name, idx=idx, x=float(x), y=float(y), gz=g, z0=float(max(g, P[:, 2].min())), r=float(r), mat=mat, group=group, whole=whole))
    hd = np.hypot(c[:, 0] - GX - 3, c[:, 1] - GY + 3); zone = hd < 27
    snow = np.all(col > .88, -1); dark = iscol(col, '#2c2c33'); sc = [hexc(h) for h in ('#d0432f', '#e8a92c', '#2f6fa8', '#3f8a5e')]
    keep = np.zeros(n, bool)  # the parasols stay standing
    edge = np.linalg.norm(T[:, 0] - T[:, 1], axis=1)
    for x, y, cc, hh, tl in PARASOLS:  # (the top: big triangles of its colours; the pole)
        keep |= zone & (iscol(col, cc) | iscol(col, '#fff6e6')) & (edge > 1.0) & (np.hypot(c[:, 0] - GX - x - tl[0], c[:, 1] - GY - y - tl[1]) < 4.5)
        keep |= iscol(col, '#8a6543') & (seg_d(c, (GX + x, GY + y, 0), (GX + x + tl[0], GY + y + tl[1], hh)) < .3)
    keep |= (np.hypot(c[:, 0] - GX - 6.5, c[:, 1] - GY + 13.2) < 1.4)  # the fan
    owner[keep] = -2
    # ---- the giant snowman: first its pieces (claimed in this order), then its whole picture over the same triangles
    zc = c[:, 2]; sm = []
    planks = []
    for k, (a0, b0) in enumerate(PLANKS):
        a_, b_ = np.array([GX + a0[0], GY + a0[1], 0.]), np.array([GX + b0[0], GY + b0[1], b0[2]])
        planks.append(zone & (iscol(col, '#c98a52') | iscol(col, '#8a6543')) & (seg_d(c, a_, b_) < 1.3))
    lad = zone & iscol(col, '#c98a52') & ((seg_d(c, (GX - 5.95, GY - 13, 0), (GX - 3.45, GY - 6.2, 9)) < .5) | (seg_d(c, (GX - 5.05, GY - 13, 0), (GX - 2.55, GY - 6.2, 9)) < .5) | (seg_d(c, (GX - 5.5, GY - 13, 0), (GX - 3, GY - 6.2, 9)) < .7))
    rules = [('sm_arm1', zone & iscol(col, '#6b4a35') & (zc > 4), 'wood'), ('sm_arm2', zone & iscol(col, '#6b4a35') & (zc < 3), 'wood')]
    rules += [(f'sm_plank{k}', m, 'wood') for k, m in enumerate(planks)] + [('sm_ladder', lad, 'wood')]
    rules += [('sm_man', zone & (np.hypot(c[:, 0] - GX + 4, c[:, 1] - GY + 9) < 1.6) & (zc > 4.2) & ~snow, 'person')]
    head = zone & ((zc >= 16.6) & (np.hypot(c[:, 0] - GX - 4, c[:, 1] - GY + .3) < 6.5))
    f = lambda u: np.array([GX + 2.9 + 4.7 * math.cos(u), GY - .3 + 4.6 * math.sin(u), 17.1 + .9 * math.cos(u) + .25 * math.sin(3 * u)])
    way = [f(k / 26 * 6.283) for k in range(27)]; q_ = f(5.2); tail = [q_]  # (its scarf, as lap_scene.py winds it, and its end hanging down)
    for k in range(11):
        nx = q_ + np.array([.55, -.62, -1.75]) if k < 8 else q_ + np.array([2.1, -.5, -1.2]); nx[2] = max(nx[2], .5); tail.append(nx); q_ = nx
    near_w = np.min([seg_d(c, a_, b_) for a_, b_ in zip(way[:-1], way[1:])], 0); near_t = np.min([seg_d(c, a_, b_) for a_, b_ in zip(tail[:-1], tail[1:])], 0)
    sc = zone & np.any([iscol(col, h_) for h_ in ('#d0432f', '#e8a92c', '#2f6fa8', '#3f8a5e')], 0)
    scarf = sc & (near_w < 1.2) & (near_w <= near_t)
    rules += [('sm_scarf', sc & (near_t < 1.2), 'case')]  # (its end, down to the ground: a piece of its own, or the head could never fall)
    rules += [('sm_head', head | scarf | (zone & iscol(col, '#e8892c')) | (zone & iscol(col, '#3a3a44')), 'snow')]
    rules += [('sm_body', zone & (snow | dark) & (zc >= 10.4) & (np.hypot(c[:, 0] - GX - 1.5, c[:, 1] - GY) < 8), 'snow')]
    rules += [('sm_base', zone & (snow | dark) & (zc < 10.4) & (np.hypot(c[:, 0] - GX, c[:, 1] - GY) < 11.5), 'snow')]
    for nm, m, mat in rules:
        piece(nm, m, mat, 'sm'); sm.append(len(pieces) - 1)
    # ---- the barrows, each with its snow and the one pushing it
    trs = []
    for k, (bx, by) in enumerate(BARROWS):
        mx, my = bx - 2.4 * math.cos(.25), by - 2.4 * math.sin(.25); grp = f'tr{k}'; at = []
        piece(f'tr{k}_man', (np.hypot(c[:, 0] - mx, c[:, 1] - my) < 1.0) & (hi < 3), 'person', grp); at.append(len(pieces) - 1)
        piece(f'tr{k}_snow', snow & (np.hypot(c[:, 0] - bx, c[:, 1] - by) < 1.0) & (lo > .4), 'snow', grp); at.append(len(pieces) - 1)
        piece(f'tr{k}_cart', (np.hypot(c[:, 0] - bx, c[:, 1] - by) < 1.9) & (hi < 2.2), 'metal', grp); at.append(len(pieces) - 1)
        trs.append((grp, at))
    # ---- everything else near the road that is not a tree or a building: each thing that stands on the ground in one
    # patch (with whatever is above it); a long one (a fence, a line of rope and flags) in short pieces. Nothing small stays
    # solid, and nothing small stays in the painted ground, where the car would go under it or stop against it.
    q = 4; w, h = int((X1 - X0) * q), int((Y1 - Y0) * q); m = np.zeros((h, w), np.uint8)
    flower = (hi < .7) & np.any([iscol(col, h_) for h_ in ('#f2c94c', '#ffffff', '#b58ad0', '#e8739a')], 0)
    low = (owner == -1) & (lo < TALL) & (hi > .2) & ~flower
    for i in np.where(low)[0]:
        s_ = np.round((T[i, :, :2] - [X0, Y0]) * q * 16).astype(np.int32); cv2.fillPoly(m, [cv2.convexHull(s_.reshape(-1, 1, 2))], 1, cv2.LINE_8, 4)
    k_, lab = cv2.connectedComponents(cv2.dilate(m, np.ones((3, 3), np.uint8)), connectivity=8)
    comp = np.max([lab[np.clip(((pt[:, 1] - Y0) * q).astype(int), 0, h - 1), np.clip(((pt[:, 0] - X0) * q).astype(int), 0, w - 1)] for pt in (c, T[:, 0], T[:, 1], T[:, 2])], 0)  # (a thin rail: any corner of it on its patch)
    road = np.zeros((h, w), np.uint8)
    for k in range(0, len(p), 2): cv2.circle(road, (int((p[k, 0] - X0) * q), int((p[k, 1] - Y0) * q)), int(max(1., z['wd'][k] / 2 - .5) * q), 1, -1)
    big_face = np.max([np.linalg.norm(T[:, a_] - T[:, b_], axis=1) for a_, b_ in ((0, 1), (1, 2), (2, 0))], 0) > 1.6
    area = .5 * np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1)
    def cells(ii):  # something long (a fence, a rope, a rail, straight or round a bend) in pieces of about 2.5 m
        key = np.floor(c[ii, :2] / 2.5).astype(np.int64); key = key[:, 0] * 100003 + key[:, 1]
        return [ii[key == k] for k in np.unique(key)]
    def cover_of(ii):
        P_ = T[ii, :, :2]; a0 = P_.reshape(-1, 2).min(0); sz = ((P_.reshape(-1, 2).max(0) - a0) * 4 + 3).astype(int)
        mk = np.zeros((sz[1], sz[0]), np.uint8)
        for t_ in P_:
            s_ = np.round((t_ - a0) * 4 * 16).astype(np.int32); cv2.fillPoly(mk, [cv2.convexHull(s_.reshape(-1, 1, 2))], 1, cv2.LINE_8, 4)
        return mk.sum() / 16.0
    def parts(ii):  # each object in ii (by its id), and each lump of it that does not touch the rest; crumbs join the nearest
        out = []
        for o in np.unique(A[ii, 12]):
            jj = ii[A[ii, 12] == o]; P_ = T[jj].reshape(-1, 3); a0 = P_[:, :2].min(0) - .3; sz = ((P_[:, :2].max(0) - a0) * 8 + 4).astype(int)
            mk = np.zeros((sz[1], sz[0]), np.uint8)
            for i in jj:
                s_ = np.round((T[i, :, :2] - a0) * 8 * 16).astype(np.int32); cv2.fillPoly(mk, [cv2.convexHull(s_.reshape(-1, 1, 2))], 1, cv2.LINE_8, 4)
            kq, lq = cv2.connectedComponents(cv2.dilate(mk, np.ones((2, 2), np.uint8)))
            lb = lq[np.clip(((c[jj, 1] - a0[1]) * 8).astype(int), 0, sz[1] - 1), np.clip(((c[jj, 0] - a0[0]) * 8).astype(int), 0, sz[0] - 1)]
            out += [jj[lb == k] for k in np.unique(lb)]
        big = [o for o in out if len(o) >= 12]; small = [o for o in out if len(o) < 12]
        if not big: return [np.concatenate(out)]
        mids = np.array([c[o, :2].mean(0) for o in big])
        for o in small:
            k = int(np.argmin(np.hypot(*(mids - c[o, :2].mean(0)).T))); big[k] = np.concatenate([big[k], o])
        return big
    def mat_of(ii):
        cs = col[ii]; tl = hi[ii].max(); P_ = T[ii].reshape(-1, 3); e_ = max(np.ptp(P_[:, 0]), np.ptp(P_[:, 1]))
        return 'snow' if np.mean(np.all(cs > .88, -1)) > .6 else 'person' if 1.2 < tl < 3.2 and e_ < 1.8 and np.mean(np.all(np.abs(cs - [.88, .67, .54]) < .04, -1)) > .02 else 'wood' if np.mean((cs[:, 0] - cs[:, 2]) > .15) > .5 else 'metal' if tl > 3 else 'stone'
    green = (col[:, 1] > col[:, 0] + .04) & (col[:, 1] >= col[:, 2]) & (hi > 2.4) & (A[:, 9] != 0) | (col[:, 1] > col[:, 0] + .04) & (hi > 3.2)  # (leaves, high up: a green coat or flag is no tree)
    rdist = cv2.distanceTransform(1 - road, cv2.DIST_L2, 5)  # (quarter metres to the road)
    order = np.argsort(comp); bounds = np.searchsorted(comp[order], np.arange(k_ + 1))
    pw = p[::3]; cnt = 0; why = {}; tag = np.zeros(n, np.int8); trace = np.zeros(n, np.int8)  # (1 a tree, 2 a building: what stays solid on purpose)
    for L1 in range(1, k_):
        idx = order[bounds[L1]:bounds[L1 + 1]]; idx = idx[owner[idx] == -1]
        if len(idx) == 0: continue
        P = T[idx].reshape(-1, 3); x, y = (P[:, 0].min() + P[:, 0].max()) / 2, (P[:, 1].min() + P[:, 1].max()) / 2
        if rdist[lab == L1].min() > NEAR * q: trace[idx] = 1; continue  # (its nearest part: a long fence joins things far apart)
        if (road[lab == L1] > 0).mean() > .3: why['on the road'] = why.get('on the road', 0) + 1; trace[idx] = 2; continue  # (a bridge: driven on)
        # each thing in the patch that stands on the ground on its own (a person's feet, a post, a wheel, a tree's trunk, a
        # house's walls), with all that is above it: a crowd that touches a tree or a rope is still people, one by one
        fl = idx[lo[idx] < .35]; mm = np.zeros((h * 2, w * 2), np.uint8)
        for i in fl:
            s_ = np.round((T[i, :, :2] - [X0, Y0]) * q * 2 * 16).astype(np.int32); cv2.fillPoly(mm, [cv2.convexHull(s_.reshape(-1, 1, 2))], 1, cv2.LINE_8, 4)
        kk, ll = cv2.connectedComponents(cv2.dilate(mm, np.ones((3, 3), np.uint8)), connectivity=8)
        if kk > 1:  # (what is above the ground goes with the foot under it, or the nearest one)
            _, nl = cv2.distanceTransformWithLabels(1 - (ll > 0).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
            lut = np.zeros(nl.max() + 1, np.int32); yy, xx = np.nonzero(ll); lut[nl[yy, xx]] = ll[yy, xx]
            gi = np.clip(((c[idx, 1] - Y0) * q * 2).astype(int), 0, h * 2 - 1); gj = np.clip(((c[idx, 0] - X0) * q * 2).astype(int), 0, w * 2 - 1)
            foot = lut[nl[gi, gj]]
        else:
            foot = np.ones(len(idx), np.int32)
        for g_ in np.unique(foot):
            ii = idx[foot == g_]; P_ = T[ii].reshape(-1, 3); e_ = np.array([np.ptp(P_[:, 0]), np.ptp(P_[:, 1])]); tl = hi[ii].max()
            if tl < .2: trace[ii] = 3; continue
            share = area[ii][big_face[ii]].sum() / max(1e-6, area[ii].sum())  # (a house is mostly big flat walls and roofs)
            cover = cover_of(ii)  # (m² it covers seen from above: a fence or a rope round a bend covers little, however far it goes)
            is_tree = green[ii].any() and tl > 3.4
            if is_tree or tl > 7.0 or share > .35 and tl > TALL and cover > 6.0 or share > .2 and cover > 25.0 or share > .5 and cover > 12.0:  # (the last: a low platform)
                # it stays: only its own parts. What else leans on it or joins it (a fence's rails, a sign, a person by a
                # tree) is knocked about like the rest
                own = np.zeros(len(ii), bool)
                for o in np.unique(A[ii, 12]):
                    m_ = A[ii, 12] == o; jj = ii[m_]
                    if green[jj].any() or (A[jj, 9] == 8).any() or hi[jj].max() > 7.0 or big_face[jj].any() and (hi[jj].max() > TALL and cover_of(jj) > 4.0 or cover_of(jj) > 12.0): own |= m_
                if own.any():  # (what lies within its outline seen from above is part of it: a trunk, the snow on a tree, a window, an awning)
                    P0 = T[ii[own], :, :2]; a0 = P0.reshape(-1, 2).min(0) - 1.0; sz = ((P0.reshape(-1, 2).max(0) - a0 + 1.0) * 4 + 3).astype(int)
                    mk = np.zeros((sz[1], sz[0]), np.uint8)
                    for t_ in P0:
                        s_ = np.round((t_ - a0) * 4 * 16).astype(np.int32); cv2.fillPoly(mk, [cv2.convexHull(s_.reshape(-1, 1, 2))], 1, cv2.LINE_8, 4)
                    mk = cv2.dilate(mk, np.ones((3, 3), np.uint8))
                    for o in np.unique(A[ii[~own], 12]):
                        m_ = (A[ii, 12] == o) & ~own; cc_ = c[ii[m_], :2].mean(0); q_ = ((cc_ - a0) * 4).astype(int)
                        if 0 <= q_[0] < sz[0] and 0 <= q_[1] < sz[1] and mk[q_[1], q_[0]]: own |= m_
                keep_ = ii[own]; tag[keep_] = 1 if is_tree else 2; trace[keep_] = 4; why['tree' if is_tree else 'building'] = why.get('tree' if is_tree else 'building', 0) + 1
                ii = ii[~own]
                if len(ii) == 0: continue
                P_ = T[ii].reshape(-1, 3); e_ = np.array([np.ptp(P_[:, 0]), np.ptp(P_[:, 1])])
            for jj in parts(ii) if e_.max() > 1.6 else [ii]:  # (people in a crowd one by one)
                P_ = T[jj].reshape(-1, 3)
                if max(np.ptp(P_[:, 0]), np.ptp(P_[:, 1])) > 3.0:  # (long: a rope between two posts, a fence) in pieces along it
                    for kk_ in cells(jj): piece(f'k{cnt}', np.isin(np.arange(n), kk_), mat_of(kk_)); cnt += 1
                else:
                    piece(f'k{cnt}', np.isin(np.arange(n), jj), mat_of(jj)); cnt += 1
    # what is still solid, as lap_pack.solid() will see it: every small lump of it near the road becomes a piece too, then report
    for sweep in (True, False):
        hm = np.zeros((h, w), np.uint8); rest = (owner == -1) & ~flower & (hi > .5) & (lo < .9) & ((hi < 1.6) | (hi - lo > .3))
        for i in np.where(rest)[0]:
            s_ = np.round((T[i, :, :2] - [X0, Y0]) * q * 16).astype(np.int32); cv2.fillPoly(hm, [cv2.convexHull(s_.reshape(-1, 1, 2))], 1, cv2.LINE_8, 4)
        kh, lh, sh_, _ = cv2.connectedComponentsWithStats(hm, connectivity=8)
        near_r = cv2.dilate(road, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * 27 * q + 1, 2 * 27 * q + 1)))
        tl_ = np.max([lh[np.clip(np.floor((pt[:, 1] - Y0) * q).astype(int), 0, h - 1), np.clip(np.floor((pt[:, 0] - X0) * q).astype(int), 0, w - 1)] for pt in (T[:, 0], T[:, 1], T[:, 2], c)], 0)  # (a lump's triangles: any corner in it)
        small_left = []
        for k in range(1, kh):
            if sh_[k, cv2.CC_STAT_AREA] > 3 * q * q or not near_r[lh == k].any(): continue
            ii = np.where(rest & (tl_ == k))[0]
            if len(ii) and tag[ii].min() > 0: continue  # (a tree's trunk, a house's corner)
            if sweep and len(ii):  # (anything else small that is still solid: a piece too, with what of it stands above)
                bx = T[ii].reshape(-1, 3); b0, b1 = bx[:, :2].min(0) - .5, bx[:, :2].max(0) + .5
                jj = np.where((owner == -1) & (tag == 0) & np.isin(A[:, 12], A[ii, 12]) & np.all((c[:, :2] > b0) & (c[:, :2] < b1), 1))[0]
                P_ = T[jj].reshape(-1, 3)
                if max(np.ptp(P_[:, 0]), np.ptp(P_[:, 1])) <= 4.0: piece(f'k{cnt}', np.isin(np.arange(n), jj), mat_of(jj)); cnt += 1; continue
                for kk_ in cells(jj): piece(f'k{cnt}', np.isin(np.arange(n), kk_), mat_of(kk_)); cnt += 1  # (a long rail: in pieces)
                continue
            small_left.append((float(round(X0 + (sh_[k, 0] + sh_[k, 2] / 2) / q, 1)), float(round(Y0 + (sh_[k, 1] + sh_[k, 3] / 2) / q, 1)), int(sh_[k, cv2.CC_STAT_AREA]), len(ii), round(float(hi[ii].max()), 1) if len(ii) else 0))
        print('small solid lumps left near the road', len(small_left), small_left[:40])
    np.save(D + '/hard.npy', hm)
    nos = np.where((owner == -1) & flower)[0].tolist()  # (flowers lie on the ground: not solid)
    print('pieces', len(pieces), 'small', cnt, 'left near the road', why)
    # whole pictures: the snowman, the barrows (the triangles of all their pieces)
    wholes = [('sm', sm)] + trs
    out = []
    for e in pieces: out.append([e['name'], e['x'], e['y'], e['gz'], e['z0'], e['r'], e['mat'], e['group'], 0])
    for nm, at in wholes:
        idx = np.concatenate([pieces[i]['idx'] for i in at]); P = T[idx].reshape(-1, 3); x, y = (P[:, 0].min() + P[:, 0].max()) / 2, (P[:, 1].min() + P[:, 1].max()) / 2; g = float(gz(x, y))
        pieces.append(dict(name=nm, idx=idx, x=float(x), y=float(y), gz=g, z0=g))
        out.append([nm, float(x), float(y), g, g, 0.0, '', nm, 1])
    gone = owner >= 0
    np.save(D + '/trace.npy', trace)
    np.save(D + '/gone.npy', gone)
    np.savez(D + '/geo2.npz', **{k: z[k] for k in z.files if k not in ('T', 'A')}, T=T[~gone], A=A[~gone], nosolid=np.isin(np.where(~gone)[0], nos))
    np.savez(D + '/loose_idx.npz', **{e['name']: e['idx'] for e in pieces})
    json.dump(out, open(D + '/loose.json', 'w'))
    # the tiles they were in (or cast a shadow on)
    Tg = T[gone]; C_ = CORE / S2; g_ = MAR / S2; todo = set()
    hgt = Tg[:, :, 2].max(1) - gz(Tg[:, :, 0].mean(1), Tg[:, :, 1].mean(1))
    x0, x1 = Tg[:, :, 0].min(1) - 2 - hgt * 1.4, Tg[:, :, 0].max(1) + 2; y0, y1 = Tg[:, :, 1].min(1) - 2 - hgt * 1.4, (Tg[:, :, 1] + K * Tg[:, :, 2]).max(1) + 2
    for t in os.listdir(D + '/t'):
        i, j = map(int, t[:-4].split('_')); X, Y = i * C_ - g_, j * C_ - g_
        if np.any((x1 > X) & (x0 < X + C_ + 2 * g_) & (y1 > Y) & (y0 < Y + C_ + 2 * g_)): todo.add(t[:-4])
    json.dump(sorted(todo), open(D + '/loose_tiles.json', 'w')); print('tiles to paint again', len(todo), 'of', len(os.listdir(D + '/t')))


def tiles(me, of):
    z = np.load(D + '/geo2.npz'); T, A, hm, hr = z['T'], z['A'], z['hm'], float(z['hr']); J = json.load(open(D + '/lap.json')); box = J['box']
    G = {k: np.load(f'{D}/{k}.npy', mmap_mode='r') for k in ('g', 'gk', 'gl', 'gm', 'gp')}; C_ = CORE / S2; t0 = time.time(); os.makedirs(D + '/t2', exist_ok=True)
    for n, t in enumerate(json.load(open(D + '/loose_tiles.json'))):
        if n % of != me or os.path.exists(f'{D}/t2/{t}.npz'): continue
        i, j = map(int, t.split('_')); X, Y = i * C_, j * C_
        g = MAR / S2; s = scene(T, A, hm, hr, box, G, X - g, Y - g, C_ + 2 * g); k = dict(sun=SUN, cam=(X + C_ / 2, Y + C_ / 2 - 6), aff=(X - g, Y + C_ + g, S2, K)); a, gr = pencil(s.render(**k)); st = cv2.dilate((~gr).astype(np.uint8), np.ones((5, 5), np.uint8)); cr = slice(MAR, MAR + CORE)
        under = a
        if st[cr, cr].any(): b, _ = pencil(s.render(bare=True, **k)); w = cv2.GaussianBlur(st.astype(np.float32), (0, 0), 1.5)[..., None]; under = a * (1 - w) + b * w
        f = lambda q: cv2.resize(q[MAR - 2:MAR + CORE + 2, MAR - 2:MAR + CORE + 2], (CORE // 2 + 2, CORE // 2 + 2), interpolation=cv2.INTER_AREA)
        np.savez(f'{D}/t2/{t}.npz', a=(f(a) * 255 + .5).astype(np.uint8), u=(f(under) * 255 + .5).astype(np.uint8), m=(f(st.astype(np.float32)) * 255 + .5).astype(np.uint8)); print(t, round(time.time() - t0, 1), flush=True)


def sheets():
    import lap_pack as P_
    z = np.load(D + '/geo.npz'); T, A = z['T'], z['A']; I = np.load(D + '/loose_idx.npz'); L_ = json.load(open(D + '/loose.json'))
    items = []
    for e in L_:
        nm, x, y, g, z0 = e[:5]; idx = I[nm]; tr = T[idx] - [x, y, z0]; P = tr.reshape(-1, 3)
        w = max(-P[:, 0].min(), P[:, 0].max()) + .4; dn = max(0., -(P[:, 1] + K * P[:, 2]).min()) + .4; up = (P[:, 1] + K * P[:, 2]).max() + .4
        items.append((nm, idx, tr, w, dn, up))
    items.sort(key=lambda e: -(e[4] + e[5]))
    out_im, out_sp, name_k = {}, {}, 0
    left = items
    while left:
        later = []; placed = []; gx = 2.6; row = 2.6; high = 0.
        for nm, idx, tr, w, dn, up in left:
            if gx + 2 * w > 53.5: gx = 2.6; row += high + .8; high = 0.
            if row + dn + up > 53.5 or 2 * w > 50.5: later.append((nm, idx, tr, w, dn, up)); continue
            placed.append((nm, idx, tr, gx + w, row + dn, w, dn, up)); gx += 2 * w + .8; high = max(high, dn + up)
        if not placed: print('too big', [e[0] for e in later]); break
        def draw(s, placed=placed):
            o = []
            for nm, idx, tr, x, y, w, dn, up in placed:
                off = T[idx[0]][0] - tr[0][0]  # (where it was, less where it is now)
                for t_, a_ in zip(tr + [x, y, 0], A[idx]):
                    a2 = a_.copy(); a2[14:17] -= off - [x, y, 0]; s.T.append(t_); s.A.append(a2)
                o.append((nm, x, y, w, dn, up))
            return o
        sname = 'l' + str(name_k); im, sp = P_.sheet(sname, draw); out_im[sname] = im; out_sp.update(sp); name_k += 1; left = later
        print('sheet', sname, len(placed), 'left', len(later), flush=True)
    np.savez(D + '/loose_sheets.npz', **out_im); json.dump(out_sp, open(D + '/loose_sprites.json', 'w'))
    for k, im in out_im.items():
        q = im[..., 3:] / 255.; cv2.imwrite(f'{SP}/loose_{k}.png', cv2.resize((im[..., :3] * q + np.array([150, 190, 150]) * (1 - q)).astype(np.uint8)[..., ::-1], None, fx=.6, fy=.6, interpolation=cv2.INTER_AREA))


if __name__ == '__main__':
    {'split': split, 'sheets': sheets}[sys.argv[1]]() if sys.argv[1] != 'tiles' else tiles(int(sys.argv[2]), int(sys.argv[3]))
