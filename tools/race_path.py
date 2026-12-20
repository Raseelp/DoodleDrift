"""The way the rivals take round a map (lines/<map>/path.json): how far right of the road's middle, px, at every point of the lap.
It is the gentlest way round: the bends opened out as far as the road allows (ROOM px either side of its middle).
    python tools/race_path.py way.json lines/city/path.json
way.json is {"way": [[x, y], ...]}: the lap's points, 14 px apart (city_land.gd _route).
Where something stands close to the road it can be given less room: 1160-1330:40 after that (from which point to which, and px).
"""
import json
import sys

import numpy as np
from scipy.optimize import lsq_linear
from scipy.sparse import lil_matrix, vstack

ROOM = 54
W = np.array(json.load(open(sys.argv[1]))["way"])
n, s = len(W), 4
d = np.roll(W, -1, 0) - np.roll(W, 1, 0)
d /= np.linalg.norm(d, axis=1)[:, None]
R = np.stack([-d[:, 1], d[:, 0]], 1)
room = np.full(n, float(ROOM))
for a in sys.argv[3:]:
    where, px = a.split(":")
    p, q = map(int, where.split("-"))
    room[p:q + 1] = float(px)
A, b = lil_matrix((2 * n, n)), np.zeros(2 * n)
for k in range(n):
    p, q = (k - s) % n, (k + s) % n
    for a in (0, 1):
        i = 2 * k + a
        A[i, p] += R[p, a]
        A[i, k] -= 2 * R[k, a]
        A[i, q] += R[q, a]
        b[i] = -(W[p, a] - 2 * W[k, a] + W[q, a])
E = lil_matrix((n, n))
for k in range(n):  # (and no weaving about where the road is straight)
    E[k, k] = -0.3
    E[k, (k + 1) % n] = 0.3
x = lsq_linear(vstack([A.tocsr(), E.tocsr()]).tocsr(), np.concatenate([b, np.zeros(n)]), (-room, room), lsmr_tol="auto", max_iter=60).x
h = np.hanning(13)[1:-1]
x = np.convolve(np.concatenate([x[-5:], x, x[:5]]), h / h.sum(), "valid")
json.dump({"off": [round(float(v), 1) for v in x]}, open(sys.argv[2], "w"), separators=(",", ":"))
