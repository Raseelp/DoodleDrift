"""Cuts, levels and packs the real recordings in sounds_raw/ (see sounds_raw/SOURCES.txt and docs/sounds.md) into the
game's sounds/ as small mono OGGs. Usage, from the project folder:

    python tools/pack_sounds.py

Needs ffmpeg on the path, numpy and scipy. Writes sounds/.gitignore too: what comes from Mixkit stays out of the repo. Each entry below names a recording and the part of it to keep, in seconds;
"loop" parts are cross-faded end into start so they repeat without a seam. Levels: one-shots to the same loudness
(peaks kept under -1 dB), loops a little quieter.
"""
import os
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.normpath(os.path.join(HERE, '..', 'sounds_raw'))
OUT = os.path.normpath(os.path.join(HERE, '..', 'sounds'))
B = 'bigsoundbank/%s.mp3'
M = 'mixkit/%s.wav'
F = 'freesound/%s.mp3'
K = 'kenney/impact/Audio/%s.ogg'


touched = set()  # the recordings the next save is made from
after_save = [False]
private = []  # what is made from Mixkit recordings: kept out of git (sounds/.gitignore), only on this PC and in the game


def load(rel):
    if after_save[0]:
        touched.clear()
        after_save[0] = False
    touched.add(rel)
    r = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', os.path.join(RAW, rel), '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, np.float32).astype(np.float64)


def part(x, a, b, fin=0.004, fout=0.05):
    y = x[int(a * SR):int(b * SR) if b else len(x)].copy()
    n = len(y)
    i, o = min(n // 2, int(fin * SR)), min(n // 2, int(fout * SR))
    if i:
        y[:i] *= np.linspace(0, 1, i)
    if o:
        y[-o:] *= np.linspace(1, 0, o) ** 2
    return y


def loop(x, a, b, cross=1.5):
    y = x[int(a * SR):int(b * SR)].copy()
    c = int(cross * SR)
    t = np.linspace(0, np.pi / 2, c)
    head = y[:c] * np.sin(t) + y[-c:] * np.cos(t)  # the end fades into the start (equal power)
    return np.concatenate([head, y[c:-c]])


def pa(y):
    """As if heard over a stadium's loudspeakers from the stands: thin, a little overdriven, with the echo off the far stand."""
    y = sosfilt(butter(4, [380, 3600], 'bandpass', fs=SR, output='sos'), y)
    y = y / max(np.abs(y).max(), 1e-9)
    y = np.tanh(2.2 * y) / np.tanh(2.2)
    out = np.concatenate([y, np.zeros(int(0.6 * SR))])
    for d, g in [(0.13, 0.35), (0.29, 0.2), (0.47, 0.1)]:
        out[int(d * SR):int(d * SR) + len(y)] += y * g
    return out


def level(y, rms_db, loud=False):
    w = int(0.05 * SR)
    e = np.sqrt(np.convolve(y * y, np.ones(w) / w, 'same'))
    act = e[e > e.max() * 0.1] if not loud else e
    g = 10 ** (rms_db / 20) / max(np.sqrt((act ** 2).mean()), 1e-9)
    g = min(g, 10 ** (-1 / 20) / max(np.abs(y).max(), 1e-9))
    return y * g


def save(name, y, q=4, rate=SR):
    path = os.path.join(OUT, name + '.ogg')
    if any(r.startswith('mixkit/') for r in touched):
        private.append(name + '.ogg')
    after_save[0] = True
    os.makedirs(os.path.dirname(path), exist_ok=True)
    pcm = (np.clip(y, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 's16le', '-ar', str(SR), '-ac', '1', '-i', '-', '-ar', str(rate),
                    '-c:a', 'libvorbis', '-q:a', str(q), '-map_metadata', '-1', path], input=pcm, check=True)


def takes(name, src, cuts, db=-16.0, fout=0.05):
    """name_1, name_2...: each cut [a, b] of the recording, levelled alike."""
    x = load(src)
    for k, (a, b) in enumerate(cuts):
        save('%s_%d' % (name, k + 1), level(part(x, a, b, fout=fout), db))


def each(name, srcs, db=-16.0, start=1):
    """name_1, name_2...: whole short recordings."""
    for k, s in enumerate(srcs):
        save('%s_%d' % (name, k + start), level(part(load(s), 0, None), db))


def ambience(name, parts, db=-24.0, length=None):
    """A background loop: [recording, a, b, gain] mixed together, each looped to the longest."""
    ys = [loop(load(s), a, b) * g for s, a, b, g in parts]
    n = length * SR if length else max(len(y) for y in ys)
    mix = np.zeros(int(n))
    for y in ys:
        mix += np.resize(y, len(mix))  # (a shorter loop simply repeats)
    save(name, level(mix, db, loud=True), q=3, rate=32000)


def calm(name, src, quiet, length, db):
    """A background loop out of only the quiet stretches [a, b] of a recording, laid one over the end of the other in a changing order:
    a cry in a loop comes round again and again for as long as the place lasts."""
    x = load(src)
    luck = np.random.default_rng(7)
    c = SR  # each fades into the next over a second
    t = np.linspace(0, np.pi / 2, c)
    y = np.zeros(0)
    k = 0
    while len(y) < (length + 1.5) * SR:
        a, b = quiet[k % len(quiet)]
        long = luck.uniform(0.8, 1.0) * (b - a)
        a += luck.uniform(0.0, b - a - long)
        z = x[int(a * SR):int((a + long) * SR)]
        y = np.concatenate([y[:-c], y[-c:] * np.cos(t) + z[:c] * np.sin(t), z[c:]]) if len(y) else z.copy()
        k += 1
    save(name, level(loop(y, 0.0, len(y) / SR), db, loud=True), q=3, rate=32000)


kw = lambda kind, n=5: [K % ('%s_%03d' % (kind, i)) for i in range(n)]

# ---------------------------------------------------------------- hits (all maps)
each('hit/tree', kw('impactWood_heavy'))
takes('hit/twig', M % 2943, [[0, 0.6]], -20)
x = load(B % 1299)
save('hit/twig_2', level(part(x, 0.58, 1.1), -20))
save('hit/twig_3', level(part(x, 3.9, 4.3), -20))
takes('hit/leaves', B % '0137', [[2.70, 3.30], [3.52, 4.02], [7.84, 8.45], [10.5, 11.1]], -18, fout=0.12)
each('hit/wood', kw('impactWood_medium') + kw('impactPlank_medium', 3) + [M % 2182])
takes('hit/wood_big', M % 3141, [[0.02, 0.75]], -15)
each('hit/soft', kw('impactSoft_heavy') + [M % 2151])
each('hit/wall', kw('impactPunch_heavy') + [M % 2150], -14)
each('hit/metal', kw('impactMetal_heavy'), -14)
each('hit/plate', kw('impactPlate_heavy'), -14)
each('hit/pole', kw('impactMetal_medium', 3) + [M % 833, M % 2177], -15)
each('hit/rattle', kw('impactMetal_light'), -17)
each('hit/plastic', kw('impactGeneric_light'), -17)
save('hit/plastic_6', level(part(load(B % 2895), 0.22, 0.9), -17))
each('hit/snow', kw('footstep_snow'), -16)
takes('hit/scrape', B % '0303', [[0.0, 1.28]], -18, fout=0.3)

# ---------------------------------------------------------------- your car
save('car/land_1', level(part(load(B % 1836), 0.36, 0.75), -14))
save('car/land_2', level(part(load(K % 'impactSoft_heavy_002'), 0, None), -14))
takes('car/splash', B % 1529, [[0.03, 0.95]], -16, fout=0.2)
save('car/splash_2', level(part(load(B % 1530), 0.08, 1.5, fout=0.3), -16))
ambience('car/gravel', [[B % 1284, 1.5, 17.5, 1.0]], -20)
ambience('car/snow', [[B % 3363, 1.0, 29.0, 1.0]], -20)

# ---------------------------------------------------------------- people
takes('voice/whoa', F % 543778, [[1.50, 2.30], [3.06, 3.80], [5.0, 5.65], [6.6, 7.28], [8.38, 9.0], [10.32, 11.0], [11.9, 12.58], [15.45, 16.16]], -15, fout=0.08)
save('voice/whoa_9', level(part(load(F % 644747), 0.72, 3.05, fout=0.25), -15))
save('voice/whoa_10', level(part(load(B % 3534), 0.78, 2.05, fout=0.15), -15))
x = load(M % 967)
save('voice/whoa_11', level(part(x, 0.04, 0.6, fout=0.15), -16))
save('voice/whoa_12', level(part(load(M % 964), 0.1, 0.75, fout=0.15), -16))
each('voice/oof', [M % 2204, M % 2205, M % 2197], -15)
x = load(F % 877615)
for k, (a, b) in enumerate([[0.3, 1.35], [1.83, 2.75], [3.37, 4.2]]):
    save('voice/oof_%d' % (4 + k), level(part(x, a, b, fout=0.08), -15))
each('voice/wow', [F % 557125, M % 2010, M % 2012], -15)
takes('crowd/ooh', F % 324897, [[0.95, 4.6], [7.15, 9.5], [11.55, 13.3], [15.35, 17.35]], -17, fout=0.4)
x = load(F % 264499)
for k, (a, b) in enumerate([[0.15, 1.4], [2.38, 3.9], [6.0, 7.5]]):
    save('crowd/ooh_%d' % (5 + k), level(part(x, a, b, fout=0.3), -17))
# the stadium (city map): fans chanting, the announcer over the loudspeakers, a roar when something happens
ambience('crowd/stadium', [[F % 39972, 66.0, 112.0, 1.0], [F % 733614, 0.0, 18.0, 0.55], [F % 588617, 0.0, 13.3, 0.45], [F % 353418, 14.0, 42.0, 0.5]], -19, length=46)
for k, (s, a, b) in enumerate([(353418, 3.5, 9.5), (353418, 46.0, 52.0), (189821, 22.5, 29.0), (39972, 31.0, 37.0), (39972, 112.5, 118.0)]):
    save('crowd/roar_%d' % (k + 1), level(part(load(F % s), a, b, fin=0.3, fout=1.5), -15))
n = 0
for s, cuts in [(757817, [[0.1, 4.4], [4.5, 8.2], [8.3, 13.2], [14.5, 17.4], [17.5, 20.6], [20.7, 25.5]]), (189821, [[61.2, 67.2], [72.6, 77.2]]),
                (118991, [[0.2, 10.1]]), (715224, [[0.0, 4.9]]), (754580, [[0.0, 1.1]])]:
    x = load(F % s)
    for a, b in cuts:
        n += 1
        save('crowd/announce_%d' % n, level(pa(part(x, a, b, fin=0.05, fout=0.25)), -17))
save('crowd/cheer_small', level(part(load(M % 459), 0.3, 3.8, fout=0.6), -16))
save('crowd/cheer_big', level(part(load(M % 462), 0.45, 8.6, fout=1.5), -15))

# ---------------------------------------------------------------- other cars
each('car/horn', [M % 717, M % 718, M % 719], -16)
save('car/horn_4', level(part(load(B % '0258'), 0.02, 1.55), -16))

# ---------------------------------------------------------------- the maps
ambience('amb/city', [[M % 2930, 0.0, 34.0, 1.0]], -24)
ambience('amb/mall', [[M % 377, 0.0, 28.8, 1.0]], -24)
ambience('amb/country', [[B % '0097', 40.0, 85.0, 1.0]], -26)
calm('amb/docks', B % 2573, [[69.0, 73.9], [94.0, 98.9], [101.0, 105.0]], 40.0, -32)  # (only the water: a gull screams all through the rest)
ambience('amb/airport', [[M % 1589, 2.0, 40.0, 1.0]], -26)
ambience('amb/winter', [[B % '0595', 10.0, 50.0, 1.0], [B % 1384, 0.0, 20.0, 0.35], [B % '0222', 60.0, 100.0, 0.5]], -25, length=40)
save('amb/plane_land', level(part(load(M % 1576), 0.3, 7.6, fin=0.8, fout=1.5), -14))
save('amb/plane_slow', level(part(load(M % 1575), 0.0, 12.3, fin=0.6, fout=2.0), -16))
save('amb/runway', level(part(load(B % 2370), 0.05, 0.55, fout=0.2), -16))
for k, i in enumerate(['2382', '2383', '2384']):
    a = {'2382': 0.72, '2383': 0.95, '2384': 0.8}[i]
    save('amb/moo_%d' % (k + 1), level(part(load(B % i), a, a + 1.65, fout=0.3), -15))
save('amb/train', level(part(load(B % '0900'), 3.2, 17.2, fin=1.5, fout=2.0), -16))
save('amb/train_horn', level(part(load(B % 2846), 0.05, 2.1, fout=0.4), -16))

# ---------------------------------------------------------------- the airport: helicopters, the fire practice, a plane taxiing
ambience('amb/heli_fly', [[F % 175000, 14.0, 34.0, 1.0]], -16)  # (the one flying over: heard from where it is, air_map.gd)
ambience('amb/heli_idle', [[F % 438604, 2.0, 35.0, 1.0]], -18)  # (the rescue one on its pad, rotors turning)
ambience('amb/heli_old', [[F % 559340, 6.0, 52.0, 1.0]], -18)  # (the old one with a rotor at each end)
ambience('amb/fire', [[F % 387924, 0.5, 19.5, 1.0], [F % 563766, 2.0, 48.0, 0.8]], -18, length=38)
ambience('amb/hose', [[F % 675571, 1.0, 30.0, 1.0]], -20)
save('amb/siren', level(loop(load(F % 315758), 3.0, 18.0, cross=1.0), -15))  # (a steady loop, played at the crash practice: the start of the recording, the siren rushing past, sounded loud wherever you were and then died away)
ambience('amb/taxi', [[M % 1575, 3.0, 11.5, 1.0]], -20)  # (a plane rolling along the taxiway, calm)

# ---------------------------------------------------------------- race and menus (and the ones that replace our made-up sounds)
x = load(B % '0807')
save('ui/tap', level(part(x, 2.12, 2.4, fout=0.04), -18))
save('ui/clip', level(part(x, 13.22, 13.42, fout=0.04), -16))
save('ui/circle', level(part(load(B % 1426), 0.1, 0.62, fout=0.15), -18))
save('ui/reject', level(part(load(M % 2569), 0.0, 0.45, fout=0.15), -16))
save('ui/combo', level(part(load(M % 2820), 0.03, 1.2, fout=0.4), -16))
save('ui/stamp_1', level(part(load(F % 470710), 0.45, 0.95, fout=0.1), -12))
x = load(F % 448474)
save('ui/stamp_2', level(part(x, 0.03, 0.5, fout=0.1), -12))
save('ui/stamp_3', level(part(x, 0.97, 1.45, fout=0.1), -12))
save('ui/sign', level(part(load(B % 3236), 0.28, 1.5, fout=0.12), -16))  # (as long as the hold to sign: showroom.gd SIGN_S)
save('ui/penalty', level(part(load(B % 3233), 2.1, 3.0, fout=0.15), -15))
save('ui/start', level(part(load(M % 615), 0.08, 0.6, fout=0.1), -16))
save('ui/finish', level(part(load(B % 1928), 0.0, 1.0, fout=0.3), -15))
for k, (i, a, db) in enumerate([(1137, 0.022, -12), (1138, 0.012, -12), (1139, 0.016, -12), (1140, 0.034, -15)]):  # a firecracker: the confetti machines at the line, and a new best (timed_map.gd _celebrate)
    save('ui/popper_%d' % (k + 1), level(part(load('bigsoundbank/%d.flac' % i), a, a + 0.85, fin=0.002, fout=0.3), db))
save('ui/rustle', level(part(load(F % 416453), 77.0, 80.0, fin=0.4, fout=1.2), -22))  # the paper drifting down, then quiet
save('ui/best', level(part(load(M % 600), 0.0, 1.6, fout=0.6), -15))
save('ui/medal', level(part(load(M % 2015), 0.0, 1.6, fout=0.5), -15))

# ---------------------------------------------------------------- the checkpoint rush: the petrol stations, the rain, the night
x = load(B % '0524')
save('rush/nozzle', level(part(x, 1.9, 2.75, fout=0.15), -16))  # into the car,
save('rush/fill', level(part(x, 6.0, 8.45, fin=0.15, fout=0.2), -21, loud=True))  # the petrol running,
save('rush/hang', level(part(x, 62.4, 63.5, fout=0.25), -16))  # and hung up again
for k, (i, a, b, at, gain) in enumerate([(839843, 0.04, 0.6, 0.1, 1.0), (650573, 0.44, 0.86, 0.12, 0.35)]):  # a petrol can picked up: the can, and what is in it
    can = part(load(F % i), a, b, fout=0.2) * gain
    can = can / np.abs(can).max()
    y = np.zeros(int(0.85 * SR))
    y[:len(can)] += can
    glug = part(load(B % '0524'), 6.3 + k * 0.7, 6.95 + k * 0.7, fin=0.08, fout=0.35)
    n = int(at * SR)
    y[n:n + len(glug)] += (glug / np.abs(glug).max() * 0.4)[:len(y) - n]
    save('rush/can_%d' % (k + 1), level(y, -15))
ambience('amb/rain', [[B % '1289', 10, 45, 1.0]], -23)
ambience('amb/night', [[B % '1880', 30, 75, 1.0]], -27)
for k, (i, q0, q1) in enumerate([('3113', 0.6, 5.1), ('3114', 0.4, 10.5), ('3115', 0.5, 14.0), ('3116', 0.4, 16.0)]):  # thunder, near and far
    save('rush/thunder_%d' % (k + 1), level(part(load(B % i), q0, q1, fin=0.05, fout=1.5), -15))
ambience('rush/wind', [[B % '0152', 5, 18, 1.0]], -20)  # past the car when it is chased
save('rush/siren', level(loop(load(F % 800708), 0.0, 5.19, cross=0.04), -17))  # the police car's: tuned by its recorder to go round

# ---------------------------------------------------------------- the fire hydrants
def mixed(length, *layers):  # [sound, at which second, how loud], over each other
    y = np.zeros(int(length * SR))
    for x, at, gain in layers:
        n = int(at * SR)
        x = x[:len(y) - n] / max(np.abs(x).max(), 1e-9)
        y[n:n + len(x)] += x * gain
    return y


def slower(x, k):  # played slower, and so lower
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


for k, (src, a, b, low, bell) in enumerate([(442773, 0.0, 1.5, 0.9, '000'), (316744, 0.0, 1.5, 0.82, '003')]):
    # one breaks off: the iron rings, a heavy splash with it, and the water rushing up behind it, dying down to the hiss (amb/hose)
    save('hit/burst_%d' % (k + 1), level(mixed(2.0,
        [part(slower(load(K % ('impactBell_heavy_' + bell)), 0.8), 0, 0.6, fout=0.45), 0.0, 0.5],
        [part(slower(load(F % src), low), a, b, fout=0.7), 0.02, 1.0],
        [part(load(F % 637123), 0.4 + k, 2.35 + k, fin=0.12, fout=1.5), 0.05, 0.55]), -13))
x = load(F % 563021)  # a real car through a puddle: through it slowly, faster, and with a slap as it goes in
slap = load(F % 442773)
save('car/wade_1', level(part(x, 0.45, 1.75, fin=0.05, fout=0.8), -15))
save('car/wade_2', level(mixed(1.2, [part(slower(x, 1.15), 0.42, 1.5, fin=0.03, fout=0.7), 0.0, 1.0], [part(slap, 0.0, 0.5, fout=0.4), 0.02, 0.5]), -15))
save('car/wade_3', level(mixed(1.3, [part(slower(x, 0.9), 0.55, 1.8, fin=0.04, fout=0.8), 0.0, 1.0], [part(load(F % 316744), 0.0, 0.45, fout=0.35), 0.03, 0.45]), -15))
with open(os.path.join(OUT, '.gitignore'), 'w', newline='\n') as f:
    f.write('# Made by tools/pack_sounds.py: sounds cut from Mixkit recordings. Their licence lets the game use them but not\n'
            '# pass the files on by themselves, so they stay on this PC and in the built game, never in the repo.\n')
    for n in private:
        f.write('/%s\n/%s.import\n' % (n, n))
print('done, %d kept out of git' % len(private))
